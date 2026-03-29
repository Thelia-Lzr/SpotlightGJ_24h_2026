local M = {}
M.id        = "slow_decay"
M.name      = "缓释胶囊"
M.desc      = "纳米机械每 2 回合才衰减 1 层"
M.icon      = "\u{1f48a}"
M.iconImage = "image/memento/slow_decay_20260329001711.png"
M.rarity    = "uncommon"
M.category  = "nano"
M.value     = 60
M.effect    = { type = "slow_nano_decay", interval = 2 }
M.hooks = {
    {
        name = "on_nano_decay",
        handler = function(ctx, self)
            if not ctx.mementoManager then return nil end
            local count = ctx.mementoManager:incrementCounter("slow_decay_turns", 1)
            if count % self.effect.interval ~= 0 then
                return { skip = true }
            end
            return nil
        end,
    },
}
return M
