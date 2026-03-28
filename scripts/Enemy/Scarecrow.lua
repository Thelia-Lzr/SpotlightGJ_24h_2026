-- ============================================================================
-- Enemy/Scarecrow.lua - 稻草人敌机角色
-- 测试用沙包角色（训练靶），HP 无限，ATK 0，技能"摇摇晃晃"无效果
-- ============================================================================

local EnemyBase = require("Enemy.EnemyBase")

local Scarecrow = {}
Scarecrow.__index = Scarecrow
setmetatable(Scarecrow, { __index = EnemyBase })

-- 静态角色数据
local SCARECROW_DATA = {
    id     = "Scarecrow",
    name   = "稻草人",
    isTest = true,

    -- 基础属性
    HP  = math.huge,   -- 永远不会被击败
    ATK = 0,           -- 不造成任何伤害

    -- 立绘资源
    portraits = {
        "image/Scarecrow/Scarecrow_1.png",
        "image/Scarecrow/Scarecrow_2.png",
        "image/Scarecrow/Scarecrow_3.png",
    },
    avatar = "image/Scarecrow/Scarecrow_Avatar.png",

    -- 反制宝石
    counterToken = "image/Scarecrow/Scarecrow_token.png",

    -- 技能定义
    skills = {
        {
            name       = "摇摇晃晃",
            desc       = "稻草人晃了晃身体，什么也没发生。",
            maxCharge  = 3,
            damage     = 0,   -- 无伤害
        },
    },
}

--- 创建 Scarecrow 实例
---@return table
function Scarecrow.new()
    local self = EnemyBase.new(SCARECROW_DATA)
    setmetatable(self, Scarecrow)
    return self
end

--- 获取 Scarecrow 的静态数据（无需创建实例）
---@return table
function Scarecrow.getData()
    return SCARECROW_DATA
end

--- 覆盖：技能释放（摇摇晃晃 — 无任何效果）
---@param index number 技能索引
---@param combatState table CombatState 实例
---@return table|nil effectData
function Scarecrow:useSkill(index, combatState)
    local skill = self.skills[index]
    if not skill then return nil end

    -- 重置充能
    self.skillCharges[index] = 0

    -- 无效果，只打日志
    print(string.format("[Scarecrow] 摇摇晃晃：稻草人晃了晃身体，什么也没发生。"))

    return { skillName = skill.name, damage = 0 }
end

--- 覆盖：消除反制宝石无效果
---@param matchCount number
---@param combatState table
function Scarecrow:onCounterMatched(matchCount, combatState)
    -- 稻草人反制宝石无任何效果
    print(string.format("[Scarecrow] 反制宝石消除 ×%g，无事发生", matchCount))
end

return Scarecrow
