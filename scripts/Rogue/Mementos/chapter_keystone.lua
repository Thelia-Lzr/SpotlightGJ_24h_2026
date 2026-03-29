local M = {}
M.id        = "chapter_keystone"
M.name      = "章节基石"
M.desc      = "战斗开始时，最大生命值+10"
M.icon      = "\u{1f3db}\u{fe0f}"
M.iconImage = "image/memento/chapter_keystone_20260329002310.png"
M.rarity    = "rare"
M.category  = "special"
M.value     = 150
M.effect    = { type = "battle_start_max_hp", bonus = 10 }
M.hooks = {
    {
        name = "on_battle_start",
        ---@param ctx table { enemyName, enemyType, chapter, playerStats, combatState, mementoManager }
        ---@param self table mementoData
        handler = function(ctx, self)
            if ctx.playerStats then
                ctx.playerStats.maxHP = (ctx.playerStats.maxHP or 0) + 10
                ctx.playerStats.HP    = (ctx.playerStats.HP or 0) + 10
            end
        end,
    },
}
return M
