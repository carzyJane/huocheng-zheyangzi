local Dropdown = require("urhox-libs/UI/Widgets/Dropdown")
local EngineTheme = require("urhox-libs/UI/Core/Theme")
local UI = require("urhox-libs/UI/Core/UI")
local Theme = require("ui.Theme")

---@class LivingCostDropdown : Dropdown
---@field state {isOpen: boolean, hovered: boolean, hoveredIndex: number|nil, isDragging: boolean}
local LivingCostDropdown = Dropdown:Extend("LivingCostDropdown")
local COST_COLOR = { 112, 139, 124, 255 }

local function Color(nvg, value)
    nvgFillColor(nvg, nvgRGBA(value[1], value[2], value[3], value[4] or 255))
end

local function DrawText(nvg, font, size, color, align, x, y, text)
    nvgFontFace(nvg, font)
    nvgFontSize(nvg, size)
    Color(nvg, color)
    nvgTextAlign(nvg, align + NVG_ALIGN_MIDDLE)
    nvgText(nvg, x, y, text or "", nil)
end

function LivingCostDropdown:Render(nvg)
    Dropdown.Render(self, nvg)
    local option = self:GetSelectedOption()
    if not option or not option.costLabel then return end
    local l = self:GetAbsoluteLayout()
    local font = EngineTheme.FontFace(self.props.fontFamily, self.props.fontWeight)
    -- Dropdown 已绘制左侧名称；费用作为独立右列覆盖绘制，避开箭头。
    DrawText(nvg, font, EngineTheme.FontSizeOf("body"), COST_COLOR,
        NVG_ALIGN_RIGHT, l.x + l.w - 34, l.y + l.h / 2, option.costLabel)
end

function LivingCostDropdown:RenderDropdownPanel(nvg)
    local l = UI.GetVisualRect(self)
    local options = self.props.options
    if #options == 0 then return end
    local metrics = self:GetPanelMetrics(l)
    self:ApplyPanelMetrics(metrics)
    local itemHeight, visibleItems = metrics.itemHeight, metrics.visibleItems
    local panelY, panelHeight, vertInset = metrics.y, metrics.height, metrics.vertInset
    local radius = self.props.borderRadius

    self:CreateShapePath(nvg, self:GetShapeGeometry(
        { x = l.x, y = panelY, w = l.w, h = panelHeight }, nil, radius
    ))
    Color(nvg, EngineTheme.Color("surface")); nvgFill(nvg)

    local font = EngineTheme.FontFace(self.props.fontFamily, self.props.fontWeight)
    local size = EngineTheme.FontSizeOf("body")
    local padding = 12
    local startIndex = self.scrollOffset_ + 1
    local endIndex = math.min(startIndex + visibleItems - 1, #options)
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, panelY + vertInset, l.w, panelHeight - vertInset * 2)
    for i = startIndex, endIndex do
        local option = options[i]
        local y = panelY + vertInset + (i - startIndex) * itemHeight
        local selected = self.props.value == option.value
        local hovered = self.state.hoveredIndex == i
        if selected or hovered then
            self:CreateShapePath(nvg, self:GetShapeGeometry(
                { x = l.x + 4, y = y, w = l.w - 8, h = itemHeight }, nil, 4
            ))
            local bg = selected and (self.props.itemSelectedColor or Theme.surfaceMuted)
                or (self.props.itemHoverBgColor or Theme.surfaceRaised)
            Color(nvg, bg); nvgFill(nvg)
        end
        local textColor = option.disabled and EngineTheme.Color("disabledText")
            or selected and (self.props.itemSelectedTextColor or Theme.text)
            or Theme.text
        DrawText(nvg, font, size, textColor, NVG_ALIGN_LEFT,
            l.x + padding, y + itemHeight / 2, option.label)
        if option.costLabel then
            DrawText(nvg, font, size, COST_COLOR, NVG_ALIGN_RIGHT,
                l.x + l.w - (selected and 34 or padding), y + itemHeight / 2,
                option.costLabel)
        end
        if selected then
            local checkX, checkY = l.x + l.w - padding - 8, y + itemHeight / 2
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, checkX - 4, checkY)
            nvgLineTo(nvg, checkX - 1, checkY + 3)
            nvgLineTo(nvg, checkX + 4, checkY - 3)
            local checkColor = self.props.itemSelectedTextColor or Theme.lineStrong
            nvgStrokeColor(nvg, nvgRGBA(
                checkColor[1], checkColor[2], checkColor[3], checkColor[4] or 255
            ))
            nvgStrokeWidth(nvg, 2); nvgStroke(nvg)
        end
    end
    nvgRestore(nvg)
    self:CreateShapePath(nvg, self:GetShapeGeometry(
        { x = l.x, y = panelY, w = l.w, h = panelHeight }, nil, radius
    ))
    local border = self.props.popupBorderColor or Theme.lineStrong
    nvgStrokeColor(nvg, nvgRGBA(border[1], border[2], border[3], border[4] or 255))
    nvgStrokeWidth(nvg, tonumber(self.props.borderWidth) or 1); nvgStroke(nvg)
end

return LivingCostDropdown
