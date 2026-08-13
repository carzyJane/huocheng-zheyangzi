local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")
local NpcPresentationData = require("data.NpcPresentationData")

local NpcBreakupPage = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 11
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function NpcBreakupPage.BuildRelationshipRow(value, onRequest, actionLabel)
    return UI.Panel {
        width = "100%",
        minHeight = 36,
        flexDirection = "row",
        alignItems = "center",
        children = {
            Label("关系状态", {
                width = "42%",
                fontSize = 10,
                fontColor = Theme.muted,
            }),
            UI.Panel {
                width = "58%",
                flexDirection = "row",
                justifyContent = "flex-end",
                alignItems = "center",
                gap = 7,
                children = {
                    Label(value, {
                        width = 0,
                        flexGrow = 1,
                        flexBasis = 0,
                        flexShrink = 1,
                        minWidth = 0,
                        fontSize = 11,
                        fontColor = Theme.text,
                        textAlign = "right",
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                        maxLines = 2,
                    }),
                    UI.Button {
                        text = actionLabel or "分手",
                        width = 64,
                        height = 30,
                        flexShrink = 0,
                        fontSize = 10,
                        fontWeight = "bold",
                        backgroundColor = Theme.danger,
                        hoverBackgroundColor = { 179, 88, 78, 255 },
                        pressedBackgroundColor = { 121, 60, 56, 255 },
                        textColor = Theme.textOnDark,
                        borderWidth = 2,
                        borderColor = { 121, 60, 56, 255 },
                        borderRadius = 2,
                        ariaLabel = (actionLabel or "分手") .. "：结束当前关系",
                        accessibilityLabel = (actionLabel or "分手") .. "：结束当前关系",
                        onClick = onRequest,
                    },
                },
            },
        },
    }
end

function NpcBreakupPage.BuildConfirmationModal(npcName, onCancel, onConfirm, options)
    options = options or {}
    local isDivorce = options.kind == "DIVORCE"
    local modal = UI.Modal {
        title = "关系确认",
        size = "sm",
        isOpen = false,
        closeOnOverlay = false,
        closeOnEscape = true,
        showCloseButton = false,
        borderRadius = 0,
        contentPadding = { 18, 20, 16, 20 },
        contentGap = 10,
        children = {
            Label(isDivorce and "要结束这段婚姻吗？" or "要结束这段关系吗？", {
                fontSize = 16,
                fontWeight = "bold",
            }),
            Label((isDivorce and "当前配偶：" or "当前恋人：")
                .. (npcName or (isDivorce and "未具名配偶" or "这个人")), {
                fontSize = 10,
                fontColor = Theme.info,
            }),
            Label(isDivorce
                and "离婚后，生活状态将改为“离异”。\n婚姻事件停止；如果配偶是已认识的 NPC，你们会成为前任。"
                or "分手后，你们将成为前任。\n恋爱事件停止，不会自动复合。", {
                width = "100%",
                fontSize = 11,
                fontColor = Theme.muted,
                whiteSpace = "normal",
                lineHeight = 1.45,
            }),
        },
    }
    modal:SetFooter(UI.Panel {
        width = "100%",
        flexDirection = "row",
        gap = 8,
        children = {
            UI.Button {
                text = "再想想",
                flexGrow = 1,
                height = 38,
                fontSize = 10,
                backgroundColor = Theme.surface,
                hoverBackgroundColor = Theme.surfaceRaised,
                pressedBackgroundColor = Theme.surfaceMuted,
                textColor = Theme.text,
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                borderRadius = 0,
                onClick = function()
                    modal:Close()
                    if onCancel then onCancel() end
                end,
            },
            UI.Button {
                text = isDivorce and "确认离婚" or "确认分手",
                flexGrow = 1,
                height = 38,
                fontSize = 10,
                backgroundColor = Theme.surface,
                hoverBackgroundColor = Theme.danger,
                pressedBackgroundColor = { 121, 60, 56, 255 },
                textColor = Theme.text,
                borderWidth = 1,
                borderColor = Theme.danger,
                borderRadius = 0,
                onClick = function()
                    modal:Close()
                    if onConfirm then onConfirm() end
                end,
            },
        },
    })
    return modal
end

