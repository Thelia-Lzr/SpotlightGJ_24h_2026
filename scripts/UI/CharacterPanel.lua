-- ============================================================================
-- UI/CharacterPanel.lua - 左栏自机角色面板
-- 显示属性、HP条、护盾条、会心条、角色立绘、技能充能区
-- 响应 combat_value_changed 事件实时更新
-- ============================================================================

local UI            = require("urhox-libs/UI")
local Config        = require("Core.Config")
local EventBus      = require("Core.EventBus")
local SkillTooltip  = require("UI.SkillTooltip")

local CharacterPanel = {}

-- ============================================================================
-- UI 引用缓存
-- ============================================================================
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
local defLabel_ = nil
---@type table|nil
local magLabel_ = nil

-- 会心条 UI 引用
---@type table[] 5个菱形 widget
local critDiamonds_ = {}
---@type table|nil
local critLabel_ = nil

-- 技能充能 UI 引用
---@type table|nil 战技充能圆圈容器
local skillBattleCircle_ = nil
---@type table|nil
local skillBattleLabel_ = nil
---@type table|nil
local skillBattleArc_ = nil
---@type table|nil 大绝充能圆圈容器
local skillUltCircle_ = nil
---@type table|nil
local skillUltLabel_ = nil
---@type table|nil
local skillUltArc_ = nil

-- 缓存配置
local playerConfig_ = nil
local maxHp_ = 250
local maxCharge_ = 7
local baseMaxCharge_ = 7    -- 角色原始 maxCharge（不随会心变化）
local currentCharge_ = 0    -- 缓存当前充能值（用于会心跨阈值时刷新）
local maxUltCharge_ = 5
local currentUltCharge_ = 0
local currentPortraitStage_ = 1

-- 技能点击回调
---@type function|nil
local onSkillBattleClick_ = nil
---@type function|nil
local onSkillUltClick_ = nil

-- Buff 显示 UI 引用
---@type table|nil
local buffSection_ = nil
---@type table<string, table> buffId → { container, stacksLabel }
local buffWidgets_ = {}
---@type table<string, boolean> 当前可见的 buff
local visibleBuffs_ = {}

-- 缠绕反制进度 UI 引用
---@type table|nil
local entangleCounterSection_ = nil
---@type table|nil
local entangleCounterBar_ = nil
---@type table|nil
local entangleCounterLabel_ = nil
---@type number
local entangleCounterThreshold_ = 4  -- 默认 4

-- 禁魔反制进度 UI 引用
---@type table|nil
local silenceCounterSection_ = nil
---@type table|nil
local silenceCounterBar_ = nil
---@type table|nil
local silenceCounterLabel_ = nil
---@type number
local silenceCounterThreshold_ = 5  -- 默认 5

-- 藤蔓缠绕立绘覆盖标记
---@type boolean
local isVineOverride_ = false

-- 禁魔状态立绘覆盖标记
---@type boolean
local isSilenceOverride_ = false

-- 禁魔状态技能禁用标记
---@type boolean
local isSilenced_ = false

-- ============================================================================
-- 常量
-- ============================================================================
local CRIT_MAX = 100
local CRIT_SEGMENTS = 5
local CRIT_PER_SEGMENT = CRIT_MAX / CRIT_SEGMENTS  -- 20

-- 会心阈值颜色
local CRIT_TIER_COLORS = {
    [0]   = { 180, 180, 180, 255 },   -- 未激活：灰
    [25]  = { 100, 200, 255, 255 },   -- T1：蓝
    [50]  = { 255, 200, 50, 255 },    -- T2：金
    [100] = { 255, 80, 220, 255 },    -- T3：紫红
}

-- Buff 显示配置（与 BuffSystem.BUFF_DEFS 对齐）
local BUFF_DISPLAY = {
    nanomachine = {
        icon        = "⚙",
        name        = "纳米机械",
        desc        = "每颗消除的宝石额外造成1点伤害",
        tipColor    = { 0, 220, 220, 230 },
        color       = { 0, 220, 220, 255 },
        bgColor     = { 0, 140, 150, 60 },
        borderColor = { 0, 200, 210, 120 },
        positive    = true,
    },
    entangle = {
        icon        = "🌿",
        name        = "缠绕",
        desc        = "每层降低玩家15%伤害，不自动消散，每消除10颗反制宝石削减1层",
        tipColor    = { 100, 200, 80, 230 },
        color       = { 100, 200, 80, 255 },
        bgColor     = { 40, 80, 30, 60 },
        borderColor = { 80, 160, 50, 120 },
        positive    = false,
    },
    poison = {
        icon        = "☠",
        name        = "中毒",
        desc        = "每次移动宝石损失等同层数的血量(无视护盾)，每回合衰减1层",
        tipColor    = { 120, 255, 80, 230 },
        color       = { 120, 255, 80, 255 },
        bgColor     = { 60, 100, 30, 60 },
        borderColor = { 100, 180, 50, 120 },
        positive    = false,
    },
    silence = {
        icon        = "🔮",
        name        = "禁魔",
        desc        = "无法使用战技和大绝，消除5颗反制宝石解除",
        tipColor    = { 160, 120, 220, 230 },
        color       = { 160, 120, 220, 255 },
        bgColor     = { 50, 35, 70, 60 },
        borderColor = { 120, 90, 180, 120 },
        positive    = false,
    },
}

-- 未注册 buff 的默认显示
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

-- 技能充能颜色
local SKILL_COLOR_BATTLE     = { 255, 200, 50, 255 }   -- 金色（战技）
local SKILL_COLOR_ULTIMATE   = { 180, 100, 255, 255 }   -- 紫色（大绝）
local SKILL_COLOR_INACTIVE   = { 100, 100, 110, 255 }   -- 灰色（未充满）
local SKILL_COLOR_BG         = { 40, 40, 50, 200 }
local SKILL_BORDER_INACTIVE  = { 80, 80, 90, 180 }
local SKILL_BORDER_BATTLE    = { 255, 200, 50, 200 }
local SKILL_BORDER_ULTIMATE  = { 180, 100, 255, 200 }

-- ============================================================================
-- 内部工具
-- ============================================================================

--- 根据 HP 百分比返回立绘阶段（1/2/3）
---@param hp number
---@param maxHp number
---@return number 1|2|3
local function getPortraitStage(hp, maxHp)
    local pct = hp / maxHp
    if pct > 0.6 then return 1
    elseif pct > 0.3 then return 2
    else return 3
    end
end

--- 根据 HP 百分比返回血条颜色
---@param pct number 0~1
---@return table {r,g,b,a}
local function getHpColor(pct)
    if pct > 0.6 then
        return { 76, 175, 80, 255 }    -- 绿
    elseif pct > 0.3 then
        return { 255, 152, 0, 255 }    -- 橙
    else
        return { 244, 67, 54, 255 }    -- 红
    end
