local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")
local Components = require("ui.GymPartTimeComponents")
local NpcData = require("data.NpcData")

local Games = {}
local Label = Components.Label

local DUMBBELL_IMAGES = {
    ["7.5"] = "image/ui/gym-part-time/dumbbells/dumbbell-7_5kg.png",
    ["10"] = "image/ui/gym-part-time/dumbbells/dumbbell-10kg.png",
    ["12.5"] = "image/ui/gym-part-time/dumbbells/dumbbell-12_5kg.png",
    ["15"] = "image/ui/gym-part-time/dumbbells/dumbbell-15kg.png",
    ["20"] = "image/ui/gym-part-time/dumbbells/dumbbell-20kg.png",
}

local function MatchItemVisual(event, item)
    if event.equipmentKind == "哑铃" then
        local weight = tostring(item.label or ""):match("^([%d%.]+)kg")
        local imagePath = weight and DUMBBELL_IMAGES[weight] or nil
        if imagePath then
            return UI.Panel {
                width = 82, height = 56, flexShrink = 0,
                pointerEvents = "none",
                backgroundImage = imagePath,
                backgroundFit = "contain",
            }
        end
    end
    return UI.Panel {
        width = 42, height = 42, flexShrink = 0,
        justifyContent = "center", alignItems = "center",
        children = { PixelIcon.Build(PixelIcon.Paths.gymDumbbell, 34) },
    }
end

local function ItemGrid(items, onChoose)
    local children = {}
    for _, item in ipairs(items or {}) do
        local itemId = item.id
        table.insert(children, UI.Button {
            width = "47%", flexGrow = 1, height = 86,
            paddingHorizontal = 6, paddingVertical = 7,
            backgroundColor = Theme.surface,
            hoverBackgroundColor = Theme.surfaceRaised,
            pressedBackgroundColor = Theme.accentSoft,
            borderWidth = 1, borderColor = Theme.line,
            onClick = function() onChoose(itemId) end,
            children = {
                UI.Panel { width = "100%", alignItems = "center", gap = 5, children = {
                    UI.Panel { width = 48, height = 48, flexShrink = 0,
                        justifyContent = "center", alignItems = "center",
                        children = { PixelIcon.Build(
                            PixelIcon.Paths[item.icon] or PixelIcon.Paths.gymRecovery, 44
                        ) } },
                    Label(item.text, { width = "100%", fontSize = 10,
                        fontWeight = "bold", textAlign = "center", maxLines = 1,
                        whiteSpace = "nowrap", wordBreak = "normal", flexShrink = 0 }),
                } },
            },
        })
    end
    return UI.Panel { width = "100%", flexDirection = "row", flexWrap = "wrap",
        gap = 7, children = children }
end

local function BuildSelectItem(event, submit)
    return UI.Panel { width = "100%", gap = 8, children = {
        Label("点选要递给对方的物品", {
            width = "100%", textAlign = "center", fontSize = 9, fontColor = Theme.muted }),
        ItemGrid(event.items, function(id) submit({ id = id }) end),
    } }
end

local function BuildFindObject(event, submit)
    local items = {}
    for _, target in ipairs(event.targets or {}) do
        table.insert(items, {
            id = target.id, text = target.text,
            icon = target.abnormal and event.icon or "gymLocation",
        })
    end
    return UI.Panel { width = "100%", gap = 8, children = {
        Label("点出需要处理的东西", {
            width = "100%", textAlign = "center", fontSize = 9, fontColor = Theme.muted }),
        ItemGrid(items, function(id) submit({ id = id }) end),
    } }
end

