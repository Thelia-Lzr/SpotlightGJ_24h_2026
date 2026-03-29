-- ============================================================================
-- Rogue/EventPool.lua - 事件池系统
-- 管理每章的事件卡牌池，支持抽卡、补位、Boss 出现规则
-- ============================================================================

local EventPool = {}
EventPool.__index = EventPool

-- 事件类型常量
EventPool.TYPE_BATTLE = "battle"
EventPool.TYPE_ELITE  = "elite"
EventPool.TYPE_SHOP   = "shop"
EventPool.TYPE_EVENT  = "event"
EventPool.TYPE_REST   = "rest"
EventPool.TYPE_BOSS   = "boss"

-- 事件类型显示信息
EventPool.TYPE_INFO = {
    battle = {
        label = "\u{6218}\u{6597}",    -- 战斗
        icon  = "\u{2694}\u{fe0f}",
        color = { 220, 70, 70, 255 },
        bgColor = { 100, 30, 30, 220 },
    },
    elite = {
        label = "\u{7cbe}\u{82f1}",    -- 精英
        icon  = "\u{1f480}",
        color = { 180, 80, 220, 255 },
        bgColor = { 70, 25, 90, 220 },
    },
    shop = {
        label = "\u{5546}\u{5e97}",    -- 商店
        icon  = "\u{1f6d2}",
        color = { 255, 200, 60, 255 },
        bgColor = { 90, 75, 20, 220 },
    },
    event = {
        label = "\u{4e8b}\u{4ef6}",    -- 事件
        icon  = "\u{2753}",
        color = { 60, 200, 220, 255 },
        bgColor = { 20, 70, 80, 220 },
    },
    rest = {
        label = "\u{4f11}\u{606f}",    -- 休息
        icon  = "\u{1f33f}",
        color = { 80, 200, 100, 255 },
        bgColor = { 25, 75, 35, 220 },
    },
    boss = {
        label = "BOSS",
        icon  = "\u{1f451}",
        color = { 255, 50, 50, 255 },
        bgColor = { 120, 15, 15, 220 },
    },
}

-- ============================================================================
-- 章节配置
-- ============================================================================

local CHAPTER_CONFIGS = {
    [1] = {
        name = "\u{8ff7}\u{96fe}\u{68ee}\u{6797}",  -- 迷雾森林
        totalEvents = 18,
        bossInLast = 5,
        background = "image/backgrounds/bg_jungle_day.png",
        enemies = {
            normal = { "Slime", "ManEaterFlower" },
            elite  = { "StoneGolem", "ManEaterFlower", "SilenceStoneGolem" },
        },
        bossId = "Elite_SilenceStoneGolem",
        -- 事件分布（不含 boss，boss 固定最后 5 张）
        distribution = {
            { type = "battle", count = 7 },
            { type = "elite",  count = 3 },
            { type = "shop",   count = 2 },
            { type = "event",  count = 3 },
            { type = "rest",   count = 2 },
        },
        -- 随机事件内容
        randomEvents = {
            {
                name = "\u{795e}\u{79d8}\u{65c5}\u{8005}",  -- 神秘旅者
                desc = "\u{4e00}\u{4f4d}\u{795e}\u{79d8}\u{65c5}\u{8005}\u{6321}\u{4f4f}\u{4e86}\u{4f60}\u{7684}\u{53bb}\u{8def}\u{2026}",
                choices = {
                    { text = "\u{4ea4}\u{6362}\u{4fe1}\u{606f}", effect = "gain_coins", value = 20 },
                    { text = "\u{8d60}\u{9001}\u{91d1}\u{5e01}", effect = "lose_coins_gain_hp", coinCost = 15, hpGain = 30 },
                    { text = "\u{79bb}\u{5f00}", effect = "nothing" },
                },
            },
            {
                name = "\u{53e4}\u{8001}\u{795e}\u{7960}",  -- 古老神祠
                desc = "\u{4e00}\u{5ea7}\u{53e4}\u{8001}\u{7684}\u{795e}\u{7960}\u{6563}\u{53d1}\u{7740}\u{5fae}\u{5149}\u{2026}",
                choices = {
                    { text = "\u{7948}\u{7977}", effect = "random_memento" },
                    { text = "\u{732e}\u{7956}", effect = "lose_hp_gain_coins", hpCost = 15, coinGain = 30 },
                    { text = "\u{79bb}\u{5f00}", effect = "nothing" },
                },
            },
            {
                name = "\u{8ff7}\u{8def}\u{7684}\u{7cbe}\u{7075}",  -- 迷路的精灵
                desc = "\u{4e00}\u{53ea}\u{53d7}\u{4f24}\u{7684}\u{7cbe}\u{7075}\u{5411}\u{4f60}\u{6c42}\u{52a9}\u{2026}",
                choices = {
                    { text = "\u{6cbb}\u{7597}\u{5b83}", effect = "gain_hp", value = 20 },
                    { text = "\u{4ea4}\u{6362}\u{5b9d}\u{7269}", effect = "gain_coins", value = 15 },
                    { text = "\u{79bb}\u{5f00}", effect = "nothing" },
                },
            },
        },
    },
    [2] = {
        name = "\u{5e7d}\u{6697}\u{6d1e}\u{7a74}",  -- 幽暗洞穴
        totalEvents = 14,
        bossInLast = 3,
        background = "image/backgrounds/bg_cave.png",
        enemies = {
            normal = { "Slime", "ManEaterFlower" },
            elite  = { "StoneGolem", "ManEaterFlower" },
        },
        distribution = {
            { type = "battle", count = 6 },
            { type = "elite",  count = 2 },
            { type = "shop",   count = 2 },
            { type = "event",  count = 2 },
            { type = "rest",   count = 1 },
        },
        randomEvents = {},
    },
}

