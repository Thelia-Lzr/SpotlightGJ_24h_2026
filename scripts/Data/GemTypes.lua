-- ============================================================================
-- Data/GemTypes.lua - 宝石类型定义
-- 5 种基础类型 + 反制宝石（由敌机决定）
-- ============================================================================

local GemTypes = {}

-- 基础类型枚举
GemTypes.ATTACK   = "attack"
GemTypes.DEFENSE  = "defense"
GemTypes.ADJUST   = "adjust"
GemTypes.CHARGE   = "charge"
GemTypes.COUNTER  = "counter"

-- 所有基础类型列表（用于棋盘生成时的随机选取）
GemTypes.ALL_TYPES = {
    GemTypes.ATTACK,
    GemTypes.DEFENSE,
    GemTypes.ADJUST,
    GemTypes.CHARGE,
    GemTypes.COUNTER,
}

-- 特殊宝石标记（P3 使用，P0 预留）
GemTypes.SPECIAL_NONE    = "none"
GemTypes.SPECIAL_STRIPE  = "stripe"
GemTypes.SPECIAL_BOMB    = "bomb"
GemTypes.SPECIAL_RAINBOW = "rainbow"

-- 消除方式枚举
GemTypes.CLEAR_MATCH3    = "match3"
GemTypes.CLEAR_MATCH4    = "match4"
GemTypes.CLEAR_MATCH5    = "match5"
GemTypes.CLEAR_INDIRECT  = "indirect"

--- 根据 BattleConfig 构建宝石类型 → 图片路径的映射表
---@param battleConfig table BattleConfig 对象
---@return table<string, string> typeToImage
function GemTypes.buildImageMap(battleConfig)
    local Config = require("Core.Config")
    local map = {}

    -- 攻击宝石：由自机 normal_attack_type 决定
    local atkType = battleConfig.player.normal_attack_type or "physical"
    if atkType == "physical" then
        map[GemTypes.ATTACK] = Config.GEM_IMAGES.attack_physical
    else
        map[GemTypes.ATTACK] = Config.GEM_IMAGES.attack_magical
    end

    -- 防御、调整：固定形态
    map[GemTypes.DEFENSE] = Config.GEM_IMAGES.defense
    map[GemTypes.ADJUST]  = Config.GEM_IMAGES.adjust

    -- 充能宝石：由自机 charge_gem_shape 决定
    local chargeShape = battleConfig.player.charge_gem_shape or "gear"
    map[GemTypes.CHARGE] = Config.CHARGE_IMAGES[chargeShape]
        or Config.CHARGE_IMAGES.gear

    -- 反制宝石：由敌机 counter_gem_shape 决定，使用敌机 token 图片
    local enemyId = battleConfig.enemy.id or "Scarecrow"
    map[GemTypes.COUNTER] = "image/" .. enemyId .. "/" .. enemyId .. "_token.png"

    return map
end

return GemTypes
