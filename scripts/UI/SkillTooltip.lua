-- ============================================================================
-- UI/SkillTooltip.lua - 技能悬停提示组件（多行文本）
-- 包裹子控件，鼠标悬停后在上方弹出结构化技能详情：
--   标题（金色）
--   ─────────
--   技能描述（自动换行）
--   充能 / 消耗信息（灰色）
-- ============================================================================

local Widget = require("urhox-libs/UI/Core/Widget")
local Theme  = require("urhox-libs/UI/Core/Theme")
local UICore = require("urhox-libs/UI/Core/UI")

---@class SkillTooltipProps : WidgetProps
---@field title    string   技能名称
---@field desc     string   技能描述（长文本，自动换行）
---@field richDesc table?   富文本段落 { {text=string, color={r,g,b,a}}, ... }
---@field details  string   底部附加信息（充能/消耗等）
---@field delay    number?  悬停延迟秒数（默认 0.2）
---@field maxWidth number?  最大宽度（默认 220）

---@class SkillTooltip : Widget
local SkillTooltip = Widget:Extend("SkillTooltip")

-- ============================================================================
-- 常量
-- ============================================================================
local ARROW_SIZE = 6
local PADDING_H  = 10
local PADDING_V  = 8
local GAP        = 4

-- ============================================================================
-- 构造
-- ============================================================================

---@param props SkillTooltipProps
function SkillTooltip:Init(props)
    props = props or {}

    self.title_    = props.title or ""
    self.desc_     = props.desc or ""
    self.richDesc_ = props.richDesc or nil
    self.details_  = props.details or ""
    self.delay_    = props.delay or 0.2
    self.maxWidth_ = props.maxWidth or 220

    -- 状态
    self.isShowing_    = false
    self.opacity_      = 0
    self.hoverTimer_   = 0
    self.isHovered_    = false
    self.triggerBounds_ = nil

    Widget.Init(self, props)

    -- 将第一个 child 作为触发区域，挂接 Pointer 事件
    if props.children and #props.children > 0 then
        self.triggerChild_ = props.children[1]
        self:AddChild(self.triggerChild_)

        local tooltipSelf = self
        local origEnter = self.triggerChild_.OnPointerEnter
        local origLeave = self.triggerChild_.OnPointerLeave

        self.triggerChild_.OnPointerEnter = function(w, ev)
            tooltipSelf.isHovered_ = true
            tooltipSelf.hoverTimer_ = 0
            if origEnter then origEnter(w, ev) end
        end

        self.triggerChild_.OnPointerLeave = function(w, ev)
            tooltipSelf.isHovered_ = false
            tooltipSelf.isShowing_ = false
            tooltipSelf.hoverTimer_ = 0
            if origLeave then origLeave(w, ev) end
        end
    end
end

-- ============================================================================
-- 更新
-- ============================================================================

function SkillTooltip:Update(dt)
    -- 悬停计时
    if self.isHovered_ and self.hoverTimer_ < self.delay_ then
        self.hoverTimer_ = self.hoverTimer_ + dt
        if self.hoverTimer_ >= self.delay_ then
            self.isShowing_ = true
        end
    end

    -- 透明度动画
    local target = self.isShowing_ and 1 or 0
    local speed = 8
    if self.opacity_ < target then
        self.opacity_ = math.min(target, self.opacity_ + dt * speed)
    elseif self.opacity_ > target then
        self.opacity_ = math.max(target, self.opacity_ - dt * speed)
    end
end

-- ============================================================================
-- 渲染入口
-- ============================================================================

function SkillTooltip:Render(nvg)
    -- 更新触发区域边界
    if self.triggerChild_ then
        local l = self.triggerChild_:GetAbsoluteLayoutForHitTest()
        if l and l.w > 0 then
            self.triggerBounds_ = { x = l.x, y = l.y, w = l.w, h = l.h }
        end
    end

    -- 在 overlay 层绘制 tooltip
    if self.opacity_ > 0 and self.triggerBounds_ then
        UICore.QueueOverlay(function(overlayNvg)
            self:RenderTooltip(overlayNvg)
        end)
    end
end

-- ============================================================================
-- 多行 Tooltip 绘制
-- ============================================================================

