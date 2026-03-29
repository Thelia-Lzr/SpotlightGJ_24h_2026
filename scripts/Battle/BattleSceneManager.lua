-- ============================================================================
-- Battle/BattleSceneManager.lua - 战斗场景生成器
-- 接收 BattleConfig 对象，初始化战斗场景
-- 管理棋盘逻辑、事件链、cascade/combo 流程
-- ============================================================================

local Config       = require("Core.Config")
local EventBus     = require("Core.EventBus")
local AnimQueue    = require("Core.AnimQueue")
local GemTypes     = require("Data.GemTypes")
local Board        = require("Match3.Board")
local Gem          = require("Match3.Gem")
local MatchSolver  = require("Match3.MatchSolver")
local SpecialGem   = require("Match3.SpecialGem")
local BoardInput   = require("Match3.BoardInput")

local BattleSceneManager = {}
BattleSceneManager.__index = BattleSceneManager

-- 当前活跃的战斗场景（单例）
---@type table|nil
local activeBattle_ = nil

--- 进入战斗
---@param battleConfig table BattleConfig 对象
---@return table 战斗场景实例
function BattleSceneManager.enterBattle(battleConfig)
    -- 清理上一场
    if activeBattle_ then
        BattleSceneManager.exitBattle()
    end

    local self = setmetatable({}, BattleSceneManager)
    self.config = battleConfig
    self.board = Board.new()
    self.input = BoardInput.new()
    self.imageMap = GemTypes.buildImageMap(battleConfig)
    self.combo = 0
    self.animQueue = AnimQueue.new()
    self.isProcessing = false  -- 正在处理 cascade
    self.pendingActions_ = {}  -- 延迟到下一帧执行的回调队列
    self.mementoPendingActions_ = {}  -- 纪念品棋盘操作队列

    -- 初始化棋盘
    self.board:init()

    -- 绑定事件链
    self:bindEvents_()

    activeBattle_ = self

    print("[BattleScene] Entered battle: "
        .. battleConfig.player.id .. " vs " .. battleConfig.enemy.id)
    self.board:dump()

    -- 通知 UI 层
    EventBus.emit("battle_entered", {
        config = battleConfig,
        board = self.board,
        imageMap = self.imageMap,
    })

    return self
end

--- 退出战斗
function BattleSceneManager.exitBattle()
    if activeBattle_ then
        activeBattle_:unbindEvents_()
        activeBattle_ = nil
        EventBus.emit("battle_exited")
    end
end

--- 获取当前活跃战斗
---@return table|nil
function BattleSceneManager.getActive()
    return activeBattle_
end

--- 每帧更新
---@param dt number
function BattleSceneManager.tick(dt)
    if not activeBattle_ then return end

    -- 先执行延迟回调（上一帧的 onComplete 注册的动作）
    -- 必须在 UI 动画更新之前执行，确保新动画不被 BaseUpdate 覆盖
    local pending = activeBattle_.pendingActions_
    if #pending > 0 then
        -- 取出当前队列，清空后再执行（避免执行过程中注册的新回调立即执行）
        activeBattle_.pendingActions_ = {}
        for _, fn in ipairs(pending) do
            fn()
        end
    end

    if activeBattle_.animQueue then
        activeBattle_.animQueue:tick(dt)
    end
end

-- ============================================================================
-- 内部方法
-- ============================================================================

