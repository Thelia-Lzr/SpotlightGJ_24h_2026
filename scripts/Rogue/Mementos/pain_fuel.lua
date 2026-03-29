local M = {}
M.id        = "pain_fuel"
M.name      = "痛苦燃料"
M.desc      = "受到伤害时，战技充能 +1"
M.icon      = "\u{1f4a2}"
M.iconImage = "image/memento/pain_fuel_20260329002105.png"
M.rarity    = "uncommon"
M.category  = "tank"
M.value     = 75
M.effect    = { type = "damage_charge", value = 1 }
M.hooks = {
    {
        name = "on_player_take_damage",
        handler = function(ctx, self)
            if ctx.actualDamage and ctx.actualDamage > 0 and ctx.combatState then
                ctx.combatState:apply("player", "charge", self.effect.value, "memento")
            end
        end,
    },
}
return M
