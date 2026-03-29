-- ============================================================================
-- UI/ShopScreen.lua - 肉鸽商店界面
-- 旅行商人：售卖属性提升、随机纪念品、遗忘之水
-- ============================================================================

local UI          = require("urhox-libs/UI")
local MementoData = require("Rogue.MementoData")

local ShopScreen = {}

---@type table|nil
local root_ = nil
---@type table|nil
local itemsContainer_ = nil
---@type table|nil
local coinLabel_ = nil
---@type table|nil
local messageLabel_ = nil

-- 回调
local onBuy_   = nil  -- function(itemIndex)
local onLeave_ = nil  -- function()

-- 消息定时清除
local messageTimer_ = 0

-- ============================================================================
-- 颜色常量
-- ============================================================================

local COLORS = {
    bg           = { 20, 18, 15, 255 },
    panelBg      = { 30, 28, 25, 240 },
    topBar       = { 0, 0, 0, 140 },
    cardBg       = { 38, 36, 32, 240 },
    cardBorder   = { 80, 70, 50, 200 },
    cardSold     = { 50, 50, 50, 180 },
    textPrimary  = { 240, 230, 210, 255 },
    textSecond   = { 180, 170, 150, 255 },
    textMuted    = { 120, 110, 100, 255 },
    coinGold     = { 255, 200, 60, 255 },
    buyBtn       = { 180, 140, 40, 255 },
    buyBtnText   = { 30, 25, 10, 255 },
    disabledBtn  = { 60, 55, 50, 200 },
    disabledText = { 100, 95, 85, 200 },
    leaveBtn     = { 70, 65, 55, 255 },
    soldTag      = { 100, 90, 70, 200 },
    msgSuccess   = { 80, 200, 100, 255 },
    msgFail      = { 220, 80, 80, 255 },
    -- 属性颜色
    statATK      = { 255, 120, 100, 255 },
    statDEF      = { 100, 160, 255, 255 },
    statMAG      = { 200, 140, 255, 255 },
    -- 商品类型标签颜色
    tagStat      = { 60, 130, 80, 200 },
    tagMemento   = { 130, 80, 160, 200 },
    tagWater     = { 60, 100, 160, 200 },
}

-- 属性显示配置
local STAT_DISPLAY = {
    ATK = { icon = "\u{2694}\u{fe0f}", name = "\u{653b}\u{51fb}\u{529b}", color = COLORS.statATK },
    DEF = { icon = "\u{1f6e1}\u{fe0f}", name = "\u{9632}\u{5fa1}\u{529b}", color = COLORS.statDEF },
    MAG = { icon = "\u{1f52e}",       name = "\u{9b54}\u{6cd5}\u{529b}", color = COLORS.statMAG },
}

-- ============================================================================
-- 创建界面
-- ============================================================================

--- 创建商店界面
---@param shopItems table[] 商品列表（由 RunManager 生成）
---@param playerCoins number 玩家金币
---@param callbacks table { onBuy, onLeave }
---@return table root UI widget
function ShopScreen.create(shopItems, playerCoins, callbacks)
    onBuy_   = callbacks.onBuy
    onLeave_ = callbacks.onLeave
    messageTimer_ = 0

    root_ = UI.Panel {
        id = "shopScreen",
        width = "100%",
        height = "100%",
        backgroundColor = COLORS.bg,
        flexDirection = "column",
        children = {
            -- 顶栏
            ShopScreen.createTopBar_(playerCoins),
            -- 商人标题区
            ShopScreen.createHeader_(),
            -- 商品列表
            UI.Panel {
                id = "shopScrollArea",
                flex = 1,
                width = "100%",
                overflow = "scroll",
                children = {
                    UI.Panel {
                        id = "itemsContainer",
                        width = "100%",
                        paddingLeft = 20,
                        paddingRight = 20,
                        paddingTop = 10,
                        paddingBottom = 20,
                        gap = 12,
                        alignItems = "center",
                    },
                },
            },
            -- 底栏：消息 + 离开按钮
            ShopScreen.createBottomBar_(),
        },
    }

    -- 缓存引用
    itemsContainer_ = root_:FindById("itemsContainer")
    coinLabel_      = root_:FindById("shopCoinLabel")
    messageLabel_   = root_:FindById("shopMessage")

    -- 填充商品
    ShopScreen.refreshItems_(shopItems, playerCoins)

    return root_
end

--- 销毁
function ShopScreen.destroy()
    root_ = nil
    itemsContainer_ = nil
    coinLabel_ = nil
    messageLabel_ = nil
    onBuy_ = nil
    onLeave_ = nil
    messageTimer_ = 0
end

-- ============================================================================
-- 顶栏
-- ============================================================================

