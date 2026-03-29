local M = {}
M.id        = "thorns_aura"
M.name      = "荆棘领域"
M.desc      = "受到伤害时，自动消除棋盘上随机三颗攻击宝石"
M.icon      = "\u{1f339}"
M.iconImage = "image/memento/thorns_aura_20260329002111.png"
M.rarity    = "rare"
M.category  = "tank"
M.value     = 130
M.effect    = { type = "thorns_auto_clear", count = 3 }
M.hooks = {
    {
        name = "on_player_take_damage",
        handler = function(ctx, self)
            print(string.format("[thorns_aura] Hook fired! actualDamage=%s, self=%s, effect=%s",
                tostring(ctx.actualDamage), tostring(self), tostring(self and self.effect)))
            if ctx.actualDamage and ctx.actualDamage > 0 then
                local count = self and self.effect and self.effect.count or 3
                print(string.format("[thorns_aura] Returning destroyRandomGems=%d", count))
                return { destroyRandomGems = count, gemType = "attack" }
            end
        end,
    },
}
return M
