-- ============================================================================
-- Animation/BoardAnimator.lua - 棋盘动效
-- 交换(0.15s)、消除(高亮+缩放)、下落(重力加速)、combo 文字
-- 动效完成后通过 EventBus 发射 anim_complete 事件
-- 音效统一在此播放
-- ============================================================================

local Config   = require("Core.Config")
local EventBus = require("Core.EventBus")

local BoardAnimator = {}

-- 音频节点（延迟初始化）
---@type Node|nil
local audioNode_ = nil

---@type table|nil  -- BoardView 模块引用
local boardView_ = nil

--- 初始化（传入 BoardView 引用用于操作 widget）
---@param boardViewModule table BoardView 模块
function BoardAnimator.init(boardViewModule)
    boardView_ = boardViewModule
    BoardAnimator.bindEvents_()
end

--- 销毁
function BoardAnimator.destroy()
    BoardAnimator.unbindEvents_()
    boardView_ = nil
    audioNode_ = nil
end

-- ============================================================================
-- 音效播放
-- ============================================================================

--- 播放音效
---@param sfxPath string 音效文件路径
function BoardAnimator.playSFX(sfxPath)
    if not sfxPath or sfxPath == "" then return end

    -- 延迟创建音频节点
    if not audioNode_ then
        ---@type Scene
        local tempScene = Scene()
        audioNode_ = tempScene:CreateChild("SFX")
        audioNode_:CreateComponent("SoundSource")
    end

    local sound = cache:GetResource("Sound", sfxPath)
    if sound then
        local source = audioNode_:GetComponent("SoundSource")
        if source then
            source:Play(sound)
        end
    end
end

-- ============================================================================
-- 事件绑定
-- ============================================================================

function BoardAnimator.bindEvents_()
    BoardAnimator.onRequestSwapAnim_ = function(data)
        BoardAnimator.playSwap(data)
    end
    BoardAnimator.onSwapFailed_ = function(data)
        BoardAnimator.playSwapFail(data)
    end
    BoardAnimator.onRequestRemoveAnim_ = function(data)
        BoardAnimator.playRemove(data)
    end
    BoardAnimator.onRequestDropAnim_ = function(data)
        BoardAnimator.playDrop(data)
    end

    EventBus.on("request_swap_anim", BoardAnimator.onRequestSwapAnim_)
    EventBus.on("swap_failed", BoardAnimator.onSwapFailed_)
    EventBus.on("request_remove_anim", BoardAnimator.onRequestRemoveAnim_)
    EventBus.on("request_drop_anim", BoardAnimator.onRequestDropAnim_)
end

function BoardAnimator.unbindEvents_()
    EventBus.off("request_swap_anim", BoardAnimator.onRequestSwapAnim_)
    EventBus.off("swap_failed", BoardAnimator.onSwapFailed_)
    EventBus.off("request_remove_anim", BoardAnimator.onRequestRemoveAnim_)
    EventBus.off("request_drop_anim", BoardAnimator.onRequestDropAnim_)
end

-- ============================================================================
-- 交换动画
-- ============================================================================

