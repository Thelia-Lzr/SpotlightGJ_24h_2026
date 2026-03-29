-- ============================================================================
-- Rogue/Mementos/detonator_core.lua - 引爆核心
-- 战技结算后，额外消除3颗随机宝石
-- Hook: on_battle_skill_settle (event hook)
-- Note: on_battle_skill_settle return values are discarded by TurnManager,
-- so we emit "memento_board_action" directly via EventBus as a side effect.
-- BattleSceneManager listens for this event and queues the board action.
-- Bug fix: previous version returned { spawnSpecialGems = bonusCount } which
-- was discarded. Also had loop index starting from 0. Now uses direct
-- EventBus emit for reliable board manipulation.
-- ============================================================================

local EventBus = require("Core.EventBus")

local M = {}
M.id        = "detonator_core"
M.name      = "引爆核心"
M.desc      = "战技结算后，额外消除3颗随机宝石"
M.icon      = "\u{1f4a3}"
M.iconImage = "image/memento/detonator_core_20260329001835.png"
M.rarity    = "rare"
M.category  = "detonation"
M.value     = 130
M.effect    = { type = "skill_extra_destroy", count = 3 }
M.hooks = {
    {
        name = "on_battle_skill_settle",
        ---@param ctx table { gemsAffected, specialGemsTriggered, totalDamage, combatState }
        ---@param mementoData table
        handler = function(ctx, mementoData)
            local count = mementoData and mementoData.effect.count or 3
            EventBus.emit("memento_board_action", {
                action = "destroy",
                count  = count,
                source = "detonator_core",
            })
            print(string.format("[Memento:detonator_core] Skill settled, queued destroy %d random gems", count))
        end,
    },
}
return M
