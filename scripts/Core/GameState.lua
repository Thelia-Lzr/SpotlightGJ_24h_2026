-- ============================================================================
-- Core/GameState.lua - 全局游戏状态
-- 管理当前角色、章节进度、金币、纪念品等全局数据
-- P1 阶段：基础结构，支撑战斗系统调用
-- ============================================================================

local GameState = {}

-- 当前选择的自机角色 ID
GameState.characterId = "Thelia"

-- 章节进度
GameState.chapter     = 1
GameState.floor       = 1
GameState.totalFloors = 12

-- 经济
GameState.coins = 0

-- 纪念品栏（P4 实现）
GameState.relics = {}
GameState.maxRelicSlots = 3

-- 统计数据（每局 Run）
GameState.runStats = {
    totalDamage  = 0,
    maxCombo     = 0,
    totalClears  = 0,
    turnsPlayed  = 0,
    battlesWon   = 0,
}

--- 重置 Run 统计
function GameState.resetRunStats()
    GameState.runStats = {
        totalDamage  = 0,
        maxCombo     = 0,
        totalClears  = 0,
        turnsPlayed  = 0,
        battlesWon   = 0,
    }
end

--- 重置为新游戏状态
function GameState.resetForNewRun()
    GameState.chapter     = 1
    GameState.floor       = 1
    GameState.coins       = 0
    GameState.relics      = {}
    GameState.resetRunStats()
    print("[GameState] New run started, character: " .. GameState.characterId)
end

--- 推进到下一层
---@return boolean true=还有下一层, false=章节结束
function GameState.advanceFloor()
    GameState.floor = GameState.floor + 1
    if GameState.floor > GameState.totalFloors then
        return false
    end
    return true
end

--- 推进到下一章节
---@param totalFloors number|nil 新章节的总层数
function GameState.advanceChapter(totalFloors)
    GameState.chapter = GameState.chapter + 1
    GameState.floor = 1
    GameState.totalFloors = totalFloors or 12
end

--- 增加金币
---@param amount number
function GameState.addCoins(amount)
    GameState.coins = GameState.coins + amount
end

--- 消费金币
---@param amount number
---@return boolean 是否足够
function GameState.spendCoins(amount)
    if GameState.coins >= amount then
        GameState.coins = GameState.coins - amount
        return true
    end
    return false
end

return GameState
