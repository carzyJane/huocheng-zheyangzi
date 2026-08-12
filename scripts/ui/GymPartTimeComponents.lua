local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")
local MoneyDisplay = require("ui.MoneyDisplay")
local NpcData = require("data.NpcData")

local Components = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 10
    props.whiteSpace = props.whiteSpace or "normal"
    props.wordBreak = props.wordBreak or "break-word"
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end
Components.Label = Label

function Components.FormatTime(seconds)
    seconds = math.max(0, math.ceil(tonumber(seconds) or 0))
    return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function EventIcon(event, size)
    local path = PixelIcon.Paths[event.icon] or PixelIcon.Paths.gymDumbbell
    return PixelIcon.Build(path, size or 34)
end
Components.EventIcon = EventIcon

function Components.DecorativeSticker(sticker, height)
    if not sticker or not sticker.asset then return nil end
    return UI.Panel {
        width = "100%", height = height or 104, flexShrink = 0,
        pointerEvents = "none",
        backgroundImage = sticker.asset,
        backgroundFit = "contain",
    }
end

function Components.FloorHeading(shift, sticker)
    local pendingCount = 0
    for _, event in ipairs(shift.events or {}) do
        if event.state == "pending" then pendingCount = pendingCount + 1 end
    end
    return UI.Panel {
        width = "100%", minHeight = 96,
        flexDirection = "row", alignItems = "center",
        children = {
            UI.Panel {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = 96,
                justifyContent = "center", alignItems = "center",
                children = {
                    UI.Panel { height = 58, paddingHorizontal = 10,
                        flexDirection = "row", justifyContent = "center", alignItems = "center",
                        backgroundColor = Theme.header,
                        borderWidth = 2, borderColor = Theme.lineStrong,
                        children = {
                            Label("现在有", { fontSize = 13, fontWeight = "bold",
                                fontColor = Theme.textOnDark, flexShrink = 0,
                                whiteSpace = "nowrap", wordBreak = "normal" }),
                            Label(tostring(pendingCount), { width = 34, flexShrink = 0,
                                textAlign = "center", fontSize = 22, fontWeight = "bold",
                                fontColor = Theme.accent,
                                whiteSpace = "nowrap", wordBreak = "normal" }),
                            Label("件事", { fontSize = 13, fontWeight = "bold",
                                fontColor = Theme.textOnDark, flexShrink = 0,
                                whiteSpace = "nowrap", wordBreak = "normal" }),
                        } },
                },
            },
            UI.Panel { flexGrow = 1, flexBasis = 0, minWidth = 0, height = 96,
                justifyContent = "center", alignItems = "center", children = {
                    sticker and sticker.asset and UI.Panel {
                        width = 150, height = 92, flexShrink = 0,
                        pointerEvents = "none",
                        backgroundImage = sticker.asset,
                        backgroundFit = "contain",
                    } or nil,
                } },
        },
    }
end

function Components.StatusBar(shift, dynamicRefs)
    dynamicRefs = dynamicRefs or {}
    local income = shift.completed and (shift.pendingReward or shift.currentIncome or 0)
        or (shift.currentIncome or shift.baseReward or 0)
    local timeLabel = Label(Components.FormatTime(shift.remainingTime), {
        width = 72, flexShrink = 0,
        fontSize = 17, fontWeight = "bold", whiteSpace = "nowrap",
        wordBreak = "normal",
    })
    local incomeView = MoneyDisplay.Amount(income, {
        fontSize = 17, showIcon = false, fontColor = Theme.accentDark,
    })
    dynamicRefs.timeLabel = timeLabel
    dynamicRefs.incomeView = incomeView
    return UI.Panel {
        width = "100%", height = 64,
        paddingHorizontal = 12, paddingVertical = 7,
        flexDirection = "row", alignItems = "center",
        backgroundColor = Theme.surfaceRaised,
        borderWidth = 1, borderColor = Theme.line,
        children = {
            UI.Panel {
                flexGrow = 1, flexBasis = 0, minWidth = 0,
                flexDirection = "row", alignItems = "center", gap = 9,
                children = {
                    PixelIcon.Build(PixelIcon.Paths.clock, 25),
                    UI.Panel { width = 86, flexShrink = 0, gap = 1, children = {
                        Label("剩余时间", { fontSize = 8, fontColor = Theme.muted,
                            whiteSpace = "nowrap", wordBreak = "normal", flexShrink = 0 }),
                        timeLabel,
                    } },
                },
            },
            UI.Divider { orientation = "vertical", thickness = 1, color = Theme.line, spacing = 8 },
            UI.Panel {
                flexGrow = 1, flexBasis = 0, minWidth = 0,
                flexDirection = "row", alignItems = "center", gap = 9,
                children = {
                    PixelIcon.Build(PixelIcon.Paths.gymMoney, 25),
                    UI.Panel { width = 74, flexShrink = 0, gap = 1, children = {
                        Label("本班收入", { fontSize = 8, fontColor = Theme.muted,
                            whiteSpace = "nowrap", wordBreak = "normal", flexShrink = 0 }),
                        incomeView,
                    } },
                },
            },
        },
    }
