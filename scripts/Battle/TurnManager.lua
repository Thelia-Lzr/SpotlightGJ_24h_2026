-- ============================================================================
-- Battle/TurnManager.lua - 回合制状态机
-- 状态：PLAYER_INPUT → ANIMATING → DAMAGE → ENEMY_TURN → PLAYER_INPUT
-- 管理玩家/敌人回合切换，协调各系统
-- P1: 接入 EnemyBase.doTurn()，添加敌方回合音效(E01-E05)
-- ============================================================================

local EventBus          = require("Core.EventBus")
local Config            = require("Core.Config")
local BattleSceneManager = require("Battle.BattleSceneManager")

local TurnManager = {}
TurnManager.__index = TurnManager

-- 回合状态枚举
TurnManager.STATE_PLAYER_INPUT = "PLAYER_INPUT"
TurnManager.STATE_ANIMATING    = "ANIMATING"
TurnManager.STATE_DAMAGE       = "DAMAGE"
TurnManager.STATE_ENEMY_TURN   = "ENEMY_TURN"
TurnManager.STATE_BATTLE_END   = "BATTLE_END"

--- 创建 TurnManager
---@param combatState table CombatState 实例
---@param enemyPanel table EnemyPanel 模块
---@param battleConfig table BattleConfig 对象
---@param boardInput table|nil BoardInput 实例（可选，用于回合间锁定/解锁）
---@return table
function TurnManager.new(combatState, enemyPanel, battleConfig, boardInput)
    local self = setmetatable({}, TurnManager)
    self.combatState_ = combatState
    self.enemyPanel_ = enemyPanel
    self.battleConfig_ = battleConfig
    self.boardInput_ = boardInput
    self.state_ = TurnManager.STATE_PLAYER_INPUT
    self.turnCount_ = 0
    self.enemyTurnTimer_ = 0
    self.enemyTurnPhase_ = 0  -- 0=未开始, 1=攻击, 2=充能, 3=技能释放, 4=完成

    -- 角色实例引用（如果 battleConfig 中有）
    self.enemyInstance_ = battleConfig.enemyInstance or nil
    self.playerInstance_ = battleConfig.playerInstance or nil

    -- BuffSystem 引用（用于回合开始 debuff tick）
    self.buffSystem_ = nil

    -- 棋盘引用（技能释放需要）
    self.board_ = nil

    -- 大绝级联标志：cascade 结束后返回 PLAYER_INPUT 而非敌方回合
    self.returnToPlayerAfterCascade_ = false

    -- P3: MementoManager 引用（由 main.lua / rogue_main.lua 注入）
    ---@type table|nil
    self.mementoManager_ = nil

    -- Settlement 引用（用于 on_battle_start hook 的属性回写）
    ---@type table|nil
    self.settlement_ = nil

    self:bindEvents_()

    print("[TurnManager] Initialized, state: " .. self.state_)
    return self
end

--- 销毁
function TurnManager:destroy()
    self:unbindEvents_()
end

--- 获取当前状态
---@return string
function TurnManager:getState()
    return self.state_
end

--- 获取回合数
---@return number
function TurnManager:getTurnCount()
    return self.turnCount_
end

--- 每帧更新
---@param dt number
function TurnManager:tick(dt)
    if self.state_ == TurnManager.STATE_ENEMY_TURN then
        self:tickEnemyTurn_(dt)
    end
end

-- ============================================================================
-- 状态转换
-- ============================================================================

---@param newState string
function TurnManager:setState_(newState)
    local old = self.state_
    self.state_ = newState
    print(string.format("[TurnManager] %s → %s (turn %g)", old, newState, self.turnCount_))
    EventBus.emit("turn_state_changed", { from = old, to = newState, turn = self.turnCount_ })
end

-- ============================================================================
-- 音效播放（委托 BoardAnimator）
-- ============================================================================

function TurnManager:playSFX_(sfxPath)
    local BoardAnimator = require("Animation.BoardAnimator")
    BoardAnimator.playSFX(sfxPath)
end

