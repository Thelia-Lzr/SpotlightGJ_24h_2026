local M = {}
M.id        = "chain_ring"
M.name      = "连锁之环"
M.desc      = "combo >=3 时随机消除 2 颗宝石"
M.icon      = "\u{1f4a5}"
M.iconImage = "image/memento/chain_ring_20260329001929.png"
M.rarity    = "rare"
M.category  = "combo"
M.value     = 60
M.effect    = { type = "combo_destroy", threshold = 3, count = 2 }
M.hooks = {
    {
        name = "on_gems_settled",
        handler = function(ctx, self)
            if ctx.combo and ctx.combo >= self.effect.threshold then
                return { destroyRandomGems = self.effect.count }
            end
        end,
    },
}
return M
