local M = {}
M.id        = "focus_lens"
M.name      = "聚焦透镜"
M.desc      = "FOCUS +0.3（会心值获取速度提升）"
M.icon      = "\u{1f50d}"
M.iconImage = "image/memento/focus_lens_20260329001659.png"
M.rarity    = "common"
M.category  = "nano"
M.value     = 30
M.effect    = { type = "focus_boost", value = 0.3 }
M.hooks = {
    {
        name = "on_battle_start",
        handler = function(ctx, self)
            if ctx.playerStats and ctx.playerStats.FOCUS then
                ctx.playerStats.FOCUS = ctx.playerStats.FOCUS + self.effect.value
            end
        end,
    },
}
return M
