local M = {}
M.id        = "tough_charm"
M.name      = "坚韧护符"
M.desc      = "最大 HP +20"
M.icon      = "\u{2764}\u{fe0f}"
M.iconImage = "image/memento/tough_charm_20260329001540.png"
M.rarity    = "common"
M.category  = "stat"
M.value     = 30
M.effect    = { type = "stat_boost", stat = "HP", value = 20 }
M.hooks = {}
return M
