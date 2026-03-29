local M = {}
M.id        = "magic_lens"
M.name      = "魔力透镜"
M.desc      = "MAG +2"
M.icon      = "\u{1f52e}"
M.iconImage = "image/memento/magic_lens_20260329001539.png"
M.rarity    = "common"
M.category  = "stat"
M.value     = 30
M.effect    = { type = "stat_boost", stat = "MAG", value = 2 }
M.hooks = {}
return M
