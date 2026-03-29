local M = {}
M.id        = "combo_king"
M.name      = "连锁之王"
M.desc      = "combo >= 3 时，消除伤害额外+50%"
M.icon      = "\u{1f451}"
M.iconImage = "image/memento/combo_king_20260329001934.png"
M.rarity    = "rare"
M.category  = "tidal"
M.value     = 130
M.effect    = { type = "combo_damage_boost", threshold = 3, multiplier = 1.5 }
M.hooks = {
    {
        name = "on_gem_multiplier_calc",
        ---@param ctx table { baseMultiplier, gemType, clearMethod, combo, rawValue }
        ---@param self table mementoData
        handler = function(ctx, self)
            if ctx.combo and ctx.combo >= 3 then
                return ctx.rawValue * 1.5
            end
            return ctx.rawValue
        end,
    },
}
return M
