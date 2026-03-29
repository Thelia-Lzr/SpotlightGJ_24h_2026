local M = {}
M.id        = "weakness_scan"
M.name      = "弱点扫描"
M.desc      = "战斗开始时，攻击力+15%"
M.icon      = "\u{1f50e}"
M.iconImage = "image/memento/weakness_scan_20260329002236.png"
M.rarity    = "uncommon"
M.category  = "enemy_interact"
M.value     = 40
M.effect    = { type = "atk_boost", ratio = 1.15 }

M.hooks = {
    {
        name = "on_battle_start",
        ---@param ctx table { enemyName, enemyType, chapter, playerStats, combatState, mementoManager, ... }
        ---@param self table mementoData
        handler = function(ctx, self)
            if ctx.playerStats and ctx.playerStats.ATK then
                local oldATK = ctx.playerStats.ATK
                ctx.playerStats.ATK = math.floor(oldATK * self.effect.ratio)
                print(string.format("[weakness_scan] ATK boosted: %d -> %d (+15%%)",
                    oldATK, ctx.playerStats.ATK))
            end
        end,
    },
}

return M
