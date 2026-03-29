-- ============================================================================
-- Character/Thelia.lua - Thelia 自机角色
-- 物理攻击型，持续控场 + 爆发
-- P1: 属性数据 + 技能桩函数
-- P2: 完善技能逻辑（纳米修复/共振引爆/深渊潮汐）
-- ============================================================================

local CharacterBase = require("Character.CharacterBase")
local GemTypes      = require("Data.GemTypes")
local SpecialGem    = require("Match3.SpecialGem")

local Thelia = {}
Thelia.__index = Thelia
setmetatable(Thelia, { __index = CharacterBase })

-- 静态角色数据
local THELIA_DATA = {
    id                 = "Thelia",
    name               = "Thelia",
    normal_attack_type = "physical",

    -- 基础属性
    HP    = 250,
    ATK   = 6,
    MAG   = 8,
    DEF   = 4,
    FOCUS = 2,

    -- 充能上限
    maxCharge    = 7,   -- 战技「共振引爆」充能上限（会心>=50 时降为 5）
    maxUltCharge = 5,   -- 大绝「深渊潮汐」充能层数

    -- 立绘资源
    portraits = {
        "image/Thelia/Thelia_1.png",   -- 阶段1: HP 100%~61%
        "image/Thelia/Thelia_2.png",   -- 阶段2: HP 60%~31%
        "image/Thelia/Thelia_3.png",   -- 阶段3: HP 30%~0%
    },
    portraitVine = "image/Thelia/Thelia_vine.png",  -- 藤蔓缠绕状态立绘
    portraitStone = "image/Thelia/Thelia_stone_debuff.png",  -- 禁魔状态立绘
    avatar = "image/Thelia/Thelia_Avatar.png",

    -- 技能定义（描述性数据，逻辑在方法中实现）
    skillAdjust = {
        name = "纳米修复",
        desc = "消除调整宝石时恢复生命值并获得「纳米机械」buff",
    },
    skillBattle = {
        name = "共振引爆",
        desc = "执行场上所有特殊宝石的效果，但不消除特殊宝石自身",
        costTurn = true,
    },
    skillUltimate = {
        name = "深渊潮汐",
        desc = "消耗纳米机械层数造成真实伤害，随机破坏棋盘并刷新",
        costTurn = false,
    },
}

--- 创建 Thelia 实例
---@return table
function Thelia.new()
    local self = CharacterBase.new(THELIA_DATA)
    setmetatable(self, Thelia)
    self.buffSystem_ = nil  -- P2: 由外部注入
    return self
end

--- 注入 BuffSystem 引用
---@param buffSystem table BuffSystem 实例
function Thelia:setBuffSystem(buffSystem)
    self.buffSystem_ = buffSystem
    print("[Thelia] BuffSystem injected")
end

--- 获取 Thelia 的静态数据（无需创建实例）
---@return table
function Thelia.getData()
    return THELIA_DATA
end

-- ============================================================================
-- 技能实现（P1 桩函数，P2 完善）
-- ============================================================================

-- ============================================================================
-- 技能实现（P2 完整版）
-- ============================================================================

--- 调整技能「纳米修复」：消除调整（CRITICAL）宝石后自动触发
--- 由 ParticleSettlement 在所有 CRITICAL 粒子落地后调用
--- 会心值由粒子系统按 FOCUS 累积，此处不再重复
---@param sum number floor(消除数 × 倍率) — 等效宝石数量
---@param clearCount number 实际消除宝石数
---@param combatState table CombatState
function Thelia:onAdjustGemCleared(sum, clearCount, combatState)
    -- 1. 恢复 sum 点 HP
    if sum > 0 then
        combatState:apply("player", "hp", sum, "nano_repair")
    end

    -- 2. 获得 max(0, sum - 1) 层纳米机械 buff
    local nanoStacks = math.max(0, sum - 1)
    if nanoStacks > 0 and self.buffSystem_ then
        self.buffSystem_:addStacks("player", "nanomachine", nanoStacks)
    end

    print(string.format("[Thelia] 纳米修复: heal=%g, nano+=%g, clearCount=%g",
        sum, nanoStacks, clearCount))
end