end

local function PriorityInfo(priority)
    if priority == 3 then return "紧急", Theme.danger, { 244, 220, 203, 255 } end
    if priority == 2 then return "注意", Theme.accentDark, Theme.accentSoft end
    return "普通", Theme.muted, Theme.backgroundSecondary
end
Components.PriorityInfo = PriorityInfo

local function PendingEvents(shift)
    local result = {}
    for _, event in ipairs(shift.events or {}) do
        if event.state == "pending" then table.insert(result, event) end
    end
    table.sort(result, function(a, b)
        if (a.priority or 1) == (b.priority or 1) then
            return (a.waited or 0) > (b.waited or 0)
        end
        return (a.priority or 1) > (b.priority or 1)
    end)
    return result
end

function Components.EventQueue(shift, onOpen)
    local pending = PendingEvents(shift)
    local children = {}
    if #pending == 0 then
        table.insert(children, UI.Panel {
            width = "100%", minHeight = 116,
            justifyContent = "center", alignItems = "center", gap = 7,
            children = {
                PixelIcon.Build(PixelIcon.Paths.gymRecovery, 38),
                Label("现场暂时安静。", { fontSize = 12, fontWeight = "bold" }),
                Label("新的情况随时会出现……", { fontSize = 9, fontColor = Theme.muted }),
            },
        })
    end
    for _, event in ipairs(pending) do
        local priorityText, priorityColor, priorityBg = PriorityInfo(event.priority)
        table.insert(children, UI.Button {
            width = "100%", height = 76,
            paddingHorizontal = 10, paddingVertical = 8,
            backgroundColor = Theme.surface,
            hoverBackgroundColor = Theme.surfaceRaised,
            pressedBackgroundColor = Theme.backgroundSecondary,
            borderWidth = 2,
            borderColor = event.priority == 3 and Theme.accentDark or Theme.lineStrong,
            onClick = function() onOpen(event.id) end,
            children = {
                UI.Panel { width = "100%", height = "100%",
                    flexDirection = "row", alignItems = "center", gap = 10,
                    children = {
                        UI.Panel { width = 48, height = 48, flexShrink = 0,
                            justifyContent = "center", alignItems = "center",
                            backgroundColor = Theme.backgroundSecondary,
                            children = { EventIcon(event, 36) } },
                        UI.Panel { flexGrow = 1, minWidth = 0, gap = 3, children = {
                            UI.Panel { width = "100%", height = 21,
                                flexDirection = "row", alignItems = "center", gap = 6,
                                children = {
                                    Label(event.title, { flexGrow = 1, minWidth = 0,
                                        fontSize = 11, fontWeight = "bold", maxLines = 1,
                                        whiteSpace = "nowrap", wordBreak = "normal" }),
                                    Label(priorityText, { width = 36, flexShrink = 0,
                                        paddingHorizontal = 4, paddingVertical = 2,
                                        textAlign = "center", fontSize = 7,
                                        whiteSpace = "nowrap", wordBreak = "normal",
                                        fontColor = priorityColor, backgroundColor = priorityBg }),
                                } },
                            Label(event.summary or "需要处理。", {
                                width = "100%", fontSize = 8, fontColor = Theme.muted,
                                maxLines = 1, whiteSpace = "nowrap", wordBreak = "normal" }),
                            Label(event.areaLabel or event.area or "健身房", {
                                width = "100%", fontSize = 8, fontColor = Theme.accentDark,
                                maxLines = 1, whiteSpace = "nowrap", wordBreak = "normal" }),
                        } },
                        UI.Panel { width = 22, height = 48, flexShrink = 0,
                            justifyContent = "center", alignItems = "center",
                            children = { PixelIcon.Chevron("right", 14) } },
                    } },
            },
        })
    end
    table.insert(children, Label("新的情况随时会出现……", {
        width = "100%", paddingTop = 5, textAlign = "center",
        fontSize = 8, fontColor = Theme.muted,
        whiteSpace = "nowrap", wordBreak = "normal" }))
    return UI.Panel { width = "100%", gap = 7, children = children }
