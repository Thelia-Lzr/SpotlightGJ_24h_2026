local M = {}
M.id        = "sharp_blade"
M.name      = "锋锐之刃"
M.desc      = "ATK +2"
M.icon      = "\u{2694}\u{fe0f}"
M.iconImage = "image/memento/sharp_blade_20260329001542.png"
M.rarity    = "common"
M.category  = "stat"
M.value     = 30
M.effect    = { type = "stat_boost", stat = "ATK", value = 2 }
M.hooks = {}
return M
