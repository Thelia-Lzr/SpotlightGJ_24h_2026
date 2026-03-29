-- ============================================================================
-- UI/BoardView.lua - 棋盘 UI 组件
-- 使用 UI.Panel + backgroundImage 显示宝石
-- 绝对定位每个宝石 widget，支持选中高亮
-- 监听 EventBus 事件驱动 UI 更新
-- ============================================================================

local UI            = require("urhox-libs/UI")
local Config        = require("Core.Config")
local EventBus      = require("Core.EventBus")
local GemTypes      = require("Data.GemTypes")
local PlatformUtils = require("urhox-libs.Platform.PlatformUtils")

local BoardView = {}

---@type table|nil
local boardPanel_ = nil
---@type table<number, table>  -- gemId → widget
local gemWidgets_ = {}
---@type table|nil
local selectionHighlight_ = nil
---@type table|nil
local board_ = nil
---@type table|nil
local imageMap_ = nil
---@type table|nil
local boardInput_ = nil
---@type table|nil
local particleLayer_ = nil
---@type table<number, table>  -- gemId → overlay widget
local overlayWidgets_ = {}

-- 宝石悬停 tooltip 状态
---@type number|nil  悬停中的 gemId
local hoverGemId_ = nil
---@type number 悬停计时器
local hoverTimer_ = 0
---@type boolean tooltip 是否可见
local hoverTipVisible_ = false
---@type table|nil tooltip widget
local hoverTipWidget_ = nil
---@type table|nil tooltip label
local hoverTipLabel_ = nil

local HOVER_DELAY = 1.0  -- 1 秒后显示

-- 拖拽视觉反馈状态
---@type number|nil 正在拖拽的 gemId
local dragGemId_ = nil

-- 宝石类型中文名称映射
local GEM_TYPE_NAMES = {
    [GemTypes.ATTACK]       = "攻击",
    [GemTypes.DEFENSE]      = "防御",
    [GemTypes.CRITICAL]     = "调整",
    [GemTypes.ENEMY_TOKEN]  = "反制",
    [GemTypes.PLAYER_TOKEN] = "充能",
}

-- 宝石类型对应颜色
local GEM_TYPE_COLORS = {
    [GemTypes.ATTACK]       = { 255, 100, 80, 255 },
    [GemTypes.DEFENSE]      = { 80, 160, 255, 255 },
    [GemTypes.CRITICAL]     = { 0, 200, 180, 255 },
    [GemTypes.ENEMY_TOKEN]  = { 200, 80, 200, 255 },
    [GemTypes.PLAYER_TOKEN] = { 255, 200, 50, 255 },
}

local CELL_SIZE    = Config.UI.GEM_SIZE
local CELL_GAP     = Config.UI.GEM_GAP
local CELL_TOTAL   = CELL_SIZE + CELL_GAP
local BOARD_PAD    = Config.UI.BOARD_PADDING
local GEM_INSET    = Config.UI.GEM_INSET       -- 宝石图像每边内缩
local GEM_DISPLAY  = CELL_SIZE - GEM_INSET * 2  -- 宝石实际显示尺寸

