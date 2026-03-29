-- ============================================================================
-- Enemy/StoneGolem.lua - 石像敌机角色
-- 第一章精英怪，高血量防御型
-- 技能「大地震颤」：4 回合充能，30 伤害 + 叠加 3 层岩石护体
-- 被动「岩石护体」：每层减伤 1（可无限叠加）
-- 反制宝石效果：每消除 3 颗反制宝石，削减 1 层岩石护体
-- ============================================================================

local EnemyBase = require("Enemy.EnemyBase")
local EventBus  = require("Core.EventBus")

local StoneGolem = {}
StoneGolem.__index = StoneGolem
setmetatable(StoneGolem, { __index = EnemyBase })

-- 静态角色数据（普通版本）
local STONEGOLEM_DATA = {
    id     = "StoneGolem",
    name   = "石像",
    isTest = false,

    -- 基础属性
    HP  = 180,
    ATK = 10,

    -- 立绘资源
    portraits = {
        "image/StoneGolem/StoneGolem_1.png",
        "image/StoneGolem/StoneGolem_2.png",
        "image/StoneGolem/StoneGolem_3.png",
    },
    avatar = "image/StoneGolem/StoneGolem_Avatar.png",

    -- 反制宝石
    counterToken = "image/StoneGolem/StoneGolem_token.png",

    -- 技能定义
    skills = {
        {
            name       = "大地震颤",
            desc       = "造成 30 点伤害，并叠加 3 层岩石护体。",
            maxCharge  = 4,
            damage     = 30,
        },
    },
}

-- 精英版本数值调整
local ELITE_OVERRIDES = {
    HP     = math.floor(STONEGOLEM_DATA.HP * 1.4),   -- 血量 +40%
    ATK    = 12,                                       -- 攻击力小幅提升
    skills = {
        {
            name       = "大地震颤",
            desc       = "造成 36 点伤害，并叠加 4 层岩石护体。",
            maxCharge  = 4,
            damage     = 36,                           -- 伤害 +20%
        },
    },
}

-- 大地震颤叠加护体层数（普通 / 精英）
local TREMOR_ROCK_STACKS       = 3
local ELITE_TREMOR_ROCK_STACKS = 4

-- 反制宝石消除：每累计消除 3 颗削减 1 层岩石护体
local COUNTER_PER_LAYER = 3

--- 创建 StoneGolem 实例
---@param isElite boolean|nil 是否为精英版本
---@return table
function StoneGolem.new(isElite)
    local data = STONEGOLEM_DATA
    -- 精英版本：覆盖数值
    if isElite then
        data = {}
        for k, v in pairs(STONEGOLEM_DATA) do
            data[k] = v
        end
        data.id   = "Elite_StoneGolem"
        data.name = "精英石像"
        data.HP   = ELITE_OVERRIDES.HP
        data.ATK  = ELITE_OVERRIDES.ATK
        data.skills = ELITE_OVERRIDES.skills
        data.portraits = {
            "image/Elite_StoneGolem/Elite_StoneGolem_1.png",
            "image/Elite_StoneGolem/Elite_StoneGolem_2.png",
            "image/Elite_StoneGolem/Elite_StoneGolem_3.png",
        }
        data.avatar = "image/Elite_StoneGolem/Elite_StoneGolem_Avatar.png"
        data.counterToken = "image/Elite_StoneGolem/Elite_StoneGolem_token.png"
    end

    local self = EnemyBase.new(data)
    setmetatable(self, StoneGolem)

    self.isElite_ = isElite or false

    -- BuffSystem 引用（外部注入）
    self.buffSystem_ = nil

    -- 反制宝石累计进度（0 ~ COUNTER_PER_LAYER-1）
    self.counterProgress_ = 0

    return self
end

--- 获取 StoneGolem 的静态数据
---@return table
function StoneGolem.getData()
    return STONEGOLEM_DATA
end

--- 注入 BuffSystem 引用
---@param buffSystem table BuffSystem 实例
function StoneGolem:setBuffSystem(buffSystem)
    self.buffSystem_ = buffSystem
end

