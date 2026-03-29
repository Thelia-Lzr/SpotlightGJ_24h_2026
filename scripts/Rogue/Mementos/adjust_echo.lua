local M = {}
M.id        = "adjust_echo"
M.name      = "调整回声"
M.desc      = "调整宝石消除时，额外获得1点大绝充能"
M.icon      = "\u{1f503}"
M.iconImage = "image/memento/adjust_echo_20260329001703.png"
M.rarity    = "uncommon"
M.category  = "nano"
M.value     = 55
M.effect    = { type = "adjust_ult_charge", value = 1 }

M.hooks = {
    {
        name = "on_adjust_skill_trigger",
        ---@param ctx table { sum, clearCount, combatState, ... }
        ---@param self table mementoData
        handler = function(ctx, self)
            -- Bug fix: removed nil triggerCount access; grant ultCharge directly
            if ctx.combatState then
                ctx.combatState:apply("player", "ultCharge", self.effect.value, "adjust_echo")
                print(string.format("[adjust_echo] Granted %d ultCharge on adjust skill trigger",
                    self.effect.value))
            end
        end,
    },
}

return M
