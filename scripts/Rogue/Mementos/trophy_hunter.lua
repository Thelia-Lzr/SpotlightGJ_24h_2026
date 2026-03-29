local M = {}
M.id        = "trophy_hunter"
M.name      = "奖杯猎人"
M.desc      = "击败敌人时额外造成过量伤害的50%真伤"
M.icon      = "\u{1f3c6}"
M.iconImage = "image/memento/trophy_hunter_20260329002235.png"
M.rarity    = "uncommon"
M.category  = "enemy_interact"
M.value     = 80
M.effect    = { type = "overkill_bonus", ratio = 0.50 }

M.hooks = {
    {
        name = "on_enemy_killed",
        ---@param ctx table { enemyName, enemyType, overkillDamage, combatState, ... }
        ---@param self table mementoData
        handler = function(ctx, self)
            -- Record overkill bonus for reward processing (handled by RunManager)
            local bonusDamage = math.floor((ctx.overkillDamage or 0) * self.effect.ratio)
            if bonusDamage > 0 then
                print(string.format("[trophy_hunter] Enemy %s killed with %d overkill -> %d bonus true damage",
                    ctx.enemyName or "?", ctx.overkillDamage or 0, bonusDamage))
            end
        end,
    },
}

return M