end

--- 获取会心当前阈值等级
---@param crit number
---@return number 0|25|50|100
local function getCritTier(crit)
    if crit >= 100 then return 100
    elseif crit >= 50 then return 50
    elseif crit >= 25 then return 25
    else return 0
    end
end

--- 获取会心阈值对应颜色
---@param tier number
---@return table
local function getCritTierColor(tier)
    return CRIT_TIER_COLORS[tier] or CRIT_TIER_COLORS[0]
end

-- ============================================================================
-- 会心条组件构建
-- ============================================================================

--- 创建单个菱形指示器
---@param index number 1~5
---@param filled boolean 是否已填满
---@param tierColor table 当前阈值颜色
---@return table widget
local function createDiamond(index, filled, tierColor)
    local bgColor = filled and tierColor or { 60, 60, 70, 200 }
    return UI.Panel {
        id = "critDiamond_" .. index,
        width = 12,
        height = 12,
        backgroundColor = bgColor,
        borderRadius = 2,
        transform = { rotate = 45 },
        borderWidth = 1,
        borderColor = filled and { 255, 255, 255, 120 } or { 80, 80, 90, 150 },
    }
end

--- 创建会心条区域
---@param critValue number 当前会心值
---@return table widget
local function createCriticalSection(critValue)
    local tier = getCritTier(critValue)
    local tierColor = getCritTierColor(tier)
    local filledCount = math.floor(critValue / CRIT_PER_SEGMENT)

    local diamonds = {}
    critDiamonds_ = {}
    for i = 1, CRIT_SEGMENTS do
        local filled = i <= filledCount
        local diamond = createDiamond(i, filled, tierColor)
        diamonds[#diamonds + 1] = diamond
        critDiamonds_[i] = diamond
    end

    return UI.Panel {
        id = "critSection",
        width = "90%",
        flexDirection = "column",
        alignItems = "center",
        gap = 2,
        children = {
            -- 标题行
            UI.Panel {
                flexDirection = "row",
                alignItems = "center",
                gap = 4,
                children = {
                    UI.Label {
                        text = "会心",
                        fontSize = 9,
                        color = { 200, 180, 255, 200 },
                    },
                    UI.Label {
                        id = "critLabel",
                        text = string.format("%d/%d", math.floor(critValue), CRIT_MAX),
                        fontSize = 9,
                        color = getCritTierColor(tier),
                    },
                },
            },
            -- 菱形指示器行
            UI.Panel {
                flexDirection = "row",
                justifyContent = "center",
                alignItems = "center",
                gap = 4,
                height = 16,
                children = diamonds,
            },
        },
    }
end

-- ============================================================================
-- 技能充能圆圈组件
-- ============================================================================

--- 创建技能充能圆圈
---@param skillType string "battle"|"ultimate"
---@param skillData table|nil { name, desc, costTurn }
---@param charge number 当前充能
---@param maxCharge number 最大充能
---@return table widget
local function createSkillCircle(skillType, skillData, charge, maxCharge)
    local isBattle = skillType == "battle"
    local idPrefix = isBattle and "skillBattle" or "skillUlt"
    local isFull = charge >= maxCharge
    local activeColor = isBattle and SKILL_COLOR_BATTLE or SKILL_COLOR_ULTIMATE
    local borderColor = isFull and activeColor or SKILL_BORDER_INACTIVE
    local labelChar = isBattle and "战" or "绝"
    local chargeText = isFull and "MAX" or string.format("%d/%d", math.floor(charge), math.floor(maxCharge))
    local skillName = (skillData and skillData.name) or (isBattle and "战技" or "大绝")

    -- 充能进度弧线（简化为条形进度条）
    local arcPct = maxCharge > 0 and math.min(1, charge / maxCharge) or 0

    -- 技能圆圈主体
    local circleWidget = UI.Panel {
        id = idPrefix .. "Wrap",
        alignItems = "center",
        gap = 2,
        children = {
            -- 充能圆圈
            UI.Panel {
                id = idPrefix .. "Circle",
                width = 40,
                height = 40,
                borderRadius = 20,
                backgroundColor = SKILL_COLOR_BG,
                borderWidth = isFull and 3 or 2,
                borderColor = borderColor,
                justifyContent = "center",
                alignItems = "center",
                opacity = isFull and 1.0 or 0.8,
                children = {
                    -- 充能进度条（圆圈内底部弧形近似）
                    UI.Panel {
                        id = idPrefix .. "Arc",
                        position = "absolute",
                        bottom = 0,
                        left = 0,
                        right = 0,
                        height = string.format("%.0f%%", arcPct * 100),
                        backgroundColor = isFull
                            and { activeColor[1], activeColor[2], activeColor[3], 80 }
                            or { activeColor[1], activeColor[2], activeColor[3], 40 },
                        borderRadius = 20,
                        pointerEvents = "none",
                    },
                    -- 中心文字
                    UI.Label {
                        text = labelChar,
                        fontSize = 14,
                        color = isFull and activeColor or { 160, 160, 170, 200 },
                        textAlign = "center",
                        fontWeight = "bold",
                        pointerEvents = "none",
                    },
                },
            },
            -- 充能数值
            UI.Label {
                id = idPrefix .. "Label",
                text = chargeText,
                fontSize = 9,
                color = isFull and activeColor or { 180, 180, 190, 200 },
                textAlign = "center",
            },
            -- 技能名
            UI.Label {
                text = skillName,
                fontSize = 8,
                color = { 160, 150, 180, 180 },
                textAlign = "center",
            },
        },
    }

    -- 用 SkillTooltip 包裹（多行结构化提示 + 会心强化富文本）
    local tipTitle = (skillData and skillData.name) or (isBattle and "战技" or "大绝")
    local tipDesc  = (skillData and skillData.desc) or ""
    local costInfo = (skillData and skillData.costTurn) and "消耗回合" or "不消耗回合"
    local tipDet   = string.format("充能: %d | %s", math.floor(maxCharge), costInfo)

    -- 会心阈值强化描述（按阈值颜色）
    local richDesc = nil
    if isBattle then
        richDesc = {
            { text = "— 会心强化 —",              color = { 200, 180, 255, 200 } },
            { text = "≥25: 随机生成2颗特殊宝石",   color = CRIT_TIER_COLORS[25] },
            { text = "≥50: 倍率×1.0(替代×0.6); 充能需求降至5", color = CRIT_TIER_COLORS[50] },
            { text = "≥100: 额外获得1点大绝充能",   color = CRIT_TIER_COLORS[100] },
        }
    else
        -- 大绝 tooltip
        richDesc = {
            { text = "— 技能详情 —",             color = { 200, 180, 255, 200 } },
            { text = "消耗全部纳米机械层数",       color = { 0, 220, 220, 230 } },
            { text = "每层造成3点真实伤害(无视护盾)", color = { 255, 100, 100, 230 } },
            { text = "随机破坏MAG颗宝石(间接×0.6)", color = { 200, 140, 255, 230 } },
            { text = "— 充能方式 —",             color = { 200, 180, 255, 200 } },
            { text = "连击>2时获得1点充能",        color = { 255, 200, 80, 230 } },
            { text = "会心≥100时战技额外+1充能",   color = CRIT_TIER_COLORS[100] },
        }
    end

    return SkillTooltip {
        id = idPrefix .. "Tooltip",
        title = tipTitle,
        desc = tipDesc,
        richDesc = richDesc,
        details = tipDet,
        delay = 0.2,
        maxWidth = 220,
        children = { circleWidget },
    }
end

-- ============================================================================
-- 被动/调整技能小圆圈（不可点击，仅展示 + tooltip）
-- ============================================================================

local PASSIVE_COLOR = { 0, 200, 180, 255 }   -- 青绿色
local PASSIVE_BG    = { 30, 60, 55, 200 }
local PASSIVE_BORDER = { 0, 160, 140, 150 }

--- 创建被动技能圆圈（与主动技能同尺寸，不可点击）
---@param skillData table|nil { name, desc }
---@return table widget (SkillTooltip 包裹)
local function createPassiveCircle(skillData)
    local skillName = (skillData and skillData.name) or "被动"
    local skillDesc = (skillData and skillData.desc) or ""

    local circleWidget = UI.Panel {
        id = "skillPassiveWrap",
        alignItems = "center",
        gap = 2,
        children = {
            -- 圆圈（与战技/大绝同 40px）
            UI.Panel {
                id = "skillPassiveCircle",
                width = 40,
                height = 40,
                borderRadius = 20,
                backgroundColor = PASSIVE_BG,
                borderWidth = 2,
                borderColor = PASSIVE_BORDER,
                justifyContent = "center",
                alignItems = "center",
                opacity = 0.85,
                children = {
                    UI.Label {
                        text = "调",
                        fontSize = 14,
                        color = PASSIVE_COLOR,
                        textAlign = "center",
                        fontWeight = "bold",
                    },
                },
            },
            -- 技能名
            UI.Label {
                text = skillName,
                fontSize = 8,
                color = { 140, 180, 170, 180 },
                textAlign = "center",
            },
        },
    }

    return SkillTooltip {
        id = "skillPassiveTooltip",
        title = skillName,
        desc = skillDesc,
        richDesc = {
            { text = "— 被动 · 自动触发 —",          color = { 0, 200, 180, 200 } },
            { text = "消除调整宝石时恢复等量HP",       color = { 100, 255, 180, 230 } },
            { text = "每次回复≥2时获得(回复量-1)层纳米机械", color = { 0, 220, 220, 230 } },
            { text = "— 纳米机械 buff —",             color = { 0, 200, 180, 200 } },
            { text = "每颗消除的宝石额外+1伤害",       color = { 255, 160, 80, 230 } },
            { text = "大绝消耗全部层数,每层3点真实伤害",  color = { 255, 100, 100, 230 } },
            { text = "每回合自然衰减1层",              color = { 180, 180, 190, 200 } },
            { text = "— 会心值(FOCUS) —",             color = { 200, 180, 255, 200 } },
            { text = "每颗调整宝石提供2点会心值",       color = { 200, 180, 255, 230 } },
            { text = "≥25: 战技生成2颗特殊宝石",       color = CRIT_TIER_COLORS[25] },
            { text = "≥50: 战技倍率×1.0;充能需求降至5", color = CRIT_TIER_COLORS[50] },
            { text = "≥100: 战技额外+1大绝充能",       color = CRIT_TIER_COLORS[100] },
        },
        details = "不消耗回合 | 不可手动释放",
        delay = 0.15,
        maxWidth = 230,
        children = { circleWidget },
    }
end

-- ============================================================================
-- 公开 API
-- ============================================================================

--- 创建自机面板
---@param playerData table BattleConfig.player
---@param combatState table CombatState 实例
---@return table root widget
function CharacterPanel.create(playerData, combatState)
    playerConfig_ = playerData
    local stats = playerData.stats or {}
    maxHp_ = stats.maxHP or stats.HP or 250
    baseMaxCharge_ = stats.maxCharge or 7
    maxCharge_ = baseMaxCharge_
    currentCharge_ = 0
    maxUltCharge_ = stats.maxUltCharge or 5

    local pValues = combatState:getPlayer()
    currentPortraitStage_ = getPortraitStage(pValues.hp, maxHp_)

    -- 初始 HP 百分比
    local hpPct = pValues.hp / maxHp_

    -- 会心条 widget
    local critSection = createCriticalSection(pValues.critical or 0)

    -- 被动技能小圈 widget
    local passiveCircle = createPassiveCircle(playerData.skillAdjust)

    -- 技能充能区 widget
    local battleSkillCircle = createSkillCircle(
        "battle",
        playerData.skillBattle,
        pValues.charge or 0,
        maxCharge_
    )
    local ultSkillCircle = createSkillCircle(
        "ultimate",
        playerData.skillUltimate,
        pValues.ultCharge or 0,
        maxUltCharge_
    )

    root_ = UI.Panel {
        id = "characterPanel",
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
            -- 角色名称
            UI.Label {
                id = "charName",
                text = playerData.name or playerData.id or "???",
                fontSize = 12,
                color = { 255, 220, 180, 230 },
                textAlign = "center",
                fontWeight = "bold",
            },

            -- 属性面板（单行 ATK MAG DEF）
            UI.Panel {
                id = "statsPanel",
                flexDirection = "row",
                justifyContent = "center",
                alignItems = "center",
                flexShrink = 1,
                backgroundColor = { 0, 0, 0, 100 },
                borderRadius = 6,
                paddingTop = 2,
                paddingBottom = 2,
                paddingLeft = 4,
                paddingRight = 4,
                gap = 4,
                children = {
                    UI.Label {
                        id = "atkLabel",
                        text = "ATK:" .. (stats.ATK or 0),
                        fontSize = 10,
                        color = { 255, 120, 100, 255 },
                    },
                    UI.Label {
                        id = "magLabel",
                        text = "MAG:" .. (stats.MAG or 0),
                        fontSize = 10,
                        color = { 200, 140, 255, 255 },
                    },
                    UI.Label {
                        id = "defLabel",
                        text = "DEF:" .. (stats.DEF or 0),
                        fontSize = 10,
                        color = { 100, 160, 255, 255 },
                    },
                },
            },

            -- HP 条
            UI.Panel {
                id = "hpSection",
                width = "90%",
                flexDirection = "column",
                flexShrink = 1,
                gap = 1,
                children = {
                    -- HP 条容器
                    UI.Panel {
                        width = "100%",
                        height = 10,
                        backgroundColor = { 40, 40, 40, 200 },
                        borderRadius = 5,
                        overflow = "hidden",
                        children = {
                            UI.Panel {
                                id = "hpBar",
                                width = string.format("%.1f%%", hpPct * 100),
                                height = "100%",
                                backgroundColor = getHpColor(hpPct),
                                borderRadius = 5,
                            },
                        },
                    },
                    -- HP 数值
                    UI.Label {
                        id = "hpLabel",
                        text = string.format("%d/%d", math.floor(pValues.hp), math.floor(maxHp_)),
                        fontSize = 10,
                        color = { 220, 220, 220, 200 },
                        textAlign = "center",
                    },
                },
            },

            -- 护盾条（初始隐藏，有护盾时显示）
            UI.Panel {
                id = "shieldRow",
                width = "90%",
                flexDirection = "column",
                flexShrink = 1,
                gap = 1,
                visible = pValues.shield > 0,
                children = {
                    UI.Panel {
                        width = "100%",
                        height = 8,
                        backgroundColor = { 30, 50, 80, 200 },
                        borderRadius = 4,
                        overflow = "hidden",
                        children = {
                            UI.Panel {
                                id = "shieldBar",
                                width = "0%",
                                height = "100%",
                                backgroundColor = { 70, 140, 230, 220 },
                                borderRadius = 4,
                            },
                        },
                    },
                    UI.Label {
                        id = "shieldLabel",
                        text = string.format("Shield: %d", math.floor(pValues.shield)),
                        fontSize = 9,
                        color = { 130, 180, 255, 200 },
                        textAlign = "center",
                    },
                },
            },

            -- 会心条
            critSection,

            -- 角色立绘（cover 模式填满容器，避免 contain 平铺伪影）
            -- Buff、反制进度条以绝对定位叠加在立绘上方，避免出现时挤压 flex 布局导致立绘变矮
            -- flexShrink=0 + minHeight 保证立绘不被挤出面板
            UI.Panel {
                id = "portraitContainer",
                flex = 1,
                flexShrink = 0,
                minHeight = 80,
                width = "100%",
                justifyContent = "center",
                alignItems = "center",
                overflow = "hidden",
                children = {
                    UI.Panel {
                        id = "portrait",
                        width = "100%",
                        height = "100%",
                        backgroundImage = playerData.portraits and playerData.portraits[currentPortraitStage_] or "",
                        backgroundFit = "cover",
                    },

                    -- Buff 显示区（绝对定位叠加在立绘顶部）
                    UI.Panel {
                        id = "buffSection",
                        position = "absolute",
                        top = 2,
                        left = 0,
                        right = 0,
                        flexDirection = "row",
                        flexWrap = "wrap",
                        justifyContent = "center",
                        alignItems = "center",
                        gap = 4,
                        paddingLeft = 4,
                        paddingRight = 4,
                        visible = false,
                        pointerEvents = "box-none",
                    },

                    -- 缠绕反制进度条（绝对定位叠加在立绘底部）
                    UI.Panel {
                        id = "entangleCounterSection",
                        position = "absolute",
                        bottom = 22,
                        left = 0,
                        right = 0,
                        flexDirection = "column",
                        alignItems = "center",
                        gap = 2,
                        paddingLeft = 4,
                        paddingRight = 4,
                        visible = false,
                        pointerEvents = "none",
                        children = {
                            UI.Label {
                                text = "\u{1f33f} \u{53cd}\u{5236}\u{7f20}\u{7ed5}",
                                fontSize = 9,
                                color = { 100, 200, 80, 200 },
                                textAlign = "center",
                            },
                            UI.Panel {
                                width = "90%",
                                height = 8,
                                backgroundColor = { 30, 50, 25, 200 },
                                borderRadius = 4,
                                overflow = "hidden",
                                children = {
                                    UI.Panel {
                                        id = "entangleCounterBar",
                                        width = "0%",
                                        height = "100%",
                                        backgroundColor = { 100, 200, 80, 220 },
                                        borderRadius = 4,
                                    },
                                },
                            },
                            UI.Label {
                                id = "entangleCounterLabel",
                                text = "0/4",
                                fontSize = 9,
                                color = { 100, 200, 80, 180 },
                                textAlign = "center",
                            },
                        },
                    },

                    -- 禁魔反制进度条（绝对定位叠加在立绘底部，与缠绕错开）
                    UI.Panel {
                        id = "silenceCounterSection",
                        position = "absolute",
                        bottom = 2,
                        left = 0,
                        right = 0,
                        flexDirection = "column",
                        alignItems = "center",
                        gap = 2,
                        paddingLeft = 4,
                        paddingRight = 4,
                        visible = false,
                        pointerEvents = "none",
                        children = {
                            UI.Label {
                                text = "\u{1f52e} \u{53cd}\u{5236}\u{7981}\u{9b54}",
                                fontSize = 9,
                                color = { 160, 120, 220, 200 },
                                textAlign = "center",
                            },
                            UI.Panel {
                                width = "90%",
                                height = 8,
                                backgroundColor = { 35, 25, 55, 200 },
                                borderRadius = 4,
                                overflow = "hidden",
                                children = {
                                    UI.Panel {
                                        id = "silenceCounterBar",
                                        width = "0%",
                                        height = "100%",
                                        backgroundColor = { 160, 120, 220, 220 },
                                        borderRadius = 4,
                                    },
                                },
                            },
                            UI.Label {
                                id = "silenceCounterLabel",
                                text = "0/5",
                                fontSize = 9,
                                color = { 160, 120, 220, 180 },
                                textAlign = "center",
                            },
                        },
                    },
                },
            },

            -- 技能区（被动 + 战技 + 大绝）
            UI.Panel {
                id = "skillArea",
                flexDirection = "row",
                justifyContent = "center",
                alignItems = "flex-end",
                flexShrink = 1,
                gap = 4,
                paddingTop = 2,
                paddingBottom = 2,
                children = {
                    passiveCircle,
                    battleSkillCircle,
                    ultSkillCircle,
                },
            },
        },
    }

    -- 缓存引用
    hpBar_       = root_:FindById("hpBar")
    hpLabel_     = root_:FindById("hpLabel")
    shieldBar_   = root_:FindById("shieldBar")
    shieldRow_   = root_:FindById("shieldRow")
    shieldLabel_ = root_:FindById("shieldLabel")
    portrait_    = root_:FindById("portrait")
    atkLabel_    = root_:FindById("atkLabel")
    defLabel_    = root_:FindById("defLabel")
    magLabel_    = root_:FindById("magLabel")
    critLabel_   = root_:FindById("critLabel")

    -- Buff 显示 UI 引用
    buffSection_ = root_:FindById("buffSection")

    -- 缠绕反制进度 UI 引用
    entangleCounterSection_ = root_:FindById("entangleCounterSection")
    entangleCounterBar_     = root_:FindById("entangleCounterBar")
    entangleCounterLabel_   = root_:FindById("entangleCounterLabel")

    -- 禁魔反制进度 UI 引用
    silenceCounterSection_ = root_:FindById("silenceCounterSection")
    silenceCounterBar_     = root_:FindById("silenceCounterBar")
    silenceCounterLabel_   = root_:FindById("silenceCounterLabel")

    -- 技能充能 UI 引用
    skillBattleCircle_ = root_:FindById("skillBattleCircle")
    skillBattleLabel_  = root_:FindById("skillBattleLabel")
    skillBattleArc_    = root_:FindById("skillBattleArc")
    skillUltCircle_    = root_:FindById("skillUltCircle")
    skillUltLabel_     = root_:FindById("skillUltLabel")
    skillUltArc_       = root_:FindById("skillUltArc")

    -- 缓存菱形引用
    for i = 1, CRIT_SEGMENTS do
        critDiamonds_[i] = root_:FindById("critDiamond_" .. i)
    end

    -- 绑定技能点击（必须设置到 props.onClick，框架 OnClick 检查 self.props.onClick）
    if skillBattleCircle_ then
        skillBattleCircle_:SetStyle({ cursor = "pointer" })
        skillBattleCircle_.props.onClick = function()
            CharacterPanel.onSkillClick_("battle")
        end
    end
    if skillUltCircle_ then
        skillUltCircle_:SetStyle({ cursor = "pointer" })
        skillUltCircle_.props.onClick = function()
            CharacterPanel.onSkillClick_("ultimate")
        end
    end

    -- 监听数值变化
    EventBus.on("combat_value_changed", CharacterPanel.onValueChanged_)
    EventBus.on("buff_changed", CharacterPanel.onBuffChanged_)
    EventBus.on("buff_expired", CharacterPanel.onBuffExpired_)
    EventBus.on("counter_progress_changed", CharacterPanel.onCounterProgressChanged_)

    return root_