function SkillTooltip:RenderTooltip(nvg)
    local title    = self.title_
    local desc     = self.desc_
    local richDesc = self.richDesc_
    local details  = self.details_
    local maxW     = self.maxWidth_
    local alpha    = self.opacity_

    local fontFamily    = Theme.FontFamily()
    local titleFontSize = Theme.FontSizeOf("small") + 2
    local descFontSize  = Theme.FontSizeOf("small")
    local richFontSize  = Theme.FontSizeOf("small") - 1
    local detFontSize   = Theme.FontSizeOf("small") - 1

    local contentW = maxW - PADDING_H * 2

    -- ----------------------------------------------------------------
    -- 1. 测量各段高度
    -- ----------------------------------------------------------------
    nvgFontFace(nvg, fontFamily)

    -- 标题（单行）
    nvgFontSize(nvg, titleFontSize)
    local titleLineH = titleFontSize * 1.3

    -- 描述（多行），用 nvgTextBoxBounds 精确测量
    local descH = 0
    local hasContent = (desc ~= "" or details ~= "" or (richDesc and #richDesc > 0))
    local hasSeparator = hasContent
    local separatorH = hasSeparator and (GAP * 2 + 1) or 0

    if desc ~= "" then
        nvgFontSize(nvg, descFontSize)
        nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
        local bounds = nvgTextBoxBounds(nvg, 0, 0, contentW, desc)
        if bounds and bounds[4] and bounds[2] then
            descH = bounds[4] - bounds[2]
        else
            -- 回退估算
            local fullW = nvgTextBounds(nvg, 0, 0, desc) or 0
            local lines = math.max(1, math.ceil(fullW / contentW))
            descH = lines * descFontSize * 1.4
        end
    end

    -- 富文本段落高度
    local richBlockH = 0
    local richLineHeights = {}
    if richDesc and #richDesc > 0 then
        nvgFontSize(nvg, richFontSize)
        nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
        for idx, entry in ipairs(richDesc) do
            local txt = entry.text or ""
            if txt ~= "" then
                local bounds = nvgTextBoxBounds(nvg, 0, 0, contentW, txt)
                local lh = 0
                if bounds and bounds[4] and bounds[2] then
                    lh = bounds[4] - bounds[2]
                else
                    local fullW = nvgTextBounds(nvg, 0, 0, txt) or 0
                    local lines = math.max(1, math.ceil(fullW / contentW))
                    lh = lines * richFontSize * 1.4
                end
                richLineHeights[idx] = lh
                richBlockH = richBlockH + lh + 2  -- 2px 行间距
            else
                richLineHeights[idx] = 0
            end
        end
    end

    -- 底部详情（单行）
    local detH = 0
    if details ~= "" then
        detH = detFontSize * 1.3
    end

    -- ----------------------------------------------------------------
    -- 2. 计算 tooltip 总尺寸
    -- ----------------------------------------------------------------
    local tooltipW = maxW
    local tooltipH = PADDING_V + titleLineH + separatorH
    if descH > 0 then
        tooltipH = tooltipH + descH + GAP
    end
    if richBlockH > 0 then
        -- 如果有 desc 和 richDesc 之间加分隔
        if descH > 0 then
            tooltipH = tooltipH + GAP + 1 + GAP  -- 小分隔线
        end
        tooltipH = tooltipH + richBlockH + GAP
    end
    if detH > 0 then
        tooltipH = tooltipH + detH
    end
    tooltipH = tooltipH + PADDING_V

    -- ----------------------------------------------------------------
    -- 3. 定位（默认在触发区上方，溢出则翻到下方）
    -- ----------------------------------------------------------------
    local screenW = UICore.GetWidth() or 800
    local screenH = UICore.GetHeight() or 600
    local tb = self.triggerBounds_

    local x = tb.x + tb.w / 2 - tooltipW / 2
    local y = tb.y - tooltipH - ARROW_SIZE - 4
    local arrowX = tb.x + tb.w / 2
    local arrowY = y + tooltipH
    local arrowDir = "down"

    if y < 4 then
        y = tb.y + tb.h + ARROW_SIZE + 4
        arrowY = y - ARROW_SIZE
        arrowDir = "up"
    end

    x = math.max(4, math.min(screenW - tooltipW - 4, x))
    y = math.max(4, math.min(screenH - tooltipH - 4, y))

    local bgAlpha = math.floor(230 * alpha)

    -- ----------------------------------------------------------------
    -- 4. 绘制背景 / 阴影 / 边框 / 箭头
    -- ----------------------------------------------------------------
    -- 阴影
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x - 1, y + 2, tooltipW + 2, tooltipH + 2, 7)
    nvgFillColor(nvg, nvgRGBA(0, 0, 0, math.floor(60 * alpha)))
    nvgFill(nvg)

    -- 背景
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, tooltipW, tooltipH, 6)
    nvgFillColor(nvg, nvgRGBA(30, 30, 40, bgAlpha))
    nvgFill(nvg)

    -- 边框
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, tooltipW, tooltipH, 6)
    nvgStrokeColor(nvg, nvgRGBA(80, 80, 100, math.floor(150 * alpha)))
    nvgStrokeWidth(nvg, 1)
    nvgStroke(nvg)

    -- 箭头
    nvgBeginPath(nvg)
    if arrowDir == "down" then
        nvgMoveTo(nvg, arrowX - ARROW_SIZE, arrowY)
        nvgLineTo(nvg, arrowX, arrowY + ARROW_SIZE)
        nvgLineTo(nvg, arrowX + ARROW_SIZE, arrowY)
    else
        nvgMoveTo(nvg, arrowX - ARROW_SIZE, arrowY + ARROW_SIZE)
        nvgLineTo(nvg, arrowX, arrowY)
        nvgLineTo(nvg, arrowX + ARROW_SIZE, arrowY + ARROW_SIZE)
    end
    nvgClosePath(nvg)
    nvgFillColor(nvg, nvgRGBA(30, 30, 40, bgAlpha))
    nvgFill(nvg)

    -- ----------------------------------------------------------------
    -- 5. 绘制文本内容
    -- ----------------------------------------------------------------
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
    local curY = y + PADDING_V

    -- 标题（金色）
    nvgFontFace(nvg, fontFamily)
    nvgFontSize(nvg, titleFontSize)
    nvgFillColor(nvg, nvgRGBA(255, 220, 120, math.floor(255 * alpha)))
    nvgText(nvg, x + PADDING_H, curY, title)
    curY = curY + titleLineH

    -- 分隔线
    if hasSeparator then
        curY = curY + GAP
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + PADDING_H, curY)
        nvgLineTo(nvg, x + tooltipW - PADDING_H, curY)
        nvgStrokeColor(nvg, nvgRGBA(100, 100, 120, math.floor(100 * alpha)))
        nvgStrokeWidth(nvg, 1)
        nvgStroke(nvg)
        curY = curY + 1 + GAP
    end

    -- 描述（自动换行）
    if desc ~= "" then
        nvgFontSize(nvg, descFontSize)
        nvgFillColor(nvg, nvgRGBA(220, 220, 230, math.floor(230 * alpha)))
        nvgTextBox(nvg, x + PADDING_H, curY, contentW, desc)
        curY = curY + descH + GAP
    end

    -- 富文本段落（每段独立颜色）
    if richDesc and #richDesc > 0 then
        -- desc 与 richDesc 之间画一条淡分隔线
        if descH > 0 then
            curY = curY + GAP
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, x + PADDING_H, curY)
            nvgLineTo(nvg, x + tooltipW - PADDING_H, curY)
            nvgStrokeColor(nvg, nvgRGBA(80, 80, 100, math.floor(60 * alpha)))
            nvgStrokeWidth(nvg, 1)
            nvgStroke(nvg)
            curY = curY + 1 + GAP
        end

        nvgFontSize(nvg, richFontSize)
        nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
        for idx, entry in ipairs(richDesc) do
            local txt = entry.text or ""
            if txt ~= "" then
                local c = entry.color or { 220, 220, 230, 230 }
                nvgFillColor(nvg, nvgRGBA(c[1], c[2], c[3], math.floor((c[4] or 230) * alpha)))
                nvgTextBox(nvg, x + PADDING_H, curY, contentW, txt)
                curY = curY + (richLineHeights[idx] or 0) + 2
            end
        end
        curY = curY + GAP - 2  -- 补偿最后一行多加的 2px
    end

    -- 底部详情（灰色）
    if details ~= "" then
        nvgFontSize(nvg, detFontSize)
        nvgFillColor(nvg, nvgRGBA(160, 170, 190, math.floor(200 * alpha)))
        nvgText(nvg, x + PADDING_H, curY, details)
    end
end

-- ============================================================================
-- 输入处理
-- ============================================================================

function SkillTooltip:OnPointerEnter(event)
    self.isHovered_ = true
    self.hoverTimer_ = 0
end

function SkillTooltip:OnPointerLeave(event)
    self.isHovered_ = false
    self.isShowing_ = false
    self.hoverTimer_ = 0
end

function SkillTooltip:HitTest(x, y)
    if self.triggerBounds_ then
        return x >= self.triggerBounds_.x
           and x <= self.triggerBounds_.x + self.triggerBounds_.w
           and y >= self.triggerBounds_.y
           and y <= self.triggerBounds_.y + self.triggerBounds_.h
    end
    return false
end

return SkillTooltip
