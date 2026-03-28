-- ============================================================================
-- Match3/SpecialGem.lua - 特殊宝石触发计算与连锁解析
-- 条纹（整行/列）、炸弹（3×3）、彩虹（同类型全消）
-- 提供 BFS 连锁解析防止无限循环
-- ============================================================================

local GemTypes = require("Data.GemTypes")

local SpecialGem = {}

--- 计算特殊宝石触发时应消除的目标格子
---@param board table Board 实例
---@param gem table 触发的特殊宝石
---@return table[] targets { {row, col}, ... }
function SpecialGem.computeTriggerTargets(board, gem)
    if gem.special == GemTypes.SPECIAL_STRIPE then
        return SpecialGem.stripeTargets_(board, gem)
    elseif gem.special == GemTypes.SPECIAL_BOMB then
        return SpecialGem.bombTargets_(board, gem)
    elseif gem.special == GemTypes.SPECIAL_RAINBOW then
        return SpecialGem.rainbowTargets_(board, gem)
    end
    return {}
end

--- BFS 连锁解析：当特殊宝石触发命中另一个特殊宝石时递归触发
--- 返回所有额外消除的格子集合
---@param board table Board 实例
---@param initialSpecials table[] { {gem = Gem}, ... }
---@return table clearSet  key(r*100+c) → {row, col}
function SpecialGem.resolveChain(board, initialSpecials)
    local clearSet = {}
    local triggered = {}  -- gem.id → true，防止重复触发
    local queue = {}

    local function key(r, c) return r * 100 + c end

    -- 初始特殊宝石入队
    for _, entry in ipairs(initialSpecials) do
        queue[#queue + 1] = entry.gem
        triggered[entry.gem.id] = true
    end

    local head = 1
    while head <= #queue do
        local gem = queue[head]
        head = head + 1

        local targets = SpecialGem.computeTriggerTargets(board, gem)
        for _, tgt in ipairs(targets) do
            local k = key(tgt.row, tgt.col)
            if not clearSet[k] then
                clearSet[k] = { row = tgt.row, col = tgt.col }

                -- 检查目标位置是否也是特殊宝石 → 连锁
                local targetGem = board:getGem(tgt.row, tgt.col)
                if targetGem
                    and targetGem.special ~= GemTypes.SPECIAL_NONE
                    and not triggered[targetGem.id] then
                    triggered[targetGem.id] = true
                    queue[#queue + 1] = targetGem
                end
            end
        end
    end

    return clearSet
end

-- ============================================================================
-- 内部方法
-- ============================================================================

--- 条纹宝石：消除整行或整列
---@param board table
---@param gem table
---@return table[]
function SpecialGem.stripeTargets_(board, gem)
    local targets = {}
    if gem.stripeDirection == "horizontal" then
        for c = 1, board.cols do
            if c ~= gem.col then
                targets[#targets + 1] = { row = gem.row, col = c }
            end
        end
    else
        -- 默认 vertical
        for r = 1, board.rows do
            if r ~= gem.row then
                targets[#targets + 1] = { row = r, col = gem.col }
            end
        end
    end
    return targets
end

--- 炸弹宝石：消除 3×3 范围
---@param board table
---@param gem table
---@return table[]
function SpecialGem.bombTargets_(board, gem)
    local targets = {}
    for dr = -1, 1 do
        for dc = -1, 1 do
            if dr ~= 0 or dc ~= 0 then
                local r, c = gem.row + dr, gem.col + dc
                if r >= 1 and r <= board.rows and c >= 1 and c <= board.cols then
                    targets[#targets + 1] = { row = r, col = c }
                end
            end
        end
    end
    return targets
end

--- 彩虹宝石：消除棋盘上所有同类型宝石
---@param board table
---@param gem table
---@return table[]
function SpecialGem.rainbowTargets_(board, gem)
    local targetType = gem.type
    -- 如果类型无效，选棋盘上最多的类型
    if not targetType then
        targetType = SpecialGem.mostCommonType_(board, gem)
    end

    local targets = {}
    for r = 1, board.rows do
        for c = 1, board.cols do
            local other = board:getGem(r, c)
            if other and other.type == targetType and other.id ~= gem.id then
                targets[#targets + 1] = { row = r, col = c }
            end
        end
    end
    return targets
end

--- 找棋盘上数量最多的宝石类型（排除指定宝石）
---@param board table
---@param excludeGem table
---@return string
function SpecialGem.mostCommonType_(board, excludeGem)
    local counts = {}
    for r = 1, board.rows do
        for c = 1, board.cols do
            local gem = board:getGem(r, c)
            if gem and gem.id ~= excludeGem.id then
                counts[gem.type] = (counts[gem.type] or 0) + 1
            end
        end
    end
    local bestType, bestCount = GemTypes.ATTACK, 0
    for t, n in pairs(counts) do
        if n > bestCount then
            bestType = t
            bestCount = n
        end
    end
    return bestType
end

return SpecialGem
