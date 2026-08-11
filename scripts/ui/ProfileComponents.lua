local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")

local ProfileComponents = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function ProfileComponents.ProfileHeroHeader(playerName)
    local displayName = tostring(playerName or ""):match("^%s*(.-)%s*$")
    if displayName == "" then displayName = "本人" end
    return UI.Panel {
        width = "100%",
        minHeight = 58,
        paddingHorizontal = 14,
        paddingVertical = 10,
        flexDirection = "row",
        alignItems = "center",
        gap = 10,
        backgroundColor = Theme.header,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        borderRadius = 0,
        children = {
            UI.Panel {
                width = 30,
                height = 30,
                justifyContent = "center",
                alignItems = "center",
                borderWidth = 1,
                borderColor = Theme.accent,
                borderRadius = 0,
                children = {
                    Label("▣", { fontSize = 14, fontColor = Theme.accent }),
                },
            },
            Label(displayName, {
                flexGrow = 1,
                minWidth = 0,
                minHeight = 30,
                alignSelf = "center",
                verticalAlign = "middle",
                fontSize = 22,
                fontWeight = "bold",
                fontColor = Theme.textOnDark,
                lineHeight = 1.2,
                whiteSpace = "normal",
                wordBreak = "break-word",
                maxLines = 2,
            }),
            Label("VERSION 1.3", {
                height = 30,
                alignSelf = "center",
                verticalAlign = "middle",
                fontSize = 10,
                fontColor = Theme.backgroundSecondary,
                textAlign = "right",
            }),
        },
    }
end

local function SummaryColumn(label, value, withDivider, iconPath)
    local valueChildren = {}
    if iconPath then table.insert(valueChildren, PixelIcon.Build(iconPath, 18)) end
    table.insert(valueChildren, Label(value, {
        minWidth = 0,
        flexGrow = 1,
        fontSize = 13,
        fontWeight = "bold",
        whiteSpace = "normal",
        wordBreak = "break-word",
        maxLines = 2,
    }))
    return UI.Panel {
        flexGrow = 1,
        flexBasis = 0,
        minWidth = 0,
        minHeight = 48,
        paddingLeft = withDivider and 12 or 0,
        borderLeftWidth = withDivider and 1 or 0,
        borderLeftColor = Theme.line,
        gap = 4,
        children = {
            Label(label, { fontSize = 8, fontColor = Theme.muted }),
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 6,
                children = valueChildren,
            },
        },
    }
end

local function IdentityIcon(identity)
    identity = identity or ""
    if identity:find("学生", 1, true) or identity:find("研究", 1, true) then
        return PixelIcon.Paths.graduation
    end
    if identity:find("技术", 1, true) or identity:find("办公室", 1, true) or identity:find("行政", 1, true) then
        return PixelIcon.Paths.memory
    end
    if identity:find("平台", 1, true) or identity:find("自由", 1, true) then
        return PixelIcon.Paths.liveStatus
    end
    return PixelIcon.Paths.hierarchy
end

function ProfileComponents.IdentitySummary(identity, wish)
    return UI.Panel {
        width = "100%",
        paddingHorizontal = 12,
        paddingVertical = 10,
        flexDirection = "row",
        alignItems = "stretch",
        gap = 12,
        backgroundColor = Theme.surface,
        borderWidth = 1,
        borderColor = Theme.line,
        borderRadius = 0,
        children = {
            SummaryColumn("身份", identity, false, PixelIcon.Paths.profileIdentity or IdentityIcon(identity)),
            SummaryColumn("最初愿望", wish, true, PixelIcon.Paths.profileTalent),
        },
    }
end

