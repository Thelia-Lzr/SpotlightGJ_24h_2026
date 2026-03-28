-- ============================================================================
-- Match3/MatchSolver.lua - 匹配检测
-- 横/竖 3+ 连检测、cascade 循环、combo 计数
-- 检测结果包含每颗宝石的消除方式，供 P1 伤害结算使用
-- ============================================================================

local GemTypes = require("Data.GemTypes")

local MatchSolver = {}

--- 在棋盘上查找所有匹配
--- 返回匹配组列表，每组包含匹配的宝石位置和消除方式
---@param board table Board 实例
---@return table[] matches 每组: { type, positions = {{row,col},...}, length, clearMethod }
function MatchSolver.findMatches(board)
    local matches = {}
    local visited = {}

    local function key(r, c) return r * 100 + c end

    -- 横向扫描
    for r = 1, board.rows do
        local c = 1
        while c <= board.cols do
            local gem = board:getGem(r, c)
            if gem then
                local run = { { row = r, col = c } }
                local runType = gem.type
                local nc = c + 1
                while nc <= board.cols do
                    local next = board:getGem(r, nc)
                    if next and next.type == runType then
                        run[#run + 1] = { row = r, col = nc }
                        nc = nc + 1
                    else
                        break
                    end
                end
                if #run >= 3 then
                    local clearMethod = MatchSolver.getClearMethod(#run)
                    matches[#matches + 1] = {
                        type = runType,
                        positions = run,
                        length = #run,
                        clearMethod = clearMethod,
                        direction = "horizontal",
                    }
                    for _, pos in ipairs(run) do
                        visited[key(pos.row, pos.col)] = true
                    end
                end
                c = nc
            else
                c = c + 1
            end
        end
    end

    -- 纵向扫描
    for c = 1, board.cols do
        local r = 1
        while r <= board.rows do
            local gem = board:getGem(r, c)
            if gem then
                local run = { { row = r, col = c } }
                local runType = gem.type
                local nr = r + 1
                while nr <= board.rows do
                    local next = board:getGem(nr, c)
                    if next and next.type == runType then
                        run[#run + 1] = { row = nr, col = c }
                        nr = nr + 1
                    else
                        break
                    end
                end
                if #run >= 3 then
                    local clearMethod = MatchSolver.getClearMethod(#run)
                    matches[#matches + 1] = {
                        type = runType,
                        positions = run,
                        length = #run,
                        clearMethod = clearMethod,
                        direction = "vertical",
                    }
                    for _, pos in ipairs(run) do
                        visited[key(pos.row, pos.col)] = true
                    end
                end
                r = nr
            else
                r = r + 1
            end
        end
    end

    return matches
end

--- 将匹配结果标记到棋盘宝石上
---@param board table Board 实例
---@param matches table[] findMatches 的返回结果
function MatchSolver.markMatches(board, matches)
    for _, match in ipairs(matches) do
        for _, pos in ipairs(match.positions) do
            local gem = board:getGem(pos.row, pos.col)
            if gem then
                gem.markedForRemoval = true
                -- 消除方式取最大匹配长度的方式（同一颗宝石可能同时属于横竖匹配）
                local newMethod = match.clearMethod
                if gem.clearMethod == nil then
                    gem.clearMethod = newMethod
                else
                    -- 取更优的消除方式
                    gem.clearMethod = MatchSolver.betterClearMethod(gem.clearMethod, newMethod)
                end
            end
        end
    end
end

--- 检查交换后是否能形成匹配
---@param board table Board 实例
---@param r1 number
---@param c1 number
---@param r2 number
---@param c2 number
---@return boolean
function MatchSolver.wouldMatch(board, r1, c1, r2, c2)
    -- 临时交换
    board:swap(r1, c1, r2, c2)
    local matches = MatchSolver.findMatches(board)
    -- 还原
    board:swap(r1, c1, r2, c2)
    return #matches > 0
end

--- 根据匹配长度返回消除方式
---@param length number
---@return string
function MatchSolver.getClearMethod(length)
    if length >= 5 then
        return GemTypes.CLEAR_MATCH5
    elseif length >= 4 then
        return GemTypes.CLEAR_MATCH4
    else
        return GemTypes.CLEAR_MATCH3
    end
end

--- 比较两种消除方式，返回更优的
---@param a string
---@param b string
---@return string
function MatchSolver.betterClearMethod(a, b)
    local rank = {
        [GemTypes.CLEAR_MATCH3]   = 1,
        [GemTypes.CLEAR_MATCH4]   = 2,
        [GemTypes.CLEAR_MATCH5]   = 3,
        [GemTypes.CLEAR_INDIRECT] = 0,
    }
    local ra = rank[a] or 0
    local rb = rank[b] or 0
    return ra >= rb and a or b
end

-- ============================================================================
-- 特殊宝石模式识别
-- ============================================================================

--- 分析匹配结果，检测哪些匹配应生成特殊宝石
--- 返回待生成的特殊宝石描述列表
---@param matches table[] findMatches 的返回结果
---@param swapTarget table|nil 玩家交换目标位置 {row, col}
---@return table[] specials { specialType, position, gemType, stripeDirection? }
function MatchSolver.detectSpecialPatterns(matches, swapTarget)
    local specials = {}
    local usedInLT = {}  -- match index → true，已被 L/T 消费

    -- 步骤 1：构建 cell → match 索引
    local cellIndex = {}  -- "r,c" → { matchIdx1, matchIdx2, ... }
    for i, match in ipairs(matches) do
        for _, pos in ipairs(match.positions) do
            local k = pos.row .. "," .. pos.col
            if not cellIndex[k] then cellIndex[k] = {} end
            cellIndex[k][#cellIndex[k] + 1] = i
        end
    end

    -- 步骤 2：检测 L/T 形（同类型、不同方向、共享格子的两个匹配）
    local processedPairs = {}
    for k, matchIndices in pairs(cellIndex) do
        if #matchIndices >= 2 then
            for a = 1, #matchIndices do
                for b = a + 1, #matchIndices do
                    local mi, mj = matchIndices[a], matchIndices[b]
                    local pairKey = math.min(mi, mj) .. "_" .. math.max(mi, mj)
                    if not processedPairs[pairKey] then
                        processedPairs[pairKey] = true
                        local ma, mb = matches[mi], matches[mj]
                        if ma.type == mb.type and ma.direction ~= mb.direction then
                            -- L/T 形：交叉点生成炸弹
                            local r, c = k:match("(%d+),(%d+)")
                            specials[#specials + 1] = {
                                specialType = GemTypes.SPECIAL_BOMB,
                                position = { row = tonumber(r), col = tonumber(c) },
                                gemType = ma.type,
                            }
                            usedInLT[mi] = true
                            usedInLT[mj] = true
                        end
                    end
                end
            end
        end
    end

    -- 步骤 3：未被 L/T 消费的匹配检查 5 连（彩虹）和 4 连（条纹）
    for i, match in ipairs(matches) do
        if not usedInLT[i] then
            if match.length >= 5 then
                specials[#specials + 1] = {
                    specialType = GemTypes.SPECIAL_RAINBOW,
                    position = MatchSolver.pickSpawnPosition_(match, swapTarget),
                    gemType = match.type,
                }
            elseif match.length >= 4 then
                specials[#specials + 1] = {
                    specialType = GemTypes.SPECIAL_STRIPE,
                    position = MatchSolver.pickSpawnPosition_(match, swapTarget),
                    gemType = match.type,
                    stripeDirection = match.direction,
                }
            end
        end
    end

    return specials
end

--- 选择特殊宝石生成位置：优先交换目标位置，否则匹配中心
---@param match table 单个匹配组
---@param swapTarget table|nil {row, col}
---@return table {row, col}
function MatchSolver.pickSpawnPosition_(match, swapTarget)
    if swapTarget then
        for _, pos in ipairs(match.positions) do
            if pos.row == swapTarget.row and pos.col == swapTarget.col then
                return { row = swapTarget.row, col = swapTarget.col }
            end
        end
    end
    -- 回退：匹配中心位置
    local mid = math.ceil(#match.positions / 2)
    return { row = match.positions[mid].row, col = match.positions[mid].col }
end

--- 获取匹配中最大的长度（用于音效选择）
---@param matches table[]
---@return number
function MatchSolver.getMaxMatchLength(matches)
    local maxLen = 0
    for _, m in ipairs(matches) do
        if m.length > maxLen then
            maxLen = m.length
        end
    end
    return maxLen
end

return MatchSolver
