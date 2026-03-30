-- ============================================================================
-- rogue_main.lua - 肉鸽系统入口
-- 事件选择 + 真实战斗 + 奖励流程
-- ============================================================================

local UI                  = require("urhox-libs/UI")
local EventBus            = require("Core.EventBus")
local RunManager          = require("Rogue.RunManager")
local EventPool           = require("Rogue.EventPool")
local RogueScreen         = require("UI.RogueScreen")
local RewardScreen        = require("UI.RewardScreen")
local ShopScreen          = require("UI.ShopScreen")

-- 战斗子系统
local EnemyData           = require("Data.EnemyData")
local Thelia              = require("Character.Thelia")
local BattleSceneManager  = require("Battle.BattleSceneManager")
local CombatState         = require("Battle.CombatState")
local BuffSystem          = require("Battle.BuffSystem")
local Settlement          = require("Battle.Settlement")
local TurnManager         = require("Battle.TurnManager")
local MementoManager      = require("Battle.MementoManager")
local BattleScreen        = require("UI.BattleScreen")
local BoardView           = require("UI.BoardView")
local BoardAnimator       = require("Animation.BoardAnimator")
local BattleAnimator      = require("Animation.BattleAnimator")
local CharacterPanel      = require("UI.CharacterPanel")
local EnemyPanel          = require("UI.EnemyPanel")

-- ============================================================================
-- 全局变量
-- ============================================================================

---@type table|nil
local uiRoot_ = nil
---@type table|nil
local runManager_ = nil
---@type table|nil
local currentScreen_ = nil  -- 当前显示的界面 widget（rogue/gameOver）

-- 战斗子系统实例
---@type table|nil
local combatState_ = nil
---@type table|nil
local buffSystem_ = nil
---@type table|nil
local settlement_ = nil
---@type table|nil
local turnManager_ = nil
---@type table|nil
local battleOverlay_ = nil
---@type table|nil
local mementoManager_ = nil

-- 界面标识
local SCREEN_ROGUE  = "rogue"
local SCREEN_BATTLE = "battle"
local SCREEN_REWARD = "reward"
local SCREEN_SHOP   = "shop"
local activeScreen_ = ""

-- 当前战斗是否为精英/Boss
local currentBattleIsElite_ = false
-- 当前战斗类型（"battle"/"elite"/"boss"）
local currentBattleType_ = "battle"
-- 金币奖励弹窗
---@type table|nil
local coinRewardPopup_ = nil
-- UI 音效
---@type Scene|nil
local uiScene_ = nil
---@type SoundSource|nil
local uiSoundSource_ = nil
-- 预加载音效资源
---@type table<string, Sound>
local uiSounds_ = {}

-- BGM 系统
---@type SoundSource|nil
local bgmSource_ = nil
---@type string
local currentBGM_ = ""
local BGM_GAIN = 0.18  -- BGM 音量（较低，不盖过音效）
local BGM_TRACKS = {
    exploration   = "audio/bgm/exploration.ogg",
    battle_normal = "audio/bgm/battle_normal.ogg",  -- 普通怪（史莱姆、食人花等）
    battle_elite  = "audio/bgm/battle_elite.ogg",   -- 精英怪
    battle_boss   = "audio/bgm/battle_boss.ogg",    -- Boss 战
}

--- 播放背景音乐（避免重复播放同一曲目）
---@param trackName string BGM_TRACKS 的键（exploration / battle）
local function PlayBGM_(trackName)
    if currentBGM_ == trackName then return end

    local path = BGM_TRACKS[trackName]
    if not path then return end

    local sound = cache:GetResource("Sound", path)
    if not sound then
        print("[BGM] Failed to load: " .. path)
        return
    end

    sound.looped = true

    if bgmSource_ then
        bgmSource_:Play(sound)
        bgmSource_.gain = BGM_GAIN
    end

    currentBGM_ = trackName
    print("[BGM] Now playing: " .. trackName)
end

--- 停止背景音乐
local function StopBGM_()
    if bgmSource_ then
        bgmSource_:Stop()
    end
    currentBGM_ = ""
end

--- 播放 UI 音效
---@param name string 音效名称（uiSounds_ 的键）
local function PlayUISound_(name)
    local snd = uiSounds_[name]
    if snd and uiSoundSource_ then
        uiSoundSource_:Play(snd)
    end
end

-- ============================================================================
-- 属性计算辅助
-- ============================================================================

