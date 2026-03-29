-- ============================================================================
-- Battle/Settlement.lua - 实时结算调度中枢
-- 实时结算架构核心：gems_removed → 立即计算 → CombatState.apply → 跳字
-- 事件流：gems_removed → settle → CombatState.apply → combat_value_changed
--         → BattleAnimator(跳字) → wave_settled
-- ============================================================================

local Config   = require("Core.Config")
local EventBus = require("Core.EventBus")
local GemTypes = require("Data.GemTypes")

local Settlement = {}
Settlement.__index = Settlement

-- clearMethod → matchLength 映射（用于查 Config 倍率表）
local CLEAR_TO_LENGTH = {
    [GemTypes.CLEAR_MATCH3]   = 3,
    [GemTypes.CLEAR_MATCH4]   = 4,
    [GemTypes.CLEAR_MATCH5]   = 5,
    [GemTypes.CLEAR_INDIRECT] = nil,  -- 间接消除用固定倍率
}

--- 创建 Settlement 实例
---@param combatState table CombatState 实例
---@param battleConfig table|nil BattleConfig 对象（提供角色属性）
---@return table
function Settlement.new(combatState, battleConfig)
    local self = setmetatable({}, Settlement)
    self.combatState_ = combatState
    self.battleEnded_ = false

    -- P2: 角色实例和 BuffSystem 引用（由 main.lua 注入）
    self.playerInstance_ = nil
    self.buffSystem_ = nil

    -- P3: MementoManager 引用（由 main.lua / rogue_main.lua 注入）
    ---@type table|nil
    self.mementoManager_ = nil

    -- 缓存角色属性
    if battleConfig then
        local pStats = battleConfig.player and battleConfig.player.stats or {}
        self.playerATK_  = pStats.ATK or 6
        self.playerMAG_  = pStats.MAG or 8
        self.playerDEF_  = pStats.DEF or 4
        self.playerFOCUS_ = pStats.FOCUS or 1.2
        self.atkType_    = battleConfig.player.normal_attack_type or "physical"
    else
        self.playerATK_  = 6
        self.playerMAG_  = 8
        self.playerDEF_  = 4
        self.playerFOCUS_ = 1.2
        self.atkType_    = "physical"
    end

    self:bindEvents_()

    print("[Settlement] Initialized (real-time settlement)")
    return self
end

--- 销毁
function Settlement:destroy()
    self:unbindEvents_()
end

--- 注入 P2 引用（playerInstance + buffSystem）
---@param playerInstance table CharacterBase 实例
---@param buffSystem table BuffSystem 实例
function Settlement:setP2References(playerInstance, buffSystem)
    self.playerInstance_ = playerInstance
    self.buffSystem_ = buffSystem
    print("[Settlement] P2 references injected")
end

--- 注入敌怪实例引用（用于被动技能查询，如 StoneGolem 岩石护体）
---@param enemyInstance table EnemyBase 子类实例
function Settlement:setEnemyInstance(enemyInstance)
    self.enemyInstance_ = enemyInstance
    print("[Settlement] Enemy instance injected: " .. (enemyInstance.name or "?"))
end

--- 注入 MementoManager 引用
---@param mementoManager table MementoManager 实例
function Settlement:setMementoManager(mementoManager)
    self.mementoManager_ = mementoManager
    print("[Settlement] MementoManager injected")
end

--- 应用来自 on_battle_start hook 的属性修正
--- 将 hook 修改后的 ATK/MAG/DEF/FOCUS 回写到 Settlement 缓存
---@param stats table { ATK, MAG, DEF, FOCUS }
function Settlement:applyStatModifiers(stats)
    if stats.ATK and stats.ATK > 0 then
        self.playerATK_ = stats.ATK
    end
    if stats.MAG and stats.MAG > 0 then
        self.playerMAG_ = stats.MAG
    end
    if stats.DEF and stats.DEF > 0 then
        self.playerDEF_ = stats.DEF
    end
    if stats.FOCUS and stats.FOCUS > 0 then
        self.playerFOCUS_ = stats.FOCUS
    end
    print(string.format("[Settlement] Stats updated: ATK=%g MAG=%g DEF=%g FOCUS=%g",
        self.playerATK_, self.playerMAG_, self.playerDEF_, self.playerFOCUS_))
