local UI = require("urhox-libs/UI")
local Definitions = require("data.Definitions")
local Theme = require("ui.Theme")

local AnnualPlanModal = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function AnnualPlanModal.Build(onConfirm)
    local selected = nil
    local refs = {}
    local confirmButton = nil
    local children = {
        Label("今年，你准备把这件事放在生活的什么位置？", { fontSize = 16 }),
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
        local textLabel = Label(commitment.label, { flexGrow = 1, fontSize = 14 })
        local row = UI.Panel {
            width = "100%",
            minHeight = 50,
            padding = 10,
            flexDirection = "row",
            alignItems = "center",
            borderWidth = 1,
            borderColor = Theme.line,
            borderRadius = 0,
            backgroundColor = Theme.surface,
            children = { marker, textLabel },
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
                end
                confirmButton:SetDisabled(false)
            end,
        }
        table.insert(refs, { panel = row, marker = marker, text = textLabel })
        table.insert(children, row)
    end

    local modal = UI.Modal {
        title = "04 年度计划",
        size = "md",
        isOpen = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        borderRadius = 0,
        contentPadding = { 20, 22, 18, 22 },
        contentGap = 10,
        children = children,
    }
    confirmButton = UI.Button {
        text = "登记本年度安排  →",
        width = "100%",
        height = 42,
        disabled = true,
        backgroundColor = Theme.header,
        textColor = Theme.textOnDark,
        borderWidth = 1,
        borderColor = Theme.accent,
        borderRadius = 0,
        onClick = function(self)
            if selected then onConfirm(selected) end
        end,
    }
    modal:SetFooter(UI.Panel { width = "100%", children = { confirmButton } })
    return modal
end

return AnnualPlanModal