--- 播放交换动画
---@param data table { r1, c1, r2, c2, onComplete }
function BoardAnimator.playSwap(data)
    if not boardView_ then
        if data.onComplete then data.onComplete() end
        return
    end

    BoardAnimator.playSFX(Config.SFX.GEM_SWAP)

    -- 获取两颗宝石的 board 引用用于找到 gemId
    local BattleSceneManager = require("Battle.BattleSceneManager")
    local battle = BattleSceneManager.getActive()
    if not battle then
        if data.onComplete then data.onComplete() end
        return
    end

    local gem1 = battle.board:getGem(data.r1, data.c1)
    local gem2 = battle.board:getGem(data.r2, data.c2)

    local x1, y1 = boardView_.getCellPosition(data.r1, data.c1)
    local x2, y2 = boardView_.getCellPosition(data.r2, data.c2)

    local animsComplete = 0
    local totalAnims = 0
    local function onOneComplete()
        animsComplete = animsComplete + 1
        if animsComplete >= totalAnims then
            if data.onComplete then data.onComplete() end
        end
    end

    -- ===================================================================
    -- "反向偏移"动画模式：
    -- 1. SetStyle 把 CSS left/top 设到终点位置
    -- 2. 从偏移量(startPos - endPos)动画回到 0
    -- 3. 动画自然结束在 translateX/Y=0，无需 fillMode="forwards"
    -- ===================================================================

    -- 动画宝石1：数据已交换到(r1,c1)，widget 从旧位置(x2,y2)滑到新位置(x1,y1)
    if gem1 then
        local w1 = boardView_.getGemWidget(gem1.id)
        if w1 then
            totalAnims = totalAnims + 1
            -- CSS 直接设到终点
            w1:SetStyle({ left = x1, top = y1 })
            -- 从起始偏移动画回到 0
            local offX = x2 - x1
            local offY = y2 - y1
            w1:Animate({
                keyframes = {
                    [0]   = { translateX = offX, translateY = offY },
                    [0.9] = { translateX = -offX * 0.05, translateY = -offY * 0.05 },
                    [1]   = { translateX = 0, translateY = 0 },
                },
                duration = Config.ANIM.SWAP_DURATION,
                easing = "easeInOut",
                fillMode = "backwards",
                onComplete = onOneComplete,
            })
        end
    end

    -- 动画宝石2：数据已交换到(r2,c2)，widget 从旧位置(x1,y1)滑到新位置(x2,y2)
    if gem2 then
        local w2 = boardView_.getGemWidget(gem2.id)
        if w2 then
            totalAnims = totalAnims + 1
            w2:SetStyle({ left = x2, top = y2 })
            local offX = x1 - x2
            local offY = y1 - y2
            w2:Animate({
                keyframes = {
                    [0]   = { translateX = offX, translateY = offY },
                    [0.9] = { translateX = -offX * 0.05, translateY = -offY * 0.05 },
                    [1]   = { translateX = 0, translateY = 0 },
                },
                duration = Config.ANIM.SWAP_DURATION,
                easing = "easeInOut",
                fillMode = "backwards",
                onComplete = onOneComplete,
            })
        end
    end

    if totalAnims == 0 then
        if data.onComplete then data.onComplete() end
    end
end

-- ============================================================================
-- 无效交换动画
-- ============================================================================

--- 播放无效交换（抖动）
---@param data table { r1, c1, r2, c2 }
function BoardAnimator.playSwapFail(data)
    BoardAnimator.playSFX(Config.SFX.SWAP_FAIL)

    if not boardView_ then return end

    local BattleSceneManager = require("Battle.BattleSceneManager")
    local battle = BattleSceneManager.getActive()
    if not battle then return end

    local gem1 = battle.board:getGem(data.r1, data.c1)
    if gem1 then
        local w1 = boardView_.getGemWidget(gem1.id)
        if w1 then
            w1:Animate({
                keyframes = {
                    [0]    = { translateX = 0 },
                    [0.25] = { translateX = 3 },
                    [0.5]  = { translateX = -3 },
                    [0.75] = { translateX = 3 },
                    [1]    = { translateX = 0 },
                },
                duration = Config.ANIM.SWAP_FAIL_DURATION,
                easing = "linear",
            })
        end
    end
end

-- ============================================================================
-- 消除动画
-- ============================================================================

--- 播放消除动画（高亮 → 缩放消失）
---@param data table { matchedGems, combo, maxMatchLength, onComplete }
function BoardAnimator.playRemove(data)
    -- 选择音效
    local maxLen = data.maxMatchLength or 3
    if maxLen >= 5 then
        BoardAnimator.playSFX(Config.SFX.MATCH_5)
    elseif maxLen >= 4 then
        BoardAnimator.playSFX(Config.SFX.MATCH_4)
    else
        BoardAnimator.playSFX(Config.SFX.MATCH_3)
    end

    -- 播放 combo 音效
    local combo = data.combo or 0
    if combo == 2 then
        BoardAnimator.playSFX(Config.SFX.COMBO_X2)
    elseif combo == 3 then
        BoardAnimator.playSFX(Config.SFX.COMBO_X3)
    elseif combo == 4 then
        BoardAnimator.playSFX(Config.SFX.COMBO_X4)
    elseif combo >= 5 then
        BoardAnimator.playSFX(Config.SFX.COMBO_X5)
    end

    if not boardView_ or not data.matchedGems then
        if data.onComplete then data.onComplete() end
        return
    end

    -- 统计需要动画的宝石数
    local totalAnims = 0
    local animsComplete = 0

    local function onOneComplete()
        animsComplete = animsComplete + 1
        if animsComplete >= totalAnims then
            if data.onComplete then data.onComplete() end
        end
    end

    for gemId, info in pairs(data.matchedGems) do
        local w = boardView_.getGemWidget(gemId)
        if w then
            totalAnims = totalAnims + 1
            -- 高亮闪烁 → 缩放消失
            w:Animate({
                keyframes = {
                    [0]   = { opacity = 1, scale = 1 },
                    [0.3] = { opacity = 0.6, scale = 1.05 },
                    [1]   = { opacity = 0, scale = 0 },
                },
                duration = Config.ANIM.REMOVE_HIGHLIGHT + Config.ANIM.REMOVE_SCALE,
                easing = "easeInBack",
                fillMode = "forwards",
                onComplete = function()
                    boardView_.removeGemWidget(gemId)
                    onOneComplete()
                end,
            })
        end
    end

    if totalAnims == 0 then
        if data.onComplete then data.onComplete() end
    end