end

--- 获取当前缓存的玩家属性
---@return table { ATK, MAG, DEF, FOCUS }
function Settlement:getPlayerStats()
    return {
        ATK   = self.playerATK_,
        MAG   = self.playerMAG_,
        DEF   = self.playerDEF_,
        FOCUS = self.playerFOCUS_,
    }
end

-- ============================================================================
-- 事件绑定
-- ============================================================================

function Settlement:bindEvents_()
    self.onGemsRemoved_ = function(data)
        self:settle(data.matchedGems, data.combo)
    end
    EventBus.on("gems_removed", self.onGemsRemoved_)
end

function Settlement:unbindEvents_()
    if self.onGemsRemoved_ then
        EventBus.off("gems_removed", self.onGemsRemoved_)
    end
end

-- ============================================================================
-- 核心结算
-- ============================================================================

--- 接收消除数据，立即计算并结算所有效果
---@param matchedGems table gemId → { row, col, type, clearMethod }
---@param combo number 当前 combo 数
function Settlement:settle(matchedGems, combo)
    if self.battleEnded_ then return end

    -- P2: 预扫描 CRITICAL 宝石，计算 sum 和 clearCount
    local critGroups = {}  -- clearMethod → count
    local critTotalCount = 0
    for _, info in pairs(matchedGems) do
        if info.type == GemTypes.CRITICAL then
            local cm = info.clearMethod
            critGroups[cm] = (critGroups[cm] or 0) + 1
            critTotalCount = critTotalCount + 1
        end
    end

    -- P2: 检查纳米机械 buff 是否激活
    local nanoActive = self.buffSystem_ and self.buffSystem_:hasBuff("player", "nanomachine")
    local gemCount = 0
    local enemyTokenCount = 0

    -- 按宝石类型汇总（用于 on_gems_settled Hook）
    local gemGroups = {}  -- gemType → { count, clearMethod, totalValue }

    -- 逐颗宝石结算
    for _, info in pairs(matchedGems) do
        gemCount = gemCount + 1
        if info.type == GemTypes.ENEMY_TOKEN then
            enemyTokenCount = enemyTokenCount + 1
        end
        local value = self:calculateGemValue_(info.type, info.clearMethod)

        -- Hook: on_gem_multiplier_calc（数值修正类，在最终值计算后）
        if self.mementoManager_ then
            local matchLen = CLEAR_TO_LENGTH[info.clearMethod]
            local baseMultiplier = matchLen and (Config.MATCH_MULTIPLIER[matchLen] or 1.0)
                or Config.INDIRECT_MULTIPLIER
            value = self.mementoManager_:fireModifierHook("on_gem_multiplier_calc", {
                baseMultiplier = baseMultiplier,
                gemType        = info.type,
                clearMethod    = info.clearMethod,
                combo          = combo,
                rawValue       = value,
            }, "rawValue")
        end

        -- Hook: on_gem_cleared（逐颗触发）
        if self.mementoManager_ then
            self.mementoManager_:fireHook("on_gem_cleared", {
                gemType     = info.type,
                clearMethod = info.clearMethod,
                position    = { row = info.row, col = info.col },
                isSpecial   = (info.special ~= nil and info.special ~= GemTypes.SPECIAL_NONE),
                combo       = combo,
            })
        end

        self:applyEffect_(info.type, value, info.clearMethod)

        -- 汇总到组
        local key = info.type .. "_" .. (info.clearMethod or "?")
        if not gemGroups[key] then
            gemGroups[key] = {
                gemType    = info.type,
                clearMethod = info.clearMethod,
                count      = 0,
                totalValue = 0,
            }
        end
        gemGroups[key].count = gemGroups[key].count + 1
        gemGroups[key].totalValue = gemGroups[key].totalValue + value
    end

    -- Hook: on_gems_settled（一组消除结算完毕）
    if self.mementoManager_ then
        for _, group in pairs(gemGroups) do
            local result = self.mementoManager_:fireHook("on_gems_settled", {
                gemType     = group.gemType,
                count       = group.count,
                clearMethod = group.clearMethod,
                totalDamage = (group.gemType == GemTypes.ATTACK) and group.totalValue or 0,
                totalShield = (group.gemType == GemTypes.DEFENSE) and group.totalValue or 0,
                combo       = combo,
            })
            -- 处理纪念品返回的棋盘操作（如 chain_ring 的 destroyRandomGems）
            if result then
                self:emitBoardAction_(result, "on_gems_settled")
            end
        end
    end

    -- Hook: on_gem_cleared_counter（全局计数器）
    if self.mementoManager_ and gemCount > 0 then
        local newTotal = self.mementoManager_:incrementCounter("totalCleared", gemCount)
        -- 每 10 颗触发一次阈值通知
        local prevTotal = newTotal - gemCount
        local threshold = 10
        local prevMark = math.floor(prevTotal / threshold)
        local newMark = math.floor(newTotal / threshold)
        if newMark > prevMark then
            local result = self.mementoManager_:fireHook("on_gem_cleared_counter", {
                totalCleared = newTotal,
                threshold    = newMark * threshold,
            })
            -- 处理纪念品返回的棋盘操作（如 gem_forge 的 spawnSpecialGem）
            if result then
                self:emitBoardAction_(result, "on_gem_cleared_counter")
            end
        end
    end

    -- 反制宝石触发 onCounterMatched（累积进度，达标则削减 buff 层数）
    if enemyTokenCount > 0 and self.enemyInstance_ and self.enemyInstance_.onCounterMatched then
        self.enemyInstance_:onCounterMatched(enemyTokenCount, self.combatState_)
        print(string.format("[Settlement] Counter matched: %d enemy tokens", enemyTokenCount))
    end

    -- P2: 纳米机械附加伤害（每颗宝石 +1，合计一次性 applyDamage）
    if nanoActive and gemCount > 0 then
        -- Hook: on_nano_damage_calc（修正纳米附加伤害）
        local nanoDamage = gemCount
        if self.mementoManager_ then
            local nanoLayers = self.buffSystem_:getStacks("player", "nanomachine")
            nanoDamage = self.mementoManager_:fireModifierHook("on_nano_damage_calc", {
                baseDamage = nanoDamage,
                layers     = nanoLayers,
            }, "baseDamage")
        end
        self.combatState_:applyDamage("enemy", nanoDamage, "nanomachine")
        print(string.format("[Settlement] Nanomachine bonus: %d damage", nanoDamage))
    end

    -- P2: 调整宝石回调（纳米修复）
    if critTotalCount > 0 then
        -- 计算 critSum = Σ floor(count × multiplier) per clearMethod group
        local critSum = 0
        for cm, count in pairs(critGroups) do
            local matchLen = CLEAR_TO_LENGTH[cm]
            local multiplier = matchLen and (Config.MATCH_MULTIPLIER[matchLen] or 1.0)
                or Config.INDIRECT_MULTIPLIER
            critSum = critSum + math.floor(count * multiplier)
        end

        -- Hook: on_adjust_skill_trigger（调整技能修正）
        if self.mementoManager_ then
            self.mementoManager_:fireHook("on_adjust_skill_trigger", {
                sum         = critSum,
                clearCount  = critTotalCount,
            })
        end

        self:fireAdjustCallback_(critSum, critTotalCount)
    end

    -- combo > 2 时大绝充能 +1
    if combo > 2 then
        print(string.format("[Settlement] Combo %d > 2, granting ultCharge +1", combo))
        self.combatState_:apply("player", "ultCharge", 1, "combo_bonus_" .. combo)
    end

    -- 检查战斗结束
    self:checkBattleEnd_()

    -- 通知 cascade 继续
    if not self.battleEnded_ then
        EventBus.emit("wave_settled", { combo = combo })
    end

    print(string.format("[Settlement] Settled %d gems (combo=%d, critGems=%d, nano=%s)",
        gemCount, combo, critTotalCount, tostring(nanoActive)))
