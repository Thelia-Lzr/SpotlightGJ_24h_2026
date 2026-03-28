-- ============================================================================
-- Rogue/MementoData.lua - 纪念品（遗物/强化）数据定义
-- 定义所有可获取的肉鸽纪念品及其效果
-- ============================================================================

local MementoData = {}

--- 纪念品品质
MementoData.RARITY = {
    COMMON   = "common",    -- 普通（铜色）
    UNCOMMON = "uncommon",  -- 稀有（银色）
    RARE     = "rare",      -- 史诗（金色）
}

--- 品质对应颜色
MementoData.RARITY_COLORS = {
    common   = { 180, 140, 100, 255 },   -- 铜色
    uncommon = { 160, 180, 210, 255 },   -- 银色
    rare     = { 255, 200, 60, 255 },    -- 金色
}

--- 品质对应中文名
MementoData.RARITY_NAMES = {
    common   = "\u{666e}\u{901a}",    -- 普通
    uncommon = "\u{7a00}\u{6709}",    -- 稀有
    rare     = "\u{53f2}\u{8bd7}",    -- 史诗
}

--- 品质对应背景色
MementoData.RARITY_BG = {
    common   = { 80, 65, 50, 200 },
    uncommon = { 50, 60, 80, 200 },
    rare     = { 80, 65, 30, 200 },
}

-- ============================================================================
-- 纪念品池（第一章可用）
-- ============================================================================

---@type table[]
MementoData.POOL = {
    -- ===== 普通（基础数值强化） =====
    {
        id       = "sharp_blade",
        name     = "\u{950b}\u{9510}\u{4e4b}\u{5203}",  -- 锋锐之刃
        desc     = "ATK +2",
        icon     = "\u{2694}\u{fe0f}",
        rarity   = "common",
        category = "stat",
        effect   = { type = "stat_boost", stat = "ATK", value = 2 },
    },
    {
        id       = "tough_charm",
        name     = "\u{575a}\u{97e7}\u{62a4}\u{7b26}",  -- 坚韧护符
        desc     = "\u{6700}\u{5927} HP +20",
        icon     = "\u{2764}\u{fe0f}",
        rarity   = "common",
        category = "stat",
        effect   = { type = "stat_boost", stat = "HP", value = 20 },
    },
    {
        id       = "magic_lens",
        name     = "\u{9b54}\u{529b}\u{900f}\u{955c}",  -- 魔力透镜
        desc     = "MAG +2",
        icon     = "\u{1f52e}",
        rarity   = "common",
        category = "stat",
        effect   = { type = "stat_boost", stat = "MAG", value = 2 },
    },
    {
        id       = "iron_heart",
        name     = "\u{94c1}\u{58c1}\u{4e4b}\u{5fc3}",  -- 铁壁之心
        desc     = "DEF +2",
        icon     = "\u{1f6e1}\u{fe0f}",
        rarity   = "common",
        category = "stat",
        effect   = { type = "stat_boost", stat = "DEF", value = 2 },
    },

    -- ===== 稀有（宝石/战斗效果） =====
    {
        id       = "flame_mark",
        name     = "\u{70c8}\u{7130}\u{5370}\u{8bb0}",  -- 烈焰印记
        desc     = "\u{653b}\u{51fb}\u{5b9d}\u{77f3}\u{6d88}\u{9664}\u{65f6}\u{989d}\u{5916}\u{9020}\u{6210} 1 \u{70b9}\u{7070}\u{70e7}\u{4f24}\u{5bb3}",
        icon     = "\u{1f525}",
        rarity   = "uncommon",
        category = "gem_effect",
        effect   = { type = "gem_bonus_damage", gemType = "attack", value = 1 },
    },
    {
        id       = "regen_seed",
        name     = "\u{56de}\u{751f}\u{4e4b}\u{79cd}",  -- 回生之种
        desc     = "\u{6bcf}\u{56de}\u{5408}\u{7ed3}\u{675f}\u{6062}\u{590d} 3 HP",
        icon     = "\u{1f331}",
        rarity   = "uncommon",
        category = "sustain",
        effect   = { type = "turn_end_heal", value = 3 },
    },
    {
        id       = "charge_crystal",
        name     = "\u{84c4}\u{529b}\u{6c34}\u{6676}",  -- 蓄力水晶
        desc     = "\u{6bcf}\u{56de}\u{5408}\u{6218}\u{6280}\u{5145}\u{80fd} +1",
        icon     = "\u{1f48e}",
        rarity   = "uncommon",
        category = "skill",
        effect   = { type = "turn_charge_bonus", value = 1 },
    },
    {
        id       = "antidote_vial",
        name     = "\u{6bd2}\u{6297}\u{836f}\u{5242}",  -- 毒抗药剂
        desc     = "\u{53d7}\u{5230}\u{4e2d}\u{6bd2}\u{4f24}\u{5bb3} -1",
        icon     = "\u{1f9ea}",
        rarity   = "uncommon",
        category = "defense",
        effect   = { type = "reduce_poison", value = 1 },
    },

    -- ===== 史诗（连锁/协同效果） =====
    {
        id       = "chain_ring",
        name     = "\u{8fde}\u{9501}\u{4e4b}\u{73af}",  -- 连锁之环
        desc     = "Combo \u{2265}3 \u{65f6}\u{968f}\u{673a}\u{6d88}\u{9664} 2 \u{9897}\u{5b9d}\u{77f3}",
        icon     = "\u{1f4a5}",
        rarity   = "rare",
        category = "combo",
        effect   = { type = "combo_destroy", threshold = 3, count = 2 },
    },
    {
        id       = "breaker_fang",
        name     = "\u{7834}\u{7532}\u{4e4b}\u{7259}",  -- 破甲之牙
        desc     = "4\u{6d88}\u{653b}\u{51fb}\u{5b9d}\u{77f3}\u{989d}\u{5916} +5 \u{4f24}\u{5bb3}",
        icon     = "\u{1f5e1}\u{fe0f}",
        rarity   = "rare",
        category = "gem_effect",
        effect   = { type = "match4_bonus", value = 5 },
    },
    {
        id       = "gem_eye",
        name     = "\u{5b9d}\u{77f3}\u{4e4b}\u{773c}",  -- 宝石之眼
        desc     = "\u{7279}\u{6b8a}\u{5b9d}\u{77f3}\u{6548}\u{679c} +3 \u{4f24}\u{5bb3}",
        icon     = "\u{1f441}\u{fe0f}",
        rarity   = "rare",
        category = "special_gem",
        effect   = { type = "special_gem_bonus", value = 3 },
    },
    {
        id       = "life_drain",
        name     = "\u{751f}\u{547d}\u{6c72}\u{53d6}",  -- 生命汲取
        desc     = "\u{51fb}\u{8d25}\u{654c}\u{4eba}\u{65f6}\u{6062}\u{590d} 5 HP",
        icon     = "\u{1f49a}",
        rarity   = "rare",
        category = "sustain",
        effect   = { type = "kill_heal", value = 5 },
    },
}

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
