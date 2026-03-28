-- ============================================================================
-- main.lua - 肉鸽战斗三消游戏 入口
-- 基于 scaffold-2d.lua，纯 UI/NanoVG 渲染
-- ============================================================================

local UI                  = require("urhox-libs/UI")
local Config              = require("Core.Config")
local EventBus            = require("Core.EventBus")
local BattleConfig        = require("Battle.BattleConfig")
local BattleSceneManager  = require("Battle.BattleSceneManager")
local BattleScreen        = require("UI.BattleScreen")
local BoardView           = require("UI.BoardView")
local BoardAnimator       = require("Animation.BoardAnimator")

-- ============================================================================
-- 全局变量
-- ============================================================================
local uiRoot_ = nil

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
    BattleSceneManager.exitBattle()
    BoardAnimator.destroy()
    BoardView.destroy()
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
        scale = UI.Scale.DEFAULT,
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

    -- 进入战斗
    local battle = BattleSceneManager.enterBattle(config)

    -- 初始化 BoardAnimator（传入 BoardView 模块引用）
    BoardAnimator.init(BoardView)

    -- 创建 BoardView
    local boardWidget = BoardView.create(battle.board, battle.imageMap, battle.input)

    -- 创建 BattleScreen
    local screenWidget = BattleScreen.create(config, boardWidget)

    -- 设置 UI 根节点
    uiRoot_ = UI.Panel {
        id = "gameRoot",
        width = "100%",
        height = "100%",
        backgroundColor = { 20, 22, 30, 255 },
        children = {
            screenWidget,
        },
    }
    UI.SetRoot(uiRoot_)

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
end
