local M = {}
M.id        = "final_prism"
M.name      = "最终棱镜"
M.desc      = "每消除5组宝石，下一组消除伤害x2"
M.icon      = "\u{1f4a0}"
M.iconImage = "image/memento/final_prism_20260329001952.png"
M.rarity    = "legendary"
M.category  = "detonation"
M.value     = 240
M.effect    = { type = "periodic_double_damage", period = 5 }
M.hooks = {
    {
        name = "on_gem_multiplier_calc",
        ---@param ctx table { baseMultiplier, gemType, clearMethod, combo, rawValue }
        ---@param self table mementoData
        handler = function(ctx, self)
            if not ctx.mementoManager then return ctx.rawValue end

            local count = ctx.mementoManager:getCounter("prism_settled_count") or 0
            count = count + 1
            ctx.mementoManager:setCounter("prism_settled_count", count)

            -- Every 5th group gets double damage
            if count % 5 == 0 then
                return ctx.rawValue * 2
            end

            return ctx.rawValue
        end,
    },
}
return M
