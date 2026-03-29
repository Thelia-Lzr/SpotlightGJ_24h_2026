-- ============================================================================
-- Rogue/Mementos/gravity_well.lua - 重力之井
-- 每回合开始时，20%概率生成1颗特殊宝石
-- Hook: on_gems_settled with per-turn cooldown (since on_turn_start does
-- not support board action return values). Uses mementoManager counter
-- "gravity_well_turn" to fire at most once per turn.
-- Bug fix: previous version used array index from 0 and returned
-- { triggerExtraMatch = true } which was not handled by Settlement.
-- Now returns { spawnSpecialGem = "bomb" } which Settlement.emitBoardAction_
-- correctly processes.
-- ============================================================================

local M = {}
M.id        = "gravity_well"
M.name      = "重力之井"
M.desc      = "每回合开始时，20%概率生成1颗特殊宝石"
M.icon      = "\u{1f300}"
M.iconImage = "image/memento/gravity_well_20260329001928.png"
M.rarity    = "uncommon"
M.category  = "tidal"
M.value     = 55
M.effect    = { type = "turn_spawn_special", chance = 0.20 }
M.hooks = {
    {
        -- Track turn number changes so we can reset the per-turn flag
        name = "on_turn_start",
        ---@param ctx table { turnNumber, playerHP, playerMaxHP, enemyHP, combatState }
        ---@param mementoData table
        handler = function(ctx, mementoData)
            -- Mark this turn as eligible for gravity_well trigger
            if ctx.mementoManager then
                ctx.mementoManager:setCounter("gravity_well_fired", false)
            end
        end,
    },
    {
        -- Actual effect: on first settle of each turn, 20% chance to spawn
        name = "on_gems_settled",
        ---@param ctx table { gemType, count, clearMethod, totalDamage, totalShield, combo, combatState, mementoManager }
        ---@param mementoData table
        handler = function(ctx, mementoData)
            if not ctx.mementoManager then return nil end

            -- Only fire once per turn
            local fired = ctx.mementoManager:getCounter("gravity_well_fired")
            if fired then return nil end

            ctx.mementoManager:setCounter("gravity_well_fired", true)

            local chance = mementoData and mementoData.effect.chance or 0.20
            if math.random() < chance then
                print("[Memento:gravity_well] 20% triggered! Spawning special gem")
                return { spawnSpecialGem = "bomb" }
            end

            return nil
        end,
    },
}
return M
