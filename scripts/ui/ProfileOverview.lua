local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local ProfileArchiveModel = require("ui.ProfileArchiveModel")
local PixelIcon = require("ui.PixelIcon")
local MonthlyScene = require("ui.MonthlyScene")

local ProfileOverview = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function CareerStatus(state)
    if state.employmentStatus == "unemployed" then return "失业" end
    if state.occupation == "freelancer" then return "自由职业" end
    if state.occupation == "family_caregiver" then return "全职照护" end
    return "在职"
end

local function KindStyle(kind)
    if kind == "永久" then return Theme.danger, { 224, 200, 195, 255 } end
    if kind == "长期" then return Theme.accentDark, Theme.accentSoft end
    return Theme.accentDark, Theme.backgroundSecondary
end

local function TextAction(text, onClick, props)
    props = props or {}
    return UI.Button {
        text = text,
        width = props.width or 148,
        height = props.height or 38,
        flexShrink = 0,
        fontSize = props.fontSize or 14,
        textColor = props.textColor or Theme.lineStrong,
        borderWidth = props.borderWidth or 0,
        borderColor = props.borderColor or Theme.line,
        borderRadius = 0,
        backgroundColor = props.backgroundColor or { 0, 0, 0, 0 },
        hoverBackgroundColor = Theme.backgroundSecondary,
        pressedBackgroundColor = Theme.surfaceMuted,
        onClick = onClick,
    }
end

local function SectionTitle(title, rightText, icon)
    return UI.Panel {
        width = "100%",
        minHeight = 34,
        flexDirection = "row",
        alignItems = "center",
        gap = 10,
        children = {
            icon and PixelIcon.Build(icon, 23) or nil,
            Label(title, { flexGrow = 1, fontSize = 22, fontWeight = "bold" }),
            rightText and Label(rightText, {
                fontSize = 13, fontColor = Theme.muted, textAlign = "right",
            }) or nil,
        },
    }
end

local function PortraitItem(label, value, icon, withDivider)
    return UI.Panel {
        flexGrow = 1,
        flexBasis = 0,
        minWidth = 0,
        minHeight = 82,
        paddingLeft = withDivider and 20 or 0,
        borderLeftWidth = withDivider and 1 or 0,
        borderLeftColor = Theme.line,
        flexDirection = "row",
        alignItems = "center",
        gap = 12,
        children = {
            PixelIcon.Build(icon, 28),
            UI.Panel {
                flexGrow = 1, minWidth = 0, gap = 6,
                children = {
                    Label(label, { fontSize = 14, fontColor = Theme.muted }),
                    Label(value, {
                        width = "100%", fontSize = 20, fontWeight = "bold",
                        whiteSpace = "normal", maxLines = 2,
                        lineHeight = 1.35,
                    }),
                },
            },
        },
    }
end

local function CurrentCharacterPortrait(state)
    local variant, asset = MonthlyScene.ResolveCharacterState(state)
    local hasCurrentImage = variant ~= nil and variant ~= "empty"
        and type(asset) == "string" and asset ~= ""
    local portraitChildren = {}
    if hasCurrentImage then
        -- 场景人物贴图是 780×300 的透明整层；这里放大并裁切人物所在区域，
        -- 保证档案与本月场景使用同一张状态贴图，而不是另维护头像映射。
        table.insert(portraitChildren, UI.Panel {
            position = "absolute",
            left = -340,
            top = -135,
            width = 780,
            height = 336,
            backgroundImage = "image/ui/scene/" .. asset,
            backgroundFit = "fill",
            pointerEvents = "none",
        })
    else
        table.insert(portraitChildren, PixelIcon.Build(PixelIcon.Paths.profilePerson, 52))
    end
    return UI.Panel {
        width = 100,
        minHeight = 136,
        flexShrink = 0,
        justifyContent = "center",
        alignItems = "center",
        overflow = "hidden",
        backgroundColor = Theme.surfaceRaised,
        children = portraitChildren,
    }
end

local function IdentityHeader(state, identityDisplay, wish, callbacks)
    local careerStatus = CareerStatus(state)
    local careerDetail = Label(identityDisplay .. " · " .. careerStatus, {
        width = "100%", visible = false,
        paddingTop = 8, fontSize = 12, fontColor = Theme.muted,
        textAlign = "right", whiteSpace = "normal", lineHeight = 1.45,
    })
    local careerActions = UI.Panel {
        width = "100%",
        visible = false,
        paddingTop = 12,
        flexDirection = "row",
        justifyContent = "flex-end",
        alignItems = "center",
        gap = 10,
    }
    careerActions:AddChild(Label("职业状态 · " .. careerStatus, {
        flexGrow = 1, minWidth = 0, fontSize = 11, fontColor = Theme.muted,
    }))
    careerActions:AddChild(TextAction("职业详情", function()
        careerDetail:SetVisible(not careerDetail:IsVisible())
        UI.MarkLayoutDirty()
    end, {
        width = 84, height = 34, fontSize = 11,
        borderWidth = 1, backgroundColor = Theme.surface,
    }))
    if callbacks.canResign then
        careerActions:AddChild(TextAction("辞职", callbacks.onRequestResignation, {
            width = 58, height = 34, fontSize = 11,
            borderWidth = 1, borderColor = Theme.danger,
            textColor = Theme.danger,
        }))
    end
    local menuOpen = false
    local menuButton = nil
    menuButton = TextAction("…", function()
        menuOpen = not menuOpen
        careerActions:SetVisible(menuOpen)
        menuButton:SetText(menuOpen and "×" or "…")
        UI.MarkLayoutDirty()
    end, { width = 36, height = 34, fontSize = 15 })

    return UI.Panel {
        width = "100%",
        paddingVertical = 22,
        borderBottomWidth = 1,
        borderBottomColor = Theme.lineStrong,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "stretch",
                gap = 21,
                children = {
                    CurrentCharacterPortrait(state),
                    UI.Panel {
                        flexGrow = 1,
                        minWidth = 0,
                        gap = 9,
                        children = {
                            UI.Panel {
                                width = "100%", flexDirection = "row", alignItems = "flex-start",
                                children = {
                                    Label(state.playerName or "本人", {
                                        flexGrow = 1, minWidth = 0,
                                        fontSize = 28, fontWeight = "bold",
                                        whiteSpace = "normal", maxLines = 2,
                                        lineHeight = 1.2,
                                    }),
                                    menuButton,
                                },
                            },
                            Label(identityDisplay, {
                                width = "100%", fontSize = 17, fontWeight = "bold",
                                fontColor = Theme.lineStrong, whiteSpace = "normal", maxLines = 2,
                                lineHeight = 1.4,
                            }),
                            UI.Panel {
                                width = "100%", paddingTop = 7, gap = 6,
                                children = {
                                    Label("最初愿望", { fontSize = 14, fontColor = Theme.muted }),
                                    Label(wish, {
                                        width = "100%", fontSize = 16,
                                        whiteSpace = "normal", maxLines = 3,
                                        lineHeight = 1.5,
                                    }),
                                },
                            },
                            Label(careerStatus, {
                                alignSelf = "flex-start",
                                paddingHorizontal = 9, paddingVertical = 4,
                                fontSize = 13, fontColor = Theme.accentDark,
                                backgroundColor = Theme.accentSoft,
                            }),
                        },
                    },
                },
            },
            careerActions,
            careerDetail,
        },
    }
