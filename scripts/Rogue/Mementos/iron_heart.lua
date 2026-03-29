local M = {}
M.id        = "iron_heart"
M.name      = "铁壁之心"
M.desc      = "DEF +2"
M.icon      = "\u{1f6e1}\u{fe0f}"
M.iconImage = "image/memento/iron_heart_20260329001543.png"
M.rarity    = "common"
M.category  = "stat"
M.value     = 30
M.effect    = { type = "stat_boost", stat = "DEF", value = 2 }
M.hooks = {}
return M
