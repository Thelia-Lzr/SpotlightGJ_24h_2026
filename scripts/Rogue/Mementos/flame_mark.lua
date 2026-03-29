local M = {}
M.id        = "flame_mark"
M.name      = "烈焰印记"
M.desc      = "攻击宝石消除时额外造成 1 点灼烧伤害"
M.icon      = "\u{1f525}"
M.iconImage = "image/memento/sharp_blade_20260329001542.png"
M.rarity    = "uncommon"
M.category  = "gem_effect"
M.value     = 45
M.effect    = { type = "gem_bonus_damage", gemType = "attack", value = 1 }
M.hooks = {
    {
        name = "on_gem_cleared",
        handler = function(ctx, self)
            if ctx.gemType == "attack" and ctx.combatState then
                ctx.combatState:applyDamage("enemy", self.effect.value, "memento_burn")
            end
        end,
    },
}
return M