end

-- ============================================================================
-- 下落 + 填充动画
-- ============================================================================

--- 播放下落和填充动画
---@param data table { drops, newGems, onComplete }
function BoardAnimator.playDrop(data)
    if not boardView_ then
        if data.onComplete then data.onComplete() end
        return
    end

    local totalAnims = 0
    local animsComplete = 0

    local function onOneComplete()
        animsComplete = animsComplete + 1
        if animsComplete >= totalAnims then
            BoardAnimator.playSFX(Config.SFX.GEM_DROP)
            if data.onComplete then data.onComplete() end
        end
    end

    -- ===================================================================
    -- 注意：引擎 UI 的 onComplete 中对同一 widget 启动新动画会被
    -- BaseUpdate 的 self.animation_=nil 覆盖（引擎已知限制）。
    -- 因此所有效果必须合并到单个关键帧动画中，不能链式调用。
    -- ===================================================================

    -- 现有宝石下落（单次动画，含落地微弹）
    if data.drops then
        for _, drop in ipairs(data.drops) do
            local w = boardView_.getGemWidget(drop.gem.id)
            if w then
                totalAnims = totalAnims + 1
                local fromX, fromY = boardView_.getCellPosition(drop.fromRow, drop.fromCol)
                local toX, toY = boardView_.getCellPosition(drop.toRow, drop.toCol)
                local distance = drop.toRow - drop.fromRow
                local dropDur = math.min(distance * Config.ANIM.DROP_PER_CELL, Config.ANIM.DROP_MAX)
                local bounceDur = Config.ANIM.LANDING_BOUNCE
                local totalDur = dropDur + bounceDur
                -- 计算时间比例
                local dropEnd = dropDur / totalDur     -- 下落阶段结束点
                local bounceUp = dropEnd + bounceDur * 0.5 / totalDur
                -- CSS 设到终点
                w:SetStyle({ left = toX, top = toY })
                local offY = fromY - toY  -- 负值（从上方）
                w:Animate({
                    keyframes = {
                        [0]        = { translateY = offY },
                        [dropEnd]  = { translateY = 0 },
                        [bounceUp] = { translateY = -2 },
                        [1]        = { translateY = 0 },
                    },
                    duration = totalDur,
                    easing = "linear",
                    fillMode = "backwards",
                    onComplete = onOneComplete,
                })
            end
        end
    end

    -- 新宝石填充（单次动画：scale 出现 + translateY 下落 + 落地微弹）
    if data.newGems then
        for _, info in ipairs(data.newGems) do
            local w = boardView_.addGemWidget(info.gem)
            if w then
                totalAnims = totalAnims + 1
                local toX, toY = boardView_.getCellPosition(info.row, info.col)
                local cellTotal = Config.UI.GEM_SIZE + Config.UI.GEM_GAP
                local offY = (info.spawnRow - info.row) * cellTotal  -- 负值（从上方）
                local distance = info.row - info.spawnRow
                local enterDur = Config.ANIM.NEW_GEM_ENTER
                local dropDur = math.min(distance * Config.ANIM.DROP_PER_CELL, Config.ANIM.DROP_MAX)
                local bounceDur = Config.ANIM.LANDING_BOUNCE
                local totalDur = enterDur + dropDur + bounceDur
                -- 计算时间比例
                local enterEnd = enterDur / totalDur
                local dropEnd = (enterDur + dropDur) / totalDur
                local bounceUp = dropEnd + bounceDur * 0.5 / totalDur
                -- CSS 直接设到终点位置
                w:SetStyle({ left = toX, top = toY })
                w:Animate({
                    keyframes = {
                        [0]        = { scale = 0, translateY = offY },
                        [enterEnd] = { scale = 1, translateY = offY },
                        [dropEnd]  = { scale = 1, translateY = 0 },
                        [bounceUp] = { scale = 1, translateY = -2 },
                        [1]        = { scale = 1, translateY = 0 },
                    },
                    duration = totalDur,
                    easing = "linear",
                    fillMode = "backwards",
                    onComplete = onOneComplete,
                })
            end
        end
    end

    if totalAnims == 0 then
        if data.onComplete then data.onComplete() end
    end
end

return BoardAnimator
