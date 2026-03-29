local M = {}
M.id        = "gambler_dice"
M.name      = "赌徒骰子"
M.desc      = "每次消除结算时，伤害随机 x0.5 或 x2.0"
M.icon      = "\u{1f3b2}"
M.iconImage = "image/memento/gambler_dice_20260329002232.png"
M.rarity    = "uncommon"
M.category  = "risk"
M.value     = 45
M.effect    = { type = "gambler", low = 0.5, high = 2.0 }
M.hooks = {
    {
        name = "on_damage_calc",
        handler = function(ctx, self)
            local multiplier = math.random() < 0.5 and self.effect.low or self.effect.high
            return math.floor(ctx.rawDamage * multiplier)
        end,
    },
}
return M
