local M = {}
M.id        = "gem_polisher"
M.name      = "宝石打磨器"
M.desc      = "每消除一组宝石，获得2点护盾"
M.icon      = "\u{1f48e}"
M.iconImage = "image/memento/gem_polisher_20260329001826.png"
M.rarity    = "common"
M.category  = "detonation"
M.value     = 30
M.effect    = { type = "gems_shield", value = 2 }

M.hooks = {
    {
        name = "on_gems_settled",
        ---@param ctx table { gemType, count, clearMethod, totalDamage, totalShield, combo, combatState, ... }
        ---@param self table mementoData
        handler = function(ctx, self)
            -- Bug fix: grant +2 shield (was -2)
            if ctx.combatState then
                ctx.combatState:apply("player", "shield", self.effect.value, "gem_polisher")
            end
        end,
    },
}

return M
