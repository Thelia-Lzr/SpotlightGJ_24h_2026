-- ============================================================================
-- UI/BoardView.lua - 棋盘 UI 组件
-- 使用 UI.Panel + backgroundImage 显示宝石
-- 绝对定位每个宝石 widget，支持选中高亮
-- 监听 EventBus 事件驱动 UI 更新
-- ============================================================================

local UI       = require("urhox-libs/UI")
local Config   = require("Core.Config")
local EventBus = require("Core.EventBus")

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

    -- 棋盘底板
    boardPanel_ = UI.Panel {
        id = "boardView",
        width = boardW,
        height = boardH,
        backgroundImage = "image/boards/board_stone_7x7.png",
        backgroundSize = "cover",
        borderRadius = 8,
        overflow = "hidden",
    }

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

    -- 监听事件
    EventBus.on("gem_selected", BoardView.onGemSelected_)
    EventBus.on("gem_deselected", BoardView.onGemDeselected_)

    return boardPanel_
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
    gemWidgets_ = {}
    boardPanel_ = nil
    selectionHighlight_ = nil
    board_ = nil
    imageMap_ = nil
    boardInput_ = nil
end

-- ============================================================================
-- 内部方法
-- ============================================================================

--- 创建单个宝石 widget
function BoardView.createGemWidget_(gem)
    local x, y = BoardView.getCellPosition(gem.row, gem.col)
    local img = imageMap_[gem.type] or ""

    local w = UI.Panel {
        id = "gem_" .. gem.id,
        position = "absolute",
        left = x,
        top = y,
        width = GEM_DISPLAY,
        height = GEM_DISPLAY,
        backgroundImage = img,
        backgroundSize = "contain",
        borderRadius = 4,
        pointerEvents = "auto",
        onClick = function(self)
            if boardInput_ and board_ then
                boardInput_:onCellClicked(gem.row, gem.col, board_)
            end
        end,
    }

    gemWidgets_[gem.id] = w
    return w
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

return BoardView