end

local function CharacterPortrait(impressions)
    return UI.Panel {
        width = "100%",
        paddingVertical = 18,
        gap = 12,
        borderBottomWidth = 1,
        borderBottomColor = Theme.line,
        children = {
            SectionTitle("角色画像", nil, PixelIcon.Paths.profilePerson),
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 20,
                children = {
                    PortraitItem("体型", impressions.bodyType, PixelIcon.Paths.profileBodyShape, false),
                    PortraitItem("力量", impressions.strength, PixelIcon.Paths.profileStrength, true),
                },
            },
        },
    }
end

local function CurrentStatus(model, callbacks)
    local rows = { SectionTitle("当前状态", tostring(model.activeCount) .. " 项", PixelIcon.Paths.profileHealth) }
    for index, item in ipairs(model.important) do
        local tagColor, tagBackground = KindStyle(item.kind)
        table.insert(rows, UI.Panel {
            width = "100%",
            paddingVertical = 16,
            borderTopWidth = index > 1 and 1 or 0,
            borderTopColor = Theme.line,
            gap = 7,
            children = {
                UI.Panel {
                    width = "100%", flexDirection = "row", alignItems = "center", gap = 10,
                    children = {
                        Label(item.name, {
                            flexGrow = 1, minWidth = 0, fontSize = 18,
                            fontWeight = "bold", whiteSpace = "normal", maxLines = 2,
                            lineHeight = 1.35,
                        }),
                        Label(item.kind, {
                            flexShrink = 0,
                            paddingHorizontal = 8, paddingVertical = 3,
                            fontSize = 12, fontColor = tagColor,
                            backgroundColor = tagBackground,
                        }),
                    },
                },
                Label(item.impact, {
                    width = "100%", fontSize = 15, fontColor = Theme.muted,
                    whiteSpace = "normal", maxLines = 3, lineHeight = 1.5,
                }),
            },
        })
    end
    if #model.important == 0 then
        table.insert(rows, Label("当前没有需要优先留意的身体状态。", {
            width = "100%", paddingVertical = 16, fontSize = 15,
            fontColor = Theme.muted, lineHeight = 1.5,
        }))
    end
    table.insert(rows, UI.Panel {
        width = "100%", alignItems = "flex-end",
        children = { TextAction("查看身体详情  →", callbacks.onOpenProfileBody) },
    })
    return UI.Panel {
        width = "100%",
        paddingVertical = 18,
        gap = 7,
        borderBottomWidth = 1,
        borderBottomColor = Theme.line,
        children = rows,
    }
end

local function CurrentMonth(state, callbacks)
    local archive = state.currentLedger and state.currentLedger.archiveSummary
    local summary = archive and archive[1] or "训练与生活仍在继续。"
    return UI.Panel {
        width = "100%",
        paddingTop = 18,
        paddingBottom = 24,
        gap = 12,
        children = {
            SectionTitle("本月", nil, PixelIcon.Paths.profileCalendar),
            UI.Panel {
                width = "100%", gap = 10,
                children = {
                    Label(summary, {
                        width = "100%", fontSize = 16,
                        fontColor = Theme.muted, whiteSpace = "normal", maxLines = 3,
                        lineHeight = 1.5,
                    }),
                    UI.Panel {
                        width = "100%", alignItems = "flex-end",
                        children = {
                            TextAction("查看经过  →", function() callbacks.onNavigate("MONTH") end),
                        },
                    },
                },
            },
        },
    }
end

function ProfileOverview.Build(state, callbacks, identityDisplay, wish)
    local model = ProfileArchiveModel.Collect(state)
    return UI.Panel {
        width = "100%",
        paddingHorizontal = 14,
        paddingTop = 4,
        paddingBottom = 30,
        gap = 18,
        children = {
            IdentityHeader(state, identityDisplay, wish, callbacks),
            CharacterPortrait(model.evaluations),
            CurrentStatus(model, callbacks),
            CurrentMonth(state, callbacks),
        },
    }
end

return ProfileOverview
