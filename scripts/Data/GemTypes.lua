-- ============================================================================
-- Data/GemTypes.lua - 宝石类型定义
-- 5 种基础类型：攻击(物/法)、防御、会心、敌怪token、己方token
-- ============================================================================

local GemTypes = {}

-- 基础类型枚举
GemTypes.ATTACK       = "attack"        -- 攻击（物理/魔法，由自机决定）
GemTypes.DEFENSE      = "defense"       -- 防御
GemTypes.CRITICAL     = "critical"      -- 会心（gem_rune.png）
GemTypes.ENEMY_TOKEN  = "enemy_token"   -- 敌怪 token
GemTypes.PLAYER_TOKEN = "player_token"  -- 己方 token

-- 障碍类型（不参与匹配、不可交换）
GemTypes.OBSTACLE_STONE = "obstacle_stone"  -- 石块障碍（StoneGolem「大地震颤」生成）

-- 所有基础类型列表（用于棋盘生成时的随机选取）
-- 注意：障碍类型不在此列表中，不会被随机生成
GemTypes.ALL_TYPES = {
    GemTypes.ATTACK,
    GemTypes.DEFENSE,
    GemTypes.CRITICAL,
    GemTypes.ENEMY_TOKEN,
    GemTypes.PLAYER_TOKEN,
}

-- 特殊宝石标记（P3 使用，P0 预留）
GemTypes.SPECIAL_NONE    = "none"
GemTypes.SPECIAL_STRIPE  = "stripe"
GemTypes.SPECIAL_BOMB    = "bomb"
GemTypes.SPECIAL_RAINBOW = "rainbow"

-- 特殊宝石覆盖层图片（叠加在基础宝石贴图上，呼吸闪烁）
GemTypes.SPECIAL_OVERLAYS = {
    [GemTypes.SPECIAL_STRIPE]  = "image/gems/overlay_stripe.png",
    [GemTypes.SPECIAL_BOMB]    = "image/gems/overlay_bomb.png",
    [GemTypes.SPECIAL_RAINBOW] = "image/gems/overlay_rainbow.png",
}

-- 消除方式枚举
GemTypes.CLEAR_MATCH3      = "match3"
GemTypes.CLEAR_MATCH4      = "match4"
GemTypes.CLEAR_MATCH5      = "match5"
GemTypes.CLEAR_INDIRECT    = "indirect"
GemTypes.CLEAR_SKILL_FULL  = "skill_full"   -- 战技引爆（会心≥50 时 ×1.0 倍率）
GemTypes.CLEAR_ULTIMATE    = "ultimate"     -- 大绝「深渊潮汐」破坏（×0.6 倍率，带专属特效）

--- 判断宝石类型是否为障碍物（不可交换、不可消除）
---@param gemType string
---@return boolean
function GemTypes.isObstacle(gemType)
    return gemType == GemTypes.OBSTACLE_STONE
end

--- 根据 BattleConfig 构建宝石类型 → 图片路径的映射表
---@param battleConfig table BattleConfig 对象
---@return table<string, string> typeToImage
function GemTypes.buildImageMap(battleConfig)
    local map = {}

    -- 攻击宝石：由自机 normal_attack_type 决定（物理=剑，魔法=法杖）
    local atkType = battleConfig.player.normal_attack_type or "physical"
    if atkType == "physical" then
        map[GemTypes.ATTACK] = "image/gems/gem_sword.png"
    else
        map[GemTypes.ATTACK] = "image/gems/gem_staff.png"
    end

    -- 防御宝石：盾牌
    map[GemTypes.DEFENSE] = "image/gems/gem_shield.png"

    -- 会心宝石：符文
    map[GemTypes.CRITICAL] = "image/gems/gem_rune.png"

    -- 敌怪 token：由敌机 id 决定
    local enemyId = battleConfig.enemy.id or "Scarecrow"
    map[GemTypes.ENEMY_TOKEN] = "image/" .. enemyId .. "/" .. enemyId .. "_token.png"

    -- 己方 token：由自机 id 决定
    local playerId = battleConfig.player.id or "Thelia"
    map[GemTypes.PLAYER_TOKEN] = "image/" .. playerId .. "/" .. playerId .. "_token.png"

    -- 障碍类型
    map[GemTypes.OBSTACLE_STONE] = "image/gems/gem_stone_block.png"

    return map
end

return GemTypes