--- 计算玩家当前有效属性（基础 + 商店加成 + 纪念品加成）
---@param snap table RunManager:getSnapshot()
---@return table effectiveStats { ATK, DEF, MAG, FOCUS }
---@return table bonuses { ATK, DEF, MAG } 总加成值（用于 UI 显示差值）
local function ComputeEffectiveStats_(snap)
    local theliaData = Thelia.getData()
    local base = {
        ATK   = theliaData.ATK,
        DEF   = theliaData.DEF,
        MAG   = theliaData.MAG,
        FOCUS = theliaData.FOCUS,
    }
    local bonuses = { ATK = 0, DEF = 0, MAG = 0 }

    -- 商店加成
    if snap.shopStatBoosts then
        for stat, value in pairs(snap.shopStatBoosts) do
            if bonuses[stat] then
                bonuses[stat] = bonuses[stat] + value
            end
        end
    end

    -- 纪念品加成
    for _, m in ipairs(snap.mementos) do
        local e = m.effect
        if e and e.type == "stat_boost" and e.stat ~= "HP" and e.value then
            if bonuses[e.stat] then
                bonuses[e.stat] = bonuses[e.stat] + e.value
            end
        end
    end

    local effective = {
        ATK   = base.ATK + bonuses.ATK,
        DEF   = base.DEF + bonuses.DEF,
        MAG   = base.MAG + bonuses.MAG,
        FOCUS = base.FOCUS,
    }
    return effective, bonuses
end

--- 将有效属性注入到 snapshot 中（供 UI 显示）
---@param snap table
local function EnrichSnapshotWithStats_(snap)
    local effective, bonuses = ComputeEffectiveStats_(snap)
    snap.effectiveStats = effective
    snap.statBonuses    = bonuses
end

-- ============================================================================
-- 生命周期
-- ============================================================================

function Start()
    graphics.windowTitle = "Roguelike Match-3 RPG"

    -- 初始化 UI 系统
    UI.Init({
        fonts = {
            { family = "sans", weights = {
                normal = "Fonts/MiSans-Regular.ttf",
            } }
        },
        scale = UI.Scale.DESIGN_RESOLUTION(1280, 720),
    })

    -- 创建 UI 根节点
    uiRoot_ = UI.Panel {
        id = "rogueRoot",
        width = "100%",
        height = "100%",
        backgroundColor = { 15, 18, 28, 255 },
    }
    UI.SetRoot(uiRoot_)

    -- 创建 RunManager
    runManager_ = RunManager.new({
        onStateChange = HandleStateChange,
        onBattleStart = HandleBattleStart,
        onDataUpdate  = HandleDataUpdate,
    })

    -- 创建 UI 音效场景
    uiScene_ = Scene()
    local sfxNode = uiScene_:CreateChild("UISfx")
    uiSoundSource_ = sfxNode:CreateComponent("SoundSource")
    uiSoundSource_.soundType = SOUND_EFFECT

    -- 预加载 UI 音效
    uiSounds_ = {
        cardFlip    = cache:GetResource("Sound", "audio/sfx/ui_card_flip.ogg"),
        click       = cache:GetResource("Sound", "audio/sfx/ui_button_click.ogg"),
        reward      = cache:GetResource("Sound", "audio/sfx/ui_reward_chime.ogg"),
        coin        = cache:GetResource("Sound", "audio/sfx/ui_coin_collect.ogg"),
        chapterClear = cache:GetResource("Sound", "audio/sfx/ui_chapter_clear.ogg"),
        gameOver    = cache:GetResource("Sound", "audio/sfx/ui_game_over.ogg"),
        fail        = cache:GetResource("Sound", "audio/sfx/common/board/b03_gem_swap_fail.ogg"),
        gameStart   = cache:GetResource("Sound", "audio/sfx/ui_game_start.ogg"),
    }

    -- 初始化 BGM 播放器
    local bgmNode = uiScene_:CreateChild("BGM")
    bgmSource_ = bgmNode:CreateComponent("SoundSource")
    bgmSource_.soundType = SOUND_MUSIC
    bgmSource_.gain = BGM_GAIN

    -- 订阅引擎事件
    SubscribeToEvent("Update", "HandleUpdate")

    -- 开始新 Run（必须在音效系统初始化之后）
    runManager_:startRun()
    PlayUISound_("gameStart")

    print("=== Rogue Mode Started ===")
end

function Stop()
    StopBGM_()
    bgmSource_ = nil
    TeardownBattle_()
    if coinRewardPopup_ then
        coinRewardPopup_:Destroy()
        coinRewardPopup_ = nil
    end
    RogueScreen.destroy()
    RewardScreen.destroy()
    ShopScreen.destroy()
    EventBus.clear()
    UI.Shutdown()
    uiSounds_ = {}
    uiSoundSource_ = nil
    uiScene_ = nil
    runManager_ = nil
    uiRoot_ = nil
    currentScreen_ = nil
end

-- ============================================================================
-- 状态变化回调
-- ============================================================================

