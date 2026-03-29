-- ============================================================================
-- Rogue/Mementos/spark_plug.lua - 起爆器
-- 战技释放时，额外对敌人造成5点伤害
-- Note: on_battle_skill_settle return values are discarded by TurnManager,
-- so we use on_battle_skill_activate with a direct combatState side-effect.
-- ============================================================================

local M = {}
M.id        = "spark_plug"
M.name      = "起爆器"
M.desc      = "战技释放时，额外对敌人造成5点伤害"
M.icon      = "\u{26a1}"
M.iconImage = "image/memento/spark_plug_20260329001830.png"
M.rarity    = "uncommon"
M.category  = "detonation"
M.value     = 65
M.effect    = { type = "skill_bonus_damage", damage = 5 }
M.hooks = {
    {
        name = "on_battle_skill_activate",
        ---@param ctx table { skillName, criticalValue, combatState }
        ---@param mementoData table this memento's data
        handler = function(ctx, mementoData)
            if ctx.combatState then
                local dmg = mementoData and mementoData.effect.damage or 5
                ctx.combatState:applyDamage("enemy", dmg, "spark_plug")
                print(string.format("[Memento:spark_plug] Battle skill activated, +%d damage", dmg))
            end
        end,
    },
}
return M
