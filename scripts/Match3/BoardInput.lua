-- ============================================================================
-- Match3/BoardInput.lua - 棋盘输入处理
-- 点击选中、拖拽交换、相邻交换验证、无效交换反馈
-- 通过 EventBus 发射 player_swap 事件
-- ============================================================================

local EventBus = require("Core.EventBus")
local Config   = require("Core.Config")

local BoardInput = {}
BoardInput.__index = BoardInput

-- 拖拽判定阈值（像素）：超过此距离判定为拖拽方向
local DRAG_THRESHOLD = 10

--- 创建输入处理器
---@return table
function BoardInput.new()
    local self = setmetatable({}, BoardInput)
    self.selectedRow = nil
    self.selectedCol = nil
    self.locked = false  -- P1 由 BattleManager 控制

    -- 拖拽状态
    self.dragging = false      -- 是否正在拖拽
    self.dragRow = nil         -- 拖拽起始行
    self.dragCol = nil         -- 拖拽起始列
    self.dragStartX = nil      -- 拖拽起始屏幕 X
    self.dragStartY = nil      -- 拖拽起始屏幕 Y
    self.dragResolved = false  -- 本次拖拽是否已触发交换
    return self
end

--- 锁定输入（动画播放中/敌方回合）
function BoardInput:lock()
    self.locked = true
end

--- 解锁输入
function BoardInput:unlock()
    self.locked = false
end

--- 处理玩家点击棋盘格子
---@param row number 点击的行
---@param col number 点击的列
---@param board table Board 实例
function BoardInput:onCellClicked(row, col, board)
    if self.locked then return end

    local gem = board:getGem(row, col)
    if not gem then return end

    if self.selectedRow == nil then
        -- 第一次选中
        self.selectedRow = row
        self.selectedCol = col
        EventBus.emit("gem_selected", { row = row, col = col })
    elseif self.selectedRow == row and self.selectedCol == col then
        -- 点击同一颗 → 取消选中
        self.selectedRow = nil
        self.selectedCol = nil
        EventBus.emit("gem_deselected")
    elseif board:isAdjacent(self.selectedRow, self.selectedCol, row, col) then
        -- 相邻交换
        local sr, sc = self.selectedRow, self.selectedCol
        self.selectedRow = nil
        self.selectedCol = nil
        EventBus.emit("gem_deselected")
        EventBus.emit("player_swap", {
            r1 = sr, c1 = sc,
            r2 = row, c2 = col,
        })
    else
        -- 非相邻 → 切换选中
        self.selectedRow = row
        self.selectedCol = col
        EventBus.emit("gem_selected", { row = row, col = col })
    end
end

--- 清除选中状态
function BoardInput:clearSelection()
    self.selectedRow = nil
    self.selectedCol = nil
    self:cancelDrag()
end

-- ============================================================================
-- 拖拽交换
-- ============================================================================

--- 开始拖拽（手指/鼠标按下时调用）
--- 注意：此方法不改变选中状态，避免与点击选中逻辑冲突
---@param row number 起始行
---@param col number 起始列
---@param screenX number 屏幕坐标 X
---@param screenY number 屏幕坐标 Y
---@param board table Board 实例
function BoardInput:onDragStart(row, col, screenX, screenY, board)
    if self.locked then return end

    local gem = board:getGem(row, col)
    if not gem then return end

    self.dragging = true
    self.dragRow = row
    self.dragCol = col
    self.dragStartX = screenX
    self.dragStartY = screenY
    self.dragResolved = false
end

--- 拖拽移动（手指/鼠标移动时调用）
--- 当偏移超过阈值时，判定拖拽方向并触发交换
---@param screenX number 当前屏幕坐标 X
---@param screenY number 当前屏幕坐标 Y
---@param board table Board 实例
---@return number deltaX, number deltaY 当前偏移量（供视觉反馈使用）
function BoardInput:onDragMove(screenX, screenY, board)
    if not self.dragging or self.dragResolved or self.locked then
        return 0, 0
    end

    local dx = screenX - self.dragStartX
    local dy = screenY - self.dragStartY

    -- 限制偏移量不超过一个格子大小（视觉反馈用）
    local cellTotal = Config.UI.GEM_SIZE + Config.UI.GEM_GAP
    local maxOffset = cellTotal
    dx = math.max(-maxOffset, math.min(maxOffset, dx))
    dy = math.max(-maxOffset, math.min(maxOffset, dy))

    -- 未超过阈值，仅返回偏移用于视觉反馈
    if math.abs(dx) < DRAG_THRESHOLD and math.abs(dy) < DRAG_THRESHOLD then
        return dx, dy
    end

    -- 判定拖拽方向（取主轴方向）
    local targetRow, targetCol = self.dragRow, self.dragCol
    if math.abs(dx) >= math.abs(dy) then
        -- 水平拖拽
        targetCol = self.dragCol + (dx > 0 and 1 or -1)
    else
        -- 垂直拖拽
        targetRow = self.dragRow + (dy > 0 and 1 or -1)
    end

    -- 检查目标是否在棋盘内且相邻
    if board:isAdjacent(self.dragRow, self.dragCol, targetRow, targetCol)
        and board:getGem(targetRow, targetCol) then
        -- 标记为已解决，防止重复触发
        self.dragResolved = true

        -- 拖拽交换：清除任何已有的点击选中状态
        local sr, sc = self.dragRow, self.dragCol
        if self.selectedRow then
            self.selectedRow = nil
            self.selectedCol = nil
            EventBus.emit("gem_deselected")
        end

        -- 发射交换事件
        EventBus.emit("player_swap", {
            r1 = sr, c1 = sc,
            r2 = targetRow, c2 = targetCol,
        })
    end

    return dx, dy
end

--- 拖拽结束（手指/鼠标松开时调用）
function BoardInput:onDragEnd()
    if not self.dragging then return end

    -- 如果没有触发交换，视为点击行为（保持选中状态不变）
    self.dragging = false
    self.dragRow = nil
    self.dragCol = nil
    self.dragStartX = nil
    self.dragStartY = nil
    self.dragResolved = false

    EventBus.emit("drag_ended")
end

--- 取消拖拽
function BoardInput:cancelDrag()
    self.dragging = false
    self.dragRow = nil
    self.dragCol = nil
    self.dragStartX = nil
    self.dragStartY = nil
    self.dragResolved = false
end

return BoardInput
