local M = {}
M.id        = "life_drain"
M.name      = "生命汲取"
M.desc      = "击败敌人时恢复20%最大生命值"
M.icon      = "\u{1f49a}"
M.iconImage = "image/memento/life_drain_20260329001541.png"
M.rarity    = "uncommon"
M.category  = "sustain"
M.value     = 50
M.effect    = { type = "kill_heal_percent", value = 0.20 }
M.hooks = {
    {
        name = "on_enemy_killed",
        handler = function(ctx, self)
            if ctx.combatState then
                local maxHp = ctx.combatState:getPlayer().maxHp or 100
                local healAmount = math.floor(maxHp * self.effect.value)
                if healAmount > 0 then
                    ctx.combatState:apply("player", "hp", healAmount, "memento_heal")
                end
            end
        end,
    },
}
return M
