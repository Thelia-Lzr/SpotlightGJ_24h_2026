-- ============================================================================
-- UI/EnemyPanel.lua - 右栏敌机角色面板
-- 显示属性、HP条、护盾条、敌人立绘、技能充能
-- 响应 combat_value_changed 事件实时更新
-- ============================================================================

local UI            = require("urhox-libs/UI")
local Config        = require("Core.Config")
local EventBus      = require("Core.EventBus")
local SkillTooltip  = require("UI.SkillTooltip")

local EnemyPanel = {}

---@type table|nil
local root_ = nil
---@type table|nil
local hpBar_ = nil
---@type table|nil
local hpLabel_ = nil
---@type table|nil
local shieldBar_ = nil
---@type table|nil
local shieldRow_ = nil
---@type table|nil
local shieldLabel_ = nil
---@type table|nil
local portrait_ = nil
---@type table|nil
local atkLabel_ = nil
---@type table|nil
local nameLabel_ = nil

-- 技能充能 UI 引用
---@type table[]
local skillWidgets_ = {}

-- Buff 显示 UI 引用
---@type table|nil
local buffSection_ = nil
---@type table<string, table> buffId → { wrapper, container, stacksLabel }
local buffWidgets_ = {}
---@type table<string, boolean>
local visibleBuffs_ = {}

-- 反制进度 UI 引用（岩石护体）
---@type table|nil
local counterProgressSection_ = nil
---@type table|nil
local counterProgressBar_ = nil
---@type table|nil
local counterProgressLabel_ = nil
---@type number
local counterThreshold_ = 0

-- 反制进度 UI 引用（禁魔）
---@type table|nil
local silenceCounterSection_ = nil
---@type table|nil
local silenceCounterBar_ = nil
---@type table|nil
local silenceCounterLabel_ = nil
---@type number
local silenceCounterThreshold_ = 0

-- 反制进度 UI 引用（缠绕）
---@type table|nil
local entangleCounterSection_ = nil
---@type table|nil
local entangleCounterBar_ = nil
---@type table|nil
local entangleCounterLabel_ = nil
---@type number
local entangleCounterThreshold_ = 0

-- 缓存
local enemyConfig_ = nil
local maxHp_ = 60
local currentPortraitStage_ = 1

-- 技能充能状态（运行时数据）
local skillCharges_ = {}

-- ============================================================================
-- Buff 显示配置
-- ============================================================================

local BUFF_DISPLAY = {
    rock_body = {
        icon        = "🪨",
        name        = "岩石护体",
        desc        = "每层减少受到的伤害1点(可无限叠加)，消除反制宝石可削减层数",
        tipColor    = { 180, 160, 120, 230 },
        color       = { 180, 160, 120, 255 },
        bgColor     = { 100, 80, 50, 60 },
        borderColor = { 150, 130, 90, 120 },
        positive    = true,
    },
}

local BUFF_DISPLAY_DEFAULT = {
    icon        = "◆",
    name        = "未知",
    desc        = "",
    tipColor    = { 200, 200, 200, 230 },
    color       = { 200, 200, 200, 255 },
    bgColor     = { 80, 80, 80, 60 },
    borderColor = { 120, 120, 120, 120 },
    positive    = true,
}

-- ============================================================================
-- 内部工具
-- ============================================================================

--- 格式化 HP 文本（处理 math.huge）
---@param hp number
---@param maxHp number
---@return string
local function formatHpText(hp, maxHp)
    if maxHp == math.huge or hp == math.huge then
        return "∞"
    end
    return string.format("%d/%d", math.max(0, math.floor(hp)), math.floor(maxHp))
end

--- 计算 HP 百分比（处理 math.huge）
---@param hp number
---@param maxHp number
---@return number 0~1
local function getHpPct(hp, maxHp)
    if maxHp == math.huge then return 1.0 end
    return math.max(0, math.min(1, hp / maxHp))
end

--- 根据 HP 百分比返回立绘阶段（1/2/3）
---@param hp number
---@param maxHp number
---@return number
local function getPortraitStage(hp, maxHp)
    local pct = getHpPct(hp, maxHp)
    if pct > 0.6 then return 1
    elseif pct > 0.3 then return 2
    else return 3
    end
end

--- 根据 HP 百分比返回血条颜色
---@param pct number
---@return table
local function getHpColor(pct)
    if pct > 0.6 then
        return { 76, 175, 80, 255 }
    elseif pct > 0.3 then
        return { 255, 152, 0, 255 }
    else
        return { 244, 67, 54, 255 }
    end
end

-- ============================================================================
-- 公开 API
-- ============================================================================