end

--- 销毁
function CharacterPanel.destroy()
    EventBus.off("combat_value_changed", CharacterPanel.onValueChanged_)
    EventBus.off("buff_changed", CharacterPanel.onBuffChanged_)
    EventBus.off("buff_expired", CharacterPanel.onBuffExpired_)
    EventBus.off("counter_progress_changed", CharacterPanel.onCounterProgressChanged_)
    root_ = nil
    hpBar_ = nil
    hpLabel_ = nil
    shieldBar_ = nil
    shieldRow_ = nil
    shieldLabel_ = nil
    portrait_ = nil
    atkLabel_ = nil
    defLabel_ = nil
    magLabel_ = nil
    critLabel_ = nil
    critDiamonds_ = {}
    skillBattleCircle_ = nil
    skillBattleLabel_ = nil
    skillBattleArc_ = nil
    skillUltCircle_ = nil
    skillUltLabel_ = nil
    skillUltArc_ = nil
    onSkillBattleClick_ = nil
    onSkillUltClick_ = nil
    buffSection_ = nil
    buffWidgets_ = {}
    visibleBuffs_ = {}
    isVineOverride_ = false
    isSilenceOverride_ = false
    isSilenced_ = false
    entangleCounterSection_ = nil
    entangleCounterBar_ = nil
    entangleCounterLabel_ = nil
    entangleCounterThreshold_ = 4
    silenceCounterSection_ = nil
    silenceCounterBar_ = nil
    silenceCounterLabel_ = nil
    silenceCounterThreshold_ = 5
