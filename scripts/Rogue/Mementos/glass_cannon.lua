local M = {}
M.id        = "glass_cannon"
M.name      = "玻璃大炮"
M.desc      = "ATK 和 MAG x2，但最大 HP 减半"
M.icon      = "\u{1f52b}"
M.iconImage = "image/memento/glass_cannon_20260329002230.png"
M.rarity    = "uncommon"
M.category  = "risk"
M.value     = 80
M.effect    = { type = "glass_cannon" }
M.hooks = {
    {
        name = "on_battle_start",
        handler = function(ctx, self)
            if ctx.playerStats then
                ctx.playerStats.maxHP = (ctx.playerStats.maxHP or 0) - 125
                if ctx.playerStats.HP and ctx.playerStats.maxHP then
                    ctx.playerStats.HP = math.min(ctx.playerStats.HP, ctx.playerStats.maxHP)
                end
                ctx.playerStats.ATK = (ctx.playerStats.ATK or 0) + 6
                ctx.playerStats.DEF = (ctx.playerStats.DEF or 0) + 4
                ctx.playerStats.MAG = (ctx.playerStats.MAG or 0) + 8
            end
        end,
    },
}
return M
