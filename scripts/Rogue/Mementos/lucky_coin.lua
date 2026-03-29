local M = {}
M.id        = "lucky_coin"
M.name      = "幸运硬币"
M.desc      = "战斗胜利后金币 +30%"
M.icon      = "\u{1fa99}"
M.iconImage = "image/memento/lucky_coin_20260329001538.png"
M.rarity    = "common"
M.category  = "general"
M.value     = 35
M.effect    = { type = "victory_gold_bonus", multiplier = 0.30 }
M.hooks = {
    {
        name = "on_battle_victory",
        handler = function(ctx, self)
            return { coinBonusPercent = self.effect.multiplier }
        end,
    },
}
return M
