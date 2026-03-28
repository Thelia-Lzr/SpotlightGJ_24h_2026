-- ============================================================================
-- Battle/BattleConfig.lua - 战斗场景配置对象
-- 封装一场战斗所需的全部信息
-- P1: 使用 CharacterBase/EnemyBase 数据类创建配置
-- ============================================================================

local Thelia     = require("Character.Thelia")
local StoneGolem = require("Enemy.StoneGolem")

local BattleConfig = {}

--- 创建测试用 BattleConfig（Thelia vs StoneGolem）
--- 使用角色/敌机数据类的 toBattleConfig() 方法
---@return table config
function BattleConfig.createTestBattle()
    local thelia     = Thelia.new()
    local stoneGolem = StoneGolem.new()

    return {
        player = thelia:toBattleConfig(),
        enemy  = stoneGolem:toBattleConfig(),
        -- 运行时实例引用（供 TurnManager 等调用技能逻辑）
        playerInstance = thelia,
        enemyInstance  = stoneGolem,
        environment = {
            background  = "image/backgrounds/bg_jungle_day.png",
            chapter     = 1,
            floor       = 1,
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
