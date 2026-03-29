-- ============================================================================
-- UI/RewardScreen.lua - 纪念品奖励选择界面（三选一 + 超限丢弃）
-- 战斗胜利 / 神祠祈祷后弹出，玩家从 3 个纪念品中选 1 个（或跳过）
-- 选择后若纪念品总数超出上限，需从所有纪念品中丢弃一个
-- ============================================================================

local UI          = require("urhox-libs/UI")
local MementoData = require("Rogue.MementoData")

local RewardScreen = {}

---@type table|nil
local root_ = nil
---@type table|nil
local discardOverlay_ = nil

-- 回调
local onSelect_  = nil  -- function(memento, discardIndex) discardIndex: 丢弃的索引（nil 表示无需丢弃）
local onSkip_    = nil  -- function()

-- 奖励选项缓存
local rewardOptions_ = {}
local currentMementos_ = {}
local maxSlots_ = 3

-- 自定义标题（神祠 / 战斗胜利 等不同来源）
local title_ = "战斗胜利！"
local subtitle_ = "选择一件纪念品作为奖励"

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
    discardHint  = { 220, 100, 60, 255 },
    discardBtn   = { 180, 60, 60, 255 },
    newTag       = { 80, 200, 120, 255 },
}

-- ============================================================================
-- 创建界面
-- ============================================================================

--- 创建奖励选择界面
---@param options table[] 3 个纪念品数据（来自 RunManager:generateRewardOptions()）
---@param currentMementos table[] 当前拥有的纪念品列表
---@param maxSlots number 最大纪念品槽位数
---@param callbacks table { onSelect = func(memento, discardIndex), onSkip = func() }
---@param config table|nil 可选配置 { title, subtitle }
---@return table root UI widget
function RewardScreen.create(options, currentMementos, maxSlots, callbacks, config)
    rewardOptions_   = options
    currentMementos_ = currentMementos or {}
    maxSlots_        = maxSlots or 3
    onSelect_        = callbacks.onSelect
    onSkip_          = callbacks.onSkip

    -- 自定义标题
    config = config or {}
    title_    = config.title or "战斗胜利！"
    subtitle_ = config.subtitle or "选择一件纪念品作为奖励"

    local willExceed = (#currentMementos_ + 1) > maxSlots_

    print(string.format("[RewardScreen] create: options=%d, mementos=%d/%d, willExceed=%s, title=%s",
        #options, #currentMementos_, maxSlots_, tostring(willExceed), title_))

    -- 构建 3 张纪念品卡牌
    local cardWidgets = {}
    for i, memento in ipairs(options) do
        print(string.format("[RewardScreen]   option %d: %s (%s)", i, memento.name or "?", memento.rarity or "?"))
        cardWidgets[#cardWidgets + 1] = RewardScreen.createMementoCard_(memento, i, willExceed)
    end

    -- 动态构建 children 数组，避免 nil 空洞导致 ipairs 截断
    local panelChildren = {
        -- 标题
        UI.Label {
            text = title_,
            fontSize = 22,
            color = { 255, 220, 100, 255 },
            fontWeight = "bold",
        },
        UI.Label {
            text = subtitle_,
            fontSize = 13,
            color = COLORS.textSecond,
        },
    }

    -- 纪念品栏提示（栏满时预警）
    if willExceed then
        panelChildren[#panelChildren + 1] = UI.Label {
            text = string.format(
                "纪念品栏已满 (%d/%d)，选择后需丢弃一件纪念品",
                #currentMementos_, maxSlots_),
            fontSize = 11,
            color = COLORS.discardHint,
            marginBottom = 4,
        }
    end

    -- 三张纪念品卡牌
    panelChildren[#panelChildren + 1] = UI.Panel {
        id = "rewardCards",
        flexDirection = "row",
        justifyContent = "center",
        gap = 14,
        children = cardWidgets,
    }

    -- 跳过按钮
    panelChildren[#panelChildren + 1] = UI.Panel {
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
                text = "跳过奖励",
                fontSize = 13,
                color = COLORS.textMuted,
            },
        },
    }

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
                children = panelChildren,
            },
        },
    }

    return root_
end

