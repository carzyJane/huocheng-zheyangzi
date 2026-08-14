local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local GameMeta = require("data.GameMeta")
local EconomySystem = require("simulation.EconomySystem")
local PixelIcon = require("ui.PixelIcon")
local MoneyDisplay = require("ui.MoneyDisplay")
local GameState = require("core.GameState")
local MainPageTutorial = require("ui.MainPageTutorial")
local HealthLocationEngine = require("simulation.HealthLocationEngine")

local LocationChrome = {}

local FORCED_CAREER_PHASES = {
    STUDENT_TRANSITION = true,
    STUDENT_OCCUPATION_SELECT = true,
    OCCUPATIONAL_DISEASE_EVENT = true,
    SOCIAL_JOB_LOSS_EVENT = true,
    UNEMPLOYMENT_TO_FREELANCER_EVENT = true,
    STUDENT_CAREER_RESULT = true,
    FATHER_ILLNESS_EVENT = true,
    FATHER_DEATH_EVENT = true,
}

local function IsForcedCareerPage(state)
    return FORCED_CAREER_PHASES[state.phase] == true
end

function LocationChrome.IsBottomNavigationDisabled(state, pageId)
    local responseEvent = state.currentLedger and state.currentLedger.responseEvent
    local forcedResponse = state.phase == "MONTH_ACTIVE" and responseEvent
        and (responseEvent.handlingPriority == "forced"
            or responseEvent.handling == "forced"
            or responseEvent.category == "FORCED_DECISION")
    local resultLocked = state.phase == "MONTH_RESULT" or state.phase == "YEAR_REPORT"
    if resultLocked then return pageId == "LOCATIONS" end
    return (IsForcedCareerPage(state) or forcedResponse) and pageId ~= "MONTH"
end

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function BalanceAmount(state, callbacks, props)
    local view = MoneyDisplay.Amount(EconomySystem.Balance(state), props)
    if callbacks and callbacks.onMoneyBalanceView then
        callbacks.onMoneyBalanceView(view)
    end
    return view
end

local function CoverHeader(state, callbacks)
    local function HeaderAction(text, onClick)
        return UI.Panel {
            minHeight = 22,
            paddingHorizontal = 7,
            paddingVertical = 3,
            justifyContent = "center",
            borderWidth = 1,
            borderColor = Theme.line,
            borderRadius = 0,
            backgroundColor = Theme.backgroundSecondary,
            cursor = onClick and "pointer" or "default",
            onClick = onClick,
            children = {
                Label("[" .. text .. "]", {
                    fontSize = 9,
                    fontColor = Theme.muted,
                    verticalAlign = "middle",
                }),
            },
        }
    end
    return UI.Panel {
        width = "100%",
        height = 112,
        flexShrink = 0,
        position = "relative",
        overflow = "hidden",
        paddingLeft = 14,
        paddingTop = 12,
        paddingRight = 14,
        paddingBottom = 10,
        backgroundColor = { 217, 221, 200, 255 },
        borderBottomWidth = 2,
        borderBottomColor = Theme.accent,
        borderRadius = 0,
        children = {
            UI.Panel {
                position = "absolute",
                right = "8%",
                bottom = 0,
                width = "38%",
                height = "72%",
                opacity = 0.42,
                backgroundImage = "image/ui/header-city.png",
                backgroundFit = "cover",
                pointerEvents = "none",
            },
            UI.Panel {
                position = "absolute",
                left = 14,
                top = 12,
                width = "55%",
                gap = 5,
                children = {
                    Label(GameMeta.Name, {
                        width = "100%",
                        fontSize = 19,
                        fontWeight = "bold",
                        lineHeight = 1.1,
                        letterSpacing = 1,
                        fontColor = Theme.text,
                        maxLines = 1,
                    }),
                    Label("人生负责施压，身体负责留下证据", {
                        width = "100%",
                        fontSize = 10,
                        fontWeight = "600",
                        lineHeight = 1.4,
                        letterSpacing = 0.5,
                        fontColor = { 78, 93, 85, 255 },
                        whiteSpace = "nowrap",
                        maxLines = 1,
                    }),
                    UI.Panel {
                        id = "tutorial-live-money",
                        alignSelf = "flex-start",
                        minHeight = 40,
                        paddingHorizontal = 8,
                        paddingVertical = 7,
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 5,
                        zIndex = 20,
                        cursor = callbacks and callbacks.onOpenMoneyRelief and "pointer" or "default",
                        onClick = callbacks and callbacks.onOpenMoneyRelief or nil,
                        children = {
                            BalanceAmount(state, callbacks, {
                                fontSize = 12, iconSize = 15, gap = 4,
                                fontColor = Theme.accentDark,
                                pointerEvents = "none",
                            }),
                            Label("活钱", { fontSize = 8, fontColor = Theme.text,
                                pointerEvents = "none" }),
                            MoneyDisplay.AddIcon(13),
                        },
                    },
                },
            },
            UI.Panel {
                position = "absolute",
                right = 12,
                top = 10,
                flexDirection = "row",
                gap = 5,
                children = {
                    HeaderAction("设置", callbacks and callbacks.onOpenSettings or nil),
                    HeaderAction("帮助", callbacks and callbacks.onOpenHelp or nil),
                },
            },
        },
    }
