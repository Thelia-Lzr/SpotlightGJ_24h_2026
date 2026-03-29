local M = {}
M.id        = "berserker_soul"
M.name      = "狂战士之魂"
M.desc      = "每损失 10% HP，所有伤害 +10%，但无法获得护盾"
M.icon      = "\u{1f479}"
M.iconImage = "image/memento/berserker_soul_20260329002229.png"
M.rarity    = "rare"
M.category  = "risk"
M.value     = 140
M.effect    = { type = "berserker", damagePerTenPercent = 0.10 }
M.hooks = {
    {
        name = "on_shield_generated",
        handler = function(ctx, self)
            return { block = true }
        end,
    },
    {
        name = "on_damage_calc",
        handler = function(ctx, self)
            if ctx.playerHP and ctx.playerMaxHP and ctx.playerMaxHP > 0 then
                local missingPct = 1.0 - (ctx.playerHP / ctx.playerMaxHP)
                local bonusTiers = math.floor(missingPct * 10)
                local multiplier = 1.0 + (bonusTiers * self.effect.damagePerTenPercent)
                return math.floor(ctx.rawDamage * multiplier)
            end
            return nil
        end,
    },
}
return M
