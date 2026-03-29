local M = {}
M.id        = "nano_burst"
M.name      = "纳米共振"
M.desc      = "纳米机械每层额外增加2点伤害"
M.icon      = "\u{1f4a5}"
M.iconImage = "image/memento/nano_burst_20260329001702.png"
M.rarity    = "rare"
M.category  = "nano"
M.value     = 120
M.effect    = { type = "nano_damage_per_layer", bonusPerLayer = 2 }
M.hooks = {
    {
        name = "on_nano_damage_calc",
        priority = 5,  -- 加法增伤必须在乘法增伤(uncommon=20)之前执行
        ---@param ctx table { baseDamage, layers }
        ---@param self table mementoData
        handler = function(ctx, self)
            local bonus = ctx.layers * self.effect.bonusPerLayer
            print(string.format("[Memento:nano_burst] nano damage %d + %d layers × %d = %d",
                ctx.baseDamage, ctx.layers, self.effect.bonusPerLayer, ctx.baseDamage + bonus))
            return ctx.baseDamage + bonus
        end,
    },
}
return M
