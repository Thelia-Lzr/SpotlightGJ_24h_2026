local M = {}
M.id        = "reflect_shield"
M.name      = "反射护盾"
M.desc      = "护盾吸收伤害时，反弹 30% 给敌人"
M.icon      = "\u{1fa9e}"
M.iconImage = "image/memento/reflect_shield_20260329002104.png"
M.rarity    = "uncommon"
M.category  = "tank"
M.value     = 65
M.effect    = { type = "shield_reflect", percent = 0.30 }
M.hooks = {
    {
        name = "on_shield_absorb",
        handler = function(ctx, self)
            if ctx.absorbed and ctx.absorbed > 0 and ctx.combatState then
                local reflected = math.floor(ctx.absorbed * self.effect.percent)
                if reflected > 0 then
                    ctx.combatState:applyDamage("enemy", reflected, "memento_reflect")
                end
            end
        end,
    },
}
return M
