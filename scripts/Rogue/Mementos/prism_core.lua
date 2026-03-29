local M = {}
M.id        = "prism_core"
M.name      = "棱镜核心"
M.desc      = "彩虹宝石消除同色宝石时，每颗额外造成 2 伤害"
M.icon      = "\u{1f308}"
M.iconImage = "image/memento/prism_core_20260329001832.png"
M.rarity    = "uncommon"
M.category  = "detonation"
M.value     = 55
M.effect    = { type = "rainbow_bonus_damage", perGem = 2 }
M.hooks = {
    {
        name = "on_gems_settled",
        handler = function(ctx, self)
            if ctx.clearMethod == "rainbow" and ctx.count and ctx.combatState then
                local bonus = ctx.count * self.effect.perGem
                ctx.combatState:applyDamage("enemy", bonus, "memento_prism")
            end
        end,
    },
}
return M
