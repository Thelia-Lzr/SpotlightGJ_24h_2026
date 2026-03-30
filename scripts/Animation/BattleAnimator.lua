-- ============================================================================
-- Animation/BattleAnimator.lua - 战斗动效
-- 伤害数字弹出（0.3s 合并窗口）、护盾格挡/破碎音效
-- 监听 combat_value_changed 事件，在目标面板附近显示浮动数字
-- ============================================================================

local UI       = require("urhox-libs/UI")
local Config   = require("Core.Config")
local EventBus = require("Core.EventBus")

local BattleAnimator = {}

-- 数字合并窗口配置
local MERGE_WINDOW     = 0.3   -- 合并窗口时长（秒）
local POPUP_DURATION   = 0.75  -- 数字弹出总动画时长
local POPUP_FLOAT_Y    = 30    -- 向上飘动距离

-- 浮动数字颜色
local NUMBER_COLORS = {
    damage_physical = { 255, 255, 255, 255 },     -- 白色
    damage_magical  = { 180, 130, 255, 255 },     -- 蓝紫
    damage_true     = { 255, 220, 80, 255 },      -- 金色
    heal            = { 100, 220, 100, 255 },     -- 绿色
    shield_gain     = { 100, 180, 255, 255 },     -- 蓝色
    shield_block    = { 70, 140, 230, 255 },      -- 深蓝
    critical        = { 255, 220, 50, 255 },      -- 黄色
    charge          = { 80, 210, 120, 255 },      -- 绿色
}

-- 活跃的合并槽：key → { value, timer, widget, category, target }
local mergeSlots_ = {}

-- 覆盖层引用
---@type table|nil
local overlayLayer_ = nil

-- 音频节点
---@type Node|nil
local audioNode_ = nil

-- ============================================================================
-- 初始化 / 销毁
-- ============================================================================

--- 初始化 BattleAnimator
---@param overlayLayer table UI.Panel（absolute 定位，覆盖整个 BattleScreen）
function BattleAnimator.init(overlayLayer)
    overlayLayer_ = overlayLayer
    mergeSlots_ = {}
    BattleAnimator.bindEvents_()
    print("[BattleAnimator] Initialized")
end

--- 销毁
function BattleAnimator.destroy()
    BattleAnimator.unbindEvents_()
    overlayLayer_ = nil
    mergeSlots_ = {}
    audioNode_ = nil
end

