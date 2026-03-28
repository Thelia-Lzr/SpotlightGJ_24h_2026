-- ============================================================================
-- Animation/BoardAnimator.lua - 棋盘动效
-- 交换(0.15s)、消除(高亮+缩放)、下落(重力加速)、combo 文字
-- 动效完成后通过 EventBus 发射 anim_complete 事件
-- 音效统一在此播放
-- ============================================================================

local UI       = require("urhox-libs/UI")
local Config   = require("Core.Config")
local EventBus = require("Core.EventBus")

local BoardAnimator = {}

-- 布局常量缓存（与 BoardView 同步）
local CELL_TOTAL_  = Config.UI.GEM_SIZE + Config.UI.GEM_GAP   -- 71
local GEM_DISPLAY_ = Config.UI.GEM_SIZE - Config.UI.GEM_INSET * 2  -- 60
local BOARD_PAD_   = Config.UI.BOARD_PADDING  -- 73

-- 音频节点（延迟初始化）
---@type Node|nil
local audioNode_ = nil

---@type table|nil  -- BoardView 模块引用
local boardView_ = nil

--- 初始化（传入 BoardView 引用用于操作 widget）
---@param boardViewModule table BoardView 模块
function BoardAnimator.init(boardViewModule)
    boardView_ = boardViewModule
    BoardAnimator.bindEvents_()
end

--- 销毁
function BoardAnimator.destroy()
    BoardAnimator.unbindEvents_()
    boardView_ = nil
    audioNode_ = nil
end

-- ============================================================================
-- 音效播放
-- ============================================================================

--- 播放音效
---@param sfxPath string 音效文件路径
function BoardAnimator.playSFX(sfxPath)
    if not sfxPath or sfxPath == "" then return end

    -- 延迟创建音频节点
    if not audioNode_ then
        ---@type Scene
        local tempScene = Scene()
        audioNode_ = tempScene:CreateChild("SFX")
        audioNode_:CreateComponent("SoundSource")
    end

    local sound = cache:GetResource("Sound", sfxPath)
    if sound then
        local source = audioNode_:GetComponent("SoundSource")
        if source then
            source:Play(sound)
        end
    end
end

-- ============================================================================
-- 事件绑定
-- ============================================================================

function BoardAnimator.bindEvents_()
    BoardAnimator.onGemSelected_ = function(data)
        BoardAnimator.playSFX(Config.SFX.GEM_SELECT)
    end
    BoardAnimator.onRequestSwapAnim_ = function(data)
        BoardAnimator.playSFX(Config.SFX.GEM_SWAP)
        BoardAnimator.playSwap(data)
    end
    BoardAnimator.onSwapFailed_ = function(data)
        BoardAnimator.playSwapFail(data)
    end
    BoardAnimator.onRequestRemoveAnim_ = function(data)
        BoardAnimator.playRemove(data)
    end
    BoardAnimator.onRequestDropAnim_ = function(data)
        BoardAnimator.playDrop(data)
    end
    BoardAnimator.onRequestSpecialTriggerAnim_ = function(data)
        BoardAnimator.playSpecialTrigger(data)
    end
    BoardAnimator.onRequestSynthesisAnim_ = function(data)
        BoardAnimator.playSynthesis(data)
    end

    EventBus.on("gem_selected", BoardAnimator.onGemSelected_)
    EventBus.on("request_swap_anim", BoardAnimator.onRequestSwapAnim_)
    EventBus.on("swap_failed", BoardAnimator.onSwapFailed_)
    EventBus.on("request_remove_anim", BoardAnimator.onRequestRemoveAnim_)
    EventBus.on("request_drop_anim", BoardAnimator.onRequestDropAnim_)
    EventBus.on("request_special_trigger_anim", BoardAnimator.onRequestSpecialTriggerAnim_)
    EventBus.on("request_synthesis_anim", BoardAnimator.onRequestSynthesisAnim_)
end

function BoardAnimator.unbindEvents_()
    EventBus.off("gem_selected", BoardAnimator.onGemSelected_)
    EventBus.off("request_swap_anim", BoardAnimator.onRequestSwapAnim_)
    EventBus.off("swap_failed", BoardAnimator.onSwapFailed_)
    EventBus.off("request_remove_anim", BoardAnimator.onRequestRemoveAnim_)
    EventBus.off("request_drop_anim", BoardAnimator.onRequestDropAnim_)
    EventBus.off("request_special_trigger_anim", BoardAnimator.onRequestSpecialTriggerAnim_)
    EventBus.off("request_synthesis_anim", BoardAnimator.onRequestSynthesisAnim_)
