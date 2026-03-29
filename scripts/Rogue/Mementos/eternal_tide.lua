-- ============================================================================
-- Rogue/Mementos/eternal_tide.lua - 永恒潮汐
-- 每3回合恢复15%最大生命值
-- Hook: on_turn_start (event hook)
-- Uses mementoManager counter "eternal_tide_turns" to track turns elapsed.
-- Bug fix: previous version used on_ultimate_activate + on_turn_end with
-- a comboThresholdOverride mechanic that did not match the description.
-- Now correctly counts turns and heals every 3rd turn.
-- ============================================================================

local M = {}
M.id        = "eternal_tide"
M.name      = "永恒潮汐"
M.desc      = "每3回合恢复15%最大生命值"
M.icon      = "\u{1f30a}"
M.iconImage = "image/memento/eternal_tide_20260329001932.png"
M.rarity    = "rare"
M.category  = "tidal"
M.value     = 140
M.effect    = { type = "periodic_heal", interval = 3, healPercent = 0.15 }
M.hooks = {
    {
        name = "on_turn_start",
        ---@param ctx table { turnNumber, playerHP, playerMaxHP, enemyHP, combatState, mementoManager }
        ---@param mementoData table
        handler = function(ctx, mementoData)
            if not ctx.mementoManager or not ctx.combatState then return end

            -- Increment turn counter
            local turns = ctx.mementoManager:incrementCounter("eternal_tide_turns", 1)
            local interval = mementoData and mementoData.effect.interval or 3

            if turns % interval == 0 then
                local maxHP = ctx.playerMaxHP or 100
                local healPercent = mementoData and mementoData.effect.healPercent or 0.15
                local healAmount = math.floor(maxHP * healPercent)
                if healAmount > 0 then
                    ctx.combatState:apply("player", "hp", healAmount, "eternal_tide")
                    print(string.format("[Memento:eternal_tide] Turn %d: healed %d HP (15%% of %d maxHP)",
                        turns, healAmount, maxHP))
                end
            end
        end,
    },
}
return M
