-- ============================================================================
-- Rogue/RunManager.lua - 肉鸽 Run 管理器
-- 协调事件池、屏幕切换、战斗入口、奖励流程
-- 状态机：EVENT_SELECT → BATTLE / SHOP / REST / EVENT → REWARD → EVENT_SELECT
-- ============================================================================

local GameState  = require("Core.GameState")
local EventPool  = require("Rogue.EventPool")
local MementoData = require("Rogue.MementoData")

local RunManager = {}
RunManager.__index = RunManager

-- 运行状态
RunManager.STATE_EVENT_SELECT  = "event_select"   -- 事件选择界面
RunManager.STATE_BATTLE        = "battle"          -- 战斗中
RunManager.STATE_REWARD        = "reward"          -- 奖励选择
RunManager.STATE_SHOP          = "shop"            -- 商店
RunManager.STATE_REST          = "rest"            -- 休息
RunManager.STATE_RANDOM_EVENT  = "random_event"    -- 随机事件
RunManager.STATE_COIN_REWARD   = "coin_reward"     -- 仅金币奖励
RunManager.STATE_CHAPTER_CLEAR = "chapter_clear"   -- 章节通关
RunManager.STATE_GAME_OVER     = "game_over"       -- 游戏结束

-- 奖励概率
RunManager.MEMENTO_CHANCE      = 0.15              -- 15% 概率获得纪念品
RunManager.MEMENTO_GUARANTEE   = 3                 -- 每 3 场战斗必给纪念品

--- 创建 RunManager
---@param callbacks table 回调函数表 { onScreenChange, onBattleStart, ... }
---@return table
function RunManager.new(callbacks)
    local self = setmetatable({}, RunManager)

    self.callbacks = callbacks or {}
    self.state     = RunManager.STATE_EVENT_SELECT

    -- Run 数据
    self.chapter   = 1
    self.playerHp  = 250
    self.maxHp     = 250
    self.coins     = 0
    self.mementos  = {}       -- 已获取纪念品 id 列表
    self.maxMementoSlots = 3  -- 第一章 3 个槽位
    self.forgetWater = 1      -- 遗忘之水数量

    -- 事件池
    self.eventPool = nil

    -- 当前执行的事件卡
    self.currentCard = nil

    -- 统计
    self.battlesWon = 0
    self.totalDamage = 0

    -- 纪念品奖励计数：距上次获得纪念品已经过了几场战斗
    self.battlesSinceLastMemento = 0
    -- 最近一次金币奖励数额（供 UI 显示）
    self.lastCoinReward = 0

    return self
end

--- 开始新 Run
function RunManager:startRun()
    -- 重置状态
    self.chapter   = 1
    self.playerHp  = 250
    self.maxHp     = 250
    self.coins     = 0
    self.mementos  = {}
    self.maxMementoSlots = 3
    self.forgetWater = 1
    self.battlesWon = 0
    self.battlesSinceLastMemento = 0
    self.lastCoinReward = 0
    self.currentCard = nil

    -- 同步到 GameState
    GameState.resetForNewRun()

    -- 创建第一章事件池
    self.eventPool = EventPool.new(self.chapter)

    -- 切换到事件选择界面
    self:setState_(RunManager.STATE_EVENT_SELECT)

    print(string.format(
        "[RunManager] Run started: Chapter %d - %s",
        self.chapter, self.eventPool.chapterName))
end

--- 选择事件卡牌
---@param index number 卡牌索引（1-based）
function RunManager:selectCard(index)
    if self.state ~= RunManager.STATE_EVENT_SELECT then return end

    local card = self.eventPool:selectCard(index)
    if not card then return end

    self.currentCard = card
    print(string.format("[RunManager] Selected card: %s (%s)", card.name, card.type))

    -- 根据事件类型分发
    if card.type == EventPool.TYPE_BATTLE or card.type == EventPool.TYPE_ELITE then
        self:startBattle_(card)
    elseif card.type == EventPool.TYPE_BOSS then
        self:startBattle_(card)
    elseif card.type == EventPool.TYPE_SHOP then
        self:setState_(RunManager.STATE_SHOP)
    elseif card.type == EventPool.TYPE_REST then
        self:handleRest_(card)
    elseif card.type == EventPool.TYPE_EVENT then
        self:setState_(RunManager.STATE_RANDOM_EVENT)
    end
end

--- 使用遗忘之水跳过卡牌
---@param index number 卡牌索引
---@return boolean success
---@return string|nil reason
function RunManager:useForgetWater(index)
    if self.state ~= RunManager.STATE_EVENT_SELECT then
        return false, "wrong_state"
    end
    if self.forgetWater <= 0 then
        return false, "no_forget_water"
    end

    local success, reason = self.eventPool:skipCard(index)
    if success then
        self.forgetWater = self.forgetWater - 1
        self:notifyUpdate_()
        print(string.format("[RunManager] Used forget water, remaining: %d", self.forgetWater))
    end
    return success, reason