end

function Components.EventHeader(event)
    local priority, color, background = PriorityInfo(event.priority)
    return UI.Panel { width = "100%", minHeight = 70,
        paddingHorizontal = 6, paddingVertical = 5,
        flexDirection = "row", alignItems = "center", gap = 10,
        borderBottomWidth = 1, borderBottomColor = Theme.line,
        children = {
            UI.Panel { width = 54, height = 54, flexShrink = 0,
                justifyContent = "center", alignItems = "center",
                backgroundColor = Theme.backgroundSecondary,
                children = { EventIcon(event, 42) } },
            UI.Panel { flexGrow = 1, minWidth = 0, gap = 4, children = {
                UI.Panel { width = "100%", flexDirection = "row",
                    alignItems = "center", gap = 6, children = {
                        Label(event.title, { flexGrow = 1, minWidth = 0,
                            fontSize = 13, fontWeight = "bold", maxLines = 1,
                            whiteSpace = "nowrap", wordBreak = "normal" }),
                        Label(priority, { width = 36, flexShrink = 0,
                            paddingHorizontal = 4, paddingVertical = 2,
                            textAlign = "center", fontSize = 7,
                            whiteSpace = "nowrap", wordBreak = "normal",
                            fontColor = color, backgroundColor = background }),
                    } },
                Label(event.prompt or event.sceneHint or "把眼前的事情处理好。", {
                    width = "100%", fontSize = 9, fontColor = Theme.muted,
                    maxLines = 2 }),
            } },
        } }
end

function Components.NpcSticker(sticker)
    if not sticker then return nil end
    local npc = NpcData.Get(sticker.npcId)
    if not npc then return nil end
    local imagePath = sticker.asset or (sticker.npcId == "zhou_xu"
        and (npc.profilePortrait or npc.portrait)
        or (npc.fullBodyPortrait or npc.profilePortrait or npc.portrait))
    return UI.Panel {
        position = "absolute", right = 8, bottom = 8,
        width = 178, minHeight = 102, zIndex = 80,
        pointerEvents = "none", flexDirection = "row", alignItems = "flex-end", gap = 5,
        children = {
            UI.Panel { flexGrow = 1, minWidth = 0, marginBottom = 18,
                paddingHorizontal = 7, paddingVertical = 6,
                backgroundColor = Theme.surface, borderWidth = 1, borderColor = Theme.lineStrong,
                children = { Label(sticker.text or "加油。", {
                    width = "100%", fontSize = 8, maxLines = 3 }) } },
            UI.Panel { width = 72, height = 94, flexShrink = 0,
                backgroundImage = imagePath, backgroundFit = "contain" },
        },
    }
end

function Components.NpcPortrait(sticker, width, height)
    if not sticker then return nil end
    local npc = NpcData.Get(sticker.npcId)
    if not npc then return nil end
    local imagePath = sticker.asset or (sticker.npcId == "zhou_xu"
        and (npc.profilePortrait or npc.portrait)
        or (npc.fullBodyPortrait or npc.profilePortrait or npc.portrait))
    if not imagePath then return nil end
    return UI.Panel {
        width = width or 112, height = height or 106, flexShrink = 0,
        pointerEvents = "none", backgroundImage = imagePath, backgroundFit = "contain",
    }
end

function Components.ExitButton(onClick)
    return UI.Panel {
        width = "100%", paddingTop = 8, gap = 7,
        children = {
            UI.Divider { orientation = "horizontal", variant = "dashed",
                thickness = 1, color = Theme.surfaceMuted },
            UI.Button { text = "中途退出", width = "100%", height = 42,
                borderWidth = 0, backgroundColor = { 0, 0, 0, 0 },
                hoverBackgroundColor = Theme.backgroundSecondary, textColor = Theme.muted,
                fontSize = 13, fontWeight = "bold", onClick = onClick },
        },
    }
end

return Components