--- RunManager 状态切换回调
---@param newState string
---@param oldState string
function HandleStateChange(newState, oldState)
    print(string.format("[RogueMain] State: %s -> %s", oldState or "nil", newState))

    if newState == RunManager.STATE_EVENT_SELECT then
        ShowRogueScreen_()

    elseif newState == RunManager.STATE_REWARD then
        local snap = runManager_:getSnapshot()
        ShowRewardScreen_(snap.rewardSource)

    elseif newState == RunManager.STATE_COIN_REWARD then
        ShowCoinRewardPopup_()

    elseif newState == RunManager.STATE_BATTLE then
        -- 战斗状态：由 HandleBattleStart 处理真实战斗启动
        print("[RogueMain] Entering battle state")

    elseif newState == RunManager.STATE_REST then
        -- 休息事件由 RunManager 内部处理 HP 恢复
        local snap = runManager_:getSnapshot()
        if activeScreen_ == SCREEN_ROGUE then
            RogueScreen.showRestResult(30, function()
                ShowRogueScreen_()
            end)
        end

    elseif newState == RunManager.STATE_RANDOM_EVENT then
        HandleRandomEvent_()

    elseif newState == RunManager.STATE_SHOP then
        ShowShopScreen_()

    elseif newState == RunManager.STATE_CHAPTER_CLEAR then
        HandleChapterClear_()

    elseif newState == RunManager.STATE_GAME_OVER then
        HandleGameOver_()
    end
end

--- 战斗开始回调 - 启动真实战斗
---@param enemyId string
---@param isEliteOrBoss boolean
---@param cardType string "battle"|"elite"|"boss"
function HandleBattleStart(enemyId, isEliteOrBoss, cardType)
    print(string.format("[RogueMain] Starting REAL battle: vs %s (type: %s)",
        enemyId, cardType or "battle"))
    currentBattleIsElite_ = isEliteOrBoss
    currentBattleType_ = cardType or "battle"
    StartBattle_(enemyId)
end

--- 数据更新回调
function HandleDataUpdate()
    if activeScreen_ == SCREEN_ROGUE then
        local snap = runManager_:getSnapshot()
        EnrichSnapshotWithStats_(snap)
        RogueScreen.refresh(snap)
    end
end

-- ============================================================================
-- 真实战斗系统
-- ============================================================================

