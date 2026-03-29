-- ============================================================================
-- Character/CharacterBase.lua - 自机角色基类
-- 定义自机角色的属性结构和 7 个技能接口
-- 所有自机角色（Thelia 等）继承此基类
-- ============================================================================

local CharacterBase = {}
CharacterBase.__index = CharacterBase

--- 创建角色实例
---@param data table 角色静态数据（由子类提供）
---@return table
function CharacterBase.new(data)
    local self = setmetatable({}, CharacterBase)

    -- 身份
    self.id                 = data.id or "Unknown"
    self.name               = data.name or data.id or "Unknown"
    self.normal_attack_type = data.normal_attack_type or "physical"

    -- 基础属性
    self.stats = {
        HP    = data.HP or 250,
        ATK   = data.ATK or 6,
        MAG   = data.MAG or 8,
        DEF   = data.DEF or 4,
        FOCUS = data.FOCUS or 1.0,
    }

    -- 立绘资源
    self.portraits    = data.portraits or {}
    self.portraitVine  = data.portraitVine or nil
    self.portraitStone = data.portraitStone or nil
    self.avatar        = data.avatar or ""

    -- 技能充能上限
    self.maxCharge    = data.maxCharge or 7
    self.maxUltCharge = data.maxUltCharge or 5

    -- 技能定义（子类覆盖）
    self.skillAdjust  = data.skillAdjust or nil   -- 调整技能（被动）
    self.skillBattle  = data.skillBattle or nil    -- 战技（主动）
    self.skillUltimate = data.skillUltimate or nil -- 大绝（主动）

    return self
end

--- 获取 BattleConfig.player 所需的完整数据表
---@return table
function CharacterBase:toBattleConfig()
    return {
        id                 = self.id,
        name               = self.name,
        normal_attack_type = self.normal_attack_type,
        stats = {
            HP         = self.stats.HP,
            ATK        = self.stats.ATK,
            MAG        = self.stats.MAG,
            DEF        = self.stats.DEF,
            FOCUS      = self.stats.FOCUS,
            maxCharge    = self.maxCharge,
            maxUltCharge = self.maxUltCharge,
        },
        portraits    = self.portraits,
        portraitVine  = self.portraitVine,
        portraitStone = self.portraitStone,
        avatar        = self.avatar,
        -- 技能定义（供 UI 显示名称/描述）
        skillBattle   = self.skillBattle,
        skillUltimate = self.skillUltimate,
        skillAdjust   = self.skillAdjust,
    }
end

-- ============================================================================
-- 7 个技能接口（子类需覆盖实现）
-- ============================================================================

--- 1. 调整技能：消除调整宝石时自动触发
--- @param sum number 等效宝石数量 floor(消除数 × 倍率)
--- @param clearCount number 实际消除数量（用于 FOCUS 计算）
--- @param combatState table CombatState 实例
function CharacterBase:onAdjustGemCleared(sum, clearCount, combatState)
    -- 子类实现
end

--- 2. 战技：主动释放
--- @param combatState table CombatState 实例
--- @param board table Board 实例
--- @return boolean 是否成功释放
function CharacterBase:useBattleSkill(combatState, board)
    -- 子类实现
    return false
end

--- 3. 大绝：主动释放
--- @param combatState table CombatState 实例
--- @param board table Board 实例
--- @return boolean 是否成功释放
function CharacterBase:useUltimate(combatState, board)
    -- 子类实现
    return false
end

--- 4. 回合开始钩子（tick 类 buff 伤害等）
--- @param combatState table CombatState 实例
function CharacterBase:onTurnStart(combatState)
    -- 子类实现
end

--- 4b. 回合结束钩子（buff 衰减等）
--- @param combatState table CombatState 实例
function CharacterBase:onTurnEnd(combatState)
    -- 子类实现
end

--- 5. 战斗开始钩子
--- @param combatState table CombatState 实例
function CharacterBase:onBattleStart(combatState)
    -- 子类实现
end

--- 6. combo 结束钩子（判定大绝充能等）
--- @param combo number 本次 combo 数
--- @param combatState table CombatState 实例
function CharacterBase:onComboEnd(combo, combatState)
    -- 子类实现
end

--- 7. 获取会心强化等级（0/25/50/100）
--- @param combatState table CombatState 实例
--- @return number 当前会心阈值等级
function CharacterBase:getCriticalTier(combatState)
    local crit = combatState:getPlayer().critical
    if crit >= 100 then return 100
    elseif crit >= 50 then return 50
    elseif crit >= 25 then return 25
    else return 0
    end
end

return CharacterBase
