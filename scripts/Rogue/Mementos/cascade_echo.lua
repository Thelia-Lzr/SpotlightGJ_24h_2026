local M = {}
M.id        = "cascade_echo"
M.name      = "级联回声"
M.desc      = "大绝的随机破坏数量 +3"
M.icon      = "\u{1f30a}"
M.iconImage = "image/memento/cascade_echo_20260329001931.png"
M.rarity    = "uncommon"
M.category  = "tidal"
M.value     = 65
M.effect    = { type = "ult_bonus_destroy", value = 3 }
M.hooks = {
    {
        name = "on_ultimate_activate",
        handler = function(ctx, self)
            return { destroyCount = (ctx.destroyCount or 0) + self.effect.value }
        end,
    },
}
return M