end

-- ============================================================================
-- 交换动画
-- ============================================================================

--- 播放交换动画
---@param data table { r1, c1, r2, c2, onComplete }
function BoardAnimator.playSwap(data)
    if not boardView_ then
        if data.onComplete then data.onComplete() end
        return
    end

    -- 获取两颗宝石的 board 引用用于找到 gemId
    local BattleSceneManager = require("Battle.BattleSceneManager")
    local battle = BattleSceneManager.getActive()
    if not battle then
        if data.onComplete then data.onComplete() end
        return
    end

    local gem1 = battle.board:getGem(data.r1, data.c1)
    local gem2 = battle.board:getGem(data.r2, data.c2)

    local x1, y1 = boardView_.getCellPosition(data.r1, data.c1)
    local x2, y2 = boardView_.getCellPosition(data.r2, data.c2)

    local animsComplete = 0
    local totalAnims = 0
    local function onOneComplete()
        animsComplete = animsComplete + 1
        if animsComplete >= totalAnims then
            if data.onComplete then data.onComplete() end
        end
    end

    -- ===================================================================
    -- "反向偏移"动画模式：
    -- 1. SetStyle 把 CSS left/top 设到终点位置
    -- 2. 从偏移量(startPos - endPos)动画回到 0
    -- 3. 动画自然结束在 translateX/Y=0，无需 fillMode="forwards"
    -- ===================================================================

    -- 动画宝石1：数据已交换到(r1,c1)，widget 从旧位置(x2,y2)滑到新位置(x1,y1)
    if gem1 then
        local w1 = boardView_.getGemWidget(gem1.id)
        if w1 then
            totalAnims = totalAnims + 1
            -- CSS 直接设到终点
            w1:SetStyle({ left = x1, top = y1 })
            -- 从起始偏移动画回到 0
            local offX = x2 - x1
            local offY = y2 - y1
            w1:Animate({
                keyframes = {
                    [0]   = { translateX = offX, translateY = offY },
                    [0.9] = { translateX = -offX * 0.05, translateY = -offY * 0.05 },
                    [1]   = { translateX = 0, translateY = 0 },
                },
                duration = Config.ANIM.SWAP_DURATION,
                easing = "easeInOut",
                fillMode = "backwards",
                onComplete = onOneComplete,
            })
        end
    end

    -- 动画宝石2：数据已交换到(r2,c2)，widget 从旧位置(x1,y1)滑到新位置(x2,y2)
    if gem2 then
        local w2 = boardView_.getGemWidget(gem2.id)
        if w2 then
            totalAnims = totalAnims + 1
            w2:SetStyle({ left = x2, top = y2 })
            local offX = x1 - x2
            local offY = y1 - y2
            w2:Animate({
                keyframes = {
                    [0]   = { translateX = offX, translateY = offY },
                    [0.9] = { translateX = -offX * 0.05, translateY = -offY * 0.05 },
                    [1]   = { translateX = 0, translateY = 0 },
                },
                duration = Config.ANIM.SWAP_DURATION,
                easing = "easeInOut",
                fillMode = "backwards",
                onComplete = onOneComplete,
            })
        end
    end

    if totalAnims == 0 then
        if data.onComplete then data.onComplete() end
    end
end

-- ============================================================================
-- 无效交换动画
-- ============================================================================

--- 播放无效交换（抖动）
---@param data table { r1, c1, r2, c2 }
function BoardAnimator.playSwapFail(data)
    BoardAnimator.playSFX(Config.SFX.SWAP_FAIL)

    if not boardView_ then return end

    local BattleSceneManager = require("Battle.BattleSceneManager")
    local battle = BattleSceneManager.getActive()
    if not battle then return end

    local gem1 = battle.board:getGem(data.r1, data.c1)
    if gem1 then
        local w1 = boardView_.getGemWidget(gem1.id)
        if w1 then
            w1:Animate({
                keyframes = {
                    [0]    = { translateX = 0 },
                    [0.25] = { translateX = 3 },
                    [0.5]  = { translateX = -3 },
                    [0.75] = { translateX = 3 },
                    [1]    = { translateX = 0 },
                },
                duration = Config.ANIM.SWAP_FAIL_DURATION,
                easing = "linear",
            })
        end
    end
