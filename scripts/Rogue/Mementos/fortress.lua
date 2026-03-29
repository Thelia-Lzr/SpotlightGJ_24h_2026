local M = {}
M.id        = "fortress"
M.name      = "铁壁堡垒"
M.desc      = "生命值高于80%时，受到的伤害减少30%"
M.icon      = "\u{1f3f0}"
M.iconImage = "image/memento/fortress_20260329002106.png"
M.rarity    = "rare"
M.category  = "tank"
M.value     = 150
M.effect    = { type = "fortress_damage_reduction", hpThreshold = 0.80, reduction = 0.30 }
M.hooks = {
    {
        name = "on_player_incoming_damage",
        ---@param ctx table { rawDamage, source, playerHP, playerMaxHP, combatState }
        ---@param self table mementoData
        handler = function(ctx, self)
            if ctx.playerMaxHP and ctx.playerMaxHP > 0 then
                local hpRatio = ctx.playerHP / ctx.playerMaxHP
                if hpRatio > 0.80 then
                    return ctx.rawDamage * 0.7
                end
            end
            return ctx.rawDamage
        end,
    },
}
return M
