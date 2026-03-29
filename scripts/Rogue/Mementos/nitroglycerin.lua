local M = {}
M.id        = "nitroglycerin"
M.name      = "硝化甘油"
M.desc      = "生命值低于20%时，所有伤害x3（每场战斗仅触发一次）"
M.icon      = "\u{1f9e8}"
M.iconImage = "image/memento/nitroglycerin_20260329001832.png"
M.rarity    = "legendary"
M.category  = "risk"
M.value     = 220
M.effect    = { type = "low_hp_burst", hpThreshold = 0.20, multiplier = 3 }
M.hooks = {
    {
        name = "on_damage_calc",
        ---@param ctx table { rawDamage, source, playerHP, playerMaxHP, combatState }
        ---@param self table mementoData
        handler = function(ctx, self)
            if not ctx.mementoManager then return ctx.rawDamage end

            -- Already triggered this battle -- pass through
            local triggered = ctx.mementoManager:getCounter("nitroglycerin_triggered")
            if triggered and triggered >= 1 then
                return ctx.rawDamage
            end

            -- Check HP threshold
            if ctx.playerMaxHP and ctx.playerMaxHP > 0 then
                local hpRatio = ctx.playerHP / ctx.playerMaxHP
                if hpRatio < 0.20 then
                    ctx.mementoManager:setCounter("nitroglycerin_triggered", 1)
                    return ctx.rawDamage * 3
                end
            end

            return ctx.rawDamage
        end,
    },
}
return M
