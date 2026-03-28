-- ============================================================================
-- Battle/ParticleSettlement.lua - 粒子结算调度中枢
-- 粒子驱动架构核心：gems_removed → 生成粒子任务 → 飞行 → 抵达结算
-- 事件流：gems_removed → dispatch → request_particle_fly → onArrived
--         → CombatState.apply → inFlight==0 → wave_settled
-- ============================================================================

local Config   = require("Core.Config")
local EventBus = require("Core.EventBus")
local GemTypes = require("Data.GemTypes")

local ParticleSettlement = {}
ParticleSettlement.__index = ParticleSettlement

-- 粒子生成规则（count/size 仅控制视觉，数值由 calculateGemValue_ 统一计算）
local PARTICLE_RULES = {
    [GemTypes.CLEAR_MATCH3]      = { count = { 3, 4 },  size = { 6, 8 }   },
    [GemTypes.CLEAR_MATCH4]      = { count = { 5, 6 },  size = { 8, 10 }  },
    [GemTypes.CLEAR_MATCH5]      = { count = { 7, 8 },  size = { 10, 12 } },
    [GemTypes.CLEAR_INDIRECT]    = { count = { 2, 2 },  size = { 5, 6 }   },
    [GemTypes.CLEAR_SKILL_FULL]  = { count = { 3, 4 },  size = { 6, 8 }   },  -- 战技引爆（会心≥50 ×1.0）
    [GemTypes.CLEAR_ULTIMATE]    = { count = { 2, 2 },  size = { 5, 6 }   },  -- 大绝破坏（同间接 ×0.6）
}

-- clearMethod → matchLength 映射（用于查 Config 倍率表）
local CLEAR_TO_LENGTH = {
    [GemTypes.CLEAR_MATCH3]      = 3,
    [GemTypes.CLEAR_MATCH4]      = 4,
    [GemTypes.CLEAR_MATCH5]      = 5,
    [GemTypes.CLEAR_INDIRECT]    = nil,  -- 间接消除用固定倍率 ×0.6
    [GemTypes.CLEAR_SKILL_FULL]  = 3,    -- 战技引爆（会心≥50）→ ×1.0（同 match3）
    [GemTypes.CLEAR_ULTIMATE]    = nil,  -- 大绝破坏用固定倍率 ×0.6（同间接消除）
}

-- 宝石类型对应颜色 {r, g, b}
local GEM_COLORS = {
    [GemTypes.ATTACK]       = { 230, 70, 70 },    -- 红
    [GemTypes.DEFENSE]      = { 70, 140, 230 },   -- 蓝
    [GemTypes.CRITICAL]     = { 230, 200, 50 },   -- 黄
    [GemTypes.ENEMY_TOKEN]  = { 180, 100, 220 },  -- 紫
    [GemTypes.PLAYER_TOKEN] = { 80, 210, 120 },   -- 绿
}

--- 创建 ParticleSettlement 实例
---@param combatState table CombatState 实例
---@param battleConfig table|nil BattleConfig 对象（提供角色属性）
---@return table
function ParticleSettlement.new(combatState, battleConfig)
    local self = setmetatable({}, ParticleSettlement)
    self.combatState_ = combatState
    self.inFlightCount_ = 0
    self.totalWaveParticles_ = 0
    self.battleEnded_ = false

    -- P2: 角色实例和 BuffSystem 引用（由 main.lua 注入）
    self.playerInstance_ = nil
    self.buffSystem_ = nil

    -- P2: CRITICAL 粒子追踪（用于 onAdjustGemCleared 回调）
    self.critInFlight_ = 0
    self.critSum_ = 0
    self.critClearCount_ = 0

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

    -- 目标位置（P0 使用估算值，P1 由 CharacterPanel/EnemyPanel 提供精确坐标）
    -- 获取屏幕尺寸估算左右栏中心
    local sw = graphics:GetWidth() / graphics:GetDPR()
    local sh = graphics:GetHeight() / graphics:GetDPR()
    self.targetPositions_ = {
        player_portrait = { x = sw * 0.09, y = sh * 0.4 },   -- 左栏中部
        player_shield   = { x = sw * 0.09, y = sh * 0.55 },  -- 左栏下部
        player_critical = { x = sw * 0.09, y = sh * 0.3 },   -- 左栏上部
        player_charge   = { x = sw * 0.09, y = sh * 0.65 },  -- 左栏底部
        enemy_portrait  = { x = sw * 0.91, y = sh * 0.4 },   -- 右栏中部
    }

    self:bindEvents_()

    print("[ParticleSettlement] Initialized, screen: " .. sw .. "x" .. sh)
    return self
end

--- 销毁
function ParticleSettlement:destroy()
    self:unbindEvents_()
end

