local M = {}
M.id        = "rest_plus"
M.name      = "温泉石"
M.desc      = "休息事件回复量 +50%"
M.icon      = "\u{2668}\u{fe0f}"
M.iconImage = "image/memento/rest_plus_20260329001707.png"
M.rarity    = "uncommon"
M.category  = "general"
M.value     = 45
M.effect    = { type = "rest_heal_bonus", multiplier = 0.50 }
M.hooks = {}
return M