end

--- 注册技能点击回调
---@param skillType string "battle"|"ultimate"
---@param callback function
function CharacterPanel.setSkillCallback(skillType, callback)
    if skillType == "battle" then
        onSkillBattleClick_ = callback
    elseif skillType == "ultimate" then
        onSkillUltClick_ = callback
    end
end

-- ============================================================================
-- 事件处理
-- ============================================================================

--- 响应 combat_value_changed 事件
function CharacterPanel.onValueChanged_(data)
    if data.target ~= "player" then return end

    if data.field == "hp" then
        CharacterPanel.updateHp_(data.newValue, data.oldValue)
    elseif data.field == "shield" then
        CharacterPanel.updateShield_(data.newValue)
    elseif data.field == "critical" then
        CharacterPanel.updateCritical_(data.newValue, data.oldValue)
    elseif data.field == "charge" then
        CharacterPanel.updateCharge_(data.newValue, data.oldValue)
    elseif data.field == "ultCharge" then
        CharacterPanel.updateUltCharge_(data.newValue, data.oldValue)
    elseif data.field == "maxUltCharge" then
        maxUltCharge_ = data.newValue
        -- 用当前充能值刷新显示（分母已变）
        CharacterPanel.updateUltCharge_(currentUltCharge_)
    end
end