end

-- ============================================================================
-- 战斗流程
-- ============================================================================

--- 开始战斗
---@param card table 事件卡牌
function RunManager:startBattle_(card)
    self:setState_(RunManager.STATE_BATTLE)

    -- 通知外部启动战斗（由集成方实现）
    if self.callbacks.onBattleStart then
        self.callbacks.onBattleStart(card.enemyId, card.type == "elite" or card.type == "boss")
    end
end

--- 战斗结束回调（由外部调用）
---@param won boolean 是否胜利
---@param resultData table|nil 战斗结果数据
function RunManager:onBattleEnd(won, resultData)
    if self.state ~= RunManager.STATE_BATTLE then return end

    if won then
        self.battlesWon = self.battlesWon + 1

        -- 奖励金币（每场战斗都给）
        local coinReward = 10
        if self.currentCard then
            if self.currentCard.type == "elite" then
                coinReward = 20
            elseif self.currentCard.type == "boss" then
                coinReward = 30
            end
        end
        self.coins = self.coins + coinReward
        self.lastCoinReward = coinReward

        -- Boss 胜利 → 章节通关
        if self.currentCard and self.currentCard.type == "boss" then
            self:handleChapterClear_()
        else
            -- 判定是否给纪念品三选一
            self.battlesSinceLastMemento = self.battlesSinceLastMemento + 1
            local giveMemento = false

            if self.battlesSinceLastMemento >= RunManager.MEMENTO_GUARANTEE then
                -- 每 N 场必定给纪念品
                giveMemento = true
                print(string.format("[RunManager] Guaranteed memento! (%d battles since last)",
                    self.battlesSinceLastMemento))
            elseif math.random() < RunManager.MEMENTO_CHANCE then
                -- 15% 概率给纪念品
                giveMemento = true
                print(string.format("[RunManager] Lucky memento drop! (%.0f%% chance)",
                    RunManager.MEMENTO_CHANCE * 100))
            end

            if giveMemento then
                self.battlesSinceLastMemento = 0
                self:setState_(RunManager.STATE_REWARD)
            else
                -- 仅金币奖励
                print(string.format("[RunManager] Coin reward only: +%d coins (next memento in %d battles max)",
                    coinReward, RunManager.MEMENTO_GUARANTEE - self.battlesSinceLastMemento))
                self:setState_(RunManager.STATE_COIN_REWARD)
            end
        end
    else
        -- 战斗失败 → 游戏结束
        self:setState_(RunManager.STATE_GAME_OVER)
    end
end

-- ============================================================================
-- 奖励流程
-- ============================================================================