--- 每帧更新（驱动合并窗口计时器）
---@param dt number
function BattleAnimator.tick(dt)
    local expired = {}
    for key, slot in pairs(mergeSlots_) do
        slot.timer = slot.timer - dt
        if slot.timer <= 0 then
            expired[#expired + 1] = key
        end
    end

    for _, key in ipairs(expired) do
        local slot = mergeSlots_[key]
        if slot then
            BattleAnimator.flushSlot_(slot)
            mergeSlots_[key] = nil
        end
    end
end

-- ============================================================================
-- 音效
-- ============================================================================

--- 播放音效
---@param sfxPath string
function BattleAnimator.playSFX_(sfxPath)
    if not sfxPath or sfxPath == "" then return end
    local BoardAnimator = require("Animation.BoardAnimator")
    BoardAnimator.playSFX(sfxPath)
end

-- ============================================================================
-- 事件绑定
-- ============================================================================

function BattleAnimator.bindEvents_()
    BattleAnimator.onValueChanged_ = function(data)
        BattleAnimator.handleValueChanged_(data)
    end
    BattleAnimator.onEnemyAttack_ = function(data)
        BattleAnimator.playSlashEffect_("player", data.damage or 0)
    end
    EventBus.on("combat_value_changed", BattleAnimator.onValueChanged_)
    EventBus.on("enemy_attack", BattleAnimator.onEnemyAttack_)
end

function BattleAnimator.unbindEvents_()
    if BattleAnimator.onValueChanged_ then
        EventBus.off("combat_value_changed", BattleAnimator.onValueChanged_)
    end
    if BattleAnimator.onEnemyAttack_ then
        EventBus.off("enemy_attack", BattleAnimator.onEnemyAttack_)
    end
end

-- ============================================================================
-- 核心：数值变化 → 数字弹出
-- ============================================================================

--- 处理数值变化事件
---@param data table { target, field, oldValue, newValue, source }
function BattleAnimator.handleValueChanged_(data)
    local target = data.target    -- "player" | "enemy"
    local field  = data.field     -- "hp" | "shield" | "critical" | "charge" | "ultCharge"
    local old    = data.oldValue
    local new    = data.newValue
    local source = data.source or ""
    local delta  = new - old

    if delta == 0 then return end

    -- 分类处理
    if field == "hp" then
        if delta < 0 then
            -- 扣血 → 伤害数字
            local category = BattleAnimator.getDamageCategory_(source)
            BattleAnimator.mergeNumber_(target, "damage", category, math.abs(delta))

            -- 玩家攻击敌人时也播放斩击特效
            if target == "enemy" then
                BattleAnimator.playSlashEffect_("enemy", math.abs(delta))
            end
        else
            -- 回血 → 回复数字
            BattleAnimator.mergeNumber_(target, "heal", "heal", delta)
        end

    elseif field == "shield" then
        if delta > 0 then
            -- 加盾 → 蓝色 +N
            BattleAnimator.mergeNumber_(target, "shield_gain", "shield_gain", delta)
        else
            -- 扣盾
            local absVal = math.abs(delta)
            if new <= 0 then
                -- 护盾碎裂
                BattleAnimator.playSFX_(Config.SFX.SHIELD_BREAK)
                print(string.format("[BattleAnimator] Shield BREAK on %s!", target))
            else
                -- 护盾格挡
                BattleAnimator.playSFX_(Config.SFX.SHIELD_BLOCK)
            end
            BattleAnimator.mergeNumber_(target, "shield_block", "shield_block", absVal)
        end

    elseif field == "critical" then
        if delta > 0 then
            BattleAnimator.mergeNumber_(target, "critical", "critical", delta)
        end

    elseif field == "charge" then
        if delta > 0 then
            BattleAnimator.mergeNumber_(target, "charge", "charge", delta)
        end

    -- ultCharge 不显示浮动数字（由 UI 充能条视觉表现）
    end
end

--- 根据 source 判断伤害类别
---@param source string
---@return string category "damage_physical" | "damage_magical" | "damage_true"
function BattleAnimator.getDamageCategory_(source)
    if source:find("magical") then
        return "damage_magical"
    elseif source:find("true") then
        return "damage_true"
    else
        return "damage_physical"
    end
end

-- ============================================================================
-- 合并窗口
-- ============================================================================

--- 将数值推入合并窗口
---@param target string "player" | "enemy"
---@param slotType string 合并槽类型标识
---@param category string 颜色分类
---@param value number 增量值（正数）
function BattleAnimator.mergeNumber_(target, slotType, category, value)
    local key = target .. "_" .. slotType

    local slot = mergeSlots_[key]
    if slot then
        -- 已有槽位：合并数值，重置计时器
        slot.value = slot.value + value
        slot.timer = MERGE_WINDOW
        -- 更新已存在的 widget 文本（跳动效果）
        if slot.widget then
            local prefix = BattleAnimator.getPrefix_(slotType)
            slot.widget:SetText(prefix .. math.floor(slot.value + 0.5))
            -- 跳动动画
            slot.widget:Animate({
                keyframes = {
                    [0]   = { scale = 1.3 },
                    [0.5] = { scale = 1.0 },
                    [1]   = { scale = 1.0 },
                },
                duration = 0.15,
                easing = "easeOutBack",
            })
        end
    else
        -- 新建合并槽
        local widget = BattleAnimator.createNumberWidget_(target, category, value, slotType)
        mergeSlots_[key] = {
            value    = value,
            timer    = MERGE_WINDOW,
            widget   = widget,
            category = category,
            target   = target,
            slotType = slotType,
        }
    end
end

--- 合并窗口到期 → 播放飘走动画 + 音效
---@param slot table
function BattleAnimator.flushSlot_(slot)
    -- 伤害数字音效
    if slot.slotType == "damage" or slot.slotType:find("damage") then
        BattleAnimator.playSFX_(Config.SFX.DAMAGE_NUMBER)
    end

    local widget = slot.widget
    if not widget then return end

    -- 向上飘出 + 淡出
    widget:Animate({
        keyframes = {
            [0]   = { translateY = 0, opacity = 1, scale = 1.0 },
            [0.3] = { translateY = -POPUP_FLOAT_Y * 0.4, opacity = 1, scale = 1.0 },
            [1]   = { translateY = -POPUP_FLOAT_Y, opacity = 0, scale = 0.8 },
        },
        duration = POPUP_DURATION - MERGE_WINDOW,
        easing = "easeOut",
        fillMode = "forwards",
        onComplete = function()
            if widget then widget:Destroy() end
        end,
    })
end

-- ============================================================================
-- Widget 创建
-- ============================================================================

--- 获取数字前缀
---@param slotType string
---@return string
function BattleAnimator.getPrefix_(slotType)
    if slotType == "damage" then
        return "-"
    elseif slotType == "heal" then
        return "+"
    elseif slotType == "shield_gain" then
        return "+"
    elseif slotType == "shield_block" then
        return "-"
    elseif slotType == "critical" or slotType == "charge" then
        return "+"
    end
    return ""
end

--- 创建浮动数字 widget
---@param target string
---@param category string
---@param value number
---@param slotType string
---@return table widget
function BattleAnimator.createNumberWidget_(target, category, value, slotType)
    if not overlayLayer_ then return nil end

    local color = NUMBER_COLORS[category] or { 255, 255, 255, 255 }
    local prefix = BattleAnimator.getPrefix_(slotType)

    -- 估算屏幕坐标（使用 UI 设计坐标系）
    local sw = UI.GetWidth()
    local sh = UI.GetHeight()

    -- 目标位置：player → 左栏中央偏上，enemy → 右栏中央偏上
    local posX, posY
    if target == "player" then
        posX = sw * 0.09
        posY = sh * 0.30
    else
        posX = sw * 0.91
        posY = sh * 0.30
    end

    -- 随机微偏移，避免完全重叠
    posX = posX + (math.random() - 0.5) * 20
    posY = posY + (math.random() - 0.5) * 10

    local fontSize = 16
    if slotType == "damage" then
        fontSize = 20  -- 伤害数字较大
    end

    local widget = UI.Label {
        position = "absolute",
        left = posX - 30,
        top = posY,
        width = 60,
        text = prefix .. math.floor(value + 0.5),
        fontSize = fontSize,
        color = color,
        textAlign = "center",
        fontWeight = "bold",
        pointerEvents = "none",
    }

    overlayLayer_:AddChild(widget)

    -- 弹入动画（scale 200% → 100%）
    widget:Animate({
        keyframes = {
            [0]   = { scale = 2.0, opacity = 0.5 },
            [0.5] = { scale = 1.0, opacity = 1.0 },
            [1]   = { scale = 1.0, opacity = 1.0 },
        },
        duration = 0.15,
        easing = "easeOutBack",
    })

    return widget
end

-- ============================================================================
-- 斩击特效（敌方攻击时在目标面板上显示）
-- ============================================================================

--- 斩击特效常量
local SLASH_DURATION = 0.35
local SLASH_COLOR = { 255, 50, 40, 230 }
local SLASH_GLOW_COLOR = { 255, 80, 60, 100 }
local SLASH_WIDTH = 130
local SLASH_THICKNESS = 5
local SLASH_GLOW_THICKNESS = 14

--- 创建单条斩痕 widget
---@param posX number 中心 X
---@param posY number 中心 Y
---@param angle number 旋转角度（度）
---@param delay number 延迟时间
---@return table widget
function BattleAnimator.createSlashLine_(posX, posY, angle, delay)
    if not overlayLayer_ then return nil end

    -- 外层发光层（更宽更柔和，模拟光晕）
    local glow = UI.Panel {
        position = "absolute",
        left = posX - SLASH_WIDTH / 2,
        top = posY - SLASH_GLOW_THICKNESS / 2,
        width = SLASH_WIDTH,
        height = SLASH_GLOW_THICKNESS,
        backgroundColor = SLASH_GLOW_COLOR,
        borderRadius = SLASH_GLOW_THICKNESS / 2,
        transform = { rotate = angle },
        opacity = 0,
        pointerEvents = "none",
    }
    overlayLayer_:AddChild(glow)

    -- 内层实线（更亮更细）
    local line = UI.Panel {
        position = "absolute",
        left = posX - SLASH_WIDTH / 2,
        top = posY - SLASH_THICKNESS / 2,
        width = SLASH_WIDTH,
        height = SLASH_THICKNESS,
        backgroundColor = SLASH_COLOR,
        borderRadius = SLASH_THICKNESS / 2,
        transform = { rotate = angle },
        opacity = 0,
        pointerEvents = "none",
    }
    overlayLayer_:AddChild(line)

    -- 延迟后播放（传入 angle 以在动画中保持旋转）
    if delay <= 0 then
        BattleAnimator.animateSlashLine_(line, angle)
        BattleAnimator.animateSlashLine_(glow, angle)
    else
        line:Animate({
            keyframes = { [0] = { opacity = 0 }, [1] = { opacity = 0 } },
            duration = delay,
            fillMode = "forwards",
            onComplete = function()
                BattleAnimator.animateSlashLine_(line, angle)
            end,
        })
        glow:Animate({
            keyframes = { [0] = { opacity = 0 }, [1] = { opacity = 0 } },
            duration = delay,
            fillMode = "forwards",
            onComplete = function()
                BattleAnimator.animateSlashLine_(glow, angle)
            end,
        })
    end

    return line
end

--- 播放单条斩痕动画（关键帧中保持 rotate，防止被 scaleX 覆盖）
---@param line table widget
---@param angle number 旋转角度
function BattleAnimator.animateSlashLine_(line, angle)
    if not line then return end
    line:Animate({
        keyframes = {
            [0]   = { opacity = 0, scaleX = 0.3, rotate = angle },
            [0.2] = { opacity = 1, scaleX = 1.0, rotate = angle },
            [0.5] = { opacity = 0.8, scaleX = 1.0, rotate = angle },
            [1]   = { opacity = 0, scaleX = 1.2, rotate = angle },
        },
        duration = SLASH_DURATION,
        easing = "easeOut",
        fillMode = "forwards",
        onComplete = function()
            if line then line:Destroy() end
        end,
    })
end

--- 播放斩击特效（X 形双斩痕 + 碎片 + 面板泛红）
---@param target string "player"|"enemy"
---@param damage number 伤害值（用于判定强度，预留）
function BattleAnimator.playSlashEffect_(target, damage)
    if not overlayLayer_ then return end

    local sw = UI.GetWidth()
    local sh = UI.GetHeight()

    -- 目标中心位置
    local cx, cy
    if target == "player" then
        cx = sw * 0.09
        cy = sh * 0.45
    else
        cx = sw * 0.91
        cy = sh * 0.45
    end

    -- 双斩痕：X 形斜劈，-50° 和 50°，第二条延迟 0.08s
    BattleAnimator.createSlashLine_(cx, cy, -50, 0)
    BattleAnimator.createSlashLine_(cx, cy, 50, 0.08)

    -- 碎片散射（6~8 个小碎片从中心飞散）
    BattleAnimator.spawnDebris_(cx, cy)

    -- 面板泛红闪烁
    BattleAnimator.playHitFlash_(cx, cy)
end

-- ============================================================================
-- 碎片散射特效
-- ============================================================================

--- 在指定位置生成碎片散射
---@param cx number 中心 X
---@param cy number 中心 Y
function BattleAnimator.spawnDebris_(cx, cy)
    if not overlayLayer_ then return end

    local debrisCount = math.random(6, 8)
    for i = 1, debrisCount do
        local size = math.random(3, 6)
        local angle = math.random() * 360
        local dist = math.random(30, 65)
        local rad = math.rad(angle)
        local dx = math.cos(rad) * dist
        local dy = math.sin(rad) * dist

        local alpha = math.random(180, 240)
        local piece = UI.Panel {
            position = "absolute",
            left = cx - size / 2,
            top = cy - size / 2,
            width = size,
            height = size,
            backgroundColor = { 255, math.random(40, 90), math.random(30, 60), alpha },
            borderRadius = math.random(0, 1) == 0 and 0 or size / 2,
            transform = { rotate = math.random(0, 90) },
            opacity = 0,
            pointerEvents = "none",
        }
        overlayLayer_:AddChild(piece)

        piece:Animate({
            keyframes = {
                [0]   = { opacity = 1, translateX = 0, translateY = 0, scale = 1.0 },
                [0.5] = { opacity = 0.8, translateX = dx * 0.7, translateY = dy * 0.7, scale = 0.8 },
                [1]   = { opacity = 0, translateX = dx, translateY = dy, scale = 0.3 },
            },
            duration = 0.3 + math.random() * 0.15,
            easing = "easeOut",
            fillMode = "forwards",
            onComplete = function()
                if piece then piece:Destroy() end
            end,
        })
    end
end

-- ============================================================================
-- 受击面板泛红闪烁
-- ============================================================================

--- 在受击位置播放红色闪光覆盖
---@param cx number 中心 X
---@param cy number 中心 Y
function BattleAnimator.playHitFlash_(cx, cy)
    if not overlayLayer_ then return end

    -- 红色圆形闪光
    local flash = UI.Panel {
        position = "absolute",
        left = cx - 70,
        top = cy - 70,
        width = 140,
        height = 140,
        borderRadius = 70,
        backgroundColor = { 255, 30, 20, 0 },
        pointerEvents = "none",
    }
    overlayLayer_:AddChild(flash)

    flash:Animate({
        keyframes = {
            [0]   = { opacity = 0, scale = 0.4 },
            [0.25] = { opacity = 0.35, scale = 1.0 },
            [1]   = { opacity = 0, scale = 1.4 },
        },
        duration = 0.3,
        easing = "easeOut",
        fillMode = "forwards",
        onComplete = function()
            if flash then flash:Destroy() end
        end,
    })

    -- 面板区域泛红矩形（覆盖整个面板区域短暂泛红）
    local sw = UI.GetWidth()
    local sh = UI.GetHeight()
    local panelW = sw * 0.18
    local panelH = sh * 0.55
    local redOverlay = UI.Panel {
        position = "absolute",
        left = cx - panelW / 2,
        top = cy - panelH / 2,
        width = panelW,
        height = panelH,
        borderRadius = 10,
        backgroundColor = { 255, 20, 20, 0 },
        pointerEvents = "none",
    }
    overlayLayer_:AddChild(redOverlay)

    redOverlay:Animate({
        keyframes = {
            [0]   = { opacity = 0 },
            [0.2] = { opacity = 0.18 },
            [0.5] = { opacity = 0.10 },
            [1]   = { opacity = 0 },
        },
        duration = 0.35,
        easing = "easeOut",
        fillMode = "forwards",
        onComplete = function()
            if redOverlay then redOverlay:Destroy() end
        end,
    })
end

return BattleAnimator