--- 启动一场真实战斗
---@param enemyId string 敌人 id
function StartBattle_(enemyId)
    -- 清除肉鸽界面
    ClearCurrentScreen_()

    -- 根据战斗类型选择 BGM
    local bgmKey = "battle_normal"
    if currentBattleType_ == "boss" then
        bgmKey = "battle_boss"
    elseif currentBattleType_ == "elite" then
        bgmKey = "battle_elite"
    end
    PlayBGM_(bgmKey)

    -- 创建角色实例
    local playerInstance = Thelia.new()
    local enemyInstance  = EnemyData.create(enemyId)
    if not enemyInstance then
        print("[RogueMain] ERROR: Cannot create enemy: " .. enemyId)
        -- 回退到事件选择
        if runManager_ then runManager_:onBattleEnd(true, nil) end
        return
    end

    -- 同步 RunManager 的 HP 到玩家实例
    local snap = runManager_:getSnapshot()

    -- 构建 BattleConfig
    local playerConfig = playerInstance:toBattleConfig()
    -- 保留角色原始 maxHP，覆盖当前 HP 为 Run 中的实际血量
    playerConfig.stats.maxHP = playerConfig.stats.HP   -- 原始满血值作为上限
    playerConfig.stats.HP = snap.playerHp              -- 当前血量

    -- 应用 stat_boost 类纪念品的累积效果到 playerConfig
    for _, memento in ipairs(snap.mementos) do
        local e = memento.effect
        if e and e.type == "stat_boost" and e.stat and e.value then
            if e.stat == "HP" then
                -- HP 类 stat_boost 已由 RunManager.applyMementoEffect_ 处理 maxHp/playerHp
                -- 此处同步 maxHP 到 playerConfig（RunManager 的 maxHp 已包含加成）
                playerConfig.stats.maxHP = snap.maxHp
                playerConfig.stats.HP = snap.playerHp
            elseif playerConfig.stats[e.stat] then
                playerConfig.stats[e.stat] = playerConfig.stats[e.stat] + e.value
            end
        end
    end

    -- 应用商店购买的永久属性加成（ATK/DEF/MAG）
    if snap.shopStatBoosts then
        for stat, value in pairs(snap.shopStatBoosts) do
            if value > 0 and playerConfig.stats[stat] then
                playerConfig.stats[stat] = playerConfig.stats[stat] + value
            end
        end
    end

    local enemyConfig = enemyInstance:toBattleConfig()

    -- 获取章节背景
    local chapterConfig = EventPool.getChapterConfig(snap.chapter)
    local bgImage = chapterConfig and chapterConfig.background
        or "image/backgrounds/bg_jungle_day.png"

    local battleConfig = {
        player = playerConfig,
        enemy  = enemyConfig,
        playerInstance = playerInstance,
        enemyInstance  = enemyInstance,
        environment = {
            background  = bgImage,
            chapter     = snap.chapter,
            floor       = snap.consumed,
            totalFloors = snap.total,
            chapterName = snap.chapterName,
        },
        callbacks = {
            onBattleEnd = function(result)
                print("[RogueMain] BattleConfig callback: won=" .. tostring(result.won))
            end,
        },
    }

    -- 1. CombatState（数值层）
    combatState_ = CombatState.new(battleConfig.player, battleConfig.enemy)

    -- 2. BuffSystem
    buffSystem_ = BuffSystem.new(combatState_)
    if playerInstance.setBuffSystem then
        playerInstance:setBuffSystem(buffSystem_)
    end

    -- 3. BattleSceneManager（棋盘逻辑）
    local battle = BattleSceneManager.enterBattle(battleConfig)

    -- 4. BoardAnimator
    BoardAnimator.init(BoardView)

    -- 5. BoardView
    local boardWidget = BoardView.create(battle.board, battle.imageMap, battle.input)

    -- 6. CharacterPanel / EnemyPanel
    local charPanelWidget  = CharacterPanel.create(battleConfig.player, combatState_)
    local enemyPanelWidget = EnemyPanel.create(battleConfig.enemy, combatState_)

    -- 7. BattleScreen（三栏布局）
    local screenWidget = BattleScreen.create(battleConfig, boardWidget)
    BattleScreen.setCharacterPanel(charPanelWidget)
    BattleScreen.setEnemyPanel(enemyPanelWidget)
    BattleScreen.setMementos(snap.mementos)

    -- 8. 浮动数字覆盖层
    battleOverlay_ = UI.Panel {
        id = "battleOverlay",
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        pointerEvents = "none",
    }

    -- 挂载到 UI 根
    local battleRoot = UI.Panel {
        id = "battleRoot",
        width = "100%",
        height = "100%",
        backgroundColor = { 20, 22, 30, 255 },
        children = {
            screenWidget,
            battleOverlay_,
        },
    }
    uiRoot_:AddChild(battleRoot)
    currentScreen_ = battleRoot
    activeScreen_ = SCREEN_BATTLE

    -- 9. BattleAnimator
    BattleAnimator.init(battleOverlay_)

    -- 10. Settlement
    settlement_ = Settlement.new(combatState_, battleConfig)
    if playerInstance then
        settlement_:setP2References(playerInstance, buffSystem_)
    end
    settlement_:setEnemyInstance(enemyInstance)

    -- P3: 初始化 MementoManager 并注入到各子系统
    mementoManager_ = MementoManager.new()
    mementoManager_:setCombatState(combatState_)
    mementoManager_:setBuffSystem(buffSystem_)
    settlement_:setMementoManager(mementoManager_)
    combatState_:setMementoManager(mementoManager_)
    buffSystem_:setMementoManager(mementoManager_)

    -- 同步 RunManager 已装备的纪念品到 MementoManager
    if snap.mementos then
        for _, memento in ipairs(snap.mementos) do
            mementoManager_:equip(memento)
        end
    end

    -- 11. TurnManager
    turnManager_ = TurnManager.new(combatState_, EnemyPanel, battleConfig, battle.input)
    turnManager_:setBoard(battle.board)
    turnManager_:setBuffSystem(buffSystem_)
    turnManager_:setMementoManager(mementoManager_)
    turnManager_:setSettlement(settlement_)

    -- 通知战斗开始（重置计数器 + 触发 on_battle_start Hook）
    turnManager_:notifyBattleStart({
        enemyType = currentBattleIsElite_ and "elite" or "normal",
        chapter   = snap.chapter,
    })

    -- 11.5. 为敌怪实例注入外部依赖（buffSystem）
    if enemyInstance.setBuffSystem then
        enemyInstance:setBuffSystem(buffSystem_)
    end

    -- 12. 注册玩家技能回调
    CharacterPanel.setSkillCallback("battle", function()
        if not turnManager_ then return end
        local success = turnManager_:usePlayerBattleSkill()
        if not success then
            print("[RogueMain] Battle skill failed")
        end
    end)
    CharacterPanel.setSkillCallback("ultimate", function()
        if not turnManager_ then return end
        local success = turnManager_:usePlayerUltimate()
        if not success then
            print("[RogueMain] Ultimate failed")
        end
    end)

    -- 13. 监听战斗结束事件
    EventBus.on("battle_end", OnBattleEnd_)

    print(string.format("[RogueMain] Battle initialized: %s vs %s",
        battleConfig.player.id, battleConfig.enemy.id))
