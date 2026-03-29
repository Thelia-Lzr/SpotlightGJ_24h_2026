local M = {}
M.id        = "gem_forge"
M.name      = "宝石熔炉"
M.desc      = "每消除 10 颗任意宝石，随机生成 1 颗特殊宝石"
M.icon      = "\u{1f525}"
M.iconImage = "image/memento/gem_forge_20260329001828.png"
M.rarity    = "rare"
M.category  = "detonation"
M.value     = 120
M.effect    = { type = "clear_counter_spawn", threshold = 10 }
M.hooks = {
    {
        name = "on_gem_cleared_counter",
        handler = function(ctx, self)
            return { spawnSpecialGem = "random" }
        end,
    },
}
return M