local function BuildMatch(event, submit, uiState, rerender)
    local itemChildren = {}
    for _, item in ipairs(event.matchItems or {}) do
        local itemId = item.id
        table.insert(itemChildren, UI.Button {
            width = "47%", flexGrow = 1, minHeight = 82, disabled = item.matched,
            paddingHorizontal = 6, paddingVertical = 6,
            backgroundColor = uiState.selectedMatchItemId == item.id
                and Theme.accentSoft or Theme.surface,
            borderWidth = uiState.selectedMatchItemId == item.id and 2 or 1,
            borderColor = uiState.selectedMatchItemId == item.id and Theme.accentDark or Theme.line,
            onClick = function()
                uiState.selectedMatchItemId = itemId
                rerender()
            end,
            children = { UI.Panel { width = "100%", height = "100%",
                alignItems = "center", justifyContent = "center", gap = 3, children = {
                    MatchItemVisual(event, item),
                    Label(item.matched and ("✓ " .. item.label) or item.label, {
                        width = "100%", fontSize = 9, fontWeight = "bold",
                        textAlign = "center", maxLines = 1,
                        whiteSpace = "nowrap", wordBreak = "normal" }),
                } } },
        })
    end
    local slotChildren = {}
    for _, weight in ipairs(event.rackSlots or {}) do
        local slotId = "slot_" .. tostring(weight):gsub("%.", "_")
        table.insert(slotChildren, UI.Button {
            text = tostring(weight) .. "kg", minWidth = 53, flexGrow = 1, height = 38,
            disabled = not uiState.selectedMatchItemId,
            backgroundColor = Theme.backgroundSecondary,
            borderWidth = 1, borderColor = Theme.lineStrong,
            onClick = function()
                local selected = uiState.selectedMatchItemId
                if not selected then return end
                uiState.selectedMatchItemId = nil
                submit({ itemId = selected, slotId = slotId })
            end,
        })
    end
    return UI.Panel { width = "100%", gap = 8, children = {
        Label("先拿起器械，再点对应重量的架位", {
            width = "100%", textAlign = "center", fontSize = 9, fontColor = Theme.muted }),
        UI.Panel { width = "100%", flexDirection = "row", flexWrap = "wrap",
            gap = 6, children = itemChildren },
        Label(uiState.selectedMatchItemId and "放到对应位置" or "选择地上的器械", {
            width = "100%", textAlign = "center", fontSize = 8, fontColor = Theme.accentDark }),
        UI.Panel { width = "100%", flexDirection = "row", flexWrap = "wrap",
            gap = 5, children = slotChildren },
    } }
end

local function BuildHold(event, submit)
    local progress = math.max(0, math.min(1, tonumber(event.holdProgress) or 0))
    local holding = false
    local completed = false
    local fill = UI.Panel { height = "100%", width = tostring(math.floor(progress * 100)) .. "%",
        backgroundColor = Theme.accentDark, pointerEvents = "none" }
    local progressLabel = Label(string.format("%d%%", math.floor(progress * 100)), {
        width = "100%", textAlign = "center", fontSize = 9, fontWeight = "bold" })
    local button = UI.Button {
        width = "100%", height = 62,
        backgroundColor = Theme.header, hoverBackgroundColor = Theme.headerSecondary,
        pressedBackgroundColor = Theme.accentDark,
        borderWidth = 2, borderColor = Theme.accent,
        onPointerDown = function(eventData)
            holding = true
            if eventData and eventData.PreventDefault then eventData:PreventDefault() end
        end,
        onPointerUp = function() holding = false end,
        onPointerCancel = function() holding = false end,
        onPointerLeave = function() holding = false end,
        onClick = function()
            if completed then return end
            progress = math.min(1, progress + 0.24)
            event.holdProgress = progress
            fill:SetStyle({ width = tostring(math.floor(progress * 100)) .. "%" })
            progressLabel:SetText(string.format("%d%%", math.floor(progress * 100)))
            if progress >= 1 then completed = true; submit({ progress = 1 }) end
        end,
        children = { Label("按住补充纸杯", {
            width = "100%", fontSize = 12, fontWeight = "bold",
            fontColor = Theme.textOnDark, textAlign = "center", pointerEvents = "none" }) },
    }
    local originalUpdate = button.Update
    button.Update = function(self, dt)
        if originalUpdate then originalUpdate(self, dt) end
        if not holding or completed then return end
        progress = math.min(1, progress + (tonumber(dt) or 0) / (event.holdDuration or 1.1))
        event.holdProgress = progress
        fill:SetStyle({ width = tostring(math.floor(progress * 100)) .. "%" })
        progressLabel:SetText(string.format("%d%%", math.floor(progress * 100)))
        if progress >= 1 then
            completed = true
            holding = false
            submit({ progress = 1 })
        end
    end
    return UI.Panel { width = "100%", gap = 10, alignItems = "center", children = {
        PixelIcon.Build(PixelIcon.Paths.gymVending, 76),
        button,
        UI.Panel { width = "88%", height = 15, overflow = "hidden",
            backgroundColor = Theme.backgroundSecondary, borderWidth = 1,
            borderColor = Theme.lineStrong, children = { fill } },
        progressLabel,
        Label("也可以连续点击补满", { fontSize = 8, fontColor = Theme.muted }),
    } }
end