function NpcBreakupPage.Build(state, callbacks)
    local event = state.breakupEvent or {}
    local isDivorce = event.separationKind == "DIVORCE"
    local npc = NpcPresentationData.Get(state, event.npcId)
    local portrait = npc and npc.avatar or nil
    local dialogue = {}
    for _, line in ipairs(event.lines or {}) do
        table.insert(dialogue, Label(line, {
            width = "100%",
            fontSize = 12,
            fontColor = Theme.text,
            whiteSpace = "normal",
            wordBreak = "break-word",
            lineHeight = 1.55,
        }))
    end
    local actionButtons = {}
    for _, option in ipairs(event.afterChoices or {}) do
        local choice = option
        table.insert(actionButtons, UI.Button {
            text = choice.hint and (choice.text .. "　·　" .. choice.hint) or choice.text,
            width = "100%",
            height = 42,
            fontSize = 11,
            backgroundColor = Theme.surface,
            hoverBackgroundColor = Theme.surfaceRaised,
            pressedBackgroundColor = Theme.backgroundSecondary,
            textColor = Theme.text,
            borderWidth = 1,
            borderColor = Theme.lineStrong,
            borderRadius = 0,
            onClick = function()
                if callbacks.onResolveNpcBreakupChoice then
                    callbacks.onResolveNpcBreakupChoice(event.npcId, choice.id)
                end
            end,
        })
    end
    if #actionButtons == 0 then
        table.insert(actionButtons, UI.Button {
            text = isDivorce and "结束这段婚姻" or "结束这段关系",
            width = "100%", height = 46, fontSize = 11,
            backgroundColor = Theme.header,
            hoverBackgroundColor = Theme.headerSecondary,
            pressedBackgroundColor = Theme.lineStrong,
            textColor = Theme.textOnDark,
            borderWidth = 1, borderColor = Theme.danger, borderRadius = 0,
            onClick = function()
                if callbacks.onConfirmNpcBreakup then
                    callbacks.onConfirmNpcBreakup(event.npcId)
                end
            end,
        })
    end
    return UI.Panel {
        width = "100%",
        height = "auto",
        flexShrink = 0,
        paddingHorizontal = 14,
        paddingTop = 14,
        paddingBottom = 20,
        gap = 14,
        borderWidth = 1,
        borderLeftWidth = 4,
        borderColor = Theme.lineStrong,
        borderLeftColor = Theme.danger,
        borderRadius = 0,
        backgroundColor = Theme.surface,
        children = {
            UI.Panel {
                width = "100%",
                minHeight = 24,
                flexDirection = "row",
                alignItems = "center",
                children = {
                    Label("RELATIONSHIP_EVENT", {
                        flexGrow = 1,
                        fontSize = 9,
                        fontColor = Theme.muted,
                    }),
                    Label("⌂ 关系事件", {
                        fontSize = 9,
                        fontColor = Theme.danger,
                    }),
                },
            },
            Label(event.title or "《关系已经结束》", {
                width = "100%",
                fontSize = 20,
                fontWeight = "bold",
                fontColor = Theme.text,
                whiteSpace = "normal",
            }),
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "flex-start",
                gap = 12,
                children = {
                    UI.Panel {
                        width = 70,
                        height = 70,
                        flexShrink = 0,
                        justifyContent = "center",
                        alignItems = "center",
                        backgroundColor = Theme.background,
                        backgroundImage = portrait,
                        backgroundFit = portrait and "contain" or nil,
                        borderWidth = 1,
                        borderColor = Theme.lineStrong,
                        children = portrait and {} or {
                            PixelIcon.Build(PixelIcon.Paths.relationship, 46),
                        },
                    },
                    UI.Panel {
                        flexGrow = 1,
                        minWidth = 0,
                        gap = 10,
                        children = dialogue,
                    },
                },
            },
            UI.Panel {
                width = "100%",
                padding = 10,
                borderWidth = 1,
                borderColor = Theme.line,
                backgroundColor = Theme.backgroundSecondary,
                children = {
                    isDivorce and Label(string.format(
                        "财产分割：伴侣已分走 %d 活钱（离婚时余额的 1/3）。",
                        event.propertyShare or 0
                    ), {
                        width = "100%", fontSize = 10, fontWeight = "bold",
                        fontColor = Theme.danger, whiteSpace = "normal",
                        lineHeight = 1.4, marginBottom = 6,
                    }) or nil,
                    Label(isDivorce
                        and (event.hasNpcPartner
                            and "生活状态已改为离异。你们成为前任，婚姻事件停止，之后仍可能在原地点遇见。"
                            or "生活状态已改为离异。婚姻事件停止，原有共同居住状态也已结束。")
                        or "你们已被记录为前任。恋爱事件停止，之后仍可能在原地点遇见。", {
                        width = "100%",
                        fontSize = 9,
                        fontColor = Theme.muted,
                        whiteSpace = "normal",
                        lineHeight = 1.4,
                    }),
                },
            },
            UI.Panel { width = "100%", gap = 8, children = actionButtons },
        },
    }
end

return NpcBreakupPage
