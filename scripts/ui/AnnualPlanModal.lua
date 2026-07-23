local UI = require("urhox-libs/UI")
local Definitions = require("data.Definitions")
local Theme = require("ui.Theme")
local PlanActionButton = require("ui.PlanActionButton")
local PixelIcon = require("ui.PixelIcon")

local AnnualPlanModal = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function AnnualPlanModal.Build(onConfirm, options)
    options = options or {}
    local selected = nil
    local refs = {}
    local confirmButton = nil
    local children = {
        UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
            children = {
                PixelIcon.Build(PixelIcon.Paths.calendar, 22),
                Label("今年，你准备把这件事放在生活的什么位置？", {
                    flexGrow = 1, fontSize = 16, whiteSpace = "normal",
                }),
            },
        },
        Label("选择一项年度安排。精确执行区间只供系统内部使用。", {
            fontSize = 11,
            fontColor = Theme.muted,
        }),
    }

    for index, commitment in ipairs(Definitions.AnnualCommitments) do
        local marker = Label("□ " .. string.format("%02d", index), {
            width = 50,
            fontSize = 10,
            fontColor = Theme.info,
        })
        local textLabel = Label(commitment.label, { fontSize = 14 })
        local detailLabel = Label(commitment.description, {
            fontSize = 9,
            fontColor = Theme.muted,
            whiteSpace = "normal",
        })
        local textGroup = UI.Panel {
            flexGrow = 1,
            gap = 4,
            children = { textLabel, detailLabel },
        }
        local row = UI.Panel {
            width = "100%",
            minHeight = 66,
            padding = 10,
            flexDirection = "row",
            alignItems = "center",
            borderWidth = 1,
            borderColor = Theme.line,
            borderRadius = 0,
            backgroundColor = Theme.surface,
            children = { marker, textGroup },
            onClick = function(self)
                selected = commitment
                for rowIndex, ref in ipairs(refs) do
                    local active = rowIndex == index
                    ref.panel:SetStyle({
                        backgroundColor = active and Theme.headerSecondary or Theme.surface,
                        borderLeftWidth = active and 3 or 1,
                        borderLeftColor = active and Theme.accent or Theme.line,
                    })
                    ref.marker:SetText((active and "▣ " or "□ ") .. string.format("%02d", rowIndex))
                    ref.text:SetStyle({ fontColor = active and Theme.textOnDark or Theme.text })
                    ref.detail:SetStyle({ fontColor = active and Theme.accentSoft or Theme.muted })
                end
                confirmButton:SetDisabled(false)
                confirmButton:SetOpacity(1)
            end,
        }
        table.insert(refs, { panel = row, marker = marker, text = textLabel, detail = detailLabel })
        table.insert(children, row)
    end

    local modal = UI.Modal {
        title = options.title or "04 年度计划",
        size = "md",
        isOpen = options.isOpen or false,
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        borderRadius = 0,
        contentPadding = { 20, 22, 18, 22 },
        contentGap = 10,
        children = children,
    }
    confirmButton = PlanActionButton.Build("登记本年度安排  →", function(self)
            if selected then onConfirm(selected) end
        end, true)
    modal:SetFooter(UI.Panel { width = "100%", children = { confirmButton } })
    return modal
end

return AnnualPlanModal
