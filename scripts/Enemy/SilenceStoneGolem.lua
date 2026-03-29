-- ============================================================================
-- Enemy/SilenceStoneGolem.lua - 禁魔石像敌机角色
-- 第二章精英怪，石像的强化版本
-- 继承石像的「岩石护体」被动和「大地震颤」技能（数值提升）
-- 新增「禁魔封印」：充能后施加禁魔（禁止使用战技和大绝）
-- 反制宝石效果：每消除 3 颗削减 1 层岩石护体 + 累计消除 5 颗解除禁魔
-- ============================================================================

local EnemyBase = require("Enemy.EnemyBase")
local EventBus  = require("Core.EventBus")

local SilenceStoneGolem = {}
SilenceStoneGolem.__index = SilenceStoneGolem
setmetatable(SilenceStoneGolem, { __index = EnemyBase })

-- 静态角色数据
local SILENCEGOLEM_DATA = {
    id     = "SilenceStoneGolem",
    name   = "禁魔石像",
    isTest = false,

    -- 基础属性（比石像全面提升）
    HP  = 260,
    ATK = 14,

    -- 立绘资源
    portraits = {
        "image/SilenceStoneGolem/SilenceStoneGolem_1.png",
        "image/SilenceStoneGolem/SilenceStoneGolem_2.png",
        "image/SilenceStoneGolem/SilenceStoneGolem_3.png",
    },
    avatar = "image/SilenceStoneGolem/SilenceStoneGolem_Avatar.png",

    -- 反制宝石
    counterToken = "image/SilenceStoneGolem/SilenceStoneGolem_token.png",

    -- 技能定义（双技能）
    skills = {
        {
            name       = "大地震颤",
            desc       = "造成 40 点伤害，并叠加 4 层岩石护体。每消除 3 颗反制宝石削减 1 层。",
            maxCharge  = 4,
            damage     = 40,
        },
        {
            name       = "禁魔封印",
            desc       = "施加禁魔，无法使用战技和大绝。消除 5 颗反制宝石解除。",
            maxCharge  = 5,
            damage     = 0,
        },
    },
}

-- 精英版本数值调整
local ELITE_OVERRIDES = {
    HP  = math.floor(SILENCEGOLEM_DATA.HP * 1.4),  -- 血量 +40% → 364
    ATK = 18,                                        -- 攻击力提升
    skills = {
        {
            name       = "大地震颤",
            desc       = "造成 50 点伤害，并叠加 5 层岩石护体。每消除 3 颗反制宝石削减 1 层。",
            maxCharge  = 4,
            damage     = 50,                           -- 伤害 +25%
        },
        {
            name       = "禁魔封印",
            desc       = "施加禁魔，无法使用战技和大绝。消除 5 颗反制宝石解除。",
            maxCharge  = 4,                            -- 充能更快
            damage     = 0,
        },
    },
}

-- ============================================================================
-- 常量
-- ============================================================================

-- 大地震颤叠加护体层数（普通 / 精英）
local TREMOR_ROCK_STACKS       = 4
local ELITE_TREMOR_ROCK_STACKS = 5

-- 反制宝石：每累计消除 3 颗削减 1 层岩石护体
local COUNTER_PER_ROCK_LAYER = 3

-- 反制宝石：累计消除 5 颗解除禁魔
local COUNTER_SILENCE_THRESHOLD = 5

-- ============================================================================
-- 构造
-- ============================================================================