--- 覆盖 EnemyBase 的 toBattleConfig，添加被动信息
---@return table
function StoneGolem:toBattleConfig()
    local config = EnemyBase.toBattleConfig(self)
    local rockStacks = self.isElite_ and ELITE_TREMOR_ROCK_STACKS or TREMOR_ROCK_STACKS
    config.passives = {
        {
            name = "岩石护体",
            desc = string.format(
                "每层减少受到的伤害 1 点（可无限叠加）。大地震颤叠加 %d 层；每消除 %d 颗反制宝石削减 1 层。",
                rockStacks, COUNTER_PER_LAYER),
        },
    }
    -- 附加反制进度阈值信息，供 UI 层读取（必须用 counterPerRockLayer 以与缠绕区分）
    config.counterPerRockLayer = COUNTER_PER_LAYER
    return config
end

--- 覆盖：技能释放（大地震颤 — 伤害 + 叠加岩石护体 buff）
---@param index number 技能索引
---@param combatState table CombatState 实例
---@return table|nil effectData
function StoneGolem:useSkill(index, combatState)
    local skill = self.skills[index]
    if not skill then return nil end

    -- 重置充能
    self.skillCharges[index] = 0

    -- 1. 造成伤害
    local damage = skill.damage or 0
    if damage > 0 then
        combatState:applyDamage("player", damage, "enemy_skill_大地震颤")
    end

    -- 2. 叠加岩石护体 buff（精英叠加更多层）
    local rockStacks = self.isElite_ and ELITE_TREMOR_ROCK_STACKS or TREMOR_ROCK_STACKS
    local stacksAdded = 0
    if self.buffSystem_ then
        self.buffSystem_:addStacks("enemy", "rock_body", rockStacks)
        stacksAdded = rockStacks
    else
        print("[StoneGolem] WARNING: No BuffSystem reference, cannot add rock_body stacks")
    end

    print(string.format("[StoneGolem] 大地震颤：造成 %g 点伤害，叠加 %g 层岩石护体",
        damage, stacksAdded))

    return {
        skillName = skill.name,
        damage = damage,
        rockBodyStacks = stacksAdded,
    }
end

--- 覆盖：消除反制宝石 → 累计进度，每满 3 颗削减 1 层岩石护体
---@param matchCount number 消除数量
---@param combatState table CombatState 实例
function StoneGolem:onCounterMatched(matchCount, combatState)
    if not self.buffSystem_ then
        print("[StoneGolem] 反制宝石消除但无 BuffSystem 引用")
        return
    end

    -- 没有岩石护体时不积攒反制进度
    local currentStacks = self.buffSystem_:getStacks("enemy", "rock_body")
    if currentStacks <= 0 then
        print("[StoneGolem] 无岩石护体，跳过反制进度积攒")
        return
    end

    self.counterProgress_ = self.counterProgress_ + matchCount

    local layersToRemove = math.floor(self.counterProgress_ / COUNTER_PER_LAYER)
    self.counterProgress_ = self.counterProgress_ % COUNTER_PER_LAYER

    if layersToRemove > 0 then
        local current = self.buffSystem_:getStacks("enemy", "rock_body")
        local toRemove = math.min(layersToRemove, current)
        if toRemove > 0 then
            self.buffSystem_:removeStacks("enemy", "rock_body", toRemove)
        end
        -- 岩石护体被削至 0 时重置残余进度
        local remaining = self.buffSystem_:getStacks("enemy", "rock_body")
        if remaining <= 0 then
            self.counterProgress_ = 0
        end
        print(string.format("[StoneGolem] 反制宝石消除 ×%g → 削减 %g 层岩石护体 (剩余 %g 层)",
            matchCount, toRemove, remaining))
    else
        print(string.format("[StoneGolem] 反制宝石消除 ×%g → 进度 %g/%g",
            matchCount, self.counterProgress_, COUNTER_PER_LAYER))
    end

    -- 广播进度更新，供 EnemyPanel 显示
    EventBus.emit("counter_progress_changed", {
        enemyId   = "StoneGolem",
        progress  = self.counterProgress_,
        threshold = COUNTER_PER_LAYER,
    })
end

--- 获取「岩石护体」对 enemy 的减伤值（供外部结算系统调用）
---@return number reduction 减伤量（= buff 层数）
function StoneGolem:getDamageReduction()
    if self.buffSystem_ then
        return self.buffSystem_:getStacks("enemy", "rock_body")
    end
    return 0
end

--- 获取反制进度（供外部查询）
---@return number progress 当前进度
---@return number threshold 满值阈值
function StoneGolem:getCounterProgress()
    return self.counterProgress_, COUNTER_PER_LAYER
end

return StoneGolem
