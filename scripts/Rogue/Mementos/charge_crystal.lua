local M = {}
M.id        = "charge_crystal"
M.name      = "蓄力水晶"
M.desc      = "每回合战技充能 +1"
M.icon      = "\u{1f48e}"
M.iconImage = "image/memento/charge_crystal_20260329001831.png"
M.rarity    = "common"
M.category  = "skill"
M.value     = 35
M.effect    = { type = "turn_charge_bonus", value = 1 }
M.hooks = {
    {
        name = "on_turn_end",
        handler = function(ctx, self)
            if ctx.combatState then
                ctx.combatState:apply("player", "charge", self.effect.value, "memento")
            end
        end,
    },
}
return M