--- 创建 SilenceStoneGolem 实例
---@param isElite boolean|nil 是否为精英版本
---@return table
function SilenceStoneGolem.new(isElite)
    local data = SILENCEGOLEM_DATA
    -- 精英版本：覆盖数值
    if isElite then
        data = {}
        for k, v in pairs(SILENCEGOLEM_DATA) do
            data[k] = v
        end
        data.id   = "Elite_SilenceStoneGolem"
        data.name = "精英禁魔石像"
        data.HP   = ELITE_OVERRIDES.HP
        data.ATK  = ELITE_OVERRIDES.ATK
        data.skills = ELITE_OVERRIDES.skills
        data.portraits = {
            "image/Elite_SilenceStoneGolem/Elite_SilenceStoneGolem_1.png",
            "image/Elite_SilenceStoneGolem/Elite_SilenceStoneGolem_2.png",
            "image/Elite_SilenceStoneGolem/Elite_SilenceStoneGolem_3.png",
        }
        data.avatar = "image/Elite_SilenceStoneGolem/Elite_SilenceStoneGolem_Avatar.png"
        data.counterToken = "image/Elite_SilenceStoneGolem/Elite_SilenceStoneGolem_token.png"
    end

    local self = EnemyBase.new(data)
    setmetatable(self, SilenceStoneGolem)

    self.isElite_ = isElite or false

    -- BuffSystem 引用（外部注入）
    self.buffSystem_ = nil

    -- 反制宝石累计进度
    self.rockCounterProgress_ = 0      -- 岩石护体反制进度（0 ~ COUNTER_PER_ROCK_LAYER-1）
    self.silenceCounterProgress_ = 0   -- 禁魔反制进度（0 ~ COUNTER_PER_SILENCE_LAYER-1）

    return self
end

--- 获取 SilenceStoneGolem 的静态数据
---@return table
function SilenceStoneGolem.getData()
    return SILENCEGOLEM_DATA
end

--- 注入 BuffSystem 引用
---@param buffSystem table BuffSystem 实例
function SilenceStoneGolem:setBuffSystem(buffSystem)
    self.buffSystem_ = buffSystem
end

-- ============================================================================
-- 战斗配置
-- ============================================================================

--- 覆盖 EnemyBase 的 toBattleConfig，添加被动和反制信息
---@return table
function SilenceStoneGolem:toBattleConfig()
    local config = EnemyBase.toBattleConfig(self)
    local rockStacks = self.isElite_ and ELITE_TREMOR_ROCK_STACKS or TREMOR_ROCK_STACKS
    config.passives = {
        {
            name = "岩石护体",
            desc = string.format(
                "每层减少受到的伤害 1 点（可无限叠加）。大地震颤叠加 %d 层；每消除 %d 颗反制宝石削减 1 层。",
                rockStacks, COUNTER_PER_ROCK_LAYER),
        },
    }
    -- 反制进度阈值信息，供 UI 层读取
    config.counterPerRockLayer = COUNTER_PER_ROCK_LAYER
    config.counterSilenceThreshold = COUNTER_SILENCE_THRESHOLD
    return config
end

-- ============================================================================
-- 技能释放
-- ============================================================================

--- 覆盖：技能释放（根据索引分发）
---@param index number 技能索引
---@param combatState table CombatState 实例
---@return table|nil effectData
function SilenceStoneGolem:useSkill(index, combatState)
    local skill = self.skills[index]
    if not skill then return nil end

    -- 重置充能
    self.skillCharges[index] = 0

    if index == 1 then
        return self:useTremor_(skill, combatState)
    elseif index == 2 then
        return self:useSilence_(skill, combatState)
    end

    return nil
end

--- 大地震颤（强化版）：40 伤害 + 叠加 4 层岩石护体
---@param skill table 技能数据
---@param combatState table CombatState 实例
---@return table effectData
function SilenceStoneGolem:useTremor_(skill, combatState)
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
        print("[SilenceStoneGolem] WARNING: No BuffSystem reference, cannot add rock_body stacks")
    end

    print(string.format("[SilenceStoneGolem] 大地震颤：造成 %g 点伤害，叠加 %g 层岩石护体",
        damage, stacksAdded))

    return {
        skillName = skill.name,
        damage = damage,
        rockBodyStacks = stacksAdded,
    }
end

--- 禁魔封印：施加 1 层禁魔 debuff，并重置反制进度
---@param skill table 技能数据
---@param combatState table CombatState 实例
---@return table effectData
function SilenceStoneGolem:useSilence_(skill, combatState)
    if self.buffSystem_ then
        self.buffSystem_:addStacks("player", "silence", 1)
        -- 被施加禁魔时重置反制进度，需要重新消除 5 颗才能解除
        self.silenceCounterProgress_ = 0
    else
        print("[SilenceStoneGolem] WARNING: No BuffSystem reference, cannot apply silence")
    end

    print("[SilenceStoneGolem] 禁魔封印：施加禁魔")

    EventBus.emit("enemy_debuff_applied", {
        debuffId = "silence",
        stacks   = 1,
        source   = "禁魔封印",
    })

    return {
        skillName = skill.name,
        damage = 0,
        silenceApplied = true,
    }
