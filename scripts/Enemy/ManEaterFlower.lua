-- ============================================================================
-- Enemy/ManEaterFlower.lua - 食人花敌机角色
-- 第一章普通怪（中后段），持续毒伤 + 回复干扰型
-- 技能1「毒孢喷射」：3 回合充能，5 伤害 + 施加 2 层中毒
-- 技能2「藤蔓缠绕」：5 回合充能，施加 2 层缠绕 debuff（降低玩家伤害，不自动消散）
-- 反制宝石效果：清除自身 1 层中毒 + 每累计 10 颗削减 1 层缠绕
-- ============================================================================

local EnemyBase = require("Enemy.EnemyBase")
local EventBus  = require("Core.EventBus")

local ManEaterFlower = {}
ManEaterFlower.__index = ManEaterFlower
setmetatable(ManEaterFlower, { __index = EnemyBase })

-- 静态角色数据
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
            desc       = "造成 15 点伤害，并施加 10 层中毒。中毒：每次移动宝石损失等同层数的血量，每回合衰减 1 层。",
            maxCharge  = 3,
            damage     = 15,
        },
        {
            name       = "藤蔓缠绕",
            desc       = "施加 2 层缠绕，每层降低玩家 15% 伤害。缠绕不会自动消散，每消除 10 颗反制宝石削减 1 层。",
            maxCharge  = 5,
            damage     = 0,
        },
    },
}

-- 毒孢喷射施加的中毒层数
local POISON_STACKS    = 10

-- 藤蔓缠绕施加的缠绕层数
local ENTANGLE_STACKS = 2

-- 反制宝石消除：每累计消除 10 颗削减 1 层缠绕
local COUNTER_PER_ENTANGLE = 10

--- 创建 ManEaterFlower 实例
---@return table
function ManEaterFlower.new()
    local self = EnemyBase.new(MANEATERFLOWER_DATA)
    setmetatable(self, ManEaterFlower)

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

    -- 2. 施加中毒
    local poisonApplied = 0
    if self.buffSystem_ then
        self.buffSystem_:addStacks("player", "poison", POISON_STACKS)
        poisonApplied = POISON_STACKS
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
    local entangleApplied = 0
    if self.buffSystem_ then
        self.buffSystem_:addStacks("player", "entangle", ENTANGLE_STACKS)
        entangleApplied = ENTANGLE_STACKS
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

    -- 广播进度更新，供 EnemyPanel 显示
    EventBus.emit("counter_progress_changed", {
        enemyId   = "ManEaterFlower",
        progress  = self.entangleCounterProgress_,
        threshold = COUNTER_PER_ENTANGLE,
    })
end

--- 获取反制进度（供外部查询）
---@return number progress 当前进度
---@return number threshold 满值阈值
function ManEaterFlower:getCounterProgress()
    return self.entangleCounterProgress_, COUNTER_PER_ENTANGLE
end

return ManEaterFlower
