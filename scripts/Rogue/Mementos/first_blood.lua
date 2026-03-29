local M = {}
M.id        = "first_blood"
M.name      = "先手之刃"
M.desc      = "每场战斗的第一次消除伤害 x1.5"
M.icon      = "\u{1f5e1}\u{fe0f}"
M.iconImage = "image/memento/first_blood_20260329001536.png"
M.rarity    = "uncommon"
M.category  = "general"
M.value     = 55
M.effect    = { type = "first_strike", multiplier = 1.5 }
M.hooks = {
    {
        name = "on_damage_calc",
        handler = function(ctx, self)
            if ctx.mementoManager and not ctx.mementoManager:getCounter("first_blood_used") then
                ctx.mementoManager:setCounter("first_blood_used", true)
                return math.floor(ctx.rawDamage * self.effect.multiplier)
            end
            return nil
        end,
    },
}
return M
