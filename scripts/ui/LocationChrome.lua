local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local GameMeta = require("data.GameMeta")
local EconomySystem = require("simulation.EconomySystem")
local PixelIcon = require("ui.PixelIcon")
local MoneyDisplay = require("ui.MoneyDisplay")
local GameState = require("core.GameState")

local LocationChrome = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function LocationChrome.LocationTopBar(state, callbacks)
    return UI.Panel {
        width = "100%",
        flexShrink = 0,
        backgroundColor = Theme.surface,
        borderBottomWidth = 1,
        borderBottomColor = Theme.lineStrong,
        borderRadius = 0,
        children = {
            UI.Panel {
                width = "100%",
                height = 32,
                flexDirection = "row",
                alignItems = "center",
                paddingHorizontal = 11,
                children = {
                    Label(GameMeta.Name, {
                        flexGrow = 1, minWidth = 0, maxLines = 1,
                        fontSize = 11, fontColor = Theme.text,
                    }),
                    MoneyDisplay.Amount(EconomySystem.Balance(state), {
                        fontSize = 10, iconSize = 14,
                        fontColor = Theme.accentDark,
                    }),
                    UI.Panel {
                        height = 28,
                        paddingLeft = 10,
                        justifyContent = "center",
                        onClick = callbacks and callbacks.onOpenTestConsole or nil,
                        children = {
                            Label("测试", { fontSize = 10, fontColor = Theme.muted }),
                        },
                    },
                },
            },
            UI.Panel {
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
                    LocationChrome.StatusCell(PixelIcon.Paths.age, "年龄",
                        string.format("%d岁", GameState.GetCurrentAge(state)), false, Theme.lineStrong),
                    LocationChrome.StatusCell(PixelIcon.Paths.clock, "生存",
                        GameState.GetSurvivalText(state), true),
                    LocationChrome.StatusCell(PixelIcon.Paths.calendar, "月份",
                        string.format("第%d年 %02d月", state.time.year, state.time.month), true),
                },
            },
        },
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
    local ledger = state.currentLedger
    local hasPendingLocation = ledger
        and ledger.settlement == nil
        and ledger.healthLocationHandledId == nil
        and ledger.healthLocationsAutoSettled ~= true
        and #(ledger.healthLocations or {}) > 0
    for _, page in ipairs(pages) do
        local pageId = page.id
        local active = state.currentPage == pageId
        local pageChildren = {
            Label(page.label, {
                fontSize = 13,
                fontColor = active and Theme.textOnDark or Theme.muted,
            }),
        }
        if pageId == "LOCATIONS" and hasPendingLocation then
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
            flexGrow = 1,
            height = 48,
            paddingHorizontal = 0,
            paddingVertical = 0,
            justifyContent = "center",
            alignItems = "center",
            borderWidth = 0,
            borderTopWidth = active and 2 or 1,
            borderTopColor = active and Theme.accent or Theme.line,
            borderRadius = 0,
            backgroundColor = active and Theme.header or Theme.background,
            hoverBackgroundColor = active and Theme.headerSecondary or Theme.surfaceRaised,
            pressedBackgroundColor = active and Theme.headerSecondary or Theme.surfaceMuted,
            children = pageChildren,
            onClick = function() callbacks.onNavigate(pageId) end,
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