function ProfileComponents.ResignationAction(onRequest)
    return UI.Panel {
        width = "100%",
        minHeight = 58,
        paddingLeft = 11,
        paddingRight = 9,
        paddingVertical = 8,
        flexDirection = "row",
        alignItems = "center",
        gap = 9,
        backgroundColor = Theme.surface,
        borderWidth = 1,
        borderColor = Theme.line,
        borderLeftWidth = 3,
        borderLeftColor = Theme.danger,
        borderRadius = 0,
        children = {
            UI.Panel {
                width = 28,
                height = 28,
                flexShrink = 0,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = Theme.backgroundSecondary,
                borderWidth = 1,
                borderColor = { 121, 60, 56, 255 },
                borderRadius = 0,
                children = {
                    PixelIcon.Build(PixelIcon.Paths.brokenLink, 18),
                },
            },
            UI.Panel {
                flexGrow = 1,
                flexBasis = 0,
                minWidth = 0,
                gap = 3,
                children = {
                    Label("职业操作", {
                        width = "100%",
                        fontSize = 10,
                        fontWeight = "bold",
                        fontColor = Theme.text,
                    }),
                    Label("辞职后每月工资为 0，请谨慎决定。", {
                        width = "100%",
                        fontSize = 8,
                        fontColor = Theme.muted,
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                        maxLines = 2,
                        lineHeight = 1.25,
                    }),
                },
            },
            UI.Button {
                text = "辞职",
                width = 76,
                height = 34,
                flexShrink = 0,
                fontSize = 10,
                fontWeight = "bold",
                backgroundColor = Theme.danger,
                hoverBackgroundColor = { 179, 88, 78, 255 },
                pressedBackgroundColor = { 121, 60, 56, 255 },
                textColor = Theme.textOnDark,
                borderWidth = 2,
                borderColor = { 121, 60, 56, 255 },
                borderRadius = 0,
                ariaLabel = "辞职：主动结束当前工作",
                accessibilityLabel = "辞职：主动结束当前工作",
                onClick = onRequest,
            },
        },
    }
end

function ProfileComponents.ProfileTabs(tabs, activeId, onSelect)
    local children = {}
    local refs = {}
    for _, tab in ipairs(tabs) do
        local tabId = tab.id
        local active = tabId == activeId
        local button = UI.Button {
            id = "tutorial-profile-tab-" .. string.lower(tabId),
            flexGrow = 1,
            height = 38,
            paddingHorizontal = 5,
            paddingVertical = 0,
            justifyContent = "center",
            alignItems = "center",
            borderWidth = 0,
            borderBottomWidth = active and 2 or 0,
            borderBottomColor = Theme.accent,
            borderRadius = 0,
            backgroundColor = active and Theme.header or { 0, 0, 0, 0 },
            hoverBackgroundColor = active and Theme.headerSecondary or Theme.surfaceRaised,
            pressedBackgroundColor = active and Theme.headerSecondary or Theme.backgroundSecondary,
            children = {
                UI.Panel {
                    flexDirection = "row",
                    alignItems = "center",
                    justifyContent = "center",
                    gap = 8,
                    pointerEvents = "none",
                    children = {
                        tab.icon and PixelIcon.Build(tab.icon, 18) or nil,
                        Label(tab.text, {
                            id = "profileTabLabel",
                            fontSize = 12,
                            fontColor = active and Theme.textOnDark or Theme.muted,
                        }),
                    },
                },
            },
            onClick = function() onSelect(tabId) end,
        }
        refs[tabId] = button
        table.insert(children, button)
    end
    return UI.Panel {
        width = "100%",
        height = 38,
        flexDirection = "row",
        gap = 5,
        children = children,
    }, refs
end

