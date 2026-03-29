local M = {}
M.id        = "nano_seed"
M.name      = "纳米种子"
M.desc      = "调整宝石消除时额外恢复 2 HP"
M.icon      = "\u{1f9ec}"
M.iconImage = "image/memento/nano_seed_20260329001700.png"
M.rarity    = "common"
M.category  = "nano"
M.value     = 25
M.effect    = { type = "adjust_heal", value = 2 }
M.hooks = {
    {
        name = "on_gem_cleared",
        handler = function(ctx, self)
            if ctx.gemType == "adjust" and ctx.combatState then
                ctx.combatState:apply("player", "hp", self.effect.value, "memento_heal")
            end
        end,
    },
}
return M
