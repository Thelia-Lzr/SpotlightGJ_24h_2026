-- ============================================================================
-- Rogue/Mementos/chain_amplifier.lua - 连锁增幅
-- 连击(combo)数每增加1，该组消除伤害额外+10%
-- Hook: on_gem_multiplier_calc (modifier, modifyField="rawValue")
-- Bug fix: previous version checked clearMethod == "special_chain" which
-- was wrong; now applies combo-based scaling to rawValue unconditionally.
-- ============================================================================

local M = {}
M.id        = "chain_amplifier"
M.name      = "连锁增幅"
M.desc      = "连击(combo)数每增加1，该组消除伤害额外+10%"
M.icon      = "\u{1f517}"
M.iconImage = "image/memento/chain_amplifier_20260329001825.png"
M.rarity    = "uncommon"
M.category  = "detonation"
M.value     = 75
M.effect    = { type = "combo_damage_scale", perCombo = 0.10 }
M.hooks = {
    {
        name = "on_gem_multiplier_calc",
        ---@param ctx table { baseMultiplier, gemType, clearMethod, combo, rawValue }
        ---@param mementoData table this memento's data
        ---@return number modified rawValue
        handler = function(ctx, mementoData)
            local combo = ctx.combo or 0
            if combo <= 0 then
                return ctx.rawValue
            end
            local perCombo = mementoData and mementoData.effect.perCombo or 0.10
            local multiplier = 1 + combo * perCombo
            local result = ctx.rawValue * multiplier
            print(string.format("[Memento:chain_amplifier] combo=%d, rawValue %.1f x%.2f = %.1f",
                combo, ctx.rawValue, multiplier, result))
            return result
        end,
    },
}
return M
