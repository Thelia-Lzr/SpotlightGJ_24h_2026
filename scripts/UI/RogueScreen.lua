-- ============================================================================
-- UI/RogueScreen.lua - 肉鸽事件选择主界面
-- 月圆之夜式三选一事件卡牌，支持遗忘之水跳过
-- ============================================================================

local UI        = require("urhox-libs/UI")
local EventPool = require("Rogue.EventPool")
local MementoData = require("Rogue.MementoData")

local RogueScreen = {}

---@type table|nil
local root_ = nil
---@type table|nil
local cardsContainer_ = nil
---@type table|nil
local hpLabel_ = nil
---@type table|nil
local coinLabel_ = nil
---@type table|nil
local chapterLabel_ = nil
---@type table|nil
local progressBar_ = nil
---@type table|nil
local progressLabel_ = nil
---@type table|nil
local forgetBtn_ = nil
---@type table|nil
local mementoRow_ = nil
---@type table|nil
local restOverlay_ = nil

-- 回调
local onCardSelect_ = nil      -- function(index)
local onForgetWater_ = nil     -- function(index)
local forgetMode_ = false      -- 遗忘之水选择模式

-- ============================================================================
-- 颜色常量
-- ============================================================================

local COLORS = {
    bg          = { 15, 18, 28, 255 },
    topBar      = { 0, 0, 0, 140 },
    cardBorder  = { 60, 65, 80, 255 },
    cardHover   = { 80, 85, 100, 255 },
    textPrimary = { 240, 240, 245, 255 },
    textSecond  = { 180, 180, 190, 255 },
    textMuted   = { 120, 120, 130, 255 },
    hpGreen     = { 76, 175, 80, 255 },
    hpRed       = { 244, 67, 54, 255 },
    coinGold    = { 255, 200, 60, 255 },
    progressBg  = { 40, 40, 50, 200 },
    progressFill = { 80, 160, 220, 255 },
    forgetBtn   = { 100, 80, 160, 255 },
    forgetActive = { 160, 80, 80, 255 },
}

-- ============================================================================
-- 创建界面
-- ============================================================================

--- 创建肉鸽事件选择界面
---@param snapshot table RunManager:getSnapshot() 返回的数据
---@param callbacks table { onCardSelect, onForgetWater }
---@return table root UI widget
function RogueScreen.create(snapshot, callbacks)
    onCardSelect_  = callbacks.onCardSelect
    onForgetWater_ = callbacks.onForgetWater
    forgetMode_    = false

    root_ = UI.Panel {
        id = "rogueScreen",
        width = "100%",
        height = "100%",
        backgroundColor = COLORS.bg,
        flexDirection = "column",
        children = {
            -- 顶部状态栏
            RogueScreen.createTopBar_(snapshot),

            -- 纪念品栏
            RogueScreen.createMementoBar_(snapshot),

            -- 中间：卡牌区
            UI.Panel {
                id = "cardArea",
                flex = 1,
                width = "100%",
                justifyContent = "center",
                alignItems = "center",
                children = {
                    -- 提示文字
                    UI.Label {
                        id = "promptLabel",
                        text = "\u{9009}\u{62e9}\u{4e00}\u{5f20}\u{4e8b}\u{4ef6}\u{5361}\u{7247}\u{6267}\u{884c}",
                        fontSize = 16,
                        color = COLORS.textSecond,
                        marginBottom = 16,
                    },
                    -- 三张卡牌容器
                    UI.Panel {
                        id = "cardsContainer",
                        flexDirection = "row",
                        justifyContent = "center",
                        alignItems = "stretch",
                        gap = 20,
                    },
                },
            },

            -- 底部：进度条 + 遗忘之水
            RogueScreen.createBottomBar_(snapshot),
        },
    }

    -- 缓存引用
    cardsContainer_ = root_:FindById("cardsContainer")
    hpLabel_        = root_:FindById("hpLabel")
    coinLabel_      = root_:FindById("coinLabel")
    chapterLabel_   = root_:FindById("chapterLabel")
    progressBar_    = root_:FindById("progressFill")
    progressLabel_  = root_:FindById("progressLabel")
    forgetBtn_      = root_:FindById("forgetBtn")
    mementoRow_     = root_:FindById("mementoRow")

    -- 填充卡牌
    RogueScreen.refreshCards_(snapshot.visibleCards)

    return root_
end

--- 销毁
function RogueScreen.destroy()
    root_ = nil
    cardsContainer_ = nil
    hpLabel_ = nil
    coinLabel_ = nil
    chapterLabel_ = nil
    progressBar_ = nil
    progressLabel_ = nil
    forgetBtn_ = nil
    mementoRow_ = nil
    restOverlay_ = nil
    onCardSelect_ = nil
    onForgetWater_ = nil
    forgetMode_ = false
