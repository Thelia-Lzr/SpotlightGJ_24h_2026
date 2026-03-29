local M = {}
M.id        = "breaker_fang"
M.name      = "破甲之牙"
M.desc      = "4消攻击宝石额外 +5 伤害"
M.icon      = "\u{1f5e1}\u{fe0f}"
M.iconImage = "image/memento/breaker_fang_20260329001828.png"
M.rarity    = "uncommon"
M.category  = "gem_effect"
M.value     = 55
M.effect    = { type = "match4_bonus", value = 5 }
M.hooks = {
    {
        name = "on_gems_settled",
        handler = function(ctx, self)
            if ctx.count and ctx.count >= 4 and ctx.gemType == "attack" and ctx.combatState then
                ctx.combatState:applyDamage("enemy", self.effect.value, "memento_breaker")
            end
        end,
    },
}
return M
