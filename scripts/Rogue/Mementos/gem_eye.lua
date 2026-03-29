-- ============================================================================
-- Rogue/Mementos/gem_eye.lua - 宝石之眼
-- 消除4颗及以上同色宝石时，额外获得1点大绝充能
-- ============================================================================

local M = {}
M.id        = "gem_eye"
M.name      = "宝石之眼"
M.desc      = "消除4颗及以上同色宝石时，额外获得1点大绝充能"
M.icon      = "\u{1f441}\u{fe0f}"
M.iconImage = "image/memento/gem_eye_20260329001829.png"
M.rarity    = "uncommon"
M.category  = "special_gem"
M.value     = 60
M.effect    = { type = "ult_charge_on_big_clear", threshold = 4, charge = 1 }
M.hooks = {
    {
        name = "on_gems_settled",
        ---@param ctx table { gemType, count, clearMethod, totalDamage, totalShield, combo, combatState }
        ---@param mementoData table this memento's data
        handler = function(ctx, mementoData)
            if ctx.count and ctx.count >= 4 and ctx.combatState then
                ctx.combatState:apply("player", "ultCharge", 1, "gem_eye")
                print("[Memento:gem_eye] 4+ gems cleared, +1 ultCharge")
            end
        end,
    },
}
return M