--- 战技「共振引爆」：主动释放
--- 执行场上所有特殊宝石的效果，但不消除特殊宝石自身
--- 会心强化：≥25 添加特殊宝石，≥50 倍率 ×1.0 + 充能需求降低，≥100 大绝 +1
---@param combatState table CombatState
---@param board table Board
---@return boolean costTurn 是否消耗回合
function Thelia:useBattleSkill(combatState, board)
    local pValues = combatState:getPlayer()
    local tier = self:getCriticalTier(combatState)

    -- 会心 ≥50：充能需求降为 5
    local requiredCharge = (tier >= 50) and 5 or pValues.maxCharge

    -- 检查充能是否足够
    if pValues.charge < requiredCharge then
        print("[Thelia] 共振引爆: 充能不足")
        return false
    end

    -- 消耗充能
    combatState:apply("player", "charge", -requiredCharge, "battle_skill_cost")

    -- 会心 ≥25：随机将 2 颗普通宝石变为特殊宝石
    if tier >= 25 then
        local added = self:addRandomSpecialGems_(board, 2)
        print(string.format("[Thelia] 共振引爆: crit≥25, 添加了 %d 颗特殊宝石", added))
    end

    -- 收集场上所有特殊宝石
    local specials = {}
    for r = 1, board.rows do
        for c = 1, board.cols do
            local gem = board:getGem(r, c)
            if gem and gem.special ~= GemTypes.SPECIAL_NONE then
                specials[#specials + 1] = { gem = gem }
            end
        end
    end

    -- 有特殊宝石时，计算并标记波及目标
    if #specials > 0 then
        -- BFS 连锁解析
        local clearSet = SpecialGem.resolveChain(board, specials)

        -- 建立特殊宝石 ID 集合（不消除它们自身）
        local specialIds = {}
        for _, entry in ipairs(specials) do
            specialIds[entry.gem.id] = true
        end

        -- 确定消除方式：会心 ≥50 → ×1.0，否则 ×0.6
        local clearMethod = (tier >= 50) and GemTypes.CLEAR_SKILL_FULL
            or GemTypes.CLEAR_INDIRECT

        -- 标记波及的非特殊宝石
        local markedCount = 0
        for _, cell in pairs(clearSet) do
            local gem = board:getGem(cell.row, cell.col)
            if gem and not specialIds[gem.id] and not gem.markedForRemoval then
                gem.markedForRemoval = true
                gem.clearMethod = clearMethod
                markedCount = markedCount + 1
            end
        end

        print(string.format(
            "[Thelia] 共振引爆: 释放! critTier=%g, specials=%d, marked=%d, clearMethod=%s",
            tier, #specials, markedCount, clearMethod))
    else
        print(string.format(
            "[Thelia] 共振引爆: 释放! critTier=%g, 场上无特殊宝石", tier))
    end

    -- 会心 ≥100：大绝充能 +1
    if tier >= 100 then
        combatState:apply("player", "ultCharge", 1, "battle_skill_crit100")
        print("[Thelia] 共振引爆: crit≥100, ultCharge +1")
    end

    return true  -- 消耗一回合
end

--- 随机将普通宝石变为特殊宝石（会心 ≥25 时调用）
---@param board table Board 实例
---@param count number 要变换的数量
---@return number 实际变换数量
function Thelia:addRandomSpecialGems_(board, count)
    -- 收集所有普通（非特殊）宝石
    local normals = {}
    for r = 1, board.rows do
        for c = 1, board.cols do
            local gem = board:getGem(r, c)
            if gem and gem.special == GemTypes.SPECIAL_NONE then
                normals[#normals + 1] = gem
            end
        end
    end

    local toConvert = math.min(count, #normals)
    if toConvert <= 0 then return 0 end

    -- Fisher-Yates 洗牌
    for i = #normals, 2, -1 do
        local j = math.random(1, i)
        normals[i], normals[j] = normals[j], normals[i]
    end

    local specialTypes = {
        GemTypes.SPECIAL_STRIPE,
        GemTypes.SPECIAL_BOMB,
        GemTypes.SPECIAL_RAINBOW,
    }

    local converted = {}
    for i = 1, toConvert do
        local gem = normals[i]
        local st = specialTypes[math.random(1, #specialTypes)]
        gem.special = st
        if st == GemTypes.SPECIAL_STRIPE then
            gem.stripeDirection = (math.random(1, 2) == 1) and "horizontal" or "vertical"
        end
        converted[#converted + 1] = gem
    end

    -- 通知 BoardView 添加覆盖层（否则视觉上无 overlay，产生"误认"）
    if #converted > 0 then
        local EventBus = require("Core.EventBus")
        EventBus.emit("specials_synthesized", { gems = converted })
    end

    return toConvert
end

--- 大绝「深渊潮汐」：主动释放
--- 消耗所有纳米机械层数 ×3 真实伤害 + MAG 颗随机破坏
---@param combatState table CombatState
---@param board table Board
---@return boolean used 是否成功释放（不消耗回合）
---@return table|nil result 释放结果信息
function Thelia:useUltimate(combatState, board)
    local pValues = combatState:getPlayer()

    -- 检查大绝充能
    if pValues.ultCharge < pValues.maxUltCharge then
        print("[Thelia] 深渊潮汐: 充能不足")
        return false, nil
    end

    -- 消耗大绝充能
    combatState:apply("player", "ultCharge", -pValues.maxUltCharge, "ultimate_cost")

    -- 1. 消耗所有纳米机械层数 → 层数 ×3 真实伤害（无视护盾）
    local nanoStacks = 0
    if self.buffSystem_ then
        nanoStacks = self.buffSystem_:consumeAll("player", "nanomachine")
    end
    local trueDamage = nanoStacks * 3
    if trueDamage > 0 then
        -- 真实伤害直接扣 HP，不经过 applyDamage（跳过护盾）
        combatState:apply("enemy", "hp", -trueDamage, "ultimate_true_damage")
    end

    -- 2. 随机破坏 MAG 颗宝石（间接破坏 ×0.6）
    local destroyed = 0
    if board then
        destroyed = self:destroyRandomGems_(board, self.stats.MAG)
    end

    print(string.format(
        "[Thelia] 深渊潮汐: nano=%d, trueDmg=%d, destroyed=%d (MAG=%d)",
        nanoStacks, trueDamage, destroyed, self.stats.MAG))

    -- 不消耗回合 — 返回 true + 结果信息
    return true, {
        trueDamage = trueDamage,
        nanoStacks = nanoStacks,
        destroyed  = destroyed,
    }
end

--- 随机破坏棋盘上的宝石
--- 标记为间接破坏，由调用方触发后续 cascade 流程
---@param board table Board
---@param count number 破坏数量
---@return number 实际破坏数
function Thelia:destroyRandomGems_(board, count)
    -- 收集所有有宝石的位置
    local positions = {}
    for r = 1, board.rows do
        for c = 1, board.cols do
            if board:getGem(r, c) then
                positions[#positions + 1] = { r = r, c = c }
            end
        end
    end

    local toDestroy = math.min(count, #positions)
    if toDestroy <= 0 then return 0 end

    -- Fisher-Yates 洗牌，取前 toDestroy 个
    for i = #positions, 2, -1 do
        local j = math.random(1, i)
        positions[i], positions[j] = positions[j], positions[i]
    end

    for i = 1, toDestroy do
        local pos = positions[i]
        local gem = board:getGem(pos.r, pos.c)
        if gem then
            gem.markedForRemoval = true
            gem.clearMethod = GemTypes.CLEAR_ULTIMATE
        end
    end

    return toDestroy
end

--- 回合开始钩子（buff tick/衰减 由 TurnManager 统一调度 BuffSystem，此处不重复调用）
---@param combatState table CombatState
function Thelia:onTurnStart(combatState)
    -- BuffSystem:onTurnStart 已由 TurnManager 调用，勿重复
    print("[Thelia] onTurnStart")
end

--- 回合结束钩子（buff 衰减由 TurnManager 统一调度 BuffSystem，此处不重复调用）
---@param combatState table CombatState
function Thelia:onTurnEnd(combatState)
    -- BuffSystem:onTurnEnd 已由 TurnManager 调用，勿重复
    print("[Thelia] onTurnEnd")
end

--- combo 结束钩子：判定大绝充能
--- 注意：combo > 2 的大绝充能由 ParticleSettlement 处理，
--- 此钩子保留用于未来角色差异化
---@param combo number
---@param combatState table CombatState
function Thelia:onComboEnd(combo, combatState)
    -- ParticleSettlement 已处理 combo > 2 → ultCharge +1
    -- 此处仅打印日志，避免重复 apply
    if combo > 2 then
        print(string.format("[Thelia] onComboEnd: combo=%g (ultCharge handled by particles)", combo))
    end
end

return Thelia