--- 销毁
function RewardScreen.destroy()
    root_ = nil
    discardOverlay_ = nil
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
---@param willExceed boolean 选择后是否会超出上限
---@return table widget
function RewardScreen.createMementoCard_(memento, index, willExceed)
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
                            RewardScreen.handleSelect_(memento, willExceed)
                        end,
                        children = {
                            UI.Label {
                                text = "选择",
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
---@param willExceed boolean 选择后是否会超出上限
function RewardScreen.handleSelect_(memento, willExceed)
    if willExceed then
        -- 栏满 → 先展示丢弃界面，让玩家选择丢弃哪个
        -- 构建"选择后的完整纪念品列表"（已有 + 新获得）
        RewardScreen.showDiscardOverlay_(memento)
    else
        -- 直接获得，无需丢弃
        if onSelect_ then onSelect_(memento, nil) end
    end
end

--- 显示丢弃纪念品弹窗
--- 展示所有纪念品（已有 + 新获得的），玩家点击一个丢弃
---@param newMemento table 新获得的纪念品
function RewardScreen.showDiscardOverlay_(newMemento)
    if not root_ then return end

    -- 构建完整列表：已有纪念品 + 新纪念品（末尾）
    -- allMementos[i] 中 i=1~#currentMementos_ 是旧的，i=#currentMementos_+1 是新的
    local allMementos = {}
    for _, m in ipairs(currentMementos_) do
        allMementos[#allMementos + 1] = { data = m, isNew = false }
    end
    allMementos[#allMementos + 1] = { data = newMemento, isNew = true }

    -- 构建丢弃卡片
    local discardCards = {}
    for i, entry in ipairs(allMementos) do
        local m = entry.data
        local isNew = entry.isNew
        local rarityColor = MementoData.RARITY_COLORS[m.rarity] or { 180, 180, 180, 255 }
        local rarityBg    = MementoData.RARITY_BG[m.rarity] or { 50, 50, 50, 200 }

        discardCards[#discardCards + 1] = UI.Panel {
            width = 120,
            backgroundColor = isNew and { 30, 45, 35, 240 } or { 40, 35, 45, 240 },
            borderRadius = 10,
            borderWidth = 2,
            borderColor = isNew and COLORS.newTag or rarityColor,
            overflow = "hidden",
            cursor = "pointer",
            onClick = function()
                if discardOverlay_ then
                    discardOverlay_:Destroy()
                    discardOverlay_ = nil
                end
                if isNew then
                    -- 丢弃新获得的纪念品 = 等于没有获得（丢弃索引传 -1 表示丢弃新物品）
                    if onSelect_ then onSelect_(newMemento, -1) end
                else
                    -- 丢弃已有的第 i 个纪念品
                    if onSelect_ then onSelect_(newMemento, i) end
                end
            end,
            children = {
                -- 新物品标签 或 品质头
                UI.Panel {
                    width = "100%",
                    height = 24,
                    backgroundColor = isNew and { 40, 100, 60, 220 } or rarityBg,
                    flexDirection = "row",
                    justifyContent = "center",
                    alignItems = "center",
                    gap = 4,
                    children = isNew
                        and {
                            UI.Label { text = m.icon or "?", fontSize = 14 },
                            UI.Label { text = "新", fontSize = 10, color = COLORS.newTag, fontWeight = "bold" },
                        }
                        or {
                            UI.Label { text = m.icon or "?", fontSize = 14 },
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
                            color = isNew and COLORS.newTag or rarityColor,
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
                -- 丢弃标签
                UI.Panel {
                    width = "100%",
                    height = 26,
                    backgroundColor = COLORS.discardBtn,
                    justifyContent = "center",
                    alignItems = "center",
                    children = {
                        UI.Label {
                            text = "丢弃",
                            fontSize = 11,
                            color = { 255, 200, 200, 255 },
                            fontWeight = "bold",
                        },
                    },
                },
            },
        }
    end

    discardOverlay_ = UI.Panel {
        id = "discardOverlay",
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        backgroundColor = { 0, 0, 0, 200 },
        justifyContent = "center",
        alignItems = "center",
        children = {
            UI.Panel {
                width = 520,
                backgroundColor = { 30, 28, 35, 245 },
                borderRadius = 14,
                borderWidth = 1,
                borderColor = COLORS.discardHint,
                paddingTop = 24,
                paddingBottom = 20,
                paddingLeft = 20,
                paddingRight = 20,
                alignItems = "center",
                gap = 14,
                children = {
                    -- 标题
                    UI.Label {
                        text = "纪念品栏已满，请丢弃一件",
                        fontSize = 16,
                        color = COLORS.discardHint,
                        fontWeight = "bold",
                    },
                    UI.Label {
                        text = string.format("上限 %d 件，点击要丢弃的纪念品", maxSlots_),
                        fontSize = 11,
                        color = COLORS.textMuted,
                    },

                    -- 所有纪念品网格（含新获得的）
                    UI.Panel {
                        flexDirection = "row",
                        justifyContent = "center",
                        flexWrap = "wrap",
                        gap = 10,
                        children = discardCards,
                    },

                    -- 取消按钮（返回三选一）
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
                            if discardOverlay_ then
                                discardOverlay_:Destroy()
                                discardOverlay_ = nil
                            end
                        end,
                        children = {
                            UI.Label {
                                text = "取消",
                                fontSize = 12,
                                color = COLORS.textMuted,
                            },
                        },
                    },
                },
            },
        },
    }

    root_:AddChild(discardOverlay_)
end

return RewardScreen