--- 创建敌人面板
---@param enemyData table BattleConfig.enemy
---@param combatState table CombatState 实例
---@return table root widget
function EnemyPanel.create(enemyData, combatState)
    enemyConfig_ = enemyData
    local stats = enemyData.stats or {}
    maxHp_ = stats.maxHP or stats.HP or 60

    local eValues = combatState:getEnemy()
    currentPortraitStage_ = getPortraitStage(eValues.hp, maxHp_)

    local hpPct = getHpPct(eValues.hp, maxHp_)

    -- 初始化技能充能
    skillCharges_ = {}
    if enemyData.skills then
        for i, skill in ipairs(enemyData.skills) do
            skillCharges_[i] = 0
        end
    end

    -- 构建技能充能 UI
    local skillChildren = {}
    skillWidgets_ = {}
    if enemyData.skills then
        for i, skill in ipairs(enemyData.skills) do
            local chargeText = string.format("%d/%d", skillCharges_[i] or 0, skill.maxCharge)
            local skillWidget = UI.Panel {
                id = "enemySkill_" .. i,
                alignItems = "center",
                gap = 2,
                children = {
                    -- 充能进度环（简化为进度条）
                    UI.Panel {
                        width = 36,
                        height = 36,
                        borderRadius = 18,
                        backgroundColor = { 40, 40, 50, 200 },
                        borderWidth = 2,
                        borderColor = { 100, 80, 130, 200 },
                        justifyContent = "center",
                        alignItems = "center",
                        children = {
                            UI.Label {
                                id = "skillCharge_" .. i,
                                text = chargeText,
                                fontSize = 9,
                                color = { 200, 180, 255, 255 },
                                textAlign = "center",
                            },
                        },
                    },
                    -- 技能名
                    UI.Label {
                        text = skill.name or "???",
                        fontSize = 8,
                        color = { 180, 160, 200, 200 },
                        textAlign = "center",
                    },
                },
            }

            -- 用 SkillTooltip 包裹（多行结构化提示 + 富文本详情）
            local tipTitle = skill.name or "???"
            local tipDesc  = skill.desc or ""
            local detParts = { string.format("充能: %d回合", math.floor(skill.maxCharge)) }

            -- 富文本详情
            local richDesc = {}
            if skill.damage and skill.damage > 0 then
                richDesc[#richDesc + 1] = {
                    text = string.format("造成 %d 点伤害", math.floor(skill.damage)),
                    color = { 255, 100, 100, 230 },
                }
            elseif skill.damage == 0 then
                richDesc[#richDesc + 1] = {
                    text = "不造成伤害",
                    color = { 160, 170, 190, 180 },
                }
            end

            local wrapped = SkillTooltip {
                id = "enemySkillTooltip_" .. i,
                title = tipTitle,
                desc = tipDesc,
                richDesc = (#richDesc > 0) and richDesc or nil,
                details = table.concat(detParts, " | "),
                delay = 0.2,
                maxWidth = 220,
                children = { skillWidget },
            }

            skillChildren[#skillChildren + 1] = wrapped
            skillWidgets_[i] = {
                root = skillWidget,
                chargeLabel = nil,  -- FindById after mount
            }
        end
    end

    root_ = UI.Panel {
        id = "enemyPanel",
        width = "100%",
        height = "100%",
        flexDirection = "column",
        alignItems = "center",
        paddingTop = 4,
        paddingBottom = 2,
        paddingLeft = 2,
        paddingRight = 2,
        gap = 2,
        children = {
            -- 敌人名称
            UI.Label {
                id = "enemyName",
                text = enemyData.name or enemyData.id or "???",
                fontSize = 12,
                color = { 255, 200, 200, 230 },
                textAlign = "center",
                fontWeight = "bold",
            },

            -- 属性面板（仅 ATK）
            UI.Panel {
                id = "enemyStats",
                flexShrink = 1,
                backgroundColor = { 0, 0, 0, 100 },
                borderRadius = 6,
                paddingTop = 2,
                paddingBottom = 2,
                paddingLeft = 6,
                paddingRight = 6,
                children = {
                    UI.Label {
                        id = "enemyAtkLabel",
                        text = "ATK:" .. (stats.ATK or 0),
                        fontSize = 11,
                        color = { 255, 120, 100, 255 },
                    },
                },
            },

            -- HP 条
            UI.Panel {
                id = "enemyHpSection",
                width = "90%",
                flexDirection = "column",
                flexShrink = 1,
                gap = 1,
                children = {
                    UI.Panel {
                        width = "100%",
                        height = 10,
                        backgroundColor = { 40, 40, 40, 200 },
                        borderRadius = 5,
                        overflow = "hidden",
                        children = {
                            UI.Panel {
                                id = "enemyHpBar",
                                width = string.format("%.1f%%", hpPct * 100),
                                height = "100%",
                                backgroundColor = getHpColor(hpPct),
                                borderRadius = 5,
                            },
                        },
                    },
                    UI.Label {
                        id = "enemyHpLabel",
                        text = formatHpText(eValues.hp, maxHp_),
                        fontSize = 10,
                        color = { 220, 220, 220, 200 },
                        textAlign = "center",
                    },
                },
            },

            -- 护盾条（初始隐藏）
            UI.Panel {
                id = "enemyShieldRow",
                width = "90%",
                flexDirection = "column",
                flexShrink = 1,
                gap = 1,
                visible = eValues.shield > 0,
                children = {
                    UI.Panel {
                        width = "100%",
                        height = 8,
                        backgroundColor = { 30, 50, 80, 200 },
                        borderRadius = 4,
                        overflow = "hidden",
                        children = {
                            UI.Panel {
                                id = "enemyShieldBar",
                                width = "0%",
                                height = "100%",
                                backgroundColor = { 70, 140, 230, 220 },
                                borderRadius = 4,
                            },
                        },
                    },
                    UI.Label {
                        id = "enemyShieldLabel",
                        text = string.format("Shield: %d", math.floor(eValues.shield)),
                        fontSize = 9,
                        color = { 130, 180, 255, 200 },
                        textAlign = "center",
                    },
                },
            },

            -- Buff 显示区（初始隐藏，动态添加 buff widget）
            UI.Panel {
                id = "enemyBuffSection",
                width = "90%",
                flexDirection = "row",
                flexWrap = "wrap",
                justifyContent = "center",
                alignItems = "center",
                flexShrink = 1,
                gap = 3,
                visible = false,
            },

            -- 反制进度条：岩石护体（仅石像等有 counterPerLayer 的敌人显示）
            UI.Panel {
                id = "enemyCounterProgressSection",
                width = "90%",
                flexDirection = "column",
                flexShrink = 1,
                gap = 1,
                visible = false,
                children = {
                    UI.Label {
                        id = "enemyCounterProgressTitle",
                        text = "⛏ 岩石护体反制",
                        fontSize = 9,
                        color = { 180, 160, 120, 200 },
                        textAlign = "center",
                    },
                    UI.Panel {
                        width = "100%",
                        height = 8,
                        backgroundColor = { 40, 35, 30, 200 },
                        borderRadius = 4,
                        overflow = "hidden",
                        children = {
                            UI.Panel {
                                id = "enemyCounterProgressBar",
                                width = "0%",
                                height = "100%",
                                backgroundColor = { 200, 170, 100, 220 },
                                borderRadius = 4,
                            },
                        },
                    },
                    UI.Label {
                        id = "enemyCounterProgressLabel",
                        text = "0/5",
                        fontSize = 9,
                        color = { 180, 160, 120, 180 },
                        textAlign = "center",
                    },
                },
            },

            -- 反制进度条：禁魔（仅禁魔石像有 counterSilenceThreshold 时显示）
            UI.Panel {
                id = "enemySilenceCounterSection",
                width = "90%",
                flexDirection = "column",
                flexShrink = 1,
                gap = 1,
                visible = false,
                children = {
                    UI.Label {
                        id = "enemySilenceCounterTitle",
                        text = "🔮 禁魔反制",
                        fontSize = 9,
                        color = { 160, 140, 200, 200 },
                        textAlign = "center",
                    },
                    UI.Panel {
                        width = "100%",
                        height = 8,
                        backgroundColor = { 35, 30, 50, 200 },
                        borderRadius = 4,
                        overflow = "hidden",
                        children = {
                            UI.Panel {
                                id = "enemySilenceCounterBar",
                                width = "0%",
                                height = "100%",
                                backgroundColor = { 160, 120, 220, 220 },
                                borderRadius = 4,
                            },
                        },
                    },
                    UI.Label {
                        id = "enemySilenceCounterLabel",
                        text = "0/5",
                        fontSize = 9,
                        color = { 160, 140, 200, 180 },
                        textAlign = "center",
                    },
                },
            },

            -- 反制进度条：缠绕（仅食人花有 counterPerLayer 且是缠绕型时显示）
            UI.Panel {
                id = "enemyEntangleCounterSection",
                width = "90%",
                flexDirection = "column",
                flexShrink = 1,
                gap = 1,
                visible = false,
                children = {
                    UI.Label {
                        id = "enemyEntangleCounterTitle",
                        text = "🌿 反制缠绕",
                        fontSize = 9,
                        color = { 100, 200, 80, 200 },
                        textAlign = "center",
                    },
                    UI.Panel {
                        width = "100%",
                        height = 8,
                        backgroundColor = { 30, 50, 25, 200 },
                        borderRadius = 4,
                        overflow = "hidden",
                        children = {
                            UI.Panel {
                                id = "enemyEntangleCounterBar",
                                width = "0%",
                                height = "100%",
                                backgroundColor = { 100, 200, 80, 220 },
                                borderRadius = 4,
                            },
                        },
                    },
                    UI.Label {
                        id = "enemyEntangleCounterLabel",
                        text = "0/4",
                        fontSize = 9,
                        color = { 100, 200, 80, 180 },
                        textAlign = "center",
                    },
                },
            },

            -- 敌人立绘（cover 模式填满容器，避免 contain 平铺伪影）
            -- flexShrink=0 + minHeight 保证立绘不被挤出面板
            UI.Panel {
                id = "enemyPortraitContainer",
                flex = 1,
                flexShrink = 0,
                minHeight = 80,
                width = "100%",
                justifyContent = "center",
                alignItems = "center",
                overflow = "hidden",
                children = {
                    UI.Panel {
                        id = "enemyPortrait",
                        width = "100%",
                        height = "100%",
                        backgroundImage = enemyData.portraits and enemyData.portraits[currentPortraitStage_] or "",
                        backgroundFit = "cover",
                    },
                },
            },

            -- 技能充能区
            (#skillChildren > 0) and UI.Panel {
                id = "enemySkillArea",
                flexDirection = "row",
                justifyContent = "center",
                flexShrink = 1,
                gap = 6,
                paddingTop = 2,
                paddingBottom = 2,
                children = skillChildren,
            } or nil,
        },
    }

    -- 缓存引用
    hpBar_       = root_:FindById("enemyHpBar")
    hpLabel_     = root_:FindById("enemyHpLabel")
    shieldBar_   = root_:FindById("enemyShieldBar")
    shieldRow_   = root_:FindById("enemyShieldRow")
    shieldLabel_ = root_:FindById("enemyShieldLabel")
    portrait_    = root_:FindById("enemyPortrait")
    atkLabel_    = root_:FindById("enemyAtkLabel")
    nameLabel_   = root_:FindById("enemyName")
    buffSection_ = root_:FindById("enemyBuffSection")

    -- 反制进度引用（岩石护体）
    counterProgressSection_ = root_:FindById("enemyCounterProgressSection")
    counterProgressBar_     = root_:FindById("enemyCounterProgressBar")
    counterProgressLabel_   = root_:FindById("enemyCounterProgressLabel")

    -- 反制进度引用（禁魔）
    silenceCounterSection_ = root_:FindById("enemySilenceCounterSection")
    silenceCounterBar_     = root_:FindById("enemySilenceCounterBar")
    silenceCounterLabel_   = root_:FindById("enemySilenceCounterLabel")

    -- 反制进度引用（缠绕）
    entangleCounterSection_ = root_:FindById("enemyEntangleCounterSection")
    entangleCounterBar_     = root_:FindById("enemyEntangleCounterBar")
    entangleCounterLabel_   = root_:FindById("enemyEntangleCounterLabel")

    -- 记录反制阈值（初始隐藏，只在有岩石护体/禁魔 buff 时才显示）
    counterThreshold_ = enemyData.counterPerLayer or enemyData.counterPerRockLayer or 0
    if counterProgressLabel_ and counterThreshold_ > 0 then
        counterProgressLabel_:SetStyle({
            text = string.format("0/%d", counterThreshold_),
        })
    end

    silenceCounterThreshold_ = enemyData.counterSilenceThreshold or 0
    if silenceCounterLabel_ and silenceCounterThreshold_ > 0 then
        silenceCounterLabel_:SetStyle({
            text = string.format("0/%d", silenceCounterThreshold_),
        })
    end

    -- 缠绕反制阈值（食人花的 counterPerLayer 用于缠绕反制）
    -- 注意：食人花的 counterPerLayer 同时用于岩石护体和缠绕，这里区分
    -- 如果敌人没有 counterPerRockLayer（不是石像系），counterPerLayer 用于缠绕
    entangleCounterThreshold_ = 0
    if enemyData.counterPerLayer and not enemyData.counterPerRockLayer then
        entangleCounterThreshold_ = enemyData.counterPerLayer
    end
    if entangleCounterLabel_ and entangleCounterThreshold_ > 0 then
        entangleCounterLabel_:SetStyle({
            text = string.format("0/%d", entangleCounterThreshold_),
        })
    end

    -- 缓存技能充能 label 引用
    for i = 1, #skillWidgets_ do
        skillWidgets_[i].chargeLabel = root_:FindById("skillCharge_" .. i)
    end

    -- 监听事件
    EventBus.on("combat_value_changed", EnemyPanel.onValueChanged_)
    EventBus.on("buff_changed", EnemyPanel.onBuffChanged_)
    EventBus.on("buff_changed", EnemyPanel.onPlayerBuffChanged_)
    EventBus.on("buff_expired", EnemyPanel.onBuffExpired_)
    EventBus.on("buff_expired", EnemyPanel.onPlayerBuffExpired_)
    EventBus.on("counter_progress_changed", EnemyPanel.onCounterProgressChanged_)

    return root_
end

--- 销毁
function EnemyPanel.destroy()
    EventBus.off("combat_value_changed", EnemyPanel.onValueChanged_)
    EventBus.off("buff_changed", EnemyPanel.onBuffChanged_)
    EventBus.off("buff_changed", EnemyPanel.onPlayerBuffChanged_)
    EventBus.off("buff_expired", EnemyPanel.onBuffExpired_)
    EventBus.off("buff_expired", EnemyPanel.onPlayerBuffExpired_)
    EventBus.off("counter_progress_changed", EnemyPanel.onCounterProgressChanged_)
    root_ = nil
    hpBar_ = nil
    hpLabel_ = nil
    shieldBar_ = nil
    shieldRow_ = nil
    shieldLabel_ = nil
    portrait_ = nil
    atkLabel_ = nil
    nameLabel_ = nil
    buffSection_ = nil
    buffWidgets_ = {}
    visibleBuffs_ = {}
    counterProgressSection_ = nil
    counterProgressBar_ = nil
    counterProgressLabel_ = nil
    counterThreshold_ = 0
    silenceCounterSection_ = nil
    silenceCounterBar_ = nil
    silenceCounterLabel_ = nil
    silenceCounterThreshold_ = 0
    entangleCounterSection_ = nil
    entangleCounterBar_ = nil
    entangleCounterLabel_ = nil
    entangleCounterThreshold_ = 0
    skillWidgets_ = {}
    skillCharges_ = {}
end

--- 推进所有技能充能 +1
---@return table|nil 充满的技能列表 { { index, skill } }
function EnemyPanel.advanceSkillCharges()
    if not enemyConfig_ or not enemyConfig_.skills then return nil end

    local ready = {}
    for i, skill in ipairs(enemyConfig_.skills) do
        skillCharges_[i] = (skillCharges_[i] or 0) + 1
        if skillCharges_[i] >= skill.maxCharge then
            ready[#ready + 1] = { index = i, skill = skill }
        end
        EnemyPanel.updateSkillChargeUI_(i)
    end
    return #ready > 0 and ready or nil
end

--- 重置指定技能的充能
---@param index number
function EnemyPanel.resetSkillCharge(index)
    skillCharges_[index] = 0
    EnemyPanel.updateSkillChargeUI_(index)
end

--- 设置指定技能的充能值（由 TurnManager 同步 EnemyBase 状态时调用）
---@param index number
---@param value number
function EnemyPanel.setSkillCharge(index, value)
    skillCharges_[index] = value
    EnemyPanel.updateSkillChargeUI_(index)
end

--- 获取技能充能状态
---@return table
function EnemyPanel.getSkillCharges()
    return skillCharges_
end

-- ============================================================================
-- 事件处理
-- ============================================================================

function EnemyPanel.onValueChanged_(data)
    if data.target ~= "enemy" then return end

    if data.field == "hp" then
        EnemyPanel.updateHp_(data.newValue, data.oldValue)
    elseif data.field == "shield" then
        EnemyPanel.updateShield_(data.newValue)
    end
end

--- 更新 HP 显示
---@param hp number
---@param oldHp number|nil
function EnemyPanel.updateHp_(hp, oldHp)
    local pct = getHpPct(hp, maxHp_)

    if hpBar_ then
        hpBar_:SetStyle({
            width = string.format("%.1f%%", pct * 100),
            backgroundColor = getHpColor(pct),
        })
    end

    if hpLabel_ then
        hpLabel_:SetStyle({ text = formatHpText(hp, maxHp_) })
    end

    -- 立绘阶段切换
    local newStage = getPortraitStage(hp, maxHp_)
    if newStage ~= currentPortraitStage_ and portrait_ and enemyConfig_ and enemyConfig_.portraits then
        currentPortraitStage_ = newStage
        portrait_:SetStyle({ backgroundImage = enemyConfig_.portraits[newStage] })
        portrait_:Animate({
            keyframes = {
                [0]   = { opacity = 0.3 },
                [0.5] = { opacity = 1 },
                [1]   = { opacity = 1 },
            },
            duration = 0.3,
            easing = "easeOut",
        })
    end

    -- 受击面板抖动 + 音效（仅掉血时触发）
    if oldHp and hp < oldHp and root_ then
        local BoardAnimator = require("Animation.BoardAnimator")
        BoardAnimator.playSFX(Config.SFX.TAKE_DAMAGE)
        root_:Animate({
            keyframes = {
                [0]    = { translateX = 0 },
                [0.15] = { translateX = 4 },
                [0.35] = { translateX = -4 },
                [0.55] = { translateX = 3 },
                [0.75] = { translateX = -1 },
                [1]    = { translateX = 0 },
            },
            duration = 0.2,
            easing = "linear",
        })
    end
end

--- 更新护盾显示
function EnemyPanel.updateShield_(shield)
    if shieldRow_ then
        shieldRow_:SetStyle({ visible = shield > 0 })
    end
    if shieldBar_ then
        local pct = math.min(1, shield / 50)
        shieldBar_:SetStyle({ width = string.format("%.1f%%", pct * 100) })
    end
    if shieldLabel_ then
        shieldLabel_:SetStyle({ text = string.format("Shield: %d", math.floor(shield)) })
    end
end

--- 获取粒子飞行目标位置（敌人立绘的绝对坐标中心）
--- 需要在 UI 布局完成后调用（至少一帧后）
---@return table positions { portrait={x,y} }
function EnemyPanel.getTargetPositions()
    local positions = {}

    -- 敌人立绘中心（用于 ATTACK / ENEMY_TOKEN / nanomachine 粒子）
    if portrait_ and portrait_.GetAbsolutePosition then
        local ax, ay = portrait_:GetAbsolutePosition()
        local w = portrait_.layoutWidth or 60
        local h = portrait_.layoutHeight or 80
        positions.portrait = { x = ax + w / 2, y = ay + h / 2 }
    end

    -- 面板根中心（通用回退）
    if root_ and root_.GetAbsolutePosition then
        local ax, ay = root_:GetAbsolutePosition()
        local w = root_.layoutWidth or 80
        local h = root_.layoutHeight or 400
        positions.root = { x = ax + w / 2, y = ay + h / 2 }
    end

    return positions
end

--- 更新技能充能 UI
function EnemyPanel.updateSkillChargeUI_(index)
    if not enemyConfig_ or not enemyConfig_.skills then return end
    local skill = enemyConfig_.skills[index]
    if not skill then return end

    local sw = skillWidgets_[index]
    if not sw or not sw.chargeLabel then return end

    local charge = skillCharges_[index] or 0
    local maxCharge = skill.maxCharge

    if charge >= maxCharge then
        sw.chargeLabel:SetStyle({
            text = "MAX",
            color = { 255, 200, 50, 255 },
        })
    else
        sw.chargeLabel:SetStyle({
            text = string.format("%d/%d", math.floor(charge), math.floor(maxCharge)),
            color = { 200, 180, 255, 255 },
        })
    end
end

-- ============================================================================
-- Buff 显示更新（动态创建/销毁）
-- ============================================================================

--- 获取 buff 的显示配置
---@param buffId string
---@return table
local function getBuffDisplay(buffId)
    return BUFF_DISPLAY[buffId] or BUFF_DISPLAY_DEFAULT
end

--- 动态创建一个 buff widget
---@param buffId string
---@param stacks number
---@return table { wrapper, container, stacksLabel }
local function createBuffWidget(buffId, stacks)
    local disp = getBuffDisplay(buffId)

    local badge = UI.Panel {
        id = "enemyBuff_badge_" .. buffId,
        flexDirection = "row",
        alignItems = "center",
        backgroundColor = disp.bgColor,
        borderRadius = 4,
        borderWidth = 1,
        borderColor = disp.borderColor,
        paddingLeft = 5,
        paddingRight = 5,
        paddingTop = 2,
        paddingBottom = 2,
        gap = 3,
        children = {
            UI.Label {
                text = disp.icon,
                fontSize = 11,
            },
            UI.Label {
                text = disp.name,
                fontSize = 9,
                color = disp.color,
            },
            UI.Label {
                id = "enemyBuffStacks_" .. buffId,
                text = "×" .. tostring(math.floor(stacks)),
                fontSize = 10,
                color = disp.color,
                fontWeight = "bold",
            },
        },
    }

    local typeLabel = disp.positive and "增益" or "减益"
    local wrapper = SkillTooltip {
        id = "enemyBuffTooltip_" .. buffId,
        title = disp.name,
        desc = disp.desc,
        richDesc = {
            { text = "类型: " .. typeLabel, color = disp.positive
                and { 100, 220, 255, 230 }
                or { 255, 100, 100, 230 } },
            { text = "当前层数: " .. tostring(math.floor(stacks)),
              color = disp.tipColor },
        },
        delay = 0.15,
        maxWidth = 200,
        children = { badge },
    }

    return {
        wrapper     = wrapper,
        container   = badge,
        stacksLabel = nil,
    }
end

--- 响应 buff_changed 事件（仅处理 enemy 目标）
---@param data table { target, buffId, oldStacks, newStacks, delta }
function EnemyPanel.onBuffChanged_(data)
    if data.target ~= "enemy" then return end

    local buffId = data.buffId
    local newStacks = data.newStacks or 0
    local oldStacks = data.oldStacks or 0

    if newStacks > 0 then
        local widget = buffWidgets_[buffId]

        if not widget then
            widget = createBuffWidget(buffId, newStacks)
            buffWidgets_[buffId] = widget

            if buffSection_ then
                buffSection_:AddChild(widget.wrapper)
                widget.stacksLabel = buffSection_:FindById("enemyBuffStacks_" .. buffId)
            end
        end

        -- 更新层数文本
        if widget.stacksLabel then
            widget.stacksLabel:SetStyle({
                text = "×" .. tostring(math.floor(newStacks)),
            })
        end

        visibleBuffs_[buffId] = true

        -- 层数变化时播放脉冲动画
        if newStacks ~= oldStacks and widget.container then
            widget.container:Animate({
                keyframes = {
                    [0]   = { scale = 1.2, opacity = 0.7 },
                    [0.5] = { scale = 1.0, opacity = 1.0 },
                    [1]   = { scale = 1.0, opacity = 1.0 },
                },
                duration = 0.25,
                easing = "easeOutBack",
            })
        end

        -- 显示 buff 区
        if buffSection_ then
            buffSection_:SetStyle({ visible = true })
        end
    else
        EnemyPanel.removeBuff_(buffId)
    end

    -- rock_body buff 变化时联动反制进度条显示/隐藏
    if buffId == "rock_body" and counterThreshold_ > 0 and counterProgressSection_ then
        if newStacks > 0 then
            counterProgressSection_:SetStyle({ visible = true })
        else
            -- 岩石护体清零：隐藏并重置进度条
            counterProgressSection_:SetStyle({ visible = false })
            if counterProgressBar_ then
                counterProgressBar_:SetStyle({ width = "0%" })
            end
            if counterProgressLabel_ then
                counterProgressLabel_:SetStyle({
                    text = string.format("0/%d", counterThreshold_),
                })
            end
        end
    end

    -- 禁魔反制进度条：监听 player 上的 silence buff（也经由 enemy 面板处理）
    -- 注意：silence buff 在 player 上，但反制进度条显示在 enemy 面板
end

--- 响应 player 的 buff 变化（禁魔/缠绕反制进度条显示/隐藏）
---@param data table { target, buffId, oldStacks, newStacks, delta }
function EnemyPanel.onPlayerBuffChanged_(data)
    if data.target ~= "player" then return end

    local buffId = data.buffId
    local newStacks = data.newStacks or 0

    -- 禁魔反制进度条联动
    if buffId == "silence" and silenceCounterThreshold_ > 0 and silenceCounterSection_ then
        if newStacks > 0 then
            silenceCounterSection_:SetStyle({ visible = true })
        else
            -- 禁魔解除：隐藏并重置进度条
            silenceCounterSection_:SetStyle({ visible = false })
            if silenceCounterBar_ then
                silenceCounterBar_:SetStyle({ width = "0%" })
            end
            if silenceCounterLabel_ then
                silenceCounterLabel_:SetStyle({
                    text = string.format("0/%d", silenceCounterThreshold_),
                })
            end
        end
    end

    -- 缠绕反制进度条联动
    if buffId == "entangle" and entangleCounterThreshold_ > 0 and entangleCounterSection_ then
        if newStacks > 0 then
            entangleCounterSection_:SetStyle({ visible = true })
        else
            -- 缠绕解除：隐藏并重置进度条
            entangleCounterSection_:SetStyle({ visible = false })
            if entangleCounterBar_ then
                entangleCounterBar_:SetStyle({ width = "0%" })
            end
            if entangleCounterLabel_ then
                entangleCounterLabel_:SetStyle({
                    text = string.format("0/%d", entangleCounterThreshold_),
                })
            end
        end
    end
end

--- 响应 buff_expired 事件（enemy 目标）
---@param data table { target, buffId }
function EnemyPanel.onBuffExpired_(data)
    if data.target ~= "enemy" then return end
    EnemyPanel.removeBuff_(data.buffId)

    -- rock_body 过期时隐藏并重置反制进度条
    if data.buffId == "rock_body" and counterThreshold_ > 0 and counterProgressSection_ then
        counterProgressSection_:SetStyle({ visible = false })
        if counterProgressBar_ then
            counterProgressBar_:SetStyle({ width = "0%" })
        end
        if counterProgressLabel_ then
            counterProgressLabel_:SetStyle({
                text = string.format("0/%d", counterThreshold_),
            })
        end
    end
end

--- 响应 buff_expired 事件（player 目标 — 禁魔/缠绕反制进度条）
---@param data table { target, buffId }
function EnemyPanel.onPlayerBuffExpired_(data)
    if data.target ~= "player" then return end

    if data.buffId == "silence" and silenceCounterThreshold_ > 0 and silenceCounterSection_ then
        silenceCounterSection_:SetStyle({ visible = false })
        if silenceCounterBar_ then
            silenceCounterBar_:SetStyle({ width = "0%" })
        end
        if silenceCounterLabel_ then
            silenceCounterLabel_:SetStyle({
                text = string.format("0/%d", silenceCounterThreshold_),
            })
        end
    end

    if data.buffId == "entangle" and entangleCounterThreshold_ > 0 and entangleCounterSection_ then
        entangleCounterSection_:SetStyle({ visible = false })
        if entangleCounterBar_ then
            entangleCounterBar_:SetStyle({ width = "0%" })
        end
        if entangleCounterLabel_ then
            entangleCounterLabel_:SetStyle({
                text = string.format("0/%d", entangleCounterThreshold_),
            })
        end
    end
end

--- 移除指定 buff widget，无活跃 buff 时隐藏整个区域
---@param buffId string
function EnemyPanel.removeBuff_(buffId)
    visibleBuffs_[buffId] = nil
    local widget = buffWidgets_[buffId]
    if widget then
        if buffSection_ and widget.wrapper then
            buffSection_:RemoveChild(widget.wrapper)
        end
        buffWidgets_[buffId] = nil
    end

    local hasAny = false
    for _ in pairs(visibleBuffs_) do
        hasAny = true
        break
    end
    if not hasAny and buffSection_ then
        buffSection_:SetStyle({ visible = false })
    end
end

-- ============================================================================
-- 反制进度更新
-- ============================================================================

--- 响应 counter_progress_changed 事件（支持多种反制进度）
---@param data table { enemyId, progress, threshold, rockProgress, rockThreshold, silenceProgress, silenceThreshold }
function EnemyPanel.onCounterProgressChanged_(data)
    -- 1. 岩石护体反制进度
    if counterThreshold_ > 0 then
        local progress  = data.rockProgress  or data.progress  or 0
        local threshold = data.rockThreshold or data.threshold or counterThreshold_
        local pct = math.min(1, progress / threshold)

        if counterProgressBar_ then
            counterProgressBar_:SetStyle({
                width = string.format("%.1f%%", pct * 100),
            })
        end

        if counterProgressLabel_ then
            counterProgressLabel_:SetStyle({
                text = string.format("%d/%d", math.floor(progress), math.floor(threshold)),
            })
        end

        -- 进度变化时播放脉冲动画
        if counterProgressSection_ then
            counterProgressSection_:Animate({
                keyframes = {
                    [0]   = { scale = 1.05 },
                    [0.5] = { scale = 1.0 },
                    [1]   = { scale = 1.0 },
                },
                duration = 0.2,
                easing = "easeOut",
            })
        end
    end

    -- 2. 禁魔反制进度（仅禁魔石像有此数据）
    if silenceCounterThreshold_ > 0 and data.silenceProgress then
        local progress  = data.silenceProgress  or 0
        local threshold = data.silenceThreshold or silenceCounterThreshold_
        local pct = math.min(1, progress / threshold)

        if silenceCounterBar_ then
            silenceCounterBar_:SetStyle({
                width = string.format("%.1f%%", pct * 100),
            })
        end

        if silenceCounterLabel_ then
            silenceCounterLabel_:SetStyle({
                text = string.format("%d/%d", math.floor(progress), math.floor(threshold)),
            })
        end

        -- 进度变化时播放脉冲动画
        if silenceCounterSection_ then
            silenceCounterSection_:Animate({
                keyframes = {
                    [0]   = { scale = 1.05 },
                    [0.5] = { scale = 1.0 },
                    [1]   = { scale = 1.0 },
                },
                duration = 0.2,
                easing = "easeOut",
            })
        end
    end

    -- 3. 缠绕反制进度（食人花）
    if entangleCounterThreshold_ > 0 and data.entangleProgress then
        local progress  = data.entangleProgress  or 0
        local threshold = data.entangleThreshold or entangleCounterThreshold_
        local pct = math.min(1, progress / threshold)

        if entangleCounterBar_ then
            entangleCounterBar_:SetStyle({
                width = string.format("%.1f%%", pct * 100),
            })
        end

        if entangleCounterLabel_ then
            entangleCounterLabel_:SetStyle({
                text = string.format("%d/%d", math.floor(progress), math.floor(threshold)),
            })
        end

        -- 进度变化时播放脉冲动画
        if entangleCounterSection_ then
            entangleCounterSection_:Animate({
                keyframes = {
                    [0]   = { scale = 1.05 },
                    [0.5] = { scale = 1.0 },
                    [1]   = { scale = 1.0 },
                },
                duration = 0.2,
                easing = "easeOut",
            })
        end
    end
end

return EnemyPanel
