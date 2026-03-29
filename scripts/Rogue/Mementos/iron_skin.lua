local M = {}
M.id        = "iron_skin"
M.name      = "铁皮肤"
M.desc      = "每回合开始获得 2 点护盾"
M.icon      = "\u{1f9f1}"
M.iconImage = "image/memento/iron_skin_20260329002105.png"
M.rarity    = "common"
M.category  = "tank"
M.value     = 30
M.effect    = { type = "turn_start_shield", value = 2 }
M.hooks = {
    {
        name = "on_turn_start",
        handler = function(ctx, self)
            if ctx.combatState then
                ctx.combatState:apply("player", "shield", self.effect.value, "memento")
            end
        end,
    },
}
return M
