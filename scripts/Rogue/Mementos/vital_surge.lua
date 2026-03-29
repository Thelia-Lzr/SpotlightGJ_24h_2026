local M = {}
M.id        = "vital_surge"
M.name      = "生机涌动"
M.desc      = "纳米修复的治疗量 x1.5"
M.icon      = "\u{1f49a}"
M.iconImage = "image/memento/vital_surge_20260329001701.png"
M.rarity    = "uncommon"
M.category  = "nano"
M.value     = 65
M.effect    = { type = "heal_multiplier", multiplier = 1.5 }
M.hooks = {
    {
        name = "on_heal_calc",
        handler = function(ctx, self)
            if ctx.source == "adjust_skill" or ctx.source == "nano_repair" then
                return math.floor((ctx.baseHeal or 0) * self.effect.multiplier)
            end
            return nil
        end,
    },
}
return M