end

local function CompactHeader(state, callbacks)
    return UI.Panel {
        width = "100%",
        height = 40,
        flexDirection = "row",
        alignItems = "center",
        paddingHorizontal = 11,
        children = {
            Label(GameMeta.Name, {
                flexGrow = 1, minWidth = 0, maxLines = 1,
                fontSize = 11, fontColor = Theme.text,
            }),
            UI.Panel { height = 40, minWidth = 92, paddingHorizontal = 10,
                justifyContent = "center", zIndex = 20,
                cursor = callbacks and callbacks.onOpenMoneyRelief and "pointer" or "default",
                onClick = callbacks and callbacks.onOpenMoneyRelief or nil,
                children = { UI.Panel {
                    flexDirection = "row", alignItems = "center", gap = 4,
                    pointerEvents = "none",
                    children = {
                        BalanceAmount(state, callbacks, {
                            fontSize = 10, iconSize = 14,
                            fontColor = Theme.accentDark,
                            pointerEvents = "none",
                        }),
                        Label("活钱", { fontSize = 8, fontColor = Theme.text,
                            pointerEvents = "none" }),
                        MoneyDisplay.AddIcon(12),
                    },
                } } },
            UI.Panel {
                height = 28,
                paddingLeft = 10,
                justifyContent = "center",
                onClick = callbacks and callbacks.onOpenSettings or nil,
                children = {
                    Label("设置", { fontSize = 10, fontColor = Theme.muted }),
                },
            },
            UI.Panel {
                height = 28,
                paddingLeft = 8,
                justifyContent = "center",
                onClick = callbacks and callbacks.onOpenHelp or nil,
                children = {
                    Label("帮助", { fontSize = 10, fontColor = Theme.muted }),
                },
            },
        },
    }
end

function LocationChrome.LocationTopBar(state, callbacks)
    if IsForcedCareerPage(state) then
        return UI.Panel {
            width = "100%",
            height = 46,
            flexShrink = 0,
            paddingHorizontal = 12,
            flexDirection = "row",
            alignItems = "center",
            backgroundColor = Theme.surface,
            borderBottomWidth = 1,
            borderBottomColor = Theme.lineStrong,
            borderRadius = 0,
            children = {
                Label("本月处理", {
                    flexGrow = 1,
                    fontSize = 11,
                    fontWeight = "bold",
                }),
                Label(string.format("第%d年 · %02d月", state.time.year, state.time.month), {
                    fontSize = 10,
                    fontColor = Theme.muted,
                }),
                UI.Panel {
                    flexGrow = 1,
                },
            },
        }
    end
    local topChildren = {
        state.currentPage == "MONTH"
            and CoverHeader(state, callbacks)
            or CompactHeader(state, callbacks),
    }
    if state.currentPage == "MONTH" then
        table.insert(topChildren, UI.Panel {
            width = "100%",
            minHeight = 36,
            paddingHorizontal = 8,
            paddingVertical = 5,
            flexDirection = "row",
            alignItems = "stretch",
            backgroundColor = Theme.background,
            borderTopWidth = 1,
            borderTopColor = Theme.line,
            children = {
                LocationChrome.StatusCell(PixelIcon.Paths.clock, "活了",
                    GameState.GetSurvivalText(state), false),
                LocationChrome.StatusCell(PixelIcon.Paths.calendar, "",
                    string.format("第%d年 %02d月", state.time.year, state.time.month), true),
            },
        })
    end
    return UI.Panel {
        width = "100%",
        flexShrink = 0,
        backgroundColor = Theme.surface,
        borderBottomWidth = 1,
        borderBottomColor = Theme.lineStrong,
        borderRadius = 0,
        children = topChildren,
    }
end

