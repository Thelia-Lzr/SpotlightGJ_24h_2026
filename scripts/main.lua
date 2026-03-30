-- ============================================================================
-- main.lua - 肉鸽战斗三消游戏 入口
-- 基于 scaffold-2d.lua，纯 UI/NanoVG 渲染
-- ============================================================================

local UI                  = require("urhox-libs/UI")
local Config              = require("Core.Config")
local EventBus            = require("Core.EventBus")
local BattleConfig        = require("Battle.BattleConfig")
local BattleSceneManager  = require("Battle.BattleSceneManager")
local CombatState         = require("Battle.CombatState")
local BuffSystem          = require("Battle.BuffSystem")
local Settlement          = require("Battle.Settlement")
local TurnManager         = require("Battle.TurnManager")
local MementoManager      = require("Battle.MementoManager")
local BattleScreen        = require("UI.BattleScreen")
local BoardView           = require("UI.BoardView")
local BoardAnimator       = require("Animation.BoardAnimator")
local BattleAnimator      = require("Animation.BattleAnimator")
local CharacterPanel      = require("UI.CharacterPanel")
local EnemyPanel          = require("UI.EnemyPanel")

-- ============================================================================
-- 全局变量
-- ============================================================================
local uiRoot_ = nil
---@type table|nil
local combatState_ = nil
---@type table|nil
local buffSystem_ = nil
---@type table|nil
local settlement_ = nil
---@type table|nil
local turnManager_ = nil
---@type table|nil
local mementoManager_ = nil

-- 游戏配置
local GAME_CONFIG = {
    Title = "Roguelike Match-3 RPG",
}

-- ============================================================================
-- 生命周期
-- ============================================================================

function Start()
    graphics.windowTitle = GAME_CONFIG.Title

    -- 1. 初始化 UI 系统
    InitUI()

    -- 2. 启动测试战斗
    StartTestBattle()

    -- 3. 订阅事件
    SubscribeToEvents()

    print("=== Game Started: " .. GAME_CONFIG.Title .. " ===")
end

function Stop()
    if mementoManager_ then
        mementoManager_:destroy()
        mementoManager_ = nil
    end
    if turnManager_ then
        turnManager_:destroy()
        turnManager_ = nil
    end
    if settlement_ then
        settlement_:destroy()
        settlement_ = nil
    end
    if buffSystem_ then
        buffSystem_:destroy()
        buffSystem_ = nil
    end
    combatState_ = nil
    BattleSceneManager.exitBattle()
    BattleAnimator.destroy()
    BoardAnimator.destroy()
    BoardView.destroy()
    CharacterPanel.destroy()
    EnemyPanel.destroy()
    BattleScreen.destroy()
    EventBus.clear()
    UI.Shutdown()
end

-- ============================================================================
-- 初始化
-- ============================================================================

function InitUI()
    UI.Init({
        fonts = {
            { family = "sans", weights = {
                normal = "Fonts/MiSans-Regular.ttf",
            } }
        },
        scale = UI.Scale.DESIGN_RESOLUTION(1280, 720),
    })
end

function SubscribeToEvents()
    SubscribeToEvent("Update", "HandleUpdate")
end

-- ============================================================================
-- 测试战斗入口
-- ============================================================================

