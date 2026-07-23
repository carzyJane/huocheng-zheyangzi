local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local EconomyPanel = require("ui.EconomyPanel")
local EconomySystem = require("simulation.EconomySystem")
local LocationPageComponents = require("ui.LocationPageComponents")

local HealthLocationsPage = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function ChangeText(change)
    if change.text then return string.format("%s　%s", change.label, change.text) end
    local delta = change.delta or 0
    return string.format("%s　%s%s", change.label, delta > 0 and "+" or "", tostring(delta))
end

function HealthLocationsPage.Build(state, callbacks)
    local ledger = state.currentLedger or {}
    local locations = ledger.healthLocations or {}
    local modal = nil
    local modalContent = UI.Panel { width = "100%", gap = 10 }

    local function ShowResult(location, result)
        modalContent:ClearChildren()
        modalContent:AddChild(Label("处理结果", { fontSize = 10, fontColor = Theme.info }))
        for _, line in ipairs(result.text or {}) do
            modalContent:AddChild(Label(line, { fontSize = 13, whiteSpace = "normal" }))
        end
        if #(result.changes or {}) > 0 then
            local changes = UI.Panel {
                width = "100%", padding = 10, gap = 5,
                backgroundColor = Theme.surfaceRaised,
                borderLeftWidth = 3, borderLeftColor = Theme.accentDark,
            }
            for _, change in ipairs(result.changes) do
                changes:AddChild(Label(ChangeText(change), { fontSize = 11 }))
            end
            modalContent:AddChild(changes)
        end
        modal:SetTitle(location.name .. " / 已处理")
    end

    local function OpenLocation(location)
        if ledger.healthLocationHandledId or location.locked or location.handled then return end
        modal:SetTitle(location.name)
        modalContent:ClearChildren()
        modalContent:AddChild(Label(location.event.title, { fontSize = 16 }))
        modalContent:AddChild(Label(location.event.body, {
            fontSize = 12, fontColor = Theme.muted, whiteSpace = "normal",
        }))
        for _, choice in ipairs(location.event.choices or {}) do
            local affordable = not choice.cost or EconomySystem.CanAfford(state, choice.cost)
            local choiceTitle = "□  " .. choice.text
            if choice.cost then choiceTitle = choiceTitle .. "　" .. tostring(choice.cost) end
            modalContent:AddChild(UI.Panel {
                width = "100%", minHeight = 52, padding = 10, gap = 4,
                borderWidth = 1, borderColor = Theme.lineStrong,
                backgroundColor = affordable and Theme.surface or Theme.surfaceMuted,
                opacity = affordable and 1 or 0.62,
                onClick = affordable and function()
                    local result = callbacks.onResolveHealthLocation(location.id, choice.id)
                    if result then ShowResult(location, result) end
                end or nil,
                children = {
                    Label(choiceTitle, { fontSize = 13 }),
                    Label("可能方向：" .. choice.direction, { fontSize = 9, fontColor = Theme.muted }),
                    not affordable and Label("余额不足。身体维护暂不支持赊账。", {
                        fontSize = 9, fontColor = Theme.accentDark,
                    }) or nil,
                },
            })
        end
        modal:Open()
    end

    modal = UI.Modal {
        title = "健康现场", size = "md", isOpen = false,
        closeOnOverlay = false, closeOnEscape = true, showCloseButton = true,
        borderRadius = 0, contentPadding = { 18, 20, 16, 20 }, contentGap = 10,
        onClose = function() callbacks.onRefresh() end,
        children = { modalContent },
    }
    modal:SetFooter(UI.Panel {
        width = "100%", alignItems = "flex-end",
        children = {
            UI.Button {
                text = "关闭", width = 88, height = 34, fontSize = 10,
                backgroundColor = Theme.surface, textColor = Theme.text,
                borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
                onClick = function()
                    modal:Close()
                end,
            },
        },
    })

    local monthClosed = ledger.settlement ~= nil or ledger.healthLocationsAutoSettled == true

    local function InteractionState(location)
        local handled = location.handled == true
        local locked = (ledger.healthLocationHandledId and not handled) or (monthClosed and not handled)
        local actionText = handled and "本月已处理" or (locked and "本月未处理" or "进入处理  →")
        return handled, locked, actionText
    end

    local economyPanel, economyOverlay = EconomyPanel.Build(state, callbacks)
    local coreCards = {}
    local serviceCards = {}
    local coreIndex = 0
    for _, location in ipairs(locations) do
        local cardLocation = location
        local handled, locked, actionText = InteractionState(cardLocation)
        if cardLocation.id == "LOAD" or cardLocation.id == "ACTIVITY" or cardLocation.id == "RECOVERY" then
            coreIndex = coreIndex + 1
            table.insert(coreCards, LocationPageComponents.BuildHealthSceneCard {
                location = cardLocation,
                index = coreIndex,
                handled = handled,
                locked = locked,
                actionText = actionText,
                onOpen = function() OpenLocation(cardLocation) end,
            })
        else
            table.insert(serviceCards, LocationPageComponents.BuildServiceEntryCard {
                location = cardLocation,
                handled = handled,
                locked = locked,
                actionText = actionText,
                onOpen = function() OpenLocation(cardLocation) end,
            })
        end
    end
    local sectionChildren = {
        LocationPageComponents.BuildMonthlyHeader(
            (ledger.healthLocationHandledId or monthClosed) and 0 or 1
        ),
    }
    for _, card in ipairs(coreCards) do table.insert(sectionChildren, card) end
    table.insert(sectionChildren, LocationPageComponents.BuildPermanentServices(serviceCards))
    table.insert(sectionChildren, economyPanel)
    table.insert(sectionChildren, Label("本页面根据身份、身体状态与本月事件自动生成。", {
        fontSize = 8, fontColor = Theme.disabled, textAlign = "right", marginTop = 4,
    }))
    if ledger.healthLocationsEasterEgg then
        table.insert(sectionChildren, Label("部分事实未经本人批准。", {
            fontSize = 9, fontColor = Theme.disabled, textAlign = "right",
        }))
    end

    local section = UI.Panel {
        width = "100%", gap = 11,
        paddingHorizontal = 7,
        paddingTop = 7,
        paddingBottom = 10,
        backgroundColor = Theme.background,
        children = sectionChildren,
    }
    return { section }, UI.Panel {
        position = "absolute",
        left = 0, right = 0, top = 0, bottom = 0,
        pointerEvents = "box-none",
        children = { modal, economyOverlay },
    }
end

return HealthLocationsPage