end

-- ============================================================================
-- 反制宝石
-- ============================================================================

--- 覆盖：消除反制宝石 → 双重反制效果
--- 1. 累计削减岩石护体（每 3 颗削减 1 层）
--- 2. 累计清除禁魔（每 3 颗清除 1 层）
---@param matchCount number 消除数量
---@param combatState table CombatState 实例
function SilenceStoneGolem:onCounterMatched(matchCount, combatState)
    if not self.buffSystem_ then
        print("[SilenceStoneGolem] 反制宝石消除但无 BuffSystem 引用")
        return
    end

    -- 1. 岩石护体反制：有岩石护体时才积攒进度
    local rockStacks = self.buffSystem_:getStacks("enemy", "rock_body")
    if rockStacks > 0 then
        self.rockCounterProgress_ = self.rockCounterProgress_ + matchCount

        local layersToRemove = math.floor(self.rockCounterProgress_ / COUNTER_PER_ROCK_LAYER)
        self.rockCounterProgress_ = self.rockCounterProgress_ % COUNTER_PER_ROCK_LAYER

        if layersToRemove > 0 then
            local toRemove = math.min(layersToRemove, rockStacks)
            if toRemove > 0 then
                self.buffSystem_:removeStacks("enemy", "rock_body", toRemove)
            end
            local remaining = self.buffSystem_:getStacks("enemy", "rock_body")
            if remaining <= 0 then
                self.rockCounterProgress_ = 0
            end
            print(string.format("[SilenceStoneGolem] 反制 → 削减 %g 层岩石护体 (剩余 %g 层)",
                toRemove, remaining))
        end
    end

    -- 2. 禁魔反制：有禁魔时才积攒进度，累计满 5 颗解除
    local hasSilence = self.buffSystem_:hasBuff("player", "silence")
    if hasSilence then
        self.silenceCounterProgress_ = self.silenceCounterProgress_ + matchCount

        if self.silenceCounterProgress_ >= COUNTER_SILENCE_THRESHOLD then
            -- 达到阈值，解除禁魔
            self.buffSystem_:removeStacks("player", "silence", 1)
            self.silenceCounterProgress_ = 0
            print("[SilenceStoneGolem] 反制 → 禁魔已解除！")
        else
            print(string.format("[SilenceStoneGolem] 禁魔反制进度 %d/%d",
                self.silenceCounterProgress_, COUNTER_SILENCE_THRESHOLD))
        end
    end

    -- 广播进度更新，供 EnemyPanel 显示
    EventBus.emit("counter_progress_changed", {
        enemyId   = "SilenceStoneGolem",
        -- 岩石护体反制进度
        rockProgress  = self.rockCounterProgress_,
        rockThreshold = COUNTER_PER_ROCK_LAYER,
        -- 禁魔反制进度
        silenceProgress  = self.silenceCounterProgress_,
        silenceThreshold = COUNTER_SILENCE_THRESHOLD,
        -- 兼容旧版 UI（取主要反制进度）
        progress  = self.rockCounterProgress_,
        threshold = COUNTER_PER_ROCK_LAYER,
    })
end

-- ============================================================================
-- 查询接口
-- ============================================================================

--- 获取「岩石护体」对 enemy 的减伤值（供外部结算系统调用）
---@return number reduction 减伤量（= buff 层数）
function SilenceStoneGolem:getDamageReduction()
    if self.buffSystem_ then
        return self.buffSystem_:getStacks("enemy", "rock_body")
    end
    return 0
end

--- 获取反制进度（岩石护体）
---@return number progress 当前进度
---@return number threshold 满值阈值
function SilenceStoneGolem:getCounterProgress()
    return self.rockCounterProgress_, COUNTER_PER_ROCK_LAYER
end

--- 获取禁魔反制进度
---@return number progress 当前进度
---@return number threshold 满值阈值
function SilenceStoneGolem:getSilenceCounterProgress()
    return self.silenceCounterProgress_, COUNTER_SILENCE_THRESHOLD
end

return SilenceStoneGolem
