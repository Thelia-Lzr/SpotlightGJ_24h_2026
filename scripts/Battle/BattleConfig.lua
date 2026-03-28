-- ============================================================================
-- Battle/BattleConfig.lua - 战斗场景配置对象
-- 封装一场战斗所需的全部信息
-- ============================================================================

local BattleConfig = {}

--- 创建测试用 BattleConfig（Thelia vs Scarecrow）
---@return table config
function BattleConfig.createTestBattle()
    return {
        player = {
            id = "Thelia",
            normal_attack_type = "physical",  -- 攻击宝石形态: 剑
            charge_gem_shape   = "gear",      -- 充能宝石形态: 齿轮
            -- P1+ 阶段填充:
            -- stats = { HP = 250, ATK = 6, MAG = 8, DEF = 4, FOCUS = 1.2 },
            -- skills = { ... },
            -- sprite = { ... },
        },
        enemy = {
            id = "Scarecrow",
            counter_gem_shape = "straw_bundle",  -- 反制宝石 = 敌机 token
            -- P1+ 阶段填充:
            -- stats = { HP = math.huge, ATK = 0 },
            -- skills = { ... },
            -- sprite = { ... },
        },
        environment = {
            background = "image/backgrounds/bg_jungle_day.png",
            chapter    = 1,
            floor      = 1,
            totalFloors = 12,
            chapterName = "\u{8ff7}\u{96fe}\u{68ee}\u{6797}",  -- 迷雾森林
        },
        callbacks = {
            onBattleEnd = function(result)
                print("[BattleConfig] Battle ended - won: " .. tostring(result.won))
            end,
        },
    }
end

return BattleConfig
