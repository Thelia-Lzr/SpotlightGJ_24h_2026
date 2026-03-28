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
local MatchSolver  = require("Match3.MatchSolver")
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
end

function BattleSceneManager:unbindEvents_()
    if self.onPlayerSwap_ then
        EventBus.off("player_swap", self.onPlayerSwap_)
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
        -- 无更多匹配，回合结束
        self.isProcessing = false
        self.input:unlock()
        EventBus.emit("board_settled", { combo = self.combo })
        return
    end

    self.combo = self.combo + 1

    -- 标记匹配宝石
    MatchSolver.markMatches(self.board, matches)

    -- 获取匹配信息
    local maxLen = MatchSolver.getMaxMatchLength(matches)

    -- 收集所有被标记的宝石信息（用于动效）
    local matchedGems = {}
    for _, match in ipairs(matches) do
        for _, pos in ipairs(match.positions) do
            local gem = self.board:getGem(pos.row, pos.col)
            if gem then
                matchedGems[gem.id] = {
                    row = pos.row,
                    col = pos.col,
                    type = gem.type,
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

    -- 请求消除动画，完成后继续
    -- 注意：所有 onComplete 都必须 defer，防止 BaseUpdate 覆盖新动画
    EventBus.emit("request_remove_anim", {
        matchedGems = matchedGems,
        combo = self.combo,
        maxMatchLength = maxLen,
        onComplete = function()
            self:defer_(function()
                -- 从数据层移除宝石
                local removed = self.board:removeMarked()

                -- 下落
                local drops = self.board:applyGravity()

                -- 填充
                local newGems = self.board:fillEmpty()

                -- 请求下落+填充动画
                EventBus.emit("request_drop_anim", {
                    drops = drops,
                    newGems = newGems,
                    onComplete = function()
                        self:defer_(function()
                            -- 递归检查下一轮 cascade
                            self:startCascade_()
                        end)
                    end,
                })
            end)
        end,
    })
end

return BattleSceneManager
