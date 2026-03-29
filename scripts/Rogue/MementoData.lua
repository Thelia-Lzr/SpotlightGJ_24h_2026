-- ============================================================================
-- Rogue/MementoData.lua - 纪念品（遗物/强化）数据定义
-- 从 Mementos/_registry.lua 加载所有纪念品模块
-- ============================================================================

local MementoData = {}

--- 纪念品品质
MementoData.RARITY = {
    COMMON    = "common",     -- 普通（铜色）
    UNCOMMON  = "uncommon",   -- 稀有（银色）
    RARE      = "rare",       -- 史诗（金色）
    LEGENDARY = "legendary",  -- 传说（紫色）
}

--- 品质对应颜色
MementoData.RARITY_COLORS = {
    common    = { 180, 140, 100, 255 },   -- 铜色
    uncommon  = { 160, 180, 210, 255 },   -- 银色
    rare      = { 255, 200, 60, 255 },    -- 金色
    legendary = { 200, 120, 255, 255 },   -- 紫色
}

--- 品质对应中文名
MementoData.RARITY_NAMES = {
    common    = "普通",
    uncommon  = "稀有",
    rare      = "史诗",
    legendary = "传说",
}

--- 品质对应背景色
MementoData.RARITY_BG = {
    common    = { 80, 65, 50, 200 },
    uncommon  = { 50, 60, 80, 200 },
    rare      = { 80, 65, 30, 200 },
    legendary = { 70, 40, 90, 200 },
}

-- ============================================================================
-- 从注册表加载纪念品池
-- ============================================================================

local Registry = require("Rogue.Mementos._registry")

---@type table[]
MementoData.POOL = Registry.loadAll()

-- 构建 id → memento 索引
local idIndex_ = {}
for _, m in ipairs(MementoData.POOL) do
    idIndex_[m.id] = m
end

--- 根据 id 获取纪念品数据
---@param id string
---@return table|nil
function MementoData.getById(id)
    return idIndex_[id]
end

--- 从池中随机抽取 N 个不重复的纪念品（排除已有的）
---@param count number 抽取数量
---@param excludeIds table|nil 排除的 id 列表
---@return table[] 纪念品数据列表
function MementoData.drawRandom(count, excludeIds)
    -- 构建排除集合
    local excluded = {}
    if excludeIds then
        for _, id in ipairs(excludeIds) do
            excluded[id] = true
        end
    end

    -- 筛选可用
    local available = {}
    for _, m in ipairs(MementoData.POOL) do
        if not excluded[m.id] then
            available[#available + 1] = m
        end
    end

    -- Fisher-Yates 洗牌
    for i = #available, 2, -1 do
        local j = math.random(1, i)
        available[i], available[j] = available[j], available[i]
    end

    -- 取前 count 个
    local result = {}
    for i = 1, math.min(count, #available) do
        result[#result + 1] = available[i]
    end

    return result
end

return MementoData
