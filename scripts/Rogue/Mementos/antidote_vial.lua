local M = {}
M.id        = "antidote_vial"
M.name      = "毒抗药剂"
M.desc      = "受到debuff伤害时，减少50%伤害"
M.icon      = "\u{1f9ea}"
M.iconImage = "image/memento/antidote_vial_20260329001537.png"
M.rarity    = "uncommon"
M.category  = "defense"
M.value     = 40
M.effect    = { type = "debuff_damage_reduce", ratio = 0.50 }

M.hooks = {
    {
        name = "on_debuff_damage",
        ---@param ctx table { debuffType, rawDamage, stacks, combatState, ... }
        ---@param self table mementoData
        ---@return number modified rawDamage
        handler = function(ctx, self)
            -- Reduce all debuff damage by 50%
            return math.floor(ctx.rawDamage * self.effect.ratio)
        end,
    },
}

return M