end

-- ============================================================================
-- 消除动画
-- ============================================================================

--- 播放消除动画（高亮 → 缩放消失）
---@param data table { matchedGems, combo, maxMatchLength, onComplete }
function BoardAnimator.playRemove(data)
    -- 选择音效
    local maxLen = data.maxMatchLength or 3
    if maxLen >= 5 then
        BoardAnimator.playSFX(Config.SFX.MATCH_5)
    elseif maxLen >= 4 then
        BoardAnimator.playSFX(Config.SFX.MATCH_4)
    else
        BoardAnimator.playSFX(Config.SFX.MATCH_3)
    end

    if not boardView_ or not data.matchedGems then
        if data.onComplete then data.onComplete() end
        return
    end

    -- 统计需要动画的宝石数
    local totalAnims = 0
    local animsComplete = 0

    local function onOneComplete()
        animsComplete = animsComplete + 1
        if animsComplete >= totalAnims then
            if data.onComplete then data.onComplete() end
        end
    end

    local GemTypes = require("Data.GemTypes")
    local particleLayer = boardView_.getParticleLayer()

    for gemId, info in pairs(data.matchedGems) do
        local w = boardView_.getGemWidget(gemId)
        if w then
            totalAnims = totalAnims + 1

            -- 大绝消除：在宝石底部闪一个蓝色方块
            if info.clearMethod == GemTypes.CLEAR_ULTIMATE and particleLayer then
                local cx = BOARD_PAD_ + (info.col - 1) * CELL_TOTAL_ + Config.UI.GEM_INSET
                local cy = BOARD_PAD_ + (info.row - 1) * CELL_TOTAL_ + Config.UI.GEM_INSET
                local flashSize = GEM_DISPLAY_
                local flash = UI.Panel {
                    id = "fx_ult_" .. gemId,
                    position = "absolute",
                    left = cx, top = cy,
                    width = flashSize, height = flashSize,
                    backgroundColor = { 60, 140, 255, 160 },
                    borderRadius = 4,
                    pointerEvents = "none",
                    opacity = 0,
                    zIndex = -1,
                }
                particleLayer:AddChild(flash)
                flash:Animate({
                    keyframes = {
                        [0]   = { opacity = 0, scale = 0.5 },
                        [0.25] = { opacity = 1, scale = 1.1 },
                        [0.5] = { opacity = 0.7, scale = 1 },
                        [1]   = { opacity = 0, scale = 0.8 },
                    },
                    duration = Config.ANIM.REMOVE_HIGHLIGHT + Config.ANIM.REMOVE_SCALE + 0.1,
                    easing = "easeOutQuad",
                    fillMode = "forwards",
                    onComplete = function()
                        flash:Destroy()
                    end,
                })
            end

            -- 高亮闪烁 → 缩放消失
            w:Animate({
                keyframes = {
                    [0]   = { opacity = 1, scale = 1 },
                    [0.3] = { opacity = 0.6, scale = 1.05 },
                    [1]   = { opacity = 0, scale = 0 },
                },
                duration = Config.ANIM.REMOVE_HIGHLIGHT + Config.ANIM.REMOVE_SCALE,
                easing = "easeInBack",
                fillMode = "forwards",
                onComplete = function()
                    boardView_.removeGemWidget(gemId)
                    onOneComplete()
                end,
            })
        end
    end

    if totalAnims == 0 then
        if data.onComplete then data.onComplete() end
    end
end

-- ============================================================================
-- 特殊宝石触发动画
-- ============================================================================

