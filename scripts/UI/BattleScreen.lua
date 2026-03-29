-- ============================================================================
-- UI/BattleScreen.lua - 战斗主屏
-- 横屏三栏 Flexbox 布局：左栏(自机) | 中栏(棋盘) | 右栏(敌机)
-- ============================================================================

local UI           = require("urhox-libs/UI")
local Config       = require("Core.Config")
local EventBus     = require("Core.EventBus")
local MementoData  = require("Rogue.MementoData")
local SkillTooltip = require("UI.SkillTooltip")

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
local comboShakeWrap_ = nil
---@type table|nil
local infoLabel_ = nil
---@type table|nil
local boardContainer_ = nil
---@type table|nil
local turnBanner_ = nil
---@type table|nil
local turnBannerLabel_ = nil
---@type table|nil
local mementoBar_ = nil

--- 创建带 tooltip 的纪念品图标（局内版）
---@param m table 纪念品数据
---@return table widget
local function createMementoIcon(m)
    local rarityColor = MementoData.RARITY_COLORS[m.rarity] or { 180, 180, 180, 255 }
    local rarityBg = MementoData.RARITY_BG[m.rarity] or { 50, 50, 50, 200 }
    local rarityName = MementoData.RARITY_NAMES[m.rarity] or "未知"

    local iconPanel = UI.Panel {
        width = 30,
        height = 30,
        backgroundColor = rarityBg,
        borderRadius = 5,
        borderWidth = 1,
        borderColor = rarityColor,
        justifyContent = "center",
        alignItems = "center",
        children = {
            UI.Label {
                text = m.icon or "?",
                fontSize = 15,
                textAlign = "center",
            },
        },
    }

    return SkillTooltip {
        title = m.name or "纪念品",
        desc = m.desc or "",
        richDesc = {
            { text = rarityName, color = rarityColor },
        },
        delay = 0.3,
        maxWidth = 200,
        children = { iconPanel },
    }
end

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
                    -- 纪念品栏（中间顶部）
                    UI.Panel {
                        id = "battleMementoBar",
                        position = "absolute",
                        top = 6,
                        left = 0,
                        right = 0,
                        flexDirection = "row",
                        justifyContent = "center",
                        alignItems = "center",
                        gap = 4,
                        pointerEvents = "box-none",
                        visible = false,
                    },

                    -- 棋盘容器
                    boardWidget,

                    -- Combo 显示（浮层）—— shakeWrap 控制位移抖动，内部 label 控制缩放
                    -- 放在 boardWidget 之后，确保渲染在棋盘和宝石上方
                    UI.Panel {
                        id = "comboShakeWrap",
                        position = "absolute",
                        top = 42,
                        left = 0,
                        right = 0,
                        pointerEvents = "none",
                        visible = false,
                        alignItems = "center",
                        children = {
                            UI.Label {
                                id = "comboLabel",
                                text = "",
                                fontSize = Config.UI.COMBO_FONT_SIZE,
                                fontColor = { 255, 220, 50, 255 },
                                textAlign = "center",
                                pointerEvents = "none",
                            },
                        },
                    },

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

    -- 回合提示 Banner（绝对定位，居中叠加）
    turnBanner_ = UI.Panel {
        id = "turnBanner",
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        justifyContent = "center",
        alignItems = "center",
        pointerEvents = "none",
        visible = false,
        children = {
            UI.Panel {
                id = "turnBannerBg",
                paddingLeft = 40,
                paddingRight = 40,
                paddingTop = 10,
                paddingBottom = 10,
                backgroundColor = { 0, 0, 0, 160 },
                borderRadius = 12,
                children = {
                    UI.Label {
                        id = "turnBannerLabel",
                        text = "",
                        fontSize = 28,
                        fontColor = { 255, 255, 255, 255 },
                        textAlign = "center",
                    },
                },
            },
        },
    }
    root_:AddChild(turnBanner_)
    turnBannerLabel_ = turnBanner_:FindById("turnBannerLabel")

    -- 缓存引用
    leftColumn_     = root_:FindById("leftColumn")
    rightColumn_    = root_:FindById("rightColumn")
    comboShakeWrap_ = root_:FindById("comboShakeWrap")
    comboLabel_     = root_:FindById("comboLabel")
    infoLabel_      = root_:FindById("infoLabel")
    mementoBar_     = root_:FindById("battleMementoBar")

    -- 监听 combo 事件
    EventBus.on("gems_matched", BattleScreen.onGemsMatched_)
    EventBus.on("board_settled", BattleScreen.onBoardSettled_)
    -- 监听回合切换事件
    EventBus.on("turn_state_changed", BattleScreen.onTurnStateChanged_)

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

