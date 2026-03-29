local M = {}
M.id        = "shop_discount"
M.name      = "旅商信物"
M.desc      = "商店价格 -20%"
M.icon      = "\u{1f3f7}\u{fe0f}"
M.iconImage = "image/memento/shop_discount_20260329001704.png"
M.rarity    = "uncommon"
M.category  = "general"
M.value     = 70
M.effect    = { type = "shop_discount", percent = 0.20 }
M.hooks = {}
return M