local function BuildClean(event, submit)
    local required = math.max(1, event.requiredStrokes or 5)
    local progress = math.max(0, math.min(required, event.cleanProgress or 0))
    local dragging, lastX, lastY, completed = false, nil, nil, false
    local stain = PixelIcon.Build(PixelIcon.Paths.gymFloorHazard, 84, {
        opacity = math.max(0.18, 1 - progress / required), pointerEvents = "none" })
    local progressLabel = Label(string.format("擦拭进度 %d / %d", progress, required), {
        width = "100%", textAlign = "center", fontSize = 9, fontWeight = "bold" })
    local function AddStroke()
        if completed then return end
        progress = math.min(required, progress + 1)
        event.cleanProgress = progress
        stain:SetStyle({ opacity = math.max(0.18, 1 - progress / required) })
        progressLabel:SetText(string.format("擦拭进度 %d / %d", progress, required))
        if progress >= required then completed = true; submit({ strokes = 0 }) end
    end
    local surface = UI.Panel {
        width = "100%", height = 190,
        justifyContent = "center", alignItems = "center", gap = 6,
        backgroundColor = Theme.backgroundSecondary,
        borderWidth = 2, borderColor = Theme.line, cursor = "pointer",
        onPointerDown = function(pointer)
            dragging = true; lastX = pointer.x; lastY = pointer.y
            AddStroke()
            if pointer.PreventDefault then pointer:PreventDefault() end
        end,
        onPointerMove = function(pointer)
            if not dragging or completed then return end
            local dx, dy = pointer.x - (lastX or pointer.x), pointer.y - (lastY or pointer.y)
            if dx * dx + dy * dy >= 144 then
                lastX, lastY = pointer.x, pointer.y
                AddStroke()
            end
        end,
        onPointerUp = function() dragging = false end,
        onPointerCancel = function() dragging = false end,
        children = {
            stain,
            Label("拖动抹布擦过水渍", { fontSize = 10, fontWeight = "bold", pointerEvents = "none" }),
            PixelIcon.Build(PixelIcon.Paths.gymTowel, 54),
        },
    }
    return UI.Panel { width = "100%", gap = 8, children = { surface, progressLabel,
        Label("地面有水容易滑倒，擦干就好。", {
            width = "100%", textAlign = "center", fontSize = 8, fontColor = Theme.muted }) } }
end

local function BuildTiming(event, submit, dynamicRefs)
    local window = event.timingWindow or { 0.4, 0.65 }
    local npc = event.npcId and NpcData.Get(event.npcId) or nil
    local portrait = npc and (npc.fullBodyPortrait or npc.profilePortrait or npc.portrait) or nil
    local timingIndicator = UI.Panel {
        position = "absolute", left = 0, translateX = 0,
        top = -5, width = 7, height = 38, backgroundColor = Theme.accent,
        pointerEvents = "none",
    }
    local timingTrack = UI.Panel { width = "92%", height = 30, position = "relative",
        backgroundColor = Theme.header, borderWidth = 2, borderColor = Theme.lineStrong,
        children = {
            UI.Panel { position = "absolute", left = tostring(window[1] * 100) .. "%",
                width = tostring((window[2] - window[1]) * 100) .. "%", height = "100%",
                backgroundColor = Theme.success, pointerEvents = "none" },
            timingIndicator,
        } }
    if dynamicRefs then
        dynamicRefs.timingIndicator = timingIndicator
        dynamicRefs.timingTrack = timingTrack
    end
    return UI.Panel { width = "100%", gap = 11, alignItems = "center", children = {
        portrait and UI.Panel { width = 82, height = 92,
            backgroundImage = portrait, backgroundFit = "contain" }
            or PixelIcon.Build(PixelIcon.Paths.gymTraining, 72),
        Label("在安全区点击", { fontSize = 12, fontWeight = "bold" }),
        timingTrack,
        UI.Panel { width = "92%", flexDirection = "row", children = {
            Label("太早", { flexGrow = 1, fontSize = 8, fontColor = Theme.muted }),
            Label("安全区", { flexGrow = 1, fontSize = 8,
                fontColor = Theme.success, textAlign = "center" }),
            Label("太晚", { flexGrow = 1, fontSize = 8,
                fontColor = Theme.muted, textAlign = "right" }),
        } },
        UI.Button { text = "现在保护", width = "100%", height = 46,
            fontSize = 12, fontWeight = "bold", backgroundColor = Theme.header,
            textColor = Theme.textOnDark, borderWidth = 2, borderColor = Theme.accent,
            onClick = function() submit({ action = "tap" }) end },
        Label("偏一点也会安全完成，只影响表现。", {
            fontSize = 8, fontColor = Theme.muted, textAlign = "center" }),
    } }
end

function Games.Build(event, callbacks, uiState)
    callbacks = callbacks or {}
    uiState = uiState or {}
    local submit = callbacks.submit or function() end
    if event.interactionType == "SELECT_ITEM" then return BuildSelectItem(event, submit) end
    if event.interactionType == "FIND_OBJECT" then return BuildFindObject(event, submit) end
    if event.interactionType == "MATCH" then
        return BuildMatch(event, submit, uiState, callbacks.rerender or function() end)
    end
    if event.interactionType == "HOLD" then return BuildHold(event, submit) end
    if event.interactionType == "DRAG_CLEAN" then return BuildClean(event, submit) end
    if event.interactionType == "TIMING" then
        return BuildTiming(event, submit, callbacks.dynamicRefs)
    end
    return Label("这件事暂时无法处理。", {
        width = "100%", textAlign = "center", fontColor = Theme.muted })
end

return Games
