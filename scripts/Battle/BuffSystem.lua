-- ============================================================================
-- Battle/BuffSystem.lua - Buff 管理系统
-- 管理战斗中的 buff/debuff：层数叠加、衰减、触发钩子
-- 当前实现：纳米机械（nanomachine）buff
-- 设计：每个 buff 由 id + stacks + hooks 组成
-- ============================================================================

local EventBus = require("Core.EventBus")

local BuffSystem = {}
BuffSystem.__index = BuffSystem

--- Buff 定义注册表
---@type table<string, table>
local BUFF_DEFS = {}

-- ============================================================================
-- 内置 Buff 定义
-- ============================================================================

-- 纳米机械 buff
BUFF_DEFS["nanomachine"] = {
    id          = "nanomachine",
    name        = "纳米机械",
    maxStacks   = math.huge,   -- 无上限
    decayPerTurn = 1,           -- 每回合衰减 1 层
    -- onGemCleared: 每颗被消除的宝石额外造成 1 点伤害
    -- 由 ParticleSettlement 查询并生成额外纳米粒子
}

-- 岩石护体 buff（石像被动：每层减伤 1，可无限叠加）
-- 层数由 StoneGolem 技能叠加，反制宝石消除时移除；不自然衰减
BUFF_DEFS["rock_body"] = {
    id           = "rock_body",
    name         = "岩石护体",
    maxStacks    = math.huge,   -- 可无限叠加
    decayPerTurn = 0,           -- 不自动衰减
}

-- 缠绕 debuff（食人花「藤蔓缠绕」施加）
-- 每层使玩家造成的伤害 -15%（2 层 = -30%），不自动衰减
-- 己方每消除 10 颗反制宝石削减 1 层
BUFF_DEFS["entangle"] = {
    id           = "entangle",
    name         = "缠绕",
    maxStacks    = 3,
    decayPerTurn = 0,           -- 不自动衰减，需通过反制宝石削减
    damageReduce = 0.15,        -- 每层减伤 15%
}

-- 中毒 debuff（食人花「毒孢喷射」施加）
-- 每次玩家移动宝石时，损失等同中毒层数的血量（无视护盾）
-- 每回合衰减 1 层；使用技能不触发
BUFF_DEFS["poison"] = {
    id           = "poison",
    name         = "中毒",
    maxStacks    = math.huge,   -- 可无限叠加
    decayPerTurn = 1,           -- 每回合衰减 1 层
    onSwapDamage = true,        -- 移动宝石时触发伤害（伤害 = 当前层数）
    bypassShield = true,        -- 无视护盾，直接扣血
}

-- 禁魔 debuff（禁魔石像「禁魔封印」施加）
-- 禁魔期间无法使用战技和大绝；不按回合衰减，需消除 5 颗反制宝石解除
BUFF_DEFS["silence"] = {
    id           = "silence",
    name         = "禁魔",
    maxStacks    = 1,           -- 只有 1 层（有/无）
    decayPerTurn = 0,           -- 不自动衰减，通过反制宝石解除
}

-- ============================================================================
-- 构造 / 销毁
-- ============================================================================

--- 创建 BuffSystem 实例
---@param combatState table CombatState 实例
---@return table
function BuffSystem.new(combatState)
    local self = setmetatable({}, BuffSystem)
    self.combatState_ = combatState

    -- 活跃 buff 表：target → { buffId → { stacks, def } }
    self.activeBuffs_ = {
        player = {},
        enemy  = {},
    }

    -- P3: MementoManager 引用（由 main.lua / rogue_main.lua 注入）
    ---@type table|nil
    self.mementoManager_ = nil

    print("[BuffSystem] Initialized")
    return self
end

--- 注入 MementoManager 引用
---@param mementoManager table MementoManager 实例
function BuffSystem:setMementoManager(mementoManager)
    self.mementoManager_ = mementoManager
    print("[BuffSystem] MementoManager injected")
end

--- 销毁
function BuffSystem:destroy()
    self.activeBuffs_ = { player = {}, enemy = {} }
    print("[BuffSystem] Destroyed")
end

-- ============================================================================
-- 公开 API
-- ============================================================================