-- ============================================================================
-- 事件绑定
-- ============================================================================

function TurnManager:bindEvents_()
    -- 玩家开始交换 → 进入 ANIMATING
    self.onSwapStarted_ = function(data)
        if self.state_ == TurnManager.STATE_PLAYER_INPUT then
            -- 移动宝石时触发 onSwapDamage 类 debuff（如中毒）
            if self.buffSystem_ then
                self.buffSystem_:onSwap("player")
            end
            self.turnCount_ = self.turnCount_ + 1
            self:setState_(TurnManager.STATE_ANIMATING)
        end
    end

    -- 棋盘结算完毕（cascade 结束） → 进入 DAMAGE 阶段
    self.onBoardSettled_ = function(data)
        if self.state_ == TurnManager.STATE_ANIMATING then
            if self.returnToPlayerAfterCascade_ then
                -- 大绝级联完毕：不消耗回合，检查敌人是否死亡后返回玩家回合
                self.returnToPlayerAfterCascade_ = false
                self:setState_(TurnManager.STATE_DAMAGE)
                local eValues = self.combatState_:getEnemy()
                if eValues.hp <= 0 then
                    self:setState_(TurnManager.STATE_BATTLE_END)
                    EventBus.emit("battle_end", { won = true, turns = self.turnCount_ })
                else
                    -- 敌人存活，回到玩家输入
                    self:setState_(TurnManager.STATE_PLAYER_INPUT)
                    if self.boardInput_ then
                        self.boardInput_:unlock()
                    end
                    print("[TurnManager] Ultimate cascade done, returning to PLAYER_INPUT")
                end
            else
                -- 正常流程（交换 / 战技）：进入 DAMAGE → 敌方回合
                self:setState_(TurnManager.STATE_DAMAGE)
                self:checkBattleEnd_("enemy")
            end
        end
    end

    -- 波次结算完毕（粒子全部抵达） → 也用于检测
    self.onWaveSettled_ = function(data)
        -- 粒子结算后检查敌人是否死亡
        if self.state_ == TurnManager.STATE_DAMAGE then
            self:checkBattleEnd_("enemy")
        end
    end

    EventBus.on("swap_started", self.onSwapStarted_)
    EventBus.on("board_settled", self.onBoardSettled_)
    EventBus.on("wave_settled", self.onWaveSettled_)
end

function TurnManager:unbindEvents_()
    if self.onSwapStarted_ then
        EventBus.off("swap_started", self.onSwapStarted_)
    end
    if self.onBoardSettled_ then
        EventBus.off("board_settled", self.onBoardSettled_)
    end
    if self.onWaveSettled_ then
        EventBus.off("wave_settled", self.onWaveSettled_)
    end
end

-- ============================================================================
-- 战斗结束检查
-- ============================================================================

---@param checkTarget string "enemy"|"player"
function TurnManager:checkBattleEnd_(checkTarget)
    if self.state_ == TurnManager.STATE_BATTLE_END then return end

    local eValues = self.combatState_:getEnemy()
    local pValues = self.combatState_:getPlayer()

    if checkTarget == "enemy" and eValues.hp <= 0 then
        self:setState_(TurnManager.STATE_BATTLE_END)
        print("[TurnManager] VICTORY! Enemy defeated!")

        -- Hook: on_battle_victory（战斗胜利时）
        if self.mementoManager_ then
            self.mementoManager_:fireHook("on_battle_victory", {
                enemyName   = self.enemyInstance_ and self.enemyInstance_.name or "enemy",
                enemyType   = "normal",
                turnsUsed   = self.turnCount_,
                remainingHP = pValues.hp,
                maxCombo    = 0,  -- TODO: 从 BattleSceneManager 获取
            })
        end

        EventBus.emit("battle_end", { won = true, turns = self.turnCount_ })
        return
    end

    if checkTarget == "player" and pValues.hp <= 0 then
        self:setState_(TurnManager.STATE_BATTLE_END)
        print("[TurnManager] DEFEAT! Player died!")
        EventBus.emit("battle_end", { won = false, turns = self.turnCount_ })
        return
    end

    -- 如果是 DAMAGE 阶段且敌人存活 → 进入敌人回合
    if self.state_ == TurnManager.STATE_DAMAGE and checkTarget == "enemy" and eValues.hp > 0 then
        self:startEnemyTurn_()
    end