end

--- 对敌方造成伤害（应用玩家 debuff 减伤 + 敌怪被动减伤后）
---@param damage number 原始伤害
---@param source string 来源描述
function Settlement:damageEnemy_(damage, source)
    local finalDamage = damage

    -- 1. 玩家 debuff 减伤（如「缠绕」每层 -15%）
    if self.buffSystem_ then
        local reduceRate = self.buffSystem_:getDamageReduceRate("player")
        if reduceRate > 0 then
            finalDamage = finalDamage * (1 - reduceRate)
            print(string.format("[Settlement] Player debuff reduce: %g × %.0f%% → %g",
                damage, (1 - reduceRate) * 100, finalDamage))
        end
    end

    -- 2. 敌怪被动减伤（如 StoneGolem「岩石护体」）
    local reduction = 0
    if self.enemyInstance_ and self.enemyInstance_.getDamageReduction then
        reduction = self.enemyInstance_:getDamageReduction()
    end

    finalDamage = math.max(0, math.floor(finalDamage) - reduction)
    if reduction > 0 then
        print(string.format("[Settlement] Enemy passive reduction: -%g → %g",
            reduction, finalDamage))
    end

    -- Hook: on_damage_calc（最终伤害修正）
    if self.mementoManager_ and finalDamage > 0 then
        local pValues = self.combatState_:getPlayer()
        finalDamage = self.mementoManager_:fireModifierHook("on_damage_calc", {
            rawDamage    = finalDamage,
            source       = source,
            playerHP     = pValues.hp,
            playerMaxHP  = pValues.maxHp,
        }, "rawDamage")
        finalDamage = math.max(0, math.floor(finalDamage))
    end

    if finalDamage > 0 then
        self.combatState_:applyDamage("enemy", finalDamage, source)
    end
