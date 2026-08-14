local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local ProfileArchiveModel = require("ui.ProfileArchiveModel")
local PixelIcon = require("ui.PixelIcon")
local MonthlyScene = require("ui.MonthlyScene")
local LifeBackgroundData = require("data.LifeBackgroundData")
local NpcPresentationData = require("data.NpcPresentationData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local CareerLevelSystem = require("simulation.CareerLevelSystem")
local DebtSystem = require("simulation.DebtSystem")
local EconomySystem = require("simulation.EconomySystem")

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
        width = props.width or 116,
        height = props.height or 28,
        flexShrink = 0,
        fontSize = props.fontSize or 8,
        textColor = props.textColor or Theme.lineStrong,
        borderWidth = props.borderWidth or 0,
        borderColor = props.borderColor or Theme.line,
        borderRadius = 0,
        backgroundColor = props.backgroundColor or { 0, 0, 0, 0 },
        hoverBackgroundColor = props.hoverBackgroundColor or Theme.backgroundSecondary,
        pressedBackgroundColor = props.pressedBackgroundColor or Theme.surfaceMuted,
        onClick = onClick,
    }
end

local function SectionTitle(title, rightText, icon)
    return UI.Panel {
        width = "100%",
        minHeight = 24,
        flexDirection = "row",
        alignItems = "center",
        gap = 7,
        children = {
            icon and PixelIcon.Build(icon, 18) or nil,
            Label(title, { flexGrow = 1, fontSize = 13, fontWeight = "bold" }),
            rightText and Label(rightText, {
                fontSize = 9, fontColor = Theme.muted, textAlign = "right",
            }) or nil,
        },
    }
end