--- 生成奖励选项（3 个纪念品）
---@return table[] 纪念品数据列表
function RunManager:generateRewardOptions()
    local excludeIds = {}
    for _, m in ipairs(self.mementos) do
        excludeIds[#excludeIds + 1] = m.id
    end
    return MementoData.drawRandom(3, excludeIds)
end

--- 选择纪念品奖励
---@param memento table 纪念品数据
---@param replaceIndex number|nil 替换已有纪念品的索引（栏满时）
function RunManager:selectReward(memento, replaceIndex)
    if #self.mementos >= self.maxMementoSlots then
        -- 栏满，必须替换
        if replaceIndex and replaceIndex >= 1 and replaceIndex <= #self.mementos then
            print(string.format("[RunManager] Replaced memento: %s -> %s",
                self.mementos[replaceIndex].name, memento.name))
            self.mementos[replaceIndex] = memento
        else
            print("[RunManager] Slots full, reward skipped")
        end
    else
        -- 直接添加
        self.mementos[#self.mementos + 1] = memento
        print(string.format("[RunManager] Gained memento: %s (%d/%d)",
            memento.name, #self.mementos, self.maxMementoSlots))
    end

    -- 应用即时效果（如 stat boost）
    self:applyMementoEffect_(memento)

    -- 返回事件选择
    self:returnToEventSelect_()
end

--- 跳过奖励
function RunManager:skipReward()
    print("[RunManager] Reward skipped")
    self:returnToEventSelect_()
end

--- 应用纪念品效果
---@param memento table
function RunManager:applyMementoEffect_(memento)
    local e = memento.effect
    if not e then return end

    if e.type == "stat_boost" then
        if e.stat == "HP" then
            self.maxHp = self.maxHp + e.value
            self.playerHp = self.playerHp + e.value  -- 获得时也恢复
        end
        -- 其他 stat 通过 GameState 或 CombatState 在战斗开始时应用
    end
end

-- ============================================================================
-- 休息 / 商店 / 随机事件
-- ============================================================================

--- 处理休息事件
---@param card table
function RunManager:handleRest_(card)
    local healAmount = card.healAmount or 30
    local oldHp = self.playerHp
    self.playerHp = math.min(self.maxHp, self.playerHp + healAmount)
    local healed = self.playerHp - oldHp

    print(string.format("[RunManager] Rest: healed %d HP (%d -> %d)",
        healed, oldHp, self.playerHp))

    -- 直接返回事件选择（不进入 reward）
    self:returnToEventSelect_()
end

--- 处理商店购买
---@param itemId string 商品 ID
---@param cost number 花费
---@return boolean success
function RunManager:shopBuy(itemId, cost)
    if self.coins < cost then return false end
    self.coins = self.coins - cost
    -- 具体商品效果（扩展点）
    self:notifyUpdate_()
    return true
end

--- 离开商店
function RunManager:leaveShop()
    self:returnToEventSelect_()
end

--- 处理随机事件选择
---@param choiceIndex number 选项索引
function RunManager:handleEventChoice(choiceIndex)
    local card = self.currentCard
    if not card or not card.eventData then
        self:returnToEventSelect_()
        return
    end

    local choices = card.eventData.choices or {}
    local choice = choices[choiceIndex]
    if not choice then
        self:returnToEventSelect_()
        return
    end

    -- 处理效果
    local effect = choice.effect
    if effect == "gain_coins" then
        self.coins = self.coins + (choice.value or 0)
    elseif effect == "lose_coins_gain_hp" then
        if self.coins >= (choice.coinCost or 0) then
            self.coins = self.coins - choice.coinCost
            self.playerHp = math.min(self.maxHp, self.playerHp + (choice.hpGain or 0))
        end
    elseif effect == "lose_hp_gain_coins" then
        self.playerHp = math.max(1, self.playerHp - (choice.hpCost or 0))
        self.coins = self.coins + (choice.coinGain or 0)
    elseif effect == "random_memento" then
        -- 给一个随机纪念品（进入奖励选择）
        self:setState_(RunManager.STATE_REWARD)
        return
    end

    print(string.format("[RunManager] Event choice: %s -> %s", choice.text, effect))
    self:returnToEventSelect_()
end

-- ============================================================================
-- 章节流转
-- ============================================================================

--- 章节通关
function RunManager:handleChapterClear_()
    self.chapter = self.chapter + 1

    -- 增加纪念品栏位
    if self.chapter == 2 then
        self.maxMementoSlots = 4
    elseif self.chapter >= 3 then
        self.maxMementoSlots = 5
    end

    -- 检查是否通关全部章节
    if self.chapter > 3 then
        self:setState_(RunManager.STATE_GAME_OVER)
        print("[RunManager] Game Complete! All chapters cleared!")
        return
    end

    -- 创建下一章事件池
    self.eventPool = EventPool.new(self.chapter)
    GameState.advanceChapter(self.eventPool.totalEvents)

    self:setState_(RunManager.STATE_CHAPTER_CLEAR)
    print(string.format("[RunManager] Chapter %d: %s",
        self.chapter, self.eventPool.chapterName))
end

--- 确认章节通关，进入下一章
function RunManager:confirmChapterClear()
    self:setState_(RunManager.STATE_EVENT_SELECT)
end

-- ============================================================================
-- 状态管理
-- ============================================================================

--- 切换状态
---@param newState string
function RunManager:setState_(newState)
    local oldState = self.state
    self.state = newState

    if self.callbacks.onStateChange then
        self.callbacks.onStateChange(newState, oldState)
    end
end

--- 返回事件选择界面
function RunManager:returnToEventSelect_()
    self.currentCard = nil

    -- 检查事件池是否已空
    if self.eventPool:isChapterComplete() then
        self:handleChapterClear_()
    else
        self:setState_(RunManager.STATE_EVENT_SELECT)
    end
end

--- 通知数据更新（HP/金币等）
function RunManager:notifyUpdate_()
    if self.callbacks.onDataUpdate then
        self.callbacks.onDataUpdate()
    end
end

--- 获取当前运行数据快照（供 UI 显示）
---@return table
function RunManager:getSnapshot()
    return {
        chapter     = self.chapter,
        chapterName = self.eventPool and self.eventPool.chapterName or "",
        playerHp    = self.playerHp,
        maxHp       = self.maxHp,
        coins       = self.coins,
        mementos    = self.mementos,
        maxSlots    = self.maxMementoSlots,
        forgetWater = self.forgetWater,
        consumed    = self.eventPool and self.eventPool:getConsumedCount() or 0,
        total       = self.eventPool and self.eventPool.totalEvents or 0,
        remaining   = self.eventPool and self.eventPool:getRemainingCount() or 0,
        visibleCards = self.eventPool and self.eventPool:getVisibleCards() or {},
        state       = self.state,
        battlesWon  = self.battlesWon,
        lastCoinReward = self.lastCoinReward,
        battlesSinceLastMemento = self.battlesSinceLastMemento,
    }
end

return RunManager