--- 创建棋盘视图
---@param board table Board 实例
---@param imageMap table 宝石类型 → 图片路径
---@param boardInput table BoardInput 实例
---@return table boardWidget
function BoardView.create(board, imageMap, boardInput)
    board_ = board
    imageMap_ = imageMap
    boardInput_ = boardInput
    gemWidgets_ = {}

    local boardW = board.cols * CELL_TOTAL - CELL_GAP + BOARD_PAD * 2
    local boardH = board.rows * CELL_TOTAL - CELL_GAP + BOARD_PAD * 2

    -- 手机端棋盘自动适配：缩放至屏幕高度，保证逻辑高度 >= 360px
    local mobileScale = nil
    if PlatformUtils.IsMobilePlatform() then
        local screenH = graphics:GetHeight() / graphics:GetDPR()
        local screenW = graphics:GetWidth() / graphics:GetDPR()
        -- 按屏幕高度缩放（flexbox 居中会自动产生上下等距 padding）
        local scaleH = screenH / boardH
        -- 确保不超出中栏宽度（64%）
        local scaleW = (screenW * 0.64) / boardW
        local s = math.min(scaleH, scaleW)
        -- 保证棋盘逻辑高度不低于 360px
        s = math.max(s, 360 / boardH)
        if math.abs(s - 1.0) > 0.01 then
            mobileScale = s
        end
    end

    -- 棋盘底板
    boardPanel_ = UI.Panel {
        id = "boardView",
        width = boardW,
        height = boardH,
        backgroundImage = "image/boards/board_stone_7x7.png",
        backgroundSize = "cover",
        borderRadius = 8,
        overflow = "hidden",
        scale = mobileScale,
    }

    -- 粒子覆盖层（在宝石之上，棋盘内部坐标系）
    particleLayer_ = UI.Panel {
        id = "particleLayer",
        position = "absolute",
        top = 0, left = 0,
        width = boardW,
        height = boardH,
        pointerEvents = "none",
    }
    boardPanel_:AddChild(particleLayer_)

    -- 选中高亮
    selectionHighlight_ = UI.Panel {
        id = "selHighlight",
        position = "absolute",
        width = GEM_DISPLAY + 4,
        height = GEM_DISPLAY + 4,
        borderWidth = 2,
        borderColor = { 255, 255, 100, 220 },
        borderRadius = 6,
        backgroundColor = { 255, 255, 100, 30 },
        pointerEvents = "none",
        visible = false,
    }
    boardPanel_:AddChild(selectionHighlight_)

    -- 创建宝石 widget
    for r = 1, board.rows do
        for c = 1, board.cols do
            local gem = board:getGem(r, c)
            if gem then
                local w = BoardView.createGemWidget_(gem)
                boardPanel_:AddChild(w)
            end
        end
    end

    -- 宝石类型悬停 tooltip（绝对定位，初始隐藏）
    hoverTipLabel_ = UI.Label {
        text = "",
        fontSize = 10,
        fontWeight = "bold",
        color = { 255, 255, 255, 255 },
    }
    hoverTipWidget_ = UI.Panel {
        id = "gemTypeTip",
        position = "absolute",
        left = 0,
        top = 0,
        paddingLeft = 6, paddingRight = 6,
        paddingTop = 3, paddingBottom = 3,
        backgroundColor = { 0, 0, 0, 180 },
        borderRadius = 4,
        borderWidth = 1,
        borderColor = { 255, 255, 255, 80 },
        pointerEvents = "none",
        visible = false,
        children = { hoverTipLabel_ },
    }
    boardPanel_:AddChild(hoverTipWidget_)

    -- 棋盘面板全局指针事件（处理拖拽移出宝石区域的情况）
    boardPanel_:OnEvent("pointermove", function(event, widget)
        if boardInput_ and board_ and dragGemId_ then
            local w = gemWidgets_[dragGemId_]
            if w and not boardInput_.dragResolved then
                local dx, dy = boardInput_:onDragMove(event.x, event.y, board_)
                w:SetStyle({ translateX = dx, translateY = dy })
            end
        end
    end)
    boardPanel_:OnEvent("pointerup", function(event, widget)
        if boardInput_ and dragGemId_ then
            local w = gemWidgets_[dragGemId_]
            if w and not boardInput_.dragResolved then
                w:SetStyle({ translateX = 0, translateY = 0 })
                boardInput_:cancelDrag()
            else
                boardInput_:onDragEnd()
            end
            dragGemId_ = nil
        end
    end)

    -- 监听事件
    EventBus.on("gem_selected", BoardView.onGemSelected_)
    EventBus.on("gem_deselected", BoardView.onGemDeselected_)
    EventBus.on("specials_synthesized", BoardView.onSpecialsSynthesized_)
    EventBus.on("fallback_gem_created", BoardView.onFallbackGemCreated_)
    EventBus.on("drag_ended", BoardView.onDragEnded_)

    return boardPanel_
end

--- 获取粒子覆盖层（供 BoardAnimator 使用）
---@return table|nil
function BoardView.getParticleLayer()
    return particleLayer_
end

--- 获取棋盘面板在屏幕空间的绝对偏移量
--- 用于将棋盘局部坐标转换为全屏坐标
---@return number offsetX, number offsetY
function BoardView.getBoardAbsoluteOffset()
    if boardPanel_ and boardPanel_.GetAbsolutePosition then
        return boardPanel_:GetAbsolutePosition()
    end
    return 0, 0
end

--- 获取宝石 widget（供动画使用）
---@param gemId number
---@return table|nil
function BoardView.getGemWidget(gemId)
    return gemWidgets_[gemId]
end

--- 获取宝石显示位置（格子左上角 + inset 偏移，使宝石居中于格子）
---@param row number
---@param col number
---@return number x, number y
function BoardView.getCellPosition(row, col)
    local x = BOARD_PAD + (col - 1) * CELL_TOTAL + GEM_INSET
    local y = BOARD_PAD + (row - 1) * CELL_TOTAL + GEM_INSET
    return x, y
end

--- 移除宝石 widget
---@param gemId number
function BoardView.removeGemWidget(gemId)
    -- 清理 hover 状态
    if hoverGemId_ == gemId then
        hoverGemId_ = nil
        hoverTimer_ = 0
        hoverTipVisible_ = false
        if hoverTipWidget_ then hoverTipWidget_:SetVisible(false) end
    end
    overlayWidgets_[gemId] = nil
    local w = gemWidgets_[gemId]
    if w then
        w:Destroy()
        gemWidgets_[gemId] = nil
    end