local function PortraitItem(label, value, icon, withDivider)
    return UI.Panel {
        flexGrow = 1,
        flexBasis = 0,
        minWidth = 0,
        minHeight = 54,
        paddingLeft = withDivider and 13 or 0,
        borderLeftWidth = withDivider and 1 or 0,
        borderLeftColor = Theme.line,
        flexDirection = "row",
        alignItems = "center",
        gap = 9,
        children = {
            PixelIcon.Build(icon, 21),
            UI.Panel {
                flexGrow = 1, minWidth = 0, gap = 3,
                children = {
                    Label(label, { fontSize = 8, fontColor = Theme.muted }),
                    Label(value, {
                        width = "100%", fontSize = 12, fontWeight = "bold",
                        whiteSpace = "normal", maxLines = 2,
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
            left = -235,
            top = -70,
            width = 546,
            height = 210,
            backgroundImage = "image/ui/scene/" .. asset,
            backgroundFit = "fill",
            pointerEvents = "none",
        })
    else
        table.insert(portraitChildren, PixelIcon.Build(PixelIcon.Paths.profilePerson, 52))
    end
    return UI.Panel {
        width = 76,
        minHeight = 102,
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
    local careerProgress = CareerLevelSystem.IsFormalCareer(state)
        and CareerLevelSystem.Progress(state) or nil
    local monthlyIncome = EconomySystem.EstimatedMonthlyIncomeFor(state)
    local nextIncomeText = "MAX"
    if careerProgress and not careerProgress.isMaxLevel then
        local nextConfig = CareerLevelSystem.ConfigForLevel(careerProgress.level + 1)
        nextIncomeText = string.format("+%d%%",
            math.floor((nextConfig.incomeMultiplier - 1) * 100 + 0.5))
    end
    local careerActions = UI.Panel {
        width = "100%",
        visible = false,
        marginTop = 8,
        paddingHorizontal = 10,
        paddingVertical = 8,
        flexDirection = "row",
        justifyContent = "flex-end",
        alignItems = "center",
        gap = 7,
        borderRadius = 2,
    }
    careerActions:AddChild(Label(string.format(
        "职业状态·%s｜每月工资%d活钱｜下一阶段活钱%s。",
        careerStatus, monthlyIncome, nextIncomeText
    ), {
        flexGrow = 1, minWidth = 0, fontSize = 8, fontColor = Theme.text,
        whiteSpace = "normal", lineHeight = 1.4,
    }))
    if callbacks.canResign then
        careerActions:AddChild(TextAction("辞职", callbacks.onRequestResignation, {
            width = 70, height = 30, borderWidth = 1, borderColor = Theme.danger,
            backgroundColor = Theme.danger, textColor = Theme.textOnDark,
            fontWeight = "bold",
        }))
    end
    local menuOpen = false
    local menuButton = nil
    menuButton = TextAction("…", function()
        menuOpen = not menuOpen
        careerActions:SetVisible(menuOpen)
        menuButton:SetText(menuOpen and "×" or "…")
        UI.MarkLayoutDirty()
    end, { width = 30, height = 28, fontSize = 13 })

    return UI.Panel {
        width = "100%",
        paddingVertical = 13,
        borderBottomWidth = 1,
        borderBottomColor = Theme.lineStrong,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "stretch",
                gap = 13,
                children = {
                    CurrentCharacterPortrait(state),
                    UI.Panel {
                        flexGrow = 1,
                        minWidth = 0,
                        gap = 6,
                        children = {
                            UI.Panel {
                                width = "100%", flexDirection = "row", alignItems = "flex-start",
                                children = {
                                    Label(state.playerName or "本人", {
                                        flexGrow = 1, minWidth = 0,
                                        fontSize = 21, fontWeight = "bold",
                                        whiteSpace = "normal", maxLines = 2,
                                    }),
                                    menuButton,
                                },
                            },
                            Label(identityDisplay, {
                                width = "100%", fontSize = 11, fontWeight = "bold",
                                fontColor = Theme.lineStrong, whiteSpace = "normal", maxLines = 2,
                            }),
                            careerProgress and Label(careerProgress.text, {
                                width = "100%", fontSize = 9, fontWeight = "bold",
                                fontColor = Theme.accentDark, whiteSpace = "nowrap",
                            }) or nil,
                            UI.Panel {
                                width = "100%", paddingTop = 4, gap = 2,
                                children = {
                                    Label("最初愿望", { fontSize = 8, fontColor = Theme.muted }),
                                    Label(wish, {
                                        width = "100%", fontSize = 10,
                                        whiteSpace = "normal", maxLines = 2,
                                    }),
                                },
                            },
                            Label(careerStatus, {
                                alignSelf = "flex-start",
                                paddingHorizontal = 6, paddingVertical = 2,
                                fontSize = 8, fontColor = Theme.accentDark,
                                backgroundColor = Theme.accentSoft,
                            }),
                        },
                    },
                },
            },
            careerActions,
        },
    }
end

local function CharacterPortrait(impressions)
    return UI.Panel {
        width = "100%",
        paddingVertical = 12,
        gap = 7,
        borderBottomWidth = 1,
        borderBottomColor = Theme.line,
        children = {
            SectionTitle("角色画像", nil, PixelIcon.Paths.profilePerson),
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 13,
                children = {
                    PortraitItem("体型", impressions.bodyType, PixelIcon.Paths.profileBodyShape, false),
                    PortraitItem("力量", impressions.strength, PixelIcon.Paths.profileStrength, true),
                },
            },
        },
    }
end

local function RelationshipSummary(state, callbacks)
    local details = LifeBackgroundData.Details(state.lifeBackground)
    local knownNpcIds = NpcPresentationData.KnownIds(state)
    local summaryParts = {
        details.relationship,
        details.residence,
        details.care,
        details.pet,
    }
    local summary = table.concat(summaryParts, " · ")
    local expanded = false
    local body = UI.Panel {
        width = "100%", visible = false,
        marginTop = 7,
        paddingHorizontal = 10,
        paddingVertical = 9,
        gap = 0,
        backgroundColor = Theme.backgroundSecondary,
        borderRadius = 2,
    }
    local arrow = Label("v", {
        width = 18, flexShrink = 0, textAlign = "right",
        fontSize = 12, fontWeight = "bold", fontColor = Theme.muted,
    })
    local section = UI.Panel {
        width = "100%", paddingVertical = 12, gap = 5,
        borderBottomWidth = 1, borderBottomColor = Theme.line,
    }
    local heading = UI.Panel {
        width = "100%", minHeight = 28, flexDirection = "row",
        alignItems = "center", gap = 7, cursor = "pointer",
        onClick = function()
            expanded = not expanded
            body:SetVisible(expanded)
            arrow:SetText(expanded and "^" or "v")
            UI.MarkLayoutDirty()
        end,
        children = {
            PixelIcon.Build(PixelIcon.Paths.profileRelationship, 18),
            Label("人物关系", { flexGrow = 1, minWidth = 0,
                fontSize = 13, fontWeight = "bold" }),
            Label("已认识 " .. tostring(#knownNpcIds) .. " 人", {
                fontSize = 9, fontColor = Theme.muted, textAlign = "right",
                whiteSpace = "nowrap", wordBreak = "normal" }),
            arrow,
        },
    }
    section:AddChild(heading)
    section:AddChild(Label(summary, {
        width = "100%", paddingLeft = 25, fontSize = 9,
        lineHeight = 1.45, fontColor = Theme.muted,
        whiteSpace = "normal", maxLines = 2,
    }))

    local backgroundRows = {
        { "关系状态", details.relationship, state.lifeBackground
            and state.lifeBackground.relationship == "married" and "离婚"
            or state.lifeBackground and state.lifeBackground.relationship == "dating"
                and "分手" or nil },
        { "居住状态", details.residence, state.lifeBackground
            and state.lifeBackground.residence ~= "with_partner" and "搬家" or nil },
        { "照护责任", details.care },
        { "宠物状态", details.pet },
    }
    body:AddChild(Label("生活背景", {
        width = "100%", paddingBottom = 4, fontSize = 9,
        fontWeight = "bold", fontColor = Theme.accent,
    }))
    for index, row in ipairs(backgroundRows) do
        local action = row[3]
        local actionCallback = action == "离婚" and callbacks.onRequestNpcDivorce
            or action == "分手" and callbacks.onRequestNpcBreakup
            or action == "搬家" and callbacks.onRequestMoveOut or nil
        body:AddChild(UI.Panel {
            width = "100%", minHeight = 34, flexDirection = "row",
            paddingHorizontal = 2,
            borderTopWidth = index > 1 and 1 or 0,
            borderTopColor = Theme.surfaceRaised,
            alignItems = "center", gap = 7, children = {
                Label(row[1], { width = 84, height = 24, flexShrink = 0,
                    verticalAlign = "middle", fontSize = 9, fontColor = Theme.muted }),
                Label(row[2] or "未登记", { width = 132, height = 24, flexShrink = 0,
                    verticalAlign = "middle", textAlign = "left", fontSize = 10,
                    fontColor = Theme.text,
                    whiteSpace = "normal", wordBreak = "break-word", maxLines = 2 }),
                UI.Panel {
                    flexGrow = 1, minWidth = 58, height = 27,
                    alignItems = "flex-end", justifyContent = "center",
                    children = action and { UI.Button {
                        text = action, width = 58, height = 27, flexShrink = 0,
                        fontSize = 9, fontWeight = "bold",
                        backgroundColor = Theme.danger,
                        hoverBackgroundColor = { 179, 88, 78, 255 },
                        pressedBackgroundColor = { 121, 60, 56, 255 },
                        textColor = Theme.textOnDark, borderWidth = 1,
                        borderColor = { 121, 60, 56, 255 }, borderRadius = 2,
                        onClick = actionCallback,
                    } } or {},
                },
            },
        })
    end

    local recent = {}
    for _, npcId in ipairs(knownNpcIds) do
        local config = NpcPresentationData.Get(state, npcId)
        local relation = NpcRelationshipService.EnsureState(state, npcId)
        if config and relation and relation.introCompleted then
            table.insert(recent, { id = npcId, config = config, relation = relation })
        end
    end
    table.sort(recent, function(a, b)
        return (a.relation.monthsSinceLastSeen or 999)
            < (b.relation.monthsSinceLastSeen or 999)
    end)
    if #recent > 0 then
        body:AddChild(Label("最近互动", {
            width = "100%", paddingTop = 8, paddingBottom = 3,
            borderTopWidth = 1, borderTopColor = Theme.line,
            fontSize = 9, fontWeight = "bold", fontColor = Theme.accent,
        }))
        for index = 1, math.min(2, #recent) do
            local item = recent[index]
            body:AddChild(UI.Panel {
                width = "100%", minHeight = 42, paddingVertical = 5,
                flexDirection = "row", alignItems = "center", gap = 9,
                borderTopWidth = index > 1 and 1 or 0,
                borderTopColor = Theme.line,
                children = {
                    UI.Panel { width = 32, height = 32, flexShrink = 0,
                        backgroundColor = Theme.backgroundSecondary,
                        backgroundImage = item.config.avatar,
                        backgroundFit = item.config.avatar and "contain" or nil },
                    UI.Panel { flexGrow = 1, minWidth = 0, gap = 2, children = {
                        Label(item.config.name, { width = "100%", fontSize = 10,
                            fontWeight = "bold", fontColor = Theme.text,
                            whiteSpace = "nowrap" }),
                        Label(NpcRelationshipService.RelationshipLabel(state, item.id), {
                            width = "100%", fontSize = 8, fontColor = Theme.muted,
                            whiteSpace = "nowrap" }),
                    } },
                },
            })
        end
    end
    body:AddChild(UI.Panel {
        width = "100%", alignItems = "flex-end", paddingTop = 5,
        children = { TextAction("查看全部关系  →", callbacks.onOpenProfileRelations, {
            width = 116,
            textColor = Theme.text,
            hoverBackgroundColor = Theme.surfaceRaised,
        }) },
    })
    section:AddChild(body)
    return section
end

local function CurrentStatus(model, callbacks)
    local rows = { SectionTitle("当前状态", tostring(model.activeCount) .. " 项", PixelIcon.Paths.profileHealth) }
    for index, item in ipairs(model.important) do
        local tagColor, tagBackground = KindStyle(item.kind)
        table.insert(rows, UI.Panel {
            width = "100%",
            paddingVertical = 8,
            borderTopWidth = index > 1 and 1 or 0,
            borderTopColor = Theme.line,
            gap = 4,
            children = {
                UI.Panel {
                    width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
                    children = {
                        Label(item.name, {
                            flexGrow = 1, minWidth = 0, fontSize = 11,
                            fontWeight = "bold", whiteSpace = "normal", maxLines = 2,
                        }),
                        Label(item.kind, {
                            flexShrink = 0,
                            paddingHorizontal = 5, paddingVertical = 2,
                            fontSize = 7, fontColor = tagColor,
                            backgroundColor = tagBackground,
                        }),
                    },
                },
                Label(item.impact, {
                    width = "100%", fontSize = 9, fontColor = Theme.muted,
                    whiteSpace = "normal", maxLines = 2,
                }),
            },
        })
    end
    if #model.important == 0 then
        table.insert(rows, Label("当前没有需要优先留意的身体状态。", {
            width = "100%", paddingVertical = 9, fontSize = 9, fontColor = Theme.muted,
        }))
    end
    table.insert(rows, UI.Panel {
        width = "100%", alignItems = "flex-end",
        children = { TextAction("查看身体详情  →", callbacks.onOpenProfileBody) },
    })
    return UI.Panel {
        width = "100%",
        paddingVertical = 12,
        gap = 3,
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
        paddingTop = 12,
        paddingBottom = 5,
        gap = 5,
        children = {
            SectionTitle("本月", nil, PixelIcon.Paths.profileCalendar),
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center", gap = 10,
                children = {
                    Label(summary, {
                        flexGrow = 1, minWidth = 0, fontSize = 9,
                        fontColor = Theme.muted, whiteSpace = "normal", maxLines = 2,
                    }),
                    TextAction("查看经过  →", function() callbacks.onNavigate("MONTH") end, {
                        width = 90,
                    }),
                },
            },
        },
    }
end

local function DebtSummary(state, callbacks)
    local summary = DebtSystem.Summary(state, EconomySystem.EstimatedMonthlyIncomeFor(state))
    if summary.activeCount <= 0 then
        return UI.Panel {
            width = "100%",
            paddingVertical = 12,
            gap = 6,
            borderBottomWidth = 1,
            borderBottomColor = Theme.line,
            children = {
                SectionTitle("负债情况", nil, PixelIcon.Paths.warning),
                Label("当前没有未结清负债。", {
                    width = "100%", fontSize = 9, fontColor = Theme.muted,
                }),
            },
        }
    end
    local estimateText
    if summary.estimatedMonths then
        estimateText = string.format("预计每月偿还 %d 活钱 · 大约还需 %d 个月",
            summary.monthlyRepayment, summary.estimatedMonths)
    else
        estimateText = "当前没有工资收入，暂时无法估算还清时间"
    end
    return UI.Panel {
        width = "100%",
        paddingTop = 12,
        paddingBottom = 22,
        gap = 7,
        borderBottomWidth = 1,
        borderBottomColor = Theme.line,
        children = {
            SectionTitle("负债情况", string.format("剩余 %d 活钱", summary.totalRemaining),
                PixelIcon.Paths.warning),
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center", gap = 9,
                children = {
                    UI.ProgressBar {
                        flexGrow = 1, minWidth = 0, height = 8,
                        value = summary.totalRepaid, max = math.max(1, summary.totalPayable),
                        showLabel = false, fillColor = Theme.accent,
                        backgroundColor = Theme.surfaceMuted,
                        borderWidth = 1, borderColor = Theme.lineStrong,
                    },
                    Label(string.format("%d%%", summary.progressPercent), {
                        width = 36, flexShrink = 0, textAlign = "right",
                        fontSize = 9, fontWeight = "bold", fontColor = Theme.accentDark,
                    }),
                },
            },
            Label(string.format("已还 %d / 共 %d 活钱", summary.totalRepaid,
                summary.totalPayable), {
                width = "100%", fontSize = 9, fontColor = Theme.text,
            }),
            Label(estimateText, {
                width = "100%", fontSize = 9, fontColor = Theme.muted,
                whiteSpace = "normal", lineHeight = 1.45,
            }),
            Label("按当前工资的 25% 且余额足够估算；收入变化或余额不足会延长。", {
                width = "100%", fontSize = 8, fontColor = Theme.muted,
                whiteSpace = "normal", lineHeight = 1.45,
            }),
            TextAction("提前还款", callbacks.onRequestEarlyDebtRepayment, {
                width = 92, height = 30, borderWidth = 1,
                borderColor = Theme.lineStrong,
                backgroundColor = Theme.backgroundSecondary,
                textColor = Theme.text,
            }),
        },
    }
end

function ProfileOverview.Build(state, callbacks, identityDisplay, wish)
    local model = ProfileArchiveModel.Collect(state)
    return UI.Panel {
        width = "100%",
        paddingHorizontal = 12,
        paddingVertical = 11,
        backgroundColor = Theme.surface,
        borderWidth = 1,
        borderColor = Theme.line,
        borderRadius = 0,
        children = {
            IdentityHeader(state, identityDisplay, wish, callbacks),
            CharacterPortrait(model.evaluations),
            RelationshipSummary(state, callbacks),
            CurrentStatus(model, callbacks),
            DebtSummary(state, callbacks),
            CurrentMonth(state, callbacks),
        },
    }
end

return ProfileOverview
