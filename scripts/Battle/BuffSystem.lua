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

    print("[BuffSystem] Initialized")
    return self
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

--- 回合结束时衰减所有 buff
---@param target string "player"|"enemy"
function BuffSystem:onTurnEnd(target)
    local targetBuffs = self.activeBuffs_[target]
    if not targetBuffs then return end

    -- 收集需要衰减的 buff（遍历中不直接修改表）
    local toDecay = {}
    for buffId, entry in pairs(targetBuffs) do
        if entry.def.decayPerTurn and entry.def.decayPerTurn > 0 then
            toDecay[#toDecay + 1] = { id = buffId, decay = entry.def.decayPerTurn }
        end
    end

    for _, item in ipairs(toDecay) do
        self:removeStacks(target, item.id, item.decay)
    end
end

return BuffSystem