-- ============================================================================
-- HP / 护盾更新（原有逻辑保留）
-- ============================================================================

--- 更新 HP 显示
---@param hp number
---@param oldHp number|nil
function CharacterPanel.updateHp_(hp, oldHp)
    local pct = hp / maxHp_
    local pctClamped = math.max(0, math.min(1, pct))

    if hpBar_ then
        hpBar_:SetStyle({
            width = string.format("%.1f%%", pctClamped * 100),
            backgroundColor = getHpColor(pctClamped),
        })
    end

    if hpLabel_ then
        hpLabel_:SetStyle({ text = string.format("%d/%d", math.max(0, math.floor(hp)), math.floor(maxHp_)) })
    end

    -- 检查立绘阶段切换（藤蔓缠绕/禁魔状态下跳过，由 buff 系统控制立绘）
    local newStage = getPortraitStage(hp, maxHp_)
    if newStage ~= currentPortraitStage_ then
        currentPortraitStage_ = newStage
        if not isVineOverride_ and not isSilenceOverride_ and portrait_ and playerConfig_ and playerConfig_.portraits then
            portrait_:SetStyle({ backgroundImage = playerConfig_.portraits[newStage] })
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
    end

    -- 受击面板抖动 + 音效（仅掉血时触发）
    if oldHp and hp < oldHp and root_ then
        local BoardAnimator = require("Animation.BoardAnimator")
        BoardAnimator.playSFX(Config.SFX.TAKE_DAMAGE)
        root_:Animate({
            keyframes = {
                [0]    = { translateX = 0 },
                [0.15] = { translateX = -4 },
                [0.35] = { translateX = 4 },
                [0.55] = { translateX = -3 },
                [0.75] = { translateX = 1 },
                [1]    = { translateX = 0 },
            },
            duration = 0.2,
            easing = "linear",
        })
    end
