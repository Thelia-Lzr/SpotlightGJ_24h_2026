-- ============================================================================
-- UI/BattleScreen.lua - 战斗主屏
-- 横屏三栏 Flexbox 布局：左栏(自机) | 中栏(棋盘) | 右栏(敌机)
-- ============================================================================

local UI       = require("urhox-libs/UI")
local Config   = require("Core.Config")
local EventBus = require("Core.EventBus")

local BattleScreen = {}

---@type table|nil
local root_ = nil
---@type table|nil
local leftColumn_ = nil
---@type table|nil
local rightColumn_ = nil
---@type table|nil
local comboLabel_ = nil
---@type table|nil
local infoLabel_ = nil
---@type table|nil
local boardContainer_ = nil

--- 创建战斗界面
---@param battleConfig table BattleConfig
---@param boardWidget table BoardView 创建的棋盘 widget
---@return table root UI 根 widget
function BattleScreen.create(battleConfig, boardWidget)
    local env = battleConfig.environment

    root_ = UI.Panel {
        id = "battleScreen",
        width = "100%",
        height = "100%",
        flexDirection = "row",
        children = {
            -- 背景层
            UI.Panel {
                id = "bgLayer",
                position = "absolute",
                top = 0, left = 0, right = 0, bottom = 0,
                backgroundImage = env.background,
                backgroundSize = "cover",
                pointerEvents = "none",
                opacity = 0.6,
            },

            -- 左栏：自机区 (P0 为空占位)
            UI.Panel {
                id = "leftColumn",
                width = Config.UI.LEFT_COL_WIDTH,
                height = "100%",
                justifyContent = "center",
                alignItems = "center",
                pointerEvents = "box-none",
                children = {
                    UI.Label {
                        id = "leftPlaceholder",
                        text = "\u{81ea}\u{673a}",  -- 自机
                        fontSize = 14,
                        fontColor = { 255, 255, 255, 80 },
                    },
                },
            },

            -- 中栏：棋盘区
            UI.Panel {
                id = "centerColumn",
                width = Config.UI.CENTER_COL_WIDTH,
                height = "100%",
                flexShrink = 0,
                justifyContent = "center",
                alignItems = "center",
                pointerEvents = "box-none",
                children = {
                    -- Combo 显示（浮层）
                    UI.Label {
                        id = "comboLabel",
                        text = "",
                        fontSize = Config.UI.COMBO_FONT_SIZE,
                        fontColor = { 255, 220, 50, 255 },
                        position = "absolute",
                        top = 20,
                        left = 0,
                        right = 0,
                        textAlign = "center",
                        pointerEvents = "none",
                        visible = false,
                    },

                    -- 棋盘容器
                    boardWidget,

                    -- 底部信息栏
                    UI.Panel {
                        id = "bottomInfo",
                        marginTop = 12,
                        paddingLeft = 12,
                        paddingRight = 12,
                        paddingTop = 6,
                        paddingBottom = 6,
                        backgroundColor = { 0, 0, 0, 120 },
                        borderRadius = 8,
                        pointerEvents = "none",
                        children = {
                            UI.Label {
                                id = "infoLabel",
                                text = string.format(
                                    "\u{7b2c} %d \u{5e55} \u{00b7} %s    \u{5c42} %d/%d",
                                    env.chapter,
                                    env.chapterName or "",
                                    env.floor,
                                    env.totalFloors
                                ),
                                fontSize = Config.UI.INFO_FONT_SIZE,
                                fontColor = { 200, 200, 200, 220 },
                                textAlign = "center",
                            },
                        },
                    },
                },
            },

            -- 右栏：敌机区 (P0 为空占位)
            UI.Panel {
                id = "rightColumn",
                width = Config.UI.RIGHT_COL_WIDTH,
                height = "100%",
                justifyContent = "center",
                alignItems = "center",
                pointerEvents = "box-none",
                children = {
                    UI.Label {
                        id = "rightPlaceholder",
                        text = "\u{654c}\u{673a}",  -- 敌机
                        fontSize = 14,
                        fontColor = { 255, 255, 255, 80 },
                    },
                },
            },
        },
    }

    -- 缓存引用
    leftColumn_  = root_:FindById("leftColumn")
    rightColumn_ = root_:FindById("rightColumn")
    comboLabel_  = root_:FindById("comboLabel")
    infoLabel_   = root_:FindById("infoLabel")

    -- 监听 combo 事件
    EventBus.on("gems_matched", BattleScreen.onGemsMatched_)
    EventBus.on("board_settled", BattleScreen.onBoardSettled_)

    return root_
end

--- P1 hook：设置自机面板
---@param widget table
function BattleScreen.setCharacterPanel(widget)
    if leftColumn_ then
        leftColumn_:ClearChildren()
        leftColumn_:AddChild(widget)
    end
end

--- P1 hook：设置敌机面板
---@param widget table
function BattleScreen.setEnemyPanel(widget)
    if rightColumn_ then
        rightColumn_:ClearChildren()
        rightColumn_:AddChild(widget)
    end
end

--- 销毁
function BattleScreen.destroy()
    EventBus.off("gems_matched", BattleScreen.onGemsMatched_)
    EventBus.off("board_settled", BattleScreen.onBoardSettled_)
    root_ = nil
    leftColumn_ = nil
    rightColumn_ = nil
    comboLabel_ = nil
    infoLabel_ = nil
end

-- 内部：处理 combo 显示
function BattleScreen.onGemsMatched_(data)
    if not comboLabel_ then return end
    local combo = data.combo or 0
    if combo >= 2 then
        comboLabel_:SetText("Combo x" .. combo)
        comboLabel_:SetVisible(true)
        comboLabel_:SetStyle({ opacity = 1, scale = 1.5 })
        comboLabel_:Animate({
            keyframes = {
                [0] = { scale = 1.5, opacity = 1 },
                [1] = { scale = 1.0, opacity = 1 },
            },
            duration = Config.ANIM.COMBO_TEXT_IN,
            easing = "easeOutBack",
        })
    end
end

function BattleScreen.onBoardSettled_(data)
    if comboLabel_ then
        comboLabel_:SetVisible(false)
    end
end

return BattleScreen