end

--- 移动宝石 widget 到新位置（无动画，直接跳）
---@param gemId number
---@param row number
---@param col number
function BoardView.moveGemWidget(gemId, row, col)
    local w = gemWidgets_[gemId]
    if w then
        local x, y = BoardView.getCellPosition(row, col)
        w._left = x
        w._top = y
        w:SetStyle({ left = x, top = y })
    end
end

--- 创建新宝石的 widget 并添加到棋盘
---@param gem table Gem 实例
---@return table widget
function BoardView.addGemWidget(gem)
    local w = BoardView.createGemWidget_(gem)
    if boardPanel_ then
        boardPanel_:AddChild(w)
    end
    return w
end

--- 销毁
function BoardView.destroy()
    EventBus.off("gem_selected", BoardView.onGemSelected_)
    EventBus.off("gem_deselected", BoardView.onGemDeselected_)
    EventBus.off("specials_synthesized", BoardView.onSpecialsSynthesized_)
    EventBus.off("fallback_gem_created", BoardView.onFallbackGemCreated_)
    EventBus.off("drag_ended", BoardView.onDragEnded_)
    gemWidgets_ = {}
    overlayWidgets_ = {}
    boardPanel_ = nil
    selectionHighlight_ = nil
    particleLayer_ = nil
    board_ = nil
    imageMap_ = nil
    boardInput_ = nil
    hoverGemId_ = nil
    hoverTimer_ = 0
    hoverTipVisible_ = false
    hoverTipWidget_ = nil
    hoverTipLabel_ = nil
    dragGemId_ = nil
end

-- ============================================================================
-- 内部方法
-- ============================================================================

--- 创建单个宝石 widget
function BoardView.createGemWidget_(gem)
    local x, y = BoardView.getCellPosition(gem.row, gem.col)
    local img = imageMap_[gem.type] or ""

    local gemId = gem.id
    local gemType = gem.type
    local w = UI.Panel {
        id = "gem_" .. gemId,
        position = "absolute",
        left = x,
        top = y,
        width = GEM_DISPLAY,
        height = GEM_DISPLAY,
        backgroundImage = img,
        backgroundSize = "contain",
        borderRadius = 4,
        pointerEvents = "auto",
        -- 拖拽交互：按下开始拖拽
        onPointerDown = function(event, self)
            if boardInput_ and board_ then
                dragGemId_ = gemId
                boardInput_:onDragStart(gem.row, gem.col, event.x, event.y, board_)
            end
        end,
        -- 拖拽移动：跟随手指偏移 + 判定方向
        onPointerMove = function(event, self)
            if boardInput_ and board_ and dragGemId_ == gemId then
                local dx, dy = boardInput_:onDragMove(event.x, event.y, board_)
                -- 视觉反馈：宝石跟随手指偏移
                if not boardInput_.dragResolved then
                    self:SetStyle({ translateX = dx, translateY = dy })
                end
            end
        end,
        -- 拖拽结束：松开手指
        onPointerUp = function(event, self)
            if boardInput_ and dragGemId_ == gemId then
                -- 未触发交换时视为点击：走点击选中逻辑
                if not boardInput_.dragResolved then
                    self:SetStyle({ translateX = 0, translateY = 0 })
                    boardInput_:cancelDrag()
                    boardInput_:onCellClicked(gem.row, gem.col, board_)
                else
                    boardInput_:onDragEnd()
                end
                dragGemId_ = nil
            end
        end,
        onPointerEnter = function(event, self)
            hoverGemId_ = gemId
            hoverTimer_ = 0
            hoverTipVisible_ = false
            if hoverTipWidget_ then hoverTipWidget_:SetVisible(false) end
        end,
        onPointerLeave = function(event, self)
            if hoverGemId_ == gemId then
                hoverGemId_ = nil
                hoverTimer_ = 0
                hoverTipVisible_ = false
                if hoverTipWidget_ then hoverTipWidget_:SetVisible(false) end
            end
            -- 拖拽移出时通过全局 pointerMove 继续（pointerUp 仍能收到）
        end,
    }

    w._gemType = gemType  -- 存储类型供 hover tooltip 使用
    w._left = x
    w._top = y
    gemWidgets_[gem.id] = w

    -- 如果是特殊宝石，自动添加覆盖层
    if gem.special and gem.special ~= GemTypes.SPECIAL_NONE then
        BoardView.addSpecialOverlay(gem.id, gem.special, w)
    end

    return w
end