function StartTestBattle()
    -- 创建测试 BattleConfig
    local config = BattleConfig.createTestBattle()

    -- 初始化 CombatState（数值层，必须在 UI 之前）
    combatState_ = CombatState.new(config.player, config.enemy)

    -- P2: 初始化 BuffSystem，注入 playerInstance
    buffSystem_ = BuffSystem.new(combatState_)
    if config.playerInstance and config.playerInstance.setBuffSystem then
        config.playerInstance:setBuffSystem(buffSystem_)
    end

    -- 进入战斗（初始化棋盘逻辑）
    local battle = BattleSceneManager.enterBattle(config)

    -- 初始化 BoardAnimator（传入 BoardView 模块引用）
    BoardAnimator.init(BoardView)

    -- 创建 BoardView
    local boardWidget = BoardView.create(battle.board, battle.imageMap, battle.input)

    -- 创建角色面板 UI
    local charPanelWidget = CharacterPanel.create(config.player, combatState_)
    local enemyPanelWidget = EnemyPanel.create(config.enemy, combatState_)

    -- 创建 BattleScreen 并挂载角色面板
    local screenWidget = BattleScreen.create(config, boardWidget)
    BattleScreen.setCharacterPanel(charPanelWidget)
    BattleScreen.setEnemyPanel(enemyPanelWidget)

    -- 创建浮动数字覆盖层（absolute 定位，覆盖整个屏幕）
    local battleOverlay = UI.Panel {
        id = "battleOverlay",
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        pointerEvents = "none",
    }

    -- 设置 UI 根节点
    uiRoot_ = UI.Panel {
        id = "gameRoot",
        width = "100%",
        height = "100%",
        backgroundColor = { 20, 22, 30, 255 },
        children = {
            screenWidget,
            battleOverlay,
        },
    }
    UI.SetRoot(uiRoot_)

    -- 初始化 BattleAnimator（伤害数字弹出层）
    BattleAnimator.init(battleOverlay)

    -- 初始化实时结算系统
    settlement_ = Settlement.new(combatState_, config)

    -- P2: 注入 playerInstance + buffSystem 到 Settlement
    if config.playerInstance then
        settlement_:setP2References(config.playerInstance, buffSystem_)
    end
    if config.enemyInstance then
        settlement_:setEnemyInstance(config.enemyInstance)
    end

    -- P3: 初始化 MementoManager 并注入到各子系统
    mementoManager_ = MementoManager.new()
    mementoManager_:setCombatState(combatState_)
    mementoManager_:setBuffSystem(buffSystem_)
    settlement_:setMementoManager(mementoManager_)
    combatState_:setMementoManager(mementoManager_)
    buffSystem_:setMementoManager(mementoManager_)

    -- 初始化回合管理器（传入 boardInput 实现回合间输入锁定）
    turnManager_ = TurnManager.new(combatState_, EnemyPanel, config, battle.input)
    turnManager_:setBoard(battle.board)
    turnManager_:setBuffSystem(buffSystem_)
    turnManager_:setMementoManager(mementoManager_)
    turnManager_:setSettlement(settlement_)

    -- 通知战斗开始（重置计数器 + 触发 on_battle_start Hook）
    turnManager_:notifyBattleStart()

    -- 为敌怪实例注入外部依赖（buffSystem）
    if config.enemyInstance and config.enemyInstance.setBuffSystem then
        config.enemyInstance:setBuffSystem(buffSystem_)
    end

    -- 注册玩家技能点击回调
    CharacterPanel.setSkillCallback("battle", function()
        if not turnManager_ then return end
        local success = turnManager_:usePlayerBattleSkill()
        if not success then
            -- 充能不足或非玩家回合，抖动提示
            print("[Main] Battle skill failed (charge not full or wrong state)")
        end
    end)
    CharacterPanel.setSkillCallback("ultimate", function()
        if not turnManager_ then return end
        local success = turnManager_:usePlayerUltimate()
        if not success then
            print("[Main] Ultimate failed (charge not full or wrong state)")
        end
    end)

    print("[Main] Test battle started: " .. config.player.id .. " vs " .. config.enemy.id)
end

-- ============================================================================
-- 主循环
-- ============================================================================

---@param eventType string
---@param eventData UpdateEventData
function HandleUpdate(eventType, eventData)
    local dt = eventData["TimeStep"]:GetFloat()

    -- 驱动 BattleSceneManager 的 AnimQueue
    BattleSceneManager.tick(dt)

    -- 驱动回合管理器（敌人回合计时等）
    if turnManager_ then
        turnManager_:tick(dt)
    end

    -- 驱动 BattleAnimator 合并窗口
    BattleAnimator.tick(dt)

    -- 驱动 BoardView 悬停 tooltip 计时
    BoardView.tick(dt)
end