--- 注入 P2 引用（playerInstance + buffSystem）
---@param playerInstance table CharacterBase 实例
---@param buffSystem table BuffSystem 实例
function ParticleSettlement:setP2References(playerInstance, buffSystem)
    self.playerInstance_ = playerInstance
    self.buffSystem_ = buffSystem
    print("[ParticleSettlement] P2 references injected")
end

--- 更新目标位置（P1 由面板组件调用）
---@param key string 位置键名
---@param x number
---@param y number
function ParticleSettlement:setTargetPosition(key, x, y)
    self.targetPositions_[key] = { x = x, y = y }
end

-- ============================================================================
-- 事件绑定
-- ============================================================================

function ParticleSettlement:bindEvents_()
    self.onGemsRemoved_ = function(data)
        self:dispatch(data.matchedGems, data.combo)
    end
    EventBus.on("gems_removed", self.onGemsRemoved_)
end

function ParticleSettlement:unbindEvents_()
    if self.onGemsRemoved_ then
        EventBus.off("gems_removed", self.onGemsRemoved_)
    end
end

-- ============================================================================
-- 核心调度
-- ============================================================================

--- 接收消除数据，生成粒子飞行任务
---@param matchedGems table gemId → { row, col, type, clearMethod }
---@param combo number 当前 combo 数
function ParticleSettlement:dispatch(matchedGems, combo)
    -- 重置命中音效节流
    hitSFXPlayed_ = {}

    -- P2: 预扫描 CRITICAL 宝石，按 clearMethod 分组计算 sum
    local critGroups = {}  -- clearMethod → count
    local critTotalCount = 0
    for _, info in pairs(matchedGems) do
        if info.type == GemTypes.CRITICAL then
            local cm = info.clearMethod
            critGroups[cm] = (critGroups[cm] or 0) + 1
            critTotalCount = critTotalCount + 1
        end
    end
    -- 计算 sum = Σ floor(count × multiplier) per clearMethod group
    local critSum = 0
    for cm, count in pairs(critGroups) do
        local matchLen = CLEAR_TO_LENGTH[cm]
        local multiplier = matchLen and (Config.MATCH_MULTIPLIER[matchLen] or 1.0)
            or Config.INDIRECT_MULTIPLIER
        critSum = critSum + math.floor(count * multiplier)
    end
    -- 重置 CRITICAL 追踪
    self.critInFlight_ = 0
    self.critSum_ = critSum
    self.critClearCount_ = critTotalCount

    -- P2: 检查纳米机械 buff 是否激活
    local nanoActive = self.buffSystem_ and self.buffSystem_:hasBuff("player", "nanomachine")

    local tasks = {}

    -- 获取棋盘在屏幕中的绝对偏移，用于将格子局部坐标转为屏幕坐标
    local BoardView = require("UI.BoardView")
    local boardOffX, boardOffY = BoardView.getBoardAbsoluteOffset()

    for gemId, info in pairs(matchedGems) do
        local rule = PARTICLE_RULES[info.clearMethod] or PARTICLE_RULES[GemTypes.CLEAR_MATCH3]
        local count = math.random(rule.count[1], rule.count[2])
        local color = GEM_COLORS[info.type] or { 200, 200, 200 }

        -- 获取宝石在棋盘内的局部坐标，加上棋盘绝对偏移得到屏幕坐标
        local localX, localY = BoardView.getCellPosition(info.row, info.col)
        local fromX = localX + boardOffX
        local fromY = localY + boardOffY

        -- 确定飞行目标
        local target = self:getTarget_(info.type)

        -- 计算该宝石的总结算数值，平分给每颗粒子
        local totalGemValue = self:calculateGemValue_(info.type, info.clearMethod)
        local perParticleValue = totalGemValue / count

        -- P2: CRITICAL 粒子计入追踪
        if info.type == GemTypes.CRITICAL then
            self.critInFlight_ = self.critInFlight_ + count
        end

        for i = 1, count do
            local size = math.random(rule.size[1], rule.size[2])
            local delay = (i - 1) * 0.02 + (math.random() - 0.5) * 0.02

            local task = {
                fromX       = fromX,
                fromY       = fromY,
                toX         = target.x,
                toY         = target.y,
                color       = color,
                size        = size,
                value       = perParticleValue,
                gemType     = info.type,
                clearMethod = info.clearMethod,
                delay       = math.max(0, delay),
                onArrived   = nil,  -- 下方设置
            }

            -- 设置抵达回调
            local capturedSelf = self
            local capturedInfo = info
            task.onArrived = function()
                capturedSelf:onParticleArrived_(capturedInfo, task)
            end

            tasks[#tasks + 1] = task
        end

        -- P2: 纳米粒子——buff 激活时每颗消除宝石额外生成 1 颗微型橙色粒子
        if nanoActive then
            local nanoTarget = self.targetPositions_.enemy_portrait
            local nanoInfo = { type = "nanomachine", clearMethod = "nano" }
            local nanoTask = {
                fromX       = fromX,
                fromY       = fromY,
                toX         = nanoTarget.x,
                toY         = nanoTarget.y,
                color       = { 255, 160, 40 },   -- 橙色
                size        = 4,                    -- 4px 微型
                value       = 1,                    -- 固定 1 点伤害
                gemType     = "nanomachine",
                clearMethod = "nano",
                delay       = 0.05,
                onArrived   = nil,
            }
            local capturedSelf = self
            nanoTask.onArrived = function()
                capturedSelf:onParticleArrived_(nanoInfo, nanoTask)
            end
            tasks[#tasks + 1] = nanoTask
        end
    end

    if #tasks == 0 then
        EventBus.emit("wave_settled", { combo = combo })
        return
    end

    -- 更新空中粒子计数
    self.inFlightCount_ = self.inFlightCount_ + #tasks
    self.totalWaveParticles_ = #tasks
    self.currentCombo_ = combo

    print(string.format("[ParticleSettlement] Dispatched %g particles (combo=%g, critGems=%g, nano=%s)",
        #tasks, combo, critTotalCount, tostring(nanoActive)))

    -- 通知 BoardAnimator 播放飞行动画
    EventBus.emit("request_particle_fly", { tasks = tasks })
end

--- 确定飞行目标
---@param gemType string
---@return table { x, y }
function ParticleSettlement:getTarget_(gemType)
    if gemType == GemTypes.ATTACK then
        return self.targetPositions_.enemy_portrait
    elseif gemType == GemTypes.DEFENSE then
        return self.targetPositions_.player_shield
    elseif gemType == GemTypes.CRITICAL then
        return self.targetPositions_.player_critical
    elseif gemType == GemTypes.ENEMY_TOKEN then
        return self.targetPositions_.enemy_portrait
    elseif gemType == GemTypes.PLAYER_TOKEN then
        return self.targetPositions_.player_portrait
    else
        return self.targetPositions_.enemy_portrait
    end
end

--- 粒子抵达回调
---@param info table 宝石信息
---@param task table ParticleTask
function ParticleSettlement:onParticleArrived_(info, task)
    local gemType = info.type
    local value = task.value or 0

    -- 播放命中音效（仅首颗粒子播放，避免同音叠放爆音）
    self:playHitSFX_(gemType)

    -- 根据宝石类型分派到对应目标和字段
    if gemType == GemTypes.ATTACK then
        -- 攻击 → 对敌方造成伤害（先扣盾再扣血）
        self.combatState_:applyDamage("enemy", value, "attack_" .. (info.clearMethod or "?"))
    elseif gemType == GemTypes.DEFENSE then
        -- 防御 → 加己方护盾
        self.combatState_:apply("player", "shield", value, "defense_" .. (info.clearMethod or "?"))
    elseif gemType == GemTypes.CRITICAL then
        -- P2: 会心 → 加己方会心值（FOCUS per gem，由粒子均摊）
        self.combatState_:apply("player", "critical", value, "critical_" .. (info.clearMethod or "?"))
        -- P2: 追踪 CRITICAL 粒子落地，触发 onAdjustGemCleared
        self.critInFlight_ = self.critInFlight_ - 1
        if self.critInFlight_ <= 0 and self.critClearCount_ > 0 then
            self:fireAdjustCallback_()
        end
    elseif gemType == GemTypes.ENEMY_TOKEN then
        -- 敌怪 token → 对敌方造成伤害
        self.combatState_:applyDamage("enemy", value, "enemy_token_" .. (info.clearMethod or "?"))
    elseif gemType == GemTypes.PLAYER_TOKEN then
        -- 己方 token → 加己方充能
        self.combatState_:apply("player", "charge", value, "player_token_" .. (info.clearMethod or "?"))
    elseif gemType == "nanomachine" then
        -- P2: 纳米粒子 → 对敌方造成 1 点伤害
        self.combatState_:applyDamage("enemy", 1, "nanomachine")
    else
        self.combatState_:applyDamage("enemy", value, "unknown_" .. (info.clearMethod or "?"))
    end

    -- 递减空中粒子计数
    self.inFlightCount_ = self.inFlightCount_ - 1

    -- 即时战斗结束检测：攻击/纳米粒子抵达时检查敌方 HP ≤ 0
    if (gemType == GemTypes.ATTACK or gemType == GemTypes.ENEMY_TOKEN
        or gemType == "nanomachine") and not self.battleEnded_ then
        local eValues = self.combatState_:getEnemy()
        if eValues.hp <= 0 then
            self.battleEnded_ = true
            print("[ParticleSettlement] Instant kill detected! Enemy HP <= 0")
            EventBus.emit("battle_end", { won = true })
        end
    end

    if self.inFlightCount_ <= 0 then
        self.inFlightCount_ = 0
        local combo = self.currentCombo_ or 0

        -- 大绝充能：combo > 2 时 ultCharge +1
        if combo > 2 then
            print(string.format("[ParticleSettlement] Combo %g > 2, granting ultCharge +1", combo))
            self.combatState_:apply("player", "ultCharge", 1, "combo_bonus_" .. combo)
        end

        print(string.format("[ParticleSettlement] All %g particles landed, emitting wave_settled",
            self.totalWaveParticles_))
        EventBus.emit("wave_settled", { combo = combo })
    end
end

--- P2: 所有 CRITICAL 粒子落地后，调用 playerInstance 的 onAdjustGemCleared
function ParticleSettlement:fireAdjustCallback_()
    if not self.playerInstance_ then
        print(string.format("[ParticleSettlement] No playerInstance, skip onAdjustGemCleared (sum=%g, count=%g)",
            self.critSum_, self.critClearCount_))
        return
    end

    local sum = self.critSum_
    local clearCount = self.critClearCount_

    -- 重置追踪（防止重复触发）
    self.critSum_ = 0
    self.critClearCount_ = 0

    print(string.format("[ParticleSettlement] fireAdjustCallback_: sum=%g, clearCount=%g", sum, clearCount))
    self.playerInstance_:onAdjustGemCleared(sum, clearCount, self.combatState_)
end

--- 计算单颗宝石的总结算数值（正数表示增益，正数也用于伤害——由调用方决定正负语义）
--- 攻击宝石: ATK × match_multiplier（物理）或 MAG × match_multiplier（魔法）
--- 防御宝石: DEF × def_multiplier（较平缓曲线）
--- 其他宝石: 固定基础值 × match_multiplier
---@param gemType string 宝石类型
---@param clearMethod string 消除方式
---@return number 总数值（攻击/token 返回正数，dispatch 时由 onArrived 处理符号）
function ParticleSettlement:calculateGemValue_(gemType, clearMethod)
    local matchLen = CLEAR_TO_LENGTH[clearMethod]

    if gemType == GemTypes.ATTACK then
        -- 攻击宝石：根据攻击类型选用 ATK 或 MAG
        local baseStat = (self.atkType_ == "physical") and self.playerATK_ or self.playerMAG_
        if matchLen then
            return baseStat * (Config.MATCH_MULTIPLIER[matchLen] or 1.0)
        else
            -- 间接消除
            return baseStat * Config.INDIRECT_MULTIPLIER
        end

    elseif gemType == GemTypes.DEFENSE then
        -- 防御宝石：DEF × 防御倍率（较平缓）
        if matchLen then
            return self.playerDEF_ * (Config.DEF_MULTIPLIER[matchLen] or 1.0)
        else
            return self.playerDEF_ * Config.INDIRECT_MULTIPLIER
        end

    elseif gemType == GemTypes.CRITICAL then
        -- P2: 会心宝石每颗提供 FOCUS 点会心值（不乘倍率，线性累积）
        return self.playerFOCUS_

    elseif gemType == GemTypes.ENEMY_TOKEN then
        -- 敌怪 token：弱攻击（ATK 的 30%）
        local baseStat = (self.atkType_ == "physical") and self.playerATK_ or self.playerMAG_
        local baseVal = baseStat * 0.3
        if matchLen then
            return baseVal * (Config.MATCH_MULTIPLIER[matchLen] or 1.0)
        else
            return baseVal * Config.INDIRECT_MULTIPLIER
        end

    elseif gemType == GemTypes.PLAYER_TOKEN then
        -- 己方 token：充能值
        local baseVal = 5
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
-- 命中音效
-- ============================================================================

-- 音效节流：同类型宝石粒子密集抵达时，每种类型仅播放一次
-- 每次 dispatch 重置节流状态
local hitSFXPlayed_ = {}

--- 播放命中音效（每种宝石类型每波仅一次）
---@param gemType string
function ParticleSettlement:playHitSFX_(gemType)
    if hitSFXPlayed_[gemType] then return end
    hitSFXPlayed_[gemType] = true

    local BoardAnimator = require("Animation.BoardAnimator")
    if gemType == GemTypes.ATTACK then
        -- 根据攻击类型播放物理/魔法命中音效
        if self.atkType_ == "physical" then
            BoardAnimator.playSFX(Config.SFX.PHYSICAL_HIT)
        else
            BoardAnimator.playSFX(Config.SFX.MAGICAL_HIT)
        end
    elseif gemType == GemTypes.DEFENSE then
        BoardAnimator.playSFX(Config.SFX.SHIELD_GAIN)
    elseif gemType == GemTypes.ENEMY_TOKEN then
        BoardAnimator.playSFX(Config.SFX.PHYSICAL_HIT)
    else
        -- critical / player_token 等不播命中音效
    end
end

return ParticleSettlement
