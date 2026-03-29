local M = {}
M.id        = "shield_overflow"
M.name      = "护盾溢出"
M.desc      = "护盾超出上限时，溢出部分转化为对敌人的伤害"
M.icon      = "\u{1f4a0}"
M.iconImage = "image/memento/shield_overflow_20260329002107.png"
M.rarity    = "uncommon"
M.category  = "tank"
M.value     = 60
M.effect    = { type = "shield_overflow_damage" }
M.hooks = {
    {
        name = "on_shield_generated",
        handler = function(ctx, self)
            if ctx.overflow and ctx.overflow > 0 and ctx.combatState then
                ctx.combatState:applyDamage("enemy", ctx.overflow, "memento_overflow")
            end
        end,
    },
}
return M
