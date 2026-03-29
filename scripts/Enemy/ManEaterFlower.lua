-- ============================================================================
-- Enemy/ManEaterFlower.lua - 食人花敌机角色
-- 第一章普通怪（中后段），持续毒伤 + 回复干扰型
-- 技能1「毒孢喷射」：3 回合充能，15 伤害 + 施加 8 层中毒
-- 技能2「藤蔓缠绕」：5 回合充能，施加 2 层缠绕 debuff（降低玩家伤害，不自动消散）
-- 反制宝石效果：清除自身 1 层中毒 + 每累计 4 颗削减 1 层缠绕
-- ============================================================================

local EnemyBase = require("Enemy.EnemyBase")
local EventBus  = require("Core.EventBus")

local ManEaterFlower = {}
ManEaterFlower.__index = ManEaterFlower
setmetatable(ManEaterFlower, { __index = EnemyBase })

-- 静态角色数据（普通版本）
local MANEATERFLOWER_DATA = {
    id     = "ManEaterFlower",
    name   = "食人花",
    isTest = false,

    -- 基础属性
    HP  = 100,
    ATK = 6,

    -- 立绘资源
    portraits = {
        "image/ManEaterFlower/ManEaterFlower_1.png",
        "image/ManEaterFlower/ManEaterFlower_2.png",
        "image/ManEaterFlower/ManEaterFlower_3.png",
    },
    avatar = "image/ManEaterFlower/ManEaterFlower_Avatar.png",

    -- 反制宝石
    counterToken = "image/ManEaterFlower/ManEaterFlower_token.png",

    -- 技能定义（双技能）
    skills = {
        {
            name       = "毒孢喷射",
            desc       = "造成 15 点伤害，并施加 8 层中毒。中毒：每次移动宝石损失等同层数的血量，每回合衰减 1 层。",
            maxCharge  = 3,
            damage     = 15,
        },
        {
            name       = "藤蔓缠绕",
            desc       = "施加 2 层缠绕，每层降低玩家 20% 伤害。缠绕不会自动消散，每消除 4 颗反制宝石削减 1 层。",
            maxCharge  = 5,
            damage     = 0,
        },
    },
}

-- 精英版本数值调整
local ELITE_OVERRIDES = {
    HP  = math.floor(MANEATERFLOWER_DATA.HP * 1.4),  -- 血量 +40%
    ATK = 8,                                           -- 攻击力小幅提升
    skills = {
        {
            name       = "毒孢喷射",
            desc       = "造成 18 点伤害，并施加 12 层中毒。中毒：每次移动宝石损失等同层数的血量，每回合衰减 1 层。",
            maxCharge  = 3,
            damage     = 18,                           -- 伤害 +20%
        },
        {
            name       = "藤蔓缠绕",
            desc       = "施加 3 层缠绕，每层降低玩家 20% 伤害。缠绕不会自动消散，每消除 4 颗反制宝石削减 1 层。",
            maxCharge  = 5,
            damage     = 0,
        },
    },
}

-- 毒孢喷射施加的中毒层数（普通 / 精英）
local POISON_STACKS       = 8
local ELITE_POISON_STACKS = 12

-- 藤蔓缠绕施加的缠绕层数（普通 / 精英）
local ENTANGLE_STACKS       = 2
local ELITE_ENTANGLE_STACKS = 3

-- 反制宝石消除：每累计消除 4 颗削减 1 层缠绕
local COUNTER_PER_ENTANGLE = 4

--- 创建 ManEaterFlower 实例
---@param isElite boolean|nil 是否为精英版本
---@return table
function ManEaterFlower.new(isElite)
    local data = MANEATERFLOWER_DATA
    -- 精英版本：覆盖数值
    if isElite then
        data = {}
        for k, v in pairs(MANEATERFLOWER_DATA) do
            data[k] = v
        end
        data.id   = "Elite_ManEaterFlower"
        data.name = "精英食人花"
        data.HP   = ELITE_OVERRIDES.HP
        data.ATK  = ELITE_OVERRIDES.ATK
        data.skills = ELITE_OVERRIDES.skills
        data.portraits = {
            "image/Elite_ManEaterFlower/Elite_ManEaterFlower_1.png",
            "image/Elite_ManEaterFlower/Elite_ManEaterFlower_2.png",
            "image/Elite_ManEaterFlower/Elite_ManEaterFlower_3.png",
        }
        data.avatar = "image/Elite_ManEaterFlower/Elite_ManEaterFlower_Avatar.png"
        data.counterToken = "image/Elite_ManEaterFlower/Elite_ManEaterFlower_token.png"
    end

    local self = EnemyBase.new(data)
    setmetatable(self, ManEaterFlower)

    self.isElite_ = isElite or false

    -- 外部引用（由外部注入）
    self.buffSystem_ = nil

    -- 反制宝石累计进度（0 ~ COUNTER_PER_ENTANGLE-1）
    self.entangleCounterProgress_ = 0

    return self
end

--- 获取 ManEaterFlower 的静态数据
---@return table
function ManEaterFlower.getData()
    return MANEATERFLOWER_DATA
end

--- 注入 BuffSystem 引用
---@param buffSystem table BuffSystem 实例
function ManEaterFlower:setBuffSystem(buffSystem)
    self.buffSystem_ = buffSystem
end

--- 覆盖：技能释放（根据索引分发）
---@param index number 技能索引
---@param combatState table CombatState 实例
---@return table|nil effectData
function ManEaterFlower:useSkill(index, combatState)
    local skill = self.skills[index]
    if not skill then return nil end

    -- 重置充能
    self.skillCharges[index] = 0

    if index == 1 then
        return self:usePoison_(skill, combatState)
    elseif index == 2 then
        return self:useVine_(skill, combatState)
    end

    return nil