end

--- 更新护盾显示
---@param shield number
function CharacterPanel.updateShield_(shield)
    if shieldRow_ then
        shieldRow_:SetStyle({ visible = shield > 0 })
    end
    if shieldBar_ then
        local pct = math.min(1, shield / 100)
        shieldBar_:SetStyle({ width = string.format("%.1f%%", pct * 100) })
    end
    if shieldLabel_ then
        shieldLabel_:SetStyle({ text = string.format("Shield: %d", math.floor(shield)) })
    end
end

-- ============================================================================
-- 会心条更新
-- ============================================================================

--- 更新会心条显示
---@param crit number 新会心值
---@param oldCrit number|nil 旧会心值
function CharacterPanel.updateCritical_(crit, oldCrit)
    local tier = getCritTier(crit)
    local tierColor = getCritTierColor(tier)
    local filledCount = math.floor(crit / CRIT_PER_SEGMENT)

    -- 更新菱形指示器
    for i = 1, CRIT_SEGMENTS do
        local diamond = critDiamonds_[i]
        if diamond then
            local filled = i <= filledCount
            diamond:SetStyle({
                backgroundColor = filled and tierColor or { 60, 60, 70, 200 },
                borderColor = filled and { 255, 255, 255, 120 } or { 80, 80, 90, 150 },
            })
        end
    end

    -- 更新数值文本
    if critLabel_ then
        critLabel_:SetStyle({
            text = string.format("%d/%d", math.floor(crit), CRIT_MAX),
            color = tierColor,
        })
    end

    -- 跨阈值时播放闪光动画 + 音效
    local oldTier = oldCrit and getCritTier(oldCrit) or 0
    if tier > oldTier then
        -- 播放对应阈值音效
        local BoardAnimator = require("Animation.BoardAnimator")
        if tier >= 100 then
            BoardAnimator.playSFX(Config.SFX.CRIT_THRESHOLD_100)
        elseif tier >= 50 then
            BoardAnimator.playSFX(Config.SFX.CRIT_THRESHOLD_50)
        elseif tier >= 25 then
            BoardAnimator.playSFX(Config.SFX.CRIT_THRESHOLD_25)
        end
        -- 对所有已填充的菱形播放脉冲
        for i = 1, filledCount do
            local diamond = critDiamonds_[i]
            if diamond then
                diamond:Animate({
                    keyframes = {
                        [0]   = { scale = 1.4, opacity = 0.6 },
                        [0.5] = { scale = 1.0, opacity = 1.0 },
                        [1]   = { scale = 1.0, opacity = 1.0 },
                    },
                    duration = 0.35,
                    easing = "easeOutBack",
                })
            end
        end
    end

    -- 会心跨越 50 阈值时，动态调整战技充能需求并刷新显示
    local newMaxCharge = (tier >= 50) and math.min(5, baseMaxCharge_) or baseMaxCharge_
    if newMaxCharge ~= maxCharge_ then
        maxCharge_ = newMaxCharge
        CharacterPanel.updateCharge_(currentCharge_)
    end
end

-- ============================================================================
-- 技能充能更新
-- ============================================================================

--- 更新战技充能显示
---@param charge number
---@param oldCharge number|nil
function CharacterPanel.updateCharge_(charge, oldCharge)
    currentCharge_ = charge
    -- 禁魔状态下仅缓存数值，不更新视觉（保持"禁魔"显示）
    if isSilenced_ then return end
    local isFull = charge >= maxCharge_
    local arcPct = maxCharge_ > 0 and math.min(1, charge / maxCharge_) or 0

    -- 更新进度弧
    if skillBattleArc_ then
        skillBattleArc_:SetStyle({
            height = string.format("%.0f%%", arcPct * 100),
            backgroundColor = isFull
                and { SKILL_COLOR_BATTLE[1], SKILL_COLOR_BATTLE[2], SKILL_COLOR_BATTLE[3], 80 }
                or { SKILL_COLOR_BATTLE[1], SKILL_COLOR_BATTLE[2], SKILL_COLOR_BATTLE[3], 40 },
        })
    end

    -- 更新数值标签
    if skillBattleLabel_ then
        skillBattleLabel_:SetStyle({
            text = isFull and "MAX" or string.format("%d/%d", math.floor(charge), math.floor(maxCharge_)),
            color = isFull and SKILL_COLOR_BATTLE or { 180, 180, 190, 200 },
        })
    end

    -- 更新圆圈边框
    if skillBattleCircle_ then
        skillBattleCircle_:SetStyle({
            borderWidth = isFull and 3 or 2,
            borderColor = isFull and SKILL_BORDER_BATTLE or SKILL_BORDER_INACTIVE,
            opacity = isFull and 1.0 or 0.8,
        })

        -- 充满时脉冲动画
        if isFull and (not oldCharge or oldCharge < maxCharge_) then
            skillBattleCircle_:Animate({
                keyframes = {
                    [0]   = { scale = 1.15 },
                    [0.5] = { scale = 1.0 },
                    [1]   = { scale = 1.0 },
                },
                duration = 0.3,
                easing = "easeOutBack",
            })
        end
    end
end

--- 更新大绝充能显示
---@param ultCharge number
---@param oldCharge number|nil
function CharacterPanel.updateUltCharge_(ultCharge, oldCharge)
    currentUltCharge_ = ultCharge
    -- 禁魔状态下仅缓存数值，不更新视觉（保持"禁魔"显示）
    if isSilenced_ then return end
    local isFull = ultCharge >= maxUltCharge_
    local arcPct = maxUltCharge_ > 0 and math.min(1, ultCharge / maxUltCharge_) or 0

    -- 更新进度弧
    if skillUltArc_ then
        skillUltArc_:SetStyle({
            height = string.format("%.0f%%", arcPct * 100),
            backgroundColor = isFull
                and { SKILL_COLOR_ULTIMATE[1], SKILL_COLOR_ULTIMATE[2], SKILL_COLOR_ULTIMATE[3], 80 }
                or { SKILL_COLOR_ULTIMATE[1], SKILL_COLOR_ULTIMATE[2], SKILL_COLOR_ULTIMATE[3], 40 },
        })
    end

    -- 更新数值标签
    if skillUltLabel_ then
        skillUltLabel_:SetStyle({
            text = isFull and "MAX" or string.format("%d/%d", math.floor(ultCharge), math.floor(maxUltCharge_)),
            color = isFull and SKILL_COLOR_ULTIMATE or { 180, 180, 190, 200 },
        })
    end

    -- 更新圆圈边框
    if skillUltCircle_ then
        skillUltCircle_:SetStyle({
            borderWidth = isFull and 3 or 2,
            borderColor = isFull and SKILL_BORDER_ULTIMATE or SKILL_BORDER_INACTIVE,
            opacity = isFull and 1.0 or 0.8,
        })

        -- 充满时脉冲动画
        if isFull and (not oldCharge or oldCharge < maxUltCharge_) then
            skillUltCircle_:Animate({
                keyframes = {
                    [0]   = { scale = 1.15 },
                    [0.5] = { scale = 1.0 },
                    [1]   = { scale = 1.0 },
                },
                duration = 0.3,
                easing = "easeOutBack",
            })
        end
    end