end

-- ============================================================================
-- 敌人回合
-- ============================================================================

function TurnManager:startEnemyTurn_()
    -- Hook: on_turn_end（玩家回合结束，即将进入敌人回合前）
    if self.mementoManager_ then
        local pValues = self.combatState_:getPlayer()
        self.mementoManager_:fireHook("on_turn_end", {
            turnNumber = self.turnCount_,
            playerHP   = pValues.hp,
            shield     = pValues.shield,
        })
    end

    self:setState_(TurnManager.STATE_ENEMY_TURN)
    self.enemyTurnTimer_ = 0
    self.enemyTurnPhase_ = 0
    -- 锁定输入，防止玩家在敌人回合操作
    if self.boardInput_ then
        self.boardInput_:lock()
    end
    EventBus.emit("enemy_turn_start", { turn = self.turnCount_ })

    -- Hook: on_enemy_turn_start（敌人回合开始时）
    if self.mementoManager_ then
        local eValues = self.combatState_:getEnemy()
        self.mementoManager_:fireHook("on_enemy_turn_start", {
            enemyName    = self.enemyInstance_ and self.enemyInstance_.name or "enemy",
            enemyHP      = eValues.hp,
            skillCharges = self.enemyInstance_ and self.enemyInstance_.skillCharges or {},
        })
    end
end

--- 敌人回合按时间推进各阶段
---@param dt number
function TurnManager:tickEnemyTurn_(dt)
    self.enemyTurnTimer_ = self.enemyTurnTimer_ + dt

    -- 阶段 0 → 1: 等待 0.3s 后执行普通攻击
    if self.enemyTurnPhase_ == 0 and self.enemyTurnTimer_ >= 0.3 then
        self.enemyTurnPhase_ = 1
        self:enemyAttack_()
        return
    end

    -- 阶段 1 → 2: 等待 0.4s 后推进技能充能
    if self.enemyTurnPhase_ == 1 and self.enemyTurnTimer_ >= 0.7 then
        self.enemyTurnPhase_ = 2
        self:enemyChargeSkills_()
        return
    end

    -- 阶段 2 → 3: 等待 0.3s 后检查技能释放
    if self.enemyTurnPhase_ == 2 and self.enemyTurnTimer_ >= 1.0 then
        self.enemyTurnPhase_ = 3
        self:enemyUseSkills_()
        return
    end

    -- 阶段 3 → 结束: 等待 0.3s 后结束敌人回合
    if self.enemyTurnPhase_ == 3 and self.enemyTurnTimer_ >= 1.3 then
        self.enemyTurnPhase_ = 4
        self:endEnemyTurn_()
        return
    end
end

--- 敌人普通攻击
function TurnManager:enemyAttack_()
    local atk = 0
    if self.enemyInstance_ then
        atk = self.enemyInstance_:getAttackDamage()
    else
        local enemyStats = self.battleConfig_.enemy.stats or {}
        atk = enemyStats.ATK or 5
    end

    if atk > 0 then
        -- E02: 敌人攻击音效
        self:playSFX_(Config.SFX.ENEMY_ATTACK)
        -- 统一走 applyDamage（先扣盾再扣血）
        self.combatState_:applyDamage("player", atk, "enemy_attack")
    end

    EventBus.emit("enemy_attack", {
        damage = atk,
        turn = self.turnCount_,
    })

    print(string.format("[TurnManager] Enemy attacks for %g damage", atk))
end