end

--- 战斗结束 EventBus 回调
---@param data table { won: boolean, turns: number }
function OnBattleEnd_(data)
    print(string.format("[RogueMain] Battle ended - won: %s, turns: %d",
        tostring(data.won), data.turns or 0))

    -- 延迟处理，让最后的动画播完
    battleEndTimer_ = 1.5
    battleEndResult_ = data
end

--- 战斗结束后的清理与流转
---@param won boolean
function FinishBattle_(won)
    -- 同步战斗后的玩家 HP 回 RunManager
    if combatState_ and runManager_ then
        local pValues = combatState_:getPlayer()
        runManager_.playerHp = math.floor(math.max(0, pValues.hp))
        runManager_.maxHp = math.floor(pValues.maxHp)
    end

    -- 拆除战斗子系统
    TeardownBattle_()

    -- 通知 RunManager 战斗结果
    if runManager_ then
        runManager_:onBattleEnd(won, nil)
    end
end

--- 拆除所有战斗子系统
function TeardownBattle_()
    -- 解绑战斗结束事件
    EventBus.off("battle_end", OnBattleEnd_)

    if mementoManager_ then
        mementoManager_:destroy()
        mementoManager_ = nil
    end
    if turnManager_ then
        turnManager_:destroy()
        turnManager_ = nil
    end
    if settlement_ then
        settlement_:destroy()
        settlement_ = nil
    end
    if buffSystem_ then
        buffSystem_:destroy()
        buffSystem_ = nil
    end
    combatState_ = nil
    BattleSceneManager.exitBattle()
    BattleAnimator.destroy()
    BoardAnimator.destroy()
    BoardView.destroy()
    CharacterPanel.destroy()
    EnemyPanel.destroy()
    BattleScreen.destroy()
    battleOverlay_ = nil

    -- 清除战斗 UI
    if currentScreen_ and activeScreen_ == SCREEN_BATTLE then
        currentScreen_:Destroy()
        currentScreen_ = nil
        activeScreen_ = ""
    end
end

-- ============================================================================
-- 界面切换
-- ============================================================================

--- 显示肉鸽事件选择界面
function ShowRogueScreen_()
    ClearCurrentScreen_()
    PlayBGM_("exploration")

    local snap = runManager_:getSnapshot()
    EnrichSnapshotWithStats_(snap)
    currentScreen_ = RogueScreen.create(snap, {
        onCardSelect = function(cardId)
            PlayUISound_("cardFlip")
            runManager_:selectCardById(cardId)
        end,
        onForgetWater = function(cardId)
            local success, reason = runManager_:useForgetWaterById(cardId)
            if success then
                PlayUISound_("click")
                local newSnap = runManager_:getSnapshot()
                EnrichSnapshotWithStats_(newSnap)
                RogueScreen.refresh(newSnap)
            else
                PlayUISound_("fail")
                print("[RogueMain] Forget water failed: " .. (reason or "unknown"))
            end
        end,
        onShopDismiss = function(cardId)
            PlayUISound_("click")
            runManager_.currentShopCardId = cardId
            runManager_:dismissShopCard()
        end,
    })

    uiRoot_:AddChild(currentScreen_)
    activeScreen_ = SCREEN_ROGUE
end

--- 显示纪念品奖励选择界面
---@param source string|nil 奖励来源："battle"(默认) / "shrine" / "event"
function ShowRewardScreen_(source)
    ClearCurrentScreen_()
    PlayUISound_("reward")
    local options = runManager_:generateRewardOptions()
    local snap = runManager_:getSnapshot()

    -- 根据来源定制标题
    source = source or "battle"
    local config = {}
    if source == "shrine" then
        config.title    = "神祠祝福"
        config.subtitle = "神祠赐予你一件纪念品，请选择"
    elseif source == "event" then
        config.title    = "意外收获"
        config.subtitle = "你获得了一件纪念品，请选择"
    else
        config.title    = "战斗胜利！"
        config.subtitle = "选择一件纪念品作为奖励"
    end

    local rewardWidget = RewardScreen.create(options, snap.mementos, snap.maxSlots, {
        onSelect = function(memento, discardIndex)
            PlayUISound_("reward")
            runManager_:selectReward(memento, discardIndex)
        end,
        onSkip = function()
            PlayUISound_("click")
            runManager_:skipReward()
        end,
    }, config)

    currentScreen_ = rewardWidget
    uiRoot_:AddChild(rewardWidget)
    activeScreen_ = SCREEN_REWARD
