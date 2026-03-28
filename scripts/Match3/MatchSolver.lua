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
