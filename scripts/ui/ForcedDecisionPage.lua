local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")

local ForcedDecisionPage = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function TextLength(text)
    text = tostring(text or "")
    return utf8.len(text) or #text
end

local function EstimatedLines(text, charactersPerLine)
    text = tostring(text or "")
    local lines = 0
    for paragraph in (text .. "\n"):gmatch("(.-)\n") do
        lines = lines + math.max(1, math.ceil(TextLength(paragraph) / charactersPerLine))
    end
    return math.max(1, lines)
end

local function OptionCard(option, onSelect)
    local descriptionLines = EstimatedLines(option.description, 24)
    local resultLines = EstimatedLines(option.resultSummary, 27)
    local selectedMark = Label("✓ 已选择", {
        fontSize = 9,
        fontColor = Theme.accentDark,
    })
    selectedMark:SetVisible(false)
    local card = UI.Panel {
        width = "100%",
        height = "auto",
        minHeight = math.max(112, descriptionLines * 18 + resultLines * 17 + 58),
        flexShrink = 0,
        paddingLeft = 14,
        paddingRight = 70,
        paddingVertical = 13,
        gap = 7,
        borderWidth = 1,
        borderColor = option.accent == "orange" and Theme.accentDark or Theme.lineStrong,
        borderRadius = 0,
        backgroundColor = option.accent == "orange" and Theme.accentSoft or Theme.surface,
        hoverBackgroundColor = option.accent == "orange" and Theme.accentSoft or Theme.surfaceRaised,
        pressedBackgroundColor = Theme.backgroundSecondary,
        cursor = option.disabled and "default" or "pointer",
        opacity = option.disabled and 0.48 or 1,
        onClick = option.disabled and nil or function() onSelect(option.id) end,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 7,
                children = {
                    Label(option.title .. "  →", {
                        flexGrow = 1,
                        minWidth = 0,
                        fontSize = 15,
                        fontWeight = "bold",
                        fontColor = option.accent == "orange" and Theme.accentDark or Theme.text,
                        whiteSpace = "normal",
                    }),
                    selectedMark,
                },
            },
            Label(option.description, {
                width = "100%",
                minHeight = descriptionLines * 18,
                fontSize = 11,
                fontColor = Theme.text,
                whiteSpace = "normal",
                wordBreak = "break-word",
                lineHeight = 1.5,
                maxLines = descriptionLines + 2,
            }),
            Label(option.resultSummary or "此选择会改变后续人生流程。", {
                width = "100%",
                minHeight = resultLines * 17,
                fontSize = 9,
                fontColor = Theme.muted,
                whiteSpace = "normal",
                wordBreak = "break-word",
                lineHeight = 1.45,
                maxLines = resultLines + 1,
            }),
            UI.Panel {
                position = "absolute",
                right = 14,
                top = 24,
                width = 44,
                height = 44,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = Theme.background,
                borderWidth = 1,
                borderColor = Theme.line,
                borderRadius = 0,
                pointerEvents = "none",
                children = {
                    PixelIcon.Build(option.icon or PixelIcon.Paths.hierarchy, 34),
                },
            },
        },
    }
    return card, selectedMark
end

