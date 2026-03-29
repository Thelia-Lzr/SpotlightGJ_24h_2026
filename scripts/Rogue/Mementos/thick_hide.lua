local M = {}
M.id        = "thick_hide"
M.name      = "厚皮"
M.desc      = "每次受到伤害时减少2点固定伤害（最少受到1点）"
M.icon      = "\u{1f9be}"
M.iconImage = "image/memento/thick_hide_20260329002103.png"
M.rarity    = "common"
M.category  = "tank"
M.value     = 25
M.effect    = { type = "damage_reduce", value = 2 }

M.hooks = {
    {
        name = "on_player_incoming_damage",
        ---@param ctx table { rawDamage, source, playerHP, playerMaxHP, combatState, ... }
        ---@param self table mementoData
        ---@return number modified rawDamage
        handler = function(ctx, self)
            local reduced = ctx.rawDamage - self.effect.value
            -- Bug fix: use math.max to guarantee at least 1 damage
            return math.max(1, reduced)
        end,
    },
}

return M
