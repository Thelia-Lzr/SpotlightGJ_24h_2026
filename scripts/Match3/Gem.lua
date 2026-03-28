-- ============================================================================
-- Match3/Gem.lua - 宝石实例定义
-- 每颗宝石的数据对象，包含类型、特殊标记、棋盘位置
-- ============================================================================

local GemTypes = require("Data.GemTypes")

local Gem = {}
Gem.__index = Gem

local nextId_ = 0

--- 创建一颗宝石
---@param gemType string GemTypes 中的类型常量
---@param row number 行索引 (1-based)
---@param col number 列索引 (1-based)
---@return table
function Gem.new(gemType, row, col)
    nextId_ = nextId_ + 1
    local self = setmetatable({}, Gem)
    self.id = nextId_
    self.type = gemType
    self.special = GemTypes.SPECIAL_NONE
    self.row = row
    self.col = col
    self.markedForRemoval = false
    self.clearMethod = nil  -- 消除方式，结算时使用
    return self
end

--- 重置 ID 计数器（用于测试）
function Gem.resetIdCounter()
    nextId_ = 0
end

return Gem