end

-- ============================================================================
-- 技能点击交互
-- ============================================================================

-- 禁魔禁用色
local SKILL_COLOR_SILENCED    = { 100, 70, 140, 255 }    -- 暗紫色
local SKILL_BORDER_SILENCED   = { 120, 80, 160, 200 }

--- 更新技能按钮的禁魔视觉状态
---@param silenced boolean
function CharacterPanel.updateSilenceVisual_(silenced)
    isSilenced_ = silenced

    if silenced then
        -- 战技圆圈禁用态
        if skillBattleCircle_ then
            skillBattleCircle_:SetStyle({
                borderWidth = 2,
                borderColor = SKILL_BORDER_SILENCED,
                opacity = 0.5,
            })
        end
        -- 大绝圆圈禁用态
        if skillUltCircle_ then
            skillUltCircle_:SetStyle({
                borderWidth = 2,
                borderColor = SKILL_BORDER_SILENCED,
                opacity = 0.5,
            })
        end
        -- 战技标签
        if skillBattleLabel_ then
            skillBattleLabel_:SetStyle({
                text = "禁魔",
                color = SKILL_COLOR_SILENCED,
            })
        end
        -- 大绝标签
        if skillUltLabel_ then
            skillUltLabel_:SetStyle({
                text = "禁魔",
                color = SKILL_COLOR_SILENCED,
            })
        end
    else
        -- 恢复正常：刷新战技和大绝的当前状态
        CharacterPanel.updateCharge_(currentCharge_)
        CharacterPanel.updateUltCharge_(currentUltCharge_)
    end
end

--- 技能按钮点击处理
---@param skillType string "battle"|"ultimate"
function CharacterPanel.onSkillClick_(skillType)
    -- 禁魔状态下阻止技能使用
    if isSilenced_ then
        CharacterPanel.shakeSkillCircle_(skillType)
        return
    end

    if skillType == "battle" then
        if onSkillBattleClick_ then
            onSkillBattleClick_()
        else
            -- 未注册回调，摇头提示
            CharacterPanel.shakeSkillCircle_("battle")
        end
    elseif skillType == "ultimate" then
        if onSkillUltClick_ then
            onSkillUltClick_()
        else
            CharacterPanel.shakeSkillCircle_("ultimate")
        end
    end
end

--- 技能圆圈抖动动画（充能不足时）
---@param skillType string "battle"|"ultimate"
function CharacterPanel.shakeSkillCircle_(skillType)
    local circle = skillType == "battle" and skillBattleCircle_ or skillUltCircle_
    if not circle then return end
    circle:Animate({
        keyframes = {
            [0]    = { translateX = 0 },
            [0.2]  = { translateX = -3 },
            [0.4]  = { translateX = 3 },
            [0.6]  = { translateX = -2 },
            [0.8]  = { translateX = 1 },
            [1]    = { translateX = 0 },
        },
        duration = 0.25,
        easing = "linear",
    })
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

--- 动态创建一个 buff widget 并添加到 buffSection
---@param buffId string
---@param stacks number
---@return table { wrapper, container, stacksLabel }
local function createBuffWidget(buffId, stacks)
    local disp = getBuffDisplay(buffId)

    -- 内部 badge（图标 + 名称 + 层数）
    local badge = UI.Panel {
        id = "buff_badge_" .. buffId,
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
                id = "buffStacks_" .. buffId,
                text = "×" .. tostring(math.floor(stacks)),
                fontSize = 10,
                color = disp.color,
                fontWeight = "bold",
            },
        },
    }

    -- 用 SkillTooltip 包裹以支持悬停详情
    local typeLabel = disp.positive and "增益" or "减益"
    -- 根据 buff 类型设置不同的详情文本
    local detailsText = "每回合衰减1层"
    if buffId == "silence" then
        detailsText = "消除反制宝石解除"
    elseif buffId == "entangle" then
        detailsText = "消除反制宝石削减层数"
    end
    local wrapper = SkillTooltip {
        id = "buffTooltip_" .. buffId,
        title = disp.name,
        desc = disp.desc,
        richDesc = {
            { text = "类型: " .. typeLabel, color = disp.positive
                and { 100, 220, 255, 230 }
                or { 255, 100, 100, 230 } },
            { text = "当前层数: " .. tostring(math.floor(stacks)),
              color = disp.tipColor },
        },
        details = detailsText,
        delay = 0.15,
        maxWidth = 200,
        children = { badge },
    }

    return {
        wrapper     = wrapper,
        container   = badge,
        stacksLabel = nil,  -- 稍后通过 FindById 获取
    }
end

--- 响应 buff_changed 事件
---@param data table { target, buffId, oldStacks, newStacks, delta }
function CharacterPanel.onBuffChanged_(data)
    if data.target ~= "player" then return end

    local buffId = data.buffId
    local newStacks = data.newStacks or 0
    local oldStacks = data.oldStacks or 0

    if newStacks > 0 then
        local widget = buffWidgets_[buffId]

        if not widget then
            -- 首次出现：动态创建 buff widget
            widget = createBuffWidget(buffId, newStacks)
            buffWidgets_[buffId] = widget

            -- 添加到 buffSection
            if buffSection_ then
                buffSection_:AddChild(widget.wrapper)
                -- 获取层数 Label 引用
                widget.stacksLabel = buffSection_:FindById("buffStacks_" .. buffId)
            end
        end

        -- 更新层数文本
        if widget.stacksLabel then
            widget.stacksLabel:SetStyle({
                text = "×" .. tostring(math.floor(newStacks)),
            })
        end

        -- 更新 tooltip 的 richDesc 层数显示
        if widget.wrapper and widget.wrapper.richDesc_ then
            local disp = getBuffDisplay(buffId)
            widget.wrapper.richDesc_[2] = {
                text = "当前层数: " .. tostring(math.floor(newStacks)),
                color = disp.tipColor,
            }
        end

        visibleBuffs_[buffId] = true

        -- 层数增加时播放脉冲动画
        if newStacks > oldStacks and widget.container then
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

        -- 缠绕 debuff 出现时显示反制进度条
        if buffId == "entangle" and entangleCounterSection_ then
            entangleCounterSection_:SetStyle({ visible = true })
        end

        -- 藤蔓缠绕立绘覆盖：entangle buff 存在时无视 HP 阶段，强制切换为 vine 立绘
        if buffId == "entangle" and not isVineOverride_ then
            isVineOverride_ = true
            if portrait_ and playerConfig_ and playerConfig_.portraitVine then
                portrait_:SetStyle({ backgroundImage = playerConfig_.portraitVine })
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
        end

        -- 禁魔技能禁用：silence buff 出现时禁用战技和大绝
        if buffId == "silence" and not isSilenced_ then
            CharacterPanel.updateSilenceVisual_(true)
        end

        -- 禁魔反制进度条显示
        if buffId == "silence" and silenceCounterSection_ then
            silenceCounterSection_:SetStyle({ visible = true })
        end

        -- 禁魔立绘覆盖：silence buff 存在时无视 HP 阶段，强制切换为 stone 立绘
        -- 注意：藤蔓缠绕优先级更高，同时存在时不覆盖
        if buffId == "silence" and not isSilenceOverride_ and not isVineOverride_ then
            isSilenceOverride_ = true
            if portrait_ and playerConfig_ and playerConfig_.portraitStone then
                portrait_:SetStyle({ backgroundImage = playerConfig_.portraitStone })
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
        end
    else
        -- 层数归零，移除 widget
        CharacterPanel.removeBuff_(buffId)
    end