--- 将回调延迟到下一帧 tick() 开头执行
--- 解决引擎 Widget.BaseUpdate 在 onComplete 返回后执行 self.animation_=nil
--- 导致 onComplete 中同步启动的新动画被覆盖的问题
---@param fn function
function BattleSceneManager:defer_(fn)
    self.pendingActions_[#self.pendingActions_ + 1] = fn
end

function BattleSceneManager:bindEvents_()
    self.onPlayerSwap_ = function(data)
        self:handlePlayerSwap_(data)
    end
    EventBus.on("player_swap", self.onPlayerSwap_)

    -- 技能级联：战技标记宝石后由 TurnManager 触发
    self.onSkillCascade_ = function(data)
        self:startSkillCascade_()
    end
    EventBus.on("player_skill_cascade", self.onSkillCascade_)

    -- 纪念品棋盘操作：收集到队列中，等 cascade 间隙执行
    self.onMementoBoardAction_ = function(data)
        self.mementoPendingActions_[#self.mementoPendingActions_ + 1] = data
        print(string.format("[BattleScene] Queued memento action: %s (source=%s)",
            data.action, data.source or "?"))
    end
    EventBus.on("memento_board_action", self.onMementoBoardAction_)
end

function BattleSceneManager:unbindEvents_()
    if self.onPlayerSwap_ then
        EventBus.off("player_swap", self.onPlayerSwap_)
    end
    if self.onSkillCascade_ then
        EventBus.off("player_skill_cascade", self.onSkillCascade_)
    end
    if self.onMementoBoardAction_ then
        EventBus.off("memento_board_action", self.onMementoBoardAction_)
    end
end

--- 处理玩家交换操作
function BattleSceneManager:handlePlayerSwap_(data)
    if self.isProcessing then return end

    local r1, c1, r2, c2 = data.r1, data.c1, data.r2, data.c2

    -- 检查交换是否能形成匹配
    if not MatchSolver.wouldMatch(self.board, r1, c1, r2, c2) then
        -- 无效交换
        EventBus.emit("swap_failed", { r1 = r1, c1 = c1, r2 = r2, c2 = c2 })
        return
    end

    -- 锁定输入
    self.isProcessing = true
    self.input:lock()
    self.input:clearSelection()
    self.combo = 0
    -- 记录交换目标位置（特殊宝石生成位置优先使用）
    self.swapTarget_ = { row = r2, col = c2 }

    -- 执行交换
    self.board:swap(r1, c1, r2, c2)
    EventBus.emit("swap_started", { r1 = r1, c1 = c1, r2 = r2, c2 = c2 })

    -- 等待交换动画完成后开始 cascade 循环
    -- 注意：onComplete 必须 defer 到下一帧，否则新动画会被 BaseUpdate 覆盖
    EventBus.emit("request_swap_anim", {
        r1 = r1, c1 = c1, r2 = r2, c2 = c2,
        onComplete = function()
            self:defer_(function()
                self:startCascade_()
            end)
        end,
    })
end

--- 开始 cascade 循环
function BattleSceneManager:startCascade_()
    local matches = MatchSolver.findMatches(self.board)

    if #matches == 0 then
        -- 无更多匹配 → 检查纪念品操作队列
        if #self.mementoPendingActions_ > 0 then
            print(string.format("[BattleScene] No matches, but %d memento actions pending",
                #self.mementoPendingActions_))
            self:startMementoCascade_()
            return
        end
        -- 无纪念品操作，回合结束
        self.isProcessing = false
        self.input:unlock()
        self.swapTarget_ = nil
        EventBus.emit("board_settled", { combo = self.combo })
        return
    end

    self.combo = self.combo + 1

    -- ① 检测特殊模式（4连→条纹, L/T→炸弹, 5连→彩虹）
    local pendingSpecials = MatchSolver.detectSpecialPatterns(matches, self.swapTarget_)
    -- 交换目标只在首次 cascade 有效
    self.swapTarget_ = nil

    -- ② 标记匹配宝石
    MatchSolver.markMatches(self.board, matches)

    -- ②.5 保留待附魔宝石：取消移除标记，设置 pendingSpecial
    -- 这样宝石不会被移除，消除后在原位播放合成特效，再随重力自然下落
    local preservedSpecials = {}  -- 成功保留的宝石列表
    local fallbackSpecials = {}   -- 无法保留的（位置上已有特殊宝石），需注入
    for _, spec in ipairs(pendingSpecials) do
        local pos = spec.position
        local gem = self.board:getGem(pos.row, pos.col)
        if gem and gem.markedForRemoval and gem.special == GemTypes.SPECIAL_NONE then
            -- 取消移除标记，保留在棋盘上
            gem.markedForRemoval = false
            gem.clearMethod = nil
            gem.pendingSpecial = spec.specialType
            gem.pendingStripeDirection = spec.stripeDirection
            preservedSpecials[#preservedSpecials + 1] = gem
        else
            -- 位置为空或宝石已有特殊属性（正在被触发），回退为注入模式
            fallbackSpecials[#fallbackSpecials + 1] = spec
        end
    end

    -- ③ 扫描被标记的宝石中已有的特殊宝石 → 触发
    local triggeredSpecials = {}
    for r = 1, self.board.rows do
        for c = 1, self.board.cols do
            local gem = self.board:getGem(r, c)
            if gem and gem.markedForRemoval
                and gem.special ~= GemTypes.SPECIAL_NONE then
                triggeredSpecials[#triggeredSpecials + 1] = {
                    gem = gem,
                    targets = SpecialGem.computeTriggerTargets(self.board, gem),
                }
            end
        end
    end

    -- ④ 连锁解析：触发的特殊宝石消除额外格子
    if #triggeredSpecials > 0 then
        local chainClearSet = SpecialGem.resolveChain(self.board, triggeredSpecials)
        for _, cell in pairs(chainClearSet) do
            local gem = self.board:getGem(cell.row, cell.col)
            if gem and not gem.markedForRemoval then
                gem.markedForRemoval = true
                gem.clearMethod = GemTypes.CLEAR_INDIRECT
            end
        end
    end

    -- ④.5 处理被连锁命中的 pendingSpecial 宝石
    -- 如果一个待附魔宝石被间接消除（如被条纹扫光/炸弹波及），
    -- 需要将 pendingSpecial 提升为正式 special，使其正常触发效果，
    -- 并递归解析由此产生的新连锁
    local hasNewTriggered = true
    while hasNewTriggered do
        hasNewTriggered = false
        local newTriggered = {}
        for i = #preservedSpecials, 1, -1 do
            local gem = preservedSpecials[i]
            if gem.markedForRemoval and gem.pendingSpecial then
                -- 提升为正式特殊宝石
                gem.special = gem.pendingSpecial
                gem.stripeDirection = gem.pendingStripeDirection
                gem.pendingSpecial = nil
                gem.pendingStripeDirection = nil
                -- 加入触发队列
                local entry = {
                    gem = gem,
                    targets = SpecialGem.computeTriggerTargets(self.board, gem),
                }
                newTriggered[#newTriggered + 1] = entry
                triggeredSpecials[#triggeredSpecials + 1] = entry
                -- 从保留列表中移除
                table.remove(preservedSpecials, i)
                hasNewTriggered = true
            end
        end
        -- 解析新触发的连锁（可能再次命中其他 preserved 宝石）
        if #newTriggered > 0 then
            local extraClearSet = SpecialGem.resolveChain(self.board, newTriggered)
            for _, cell in pairs(extraClearSet) do
                local gem = self.board:getGem(cell.row, cell.col)
                if gem and not gem.markedForRemoval then
                    gem.markedForRemoval = true
                    gem.clearMethod = GemTypes.CLEAR_INDIRECT
                end
            end
        end
    end

    -- 获取匹配信息
    local maxLen = MatchSolver.getMaxMatchLength(matches)

    -- 收集所有被标记的宝石信息（含连锁消除的）
    local matchedGems = {}
    for r = 1, self.board.rows do
        for c = 1, self.board.cols do
            local gem = self.board:getGem(r, c)
            if gem and gem.markedForRemoval then
                matchedGems[gem.id] = {
                    row = r,
                    col = c,
                    type = gem.type,
                    special = gem.special,
                    clearMethod = gem.clearMethod,
                }
            end
        end
    end

    -- 通知匹配事件
    EventBus.emit("gems_matched", {
        matches = matches,
        matchedGems = matchedGems,
        combo = self.combo,
        maxMatchLength = maxLen,
    })

    -- ⑤ 消除流程：先播放特殊触发动画（如有），再播放消除动画
    --- 重力下落 + 填充 + 下落动画 → 递归 cascade
    local function proceedToDropAndFill()
        local drops = self.board:applyGravity()
        local newGems = self.board:fillEmpty()

        EventBus.emit("request_drop_anim", {
            drops = drops,
            newGems = newGems,
            onComplete = function()
                self:defer_(function()
                    self:startCascade_()
                end)
            end,
        })
    end

    local function proceedToRemove()
        -- 注意：所有 onComplete 都必须 defer，防止 BaseUpdate 覆盖新动画
        EventBus.emit("request_remove_anim", {
            matchedGems = matchedGems,
            combo = self.combo,
            maxMatchLength = maxLen,
            onComplete = function()
                self:defer_(function()
                    -- 发射 gems_removed → 触发 ParticleSettlement 生成粒子飞行
                    EventBus.emit("gems_removed", {
                        matchedGems = matchedGems,
                        combo = self.combo,
                    })

                    -- 从数据层移除宝石
                    self.board:removeMarked()

                    -- ⑥ 处理回退注入（极少数边界情况：生成位置上的宝石已有特殊属性）
                    for _, spec in ipairs(fallbackSpecials) do
                        local pos = spec.position
                        if not self.board:getGem(pos.row, pos.col) then
                            local newGem = Gem.new(spec.gemType, pos.row, pos.col)
                            -- 回退宝石使用 pendingSpecial，合成完毕后再提升
                            newGem.pendingSpecial = spec.specialType
                            newGem.pendingStripeDirection = spec.stripeDirection
                            self.board:setGem(pos.row, pos.col, newGem)
                            -- 为新宝石创建 widget（否则视觉上不可见）
                            EventBus.emit("fallback_gem_created", { gem = newGem })
                            -- 回退宝石也走合成流程
                            preservedSpecials[#preservedSpecials + 1] = newGem
                        end
                    end

                    -- ⑦ 播放合成特效（在宝石当前位置，下落之前）
                    if #preservedSpecials > 0 then
                        EventBus.emit("request_synthesis_anim", {
                            gems = preservedSpecials,
                            onComplete = function()
                                self:defer_(function()
                                    -- 合成完毕：将 pendingSpecial 转为正式 special
                                    for _, gem in ipairs(preservedSpecials) do
                                        if gem.pendingSpecial then
                                            gem.special = gem.pendingSpecial
                                            gem.stripeDirection = gem.pendingStripeDirection
                                            gem.pendingSpecial = nil
                                            gem.pendingStripeDirection = nil
                                        end
                                    end
                                    -- 通知 BoardView 添加覆盖层
                                    EventBus.emit("specials_synthesized", {
                                        gems = preservedSpecials,
                                    })
                                    proceedToDropAndFill()
                                end)
                            end,
                        })
                    else
                        proceedToDropAndFill()
                    end
                end)
            end,
        })
    end

    if #triggeredSpecials > 0 then
        -- 先播放特殊宝石触发动画，再进入消除
        EventBus.emit("request_special_trigger_anim", {
            triggeredSpecials = triggeredSpecials,
            onComplete = function()
                self:defer_(proceedToRemove)
            end,
        })
    else
        proceedToRemove()
    end
end

--- 处理技能标记的宝石（共振引爆等）
--- 技能已在 Board 上标记了 markedForRemoval 的宝石
--- 此方法启动 remove → 粒子结算 → 下落 → 填充 → 正常 cascade 流程
function BattleSceneManager:startSkillCascade_()
    -- 锁定输入
    self.isProcessing = true
    self.input:lock()
    self.input:clearSelection()
    self.combo = 0

    -- ① 收集被标记移除的特殊宝石 → 触发其附魔效果
    local triggeredSpecials = {}
    for r = 1, self.board.rows do
        for c = 1, self.board.cols do
            local gem = self.board:getGem(r, c)
            if gem and gem.special ~= GemTypes.SPECIAL_NONE
                and gem.markedForRemoval then
                triggeredSpecials[#triggeredSpecials + 1] = {
                    gem = gem,
                    targets = SpecialGem.computeTriggerTargets(self.board, gem),
                }
            end
        end
    end

    -- ①.2 共振引爆特殊处理：收集未标记移除但波及范围内有被标记宝石的特殊宝石
    -- 共振引爆不消除特殊宝石自身，但需要播放它们的触发特效
    if #triggeredSpecials == 0 then
        for r = 1, self.board.rows do
            for c = 1, self.board.cols do
                local gem = self.board:getGem(r, c)
                if gem and gem.special ~= GemTypes.SPECIAL_NONE
                    and not gem.markedForRemoval then
                    -- 检查该特殊宝石的波及范围内是否有被标记的宝石
                    local targets = SpecialGem.computeTriggerTargets(self.board, gem)
                    local hasMarkedTarget = false
                    for _, tgt in ipairs(targets) do
                        local tgtGem = self.board:getGem(tgt.row, tgt.col)
                        if tgtGem and tgtGem.markedForRemoval then
                            hasMarkedTarget = true
                            break
                        end
                    end
                    if hasMarkedTarget then
                        triggeredSpecials[#triggeredSpecials + 1] = {
                            gem = gem,
                            targets = targets,
                        }
                    end
                end
            end
        end
    end

    -- ①.5 连锁解析：触发的特殊宝石消除额外格子
    if #triggeredSpecials > 0 then
        local chainClearSet = SpecialGem.resolveChain(self.board, triggeredSpecials)
        for _, cell in pairs(chainClearSet) do
            local gem = self.board:getGem(cell.row, cell.col)
            if gem and not gem.markedForRemoval then
                gem.markedForRemoval = true
                gem.clearMethod = GemTypes.CLEAR_INDIRECT
            end
        end
    end

    -- ② 收集所有被标记的宝石信息
    local matchedGems = {}
    local hasMarked = false
    for r = 1, self.board.rows do
        for c = 1, self.board.cols do
            local gem = self.board:getGem(r, c)
            if gem and gem.markedForRemoval then
                hasMarked = true
                matchedGems[gem.id] = {
                    row = r, col = c,
                    type = gem.type,
                    special = gem.special,
                    clearMethod = gem.clearMethod,
                }
            end
        end
    end

    -- 无标记 → 技能没有波及任何宝石，直接结束
    if not hasMarked then
        self.isProcessing = false
        self.input:unlock()
        EventBus.emit("board_settled", { combo = self.combo })
        return
    end

    self.combo = self.combo + 1

    -- 通知 UI 层
    EventBus.emit("gems_matched", {
        matches = {},
        matchedGems = matchedGems,
        combo = self.combo,
        maxMatchLength = 0,
    })

    -- 消除流程
    local function proceedToRemove()
        EventBus.emit("request_remove_anim", {
            matchedGems = matchedGems,
            combo = self.combo,
            maxMatchLength = 0,
            onComplete = function()
                self:defer_(function()
                    -- 发射 gems_removed → ParticleSettlement 生成粒子飞行
                    EventBus.emit("gems_removed", {
                        matchedGems = matchedGems,
                        combo = self.combo,
                    })

                    -- 从数据层移除被标记的宝石
                    self.board:removeMarked()

                    -- 下落
                    local drops = self.board:applyGravity()

                    -- 填充
                    local newGems = self.board:fillEmpty()

                    -- 请求下落 + 填充动画
                    EventBus.emit("request_drop_anim", {
                        drops = drops,
                        newGems = newGems,
                        injectedSpecials = {},
                        onComplete = function()
                            self:defer_(function()
                                -- 递归进入正常 cascade（处理新填充产生的匹配）
                                self:startCascade_()
                            end)
                        end,
                    })
                end)
            end,
        })
    end

    -- ③ 先播放特殊宝石触发动画，再进入消除
    if #triggeredSpecials > 0 then
        EventBus.emit("request_special_trigger_anim", {
            triggeredSpecials = triggeredSpecials,
            onComplete = function()
                self:defer_(proceedToRemove)
            end,
        })
    else
        proceedToRemove()
    end
end

-- ============================================================================
-- 纪念品额外级联（Memento Cascade）
-- 纪念品 hook 返回的棋盘操作（消除/生成宝石）作为额外行动回合执行
-- ============================================================================

--- 执行纪念品棋盘操作队列，然后启动级联
function BattleSceneManager:startMementoCascade_()
    -- 取出并清空队列（避免执行过程中新入队的操作立即执行）
    local actions = self.mementoPendingActions_
    self.mementoPendingActions_ = {}

    local hasMarked = false

    for _, action in ipairs(actions) do
        if action.action == "destroy" then
            local destroyed = self:mementoDestroyGems_(action.count, action.gemType)
            if destroyed > 0 then
                hasMarked = true
            end
        elseif action.action == "spawn" then
            self:mementoSpawnSpecial_(action.specialType, action.count or 1)
        end
    end

    -- 如果没有宝石被标记消除，直接检查是否还有更多操作
    if not hasMarked then
        -- spawn 操作不触发级联，但可能使后续匹配出现新的 match
        -- 直接重启 cascade 检查
        self:startCascade_()
        return
    end

    -- 有宝石被标记消除 → 走 skill cascade 流程（复用已有逻辑）
    self.combo = self.combo + 1

    -- 扫描被标记移除的特殊宝石 → 触发其附魔效果
    local triggeredSpecials = {}
    for r = 1, self.board.rows do
        for c = 1, self.board.cols do
            local gem = self.board:getGem(r, c)
            if gem and gem.markedForRemoval
                and gem.special ~= GemTypes.SPECIAL_NONE then
                triggeredSpecials[#triggeredSpecials + 1] = {
                    gem = gem,
                    targets = SpecialGem.computeTriggerTargets(self.board, gem),
                }
            end
        end
    end

    -- 连锁解析：触发的特殊宝石消除额外格子
    if #triggeredSpecials > 0 then
        local chainClearSet = SpecialGem.resolveChain(self.board, triggeredSpecials)
        for _, cell in pairs(chainClearSet) do
            local gem = self.board:getGem(cell.row, cell.col)
            if gem and not gem.markedForRemoval then
                gem.markedForRemoval = true
                gem.clearMethod = GemTypes.CLEAR_INDIRECT
            end
        end
    end

    -- 收集被标记的宝石
    local matchedGems = {}
    for r = 1, self.board.rows do
        for c = 1, self.board.cols do
            local gem = self.board:getGem(r, c)
            if gem and gem.markedForRemoval then
                matchedGems[gem.id] = {
                    row = r, col = c,
                    type = gem.type,
                    special = gem.special,
                    clearMethod = gem.clearMethod,
                }
            end
        end
    end

    -- 通知 UI
    EventBus.emit("gems_matched", {
        matches = {},
        matchedGems = matchedGems,
        combo = self.combo,
        maxMatchLength = 0,
    })

    -- 消除流程
    local function proceedToRemove()
        EventBus.emit("request_remove_anim", {
            matchedGems = matchedGems,
            combo = self.combo,
            maxMatchLength = 0,
            onComplete = function()
                self:defer_(function()
                    EventBus.emit("gems_removed", {
                        matchedGems = matchedGems,
                        combo = self.combo,
                    })

                    self.board:removeMarked()

                    local drops = self.board:applyGravity()
                    local newGems = self.board:fillEmpty()

                    EventBus.emit("request_drop_anim", {
                        drops = drops,
                        newGems = newGems,
                        onComplete = function()
                            self:defer_(function()
                                self:startCascade_()
                            end)
                        end,
                    })
                end)
            end,
        })
    end

    -- 先播放特殊宝石触发动画（如有），再进入消除
    if #triggeredSpecials > 0 then
        EventBus.emit("request_special_trigger_anim", {
            triggeredSpecials = triggeredSpecials,
            onComplete = function()
                self:defer_(proceedToRemove)
            end,
        })
    else
        proceedToRemove()
    end
end

--- 随机消除棋盘上的宝石（标记 markedForRemoval）
---@param count number 消除数量
---@param gemType string|nil 限定宝石类型（nil 表示任意）
---@return number 实际标记数量
function BattleSceneManager:mementoDestroyGems_(count, gemType)
    local positions = {}
    for r = 1, self.board.rows do
        for c = 1, self.board.cols do
            local gem = self.board:getGem(r, c)
            if gem and not gem.markedForRemoval then
                if not gemType or gem.type == gemType then
                    positions[#positions + 1] = { r = r, c = c }
                end
            end
        end
    end

    local toDestroy = math.min(count, #positions)
    if toDestroy <= 0 then return 0 end

    -- Fisher-Yates 洗牌
    for i = #positions, 2, -1 do
        local j = math.random(1, i)
        positions[i], positions[j] = positions[j], positions[i]
    end

    for i = 1, toDestroy do
        local pos = positions[i]
        local gem = self.board:getGem(pos.r, pos.c)
        if gem then
            gem.markedForRemoval = true
            gem.clearMethod = GemTypes.CLEAR_INDIRECT
        end
    end

    print(string.format("[BattleScene] Memento destroyed %d/%d gems (type=%s)",
        toDestroy, count, tostring(gemType)))
    return toDestroy
end

--- 在棋盘上随机生成特殊宝石
---@param specialType string 特殊类型（"stripe"|"bomb"|"rainbow"|"random"）
---@param count number 生成数量
function BattleSceneManager:mementoSpawnSpecial_(specialType, count)
    -- 收集所有普通宝石位置（无特殊属性、未标记消除）
    local positions = {}
    for r = 1, self.board.rows do
        for c = 1, self.board.cols do
            local gem = self.board:getGem(r, c)
            if gem and not gem.markedForRemoval
                and gem.special == GemTypes.SPECIAL_NONE then
                positions[#positions + 1] = { r = r, c = c }
            end
        end
    end

    local toSpawn = math.min(count, #positions)
    if toSpawn <= 0 then return end

    -- 洗牌
    for i = #positions, 2, -1 do
        local j = math.random(1, i)
        positions[i], positions[j] = positions[j], positions[i]
    end

    local SPECIAL_TYPES = {
        GemTypes.SPECIAL_STRIPE,
        GemTypes.SPECIAL_BOMB,
    }

    for i = 1, toSpawn do
        local pos = positions[i]
        local gem = self.board:getGem(pos.r, pos.c)
        if gem then
            local sType = specialType
            if sType == "random" then
                sType = SPECIAL_TYPES[math.random(1, #SPECIAL_TYPES)]
            end
            gem.special = sType
            if sType == GemTypes.SPECIAL_STRIPE then
                gem.stripeDirection = math.random() > 0.5 and "horizontal" or "vertical"
            end
            -- 通知 BoardView 添加覆盖层
            EventBus.emit("specials_synthesized", { gems = { gem } })
        end
    end

    print(string.format("[BattleScene] Memento spawned %d special gems (type=%s)",
        toSpawn, specialType))
end

--- 检查是否有待执行的纪念品棋盘操作
---@return boolean
function BattleSceneManager.hasPendingMementoActions()
    if not activeBattle_ then return false end
    return #activeBattle_.mementoPendingActions_ > 0
end

--- 从外部触发纪念品级联（用于敌人回合结束后执行荆棘领域等效果）
--- TurnManager 调用此方法启动额外级联
function BattleSceneManager.startMementoCascadeExternal()
    if not activeBattle_ then return end
    if #activeBattle_.mementoPendingActions_ == 0 then return end

    activeBattle_.isProcessing = true
    activeBattle_.combo = 0
    if activeBattle_.input then
        activeBattle_.input:lock()
    end

    activeBattle_:startMementoCascade_()
end

return BattleSceneManager
