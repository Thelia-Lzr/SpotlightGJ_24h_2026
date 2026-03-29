local M = {}
M.id        = "swift_boots"
M.name      = "迅捷之靴"
M.desc      = "每回合获得3点护盾"
M.icon      = "\u{1f462}"
M.iconImage = "image/memento/swift_boots_20260329001534.png"
M.rarity    = "common"
M.category  = "general"
M.value     = 25
M.effect    = { type = "turn_shield", value = 3 }

M.hooks = {
    {
        name = "on_turn_start",
        ---@param ctx table { turnNumber, playerHP, playerMaxHP, enemyHP, combatState, ... }
        ---@param self table mementoData
        handler = function(ctx, self)
            if ctx.combatState then
                ctx.combatState:apply("player", "shield", self.effect.value, "swift_boots")
            end
        end,
    },
}

return M
