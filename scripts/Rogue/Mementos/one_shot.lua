local M = {}
M.id        = "one_shot"
M.name      = "一发入魂"
M.desc      = "对敌人造成伤害后，若敌人生命值低于10%则额外造成999真伤"
M.icon      = "\u{1f3af}"
M.iconImage = "image/memento/one_shot_20260329002235.png"
M.rarity    = "rare"
M.category  = "risk"
M.value     = 100
M.effect    = { type = "execute_threshold", hpThreshold = 0.10, trueDamage = 999 }
M.hooks = {
    {
        name = "on_player_deal_damage",
        ---@param ctx table { damage, source, isTrueDamage, combatState }
        ---@param self table mementoData
        handler = function(ctx, self)
            if not ctx.combatState then return nil end
            local enemy = ctx.combatState:getEnemy()
            if not enemy then return nil end

            local enemyHP    = enemy.HP or enemy.hp or 0
            local enemyMaxHP = enemy.maxHP or enemy.maxHp or 1

            if enemyMaxHP > 0 and enemyHP > 0 and (enemyHP / enemyMaxHP) < 0.10 then
                ctx.combatState:applyDamage("enemy", 999, "one_shot")
            end
            return nil
        end,
    },
}
return M
