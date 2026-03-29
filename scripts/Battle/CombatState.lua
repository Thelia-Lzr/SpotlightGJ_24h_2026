-- ============================================================================
-- Battle/CombatState.lua - 战斗数值状态层
-- 战斗数值的唯一真相源（HP/护盾/会心/充能/buff）
-- P0 阶段：搭建结构 + 打通 apply 链路
-- P1 阶段：填充完整结算逻辑（攻击先扣盾再扣血等）
-- ============================================================================

local EventBus = require("Core.EventBus")

local CombatState = {}
CombatState.__index = CombatState

-- P3: MementoManager 引用（由 main.lua / rogue_main.lua 注入）
---@type table|nil
CombatState.mementoManager_ = nil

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
    local hp = stats.HP or 250
    local maxHp = stats.maxHP or hp  -- maxHP 优先；未设置时回退到 HP
    return {
        hp          = hp,
        maxHp       = maxHp,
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
    -- P3: MementoManager 引用
    ---@type table|nil
    self.mementoManager_ = nil

    print("[CombatState] Initialized - Player HP:" .. self.player_.hp
        .. " Enemy HP:" .. self.enemy_.hp)
    return self
end

--- 注入 MementoManager 引用
---@param mementoManager table MementoManager 实例
function CombatState:setMementoManager(mementoManager)
    self.mementoManager_ = mementoManager
    print("[CombatState] MementoManager injected")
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

    -- Hook: on_player_incoming_damage（玩家受伤前的减伤修正）
    if self.mementoManager_ and target == "player" then
        damage = self.mementoManager_:fireModifierHook("on_player_incoming_damage", {
            rawDamage   = damage,
            source      = source,
            playerHP    = self.player_.hp,
            playerMaxHP = self.player_.maxHp,
        }, "rawDamage")
        damage = math.max(0, math.floor(damage))
        if damage <= 0 then return end
    end

    local values = (target == "player") and self.player_ or self.enemy_
    local remaining = damage
    local shieldAbsorbed = 0

    -- 先扣盾
    if values.shield > 0 then
        shieldAbsorbed = math.min(values.shield, remaining)
        remaining = remaining - shieldAbsorbed
        self:apply(target, "shield", -shieldAbsorbed, source .. "/shield")

        -- Hook: on_shield_absorb（护盾吸收伤害时）
        if self.mementoManager_ and target == "player" then
            self.mementoManager_:fireHook("on_shield_absorb", {
                absorbed       = shieldAbsorbed,
                remainingShield = values.shield,  -- apply 已更新
                broken         = values.shield <= 0,
            })
        end
    end

    -- 剩余伤害扣血
    if remaining > 0 then
        self:apply(target, "hp", -remaining, source .. "/hp")
    end

    -- Hook: on_player_take_damage（玩家实际受到伤害后）
    if self.mementoManager_ and target == "player" then
        local result = self.mementoManager_:fireHook("on_player_take_damage", {
            rawDamage      = damage,
            actualDamage   = remaining,
            shieldAbsorbed = shieldAbsorbed,
            source         = source,
            currentHP      = values.hp,
        })
        -- 处理纪念品返回的棋盘操作（如 thorns_aura 的 destroyRandomGems）
        if result then
            if result.destroyRandomGems then
                EventBus.emit("memento_board_action", {
                    action   = "destroy",
                    count    = result.destroyRandomGems,
                    gemType  = result.gemType or nil,
                    source   = "on_player_take_damage",
                })
                print(string.format("[CombatState] Memento board action: destroy %d gems (type=%s)",
                    result.destroyRandomGems, tostring(result.gemType)))
            end
            if result.spawnSpecialGem then
                EventBus.emit("memento_board_action", {
                    action      = "spawn",
                    specialType = result.spawnSpecialGem,
                    count       = result.count or 1,
                    source      = "on_player_take_damage",
                })
            end
        end
    end

    -- Hook: on_player_deal_damage（玩家对敌人造成伤害后）
    if self.mementoManager_ and target == "enemy" then
        self.mementoManager_:fireHook("on_player_deal_damage", {
            damage      = damage,
            source      = source,
            isTrueDamage = false,
        })

        -- Hook: on_enemy_killed（敌人被击败时）
        if values.hp <= 0 then
            self.mementoManager_:fireHook("on_enemy_killed", {
                enemyName      = "enemy",
                enemyType      = "normal",
                overkillDamage = math.abs(values.hp),
            })
        end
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

    -- Hook: on_heal_calc（治疗量修正，仅对玩家 HP 回复生效）
    if self.mementoManager_ and target == "player" and field == "hp" and value > 0 then
        value = self.mementoManager_:fireModifierHook("on_heal_calc", {
            baseHeal  = value,
            source    = source or "",
            currentHP = oldValue,
            maxHP     = values.maxHp,
        }, "baseHeal")
    end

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

    -- Hook: on_shield_generated（护盾生成后通知）
    if self.mementoManager_ and target == "player" and field == "shield" and value > 0 then
        local actualGain = newValue - oldValue
        if actualGain > 0 then
            local result, blocked = self.mementoManager_:fireHook("on_shield_generated", {
                amount        = actualGain,
                currentShield = newValue,
                overflow      = value - actualGain,
            })
            -- 阻止类: 狂战士之魂 可阻止护盾生成
            if blocked then
                values.shield = oldValue
                print(string.format("[CombatState] Shield generation BLOCKED by memento (reverted %g → %g)",
                    newValue, oldValue))
            end
        end
    end

    -- Hook: on_critical_change（会心值变化通知）
    if self.mementoManager_ and target == "player" and field == "critical" and oldValue ~= newValue then
        -- 检查是否跨越阈值
        local crossedThreshold = nil
        local thresholds = { 25, 50, 100 }
        for _, t in ipairs(thresholds) do
            if (oldValue < t and newValue >= t) or (oldValue >= t and newValue < t) then
                crossedThreshold = t
                break
            end
        end
        self.mementoManager_:fireHook("on_critical_change", {
            oldValue         = oldValue,
            newValue         = newValue,
            crossedThreshold = crossedThreshold,
        })
    end
end

return CombatState
