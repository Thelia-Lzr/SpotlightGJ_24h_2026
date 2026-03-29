local M = {}
M.id        = "regen_seed"
M.name      = "回生之种"
M.desc      = "每回合结束恢复 3 HP"
M.icon      = "\u{1f331}"
M.iconImage = "image/memento/regen_seed_20260329001542.png"
M.rarity    = "uncommon"
M.category  = "sustain"
M.value     = 60
M.effect    = { type = "turn_end_heal", value = 3 }
M.hooks = {
    {
        name = "on_turn_end",
        handler = function(ctx, self)
            if ctx.combatState then
                ctx.combatState:apply("player", "hp", self.effect.value, "memento_heal")
            end
        end,
    },
}
return M
