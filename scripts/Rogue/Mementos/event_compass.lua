local M = {}
M.id        = "event_compass"
M.name      = "事件罗盘"
M.desc      = "遗忘之水使用后，新抽取的事件卡牌品质提升"
M.icon      = "\u{1f9ed}"
M.iconImage = "image/memento/event_compass_20260329002231.png"
M.rarity    = "uncommon"
M.category  = "special"
M.value     = 65
M.effect    = { type = "forget_water_upgrade" }
M.hooks = {}
return M
