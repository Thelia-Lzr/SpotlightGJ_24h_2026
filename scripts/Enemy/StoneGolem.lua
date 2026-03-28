-- ============================================================================
-- Enemy/StoneGolem.lua - 石像敌机角色
-- 第一章精英怪，高血量棋盘干扰型
-- 技能「大地震颤」：4 回合充能，12 伤害 + 生成 3 颗石块障碍
-- 被动「岩石护体」：棋盘上每有 1 颗石块，受伤 -1（最多 -3）
-- 反制宝石效果：消除时移除棋盘上 1 颗石块障碍
-- ============================================================================

local EnemyBase = require("Enemy.EnemyBase")
local GemTypes  = require("Data.GemTypes")
local Gem       = require("Match3.Gem")
local EventBus  = require("Core.EventBus")

local StoneGolem = {}
StoneGolem.__index = StoneGolem
setmetatable(StoneGolem, { __index = EnemyBase })

-- 静态角色数据
local STONEGOLEM_DATA = {
    id     = "StoneGolem",
    name   = "石像",
    isTest = false,

    -- 基础属性
    HP  = 180,
    ATK = 10,

    -- 立绘资源
    portraits = {
        "image/StoneGolem/StoneGolem_1.png",
        "image/StoneGolem/StoneGolem_2.png",
        "image/StoneGolem/StoneGolem_3.png",
    },
    avatar = "image/StoneGolem/StoneGolem_Avatar.png",

    -- 反制宝石
    counterToken = "image/StoneGolem/StoneGolem_token.png",

    -- 技能定义
    skills = {
        {
            name       = "大地震颤",
            desc       = "造成 30 点伤害，并将 3 颗宝石变为石块障碍。",
            maxCharge  = 4,
            damage     = 30,
        },
    },
}

-- 被动：岩石护体 —— 每颗石块减伤 1，最多减 3
local ROCK_BODY_PER    = 1
local ROCK_BODY_MAX    = 3

-- 大地震颤生成石块数量
local TREMOR_STONE_COUNT = 3

--- 创建 StoneGolem 实例
---@return table
function StoneGolem.new()
    local self = EnemyBase.new(STONEGOLEM_DATA)
    setmetatable(self, StoneGolem)

    -- 棋盘引用（由 TurnManager 或外部注入）
    self.board_ = nil
    -- BuffSystem 引用（外部注入）
    self.buffSystem_ = nil

    return self
end

--- 获取 StoneGolem 的静态数据
---@return table
function StoneGolem.getData()
    return STONEGOLEM_DATA
end

--- 注入棋盘引用（技能需要操作棋盘）
---@param board table Board 实例
function StoneGolem:setBoard(board)
    self.board_ = board
end

--- 注入 BuffSystem 引用（用于同步岩石护体 buff）
---@param buffSystem table BuffSystem 实例
function StoneGolem:setBuffSystem(buffSystem)
    self.buffSystem_ = buffSystem
    -- 初始化时同步一次
    self:syncRockBodyBuff_()
end

--- 同步「岩石护体」buff 层数 = min(石块数, ROCK_BODY_MAX)
function StoneGolem:syncRockBodyBuff_()
    if not self.buffSystem_ then return end
    local stoneCount = self:countStoneBlocks_()
    local desiredStacks = math.min(stoneCount * ROCK_BODY_PER, ROCK_BODY_MAX)
    local currentStacks = self.buffSystem_:getStacks("enemy", "rock_body")

    if desiredStacks > currentStacks then
        self.buffSystem_:addStacks("enemy", "rock_body", desiredStacks - currentStacks)
    elseif desiredStacks < currentStacks then
        self.buffSystem_:removeStacks("enemy", "rock_body", currentStacks - desiredStacks)
    end
end

--- 统计棋盘上的石块数量
---@return number
function StoneGolem:countStoneBlocks_()
    if not self.board_ then return 0 end
    local count = 0
    for r = 1, self.board_.rows do
        for c = 1, self.board_.cols do
            local gem = self.board_:getGem(r, c)
            if gem and gem.type == GemTypes.OBSTACLE_STONE then
                count = count + 1
            end
        end
    end
    return count
end

--- 计算「岩石护体」被动减伤
---@return number 减伤值（0 ~ ROCK_BODY_MAX）
function StoneGolem:getRockBodyReduction_()
    local stoneCount = self:countStoneBlocks_()
    return math.min(stoneCount * ROCK_BODY_PER, ROCK_BODY_MAX)
end

--- 覆盖 EnemyBase 的 toBattleConfig，添加被动信息
---@return table
function StoneGolem:toBattleConfig()
    local config = EnemyBase.toBattleConfig(self)
    config.passives = {
        {
            name = "岩石护体",
            desc = "棋盘上每有 1 颗石块，受到伤害 -1（最多 -3）。",
        },
    }
    return config
end

