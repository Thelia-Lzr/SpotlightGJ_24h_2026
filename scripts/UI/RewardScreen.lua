-- ============================================================================
-- UI/RewardScreen.lua - 纪念品奖励选择界面（三选一）
-- 战斗胜利后弹出，玩家从 3 个纪念品中选 1 个（或跳过）
-- 纪念品栏满时需选择替换哪个已有纪念品
-- ============================================================================

local UI          = require("urhox-libs/UI")
local MementoData = require("Rogue.MementoData")

local RewardScreen = {}

---@type table|nil
local root_ = nil
---@type table|nil
local replaceOverlay_ = nil

-- 回调
local onSelect_  = nil  -- function(memento, replaceIndex)
local onSkip_    = nil  -- function()

-- 奖励选项缓存
local rewardOptions_ = {}
local currentMementos_ = {}
local maxSlots_ = 3

-- ============================================================================
-- 颜色常量
-- ============================================================================

local COLORS = {
    bg           = { 0, 0, 0, 190 },
    panelBg      = { 25, 28, 40, 245 },
    cardBg       = { 35, 38, 52, 240 },
    cardSelected = { 50, 55, 75, 240 },
    border       = { 60, 65, 80, 255 },
    textPrimary  = { 240, 240, 245, 255 },
    textSecond   = { 180, 180, 190, 255 },
    textMuted    = { 120, 120, 130, 255 },
    selectBtn    = { 60, 130, 200, 255 },
    skipBtn      = { 80, 80, 90, 255 },
    replaceHint  = { 220, 160, 60, 255 },
}

-- ============================================================================
-- 创建界面
-- ============================================================================

