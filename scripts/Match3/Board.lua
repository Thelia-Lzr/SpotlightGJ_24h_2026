-- ============================================================================
-- Match3/Board.lua - 棋盘数据模型
-- 7×7 grid 生成（无初始匹配）、填充、交换、查询
-- 消除后通过 EventBus 发射事件
-- ============================================================================

local Config   = require("Core.Config")
local EventBus = require("Core.EventBus")
local GemTypes = require("Data.GemTypes")
local Gem      = require("Match3.Gem")

local Board = {}
Board.__index = Board

--- 创建棋盘
---@param rows? number 行数（默认 Config.BOARD_ROWS）
---@param cols? number 列数（默认 Config.BOARD_COLS）
---@return table
function Board.new(rows, cols)
    local self = setmetatable({}, Board)
    self.rows = rows or Config.BOARD_ROWS
    self.cols = cols or Config.BOARD_COLS
    self.grid = {}  -- grid[row][col] = Gem or nil
    return self
end

--- 初始化棋盘，随机填充且无初始匹配
function Board:init()
    self.grid = {}
    for r = 1, self.rows do
        self.grid[r] = {}
        for c = 1, self.cols do
            self.grid[r][c] = self:createNonMatchingGem_(r, c)
        end
    end
    print("[Board] Initialized " .. self.rows .. "x" .. self.cols .. " board")
end

--- 获取指定位置的宝石
---@param row number
---@param col number
---@return table|nil
function Board:getGem(row, col)
    if row < 1 or row > self.rows or col < 1 or col > self.cols then
        return nil
    end
    return self.grid[row][col]
end

--- 设置指定位置的宝石
---@param row number
---@param col number
---@param gem table|nil
function Board:setGem(row, col, gem)
    if row < 1 or row > self.rows or col < 1 or col > self.cols then
        return
    end
    self.grid[row][col] = gem
    if gem then
        gem.row = row
        gem.col = col
    end
end

--- 交换两颗宝石的位置（仅数据层）
---@param r1 number
---@param c1 number
---@param r2 number
---@param c2 number
function Board:swap(r1, c1, r2, c2)
    local gem1 = self.grid[r1][c1]
    local gem2 = self.grid[r2][c2]
    self.grid[r1][c1] = gem2
    self.grid[r2][c2] = gem1
    if gem1 then gem1.row = r2; gem1.col = c2 end
    if gem2 then gem2.row = r1; gem2.col = c1 end
end

--- 判断两个位置是否相邻
---@param r1 number
---@param c1 number
---@param r2 number
---@param c2 number
---@return boolean
function Board:isAdjacent(r1, c1, r2, c2)
    local dr = math.abs(r1 - r2)
    local dc = math.abs(c1 - c2)
    return (dr + dc) == 1
end

--- 移除被标记的宝石，返回被移除的宝石列表
---@return table[] removedGems
function Board:removeMarked()
    local removed = {}
    for r = 1, self.rows do
        for c = 1, self.cols do
            local gem = self.grid[r][c]
            if gem and gem.markedForRemoval then
                removed[#removed + 1] = {
                    row = r, col = c,
                    type = gem.type,
                    special = gem.special,
                    clearMethod = gem.clearMethod,
                    id = gem.id,
                }
                -- 彻底清除 gem 对象上的附魔状态，防止被移除后的引用泄漏导致误判
                gem.special = GemTypes.SPECIAL_NONE
                gem.pendingSpecial = nil
                gem.pendingStripeDirection = nil
                gem.stripeDirection = nil
                self.grid[r][c] = nil
            end
        end
    end
    return removed
end

--- 下落：将空位上方的宝石下移，返回下落信息列表
---@return table[] drops { fromRow, fromCol, toRow, toCol, gem }
function Board:applyGravity()
    local drops = {}
    for c = 1, self.cols do
        local writeRow = self.rows  -- 从底部开始写入
        for r = self.rows, 1, -1 do
            local gem = self.grid[r][c]
            if gem then
                if r ~= writeRow then
                    self.grid[writeRow][c] = gem
                    self.grid[r][c] = nil
                    drops[#drops + 1] = {
                        fromRow = r,
                        fromCol = c,
                        toRow = writeRow,
                        toCol = c,
                        gem = gem,
                    }
                    gem.row = writeRow
                    gem.col = c
                end
                writeRow = writeRow - 1
            end
        end
    end
    return drops
end

--- 填充顶部空位，返回新生成的宝石信息列表
---@return table[] newGems { row, col, gem }
function Board:fillEmpty()
    local newGems = {}
    for c = 1, self.cols do
        local spawnRow = 0  -- 新宝石从顶部上方"掉入"
        for r = 1, self.rows do
            if self.grid[r][c] == nil then
                spawnRow = spawnRow - 1
                local gemType = self:randomGemType_()
                local gem = Gem.new(gemType, r, c)
                self.grid[r][c] = gem
                newGems[#newGems + 1] = {
                    row = r,
                    col = c,
                    gem = gem,
                    spawnRow = spawnRow,  -- 动画用：从哪行开始下落
                }
            end
        end
    end
    return newGems
end

--- 打印棋盘状态（调试用）
function Board:dump()
    local typeChar = {
        [GemTypes.ATTACK]       = "A",
        [GemTypes.DEFENSE]      = "D",
        [GemTypes.CRITICAL]     = "C",
        [GemTypes.ENEMY_TOKEN]  = "E",
        [GemTypes.PLAYER_TOKEN] = "P",
    }
    for r = 1, self.rows do
        local line = ""
        for c = 1, self.cols do
            local gem = self.grid[r][c]
            if gem then
                line = line .. (typeChar[gem.type] or "?") .. " "
            else
                line = line .. ". "
            end
        end
        print("[Board] " .. line)
    end
end

-- ============================================================================
-- 内部方法
-- ============================================================================

--- 在 (row, col) 生成一颗不会形成初始匹配的宝石
function Board:createNonMatchingGem_(row, col)
    local maxAttempts = 20
    for _ = 1, maxAttempts do
        local gemType = self:randomGemType_()
        local conflict = false
        -- 检查左边两颗是否同类型
        if col >= 3 then
            local g1 = self.grid[row][col - 1]
            local g2 = self.grid[row][col - 2]
            if g1 and g2 and g1.type == gemType and g2.type == gemType then
                conflict = true
            end
        end
        -- 检查上边两颗是否同类型
        if not conflict and row >= 3 then
            local g1 = self.grid[row - 1][col]
            local g2 = self.grid[row - 2][col]
            if g1 and g2 and g1.type == gemType and g2.type == gemType then
                conflict = true
            end
        end
        if not conflict then
            return Gem.new(gemType, row, col)
        end
    end
    -- fallback：直接创建
    return Gem.new(self:randomGemType_(), row, col)
end

--- 随机选取一种宝石类型
---@return string
function Board:randomGemType_()
    local types = GemTypes.ALL_TYPES
    return types[math.random(1, #types)]
end

return Board