end

--- 根据宝石类型应用效果到 CombatState
---@param gemType string 宝石类型
---@param value number 计算后的数值
---@param clearMethod string 消除方式
function Settlement:applyEffect_(gemType, value, clearMethod)
    local source = gemType .. "_" .. (clearMethod or "?")

    if gemType == GemTypes.ATTACK then
        -- 攻击 → 对敌方造成伤害（先扣盾再扣血）
        self:damageEnemy_(value, "attack_" .. (clearMethod or "?"))

    elseif gemType == GemTypes.DEFENSE then
        -- 防御 → 加己方护盾
        self.combatState_:apply("player", "shield", value, "defense_" .. (clearMethod or "?"))

    elseif gemType == GemTypes.CRITICAL then
        -- 会心 → 加己方会心值
        self.combatState_:apply("player", "critical", value, "critical_" .. (clearMethod or "?"))

    elseif gemType == GemTypes.ENEMY_TOKEN then
        -- 敌怪 token → 对敌方造成伤害
        self:damageEnemy_(value, "enemy_token_" .. (clearMethod or "?"))

    elseif gemType == GemTypes.PLAYER_TOKEN then
        -- 己方 token → 加己方充能
        self.combatState_:apply("player", "charge", value, "player_token_" .. (clearMethod or "?"))

    else
        self:damageEnemy_(value, "unknown_" .. (clearMethod or "?"))
    end
end

-- ============================================================================
-- 辅助函数
-- ============================================================================

--- P2: 所有 CRITICAL 宝石结算完毕后，调用 playerInstance 的 onAdjustGemCleared
---@param critSum number 会心总值
---@param critClearCount number 会心宝石颗数
function Settlement:fireAdjustCallback_(critSum, critClearCount)
    if not self.playerInstance_ then
        print(string.format("[Settlement] No playerInstance, skip onAdjustGemCleared (sum=%d, count=%d)",
            critSum, critClearCount))
        return
    end

    print(string.format("[Settlement] fireAdjustCallback_: sum=%d, clearCount=%d", critSum, critClearCount))
    self.playerInstance_:onAdjustGemCleared(critSum, critClearCount, self.combatState_)
end

