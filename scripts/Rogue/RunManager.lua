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
    self.forgetWater = 2   -- 开局2瓶遗忘之水

    -- 商店购买的永久属性加成（不占纪念品栏位）
    self.shopStatBoosts = { ATK = 0, DEF = 0, MAG = 0 }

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
    -- 奖励来源标记（供 UI 显示不同标题）
    self.rewardSource = "battle"  -- "battle" / "shrine" / "event"

    -- 商店商品列表：按卡片 ID 索引，每个商店卡独立商品
    self.shopItemsMap = {}
    -- 当前商店的商品列表引用（兼容外部读取 self.shopItems）
    self.shopItems = {}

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
    self.forgetWater = 2   -- 开局2瓶遗忘之水
    self.shopStatBoosts = { ATK = 0, DEF = 0, MAG = 0 }
    self.battlesWon = 0
    self.battlesSinceLastMemento = 0
    self.lastCoinReward = 0
    self.currentCard = nil
    self.shopItemsMap = {}
    self.shopItems = {}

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

--- 通过 ID 选择事件卡牌（推荐，避免重复卡牌的索引歧义）
---@param cardId string 卡牌唯一 ID
function RunManager:selectCardById(cardId)
    if self.state ~= RunManager.STATE_EVENT_SELECT then return end

    -- 商店卡：先 peek 不移除，进入商店后暂离可反复进入
    local peeked = self.eventPool:peekCardById(cardId)
    if peeked and peeked.type == EventPool.TYPE_SHOP then
        self.currentCard = peeked
        self.currentShopCardId = cardId
        print(string.format("[RunManager] Peek shop card by id(%s): %s", cardId, peeked.name))
        self:enterShop()
        return
    end

    -- 非商店卡：正常选择（移除并消耗）
    local card = self.eventPool:selectCardById(cardId)
    if not card then return end

    self.currentCard = card
    print(string.format("[RunManager] Selected card by id(%s): %s (%s)", cardId, card.name, card.type))

    -- 根据事件类型分发
    if card.type == EventPool.TYPE_BATTLE or card.type == EventPool.TYPE_ELITE then
        self:startBattle_(card)
    elseif card.type == EventPool.TYPE_BOSS then
        self:startBattle_(card)
    elseif card.type == EventPool.TYPE_REST then
        self:handleRest_(card)
    elseif card.type == EventPool.TYPE_EVENT then
        self:setState_(RunManager.STATE_RANDOM_EVENT)
    end
end

--- 选择事件卡牌（保留兼容，内部仍可用）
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
        self:enterShop()
    elseif card.type == EventPool.TYPE_REST then
        self:handleRest_(card)
    elseif card.type == EventPool.TYPE_EVENT then
        self:setState_(RunManager.STATE_RANDOM_EVENT)
    end
end

--- 通过 ID 使用遗忘之水跳过卡牌（推荐）
---@param cardId string 卡牌唯一 ID
---@return boolean success
---@return string|nil reason
function RunManager:useForgetWaterById(cardId)
    if self.state ~= RunManager.STATE_EVENT_SELECT then
        return false, "wrong_state"
    end
    if self.forgetWater <= 0 then
        return false, "no_forget_water"
    end

    local success, reason = self.eventPool:skipCardById(cardId)
    if success then
        self.forgetWater = self.forgetWater - 1
        self:notifyUpdate_()
        print(string.format("[RunManager] Used forget water by id(%s), remaining: %d", cardId, self.forgetWater))
    end
    return success, reason
end

--- 使用遗忘之水跳过卡牌（保留兼容）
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
        self.callbacks.onBattleStart(card.enemyId, card.type == "elite" or card.type == "boss", card.type)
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
                self.rewardSource = "battle"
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