--- 播放特殊宝石触发动画（含条纹激光/炸弹爆炸/彩虹闪光）
---@param data table { triggeredSpecials, onComplete }
function BoardAnimator.playSpecialTrigger(data)
    if not boardView_ or not data.triggeredSpecials or #data.triggeredSpecials == 0 then
        if data.onComplete then data.onComplete() end
        return
    end

    local GemTypes = require("Data.GemTypes")
    local particleLayer = boardView_.getParticleLayer()

    -- 统计需要完成的动画数（每个 triggered special 算一个）
    local totalAnims = #data.triggeredSpecials
    local animsComplete = 0
    local function onOneComplete()
        animsComplete = animsComplete + 1
        if animsComplete >= totalAnims then
            if data.onComplete then data.onComplete() end
        end
    end

    for _, entry in ipairs(data.triggeredSpecials) do
        local gem = entry.gem
        local targets = entry.targets or {}

        -- ① 宝石自身脉冲动画
        local w = boardView_.getGemWidget(gem.id)
        if w then
            local dur = Config.ANIM.SPECIAL_TRIGGER_BOMB
            if gem.special == GemTypes.SPECIAL_STRIPE then
                dur = Config.ANIM.SPECIAL_TRIGGER_STRIPE
            elseif gem.special == GemTypes.SPECIAL_RAINBOW then
                dur = Config.ANIM.SPECIAL_TRIGGER_RAINBOW
            end
            w:Animate({
                keyframes = {
                    [0]   = { scale = 1, opacity = 1 },
                    [0.3] = { scale = 1.5, opacity = 0.4 },
                    [0.6] = { scale = 1.15, opacity = 0.9 },
                    [1]   = { scale = 1, opacity = 1 },
                },
                duration = dur,
                easing = "easeOutQuad",
            })
        end

        -- ② 根据特殊类型播放扩散特效 + 音效
        if gem.special == GemTypes.SPECIAL_STRIPE then
            BoardAnimator.playSFX(Config.SFX.SPECIAL_STRIPE)
            BoardAnimator.playStripeFX_(gem, particleLayer, onOneComplete)
        elseif gem.special == GemTypes.SPECIAL_BOMB then
            BoardAnimator.playSFX(Config.SFX.SPECIAL_BOMB)
            BoardAnimator.playBombFX_(gem, particleLayer, onOneComplete)
        elseif gem.special == GemTypes.SPECIAL_RAINBOW then
            BoardAnimator.playSFX(Config.SFX.SPECIAL_RAINBOW)
            BoardAnimator.playRainbowFX_(gem, targets, particleLayer, onOneComplete)
        else
            -- 未知类型，直接完成
            onOneComplete()
        end
    end
end

--- 条纹特效：金色激光条横贯整行或整列
---@param gem table 触发的宝石
---@param layer table particleLayer
---@param onComplete function
function BoardAnimator.playStripeFX_(gem, layer, onComplete)
    if not layer then onComplete() return end

    local isHorizontal = (gem.stripeDirection == "horizontal")
    local dur = Config.ANIM.SPECIAL_TRIGGER_STRIPE

    -- 计算激光条位置和尺寸
    local cols = Config.BOARD_COLS
    local rows = Config.BOARD_ROWS
    local laserThick = 6  -- 激光条粗细

    local lx, ly, lw, lh
    if isHorizontal then
        -- 横向激光：跨越整行
        local gemCY = BOARD_PAD_ + (gem.row - 1) * CELL_TOTAL_ + Config.UI.GEM_INSET + GEM_DISPLAY_ / 2
        lx = BOARD_PAD_
        ly = gemCY - laserThick / 2
        lw = cols * CELL_TOTAL_ - Config.UI.GEM_GAP
        lh = laserThick
    else
        -- 纵向激光：跨越整列
        local gemCX = BOARD_PAD_ + (gem.col - 1) * CELL_TOTAL_ + Config.UI.GEM_INSET + GEM_DISPLAY_ / 2
        lx = gemCX - laserThick / 2
        ly = BOARD_PAD_
        lw = laserThick
        lh = rows * CELL_TOTAL_ - Config.UI.GEM_GAP
    end

    local laser = UI.Panel {
        id = "fx_stripe_" .. gem.id,
        position = "absolute",
        left = lx, top = ly,
        width = lw, height = lh,
        backgroundColor = { 255, 220, 80, 220 },
        borderRadius = laserThick / 2,
        pointerEvents = "none",
        opacity = 0,
    }
    layer:AddChild(laser)

    laser:Animate({
        keyframes = {
            [0]   = { opacity = 0, scaleX = isHorizontal and 0.1 or 1, scaleY = isHorizontal and 1 or 0.1 },
            [0.2] = { opacity = 1, scaleX = 1, scaleY = 1 },
            [0.6] = { opacity = 0.9, scaleX = 1, scaleY = 1 },
            [1]   = { opacity = 0, scaleX = 1, scaleY = 1 },
        },
        duration = dur,
        easing = "easeOutQuad",
        fillMode = "forwards",
        onComplete = function()
            laser:Destroy()
            onComplete()
        end,
    })
