-- ============================================================================
-- Match3/BoardInput.lua - 棋盘输入处理
-- 点击选中、相邻交换验证、无效交换反馈
-- 通过 EventBus 发射 player_swap 事件
-- ============================================================================

local EventBus = require("Core.EventBus")

local BoardInput = {}
BoardInput.__index = BoardInput

--- 创建输入处理器
---@return table
function BoardInput.new()
    local self = setmetatable({}, BoardInput)
    self.selectedRow = nil
    self.selectedCol = nil
    self.locked = false  -- P1 由 BattleManager 控制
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
end

return BoardInput