function LocationChrome.StatusCell(iconPath, labelText, valueText, withDivider, iconTint)
    return UI.Panel {
        flexGrow = 1,
        flexBasis = 0,
        minWidth = 0,
        minHeight = 26,
        paddingHorizontal = 4,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "center",
        gap = 3,
        borderLeftWidth = withDivider and 1 or 0,
        borderLeftColor = Theme.line,
        children = {
            PixelIcon.Build(iconPath, 14, { imageTint = iconTint }),
            Label(labelText, {
                flexShrink = 0,
                fontSize = 9,
                fontColor = Theme.muted,
            }),
            Label(valueText, {
                minWidth = 0,
                maxLines = 1,
                fontSize = 9,
                fontColor = Theme.text,
            }),
        },
    }
end

function LocationChrome.LocationBottomNavigation(state, callbacks)
    local pages = {
        { id = "MONTH", label = "[本月]" },
        { id = "LOCATIONS", label = "[地点]" },
        { id = "PROFILE", label = "[本人]" },
    }
    local children = {}
    local forcedCareerPage = IsForcedCareerPage(state)
    local ledger = state.currentLedger
    local hasPendingLocation = ledger
        and ledger.settlement == nil
        and ledger.pendingLocationEntry == nil
        and HealthLocationEngine.RemainingActions(state, ledger) > 0
        and ledger.healthLocationsAutoSettled ~= true
        and #(ledger.healthLocations or {}) > 0
    for _, page in ipairs(pages) do
        local pageId = page.id
        local active = (forcedCareerPage and pageId == "MONTH")
            or (not forcedCareerPage and state.currentPage == pageId)
        local forcedDisabled = LocationChrome.IsBottomNavigationDisabled(state, pageId)
        local tutorialStep = MainPageTutorial.IsActive(state)
            and MainPageTutorial.CurrentStep(state) or nil
        local tutorialHighlighted = (tutorialStep == 5 and pageId == "MONTH")
            or (tutorialStep == 6 and pageId == "LOCATIONS")
            or (tutorialStep == 7 and pageId == "PROFILE")
        local pageChildren = {
            Label(page.label, {
                fontSize = 13,
                fontColor = active and Theme.textOnDark or Theme.muted,
            }),
        }
        if pageId == "LOCATIONS" and hasPendingLocation and not forcedCareerPage then
            table.insert(pageChildren, UI.Panel {
                position = "absolute",
                right = 7,
                top = 4,
                width = 20,
                height = 20,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = Theme.accentSoft,
                borderWidth = 1,
                borderColor = Theme.accentDark,
                borderRadius = 2,
                pointerEvents = "none",
                children = { PixelIcon.Build(PixelIcon.Paths.warning, 16) },
            })
        end
        table.insert(children, UI.Button {
            id = pageId == "MONTH" and "tutorial-nav-month"
                or (pageId == "LOCATIONS" and "tutorial-nav-locations"
                or "tutorial-nav-profile"),
            flexGrow = 1,
            height = 48,
            paddingHorizontal = 0,
            paddingVertical = 0,
            justifyContent = "center",
            alignItems = "center",
            borderLeftWidth = tutorialHighlighted and 3 or 0,
            borderRightWidth = tutorialHighlighted and 3 or 0,
            borderBottomWidth = tutorialHighlighted and 3 or 0,
            borderTopWidth = tutorialHighlighted and 3 or (active and 2 or 1),
            borderLeftColor = tutorialHighlighted and Theme.accent or Theme.line,
            borderRightColor = tutorialHighlighted and Theme.accent or Theme.line,
            borderBottomColor = tutorialHighlighted and Theme.accent or Theme.line,
            borderTopColor = tutorialHighlighted and Theme.accent
                or (active and Theme.accent or Theme.line),
            borderRadius = 0,
            backgroundColor = active and Theme.header or Theme.background,
            hoverBackgroundColor = active and Theme.headerSecondary or Theme.surfaceRaised,
            pressedBackgroundColor = active and Theme.headerSecondary or Theme.surfaceMuted,
            disabled = forcedDisabled,
            opacity = forcedDisabled and 0.42 or 1,
            children = pageChildren,
            onClick = forcedDisabled and nil or function() callbacks.onNavigate(pageId) end,
        })
    end
    return UI.Panel {
        width = "100%",
        height = 62,
        paddingHorizontal = 6,
        paddingVertical = 6,
        flexDirection = "row",
        backgroundColor = Theme.background,
        borderTopWidth = 1,
        borderTopColor = Theme.lineStrong,
        borderRadius = 0,
        children = children,
    }
end

return LocationChrome
