-- ============================================================================
-- Rogue/Mementos/tidal_force.lua - 潮汐之力
-- 消除水属性(defense)宝石时，50%概率恢复3点生命值
-- Hook: on_gem_cleared (per-gem event hook)
-- Bug fix: previous version used on_gem_multiplier_calc with combo threshold
-- which was wrong hook and wrong description. Now correctly hooks
-- on_gem_cleared and checks gemType == "defense" with proper probability.
-- ============================================================================

local M = {}
M.id        = "tidal_force"
M.name      = "潮汐之力"
M.desc      = "消除水属性(defense)宝石时，50%概率恢复3点生命值"
M.icon      = "\u{1f30a}"
M.iconImage = "image/memento/tidal_force_20260329001933.png"
M.rarity    = "uncommon"
M.category  = "tidal"
M.value     = 70
M.effect    = { type = "defense_heal", chance = 0.50, healAmount = 3 }
M.hooks = {
    {
        name = "on_gem_cleared",
        ---@param ctx table { gemType, clearMethod, position, isSpecial, combo, combatState }
        ---@param mementoData table
        handler = function(ctx, mementoData)
            if ctx.gemType == "defense" and ctx.combatState then
                local chance = mementoData and mementoData.effect.chance or 0.50
                if math.random() < chance then
                    local heal = mementoData and mementoData.effect.healAmount or 3
                    ctx.combatState:apply("player", "hp", heal, "tidal_force")
                    print(string.format("[Memento:tidal_force] Defense gem cleared, healed %d HP", heal))
                end
            end
        end,
    },
}
return M