--- 添加 buff 层数
---@param target string "player"|"enemy"
---@param buffId string buff 标识（如 "nanomachine"）
---@param stacks number 添加层数
---@return number newStacks 添加后的总层数
function BuffSystem:addStacks(target, buffId, stacks)
    if stacks <= 0 then return self:getStacks(target, buffId) end

    local def = BUFF_DEFS[buffId]
    if not def then
        print(string.format("[BuffSystem] WARNING: Unknown buff '%s'", buffId))
        return 0
    end

    local targetBuffs = self.activeBuffs_[target]
    if not targetBuffs then return 0 end

    if not targetBuffs[buffId] then
        targetBuffs[buffId] = { stacks = 0, def = def }
    end

    local entry = targetBuffs[buffId]
    local oldStacks = entry.stacks
    entry.stacks = math.min(entry.stacks + stacks, def.maxStacks)
    local newStacks = entry.stacks

    print(string.format("[BuffSystem] %s.%s: %g → %g (+%g)",
        target, buffId, oldStacks, newStacks, stacks))

    EventBus.emit("buff_changed", {
        target   = target,
        buffId   = buffId,
        oldStacks = oldStacks,
        newStacks = newStacks,
        delta    = newStacks - oldStacks,
    })

    -- Hook: on_buff_applied（buff/debuff 施加时通知）
    if self.mementoManager_ then
        self.mementoManager_:fireHook("on_buff_applied", {
            buffType = buffId,
            stacks   = newStacks - oldStacks,
            target   = target,
        })
    end

    return newStacks
end

--- 移除 buff 层数
---@param target string "player"|"enemy"
---@param buffId string
---@param stacks number 移除层数
---@return number newStacks
function BuffSystem:removeStacks(target, buffId, stacks)
    if stacks <= 0 then return self:getStacks(target, buffId) end

    local targetBuffs = self.activeBuffs_[target]
    if not targetBuffs or not targetBuffs[buffId] then return 0 end

    local entry = targetBuffs[buffId]
    local oldStacks = entry.stacks
    entry.stacks = math.max(0, entry.stacks - stacks)
    local newStacks = entry.stacks

    print(string.format("[BuffSystem] %s.%s: %g → %g (-%g)",
        target, buffId, oldStacks, newStacks, stacks))

    EventBus.emit("buff_changed", {
        target    = target,
        buffId    = buffId,
        oldStacks = oldStacks,
        newStacks = newStacks,
        delta     = newStacks - oldStacks,
    })

    -- 层数归零时移除
    if newStacks <= 0 then
        targetBuffs[buffId] = nil
        print(string.format("[BuffSystem] %s.%s expired", target, buffId))
        EventBus.emit("buff_expired", {
            target = target,
            buffId = buffId,
        })
    end

    return newStacks
end

--- 消耗所有层数（用于大绝等）
---@param target string
---@param buffId string
---@return number consumedStacks 被消耗的层数
function BuffSystem:consumeAll(target, buffId)
    local stacks = self:getStacks(target, buffId)
    if stacks <= 0 then return 0 end
    self:removeStacks(target, buffId, stacks)
    return stacks
end

--- 获取当前层数
---@param target string "player"|"enemy"
---@param buffId string
---@return number
function BuffSystem:getStacks(target, buffId)
    local targetBuffs = self.activeBuffs_[target]
    if not targetBuffs or not targetBuffs[buffId] then return 0 end
    return targetBuffs[buffId].stacks
end

--- 检查是否拥有某 buff
---@param target string
---@param buffId string
---@return boolean
function BuffSystem:hasBuff(target, buffId)
    return self:getStacks(target, buffId) > 0
end

--- 获取目标的伤害减免比例（由 damageReduce 类 debuff 叠加）
--- 返回 0~1 之间的值，如 0.3 代表减少 30% 伤害
---@param target string "player"|"enemy"
---@return number
function BuffSystem:getDamageReduceRate(target)
    local targetBuffs = self.activeBuffs_[target]
    if not targetBuffs then return 0 end

    local totalReduce = 0
    for _, entry in pairs(targetBuffs) do
        if entry.def.damageReduce and entry.def.damageReduce > 0 and entry.stacks > 0 then
            totalReduce = totalReduce + entry.def.damageReduce * entry.stacks
        end
    end
    return math.min(totalReduce, 1.0)  -- 最多 100%
end

--- 获取目标的所有活跃 buff
---@param target string
---@return table<string, number> buffId → stacks
function BuffSystem:getAllBuffs(target)
    local result = {}
    local targetBuffs = self.activeBuffs_[target]
    if targetBuffs then
        for buffId, entry in pairs(targetBuffs) do
            result[buffId] = entry.stacks
        end
    end
    return result
end

-- ============================================================================
-- 回合钩子
-- ============================================================================