end

-- ============================================================================
-- 顶部状态栏
-- ============================================================================

---@param snap table
---@return table
function RogueScreen.createTopBar_(snap)
    local hpPct = snap.maxHp > 0 and snap.playerHp / snap.maxHp or 0
    local hpColor = hpPct > 0.5 and COLORS.hpGreen or COLORS.hpRed

    return UI.Panel {
        id = "topBar",
        width = "100%",
        height = 48,
        flexShrink = 0,
        flexDirection = "row",
        alignItems = "center",
        paddingLeft = 20,
        paddingRight = 20,
        backgroundColor = COLORS.topBar,
        children = {
            -- 章节名称
            UI.Label {
                id = "chapterLabel",
                text = string.format(
                    "\u{7b2c} %d \u{7ae0} \u{00b7} %s",
                    snap.chapter, snap.chapterName),
                fontSize = 16,
                color = COLORS.textPrimary,
                fontWeight = "bold",
            },
            -- 弹性间距
            UI.Panel { flex = 1, pointerEvents = "none" },
            -- HP 显示
            UI.Panel {
                flexDirection = "row",
                alignItems = "center",
                gap = 6,
                children = {
                    UI.Label {
                        text = "\u{2764}",
                        fontSize = 14,
                        color = hpColor,
                    },
                    -- HP 条
                    UI.Panel {
                        width = 100,
                        height = 12,
                        backgroundColor = { 40, 40, 40, 200 },
                        borderRadius = 6,
                        overflow = "hidden",
                        children = {
                            UI.Panel {
                                id = "topHpBar",
                                width = string.format("%.0f%%", hpPct * 100),
                                height = "100%",
                                backgroundColor = hpColor,
                                borderRadius = 6,
                            },
                        },
                    },
                    UI.Label {
                        id = "hpLabel",
                        text = string.format("%d/%d", snap.playerHp, snap.maxHp),
                        fontSize = 12,
                        color = hpColor,
                    },
                },
            },
            -- 金币
            UI.Panel {
                flexDirection = "row",
                alignItems = "center",
                gap = 4,
                marginLeft = 20,
                children = {
                    UI.Label {
                        text = "\u{1f4b0}",
                        fontSize = 14,
                        color = COLORS.coinGold,
                    },
                    UI.Label {
                        id = "coinLabel",
                        text = tostring(snap.coins),
                        fontSize = 14,
                        color = COLORS.coinGold,
                        fontWeight = "bold",
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 纪念品栏
-- ============================================================================

---@param snap table
---@return table
function RogueScreen.createMementoBar_(snap)
    local mementoWidgets = {}
    for i, m in ipairs(snap.mementos) do
        local rarityColor = MementoData.RARITY_COLORS[m.rarity] or { 180, 180, 180, 255 }
        local rarityBg = MementoData.RARITY_BG[m.rarity] or { 50, 50, 50, 200 }
        mementoWidgets[#mementoWidgets + 1] = UI.Panel {
            width = 36,
            height = 36,
            backgroundColor = rarityBg,
            borderRadius = 6,
            borderWidth = 1,
            borderColor = rarityColor,
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label {
                    text = m.icon or "?",
                    fontSize = 18,
                    textAlign = "center",
                },
            },
        }
    end

    -- 空槽位
    for _ = #snap.mementos + 1, snap.maxSlots do
        mementoWidgets[#mementoWidgets + 1] = UI.Panel {
            width = 36,
            height = 36,
            backgroundColor = { 30, 30, 40, 150 },
            borderRadius = 6,
            borderWidth = 1,
            borderColor = { 60, 60, 70, 150 },
            borderStyle = "dashed",
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label {
                    text = "+",
                    fontSize = 16,
                    color = { 80, 80, 90, 150 },
                    textAlign = "center",
                },
            },
        }
    end

    return UI.Panel {
        id = "mementoBar",
        width = "100%",
        flexShrink = 0,
        flexDirection = "row",
        paddingLeft = 20,
        paddingTop = 6,
        paddingBottom = 6,
        gap = 6,
        alignItems = "center",
        visible = snap.maxSlots > 0,
        children = {
            UI.Label {
                text = "\u{7eaa}\u{5ff5}\u{54c1}",  -- 纪念品
                fontSize = 11,
                color = COLORS.textMuted,
                marginRight = 4,
            },
            UI.Panel {
                id = "mementoRow",
                flexDirection = "row",
                gap = 6,
                children = mementoWidgets,
            },
        },
    }
end

-- ============================================================================
-- 事件卡牌
-- ============================================================================

--- 创建单张事件卡牌
---@param card table 事件卡牌数据
---@param index number 卡牌索引
---@return table widget
function RogueScreen.createCard_(card, index)
    local typeInfo = EventPool.TYPE_INFO[card.type] or EventPool.TYPE_INFO.battle

    return UI.Panel {
        id = "card_" .. index,
        width = 180,
        minHeight = 220,
        backgroundColor = { 30, 32, 45, 240 },
        borderRadius = 12,
        borderWidth = 2,
        borderColor = forgetMode_ and COLORS.forgetActive or typeInfo.color,
        overflow = "hidden",
        cursor = "pointer",
        onClick = function()
            if forgetMode_ then
                -- 遗忘之水模式：跳过这张卡
                forgetMode_ = false
                if onForgetWater_ then onForgetWater_(index) end
            else
                -- 正常模式：选择这张卡
                if onCardSelect_ then onCardSelect_(index) end
            end
        end,
        children = {
            -- 类型标签头
            UI.Panel {
                width = "100%",
                height = 44,
                backgroundColor = typeInfo.bgColor,
                justifyContent = "center",
                alignItems = "center",
                flexDirection = "row",
                gap = 6,
                children = {
                    UI.Label {
                        text = typeInfo.icon,
                        fontSize = 18,
                    },
                    UI.Label {
                        text = typeInfo.label,
                        fontSize = 14,
                        color = typeInfo.color,
                        fontWeight = "bold",
                    },
                },
            },

            -- 卡牌内容
            UI.Panel {
                flex = 1,
                width = "100%",
                padding = 14,
                justifyContent = "space-between",
                alignItems = "center",
                children = {
                    -- 敌人/事件名称
                    UI.Label {
                        text = card.name or "???",
                        fontSize = 15,
                        color = COLORS.textPrimary,
                        fontWeight = "bold",
                        textAlign = "center",
                        marginBottom = 8,
                    },

                    -- 描述
                    UI.Label {
                        text = card.desc or "",
                        fontSize = 11,
                        color = COLORS.textSecond,
                        textAlign = "center",
                        marginBottom = 12,
                    },

                    -- 按钮
                    UI.Panel {
                        width = "100%",
                        height = 34,
                        backgroundColor = forgetMode_
                            and COLORS.forgetActive
                            or typeInfo.bgColor,
                        borderRadius = 8,
                        justifyContent = "center",
                        alignItems = "center",
                        children = {
                            UI.Label {
                                text = forgetMode_
                                    and "\u{8df3}\u{8fc7}"   -- 跳过
                                    or "\u{9009}\u{62e9}",    -- 选择
                                fontSize = 13,
                                color = { 255, 255, 255, 230 },
                                fontWeight = "bold",
                                textAlign = "center",
                            },
                        },
                    },
                },
            },
        },
    }
end

--- 刷新卡牌显示
---@param cards table[] 可见卡牌列表
function RogueScreen.refreshCards_(cards)
    if not cardsContainer_ then return end
    cardsContainer_:ClearChildren()

    for i, card in ipairs(cards) do
        local cardWidget = RogueScreen.createCard_(card, i)
        cardsContainer_:AddChild(cardWidget)
    end
end

-- ============================================================================
-- 底部状态栏
-- ============================================================================

---@param snap table
---@return table
function RogueScreen.createBottomBar_(snap)
    local pct = snap.total > 0 and snap.consumed / snap.total or 0

    return UI.Panel {
        id = "bottomBar",
        width = "100%",
        height = 56,
        flexShrink = 0,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "center",
        paddingLeft = 24,
        paddingRight = 24,
        gap = 20,
        backgroundColor = COLORS.topBar,
        children = {
            -- 进度条
            UI.Panel {
                flexDirection = "row",
                alignItems = "center",
                gap = 10,
                children = {
                    UI.Label {
                        text = "\u{5269}\u{4f59}\u{4e8b}\u{4ef6}",  -- 剩余事件
                        fontSize = 12,
                        color = COLORS.textMuted,
                    },
                    UI.Panel {
                        width = 160,
                        height = 10,
                        backgroundColor = COLORS.progressBg,
                        borderRadius = 5,
                        overflow = "hidden",
                        children = {
                            UI.Panel {
                                id = "progressFill",
                                width = string.format("%.0f%%", pct * 100),
                                height = "100%",
                                backgroundColor = COLORS.progressFill,
                                borderRadius = 5,
                            },
                        },
                    },
                    UI.Label {
                        id = "progressLabel",
                        text = string.format("%d/%d", snap.consumed, snap.total),
                        fontSize = 12,
                        color = COLORS.textSecond,
                    },
                },
            },

            -- 遗忘之水按钮
            UI.Panel {
                id = "forgetBtn",
                paddingLeft = 14,
                paddingRight = 14,
                paddingTop = 8,
                paddingBottom = 8,
                backgroundColor = snap.forgetWater > 0
                    and COLORS.forgetBtn
                    or { 60, 60, 70, 200 },
                borderRadius = 8,
                cursor = snap.forgetWater > 0 and "pointer" or "default",
                opacity = snap.forgetWater > 0 and 1.0 or 0.5,
                onClick = function()
                    if snap.forgetWater > 0 then
                        forgetMode_ = not forgetMode_
                        -- 刷新卡牌边框颜色
                        RogueScreen.refreshCards_(snap.visibleCards)
                        -- 更新按钮样式
                        if forgetBtn_ then
                            forgetBtn_:SetStyle({
                                backgroundColor = forgetMode_
                                    and COLORS.forgetActive
                                    or COLORS.forgetBtn,
                            })
                        end
                        -- 更新提示文字
                        local prompt = root_ and root_:FindById("promptLabel")
                        if prompt then
                            prompt:SetStyle({
                                text = forgetMode_
                                    and "\u{70b9}\u{51fb}\u{4e00}\u{5f20}\u{5361}\u{7247}\u{8df3}\u{8fc7}"
                                    or "\u{9009}\u{62e9}\u{4e00}\u{5f20}\u{4e8b}\u{4ef6}\u{5361}\u{7247}\u{6267}\u{884c}",
                                color = forgetMode_
                                    and COLORS.forgetActive
                                    or COLORS.textSecond,
                            })
                        end
                    end
                end,
                children = {
                    UI.Label {
                        text = string.format(
                            "\u{1f4a7} \u{9057}\u{5fd8}\u{4e4b}\u{6c34} x%d",
                            snap.forgetWater),
                        fontSize = 12,
                        color = { 255, 255, 255, 230 },
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 数据刷新
-- ============================================================================

--- 使用新的快照刷新整个界面
---@param snap table RunManager:getSnapshot()
function RogueScreen.refresh(snap)
    if not root_ then return end

    -- 刷新顶栏
    if hpLabel_ then
        local hpPct = snap.maxHp > 0 and snap.playerHp / snap.maxHp or 0
        local hpColor = hpPct > 0.5 and COLORS.hpGreen or COLORS.hpRed
        hpLabel_:SetStyle({
            text = string.format("%d/%d", snap.playerHp, snap.maxHp),
            color = hpColor,
        })
        local topHpBar = root_:FindById("topHpBar")
        if topHpBar then
            topHpBar:SetStyle({
                width = string.format("%.0f%%", hpPct * 100),
                backgroundColor = hpColor,
            })
        end
    end
    if coinLabel_ then
        coinLabel_:SetStyle({ text = tostring(snap.coins) })
    end
    if chapterLabel_ then
        chapterLabel_:SetStyle({
            text = string.format(
                "\u{7b2c} %d \u{7ae0} \u{00b7} %s",
                snap.chapter, snap.chapterName),
        })
    end

    -- 刷新进度
    if progressBar_ then
        local pct = snap.total > 0 and snap.consumed / snap.total or 0
        progressBar_:SetStyle({
            width = string.format("%.0f%%", pct * 100),
        })
    end
    if progressLabel_ then
        progressLabel_:SetStyle({
            text = string.format("%d/%d", snap.consumed, snap.total),
        })
    end

    -- 刷新卡牌
    forgetMode_ = false
    RogueScreen.refreshCards_(snap.visibleCards)

    -- 刷新纪念品
    RogueScreen.refreshMementos_(snap)
end

--- 刷新纪念品显示
---@param snap table
function RogueScreen.refreshMementos_(snap)
    if not mementoRow_ then return end
    mementoRow_:ClearChildren()

    for _, m in ipairs(snap.mementos) do
        local rarityColor = MementoData.RARITY_COLORS[m.rarity] or { 180, 180, 180, 255 }
        local rarityBg = MementoData.RARITY_BG[m.rarity] or { 50, 50, 50, 200 }
        mementoRow_:AddChild(UI.Panel {
            width = 36,
            height = 36,
            backgroundColor = rarityBg,
            borderRadius = 6,
            borderWidth = 1,
            borderColor = rarityColor,
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label {
                    text = m.icon or "?",
                    fontSize = 18,
                    textAlign = "center",
                },
            },
        })
    end

    for _ = #snap.mementos + 1, snap.maxSlots do
        mementoRow_:AddChild(UI.Panel {
            width = 36,
            height = 36,
            backgroundColor = { 30, 30, 40, 150 },
            borderRadius = 6,
            borderWidth = 1,
            borderColor = { 60, 60, 70, 150 },
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label {
                    text = "+",
                    fontSize = 16,
                    color = { 80, 80, 90, 150 },
                    textAlign = "center",
                },
            },
        })
    end
end

-- ============================================================================
-- 休息结果弹窗
-- ============================================================================

--- 显示休息结果浮层
---@param healAmount number
---@param onDismiss function
function RogueScreen.showRestResult(healAmount, onDismiss)
    if not root_ then return end

    restOverlay_ = UI.Panel {
        id = "restOverlay",
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        backgroundColor = { 0, 0, 0, 160 },
        justifyContent = "center",
        alignItems = "center",
        onClick = function()
            if restOverlay_ then
                restOverlay_:Destroy()
                restOverlay_ = nil
            end
            if onDismiss then onDismiss() end
        end,
        children = {
            UI.Panel {
                width = 280,
                paddingTop = 30,
                paddingBottom = 30,
                paddingLeft = 24,
                paddingRight = 24,
                backgroundColor = { 30, 50, 40, 240 },
                borderRadius = 16,
                borderWidth = 2,
                borderColor = COLORS.hpGreen,
                alignItems = "center",
                gap = 12,
                children = {
                    UI.Label {
                        text = "\u{1f33f}",
                        fontSize = 36,
                    },
                    UI.Label {
                        text = "\u{7bc1}\u{706b}\u{4f11}\u{606f}",
                        fontSize = 20,
                        color = COLORS.hpGreen,
                        fontWeight = "bold",
                    },
                    UI.Label {
                        text = string.format(
                            "\u{6062}\u{590d}\u{4e86} %d \u{70b9}\u{751f}\u{547d}\u{503c}",
                            healAmount),
                        fontSize = 14,
                        color = COLORS.textSecond,
                    },
                    UI.Label {
                        text = "\u{70b9}\u{51fb}\u{4efb}\u{610f}\u{4f4d}\u{7f6e}\u{7ee7}\u{7eed}",
                        fontSize = 11,
                        color = COLORS.textMuted,
                        marginTop = 8,
                    },
                },
            },
        },
    }
    root_:AddChild(restOverlay_)
end

-- ============================================================================
-- 章节通关弹窗
-- ============================================================================

--- 显示章节通关弹窗
---@param chapter number 通关的章节号
---@param nextChapterName string 下一章名称
---@param onContinue function
function RogueScreen.showChapterClear(chapter, nextChapterName, onContinue)
    if not root_ then return end

    ---@type table|nil
    local overlay = nil
    overlay = UI.Panel {
        id = "chapterClearOverlay",
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        backgroundColor = { 0, 0, 0, 180 },
        justifyContent = "center",
        alignItems = "center",
        children = {
            UI.Panel {
                width = 320,
                paddingTop = 36,
                paddingBottom = 30,
                paddingLeft = 28,
                paddingRight = 28,
                backgroundColor = { 30, 35, 50, 240 },
                borderRadius = 16,
                borderWidth = 2,
                borderColor = { 80, 160, 220, 255 },
                alignItems = "center",
                gap = 14,
                children = {
                    UI.Label {
                        text = "\u{1f451}",
                        fontSize = 40,
                    },
                    UI.Label {
                        text = string.format(
                            "\u{7b2c} %d \u{7ae0} \u{901a}\u{5173}\u{ff01}",
                            chapter),
                        fontSize = 22,
                        color = { 255, 220, 100, 255 },
                        fontWeight = "bold",
                    },
                    UI.Label {
                        text = string.format(
                            "\u{5373}\u{5c06}\u{8fdb}\u{5165}: %s",
                            nextChapterName),
                        fontSize = 14,
                        color = COLORS.textSecond,
                    },
                    UI.Panel {
                        width = "100%",
                        height = 40,
                        marginTop = 8,
                        backgroundColor = { 60, 130, 200, 255 },
                        borderRadius = 10,
                        justifyContent = "center",
                        alignItems = "center",
                        cursor = "pointer",
                        onClick = function()
                            if overlay then overlay:Destroy() end
                            if onContinue then onContinue() end
                        end,
                        children = {
                            UI.Label {
                                text = "\u{7ee7}\u{7eed}\u{524d}\u{8fdb}",
                                fontSize = 15,
                                color = { 255, 255, 255, 255 },
                                fontWeight = "bold",
                            },
                        },
                    },
                },
            },
        },
    }
    root_:AddChild(overlay)
end

return RogueScreen
