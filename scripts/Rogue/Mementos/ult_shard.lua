local M = {}
M.id        = "ult_shard"
M.name      = "绝技碎片"
M.desc      = "大绝充能上限 -1（从 5 降至 4）"
M.icon      = "\u{2728}"
M.iconImage = "image/memento/ult_shard_20260329001955.png"
M.rarity    = "common"
M.category  = "tidal"
M.value     = 35
M.effect    = { type = "ult_threshold_reduce", value = 1 }
M.hooks = {
    {
        name = "on_battle_start",
        handler = function(ctx, self)
            if ctx.playerStats and ctx.playerStats.ultMax then
                ctx.playerStats.ultMax = math.max(1, ctx.playerStats.ultMax - self.effect.value)
            end
        end,
    },
}
return M