--- 创建奖励选择界面
---@param options table[] 3 个纪念品数据（来自 RunManager:generateRewardOptions()）
---@param currentMementos table[] 当前拥有的纪念品列表
---@param maxSlots number 最大纪念品槽位数
---@param callbacks table { onSelect = func(memento, replaceIndex), onSkip = func() }
---@return table root UI widget
function RewardScreen.create(options, currentMementos, maxSlots, callbacks)
    rewardOptions_   = options
    currentMementos_ = currentMementos or {}
    maxSlots_        = maxSlots or 3
    onSelect_        = callbacks.onSelect
    onSkip_          = callbacks.onSkip

    local slotsAreFull = #currentMementos_ >= maxSlots_

    -- 构建 3 张纪念品卡牌
    local cardWidgets = {}
    for i, memento in ipairs(options) do
        cardWidgets[#cardWidgets + 1] = RewardScreen.createMementoCard_(memento, i, slotsAreFull)
    end

    root_ = UI.Panel {
        id = "rewardScreen",
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        backgroundColor = COLORS.bg,
        justifyContent = "center",
        alignItems = "center",
        children = {
            UI.Panel {
                id = "rewardPanel",
                width = 560,
                backgroundColor = COLORS.panelBg,
                borderRadius = 16,
                borderWidth = 1,
                borderColor = COLORS.border,
                paddingTop = 28,
                paddingBottom = 24,
                paddingLeft = 24,
                paddingRight = 24,
                alignItems = "center",
                gap = 16,
                children = {
                    -- 标题
                    UI.Label {
                        text = "\u{6218}\u{6597}\u{80dc}\u{5229}\u{ff01}",  -- 战斗胜利！
                        fontSize = 22,
                        color = { 255, 220, 100, 255 },
                        fontWeight = "bold",
                    },
                    UI.Label {
                        text = "\u{9009}\u{62e9}\u{4e00}\u{4ef6}\u{7eaa}\u{5ff5}\u{54c1}\u{4f5c}\u{4e3a}\u{5956}\u{52b1}",  -- 选择一件纪念品作为奖励
                        fontSize = 13,
                        color = COLORS.textSecond,
                    },

                    -- 纪念品槽位提示（栏满时显示）
                    slotsAreFull and UI.Label {
                        text = string.format(
                            "\u{7eaa}\u{5ff5}\u{54c1}\u{680f}\u{5df2}\u{6ee1} (%d/%d)\u{ff0c}\u{9009}\u{62e9}\u{540e}\u{9700}\u{66ff}\u{6362}\u{5df2}\u{6709}\u{7eaa}\u{5ff5}\u{54c1}",
                            #currentMementos_, maxSlots_),
                        fontSize = 11,
                        color = COLORS.replaceHint,
                        marginBottom = 4,
                    } or nil,

                    -- 三张纪念品卡牌
                    UI.Panel {
                        id = "rewardCards",
                        flexDirection = "row",
                        justifyContent = "center",
                        gap = 14,
                        children = cardWidgets,
                    },

                    -- 跳过按钮
                    UI.Panel {
                        width = 140,
                        height = 36,
                        marginTop = 4,
                        backgroundColor = COLORS.skipBtn,
                        borderRadius = 8,
                        justifyContent = "center",
                        alignItems = "center",
                        cursor = "pointer",
                        onClick = function()
                            if onSkip_ then onSkip_() end
                        end,
                        children = {
                            UI.Label {
                                text = "\u{8df3}\u{8fc7}\u{5956}\u{52b1}",  -- 跳过奖励
                                fontSize = 13,
                                color = COLORS.textMuted,
                            },
                        },
                    },
                },
            },
        },
    }

    return root_
end

--- 销毁
function RewardScreen.destroy()
    root_ = nil
    replaceOverlay_ = nil
    onSelect_ = nil
    onSkip_ = nil
    rewardOptions_ = {}
    currentMementos_ = {}
end

-- ============================================================================
-- 纪念品卡牌
-- ============================================================================

--- 创建单张纪念品卡牌
---@param memento table 纪念品数据
---@param index number 索引
---@param slotsAreFull boolean 栏位是否已满
---@return table widget
function RewardScreen.createMementoCard_(memento, index, slotsAreFull)
    local rarityColor = MementoData.RARITY_COLORS[memento.rarity] or { 180, 180, 180, 255 }
    local rarityBg    = MementoData.RARITY_BG[memento.rarity] or { 50, 50, 50, 200 }
    local rarityName  = MementoData.RARITY_NAMES[memento.rarity] or ""

    return UI.Panel {
        id = "rewardCard_" .. index,
        width = 155,
        backgroundColor = COLORS.cardBg,
        borderRadius = 12,
        borderWidth = 2,
        borderColor = rarityColor,
        overflow = "hidden",
        children = {
            -- 品质标签头
            UI.Panel {
                width = "100%",
                height = 28,
                backgroundColor = rarityBg,
                justifyContent = "center",
                alignItems = "center",
                children = {
                    UI.Label {
                        text = rarityName,
                        fontSize = 11,
                        color = rarityColor,
                        fontWeight = "bold",
                    },
                },
            },

            -- 图标区域
            UI.Panel {
                width = "100%",
                height = 60,
                justifyContent = "center",
                alignItems = "center",
                children = {
                    UI.Label {
                        text = memento.icon or "?",
                        fontSize = 36,
                        textAlign = "center",
                    },
                },
            },

            -- 信息区域
            UI.Panel {
                width = "100%",
                padding = 10,
                alignItems = "center",
                gap = 6,
                children = {
                    UI.Label {
                        text = memento.name,
                        fontSize = 14,
                        color = COLORS.textPrimary,
                        fontWeight = "bold",
                        textAlign = "center",
                    },
                    UI.Label {
                        text = memento.desc,
                        fontSize = 11,
                        color = COLORS.textSecond,
                        textAlign = "center",
                    },
                },
            },

            -- 选择按钮
            UI.Panel {
                width = "100%",
                paddingLeft = 10,
                paddingRight = 10,
                paddingBottom = 10,
                children = {
                    UI.Panel {
                        width = "100%",
                        height = 32,
                        backgroundColor = COLORS.selectBtn,
                        borderRadius = 8,
                        justifyContent = "center",
                        alignItems = "center",
                        cursor = "pointer",
                        onClick = function()
                            RewardScreen.handleSelect_(memento, slotsAreFull)
                        end,
                        children = {
                            UI.Label {
                                text = "\u{9009}\u{62e9}",  -- 选择
                                fontSize = 13,
                                color = { 255, 255, 255, 230 },
                                fontWeight = "bold",
                            },
                        },
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 选择处理
-- ============================================================================

--- 处理纪念品选择
---@param memento table 选中的纪念品
---@param slotsAreFull boolean 栏位是否已满
function RewardScreen.handleSelect_(memento, slotsAreFull)
    if slotsAreFull then
        -- 栏满 → 弹出替换界面
        RewardScreen.showReplaceOverlay_(memento)
    else
        -- 直接获得
        if onSelect_ then onSelect_(memento, nil) end
    end
end

--- 显示替换纪念品弹窗
---@param newMemento table 新纪念品
function RewardScreen.showReplaceOverlay_(newMemento)
    if not root_ then return end

    -- 已有纪念品卡牌列表
    local existingCards = {}
    for i, m in ipairs(currentMementos_) do
        local rarityColor = MementoData.RARITY_COLORS[m.rarity] or { 180, 180, 180, 255 }
        local rarityBg    = MementoData.RARITY_BG[m.rarity] or { 50, 50, 50, 200 }

        existingCards[#existingCards + 1] = UI.Panel {
            width = 120,
            backgroundColor = { 40, 35, 35, 240 },
            borderRadius = 10,
            borderWidth = 2,
            borderColor = { 200, 80, 80, 200 },
            overflow = "hidden",
            cursor = "pointer",
            onClick = function()
                -- 替换此纪念品
                if replaceOverlay_ then
                    replaceOverlay_:Destroy()
                    replaceOverlay_ = nil
                end
                if onSelect_ then onSelect_(newMemento, i) end
            end,
            children = {
                -- 品质头
                UI.Panel {
                    width = "100%",
                    height = 24,
                    backgroundColor = rarityBg,
                    justifyContent = "center",
                    alignItems = "center",
                    children = {
                        UI.Label {
                            text = m.icon or "?",
                            fontSize = 16,
                        },
                    },
                },
                -- 名称 + 描述
                UI.Panel {
                    width = "100%",
                    padding = 8,
                    alignItems = "center",
                    gap = 4,
                    children = {
                        UI.Label {
                            text = m.name,
                            fontSize = 12,
                            color = rarityColor,
                            fontWeight = "bold",
                            textAlign = "center",
                        },
                        UI.Label {
                            text = m.desc,
                            fontSize = 10,
                            color = COLORS.textMuted,
                            textAlign = "center",
                        },
                    },
                },
                -- 替换标签
                UI.Panel {
                    width = "100%",
                    height = 26,
                    backgroundColor = { 150, 50, 50, 220 },
                    justifyContent = "center",
                    alignItems = "center",
                    children = {
                        UI.Label {
                            text = "\u{66ff}\u{6362}",  -- 替换
                            fontSize = 11,
                            color = { 255, 200, 200, 255 },
                            fontWeight = "bold",
                        },
                    },
                },
            },
        }
    end

    -- 新纪念品预览（左上角）
    local newRarityColor = MementoData.RARITY_COLORS[newMemento.rarity] or { 180, 180, 180, 255 }

    replaceOverlay_ = UI.Panel {
        id = "replaceOverlay",
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        backgroundColor = { 0, 0, 0, 180 },
        justifyContent = "center",
        alignItems = "center",
        children = {
            UI.Panel {
                width = 480,
                backgroundColor = { 30, 28, 35, 245 },
                borderRadius = 14,
                borderWidth = 1,
                borderColor = COLORS.replaceHint,
                paddingTop = 24,
                paddingBottom = 20,
                paddingLeft = 20,
                paddingRight = 20,
                alignItems = "center",
                gap = 14,
                children = {
                    -- 标题
                    UI.Label {
                        text = "\u{9009}\u{62e9}\u{8981}\u{66ff}\u{6362}\u{7684}\u{7eaa}\u{5ff5}\u{54c1}",  -- 选择要替换的纪念品
                        fontSize = 16,
                        color = COLORS.replaceHint,
                        fontWeight = "bold",
                    },

                    -- 新纪念品预览
                    UI.Panel {
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 8,
                        marginBottom = 4,
                        children = {
                            UI.Label {
                                text = "\u{65b0}:",
                                fontSize = 12,
                                color = COLORS.textMuted,
                            },
                            UI.Label {
                                text = newMemento.icon or "?",
                                fontSize = 20,
                            },
                            UI.Label {
                                text = newMemento.name,
                                fontSize = 14,
                                color = newRarityColor,
                                fontWeight = "bold",
                            },
                            UI.Label {
                                text = newMemento.desc,
                                fontSize = 11,
                                color = COLORS.textSecond,
                            },
                        },
                    },

                    -- 已有纪念品网格
                    UI.Panel {
                        flexDirection = "row",
                        justifyContent = "center",
                        flexWrap = "wrap",
                        gap = 10,
                        children = existingCards,
                    },

                    -- 取消按钮
                    UI.Panel {
                        width = 120,
                        height = 32,
                        marginTop = 4,
                        backgroundColor = COLORS.skipBtn,
                        borderRadius = 8,
                        justifyContent = "center",
                        alignItems = "center",
                        cursor = "pointer",
                        onClick = function()
                            if replaceOverlay_ then
                                replaceOverlay_:Destroy()
                                replaceOverlay_ = nil
                            end
                        end,
                        children = {
                            UI.Label {
                                text = "\u{53d6}\u{6d88}",  -- 取消
                                fontSize = 12,
                                color = COLORS.textMuted,
                            },
                        },
                    },
                },
            },
        },
    }

    root_:AddChild(replaceOverlay_)
end

return RewardScreen