end

--- 显示商店界面
function ShowShopScreen_()
    ClearCurrentScreen_()
    PlayUISound_("click")

    local snap = runManager_:getSnapshot()
    local shopItems = runManager_.shopItems

    currentScreen_ = ShopScreen.create(shopItems, snap.coins, {
        onBuy = function(itemIndex)
            local success, message = runManager_:shopBuyItem(itemIndex)
            if success then
                PlayUISound_("coin")
            else
                PlayUISound_("fail")
            end
            -- 显示提示消息
            if message then
                ShopScreen.showMessage(message, success)
            end
            -- 刷新商店界面（更新金币、商品状态）
            local newSnap = runManager_:getSnapshot()
            ShopScreen.refresh(runManager_.shopItems, newSnap.coins)
        end,
        onLeave = function()
            PlayUISound_("click")
            runManager_:leaveShop()
        end,
    })

    uiRoot_:AddChild(currentScreen_)
    activeScreen_ = SCREEN_SHOP
end

--- 显示金币奖励弹窗（战斗胜利但未获得纪念品时）
function ShowCoinRewardPopup_()
    PlayUISound_("coin")
    local snap = runManager_:getSnapshot()
    local coinAmount = snap.lastCoinReward or 10
    local untilGuarantee = RunManager.MEMENTO_GUARANTEE - snap.battlesSinceLastMemento

    -- 半透明遮罩 + 居中弹窗
    local popup = UI.Panel {
        id = "coinRewardPopup",
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        backgroundColor = { 0, 0, 0, 160 },
        justifyContent = "center",
        alignItems = "center",
        children = {
            UI.Panel {
                width = 300,
                backgroundColor = { 30, 35, 50, 245 },
                borderRadius = 16,
                borderWidth = 1,
                borderColor = { 255, 200, 60, 180 },
                paddingTop = 28,
                paddingBottom = 22,
                paddingLeft = 24,
                paddingRight = 24,
                alignItems = "center",
                gap = 12,
                children = {
                    -- 标题
                    UI.Label {
                        text = "战斗胜利",
                        fontSize = 20,
                        color = { 255, 220, 80, 255 },
                        fontWeight = "bold",
                    },
                    -- 金币图标行
                    UI.Panel {
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 8,
                        marginTop = 4,
                        children = {
                            UI.Label {
                                text = "+" .. coinAmount,
                                fontSize = 32,
                                color = { 255, 200, 60, 255 },
                                fontWeight = "bold",
                            },
                            UI.Label {
                                text = "金币",
                                fontSize = 16,
                                color = { 200, 180, 120, 255 },
                            },
                        },
                    },
                    -- 提示文字
                    UI.Label {
                        text = untilGuarantee > 0
                            and string.format("再赢 %d 场必得纪念品", untilGuarantee)
                            or "下次战胜必得纪念品！",
                        fontSize = 11,
                        color = { 140, 140, 160, 200 },
                    },
                    -- 继续按钮
                    UI.Panel {
                        width = "100%",
                        height = 40,
                        marginTop = 6,
                        backgroundColor = { 255, 200, 60, 255 },
                        borderRadius = 10,
                        justifyContent = "center",
                        alignItems = "center",
                        cursor = "pointer",
                        onClick = function()
                            PlayUISound_("coin")
                            DismissCoinRewardPopup_()
                        end,
                        children = {
                            UI.Label {
                                text = "继续",
                                fontSize = 15,
                                color = { 30, 25, 10, 255 },
                                fontWeight = "bold",
                            },
                        },
                    },
                },
            },
        },
    }

    uiRoot_:AddChild(popup)
    activeScreen_ = SCREEN_ROGUE  -- 弹窗叠加在肉鸽界面概念上
    coinRewardPopup_ = popup
end

--- 关闭金币奖励弹窗并返回事件选择
function DismissCoinRewardPopup_()
    if coinRewardPopup_ then
        coinRewardPopup_:Destroy()
        coinRewardPopup_ = nil
    end
    -- 返回事件选择
    if runManager_ then
        runManager_:returnToEventSelect_()
    end
end

--- 清除当前界面
function ClearCurrentScreen_()
    if coinRewardPopup_ then
        coinRewardPopup_:Destroy()
        coinRewardPopup_ = nil
    end
    if currentScreen_ then
        currentScreen_:Destroy()
        currentScreen_ = nil
    end
    RogueScreen.destroy()
    RewardScreen.destroy()
    ShopScreen.destroy()
    activeScreen_ = ""
end

-- ============================================================================
-- 随机事件 / 章节通关 / 游戏结束
-- ============================================================================

