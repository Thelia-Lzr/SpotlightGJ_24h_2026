local M = {}
M.id        = "combo_charm"
M.name      = "连击挂饰"
M.desc      = "每次 combo（2 连击起）恢复 10 HP"
M.icon      = "\u{1f4ab}"
M.iconImage = "image/memento/combo_charm_20260329001931.png"
M.rarity    = "common"
M.category  = "tidal"
M.value     = 25
M.effect    = { type = "combo_heal", threshold = 2, value = 10 }
M.hooks = {
    {
        name = "on_gems_settled",
        handler = function(ctx, self)
            if ctx.combo and ctx.combo >= self.effect.threshold and ctx.combatState then
                ctx.combatState:apply("player", "hp", self.effect.value, "memento_heal")
            end
        end,
    },
}
return M
