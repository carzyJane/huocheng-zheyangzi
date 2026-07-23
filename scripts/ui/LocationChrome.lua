local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local GameMeta = require("data.GameMeta")
local EconomySystem = require("simulation.EconomySystem")
local PixelIcon = require("ui.PixelIcon")
local MoneyDisplay = require("ui.MoneyDisplay")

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
        height = 32,
        flexDirection = "row",
        alignItems = "center",
        paddingHorizontal = 11,
        backgroundColor = Theme.surface,
        borderBottomWidth = 1,
        borderBottomColor = Theme.lineStrong,
        borderRadius = 0,
        children = {
            Label(GameMeta.Name, {
                flexGrow = 1, minWidth = 0, maxLines = 1,
                fontSize = 11, fontColor = Theme.text,
            }),
            MoneyDisplay.Amount(EconomySystem.Balance(state), {
                fontSize = 10, iconSize = 14,
                fontColor = Theme.accentDark,
            }),
            Label("　", { fontSize = 8 }),
            Label(string.format("%02d月", state.time.month), { fontSize = 11, fontColor = Theme.text }),
            UI.Panel {
                height = 28,
                paddingLeft = 8,
                justifyContent = "center",
                onClick = callbacks and callbacks.onOpenTestConsole or nil,
                children = {
                    Label("测试", { fontSize = 10, fontColor = Theme.muted }),
                },
            },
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