end

--- 响应 buff_expired 事件
---@param data table { target, buffId }
function CharacterPanel.onBuffExpired_(data)
    if data.target ~= "player" then return end
    CharacterPanel.removeBuff_(data.buffId)
end

--- 移除指定 buff widget，无活跃 buff 时隐藏整个区域
---@param buffId string
function CharacterPanel.removeBuff_(buffId)
    visibleBuffs_[buffId] = nil
    local widget = buffWidgets_[buffId]
    if widget then
        -- 从 buffSection 移除 widget
        if buffSection_ and widget.wrapper then
            buffSection_:RemoveChild(widget.wrapper)
        end
        buffWidgets_[buffId] = nil
    end

    -- 缠绕移除时隐藏反制进度条并重置显示，恢复立绘
    if buffId == "entangle" then
        if entangleCounterSection_ then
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

        -- 恢复立绘：如果禁魔仍在，切回禁魔立绘；否则恢复 HP 阶段立绘
        if isVineOverride_ then
            isVineOverride_ = false
            if portrait_ and playerConfig_ then
                if isSilenceOverride_ and playerConfig_.portraitStone then
                    portrait_:SetStyle({ backgroundImage = playerConfig_.portraitStone })
                elseif playerConfig_.portraits then
                    portrait_:SetStyle({ backgroundImage = playerConfig_.portraits[currentPortraitStage_] })
                end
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
        end
    end

    -- 禁魔移除时恢复技能按钮、隐藏反制进度条、恢复立绘
    if buffId == "silence" then
        if isSilenced_ then
            CharacterPanel.updateSilenceVisual_(false)
        end
        -- 隐藏并重置禁魔反制进度条
        if silenceCounterSection_ then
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
        if isSilenceOverride_ then
            isSilenceOverride_ = false
            -- 如果藤蔓缠绕仍在，不恢复（vine 优先级更高，立绘已是 vine）
            if not isVineOverride_ and portrait_ and playerConfig_ and playerConfig_.portraits then
                portrait_:SetStyle({ backgroundImage = playerConfig_.portraits[currentPortraitStage_] })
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
        end
    end

    -- 检查是否还有其他活跃 buff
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
-- 粒子飞行目标位置
-- ============================================================================

--- 获取粒子飞行目标位置（各关键 UI 元素的绝对坐标中心）
--- 需要在 UI 布局完成后调用（至少一帧后）
---@return table positions { portrait={x,y}, shield={x,y}, hpBar={x,y}, skillBattle={x,y}, skillUlt={x,y}, root={x,y} }
function CharacterPanel.getTargetPositions()
    local positions = {}

    -- 立绘中心（用于 PLAYER_TOKEN 充能粒子）
    if portrait_ and portrait_.GetAbsolutePosition then
        local ax, ay = portrait_:GetAbsolutePosition()
        local w = portrait_.layoutWidth or 60
        local h = portrait_.layoutHeight or 80
        positions.portrait = { x = ax + w / 2, y = ay + h / 2 }
    end

    -- 护盾条中心（用于 DEFENSE 粒子）
    if shieldRow_ and shieldRow_.GetAbsolutePosition then
        local ax, ay = shieldRow_:GetAbsolutePosition()
        local w = shieldRow_.layoutWidth or 60
        local h = shieldRow_.layoutHeight or 16
        positions.shield = { x = ax + w / 2, y = ay + h / 2 }
    end

    -- HP 条中心（用于回退定位）
    if hpBar_ and hpBar_.GetAbsolutePosition then
        local ax, ay = hpBar_:GetAbsolutePosition()
        local w = hpBar_.layoutWidth or 60
        local h = hpBar_.layoutHeight or 10
        positions.hpBar = { x = ax + w / 2, y = ay + h / 2 }
    end

    -- 战技充能圈中心（用于充能宝石粒子）
    if skillBattleCircle_ and skillBattleCircle_.GetAbsolutePosition then
        local ax, ay = skillBattleCircle_:GetAbsolutePosition()
        local w = skillBattleCircle_.layoutWidth or 40
        local h = skillBattleCircle_.layoutHeight or 40
        positions.skillBattle = { x = ax + w / 2, y = ay + h / 2 }
    end

    -- 大绝充能圈中心
    if skillUltCircle_ and skillUltCircle_.GetAbsolutePosition then
        local ax, ay = skillUltCircle_:GetAbsolutePosition()
        local w = skillUltCircle_.layoutWidth or 40
        local h = skillUltCircle_.layoutHeight or 40
        positions.skillUlt = { x = ax + w / 2, y = ay + h / 2 }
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

-- ============================================================================
-- 缠绕反制进度更新
-- ============================================================================

--- 响应 counter_progress_changed 事件（处理食人花缠绕反制 + 禁魔石像禁魔反制进度）
---@param data table { enemyId, progress, threshold, silenceProgress?, silenceThreshold? }
function CharacterPanel.onCounterProgressChanged_(data)
    -- 缠绕反制（ManEaterFlower）
    if data.entangleProgress then
        local progress  = data.entangleProgress  or 0
        local threshold = data.entangleThreshold or entangleCounterThreshold_
        entangleCounterThreshold_ = threshold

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

    -- 禁魔反制（SilenceStoneGolem）
    if data.enemyId == "SilenceStoneGolem" and data.silenceProgress then
        local progress  = data.silenceProgress  or 0
        local threshold = data.silenceThreshold or silenceCounterThreshold_
        silenceCounterThreshold_ = threshold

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
end

return CharacterPanel