--- 敌人技能充能
function TurnManager:enemyChargeSkills_()
    if self.enemyInstance_ then
        -- 使用 EnemyBase 的充能逻辑
        local readySkills = self.enemyInstance_:advanceCharges()
        if readySkills then
            -- E04: 技能充满警告音效（仅在技能就绪时播放）
            self:playSFX_(Config.SFX.SKILL_READY)
            print(string.format("[TurnManager] %g skill(s) ready!", #readySkills))
        end
        -- 同步 EnemyPanel UI
        if self.enemyPanel_ then
            -- 同步 EnemyBase 的 skillCharges 到 EnemyPanel
            for i = 1, #(self.enemyInstance_.skills or {}) do
                self:syncSkillChargeUI_(i)
            end
        end
    elseif self.enemyPanel_ then
        -- 回退：使用 EnemyPanel 的充能
        local readySkills = self.enemyPanel_.advanceSkillCharges()
        if readySkills then
            self:playSFX_(Config.SFX.SKILL_READY)
            print(string.format("[TurnManager] %g skill(s) ready!", #readySkills))
        end
    end
end

--- 同步 EnemyBase 充能状态到 EnemyPanel UI
---@param index number
function TurnManager:syncSkillChargeUI_(index)
    if not self.enemyPanel_ or not self.enemyInstance_ then return end
    local charges = self.enemyInstance_.skillCharges
    if not charges then return end

    local charge = charges[index] or 0
    self.enemyPanel_.setSkillCharge(index, charge)
end

--- 敌人技能释放
function TurnManager:enemyUseSkills_()
    if self.enemyInstance_ then
        -- 使用 EnemyBase 的技能逻辑
        for i, skill in ipairs(self.enemyInstance_.skills or {}) do
            if (self.enemyInstance_.skillCharges[i] or 0) >= skill.maxCharge then
                -- E05: 技能释放音效
                self:playSFX_(Config.SFX.SKILL_RELEASE)
                local effect = self.enemyInstance_:useSkill(i, self.combatState_)

                -- 同步 EnemyPanel UI（重置充能）
                if self.enemyPanel_ then
                    self.enemyPanel_.resetSkillCharge(i)
                end

                print(string.format("[TurnManager] Enemy uses skill: %s", skill.name))
                EventBus.emit("enemy_skill_used", {
                    skillIndex = i,
                    skill = skill,
                    effect = effect,
                    turn = self.turnCount_,
                })
            end
        end
    elseif self.enemyPanel_ and self.battleConfig_.enemy.skills then
        -- 回退：旧逻辑
        local charges = self.enemyPanel_.getSkillCharges()
        for i, skill in ipairs(self.battleConfig_.enemy.skills) do
            if (charges[i] or 0) >= skill.maxCharge then
                self:playSFX_(Config.SFX.SKILL_RELEASE)
                local dmg = skill.damage or 0
                if dmg > 0 then
                    self.combatState_:applyDamage("player", dmg, "enemy_skill_" .. skill.name)
                end
                self.enemyPanel_.resetSkillCharge(i)
                print(string.format("[TurnManager] Enemy uses skill: %s (damage: %g)", skill.name, dmg))
                EventBus.emit("enemy_skill_used", {
                    skillIndex = i,
                    skill = skill,
                    turn = self.turnCount_,
                })
            end
        end
    end
end

--- 结束敌人回合
function TurnManager:endEnemyTurn_()
    -- 检查玩家是否死亡
    local pValues = self.combatState_:getPlayer()
    if pValues.hp <= 0 then
        self:setState_(TurnManager.STATE_BATTLE_END)
        EventBus.emit("battle_end", { won = false, turns = self.turnCount_ })
        return
    end

    -- 玩家回合开始钩子——BuffSystem tick（中毒等 debuff 伤害 + 衰减）
    if self.buffSystem_ then
        self.buffSystem_:onTurnStart("player")
    end

    -- 玩家角色自身的回合开始钩子
    if self.playerInstance_ and self.playerInstance_.onTurnStart then
        self.playerInstance_:onTurnStart(self.combatState_)
    end

    -- 检查 tick 伤害是否击杀玩家
    local pAfterTick = self.combatState_:getPlayer()
    if pAfterTick.hp <= 0 then
        self:setState_(TurnManager.STATE_BATTLE_END)
        EventBus.emit("battle_end", { won = false, turns = self.turnCount_ })
        return
    end

    -- 回合结束钩子——玩家角色 buff 衰减等（仅处理非 tick 类 buff）
    if self.buffSystem_ then
        self.buffSystem_:onTurnEnd("player")
    end
    if self.playerInstance_ and self.playerInstance_.onTurnEnd then
        self.playerInstance_:onTurnEnd(self.combatState_)
    end

    -- Hook: on_enemy_turn_end（敌人回合结束后）
    if self.mementoManager_ then
        local eValues = self.combatState_:getEnemy()
        self.mementoManager_:fireHook("on_enemy_turn_end", {
            enemyName    = self.enemyInstance_ and self.enemyInstance_.name or "enemy",
            enemyHP      = eValues.hp,
            skillCharges = self.enemyInstance_ and self.enemyInstance_.skillCharges or {},
        })
    end

    -- 通知敌人回合结束（无论是否有纪念品级联，此事件都应触发）
    EventBus.emit("enemy_turn_end", { turn = self.turnCount_ })

    -- Hook: on_turn_start（玩家回合开始时）
    if self.mementoManager_ then
        local pv = self.combatState_:getPlayer()
        local ev = self.combatState_:getEnemy()
        self.mementoManager_:fireHook("on_turn_start", {
            turnNumber  = self.turnCount_ + 1,
            playerHP    = pv.hp,
            playerMaxHP = pv.maxHp,
            enemyHP     = ev.hp,
        })
    end

    -- 检查纪念品棋盘操作队列（如荆棘领域在受击时触发的消除）
    if BattleSceneManager.hasPendingMementoActions() then
        print("[TurnManager] Pending memento board actions, starting memento cascade")
        -- 进入 ANIMATING 状态，级联完毕后走 returnToPlayerAfterCascade_ 回到 PLAYER_INPUT
        self.returnToPlayerAfterCascade_ = true
        self:setState_(TurnManager.STATE_ANIMATING)
        BattleSceneManager.startMementoCascadeExternal()
        return
    end

    -- 回到玩家输入，解锁操作
    self:setState_(TurnManager.STATE_PLAYER_INPUT)
    if self.boardInput_ then
        self.boardInput_:unlock()
    end
end

-- ============================================================================
-- 玩家技能释放（外部调用）
-- ============================================================================

--- 设置棋盘引用（技能需要操作棋盘）
---@param board table Board 实例
function TurnManager:setBoard(board)
    self.board_ = board
end

--- 设置 BuffSystem 引用（用于回合开始时 debuff tick 结算）
---@param buffSystem table BuffSystem 实例
function TurnManager:setBuffSystem(buffSystem)
    self.buffSystem_ = buffSystem
end

--- 注入 MementoManager 引用
---@param mementoManager table MementoManager 实例
function TurnManager:setMementoManager(mementoManager)
    self.mementoManager_ = mementoManager
    print("[TurnManager] MementoManager injected")
end

--- 注入 Settlement 引用（用于 on_battle_start hook 属性回写）
---@param settlement table Settlement 实例
function TurnManager:setSettlement(settlement)
    self.settlement_ = settlement
    print("[TurnManager] Settlement injected")
end

--- 通知战斗开始（棋盘初始化完成、第一回合前调用）
--- Hook: on_battle_start
--- 1. 从 Settlement 获取真实属性值填入 playerStats
--- 2. 触发 hook，纪念品可修改 playerStats（如 glass_cannon ×2 ATK）
--- 3. 将修改后的属性值回写 Settlement 和 CombatState
---@param battleInfo table|nil 额外战斗信息 { enemyType, chapter }
function TurnManager:notifyBattleStart(battleInfo)
    if not self.mementoManager_ then return end

    local pValues = self.combatState_:getPlayer()

    -- 从 Settlement 获取真实属性值（ATK/MAG/DEF/FOCUS）
    local settlementStats = self.settlement_ and self.settlement_:getPlayerStats()
        or { ATK = 0, MAG = 0, DEF = 0, FOCUS = 0 }

    local playerStats = {
        HP       = pValues.hp,
        maxHP    = pValues.maxHp,
        ATK      = settlementStats.ATK,
        MAG      = settlementStats.MAG,
        DEF      = settlementStats.DEF,
        FOCUS    = settlementStats.FOCUS,
        ultMax   = pValues.maxUltCharge,
    }

    self.mementoManager_:resetBattleCounters()
    self.mementoManager_:fireHook("on_battle_start", {
        enemyName   = self.enemyInstance_ and self.enemyInstance_.name or "enemy",
        enemyType   = (battleInfo and battleInfo.enemyType) or "normal",
        chapter     = (battleInfo and battleInfo.chapter) or 1,
        playerStats = playerStats,
    })

    -- 回写 Settlement 缓存的属性（ATK/MAG/DEF/FOCUS）
    if self.settlement_ then
        self.settlement_:applyStatModifiers(playerStats)
    end

    -- 回写 CombatState 的 HP/maxHp（glass_cannon 会减半）
    if playerStats.HP ~= pValues.hp or playerStats.maxHP ~= pValues.maxHp then
        local newMaxHp = math.max(1, math.floor(playerStats.maxHP))
        local newHp    = math.max(1, math.floor(playerStats.HP))
        -- 确保 HP 不超过 maxHP
        if newHp > newMaxHp then newHp = newMaxHp end
        self.combatState_:getPlayer().maxHp = newMaxHp
        self.combatState_:getPlayer().hp    = newHp
        print(string.format("[TurnManager] on_battle_start: HP %g→%g, maxHP %g→%g",
            pValues.hp, newHp, pValues.maxHp, newMaxHp))
    end

    -- 回写 CombatState 的 maxUltCharge（ult_shard 会减少）
    if playerStats.ultMax and playerStats.ultMax ~= pValues.maxUltCharge then
        local oldUltMax = pValues.maxUltCharge
        local newUltMax = math.max(1, math.floor(playerStats.ultMax))
        self.combatState_:getPlayer().maxUltCharge = newUltMax
        print(string.format("[TurnManager] on_battle_start: ultMax %g→%g",
            oldUltMax, newUltMax))
        -- 通知 UI 同步 maxUltCharge 变化
        EventBus.emit("combat_value_changed", {
            target   = "player",
            field    = "maxUltCharge",
            oldValue = oldUltMax,
            newValue = newUltMax,
        })
    end

    print("[TurnManager] on_battle_start fired")
end

--- 玩家释放战技
--- 仅在 PLAYER_INPUT 状态下可调用
--- 技能执行后进入 ANIMATING 状态，等待 cascade 完成再切换到敌方回合
---@return boolean success 是否成功释放
function TurnManager:usePlayerBattleSkill()
    if self.state_ ~= TurnManager.STATE_PLAYER_INPUT then
        print("[TurnManager] Cannot use battle skill: not in PLAYER_INPUT state")
        return false
    end

    -- 禁魔检查：silence debuff 生效期间无法使用战技
    if self.buffSystem_ and self.buffSystem_:hasBuff("player", "silence") then
        local stacks = self.buffSystem_:getStacks("player", "silence")
        print(string.format("[TurnManager] Cannot use battle skill: SILENCED (%g turns remaining)", stacks))
        EventBus.emit("player_skill_blocked", { skillType = "battle", reason = "silence", remaining = stacks })
        return false
    end

    if not self.playerInstance_ or not self.playerInstance_.useBattleSkill then
        print("[TurnManager] No playerInstance or no useBattleSkill method")
        return false
    end

    -- Hook: on_battle_skill_activate（战技释放前）
    if self.mementoManager_ then
        local pValues = self.combatState_:getPlayer()
        self.mementoManager_:fireHook("on_battle_skill_activate", {
            skillName     = self.playerInstance_.name and (self.playerInstance_.name .. "_battle_skill") or "battle_skill",
            criticalValue = pValues.critical,
        })
    end

    -- 技能内部会根据会心等级判断实际充能需求，此处不再预检查
    local costTurn = self.playerInstance_:useBattleSkill(self.combatState_, self.board_)
    if not costTurn then
        return false
    end

    self:playSFX_(Config.SFX.SKILL_RELEASE)
    EventBus.emit("player_skill_used", { skillType = "battle" })

    -- Hook: on_battle_skill_settle（战技效果结算完毕后）
    if self.mementoManager_ then
        self.mementoManager_:fireHook("on_battle_skill_settle", {
            gemsAffected          = 0,  -- TODO: 从技能返回值获取
            specialGemsTriggered  = 0,
            totalDamage           = 0,
        })
    end

    -- 战技消耗回合：进入 ANIMATING 状态，等待级联流程
    self.turnCount_ = self.turnCount_ + 1
    self:setState_(TurnManager.STATE_ANIMATING)

    if self.boardInput_ then
        self.boardInput_:lock()
    end

    -- 通知 BattleSceneManager 启动技能级联（处理被标记的宝石）
    -- cascade 结束后会发射 board_settled → onBoardSettled_ → 敌方回合
    EventBus.emit("player_skill_cascade")

    return true
end

--- 玩家释放大绝
--- 仅在 PLAYER_INPUT 状态下可调用
---@return boolean success 是否成功释放
function TurnManager:usePlayerUltimate()
    if self.state_ ~= TurnManager.STATE_PLAYER_INPUT then
        print("[TurnManager] Cannot use ultimate: not in PLAYER_INPUT state")
        return false
    end

    -- 禁魔检查：silence debuff 生效期间无法使用大绝
    if self.buffSystem_ and self.buffSystem_:hasBuff("player", "silence") then
        local stacks = self.buffSystem_:getStacks("player", "silence")
        print(string.format("[TurnManager] Cannot use ultimate: SILENCED (%g turns remaining)", stacks))
        EventBus.emit("player_skill_blocked", { skillType = "ultimate", reason = "silence", remaining = stacks })
        return false
    end

    if not self.playerInstance_ or not self.playerInstance_.useUltimate then
        print("[TurnManager] No playerInstance or no useUltimate method")
        return false
    end

    local pValues = self.combatState_:getPlayer()
    if pValues.ultCharge < pValues.maxUltCharge then
        print("[TurnManager] Ultimate: charge not full")
        return false
    end

    -- Hook: on_ultimate_activate（大绝释放前）
    local ultContext = nil
    if self.mementoManager_ then
        local nanoLayers = 0
        if self.buffSystem_ then
            nanoLayers = self.buffSystem_:getStacks("player", "nanomachine")
        end
        ultContext = {
            nanoLayers   = nanoLayers,
            trueDamage   = 0,  -- 由角色技能内部计算
            destroyCount = 0,
        }
        local result = self.mementoManager_:fireHook("on_ultimate_activate", ultContext)
        if result and result.destroyCount then
            ultContext.destroyCount = result.destroyCount
        end
    end

    local used, result = self.playerInstance_:useUltimate(self.combatState_, self.board_)
    if not used then
        return false
    end

    self:playSFX_(Config.SFX.ULTIMATE_CAST)
    EventBus.emit("player_skill_used", { skillType = "ultimate", result = result })

    -- 大绝的真实伤害可能已经击杀敌人
    local eValues = self.combatState_:getEnemy()
    if eValues.hp <= 0 then
        self:setState_(TurnManager.STATE_BATTLE_END)
        EventBus.emit("battle_end", { won = true, turns = self.turnCount_ })
        return true
    end

    -- 大绝不消耗回合：设置标志 → 级联结束后返回 PLAYER_INPUT
    self.returnToPlayerAfterCascade_ = true
    self:setState_(TurnManager.STATE_ANIMATING)

    if self.boardInput_ then
        self.boardInput_:lock()
    end

    -- 复用 BattleSceneManager 的技能级联流程处理被标记的宝石
    EventBus.emit("player_skill_cascade")

    return true
end

return TurnManager
