-- ============================================================================
-- Enemy/Slime.lua - 史莱姆敌机角色
-- 第一章普通怪，入门级敌人
-- 反制效果：下次普攻伤害减半
-- ============================================================================

local EnemyBase = require("Enemy.EnemyBase")

local Slime = {}
Slime.__index = Slime
setmetatable(Slime, { __index = EnemyBase })

-- 静态角色数据
local SLIME_DATA = {
    id     = "Slime",
    name   = "\u{53f2}\u{83b1}\u{59c6}",  -- 史莱姆
    isTest = false,

    -- 基础属性
    HP  = 145,
    ATK = 10,

    -- 立绘资源（占位路径，待美术提供）
    portraits = {
        "image/Slime/Slime_1.png",
    },
    avatar = "image/Slime/Slime_Avatar.png",

    -- 反制宝石
    counterToken = "image/Slime/Slime_token.png",

    -- 技能定义
    skills = {
        {
            name       = "\u{51dd}\u{80f6}\u{5f39}\u{5c04}",  -- 凝胶弹射
            desc       = "\u{5411}\u{73a9}\u{5bb6}\u{5f39}\u{5c04}\u{4e00}\u{56e2}\u{51dd}\u{80f6}\u{ff0c}\u{9020}\u{6210} 24 \u{70b9}\u{4f24}\u{5bb3}\u{3002}",
            maxCharge  = 3,
            damage     = 24,
        },
    },
}

--- 创建 Slime 实例
---@return table
function Slime.new()
    local self = EnemyBase.new(SLIME_DATA)
    setmetatable(self, Slime)
    self.nextAttackHalved_ = false
    return self
end

--- 获取 Slime 的静态数据
---@return table
function Slime.getData()
    return SLIME_DATA
end

--- 覆盖：普攻伤害（反制效果可能减半）
---@return number damage
function Slime:getAttackDamage()
    local dmg = self.stats.ATK or 0
    if self.nextAttackHalved_ then
        dmg = math.floor(dmg / 2)
        self.nextAttackHalved_ = false
        print("[Slime] \u{8f6f}\u{5316}\u{751f}\u{6548}: \u{666e}\u{653b}\u{4f24}\u{5bb3}\u{51cf}\u{534a}")
    end
    return dmg
end

--- 覆盖：消除反制宝石 → 下次普攻减半
---@param matchCount number
---@param combatState table
function Slime:onCounterMatched(matchCount, combatState)
    self.nextAttackHalved_ = true
    print(string.format("[Slime] \u{53cd}\u{5236}\u{5b9d}\u{77f3}\u{6d88}\u{9664} x%d: \u{4e0b}\u{6b21}\u{666e}\u{653b}\u{51cf}\u{534a}", matchCount))
end

return Slime
