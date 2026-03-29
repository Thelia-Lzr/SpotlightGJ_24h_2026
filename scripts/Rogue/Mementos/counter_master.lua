local M = {}
M.id        = "counter_master"
M.name      = "反制大师"
M.desc      = "受到攻击时反弹30%伤害"
M.icon      = "\u{1f91a}"
M.iconImage = "image/memento/counter_master_20260329002234.png"
M.rarity    = "uncommon"
M.category  = "enemy_interact"
M.value     = 55
M.effect    = { type = "damage_reflect", ratio = 0.30 }

M.hooks = {
    {
        name = "on_player_take_damage",
        ---@param ctx table { rawDamage, actualDamage, shieldAbsorbed, source, currentHP, combatState, ... }
        ---@param self table mementoData
        handler = function(ctx, self)
            -- Bug fix: removed random check; always reflect 30% of actual damage
            local reflectDmg = math.floor(ctx.actualDamage * self.effect.ratio)
            if reflectDmg > 0 and ctx.combatState then
                ctx.combatState:applyDamage("enemy", reflectDmg, "counter_master_reflect")
                print(string.format("[counter_master] Reflected %d damage to enemy", reflectDmg))
            end
        end,
    },
}

return M