--- 根据 choice 数据生成效果描述文本
---@param choice table
---@return string
function GetChoiceEffectDesc_(choice)
    local effect = choice.effect
    if effect == "gain_coins" then
        return string.format("(金币 +%d)", choice.value or 0)
    elseif effect == "lose_coins_gain_hp" then
        return string.format("(金币 -%d, HP +%d)", choice.coinCost or 0, choice.hpGain or 0)
    elseif effect == "lose_hp_gain_coins" then
        return string.format("(HP -%d, 金币 +%d)", choice.hpCost or 0, choice.coinGain or 0)
    elseif effect == "random_memento" then
        return "(获得纪念品三选一)"
    elseif effect == "nothing" then
        return "(无事发生)"
    end
    return ""
end

--- 判断选项是否因资源不足而禁用
---@param choice table
---@param snap table RunManager 快照
---@return boolean disabled
---@return string|nil reason
function IsChoiceDisabled_(choice, snap)
    if choice.effect == "lose_coins_gain_hp" then
        if snap.coins < (choice.coinCost or 0) then
            return true, string.format("金币不足 (需要 %d)", choice.coinCost)
        end
    end
    return false, nil
end

--- 处理随机事件（显示选项弹窗）
function HandleRandomEvent_()
    local card = runManager_.currentCard

    if not card or not card.eventData then
        runManager_:handleEventChoice(1)
        return
    end

    local snap = runManager_:getSnapshot()
    local evt = card.eventData
    local choiceWidgets = {}

    for i, choice in ipairs(evt.choices or {}) do
        local effectDesc = GetChoiceEffectDesc_(choice)
        local disabled, disabledReason = IsChoiceDisabled_(choice, snap)

        local bgColor = disabled
            and { 35, 35, 40, 200 }
            or  { 50, 55, 70, 230 }
        local textColor = disabled
            and { 100, 100, 110, 180 }
            or  { 220, 220, 230, 255 }
        local effectColor = disabled
            and { 80, 80, 90, 150 }
            or  { 160, 180, 220, 200 }

        choiceWidgets[#choiceWidgets + 1] = UI.Panel {
            width = "100%",
            paddingTop = 8,
            paddingBottom = 8,
            paddingLeft = 12,
            paddingRight = 12,
            backgroundColor = bgColor,
            borderRadius = 8,
            borderWidth = disabled and 1 or 0,
            borderColor = disabled and { 80, 40, 40, 150 } or { 0, 0, 0, 0 },
            justifyContent = "center",
            alignItems = "center",
            gap = 3,
            cursor = disabled and "default" or "pointer",
            onClick = function()
                if disabled then
                    PlayUISound_("fail")
                    return
                end
                PlayUISound_("click")
                local overlay = uiRoot_ and uiRoot_:FindById("eventOverlay")
                if overlay then overlay:Destroy() end
                runManager_:handleEventChoice(i)
            end,
            children = {
                -- 选项文字
                UI.Label {
                    text = choice.text,
                    fontSize = 13,
                    color = textColor,
                    fontWeight = "bold",
                },
                -- 效果描述
                UI.Label {
                    text = disabled and (effectDesc .. " " .. disabledReason) or effectDesc,
                    fontSize = 11,
                    color = effectColor,
                },
            },
        }
    end

    local eventOverlay = UI.Panel {
        id = "eventOverlay",
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        backgroundColor = { 0, 0, 0, 170 },
        justifyContent = "center",
        alignItems = "center",
        children = {
            UI.Panel {
                width = 340,
                backgroundColor = { 25, 30, 45, 245 },
                borderRadius = 14,
                borderWidth = 1,
                borderColor = { 60, 200, 220, 200 },
                paddingTop = 24,
                paddingBottom = 20,
                paddingLeft = 20,
                paddingRight = 20,
                alignItems = "center",
                gap = 12,
                children = {
                    UI.Label {
                        text = evt.name or "神秘事件",
                        fontSize = 18,
                        color = { 60, 200, 220, 255 },
                        fontWeight = "bold",
                    },
                    UI.Label {
                        text = evt.desc or "",
                        fontSize = 12,
                        color = { 180, 180, 190, 255 },
                        textAlign = "center",
                    },
                    UI.Panel {
                        width = "100%",
                        gap = 8,
                        marginTop = 6,
                        children = choiceWidgets,
                    },
                },
            },
        },
    }

    uiRoot_:AddChild(eventOverlay)
end