--- 选择纪念品奖励（三选一 + 超限丢弃模式）
---@param memento table 纪念品数据
---@param discardIndex number|nil 丢弃的纪念品索引：nil=无需丢弃直接获得，-1=丢弃新获得的（等于放弃），1~N=丢弃已有的第N个
function RunManager:selectReward(memento, discardIndex)
    if discardIndex == nil then
        -- 栏未满，直接添加
        self.mementos[#self.mementos + 1] = memento
        print(string.format("[RunManager] Gained memento: %s (%d/%d)",
            memento.name, #self.mementos, self.maxMementoSlots))
        -- 应用即时效果
        self:applyMementoEffect_(memento)

    elseif discardIndex == -1 then
        -- 玩家选择丢弃新获得的纪念品（等于放弃这次奖励）
        print(string.format("[RunManager] Discarded new memento: %s (kept all existing)",
            memento.name))
        -- 不添加，不应用效果

    elseif discardIndex >= 1 and discardIndex <= #self.mementos then
        -- 丢弃已有的第 discardIndex 个，然后添加新的
        local discarded = self.mementos[discardIndex]
        print(string.format("[RunManager] Discarded memento: %s, gained: %s",
            discarded.name, memento.name))

        -- 移除旧纪念品的即时效果（如 stat_boost）
        self:removeMementoEffect_(discarded)

        -- 替换
        self.mementos[discardIndex] = memento

        -- 应用新纪念品的即时效果
        self:applyMementoEffect_(memento)
    else
        print("[RunManager] Invalid discard index, reward skipped")
    end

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

--- 移除纪念品即时效果（丢弃时回退）
---@param memento table
function RunManager:removeMementoEffect_(memento)
    local e = memento.effect
    if not e then return end

    if e.type == "stat_boost" then
        if e.stat == "HP" then
            self.maxHp = math.max(1, self.maxHp - e.value)
            self.playerHp = math.min(self.playerHp, self.maxHp)
        end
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

-- ============================================================================
-- 商店系统
-- ============================================================================

-- 属性名列表
local STAT_TYPES = { "ATK", "DEF", "MAG" }
local STAT_ICONS = {
    ATK = "\u{2694}\u{fe0f}",
    DEF = "\u{1f6e1}\u{fe0f}",
    MAG = "\u{1f52e}",
}
local STAT_NAMES = {
    ATK = "\u{653b}\u{51fb}\u{529b}",
    DEF = "\u{9632}\u{5fa1}\u{529b}",
    MAG = "\u{9b54}\u{6cd5}\u{529b}",
}

--- 获取玩家拥有的商店折扣（来自 shop_discount 纪念品）
---@return number discount 折扣比例（0~1），0 表示无折扣
function RunManager:getShopDiscount_()
    local discount = 0
    for _, m in ipairs(self.mementos) do
        if m.effect and m.effect.type == "shop_discount" then
            discount = discount + (m.effect.percent or 0)
        end
    end
    return math.min(discount, 0.5)  -- 上限 50%
end

--- 应用折扣到价格
---@param basePrice number
---@return number
function RunManager:applyDiscount_(basePrice)
    local discount = self:getShopDiscount_()
    return math.max(1, math.floor(basePrice * (1 - discount)))
end

--- 检查玩家是否持有 merchant_mark（商人印记）
---@return number healAmount 进入商店恢复的 HP，0 表示无
function RunManager:getShopHealAmount_()
    local total = 0
    for _, m in ipairs(self.mementos) do
        if m.effect and m.effect.type == "shop_heal" then
            total = total + (m.effect.value or 0)
        end
    end
    return total
end

--- 生成商店商品列表
---@return table[] shopItems
function RunManager:generateShopItems_()
    local items = {}

    -- ① 属性提升 x2（随机选属性和值）
    -- 第一个：+1，花 10 金
    local stat1 = STAT_TYPES[math.random(1, #STAT_TYPES)]
    items[#items + 1] = {
        shopType  = "stat",
        name      = string.format("%s +1", STAT_NAMES[stat1]),
        desc      = string.format("%s %s +1", STAT_ICONS[stat1], STAT_NAMES[stat1]),
        icon      = STAT_ICONS[stat1],
        statType  = stat1,
        statValue = 1,
        price     = self:applyDiscount_(10),
        sold      = false,
    }
    -- 第二个：+2，花 15 金
    local stat2 = STAT_TYPES[math.random(1, #STAT_TYPES)]
    items[#items + 1] = {
        shopType  = "stat",
        name      = string.format("%s +2", STAT_NAMES[stat2]),
        desc      = string.format("%s %s +2", STAT_ICONS[stat2], STAT_NAMES[stat2]),
        icon      = STAT_ICONS[stat2],
        statType  = stat2,
        statValue = 2,
        price     = self:applyDiscount_(15),
        sold      = false,
    }

    -- ② 随机纪念品 x1
    local excludeIds = {}
    for _, m in ipairs(self.mementos) do
        excludeIds[#excludeIds + 1] = m.id
    end
    local mementoOptions = MementoData.drawRandom(1, excludeIds)
    if #mementoOptions > 0 then
        local mem = mementoOptions[1]
        -- 售价 = value 的 50%~100%
        local minPrice = math.floor(mem.value * 0.5)
        local maxPrice = mem.value
        local basePrice = math.random(minPrice, maxPrice)
        items[#items + 1] = {
            shopType  = "memento",
            name      = mem.name,
            desc      = mem.desc,
            icon      = mem.icon or "\u{1f4e6}",
            memento   = mem,
            rarity    = mem.rarity,
            price     = self:applyDiscount_(basePrice),
            sold      = false,
        }
    end

    -- ③ 遗忘之水 1~3 瓶（每瓶独立售卖，售价 3~7）
    local waterCount = math.random(1, 3)
    for w = 1, waterCount do
        local waterPrice = math.random(3, 7)
        items[#items + 1] = {
            shopType  = "water",
            name      = "\u{9057}\u{5fd8}\u{4e4b}\u{6c34}",
            desc      = "\u{53ef}\u{8df3}\u{8fc7}\u{4e00}\u{5f20}\u{4e8b}\u{4ef6}\u{5361}\u{7247}",
            icon      = "\u{1f4a7}",
            waterAmount = 1,
            price     = self:applyDiscount_(waterPrice),
            sold      = false,
        }
    end

    return items
end

--- 进入商店时调用（生成商品 + 应用商人印记恢复）
function RunManager:enterShop()
    local cardId = self.currentShopCardId or "_default"

    -- 首次进入该商店卡才生成商品，暂离后重进保留已有商品
    if not self.shopItemsMap[cardId] or #self.shopItemsMap[cardId] == 0 then
        self.shopItemsMap[cardId] = self:generateShopItems_()

        -- 商人印记：仅首次进入商店恢复 HP
        local shopHeal = self:getShopHealAmount_()
        if shopHeal > 0 then
            local oldHp = self.playerHp
            self.playerHp = math.min(self.maxHp, self.playerHp + shopHeal)
            local healed = self.playerHp - oldHp
            if healed > 0 then
                print(string.format("[RunManager] Merchant mark healed %d HP", healed))
            end
        end
    end

    -- 将当前商店卡的商品列表设为活跃引用
    self.shopItems = self.shopItemsMap[cardId]

    self:setState_(RunManager.STATE_SHOP)
end

--- 购买商品
---@param itemIndex number 商品索引（1-based）
---@return boolean success
---@return string|nil message 提示消息
function RunManager:shopBuyItem(itemIndex)
    local item = self.shopItems[itemIndex]
    if not item then return false, "\u{5546}\u{54c1}\u{4e0d}\u{5b58}\u{5728}" end
    if item.sold then return false, "\u{5df2}\u{552e}\u{51fa}" end
    if self.coins < item.price then return false, "\u{91d1}\u{5e01}\u{4e0d}\u{8db3}" end

    -- 扣费
    self.coins = self.coins - item.price
    item.sold = true

    -- 应用效果
    if item.shopType == "stat" then
        -- 属性提升：立即生效，永久保存（不占纪念品栏位）
        if item.statType == "HP" then
            -- HP 直接修改 RunManager 的 maxHp/playerHp
            self.maxHp = self.maxHp + item.statValue
            self.playerHp = self.playerHp + item.statValue
        else
            -- ATK/DEF/MAG 累积到 shopStatBoosts，战斗开始时应用
            self.shopStatBoosts[item.statType] = (self.shopStatBoosts[item.statType] or 0) + item.statValue
        end
        print(string.format("[RunManager] Shop: bought %s +%d for %d coins (total shop boost: %s=%d)",
            item.statType, item.statValue, item.price,
            item.statType, item.statType == "HP" and self.maxHp or (self.shopStatBoosts[item.statType] or 0)))
        return true, string.format("%s +%d\u{ff01}", STAT_NAMES[item.statType], item.statValue)

    elseif item.shopType == "memento" then
        -- 纪念品：检查栏位
        if #self.mementos >= self.maxMementoSlots then
            -- 退费，标记未售出
            self.coins = self.coins + item.price
            item.sold = false
            return false, "\u{7eaa}\u{5ff5}\u{54c1}\u{680f}\u{5df2}\u{6ee1}\u{ff0c}\u{8bf7}\u{5148}\u{4e22}\u{5f03}\u{4e00}\u{4e2a}"
        end
        local mem = item.memento
        self.mementos[#self.mementos + 1] = mem
        self:applyMementoEffect_(mem)
        print(string.format("[RunManager] Shop: bought memento [%s] for %d coins",
            mem.name, item.price))
        return true, string.format("\u{83b7}\u{5f97}\u{7eaa}\u{5ff5}\u{54c1}: %s", mem.name)

    elseif item.shopType == "water" then
        self.forgetWater = self.forgetWater + (item.waterAmount or 1)
        self:notifyUpdate_()
        print(string.format("[RunManager] Shop: bought forget water x%d for %d coins, total: %d",
            item.waterAmount or 1, item.price, self.forgetWater))
        return true, string.format("\u{9057}\u{5fd8}\u{4e4b}\u{6c34} +%d\u{ff08}\u{5171} %d\u{ff09}",
            item.waterAmount or 1, self.forgetWater)
    end

    return false, "\u{672a}\u{77e5}\u{5546}\u{54c1}\u{7c7b}\u{578b}"
end

--- 暂离商店（保留商品，卡片留在地图上可再次进入）
function RunManager:leaveShop()
    -- 不清空 shopItems，下次进入保留
    self:returnToEventSelect_()
end

--- 永久离开商店（消耗商店卡片，清空商品）
function RunManager:dismissShopCard()
    local cardId = self.currentShopCardId
    if cardId then
        -- 正式从事件池移除
        self.eventPool:selectCardById(cardId)
        -- 清除该商店卡的商品数据
        self.shopItemsMap[cardId] = nil
        self.currentShopCardId = nil
    end
    self.shopItems = {}
    self.currentCard = nil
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
    elseif effect == "gain_hp" then
        self.playerHp = math.min(self.maxHp, self.playerHp + (choice.value or 0))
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
        -- 根据事件卡判断来源（神祠 / 其他事件）
        local cardName = self.currentCard and self.currentCard.name or ""
        if cardName:find("神祠") or cardName:find("祈祷") then
            self.rewardSource = "shrine"
        else
            self.rewardSource = "event"
        end
        self:setState_(RunManager.STATE_REWARD)
        return
    end

    print(string.format("[RunManager] Event choice: %s -> %s", choice.text, effect))
    self:returnToEventSelect_()
end

-- ============================================================================
-- 章节流转
-- ============================================================================

--- 章节通关（第1章为最终章，打赢 Boss 即通关游戏）
function RunManager:handleChapterClear_()
    self:setState_(RunManager.STATE_CHAPTER_CLEAR)
    print("[RunManager] Game Complete! Boss defeated, game cleared!")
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
        shopStatBoosts = self.shopStatBoosts,
        consumed    = self.eventPool and self.eventPool:getConsumedCount() or 0,
        total       = self.eventPool and self.eventPool.totalEvents or 0,
        remaining   = self.eventPool and self.eventPool:getRemainingCount() or 0,
        visibleCards = self.eventPool and self.eventPool:getVisibleCards() or {},
        state       = self.state,
        battlesWon  = self.battlesWon,
        lastCoinReward = self.lastCoinReward,
        battlesSinceLastMemento = self.battlesSinceLastMemento,
        rewardSource = self.rewardSource,
    }
end

return RunManager