function ProfileComponents.MonthlyStatusHint(onClick)
    return UI.Button {
        width = "100%",
        height = "auto",
        minHeight = 46,
        paddingHorizontal = 11,
        paddingVertical = 9,
        flexDirection = "row",
        alignItems = "center",
        gap = 9,
        borderWidth = 1,
        borderColor = Theme.line,
        borderLeftWidth = 3,
        borderLeftColor = Theme.accentDark,
        borderRadius = 0,
        backgroundColor = Theme.surfaceRaised,
        hoverBackgroundColor = Theme.backgroundSecondary,
        pressedBackgroundColor = Theme.surfaceMuted,
        onClick = onClick,
        children = {
            PixelIcon.Build(PixelIcon.Paths.warning, 16),
            Label("当前状态由场景人物禀告。点击返回本月查看", {
                flexGrow = 1,
                minWidth = 0,
                height = 22,
                alignSelf = "center",
                verticalAlign = "middle",
                fontSize = 10,
                fontColor = Theme.muted,
                whiteSpace = "nowrap",
            }),
            Label("→", {
                width = 18,
                height = 22,
                flexShrink = 0,
                alignSelf = "center",
                textAlign = "center",
                verticalAlign = "middle",
                fontSize = 12,
                fontColor = Theme.lineStrong,
            }),
        },
    }
end

function ProfileComponents.ModuleCard(title, rightText, children, props)
    props = props or {}
    local body = {
        UI.Panel {
            width = "100%",
            minHeight = 22,
            flexDirection = "row",
            alignItems = "center",
            children = {
                Label(title, {
                    flexGrow = 1,
                    fontSize = 13,
                    fontWeight = "bold",
                }),
                rightText and Label(rightText, {
                    fontSize = 9,
                    fontColor = props.rightColor or Theme.muted,
                    textAlign = "right",
                }) or nil,
            },
        },
    }
    for _, child in ipairs(children or {}) do table.insert(body, child) end
    return UI.Panel {
        width = "100%",
        paddingHorizontal = 12,
        paddingVertical = 11,
        gap = props.gap or 8,
        backgroundColor = props.backgroundColor or Theme.surface,
        borderWidth = 1,
        borderColor = props.borderColor or Theme.line,
        borderLeftWidth = props.accentColor and 3 or 1,
        borderLeftColor = props.accentColor or props.borderColor or Theme.line,
        borderRadius = 0,
        children = body,
    }
end

local IMPRESSION_ICONS = {
    bodyType = PixelIcon.Paths.profileBodyShape,
    strength = PixelIcon.Paths.profileStrength,
    endurance = PixelIcon.Paths.healthScene,
    recovery = PixelIcon.Paths.sleep,
}

function ProfileComponents.BodyImpressionSection(items, onSelect, hintLabel)
    local rows = {}
    for index, item in ipairs(items) do
        local itemValue = item.value
        table.insert(rows, UI.Button {
            width = "100%",
            height = "auto",
            minHeight = 43,
            paddingLeft = 9,
            paddingRight = 0,
            paddingVertical = 7,
            flexDirection = "row",
            alignItems = "center",
            gap = 9,
            borderWidth = 0,
            borderTopWidth = index > 1 and 1 or 0,
            borderTopColor = Theme.line,
            borderRadius = 0,
            backgroundColor = Theme.surface,
            hoverBackgroundColor = Theme.surfaceRaised,
            pressedBackgroundColor = Theme.backgroundSecondary,
            onClick = function() onSelect(itemValue) end,
            children = {
                UI.Panel {
                    width = 25,
                    height = 25,
                    flexShrink = 0,
                    justifyContent = "center",
                    alignItems = "center",
                    backgroundColor = Theme.backgroundSecondary,
                    borderWidth = 1,
                    borderColor = Theme.line,
                        borderRadius = 0,
                    children = {
                        PixelIcon.Build(IMPRESSION_ICONS[item.id] or PixelIcon.Paths.health, 20),
                    },
                },
                Label(item.label, { width = 48, fontSize = 9, fontColor = Theme.muted }),
                Label(item.value, {
                    flexGrow = 1,
                    minWidth = 0,
                    fontSize = 14,
                    fontWeight = "bold",
                    textAlign = "right",
                }),
            },
        })
    end
    table.insert(rows, hintLabel)
    return ProfileComponents.ModuleCard("身体评价", "点击查看解释", rows, { gap = 0 })
end

return ProfileComponents