--- 玩家移动宝石时触发（处理 onSwapDamage 类 debuff，如中毒）
---@param target string "player"|"enemy"
function BuffSystem:onSwap(target)
    local targetBuffs = self.activeBuffs_[target]
    if not targetBuffs then return end

    for buffId, entry in pairs(targetBuffs) do
        if entry.def.onSwapDamage and entry.stacks > 0 then
            local damage = entry.stacks

            -- Hook: on_debuff_damage（debuff 伤害修正）
            if self.mementoManager_ then
                local modified = self.mementoManager_:fireModifierHook("on_debuff_damage", {
                    debuffType = buffId,
                    rawDamage  = damage,
                    stacks     = entry.stacks,
                }, "rawDamage")
                damage = math.max(0, math.floor(modified))
            end

            if damage > 0 then
                if entry.def.bypassShield then
                    self.combatState_:apply(target, "hp", -damage,
                        buffId .. "_swap/" .. entry.stacks .. "stacks")
                else
                    self.combatState_:applyDamage(target, damage, buffId .. "_swap")
                end
            end

            print(string.format("[BuffSystem] %s.%s swap trigger: %g damage (%g stacks)",
                target, buffId, damage, entry.stacks))

            EventBus.emit("debuff_tick", {
                target   = target,
                buffId   = buffId,
                damage   = damage,
                stacks   = entry.stacks,
                trigger  = "swap",
                bypassShield = entry.def.bypassShield or false,
            })
        end
    end
end

--- 回合开始时触发 buff 效果（如中毒伤害）
--- 流程：先造成 tick 伤害 → 再衰减 1 层
---@param target string "player"|"enemy"
function BuffSystem:onTurnStart(target)
    local targetBuffs = self.activeBuffs_[target]
    if not targetBuffs then return end

    -- 收集需要 tick 的 buff
    local toTick = {}
    for buffId, entry in pairs(targetBuffs) do
        if entry.def.damagePerTick and entry.def.damagePerTick > 0 and entry.stacks > 0 then
            toTick[#toTick + 1] = { id = buffId, def = entry.def, stacks = entry.stacks }
        end
    end

    -- 执行 tick 伤害
    for _, item in ipairs(toTick) do
        local damage = item.def.damagePerTick
        if item.def.bypassShield then
            -- 无视护盾，直接扣血
            self.combatState_:apply(target, "hp", -damage,
                item.id .. "_tick/" .. item.stacks .. "stacks")
            print(string.format("[BuffSystem] %s.%s tick: %g damage (bypass shield), %g stacks remaining",
                target, item.id, damage, item.stacks))
        else
            self.combatState_:applyDamage(target, damage, item.id .. "_tick")
        end

        EventBus.emit("debuff_tick", {
            target   = target,
            buffId   = item.id,
            damage   = damage,
            stacks   = item.stacks,
            bypassShield = item.def.bypassShield or false,
        })
    end

    -- tick 后衰减（仅衰减有 damagePerTick 的 buff；非 tick 类在 onTurnEnd 衰减）
    local toDecay = {}
    for buffId, entry in pairs(targetBuffs) do
        if entry.def.decayPerTurn and entry.def.decayPerTurn > 0
            and entry.def.damagePerTick then
            toDecay[#toDecay + 1] = { id = buffId, decay = entry.def.decayPerTurn }
        end
    end

    for _, item in ipairs(toDecay) do
        self:removeStacks(target, item.id, item.decay)
    end
end

--- 回合结束时衰减所有 buff（不含 tick 伤害的 buff，它们在 onTurnStart 处理）
---@param target string "player"|"enemy"
function BuffSystem:onTurnEnd(target)
    local targetBuffs = self.activeBuffs_[target]
    if not targetBuffs then return end

    -- 收集需要衰减的 buff（仅处理没有 damagePerTick 的 buff，有 tick 的在 onTurnStart 衰减）
    local toDecay = {}
    for buffId, entry in pairs(targetBuffs) do
        if entry.def.decayPerTurn and entry.def.decayPerTurn > 0
            and not entry.def.damagePerTick then
            toDecay[#toDecay + 1] = { id = buffId, decay = entry.def.decayPerTurn, stacks = entry.stacks }
        end
    end

    for _, item in ipairs(toDecay) do
        local actualDecay = item.decay

        -- Hook: on_nano_decay（纳米机械衰减修正）
        if self.mementoManager_ and item.id == "nanomachine" then
            local result = self.mementoManager_:fireHook("on_nano_decay", {
                currentLayers = item.stacks,
                decayAmount   = actualDecay,
            })
            if result then
                if result.skip then
                    print(string.format("[BuffSystem] Nano decay SKIPPED by memento"))
                    goto continue
                end
                if result.decayAmount then
                    actualDecay = result.decayAmount
                end
            end
        end

        self:removeStacks(target, item.id, actualDecay)

        ::continue::
    end
end

return BuffSystem