--- 设置纪念品栏数据（局内顶部显示）
---@param mementos table[] 纪念品数据列表
function BattleScreen.setMementos(mementos)
    if not mementoBar_ then return end
    mementoBar_:ClearChildren()

    if not mementos or #mementos == 0 then
        mementoBar_:SetVisible(false)
        return
    end

    for _, m in ipairs(mementos) do
        mementoBar_:AddChild(createMementoIcon(m))
    end
    mementoBar_:SetVisible(true)
end

--- 销毁
function BattleScreen.destroy()
    EventBus.off("gems_matched", BattleScreen.onGemsMatched_)
    EventBus.off("board_settled", BattleScreen.onBoardSettled_)
    EventBus.off("turn_state_changed", BattleScreen.onTurnStateChanged_)
    root_ = nil
    leftColumn_ = nil
    rightColumn_ = nil
    comboShakeWrap_ = nil
    comboLabel_ = nil
    infoLabel_ = nil
    turnBanner_ = nil
    turnBannerLabel_ = nil
    mementoBar_ = nil
end

-- Combo 颜色分级
local COMBO_COLORS = {
    [2] = { 255, 220, 50, 255 },    -- 黄色
    [3] = { 255, 180, 30, 255 },    -- 橙黄
    [4] = { 255, 120, 30, 255 },    -- 橙红
    [5] = { 255, 60, 60, 255 },     -- 红色（5+）
}

--- 获取 combo 对应的 SFX 路径
---@param combo number
---@return string
local function getComboSFX(combo)
    if combo >= 5 then return Config.SFX.COMBO_X5 end
    if combo == 4 then return Config.SFX.COMBO_X4 end
    if combo == 3 then return Config.SFX.COMBO_X3 end
    return Config.SFX.COMBO_X2
end

--- 获取 combo 颜色
---@param combo number
---@return table
local function getComboColor(combo)
    if combo >= 5 then return COMBO_COLORS[5] end
    return COMBO_COLORS[combo] or COMBO_COLORS[2]
end

-- 内部：处理 combo 显示 + SFX + 视觉增强
function BattleScreen.onGemsMatched_(data)
    if not comboLabel_ or not comboShakeWrap_ then return end
    local combo = data.combo or 0
    if combo < 2 then return end

    -- 播放 combo SFX
    local BoardAnimator = require("Animation.BoardAnimator")
    BoardAnimator.playSFX(getComboSFX(combo))

    -- 设置文本和颜色
    comboLabel_:SetText("Combo x" .. combo)
    comboShakeWrap_:SetVisible(true)
    local color = getComboColor(combo)
    comboLabel_:SetStyle({
        opacity = 1,
        scale = 1.5,
        fontColor = color,
    })
    -- 重置容器偏移
    comboShakeWrap_:SetStyle({ translateX = 0 })

    -- label 缩放动画
    comboLabel_:Animate({
        keyframes = {
            [0]   = { scale = 1.5, opacity = 1 },
            [0.4] = { scale = 1.0, opacity = 1 },
            [1]   = { scale = 1.0, opacity = 1 },
        },
        duration = Config.ANIM.COMBO_TEXT_IN + Config.ANIM.COMBO_TEXT_STAY,
        easing = "easeOutBack",
    })

    -- x4+: 容器抖动（独立 widget，不冲突 label 的缩放动画）
    if combo >= 4 then
        BattleScreen.playComboShake_()
    end

    -- x5+: 全屏白色闪光
    if combo >= 5 then
        BattleScreen.playComboFlash_()
    end
