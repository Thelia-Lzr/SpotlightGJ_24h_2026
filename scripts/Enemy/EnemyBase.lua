-- ============================================================================
-- Enemy/EnemyBase.lua - 敌机角色基类
-- 定义敌机属性结构、技能充能、doTurn 接口
-- 所有敌机角色（Scarecrow 等）继承此基类
-- ============================================================================

local EnemyBase = {}
EnemyBase.__index = EnemyBase

--- 创建敌机实例
---@param data table 敌机静态数据（由子类提供）
---@return table
function EnemyBase.new(data)
    local self = setmetatable({}, EnemyBase)

    -- 身份
    self.id      = data.id or "Unknown"
    self.name    = data.name or data.id or "Unknown"
    self.isTest  = data.isTest or false

    -- 基础属性
    self.stats = {
        HP  = data.HP or 100,
        ATK = data.ATK or 5,
    }

    -- 立绘资源
    self.portraits = data.portraits or {}
    self.avatar    = data.avatar or ""

    -- 技能定义
    self.skills = data.skills or {}

    -- 运行时技能充能状态
    self.skillCharges = {}
    for i = 1, #self.skills do
        self.skillCharges[i] = 0
    end

    return self
end

--- 获取 BattleConfig.enemy 所需的完整数据表
---@return table
function EnemyBase:toBattleConfig()
    return {
        id        = self.id,
        name      = self.name,
        stats     = {
            HP  = self.stats.HP,
            ATK = self.stats.ATK,
        },
        portraits = self.portraits,
        avatar    = self.avatar,
        skills    = self.skills,
    }
end

--- 执行普通攻击，返回伤害值
---@return number damage
function EnemyBase:getAttackDamage()
    return self.stats.ATK or 0
end

--- 推进所有技能充能 +1
---@return table|nil readySkills 充满的技能列表 { { index, skill } }
function EnemyBase:advanceCharges()
    local ready = {}
    for i, skill in ipairs(self.skills) do
        self.skillCharges[i] = (self.skillCharges[i] or 0) + 1
        if self.skillCharges[i] >= skill.maxCharge then
            ready[#ready + 1] = { index = i, skill = skill }
        end
    end
    return #ready > 0 and ready or nil
end

--- 释放技能（返回技能效果数据，子类覆盖实现具体效果）
---@param index number 技能索引
---@param combatState table CombatState 实例
---@return table|nil effectData 效果数据
function EnemyBase:useSkill(index, combatState)
    local skill = self.skills[index]
    if not skill then return nil end

    -- 重置充能
    self.skillCharges[index] = 0

    -- 默认行为：造成 skill.damage 伤害
    local damage = skill.damage or 0
    if damage > 0 then
        combatState:applyDamage("player", damage, "enemy_skill_" .. (skill.name or "?"))
    end

    print(string.format("[EnemyBase] %s uses skill: %s (damage: %g)",
        self.name, skill.name or "?", damage))

    return { skillName = skill.name, damage = damage }
end

--- 执行完整的敌方回合（子类可覆盖）
--- 默认流程：普通攻击 → 充能 → 充满释放
---@param combatState table CombatState 实例
---@return table turnResult { attack, chargedSkills, usedSkills }
function EnemyBase:doTurn(combatState)
    local result = {
        attack = nil,
        chargedSkills = nil,
        usedSkills = {},
    }

    -- 1. 普通攻击
    local atk = self:getAttackDamage()
    if atk > 0 then
        combatState:applyDamage("player", atk, "enemy_attack")
    end
    result.attack = { damage = atk }

    -- 2. 充能
    local readySkills = self:advanceCharges()
    result.chargedSkills = readySkills

    -- 3. 充满的技能自动释放
    if readySkills then
        for _, entry in ipairs(readySkills) do
            local effect = self:useSkill(entry.index, combatState)
            if effect then
                result.usedSkills[#result.usedSkills + 1] = effect
            end
        end
    end

    return result
end

--- 消除敌机反制宝石时的回调（子类覆盖）
---@param matchCount number 消除数量
---@param combatState table CombatState 实例
function EnemyBase:onCounterMatched(matchCount, combatState)
    -- 子类实现
end

return EnemyBase