end

--- 炸弹特效：从中心扩散的爆炸圈覆盖 3×3 区域
---@param gem table 触发的宝石
---@param layer table particleLayer
---@param onComplete function
function BoardAnimator.playBombFX_(gem, layer, onComplete)
    if not layer then onComplete() return end

    local dur = Config.ANIM.SPECIAL_TRIGGER_BOMB

    -- 中心位置
    local cx = BOARD_PAD_ + (gem.col - 1) * CELL_TOTAL_ + Config.UI.GEM_INSET + GEM_DISPLAY_ / 2
    local cy = BOARD_PAD_ + (gem.row - 1) * CELL_TOTAL_ + Config.UI.GEM_INSET + GEM_DISPLAY_ / 2

    -- 爆炸圈最终尺寸：覆盖 3×3 格子
    local blastSize = CELL_TOTAL_ * 3

    local blast = UI.Panel {
        id = "fx_bomb_" .. gem.id,
        position = "absolute",
        left = cx - blastSize / 2,
        top = cy - blastSize / 2,
        width = blastSize,
        height = blastSize,
        borderWidth = 4,
        borderColor = { 255, 120, 30, 255 },
        borderRadius = blastSize / 2,
        backgroundColor = { 255, 180, 60, 80 },
        pointerEvents = "none",
        opacity = 0,
    }
    layer:AddChild(blast)

    blast:Animate({
        keyframes = {
            [0]   = { opacity = 0, scale = 0.15 },
            [0.3] = { opacity = 1, scale = 0.8 },
            [0.6] = { opacity = 0.8, scale = 1 },
            [1]   = { opacity = 0, scale = 1.1 },
        },
        duration = dur,
        easing = "easeOutQuad",
        fillMode = "forwards",
        onComplete = function()
            blast:Destroy()
            onComplete()
        end,
    })
end