-- 全局递增计数器，确保每张卡牌拥有唯一 ID（跨章节不重复）
local nextCardUid_ = 1

-- ============================================================================
-- 构造与初始化
-- ============================================================================

--- 创建事件池
---@param chapter number 章节编号
---@return table EventPool 实例
function EventPool.new(chapter)
    local self = setmetatable({}, EventPool)

    local config = CHAPTER_CONFIGS[chapter] or CHAPTER_CONFIGS[1]
    self.chapter      = chapter
    self.chapterName  = config.name
    self.totalEvents  = config.totalEvents
    self.bossInLast   = config.bossInLast
    self.background   = config.background
    self.config       = config

    -- 生成事件池
    self.pool     = {}   -- 未抽取的事件列表
    self.consumed = 0    -- 已消耗的事件数
    self:generatePool_()

    -- 当前 3 张可见卡牌
    self.visibleCards = {}
    self:drawInitialCards_()

    return self
end

--- 获取章节配置
---@param chapter number
---@return table|nil
function EventPool.getChapterConfig(chapter)
    return CHAPTER_CONFIGS[chapter]
end

-- ============================================================================
-- 事件池生成
-- ============================================================================

--- 生成事件池（内部）
function EventPool:generatePool_()
    self.pool = {}
    local config = self.config

    -- 1. 按分布生成非 Boss 事件
    for _, dist in ipairs(config.distribution) do
        for _ = 1, dist.count do
            local card = self:createCard_(dist.type)
            self.pool[#self.pool + 1] = card
        end
    end

    -- 2. 添加 1 个 Boss 事件
    self.pool[#self.pool + 1] = self:createCard_("boss")

    -- 3. 洗牌（但 Boss 固定在最后 bossInLast 张内）
    self:shuffleWithBossConstraint_()

    -- 4. 保证起始 3 张中包含"古老神祠"
    self:ensureShrineInOpening_()
end

--- 确保起始 3 张可见卡牌中包含一张"古老神祠"
function EventPool:ensureShrineInOpening_()
    -- 查找池中是否已有神祠卡
    local shrineIdx = nil
    for i, card in ipairs(self.pool) do
        if card.name == "\u{53e4}\u{8001}\u{795e}\u{7960}" then  -- 古老神祠
            shrineIdx = i
            break
        end
    end

    if shrineIdx and shrineIdx <= 3 then
        -- 已在前 3 张，无需处理
        return
    end

    if not shrineIdx then
        -- 神祠未被随机到，手动创建一张
        local shrineEvt = nil
        for _, evt in ipairs(self.config.randomEvents or {}) do
            if evt.name == "\u{53e4}\u{8001}\u{795e}\u{7960}" then
                shrineEvt = evt
                break
            end
        end
        if not shrineEvt then return end  -- 当前章节无神祠配置则跳过

        local uid = nextCardUid_
        nextCardUid_ = nextCardUid_ + 1
        local card = {
            type = "event",
            id   = string.format("evt_%d_%d", self.chapter, uid),
            name = shrineEvt.name,
            desc = shrineEvt.desc,
            eventData = shrineEvt,
        }
        -- 在前 3 张中找一个可替换的位置（优先替换普通战斗）
        local replaceIdx = nil
        for i = 1, math.min(3, #self.pool) do
            if self.pool[i].type == "battle" then
                replaceIdx = i
                break
            end
        end
        -- 没有战斗卡则替换第一个非 boss、非精英的
        if not replaceIdx then
            for i = 1, math.min(3, #self.pool) do
                if self.pool[i].type ~= "boss" and self.pool[i].type ~= "elite" then
                    replaceIdx = i
                    break
                end
            end
        end
        if replaceIdx then
            self.pool[replaceIdx] = card
        end
    else
        -- 神祠在后面，与前 3 张中一个非 boss/非精英卡交换
        local swapIdx = nil
        for i = 1, math.min(3, #self.pool) do
            if self.pool[i].type == "battle" then
                swapIdx = i
                break
            end
        end
        if not swapIdx then
            for i = 1, math.min(3, #self.pool) do
                if self.pool[i].type ~= "boss" and self.pool[i].type ~= "elite" then
                    swapIdx = i
                    break
                end
            end
        end
        if swapIdx then
            self.pool[swapIdx], self.pool[shrineIdx] = self.pool[shrineIdx], self.pool[swapIdx]
        end
    end
end

--- 创建事件卡牌
---@param eventType string 事件类型
---@return table card
function EventPool:createCard_(eventType)
    local uid = nextCardUid_
    nextCardUid_ = nextCardUid_ + 1
    local card = {
        type = eventType,
        id   = string.format("evt_%d_%d", self.chapter, uid),
    }

    if eventType == "battle" then
        -- 从普通敌人中随机选一个
        local normals = self.config.enemies.normal
        card.enemyId = normals[math.random(1, #normals)]
        card.name = self:getEnemyName_(card.enemyId)
        card.desc = string.format(
            "\u{4e00}\u{53ea} %s \u{6321}\u{4f4f}\u{4e86}\u{53bb}\u{8def}\u{ff01}",
            card.name)

    elseif eventType == "elite" then
        local elites = self.config.enemies.elite
        local baseId = elites[math.random(1, #elites)]
        card.enemyId = "Elite_" .. baseId
        card.name = "精英" .. self:getEnemyName_(baseId)
        card.desc = string.format(
            "强大的 %s 散发着威压！",
            card.name)

    elseif eventType == "shop" then
        card.name = "\u{65c5}\u{884c}\u{5546}\u{4eba}"  -- 旅行商人
        card.desc = "\u{4e00}\u{4f4d}\u{53cb}\u{597d}\u{7684}\u{5546}\u{4eba}\u{6446}\u{51fa}\u{4e86}\u{8d27}\u{7269}\u{3002}"

    elseif eventType == "event" then
        local events = self.config.randomEvents or {}
        if #events > 0 then
            local evt = events[math.random(1, #events)]
            card.name = evt.name
            card.desc = evt.desc
            card.eventData = evt
        else
            card.name = "\u{795e}\u{79d8}\u{4e8b}\u{4ef6}"
            card.desc = "\u{4e00}\u{4e2a}\u{795e}\u{79d8}\u{7684}\u{9047}\u{89c1}\u{2026}"
        end

    elseif eventType == "rest" then
        card.name = "\u{7bc1}\u{706b}\u{8425}\u{5730}"  -- 篝火营地
        card.desc = "\u{5728}\u{7bc1}\u{706b}\u{65c1}\u{4f11}\u{606f}\u{ff0c}\u{6062}\u{590d}\u{7cbe}\u{529b}\u{3002}"
        card.healAmount = 30

    elseif eventType == "boss" then
        card.name = "BOSS"
        card.desc = "\u{5f3a}\u{5927}\u{7684}\u{654c}\u{4eba}\u{6b63}\u{5728}\u{7b49}\u{5f85}\u{2026}"
        card.enemyId = self.config.bossId or "Elite_StoneGolem"
    end

    return card
end

--- 获取敌人名称
---@param enemyId string
---@return string
function EventPool:getEnemyName_(enemyId)
    local names = {
        Slime              = "\u{53f2}\u{83b1}\u{59c6}",
        StoneGolem         = "\u{77f3}\u{50cf}",
        ManEaterFlower     = "\u{98df}\u{4eba}\u{82b1}",
        Scarecrow          = "\u{7a3b}\u{8349}\u{4eba}",
        SilenceStoneGolem  = "\u{7981}\u{9b54}\u{77f3}\u{50cf}",
    }
    return names[enemyId] or enemyId
end

--- 洗牌（Boss 固定在最后 N 张内，精英只出现在后半段）
function EventPool:shuffleWithBossConstraint_()
    -- 分离 Boss、精英 和普通事件
    local normal = {}
    local elites = {}
    local boss = nil
    for _, card in ipairs(self.pool) do
        if card.type == "boss" then
            boss = card
        elseif card.type == "elite" then
            elites[#elites + 1] = card
        else
            normal[#normal + 1] = card
        end
    end

    -- Fisher-Yates 洗牌普通部分
    for i = #normal, 2, -1 do
        local j = math.random(1, i)
        normal[i], normal[j] = normal[j], normal[i]
    end

    -- 洗牌精英部分
    for i = #elites, 2, -1 do
        local j = math.random(1, i)
        elites[i], elites[j] = elites[j], elites[i]
    end

    -- 计算总数（不含 boss）
    local totalNonBoss = #normal + #elites
    -- 精英只出现在后半段：位置 >= halfPoint
    local halfPoint = math.floor(totalNonBoss / 2) + 1

    -- 构建非 Boss 序列：前半段放普通事件，后半段混入精英
    local ordered = {}
    -- 前半段：只放普通事件
    local frontCount = halfPoint - 1
    local ni = 1
    for _ = 1, math.min(frontCount, #normal) do
        ordered[#ordered + 1] = normal[ni]
        ni = ni + 1
    end

    -- 后半段：剩余普通 + 所有精英，混合后洗牌
    local backHalf = {}
    for i = ni, #normal do
        backHalf[#backHalf + 1] = normal[i]
    end
    for _, e in ipairs(elites) do
        backHalf[#backHalf + 1] = e
    end
    -- 洗牌后半段
    for i = #backHalf, 2, -1 do
        local j = math.random(1, i)
        backHalf[i], backHalf[j] = backHalf[j], backHalf[i]
    end
    for _, card in ipairs(backHalf) do
        ordered[#ordered + 1] = card
    end

    -- 插入 Boss（在最后 bossInLast 范围内随机位置）
    self.pool = {}
    local bossPos = #ordered + 1
    if self.bossInLast > 1 then
        local earliest = math.max(1, #ordered - self.bossInLast + 2)
        bossPos = math.random(earliest, #ordered + 1)
    end

    local oi = 1
    for i = 1, #ordered + 1 do
        if i == bossPos and boss then
            self.pool[#self.pool + 1] = boss
        else
            if oi <= #ordered then
                self.pool[#self.pool + 1] = ordered[oi]
                oi = oi + 1
            end
        end
    end
end

-- ============================================================================
-- 卡牌抽取与管理
-- ============================================================================

--- 初始抽取 3 张卡牌
function EventPool:drawInitialCards_()
    self.visibleCards = {}
    for _ = 1, 3 do
        self:drawOne_()
    end
end

--- 从池中抽取 1 张到可见卡牌
function EventPool:drawOne_()
    if #self.pool <= 0 then return end
    local card = table.remove(self.pool, 1)
    self.visibleCards[#self.visibleCards + 1] = card
end

--- 根据卡牌 ID 查找其在 visibleCards 中的索引
---@param cardId string 卡牌唯一 ID
---@return number|nil index 索引（1-based），未找到返回 nil
function EventPool:findCardIndexById(cardId)
    for i, card in ipairs(self.visibleCards) do
        if card.id == cardId then
            return i
        end
    end
    return nil
end

--- 通过 ID 选择一张卡牌执行
---@param cardId string 卡牌唯一 ID
---@return table|nil card 被选中的卡牌
function EventPool:selectCardById(cardId)
    local index = self:findCardIndexById(cardId)
    if not index then return nil end
    return self:selectCard(index)
end

--- 通过 ID 查看一张卡牌（不移除、不消耗）
---@param cardId string 卡牌唯一 ID
---@return table|nil card
function EventPool:peekCardById(cardId)
    local index = self:findCardIndexById(cardId)
    if not index then return nil end
    return self.visibleCards[index]
end

--- 通过 ID 使用遗忘之水跳过一张卡牌
---@param cardId string 卡牌唯一 ID
---@return boolean success
---@return string|nil reason 失败原因
function EventPool:skipCardById(cardId)
    local index = self:findCardIndexById(cardId)
    if not index then return false, "card_not_found" end
    return self:skipCard(index)
end

--- 选择一张卡牌执行（移除并补位）
---@param index number 卡牌在 visibleCards 中的索引（1-based）
---@return table|nil card 被选中的卡牌
function EventPool:selectCard(index)
    if index < 1 or index > #self.visibleCards then return nil end

    local card = table.remove(self.visibleCards, index)
    self.consumed = self.consumed + 1

    -- 补位
    self:drawOne_()

    -- 强制 Boss 出现规则：剩余 ≤ bossInLast 时确保 Boss 在可见卡中
    self:enforceBossVisibility_()

    return card
end

--- 使用遗忘之水跳过一张卡牌
---@param index number 卡牌索引
---@return boolean success
---@return string|nil reason 失败原因
function EventPool:skipCard(index)
    if index < 1 or index > #self.visibleCards then
        return false, "invalid_index"
    end

    local card = self.visibleCards[index]
    if card.type == "boss" then
        return false, "cannot_skip_boss"
    end

    table.remove(self.visibleCards, index)
    self.consumed = self.consumed + 1

    -- 补位
    self:drawOne_()
    self:enforceBossVisibility_()

    return true, nil
end

--- 强制 Boss 可见性检查
function EventPool:enforceBossVisibility_()
    local remaining = self:getRemainingCount()
    if remaining <= self.bossInLast then
        -- 检查 Boss 是否在可见卡中或池中
        local bossVisible = false
        for _, card in ipairs(self.visibleCards) do
            if card.type == "boss" then
                bossVisible = true
                break
            end
        end

        if not bossVisible then
            -- 从池中找到 Boss 并放入可见卡
            for i, card in ipairs(self.pool) do
                if card.type == "boss" then
                    table.remove(self.pool, i)
                    self.visibleCards[#self.visibleCards + 1] = card
                    break
                end
            end
        end
    end
end

--- 获取剩余事件总数
---@return number
function EventPool:getRemainingCount()
    return #self.pool + #self.visibleCards
end

--- 获取已消耗数
---@return number
function EventPool:getConsumedCount()
    return self.consumed
end

--- 检查当前章节是否完成（所有事件已消耗）
---@return boolean
function EventPool:isChapterComplete()
    return #self.visibleCards == 0 and #self.pool == 0
end

--- 获取可见卡牌列表
---@return table[]
function EventPool:getVisibleCards()
    return self.visibleCards
end

return EventPool