function ForcedDecisionPage.Build(props)
    local event = props.event
    local selectedId = nil
    local submitting = false
    local cardRefs = {}
    local markRefs = {}
    local optionById = {}
    local selectedTitle = Label("", { fontSize = 11, fontWeight = "bold" })
    local selectedHint = Label("", {
        width = "100%",
        fontSize = 9,
        fontColor = Theme.muted,
        whiteSpace = "normal",
        wordBreak = "break-word",
    })
    local confirmButton = nil
    local confirmation = nil

    local function SetSelected(optionId)
        if submitting then return end
        if optionById[optionId] and optionById[optionId].disabled then return end
        selectedId = optionId
        for id, card in pairs(cardRefs) do
            local selected = id == optionId
            local option = optionById[id]
            card:SetStyle({
                borderWidth = selected and 2 or 1,
                borderLeftWidth = selected and 4 or 1,
                borderColor = selected and Theme.accentDark
                    or (option.accent == "orange" and Theme.accentDark or Theme.lineStrong),
                borderLeftColor = selected and Theme.accentDark or nil,
                backgroundColor = selected and Theme.accentSelected
                    or (option.accent == "orange" and Theme.accentSoft or Theme.surface),
            })
            markRefs[id]:SetVisible(selected)
        end
        local option = optionById[optionId]
        selectedTitle:SetText("你选择了：" .. option.title)
        selectedHint:SetText(option.confirmHint or option.resultSummary
            or "此选择将改变后续事件池。")
        confirmButton:SetText((option.confirmText or ("确认" .. option.title)) .. "  →")
        confirmation:SetVisible(true)
        UI.MarkLayoutDirty()
    end

    local optionCards = {}
    for _, option in ipairs(event.options or {}) do
        optionById[option.id] = option
        local card, mark = OptionCard(option, SetSelected)
        cardRefs[option.id] = card
        markRefs[option.id] = mark
        table.insert(optionCards, card)
    end

    confirmButton = UI.Button {
        width = "100%",
        height = 50,
        fontSize = 11,
        text = "确认选择  →",
        borderWidth = 1,
        borderColor = Theme.accentDark,
        borderRadius = 0,
        backgroundColor = Theme.header,
        hoverBackgroundColor = Theme.headerSecondary,
        pressedBackgroundColor = Theme.headerSecondary,
        textColor = Theme.textOnDark,
        onClick = function()
            if submitting or not selectedId then return end
            submitting = true
            confirmButton:SetDisabled(true)
            confirmButton:SetText("正在写入人生档案……")
            local option = optionById[selectedId]
            props.onConfirm(option.id)
        end,
    }
    confirmation = UI.Panel {
        width = "100%",
        padding = 12,
        gap = 7,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        borderRadius = 0,
        backgroundColor = Theme.backgroundSecondary,
        children = { selectedTitle, selectedHint, confirmButton },
    }
    confirmation:SetVisible(false)

    local titleLines = EstimatedLines(event.title, 16)
    local descriptionLines = EstimatedLines(event.description, 20)
    local warningText = event.warningText
        or "此事项已进入人生流程，无法通过沉默自动结案。"
    return UI.Panel {
        width = "100%",
        height = "auto",
        flexShrink = 0,
        paddingHorizontal = 14,
        paddingTop = 12,
        paddingBottom = 20,
        gap = 14,
        borderWidth = 1,
        borderLeftWidth = 4,
        borderColor = Theme.lineStrong,
        borderLeftColor = Theme.accentDark,
        borderRadius = 0,
        backgroundColor = Theme.surface,
        children = {
            UI.Panel {
                width = "100%",
                minHeight = 28,
                flexDirection = "row",
                alignItems = "center",
                children = {
                    Label(event.category or "FORCED_DECISION", {
                        flexGrow = 1,
                        fontSize = 9,
                        fontColor = Theme.muted,
                    }),
                    PixelIcon.Build(PixelIcon.Paths.warning, 14, { imageTint = Theme.danger }),
                    Label("强制处理", {
                        fontSize = 10,
                        fontWeight = "bold",
                        fontColor = Theme.danger,
                    }),
                },
            },
            Label(event.title, {
                width = "100%",
                minHeight = titleLines * 28,
                fontSize = 19,
                fontWeight = "bold",
                fontColor = Theme.text,
                whiteSpace = "normal",
                wordBreak = "break-word",
                lineHeight = 1.3,
                maxLines = titleLines + 1,
            }),
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 14,
                children = {
                    UI.Panel {
                        width = 70,
                        height = 70,
                        flexShrink = 0,
                        justifyContent = "center",
                        alignItems = "center",
                        borderWidth = 1,
                        borderColor = Theme.lineStrong,
                        borderRadius = 0,
                        backgroundColor = Theme.background,
                        children = {
                            PixelIcon.Build(event.image or PixelIcon.Paths.warning, 50),
                        },
                    },
                    Label(event.description, {
                        flexGrow = 1,
                        minWidth = 0,
                        minHeight = descriptionLines * 21,
                        fontSize = 12,
                        fontColor = Theme.text,
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                        lineHeight = 1.6,
                        maxLines = descriptionLines + 2,
                    }),
                },
            },
            UI.Divider { thickness = 1, color = Theme.line, spacing = 2 },
            UI.Panel {
                width = "100%",
                gap = 14,
                children = optionCards,
            },
            confirmation,
            UI.Panel {
                width = "100%",
                minHeight = 52,
                paddingHorizontal = 10,
                paddingVertical = 8,
                gap = 3,
                backgroundColor = Theme.backgroundSecondary,
                children = {
                    UI.Panel {
                        width = "100%",
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 6,
                        children = {
                            PixelIcon.Build(PixelIcon.Paths.warning, 14, { imageTint = Theme.danger }),
                            Label(warningText, {
                                flexGrow = 1,
                                minWidth = 0,
                                fontSize = 9,
                                fontWeight = "bold",
                                fontColor = Theme.danger,
                                whiteSpace = "normal",
                            }),
                        },
                    },
                    Label("必须选择一项，才能继续本月。", {
                        fontSize = 8,
                        fontColor = Theme.muted,
                    }),
                },
            },
        },
    }
end

return ForcedDecisionPage
