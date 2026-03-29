local M = {}
M.id        = "nano_perpetual"
M.name      = "纳米永动"
M.desc      = "纳米机械不再衰减"
M.icon      = "\u{267e}\u{fe0f}"
M.iconImage = "image/memento/nano_perpetual_20260329001703.png"
M.rarity    = "rare"
M.category  = "nano"
M.value     = 140
M.effect    = { type = "stop_nano_decay" }
M.hooks = {
    {
        name = "on_nano_decay",
        handler = function(ctx, self)
            return { skip = true }
        end,
    },
}
return M