--- 检查战斗是否结束
function Settlement:checkBattleEnd_()
    if self.battleEnded_ then return end

    local eValues = self.combatState_:getEnemy()
    if eValues.hp <= 0 then
        self.battleEnded_ = true
        print("[Settlement] Enemy HP <= 0, battle won!")
        EventBus.emit("battle_end", { won = true })
        return
    end

    local pValues = self.combatState_:getPlayer()
    if pValues.hp <= 0 then
        self.battleEnded_ = true
        print("[Settlement] Player HP <= 0, battle lost!")
        EventBus.emit("battle_end", { won = false })
        return
    end
end

--- 计算单颗宝石的结算数值
---@param gemType string 宝石类型
---@param clearMethod string 消除方式
---@return number 数值（正数）
function Settlement:calculateGemValue_(gemType, clearMethod)
    local matchLen = CLEAR_TO_LENGTH[clearMethod]

    if gemType == GemTypes.ATTACK then
        local baseStat = (self.atkType_ == "physical") and self.playerATK_ or self.playerMAG_
        if matchLen then
            return baseStat * (Config.MATCH_MULTIPLIER[matchLen] or 1.0)
        else
            return baseStat * Config.INDIRECT_MULTIPLIER
        end

    elseif gemType == GemTypes.DEFENSE then
        if matchLen then
            return self.playerDEF_ * (Config.DEF_MULTIPLIER[matchLen] or 1.0)
        else
            return self.playerDEF_ * Config.INDIRECT_MULTIPLIER
        end

    elseif gemType == GemTypes.CRITICAL then
        -- 会心宝石每颗提供 FOCUS 点会心值（不乘倍率，线性累积）
        return self.playerFOCUS_

    elseif gemType == GemTypes.ENEMY_TOKEN then
        local baseStat = (self.atkType_ == "physical") and self.playerATK_ or self.playerMAG_
        local baseVal = baseStat * 0.3
        if matchLen then
            return baseVal * (Config.MATCH_MULTIPLIER[matchLen] or 1.0)
        else
            return baseVal * Config.INDIRECT_MULTIPLIER
        end

    elseif gemType == GemTypes.PLAYER_TOKEN then
        local baseVal = 1
        if matchLen then
            return baseVal * (Config.MATCH_MULTIPLIER[matchLen] or 1.0)
        else
            return baseVal * Config.INDIRECT_MULTIPLIER
        end

    else
        return 1.0
    end
end

-- ============================================================================
-- 纪念品棋盘操作派发
-- ============================================================================

--- 将纪念品 Hook 返回的棋盘操作指令发射到 EventBus
--- BattleSceneManager 监听 "memento_board_action" 并在 cascade 间隙执行
---@param result table Hook 返回值（如 { destroyRandomGems=3, gemType="attack" }）
---@param hookName string 来源 Hook 名称（调试用）
function Settlement:emitBoardAction_(result, hookName)
    if result.destroyRandomGems then
        EventBus.emit("memento_board_action", {
            action   = "destroy",
            count    = result.destroyRandomGems,
            gemType  = result.gemType or nil,  -- 可选：限定消除宝石类型
            source   = hookName,
        })
        print(string.format("[Settlement] Memento board action: destroy %d gems (type=%s, hook=%s)",
            result.destroyRandomGems, tostring(result.gemType), hookName))
    end
    if result.spawnSpecialGem then
        EventBus.emit("memento_board_action", {
            action      = "spawn",
            specialType = result.spawnSpecialGem,
            count       = result.count or 1,
            source      = hookName,
        })
        print(string.format("[Settlement] Memento board action: spawn %s (hook=%s)",
            tostring(result.spawnSpecialGem), hookName))
    end
    if result.spawnSpecialGems then
        EventBus.emit("memento_board_action", {
            action      = "spawn",
            specialType = "random",
            count       = result.spawnSpecialGems,
            source      = hookName,
        })
        print(string.format("[Settlement] Memento board action: spawn %d specials (hook=%s)",
            result.spawnSpecialGems, hookName))
    end
end

return Settlement
