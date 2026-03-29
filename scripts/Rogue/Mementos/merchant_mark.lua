local M = {}
M.id        = "merchant_mark"
M.name      = "商人印记"
M.desc      = "每次进入商店恢复 10 HP"
M.icon      = "\u{1f4b0}"
M.iconImage = "image/memento/merchant_mark_20260329002233.png"
M.rarity    = "uncommon"
M.category  = "special"
M.value     = 50
M.effect    = { type = "shop_heal", value = 10 }
M.hooks = {}
return M
