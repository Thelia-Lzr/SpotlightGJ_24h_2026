-- ============================================================================
-- Battle/CombatState.lua - 战斗数值状态层
-- 战斗数值的唯一真相源（HP/护盾/会心/充能/buff）
-- P0 阶段：搭建结构 + 打通 apply 链路
-- P1 阶段：填充完整结算逻辑（攻击先扣盾再扣血等）
-- ============================================================================

local EventBus = require("Core.EventBus")

local CombatState = {}
CombatState.__index = CombatState

---@class CombatValues
---@field hp number
---@field maxHp number
---@field shield number
---@field critical number
---@field charge number
---@field maxCharge number
---@field ultCharge number
---@field maxUltCharge number
---@field buffs table

--- 创建 CombatValues 初始结构
---@param data table 角色配置
---@return CombatValues
local function createValues(data)
    local stats = data.stats or {}
    return {
        hp          = stats.HP or 250,
        maxHp       = stats.HP or 250,
        shield      = 0,
        critical    = 0,
        charge      = 0,
        maxCharge   = stats.maxCharge or 100,
        ultCharge   = 0,
        maxUltCharge = stats.maxUltCharge or 200,
        buffs       = {},
    }
end

--- 创建 CombatState 实例
---@param playerData table BattleConfig.player
---@param enemyData table BattleConfig.enemy
---@return table
function CombatState.new(playerData, enemyData)
    local self = setmetatable({}, CombatState)
    self.player_ = createValues(playerData)
    self.enemy_  = createValues(enemyData)
    print("[CombatState] Initialized - Player HP:" .. self.player_.hp
        .. " Enemy HP:" .. self.enemy_.hp)
    return self
end

--- 获取自机数值快照
---@return CombatValues
function CombatState:getPlayer()
    return self.player_
end

--- 获取敌机数值快照
---@return CombatValues
function CombatState:getEnemy()
    return self.enemy_
end

--- 应用伤害（先扣盾再扣血）
--- 伤害值为正数（内部自动取负）
---@param target string "player"|"enemy"
---@param damage number 伤害量（正数）
---@param source string 来源描述
function CombatState:applyDamage(target, damage, source)
    if damage <= 0 then return end

    local values = (target == "player") and self.player_ or self.enemy_
    local remaining = damage

    -- 先扣盾
    if values.shield > 0 then
        local shieldAbsorb = math.min(values.shield, remaining)
        remaining = remaining - shieldAbsorb
        self:apply(target, "shield", -shieldAbsorb, source .. "/shield")
    end

    -- 剩余伤害扣血
    if remaining > 0 then
        self:apply(target, "hp", -remaining, source .. "/hp")
    end
end

--- 应用数值变更（单一写入点）
--- 直接加减 + 发射事件
---@param target string "player"|"enemy"
---@param field string "hp"|"shield"|"critical"|"charge"|"ultCharge"
---@param value number 正=增加，负=减少
---@param source string 来源描述
function CombatState:apply(target, field, value, source)
    local values = (target == "player") and self.player_ or self.enemy_

    local oldValue = values[field] or 0
    local newValue = oldValue + value

    -- 基本约束
    if field == "hp" then
        newValue = math.max(0, math.min(newValue, values.maxHp))
    elseif field == "shield" then
        newValue = math.max(0, newValue)
    elseif field == "critical" then
        newValue = math.max(0, math.min(newValue, 100))
    elseif field == "charge" then
        newValue = math.max(0, math.min(newValue, values.maxCharge))
    elseif field == "ultCharge" then
        newValue = math.max(0, math.min(newValue, values.maxUltCharge))
    end

    values[field] = newValue

    print(string.format("[CombatState] %s.%s: %g → %g (%+g, source: %s)",
        target, field, oldValue, newValue, value, source or "?"))

    EventBus.emit("combat_value_changed", {
        target   = target,
        field    = field,
        oldValue = oldValue,
        newValue = newValue,
        source   = source or "",
    })
end

return CombatState