--- 为宝石添加特殊覆盖层（叠加在基础贴图上，呼吸闪烁）
---@param gemId number
---@param specialType string GemTypes.SPECIAL_*
---@param parentWidget? table 可选，直接传入父 widget 跳过查找
function BoardView.addSpecialOverlay(gemId, specialType, parentWidget)
    local w = parentWidget or gemWidgets_[gemId]
    if not w then return end

    local overlayImg = GemTypes.SPECIAL_OVERLAYS[specialType]
    if not overlayImg then return end

    -- 移除已有覆盖层
    if overlayWidgets_[gemId] then
        overlayWidgets_[gemId]:Destroy()
        overlayWidgets_[gemId] = nil
    end

    local overlay = UI.Panel {
        id = "overlay_" .. gemId,
        position = "absolute",
        left = 0,
        top = 0,
        width = GEM_DISPLAY,
        height = GEM_DISPLAY,
        backgroundImage = overlayImg,
        backgroundSize = "contain",
        pointerEvents = "none",
        opacity = 0.3,
    }
    w:AddChild(overlay)
    overlayWidgets_[gemId] = overlay

    -- 启动呼吸动画
    BoardView.startBreathingAnim_(overlay)
end

--- 启动覆盖层呼吸动画（多周期循环模拟）
---@param overlay table UI widget
function BoardView.startBreathingAnim_(overlay)
    -- 构建 10 个呼吸周期的关键帧（总时长 15 秒）
    local kf = {}
    local cycles = 10
    for i = 0, cycles * 2 do
        local t = i / (cycles * 2)
        if i % 2 == 0 then
            kf[t] = { opacity = 0.3 }
        else
            kf[t] = { opacity = 0.85 }
        end
    end
    overlay:Animate({
        keyframes = kf,
        duration = Config.ANIM.SPECIAL_BREATHING * cycles,
        easing = "linear",
    })
end

--- 拖拽结束后重置宝石视觉偏移
function BoardView.onDragEnded_()
    if dragGemId_ then
        local w = gemWidgets_[dragGemId_]
        if w then
            w:SetStyle({ translateX = 0, translateY = 0 })
        end
        dragGemId_ = nil
    end
end

--- 选中高亮
function BoardView.onGemSelected_(data)
    if selectionHighlight_ then
        local x, y = BoardView.getCellPosition(data.row, data.col)
        selectionHighlight_:SetStyle({
            left = x - 2,
            top = y - 2,
        })
        selectionHighlight_:SetVisible(true)
    end
end

function BoardView.onGemDeselected_()
    if selectionHighlight_ then
        selectionHighlight_:SetVisible(false)
    end
end

--- 合成完成后为宝石添加特殊覆盖层
---@param data table { gems }
function BoardView.onSpecialsSynthesized_(data)
    if not data or not data.gems then return end
    for _, gem in ipairs(data.gems) do
        if gem.special and gem.special ~= GemTypes.SPECIAL_NONE then
            BoardView.addSpecialOverlay(gem.id, gem.special)
        end
    end
end

--- 回退注入宝石时创建 widget（极少数边界情况）
---@param data table { gem }
function BoardView.onFallbackGemCreated_(data)
    if not data or not data.gem then return end
    local gem = data.gem
    -- 创建 widget 并添加到棋盘面板
    BoardView.addGemWidget(gem)
end

--- 每帧更新 — 宝石悬停 tooltip 计时
---@param dt number
function BoardView.tick(dt)
    if not hoverGemId_ then return end

    local w = gemWidgets_[hoverGemId_]
    if not w then
        hoverGemId_ = nil
        hoverTipVisible_ = false
        if hoverTipWidget_ then hoverTipWidget_:SetVisible(false) end
        return
    end

    if hoverTipVisible_ then return end  -- 已经显示，不再更新

    hoverTimer_ = hoverTimer_ + dt
    if hoverTimer_ >= HOVER_DELAY then
        hoverTipVisible_ = true

        -- 设置 tooltip 内容和颜色
        local gemType = w._gemType
        local typeName = GEM_TYPE_NAMES[gemType] or "未知"
        local typeColor = GEM_TYPE_COLORS[gemType] or { 200, 200, 200, 255 }

        if hoverTipLabel_ then
            hoverTipLabel_:SetStyle({ text = typeName, color = typeColor })
        end

        -- 定位到宝石上方（读取宝石 widget 缓存的 left/top）
        if hoverTipWidget_ then
            local gx = w._left or 0
            local gy = w._top or 0
            -- tooltip 居中对齐在宝石上方
            hoverTipWidget_:SetStyle({
                left = gx + GEM_DISPLAY / 2 - 14,
                top = gy - 18,
            })
            hoverTipWidget_:SetVisible(true)
        end
    end
end

return BoardView