--- 彩虹特效：目标宝石位置闪烁高亮
---@param gem table 触发的宝石
---@param targets table[] 目标坐标列表
---@param layer table particleLayer
---@param onComplete function
function BoardAnimator.playRainbowFX_(gem, targets, layer, onComplete)
    if not layer or #targets == 0 then onComplete() return end

    local dur = Config.ANIM.SPECIAL_TRIGGER_RAINBOW
    local flashWidgets = {}

    -- 在每个目标位置创建闪光面板
    for i, tgt in ipairs(targets) do
        local tx = BOARD_PAD_ + (tgt.col - 1) * CELL_TOTAL_ + Config.UI.GEM_INSET
        local ty = BOARD_PAD_ + (tgt.row - 1) * CELL_TOTAL_ + Config.UI.GEM_INSET

        -- 彩虹色依次变化
        local hueIndex = (i - 1) % 6
        local colors = {
            { 255, 80, 80, 180 },   -- 红
            { 255, 180, 50, 180 },  -- 橙
            { 255, 255, 80, 180 },  -- 黄
            { 80, 220, 80, 180 },   -- 绿
            { 80, 160, 255, 180 },  -- 蓝
            { 200, 100, 255, 180 }, -- 紫
        }
        local color = colors[hueIndex + 1]

        local flash = UI.Panel {
            id = "fx_rainbow_" .. gem.id .. "_" .. i,
            position = "absolute",
            left = tx, top = ty,
            width = GEM_DISPLAY_, height = GEM_DISPLAY_,
            backgroundColor = color,
            borderRadius = 6,
            pointerEvents = "none",
            opacity = 0,
        }
        layer:AddChild(flash)
        flashWidgets[#flashWidgets + 1] = flash

        -- 错开出现时间，第一个 t=0，最后一个不超过 0.3
        local stagger = math.min(i * 0.02, 0.3)
        local fadeIn = stagger
        local peak = math.min(stagger + 0.15, 0.5)

        flash:Animate({
            keyframes = {
                [0]      = { opacity = 0, scale = 0.6 },
                [fadeIn]  = { opacity = 0, scale = 0.6 },
                [peak]   = { opacity = 1, scale = 1.1 },
                [math.min(peak + 0.2, 0.85)] = { opacity = 0.7, scale = 1 },
                [1]      = { opacity = 0, scale = 0.8 },
            },
            duration = dur,
            easing = "easeOutQuad",
            fillMode = "forwards",
            onComplete = function()
                flash:Destroy()
            end,
        })
    end

    -- 整体完成回调：用源宝石的脉冲时长来同步
    -- 创建一个不可见面板做计时器
    local timer = UI.Panel {
        id = "fx_rainbow_timer_" .. gem.id,
        position = "absolute",
        left = 0, top = 0, width = 1, height = 1,
        pointerEvents = "none", opacity = 0,
    }
    layer:AddChild(timer)
    timer:Animate({
        keyframes = { [0] = { opacity = 0 }, [1] = { opacity = 0 } },
        duration = dur,
        fillMode = "forwards",
        onComplete = function()
            timer:Destroy()
            onComplete()
        end,
    })
end

-- ============================================================================
-- 合成特效动画（消除后、下落前，在宝石当前位置播放）
-- ============================================================================

--- 播放特殊宝石合成特效
--- 宝石在原位缩放脉冲 + 光效圈扩散，表示附魔生成
---@param data table { gems, onComplete }
function BoardAnimator.playSynthesis(data)
    if not boardView_ or not data.gems or #data.gems == 0 then
        if data.onComplete then data.onComplete() end
        return
    end

    local GemTypes = require("Data.GemTypes")
    local particleLayer = boardView_.getParticleLayer()
    local dur = Config.ANIM.SPECIAL_SYNTHESIS

    local totalAnims = #data.gems
    local animsComplete = 0
    local function onOneComplete()
        animsComplete = animsComplete + 1
        if animsComplete >= totalAnims then
            if data.onComplete then data.onComplete() end
        end
    end

    for _, gem in ipairs(data.gems) do
        local w = boardView_.getGemWidget(gem.id)

        -- ① 宝石自身脉冲动画（scale 弹出）
        if w then
            w:Animate({
                keyframes = {
                    [0]   = { scale = 1, opacity = 1 },
                    [0.25] = { scale = 1.4, opacity = 0.7 },
                    [0.6] = { scale = 0.9, opacity = 1 },
                    [1]   = { scale = 1, opacity = 1 },
                },
                duration = dur,
                easing = "easeOutBack",
            })
        end

        -- ② 光效圈扩散（在粒子覆盖层上）
        if particleLayer then
            local cx = BOARD_PAD_ + (gem.col - 1) * CELL_TOTAL_ + Config.UI.GEM_INSET + GEM_DISPLAY_ / 2
            local cy = BOARD_PAD_ + (gem.row - 1) * CELL_TOTAL_ + Config.UI.GEM_INSET + GEM_DISPLAY_ / 2
            local ringSize = GEM_DISPLAY_ * 1.8

            -- 根据特殊类型选颜色
            local specialType = gem.pendingSpecial or gem.special
            local ringColor
            if specialType == GemTypes.SPECIAL_STRIPE then
                ringColor = { 255, 220, 80, 200 }   -- 金色
            elseif specialType == GemTypes.SPECIAL_BOMB then
                ringColor = { 255, 120, 30, 200 }   -- 橙红
            elseif specialType == GemTypes.SPECIAL_RAINBOW then
                ringColor = { 180, 100, 255, 200 }  -- 紫色
            else
                ringColor = { 255, 255, 255, 200 }
            end

            local ring = UI.Panel {
                id = "fx_synth_" .. gem.id,
                position = "absolute",
                left = cx - ringSize / 2,
                top = cy - ringSize / 2,
                width = ringSize,
                height = ringSize,
                borderWidth = 3,
                borderColor = ringColor,
                borderRadius = ringSize / 2,
                backgroundColor = { ringColor[1], ringColor[2], ringColor[3], 40 },
                pointerEvents = "none",
                opacity = 0,
            }
            particleLayer:AddChild(ring)

            ring:Animate({
                keyframes = {
                    [0]   = { opacity = 0, scale = 0.3 },
                    [0.3] = { opacity = 1, scale = 0.9 },
                    [0.6] = { opacity = 0.7, scale = 1 },
                    [1]   = { opacity = 0, scale = 1.2 },
                },
                duration = dur,
                easing = "easeOutQuad",
                fillMode = "forwards",
                onComplete = function()
                    ring:Destroy()
                    onOneComplete()
                end,
            })
        else
            onOneComplete()
        end
    end
end

-- ============================================================================
-- 下落 + 填充动画
-- ============================================================================

--- 播放下落和填充动画
---@param data table { drops, newGems, onComplete }
function BoardAnimator.playDrop(data)
    if not boardView_ then
        if data.onComplete then data.onComplete() end
        return
    end

    local totalAnims = 0
    local animsComplete = 0

    local function onOneComplete()
        animsComplete = animsComplete + 1
        if animsComplete >= totalAnims then
            BoardAnimator.playSFX(Config.SFX.GEM_DROP)
            if data.onComplete then data.onComplete() end
        end
    end

    -- ===================================================================
    -- 注意：引擎 UI 的 onComplete 中对同一 widget 启动新动画会被
    -- BaseUpdate 的 self.animation_=nil 覆盖（引擎已知限制）。
    -- 因此所有效果必须合并到单个关键帧动画中，不能链式调用。
    -- ===================================================================

    -- 现有宝石下落（单次动画，含落地微弹）
    if data.drops then
        for _, drop in ipairs(data.drops) do
            local w = boardView_.getGemWidget(drop.gem.id)
            if w then
                totalAnims = totalAnims + 1
                local fromX, fromY = boardView_.getCellPosition(drop.fromRow, drop.fromCol)
                local toX, toY = boardView_.getCellPosition(drop.toRow, drop.toCol)
                local distance = drop.toRow - drop.fromRow
                local dropDur = math.min(distance * Config.ANIM.DROP_PER_CELL, Config.ANIM.DROP_MAX)
                local bounceDur = Config.ANIM.LANDING_BOUNCE
                local totalDur = dropDur + bounceDur
                -- 计算时间比例
                local dropEnd = dropDur / totalDur     -- 下落阶段结束点
                local bounceUp = dropEnd + bounceDur * 0.5 / totalDur
                -- CSS 设到终点
                w:SetStyle({ left = toX, top = toY })
                local offY = fromY - toY  -- 负值（从上方）
                w:Animate({
                    keyframes = {
                        [0]        = { translateY = offY },
                        [dropEnd]  = { translateY = 0 },
                        [bounceUp] = { translateY = -2 },
                        [1]        = { translateY = 0 },
                    },
                    duration = totalDur,
                    easing = "linear",
                    fillMode = "backwards",
                    onComplete = onOneComplete,
                })
            end
        end
    end

    -- 新宝石填充（单次动画：scale 出现 + translateY 下落 + 落地微弹）
    if data.newGems then
        for _, info in ipairs(data.newGems) do
            local w = boardView_.addGemWidget(info.gem)
            if w then
                totalAnims = totalAnims + 1
                local toX, toY = boardView_.getCellPosition(info.row, info.col)
                local cellTotal = Config.UI.GEM_SIZE + Config.UI.GEM_GAP
                local offY = (info.spawnRow - info.row) * cellTotal  -- 负值（从上方）
                local distance = info.row - info.spawnRow
                local enterDur = Config.ANIM.NEW_GEM_ENTER
                local dropDur = math.min(distance * Config.ANIM.DROP_PER_CELL, Config.ANIM.DROP_MAX)
                local bounceDur = Config.ANIM.LANDING_BOUNCE
                local totalDur = enterDur + dropDur + bounceDur
                -- 计算时间比例
                local enterEnd = enterDur / totalDur
                local dropEnd = (enterDur + dropDur) / totalDur
                local bounceUp = dropEnd + bounceDur * 0.5 / totalDur
                -- CSS 直接设到终点位置
                w:SetStyle({ left = toX, top = toY })
                w:Animate({
                    keyframes = {
                        [0]        = { scale = 0, translateY = offY },
                        [enterEnd] = { scale = 1, translateY = offY },
                        [dropEnd]  = { scale = 1, translateY = 0 },
                        [bounceUp] = { scale = 1, translateY = -2 },
                        [1]        = { scale = 1, translateY = 0 },
                    },
                    duration = totalDur,
                    easing = "linear",
                    fillMode = "backwards",
                    onComplete = onOneComplete,
                })
            end
        end
    end

    if totalAnims == 0 then
        if data.onComplete then data.onComplete() end
    end
end

return BoardAnimator