--- 处理章节通关（第1章即最终章，打赢 Boss 即通关游戏）
function HandleChapterClear_()
    PlayUISound_("chapterClear")
    local snap = runManager_:getSnapshot()

    if activeScreen_ == SCREEN_ROGUE and currentScreen_ then
        RogueScreen.showChapterClear(snap.chapter, snap.chapterName, function()
            PlayUISound_("click")
            HandleGameOver_()
        end)
    else
        ShowRogueScreen_()
        RogueScreen.showChapterClear(snap.chapter, snap.chapterName, function()
            PlayUISound_("click")
            HandleGameOver_()
        end)
    end
end

--- 处理游戏结束
function HandleGameOver_()
    ClearCurrentScreen_()
    StopBGM_()
    PlayUISound_("gameOver")

    local snap = runManager_:getSnapshot()

    local gameOverWidget = UI.Panel {
        id = "gameOverScreen",
        width = "100%",
        height = "100%",
        backgroundColor = { 10, 12, 20, 255 },
        justifyContent = "center",
        alignItems = "center",
        children = {
            UI.Panel {
                width = 360,
                backgroundColor = { 25, 28, 40, 240 },
                borderRadius = 16,
                borderWidth = 2,
                borderColor = { 100, 80, 160, 255 },
                paddingTop = 36,
                paddingBottom = 30,
                paddingLeft = 28,
                paddingRight = 28,
                alignItems = "center",
                gap = 16,
                children = {
                    UI.Label {
                        text = snap.chapter > 3
                            and "\u{901a}\u{5173}\u{ff01}"
                            or "\u{6e38}\u{620f}\u{7ed3}\u{675f}",
                        fontSize = 28,
                        color = snap.chapter > 3
                            and { 255, 220, 100, 255 }
                            or { 200, 80, 80, 255 },
                        fontWeight = "bold",
                    },
                    UI.Panel {
                        width = "100%",
                        gap = 6,
                        children = {
                            CreateStatRow_("\u{7ae0}\u{8282}\u{8fbe}\u{5230}", tostring(snap.chapter)),
                            CreateStatRow_("\u{6218}\u{6597}\u{80dc}\u{5229}", tostring(snap.battlesWon)),
                            CreateStatRow_("\u{91d1}\u{5e01}\u{83b7}\u{5f97}", tostring(snap.coins)),
                            CreateStatRow_("\u{7eaa}\u{5ff5}\u{54c1}", tostring(#snap.mementos)),
                        },
                    },
                    UI.Panel {
                        width = "100%",
                        height = 42,
                        marginTop = 8,
                        backgroundColor = { 80, 60, 160, 255 },
                        borderRadius = 10,
                        justifyContent = "center",
                        alignItems = "center",
                        cursor = "pointer",
                        onClick = function()
                            PlayUISound_("click")
                            local go = uiRoot_ and uiRoot_:FindById("gameOverScreen")
                            if go then go:Destroy() end
                            runManager_:startRun()
                        end,
                        children = {
                            UI.Label {
                                text = "\u{518d}\u{6765}\u{4e00}\u{5c40}",
                                fontSize = 16,
                                color = { 255, 255, 255, 255 },
                                fontWeight = "bold",
                            },
                        },
                    },
                },
            },
        },
    }

    uiRoot_:AddChild(gameOverWidget)
    currentScreen_ = gameOverWidget
end

--- 创建统计行
---@param label string
---@param value string
---@return table widget
function CreateStatRow_(label, value)
    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "space-between",
        paddingLeft = 8,
        paddingRight = 8,
        children = {
            UI.Label {
                text = label,
                fontSize = 13,
                color = { 160, 160, 170, 255 },
            },
            UI.Label {
                text = value,
                fontSize = 13,
                color = { 220, 220, 230, 255 },
                fontWeight = "bold",
            },
        },
    }
end

-- ============================================================================
-- 主循环
-- ============================================================================

---@type number
battleEndTimer_ = -1
---@type table|nil
battleEndResult_ = nil

---@param eventType string
---@param eventData UpdateEventData
function HandleUpdate(eventType, eventData)
    local dt = eventData["TimeStep"]:GetFloat()

    -- 驱动商店消息计时器
    if activeScreen_ == SCREEN_SHOP then
        ShopScreen.tick(dt)
    end

    -- 驱动战斗子系统（仅在战斗中）
    if activeScreen_ == SCREEN_BATTLE then
        BattleSceneManager.tick(dt)

        if turnManager_ then
            turnManager_:tick(dt)
        end

        BattleAnimator.tick(dt)

        BoardView.tick(dt)
    end

    -- 战斗结束延迟处理
    if battleEndTimer_ > 0 then
        battleEndTimer_ = battleEndTimer_ - dt
        if battleEndTimer_ <= 0 then
            battleEndTimer_ = -1
            local result = battleEndResult_
            battleEndResult_ = nil
            if result then
                FinishBattle_(result.won)
            end
        end
    end
end