end

--- 毒孢喷射：5 点伤害 + 施加 2 层中毒
---@param skill table 技能数据
---@param combatState table CombatState 实例
---@return table effectData
function ManEaterFlower:usePoison_(skill, combatState)
    -- 1. 直接伤害
    local damage = skill.damage or 0
    if damage > 0 then
        combatState:applyDamage("player", damage, "enemy_skill_毒孢喷射")
    end

    -- 2. 施加中毒（精英施加更多层）
    local poisonCount = self.isElite_ and ELITE_POISON_STACKS or POISON_STACKS
    local poisonApplied = 0
    if self.buffSystem_ then
        self.buffSystem_:addStacks("player", "poison", poisonCount)
        poisonApplied = poisonCount
    else
        print("[ManEaterFlower] WARNING: No BuffSystem reference, cannot apply poison")
    end

    print(string.format("[ManEaterFlower] 毒孢喷射：造成 %g 点伤害，施加 %g 层中毒",
        damage, poisonApplied))

    EventBus.emit("enemy_debuff_applied", {
        debuffId = "poison",
        stacks   = poisonApplied,
        source   = "毒孢喷射",
    })

    return {
        skillName = skill.name,
        damage = damage,
        poisonStacks = poisonApplied,
    }
end

--- 藤蔓缠绕：施加 2 层缠绕 debuff（降低玩家伤害）
---@param skill table 技能数据
---@param combatState table CombatState 实例
---@return table effectData
function ManEaterFlower:useVine_(skill, combatState)
    -- 精英施加更多层缠绕
    local entangleCount = self.isElite_ and ELITE_ENTANGLE_STACKS or ENTANGLE_STACKS
    local entangleApplied = 0
    if self.buffSystem_ then
        self.buffSystem_:addStacks("player", "entangle", entangleCount)
        entangleApplied = entangleCount
    else
        print("[ManEaterFlower] WARNING: No BuffSystem reference, cannot apply entangle")
    end

    print(string.format("[ManEaterFlower] 藤蔓缠绕：施加 %g 层缠绕", entangleApplied))

    EventBus.emit("enemy_debuff_applied", {
        debuffId = "entangle",
        stacks   = entangleApplied,
        source   = "藤蔓缠绕",
    })

    return {
        skillName = skill.name,
        damage = 0,
        entangleStacks = entangleApplied,
    }
end

--- 覆盖 EnemyBase 的 toBattleConfig，添加反制进度阈值信息
---@return table
function ManEaterFlower:toBattleConfig()
    local config = EnemyBase.toBattleConfig(self)
    -- 附加反制进度阈值信息，供 UI 层读取
    config.counterPerLayer = COUNTER_PER_ENTANGLE
    return config
end

--- 覆盖：消除反制宝石 → 清除自身 1 层中毒（每颗清 1 层） + 累计消除削减缠绕
---@param matchCount number 消除数量
---@param combatState table CombatState 实例
function ManEaterFlower:onCounterMatched(matchCount, combatState)
    if not self.buffSystem_ then
        print("[ManEaterFlower] 反制宝石消除但无 BuffSystem 引用")
        return
    end

    -- 1. 清除中毒：每颗反制宝石清 1 层中毒
    local poisonRemoved = 0
    for _ = 1, matchCount do
        local current = self.buffSystem_:getStacks("player", "poison")
        if current > 0 then
            self.buffSystem_:removeStacks("player", "poison", 1)
            poisonRemoved = poisonRemoved + 1
        end
    end

    if poisonRemoved > 0 then
        print(string.format("[ManEaterFlower] 反制宝石消除 ×%g → 清除 %g 层中毒", matchCount, poisonRemoved))
    end

    -- 2. 削减缠绕：每累计消除 10 颗反制宝石削减 1 层缠绕
    self.entangleCounterProgress_ = self.entangleCounterProgress_ + matchCount

    local layersToRemove = math.floor(self.entangleCounterProgress_ / COUNTER_PER_ENTANGLE)
    self.entangleCounterProgress_ = self.entangleCounterProgress_ % COUNTER_PER_ENTANGLE

    if layersToRemove > 0 then
        local current = self.buffSystem_:getStacks("player", "entangle")
        local toRemove = math.min(layersToRemove, current)
        if toRemove > 0 then
            self.buffSystem_:removeStacks("player", "entangle", toRemove)
        end
        print(string.format("[ManEaterFlower] 反制宝石累计 → 削减 %g 层缠绕", toRemove))
    else
        print(string.format("[ManEaterFlower] 反制宝石消除 ×%g → 缠绕反制进度 %g/%g",
            matchCount, self.entangleCounterProgress_, COUNTER_PER_ENTANGLE))
    end

    -- 广播进度更新，供 EnemyPanel 显示（使用 entangle 专用字段，避免与岩石护体字段冲突）
    EventBus.emit("counter_progress_changed", {
        enemyId            = "ManEaterFlower",
        entangleProgress   = self.entangleCounterProgress_,
        entangleThreshold  = COUNTER_PER_ENTANGLE,
    })
end

--- 获取反制进度（供外部查询）
---@return number progress 当前进度
---@return number threshold 满值阈值
function ManEaterFlower:getCounterProgress()
    return self.entangleCounterProgress_, COUNTER_PER_ENTANGLE
end

return ManEaterFlower