end

--- combo x4+ 文字抖动效果（通过容器 widget 的 Animate 实现）
function BattleScreen.playComboShake_()
    if not comboShakeWrap_ then return end
    comboShakeWrap_:Animate({
        keyframes = {
            [0]    = { translateX = 0 },
            [0.15] = { translateX = 3 },
            [0.35] = { translateX = -3 },
            [0.55] = { translateX = 2 },
            [0.75] = { translateX = -1 },
            [1]    = { translateX = 0 },
        },
        duration = Config.ANIM.COMBO_SHAKE,
        easing = "linear",
    })
end

--- combo x5+ 全屏白色闪光效果
function BattleScreen.playComboFlash_()
    if not root_ then return end

    -- 创建全屏白色闪光层
    local flash = UI.Panel {
        id = "comboFlash",
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        backgroundColor = { 255, 255, 255, 0 },
        pointerEvents = "none",
    }
    root_:AddChild(flash)

    flash:Animate({
        keyframes = {
            [0]   = { opacity = 0 },
            [0.3] = { opacity = 0.25 },
            [1]   = { opacity = 0 },
        },
        duration = Config.ANIM.COMBO_FLASH,
        easing = "linear",
        fillMode = "forwards",
        onComplete = function()
            if flash then flash:Destroy() end
        end,
    })
end

function BattleScreen.onBoardSettled_(data)
    if comboShakeWrap_ then
        comboShakeWrap_:SetVisible(false)
    end
end

-- ============================================================================
-- 回合提示 Banner
-- ============================================================================

local TURN_BANNER_COLORS = {
    player = { 80, 200, 255, 255 },   -- 蓝色调
    enemy  = { 255, 80, 80, 255 },    -- 红色调
}
local TURN_BANNER_BG = {
    player = { 20, 60, 100, 180 },
    enemy  = { 100, 20, 20, 180 },
}

--- 显示回合提示（缩放+淡入淡出）
---@param text string
---@param who string "player"|"enemy"
local function showTurnBanner(text, who)
    if not turnBanner_ or not turnBannerLabel_ then return end

    turnBannerLabel_:SetText(text)
    turnBannerLabel_:SetStyle({ fontColor = TURN_BANNER_COLORS[who] or { 255, 255, 255, 255 } })

    local bg = turnBanner_:FindById("turnBannerBg")
    if bg then
        bg:SetStyle({ backgroundColor = TURN_BANNER_BG[who] or { 0, 0, 0, 160 } })
    end

    turnBanner_:SetVisible(true)
    turnBanner_:SetStyle({ opacity = 0, scale = 1.4 })
    turnBanner_:Animate({
        keyframes = {
            [0]    = { opacity = 0,   scale = 1.4 },
            [0.2]  = { opacity = 1,   scale = 1.0 },
            [0.7]  = { opacity = 1,   scale = 1.0 },
            [1]    = { opacity = 0,   scale = 0.9 },
        },
        duration = 1.0,
        easing = "easeOutCubic",
        fillMode = "forwards",
        onComplete = function()
            if turnBanner_ then
                turnBanner_:SetVisible(false)
            end
        end,
    })
end

--- 回合状态变化回调
function BattleScreen.onTurnStateChanged_(data)
    local to = data.to
    local from = data.from
    if to == "ENEMY_TURN" then
        showTurnBanner("\u{654c}\u{602a}\u{56de}\u{5408}", "enemy")
    elseif to == "PLAYER_INPUT" and (from == "ENEMY_TURN" or from == "DAMAGE") then
        showTurnBanner("\u{73a9}\u{5bb6}\u{56de}\u{5408}", "player")
    end
end

return BattleScreen