---@param coins number
---@return table
function ShopScreen.createTopBar_(coins)
    return UI.Panel {
        width = "100%",
        height = 44,
        flexShrink = 0,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "space-between",
        paddingLeft = 20,
        paddingRight = 20,
        backgroundColor = COLORS.topBar,
        children = {
            UI.Label {
                text = "\u{1f6d2} \u{65c5}\u{884c}\u{5546}\u{4eba}",
                fontSize = 16,
                color = COLORS.coinGold,
                fontWeight = "bold",
            },
            -- 金币显示
            UI.Panel {
                flexDirection = "row",
                alignItems = "center",
                gap = 6,
                children = {
                    UI.Label {
                        text = "\u{1f4b0}",
                        fontSize = 14,
                    },
                    UI.Label {
                        id = "shopCoinLabel",
                        text = tostring(coins),
                        fontSize = 16,
                        color = COLORS.coinGold,
                        fontWeight = "bold",
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 商人标题区
-- ============================================================================

---@return table
function ShopScreen.createHeader_()
    return UI.Panel {
        width = "100%",
        flexShrink = 0,
        alignItems = "center",
        paddingTop = 16,
        paddingBottom = 8,
        children = {
            UI.Label {
                text = "\u{201c}\u{6765}\u{770b}\u{770b}\u{6211}\u{7684}\u{597d}\u{8d27}\u{5427}\u{ff01}\u{201d}",
                fontSize = 13,
                color = COLORS.textSecond,
                fontStyle = "italic",
            },
        },
    }
end

-- ============================================================================
-- 商品卡片
-- ============================================================================

--- 创建单个商品卡片
---@param item table 商品数据
---@param index number 商品索引
---@param playerCoins number 玩家金币
---@return table widget
function ShopScreen.createItemCard_(item, index, playerCoins)
    local sold = item.sold == true
    local canAfford = playerCoins >= item.price
    local disabled = sold or not canAfford

    -- 根据商品类型确定标签颜色和文字
    local tagColor, tagText
    if item.shopType == "stat" then
        tagColor = COLORS.tagStat
        tagText = "\u{5c5e}\u{6027}\u{63d0}\u{5347}"  -- 属性提升
    elseif item.shopType == "memento" then
        tagColor = COLORS.tagMemento
        tagText = "\u{7eaa}\u{5ff5}\u{54c1}"           -- 纪念品
    elseif item.shopType == "water" then
        tagColor = COLORS.tagWater
        tagText = "\u{6d88}\u{8017}\u{54c1}"           -- 消耗品
    else
        tagColor = COLORS.cardBorder
        tagText = "\u{5546}\u{54c1}"
    end

    -- 构建描述行
    local descText = item.desc or ""
    local descColor = COLORS.textSecond

    -- 属性提升用对应颜色
    if item.shopType == "stat" and item.statType then
        local sd = STAT_DISPLAY[item.statType]
        if sd then
            descColor = sd.color
        end
    end

    -- 纪念品显示品质
    local rarityWidget = nil
    if item.shopType == "memento" and item.rarity then
        local rc = MementoData.RARITY_COLORS[item.rarity] or { 180, 180, 180, 255 }
        local rn = MementoData.RARITY_NAMES[item.rarity] or ""
        rarityWidget = UI.Label {
            text = rn,
            fontSize = 10,
            color = rc,
            fontWeight = "bold",
        }
    end

    -- 按钮文字
    local btnText, btnBg, btnTextColor
    if sold then
        btnText = "\u{5df2}\u{552e}\u{51fa}"    -- 已售出
        btnBg = COLORS.disabledBtn
        btnTextColor = COLORS.disabledText
    elseif not canAfford then
        btnText = "\u{91d1}\u{5e01}\u{4e0d}\u{8db3}"  -- 金币不足
        btnBg = COLORS.disabledBtn
        btnTextColor = COLORS.disabledText
    else
        btnText = string.format("\u{8d2d}\u{4e70} %d", item.price)
        btnBg = COLORS.buyBtn
        btnTextColor = COLORS.buyBtnText
    end

    return UI.Panel {
        id = "shopItem_" .. index,
        width = "100%",
        maxWidth = 400,
        flexDirection = "row",
        backgroundColor = sold and COLORS.cardSold or COLORS.cardBg,
        borderRadius = 10,
        borderWidth = 1,
        borderColor = sold and COLORS.soldTag or COLORS.cardBorder,
        overflow = "hidden",
        opacity = sold and 0.6 or 1.0,
        children = {
            -- 左侧：图标区
            UI.Panel {
                width = 60,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = { 25, 23, 20, 200 },
                children = {
                    UI.Label {
                        text = item.icon or "\u{1f4e6}",
                        fontSize = 26,
                    },
                },
            },
            -- 中间：信息区
            UI.Panel {
                flex = 1,
                paddingTop = 10,
                paddingBottom = 10,
                paddingLeft = 12,
                paddingRight = 8,
                gap = 3,
                children = {
                    -- 类型标签 + 名称行
                    UI.Panel {
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 8,
                        children = {
                            -- 标签
                            UI.Panel {
                                paddingLeft = 6,
                                paddingRight = 6,
                                paddingTop = 2,
                                paddingBottom = 2,
                                backgroundColor = tagColor,
                                borderRadius = 4,
                                children = {
                                    UI.Label {
                                        text = tagText,
                                        fontSize = 9,
                                        color = { 255, 255, 255, 220 },
                                    },
                                },
                            },
                            -- 名称
                            UI.Label {
                                text = item.name or "???",
                                fontSize = 14,
                                color = sold and COLORS.textMuted or COLORS.textPrimary,
                                fontWeight = "bold",
                            },
                            -- 品质（纪念品）
                            rarityWidget,
                        },
                    },
                    -- 描述
                    UI.Label {
                        text = descText,
                        fontSize = 11,
                        color = sold and COLORS.textMuted or descColor,
                    },
                },
            },
            -- 右侧：购买按钮
            UI.Panel {
                width = 80,
                justifyContent = "center",
                alignItems = "center",
                paddingRight = 10,
                children = {
                    UI.Panel {
                        width = 70,
                        height = 32,
                        backgroundColor = btnBg,
                        borderRadius = 6,
                        justifyContent = "center",
                        alignItems = "center",
                        cursor = disabled and "default" or "pointer",
                        onClick = function()
                            if disabled then return end
                            if onBuy_ then onBuy_(index) end
                        end,
                        children = {
                            UI.Label {
                                text = btnText,
                                fontSize = 11,
                                color = btnTextColor,
                                fontWeight = disabled and "normal" or "bold",
                                textAlign = "center",
                            },
                        },
                    },
                },
            },
        },
    }
end

--- 刷新商品列表
---@param items table[]
---@param coins number
function ShopScreen.refreshItems_(items, coins)
    if not itemsContainer_ then return end
    itemsContainer_:ClearChildren()

    for i, item in ipairs(items) do
        local card = ShopScreen.createItemCard_(item, i, coins)
        itemsContainer_:AddChild(card)
    end
end

-- ============================================================================
-- 底栏
-- ============================================================================

---@return table
function ShopScreen.createBottomBar_()
    return UI.Panel {
        width = "100%",
        height = 56,
        flexShrink = 0,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "space-between",
        paddingLeft = 24,
        paddingRight = 24,
        backgroundColor = COLORS.topBar,
        children = {
            -- 消息区域
            UI.Label {
                id = "shopMessage",
                text = "",
                fontSize = 12,
                color = COLORS.msgSuccess,
            },
            -- 离开按钮
            UI.Panel {
                paddingLeft = 16,
                paddingRight = 16,
                paddingTop = 8,
                paddingBottom = 8,
                backgroundColor = COLORS.leaveBtn,
                borderRadius = 8,
                cursor = "pointer",
                onClick = function()
                    if onLeave_ then onLeave_() end
                end,
                children = {
                    UI.Label {
                        text = "\u{79bb}\u{5f00}\u{5546}\u{5e97}",  -- 离开商店
                        fontSize = 13,
                        color = COLORS.textPrimary,
                        fontWeight = "bold",
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 外部刷新
-- ============================================================================

--- 刷新整个商店界面（购买后调用）
---@param shopItems table[]
---@param playerCoins number
function ShopScreen.refresh(shopItems, playerCoins)
    if not root_ then return end

    -- 更新金币
    if coinLabel_ then
        coinLabel_:SetStyle({ text = tostring(playerCoins) })
    end

    -- 刷新商品列表
    ShopScreen.refreshItems_(shopItems, playerCoins)
end

--- 显示消息（购买成功/失败提示）
---@param text string
---@param isSuccess boolean
function ShopScreen.showMessage(text, isSuccess)
    if not messageLabel_ then return end
    messageLabel_:SetStyle({
        text = text,
        color = isSuccess and COLORS.msgSuccess or COLORS.msgFail,
    })
    messageTimer_ = 2.0  -- 2 秒后清除
end

--- 每帧更新（用于清除消息）
---@param dt number
function ShopScreen.tick(dt)
    if messageTimer_ > 0 then
        messageTimer_ = messageTimer_ - dt
        if messageTimer_ <= 0 then
            messageTimer_ = 0
            if messageLabel_ then
                messageLabel_:SetStyle({ text = "" })
            end
        end
    end
end

return ShopScreen