--- 覆盖：技能释放（大地震颤 — 伤害 + 生成石块）
---@param index number 技能索引
---@param combatState table CombatState 实例
---@return table|nil effectData
function StoneGolem:useSkill(index, combatState)
    local skill = self.skills[index]
    if not skill then return nil end

    -- 重置充能
    self.skillCharges[index] = 0

    -- 1. 造成伤害
    local damage = skill.damage or 0
    if damage > 0 then
        combatState:applyDamage("player", damage, "enemy_skill_大地震颤")
    end

    -- 2. 在棋盘上生成石块障碍
    local stonesSpawned = self:spawnStoneBlocks_(TREMOR_STONE_COUNT)

    -- 3. 同步岩石护体 buff
    self:syncRockBodyBuff_()

    print(string.format("[StoneGolem] 大地震颤：造成 %g 点伤害，生成 %g 颗石块",
        damage, stonesSpawned))

    return {
        skillName = skill.name,
        damage = damage,
        stonesSpawned = stonesSpawned,
    }
end

--- 在棋盘上随机将普通宝石变为石块障碍
---@param count number 需要生成的石块数量
---@return number 实际生成数量
function StoneGolem:spawnStoneBlocks_(count)
    if not self.board_ then
        print("[StoneGolem] WARNING: No board reference, cannot spawn stones")
        return 0
    end

    -- 收集所有可转换的普通宝石位置（非障碍、非特殊）
    local candidates = {}
    for r = 1, self.board_.rows do
        for c = 1, self.board_.cols do
            local gem = self.board_:getGem(r, c)
            if gem
                and not GemTypes.isObstacle(gem.type)
                and gem.special == GemTypes.SPECIAL_NONE
            then
                candidates[#candidates + 1] = { row = r, col = c }
            end
        end
    end

    -- 随机选取
    local spawned = 0
    for _ = 1, math.min(count, #candidates) do
        local idx = math.random(1, #candidates)
        local pos = candidates[idx]

        -- 替换为石块
        local stoneGem = Gem.new(GemTypes.OBSTACLE_STONE, pos.row, pos.col)
        self.board_:setGem(pos.row, pos.col, stoneGem)
        spawned = spawned + 1

        -- 通知视图层更新
        EventBus.emit("gem_type_changed", {
            row = pos.row,
            col = pos.col,
            newType = GemTypes.OBSTACLE_STONE,
            gemId = stoneGem.id,
        })

        -- 从候选列表中移除，避免重复选中
        candidates[idx] = candidates[#candidates]
        candidates[#candidates] = nil
    end

    return spawned
end

--- 从棋盘上移除一颗石块障碍
---@return boolean 是否成功移除
function StoneGolem:removeOneStoneBlock_()
    if not self.board_ then return false end

    -- 收集所有石块位置
    local stones = {}
    for r = 1, self.board_.rows do
        for c = 1, self.board_.cols do
            local gem = self.board_:getGem(r, c)
            if gem and gem.type == GemTypes.OBSTACLE_STONE then
                stones[#stones + 1] = { row = r, col = c }
            end
        end
    end

    if #stones == 0 then return false end

    -- 随机移除一颗
    local pick = stones[math.random(1, #stones)]
    self.board_:setGem(pick.row, pick.col, nil)

    -- 通知视图层
    EventBus.emit("obstacle_removed", {
        row = pick.row,
        col = pick.col,
        obstacleType = GemTypes.OBSTACLE_STONE,
    })

    return true
end

--- 覆盖：消除反制宝石 → 移除棋盘上的石块障碍
---@param matchCount number 消除数量
---@param combatState table CombatState 实例
function StoneGolem:onCounterMatched(matchCount, combatState)
    local removed = 0
    for _ = 1, matchCount do
        if self:removeOneStoneBlock_() then
            removed = removed + 1
        end
    end

    -- 同步岩石护体 buff
    if removed > 0 then
        self:syncRockBodyBuff_()
    end

    print(string.format("[StoneGolem] 反制宝石消除 ×%g → 移除 %g 颗石块", matchCount, removed))
end

--- 覆盖：完整的敌方回合（需要处理被动减伤）
--- 石像接受伤害时减免，但这需要在 CombatState 层面拦截
--- 这里通过 hook applyDamage 前修改伤害值来实现
---@param combatState table CombatState 实例
---@return table turnResult
function StoneGolem:doTurn(combatState)
    -- 使用基类的默认回合逻辑
    return EnemyBase.doTurn(self, combatState)
end

--- 获取「岩石护体」对 enemy 的减伤值（供外部结算系统调用）
--- 优先从 BuffSystem 读取，回退到本地计算
---@return number reduction 减伤量
function StoneGolem:getDamageReduction()
    if self.buffSystem_ then
        return self.buffSystem_:getStacks("enemy", "rock_body")
    end
    return self:getRockBodyReduction_()
end

return StoneGolem
