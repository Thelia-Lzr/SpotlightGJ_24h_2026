-- ============================================================================
-- Rogue/Mementos/nano_amplifier.lua - 纳米增幅器
-- 纳米机械附加伤害+50%
-- Hook: on_nano_damage_calc (modifier, modifyField="baseDamage")
-- Bug fix: previous version replaced baseDamage with layers * perLayer,
-- ignoring the actual baseDamage calculated by Settlement. Now correctly
-- applies a flat 1.5x multiplier to the incoming baseDamage value.
-- ============================================================================

local M = {}
M.id        = "nano_amplifier"
M.name      = "纳米增幅器"
M.desc      = "纳米机械附加伤害+50%"
M.icon      = "\u{1f52c}"
M.iconImage = "image/memento/nano_amplifier_20260329001659.png"
M.rarity    = "uncommon"
M.category  = "nano"
M.value     = 70
M.effect    = { type = "nano_damage_boost", multiplier = 1.5 }
M.hooks = {
    {
        name = "on_nano_damage_calc",
        ---@param ctx table { baseDamage, layers }
        ---@param mementoData table
        ---@return number modified baseDamage
        handler = function(ctx, mementoData)
            local multiplier = mementoData and mementoData.effect.multiplier or 1.5
            local result = ctx.baseDamage * multiplier
            print(string.format("[Memento:nano_amplifier] nano damage %.1f x%.1f = %.1f",
                ctx.baseDamage, multiplier, result))
            return result
        end,
    },
}
return M
