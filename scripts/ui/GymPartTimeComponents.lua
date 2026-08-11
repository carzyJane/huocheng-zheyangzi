local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")
local MoneyDisplay = require("ui.MoneyDisplay")
local GymPartTimeData = require("data.GymPartTimeData")

local Components = {}

local function Label(text, props)
    props = props or {}; props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 10
    props.whiteSpace = props.whiteSpace or "normal"
    props.wordBreak = props.wordBreak or "break-word"
    return UI.Label(props)
end
Components.Label = Label

local function FormatTime(seconds)
    seconds = math.max(0, math.ceil(tonumber(seconds) or 0))
    return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
end
Components.FormatTime = FormatTime

function Components.StatusBar(shift, status)
    local label = shift.evaluation or "正在值班"
    local income = shift.completed and (shift.pendingReward or 0)
        or (shift.baseReward or 0) + (shift.npcBonusEarned or 0)
    local cells = {
        { icon = PixelIcon.Paths.clock, title = "剩余时间", value = FormatTime(shift.remainingTime) },
        { icon = PixelIcon.Paths.liveStatus, title = "本班收入", money = income },
        { icon = PixelIcon.Paths.clip, title = "工作表现", value = label },
    }
    local children = {}
    for index, cell in ipairs(cells) do
        if index > 1 then table.insert(children,
            UI.Divider { orientation = "vertical", thickness = 1, color = Theme.line, spacing = 0 }) end
        local value = cell.money and MoneyDisplay.Amount(cell.money, {
            fontSize = 12, iconSize = 13, fontColor = Theme.accentDark,
        }) or Label(cell.value, { fontSize = 11, fontWeight = "bold", whiteSpace = "nowrap" })
        table.insert(children, UI.Panel {
            flexGrow = 1, flexBasis = 0, minWidth = 0, minHeight = 52,
            alignItems = "center", justifyContent = "center", gap = 3,
            children = {
                UI.Panel { flexDirection = "row", alignItems = "center", gap = 4, children = {
                    PixelIcon.Build(cell.icon, 11),
                    Label(cell.title, { fontSize = 8, fontColor = Theme.muted, whiteSpace = "nowrap" }),
                } }, value,
            },
        })
    end
    return UI.Panel { width = "100%", flexDirection = "row",
        borderBottomWidth = 1, borderBottomColor = Theme.line, children = children }
end

local function PriorityInfo(priority)
    if priority == 3 then return "高", Theme.danger end
    if priority == 2 then return "中", Theme.accentDark end
    return "低", Theme.muted
end

function Components.AreaRows(shift, onOpen)
    local children = {}
    for _, area in ipairs(GymPartTimeData.Areas) do
        local pending = {}
        for _, event in ipairs(shift.events or {}) do
            if event.area == area.id and event.state == "pending" then table.insert(pending, event) end
        end
        table.sort(pending, function(a, b)
            if (a.priority or 1) == (b.priority or 1) then return (a.waited or 0) > (b.waited or 0) end
            return (a.priority or 1) > (b.priority or 1)
        end)
        local event = pending[1]
        local priorityText, priorityColor = nil, nil
        if event then priorityText, priorityColor = PriorityInfo(event.priority) end
        local icon = PixelIcon.Paths[area.icon] or PixelIcon.Paths.gym
        table.insert(children, UI.Button {
            width = "100%", minHeight = 48, paddingHorizontal = 9, paddingVertical = 6,
            borderWidth = 0, borderBottomWidth = 1, borderBottomColor = Theme.line,
            backgroundColor = event and Theme.surface or { 0, 0, 0, 0 },
            hoverBackgroundColor = event and Theme.surfaceRaised or Theme.backgroundSecondary,
            disabled = not event, onClick = event and function() onOpen(event.id) end or nil,
            children = {
                UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", gap = 9,
                    children = {
                        PixelIcon.Build(icon, 20, { imageTint = event and nil or Theme.disabled }),
                        UI.Panel { flexGrow = 1, minWidth = 0, gap = 2, children = {
                            Label(area.name, { fontSize = 11, fontWeight = "bold",
                                fontColor = event and Theme.text or Theme.muted }),
                            Label(event and event.summary or "✓ 正常", { fontSize = 8,
                                fontColor = event and Theme.accentDark or Theme.success, maxLines = 1 }),
                        } },
                        event and Label(priorityText .. "优先", { fontSize = 8,
                            fontWeight = "bold", fontColor = priorityColor }) or nil,
                        #pending > 1 and Label("+" .. tostring(#pending - 1), {
                            fontSize = 8, fontColor = Theme.accentDark }) or nil,
                        event and PixelIcon.Chevron("right", 13) or nil,
                    } },
            },
        })
    end
    return UI.Panel { width = "100%", children = children }
end

function Components.EventHeader(event)
    local priority, color = PriorityInfo(event.priority)
    return UI.Panel { width = "100%", gap = 6, children = {
        UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", gap = 7,
            children = {
                Label(event.title, { flexGrow = 1, minWidth = 0, fontSize = 15, fontWeight = "bold" }),
                Label(priority .. "优先", { fontSize = 8, fontWeight = "bold", fontColor = color }),
            } },
        event.npcId and Label(event.relationLine or "兼职时碰见了一位熟人。", {
            width = "100%", paddingLeft = 7, borderLeftWidth = 3, borderLeftColor = Theme.accent,
            fontSize = 9, fontColor = Theme.accentDark,
        }) or nil,
        Label(event.prompt or event.sceneHint or "把眼前的事情处理好。", {
            width = "100%", fontSize = 10, fontColor = Theme.muted,
        }),
    } }
end

function Components.ChoiceGrid(items, onChoose)
    local children = {}
    for _, item in ipairs(items or {}) do
        table.insert(children, UI.Button {
            text = item.text, width = "48%", flexGrow = 1, minHeight = 44,
            fontSize = 9, fontWeight = item.abnormal and "bold" or nil,
            backgroundColor = item.abnormal and Theme.accentSoft or Theme.surface,
            hoverBackgroundColor = Theme.surfaceRaised,
            borderWidth = item.abnormal and 2 or 1,
            borderColor = item.abnormal and Theme.accent or Theme.line,
            textColor = item.abnormal and Theme.accentDark or Theme.text,
            onClick = function() onChoose(item.id) end,
        })
    end
    return UI.Panel { width = "100%", flexDirection = "row", flexWrap = "wrap", gap = 7,
        children = children }
end

function Components.ExitButton(onClick)
    return UI.Button { text = "中途退出", width = "100%", minHeight = 30,
        borderWidth = 0, backgroundColor = { 0, 0, 0, 0 },
        hoverBackgroundColor = Theme.backgroundSecondary, textColor = Theme.muted,
        fontSize = 8, onClick = onClick }
end

return Components
