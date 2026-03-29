local M = {}
M.id        = "regen_armor"
M.name      = "再生甲"
M.desc      = "HP 低于 50% 时，防御宝石消除额外回复 3 HP"
M.icon      = "\u{1f9e9}"
M.iconImage = "image/memento/regen_armor_20260329002108.png"
M.rarity    = "uncommon"
M.category  = "tank"
M.value     = 50
M.effect    = { type = "low_hp_defense_heal", threshold = 0.5, value = 3 }
M.hooks = {
    {
        name = "on_gem_cleared",
        handler = function(ctx, self)
            if ctx.gemType == "defense" and ctx.combatState then
                local pv = ctx.combatState:getPlayer()
                if pv.hp / pv.maxHp < self.effect.threshold then
                    ctx.combatState:apply("player", "hp", self.effect.value, "memento_heal")
                end
            end
        end,
    },
}
return M
