local M = {}
M.id        = "blood_pact"
M.name      = "血之契约"
M.desc      = "攻击宝石消除额外 +3 伤害，每回合开始失去 2 HP"
M.icon      = "\u{1fa78}"
M.iconImage = "image/memento/blood_pact_20260329002231.png"
M.rarity    = "uncommon"
M.category  = "risk"
M.value     = 70
M.effect    = { type = "blood_pact", bonusDamage = 3, hpCost = 2 }
M.hooks = {
    {
        name = "on_gem_cleared",
        handler = function(ctx, self)
            if ctx.gemType == "attack" and ctx.combatState then
                ctx.combatState:applyDamage("enemy", self.effect.bonusDamage, "memento_blood")
            end
        end,
    },
    {
        name = "on_turn_start",
        handler = function(ctx, self)
            if ctx.combatState then
                ctx.combatState:apply("player", "hp", -self.effect.hpCost, "memento_blood_cost")
            end
        end,
    },
}
return M
