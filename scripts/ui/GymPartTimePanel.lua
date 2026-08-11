local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local MoneyDisplay = require("ui.MoneyDisplay")
local Components = require("ui.GymPartTimeComponents")
local NpcData = require("data.NpcData")

local GymPartTimePanel = {}
local Label = Components.Label

local function FindActiveEvent(shift)
    for _, event in ipairs(shift and shift.events or {}) do
        if event.id == shift.activeEventId and event.state == "active" then return event end
    end
    return nil
end

local function PendingCount(shift)
    local count = 0
    for _, event in ipairs(shift and shift.events or {}) do
        if event.state == "pending" then count = count + 1 end
    end
    return count
end

function GymPartTimePanel.Build(state, callbacks)
    callbacks = callbacks or {}
    local topContent = UI.Panel { width = "100%" }
    local content = UI.Panel { width = "100%", gap = 9 }
    local footer = UI.Panel { width = "100%" }
    local modal = nil
    local message = nil
    local exitConfirm = false
    local selectedMatchItemId = nil
    local feedback = nil
    local opened = false

    local function Status()
        return callbacks.getGymPartTimeStatus and callbacks.getGymPartTimeStatus()
            or { used = 0, remaining = 2, maximum = 2 }
    end

    local Render = nil

    local function StopTicking()
        opened = false
        if callbacks.onSetGymPartTimeTickListener then
            callbacks.onSetGymPartTimeTickListener(nil)
        end
    end

    local function LeaveNow()
        local shift = Status().currentShift
        if shift and shift.settled then
            if callbacks.onLeaveGymPartTimeSettlement then callbacks.onLeaveGymPartTimeSettlement() end
        elseif callbacks.onCancelGymPartTime then callbacks.onCancelGymPartTime() end
        StopTicking()
        modal:Close()
        if callbacks.onRefresh then callbacks.onRefresh() end
    end

    local function RequestExit()
        local shift = Status().currentShift
        if shift and not shift.settled then exitConfirm = true; Render() else LeaveNow() end
    end

    local function Activate(eventId)
        local _, failure = callbacks.onActivateGymPartTimeEvent(eventId)
        message = failure
        selectedMatchItemId = nil
        Render()
    end

    local function Submit(event, payload)
        local beforeState = event.state
        local shift, failure = callbacks.onSubmitGymPartTimeInteraction(event.id, payload)
        message = failure
        if shift and beforeState == "active" and event.state == "resolved" then
            feedback = event
            selectedMatchItemId = nil
        end
        Render()
    end

    local function RenderExitConfirmation()
        content:AddChild(UI.Panel { width = "100%", padding = 13, gap = 10,
            borderLeftWidth = 4, borderLeftColor = Theme.accentDark, children = {
                Label("确定结束本次兼职？", { fontSize = 14, fontWeight = "bold" }),
                Label("本次进度不会保留。不会获得本班工资，也不会计入本月兼职次数。", {
                    width = "100%", fontSize = 9, fontColor = Theme.muted }),
                UI.Panel { width = "100%", flexDirection = "row", gap = 8, children = {
                    UI.Button { text = "继续兼职", flexGrow = 1, height = 36,
                        backgroundColor = Theme.header, textColor = Theme.textOnDark,
                        borderWidth = 2, borderColor = Theme.accent,
                        onClick = function() exitConfirm = false; Render() end },
                    UI.Button { text = "退出", flexGrow = 1, height = 36,
                        backgroundColor = Theme.surfaceRaised, textColor = Theme.muted,
                        borderWidth = 1, borderColor = Theme.line, onClick = LeaveNow },
                } },
            } })
    end

    local function RenderFeedback()
        content:AddChild(UI.Panel { width = "100%", padding = 16, gap = 9, alignItems = "center",
            children = {
                Label("✓ 已处理", { fontSize = 16, fontWeight = "bold", fontColor = Theme.success }),
                Label(feedback.resolvedText or "这件事处理完了。", {
                    width = "100%", fontSize = 10, textAlign = "center" }),
                feedback.timingAccurate == false and Label("慢了一点，但没有造成事故。", {
                    fontSize = 9, fontColor = Theme.muted }) or nil,
            } })
        -- 操作按钮必须留在滚动区域之外。小屏设备上状态栏与反馈内容会占满
        -- ScrollView 的可见高度，按钮放在 content 尾部会被裁掉，造成无法继续。
        footer:AddChild(UI.Button { text = "返回健身房现场  →", width = "100%", height = 38,
            backgroundColor = Theme.header, textColor = Theme.textOnDark,
            borderWidth = 2, borderColor = Theme.accent,
            onClick = function() feedback = nil; message = nil; Render() end })
    end

    local function RenderMatch(event)
        content:AddChild(Label("地上的器械", { fontSize = 9, fontWeight = "bold", fontColor = Theme.muted }))
        local itemChildren = {}
        for _, item in ipairs(event.matchItems or {}) do
            table.insert(itemChildren, UI.Button {
                text = item.matched and ("✓ " .. item.label) or item.label,
                width = "47%", flexGrow = 1, minHeight = 38, disabled = item.matched,
                backgroundColor = selectedMatchItemId == item.id and Theme.accentSoft or Theme.surface,
                borderWidth = selectedMatchItemId == item.id and 2 or 1,
                borderColor = selectedMatchItemId == item.id and Theme.accentDark or Theme.line,
                textColor = item.matched and Theme.success or Theme.text,
                onClick = function() selectedMatchItemId = item.id; message = nil; Render() end,
            })
        end
        content:AddChild(UI.Panel { width = "100%", flexDirection = "row", flexWrap = "wrap",
            gap = 6, children = itemChildren })
        content:AddChild(Label(selectedMatchItemId and "选择对应架位" or "先选择一件器械", {
            fontSize = 9, fontWeight = "bold", fontColor = Theme.muted }))
        local slotChildren = {}
        for _, weight in ipairs(event.rackSlots or {}) do
            local slotId = "slot_" .. tostring(weight):gsub("%.", "_")
            table.insert(slotChildren, UI.Button { text = tostring(weight) .. "kg", minWidth = 55,
                flexGrow = 1, height = 34, disabled = not selectedMatchItemId,
                backgroundColor = Theme.backgroundSecondary, borderWidth = 1, borderColor = Theme.line,
                onClick = function()
                    if selectedMatchItemId then
                        local itemId = selectedMatchItemId
                        selectedMatchItemId = nil
                        Submit(event, { itemId = itemId, slotId = slotId })
                    end
                end })
        end
        content:AddChild(UI.Panel { width = "100%", flexDirection = "row", flexWrap = "wrap",
            gap = 5, children = slotChildren })
    end

    local function TimingText(position, window)
        local cells = {}
        local cursor = math.max(1, math.min(13, math.floor((position or 0) * 12) + 1))
        for index = 1, 13 do
            local ratio = (index - 1) / 12
            if index == cursor then cells[index] = "●"
            elseif ratio >= window[1] and ratio <= window[2] then cells[index] = "═"
            else cells[index] = "─" end
        end
        return table.concat(cells)
    end

    local function RenderActiveEvent(event)
        content:AddChild(Components.EventHeader(event))
        local npc = event.npcId and NpcData.Get(event.npcId) or nil
        if npc then
            content:AddChild(UI.Panel { width = "100%", minHeight = 54,
                flexDirection = "row", alignItems = "center", gap = 9, children = {
                    UI.Panel { width = 48, height = 48, flexShrink = 0,
                        backgroundImage = npc.portrait, backgroundFit = npc.portrait and "cover" or nil,
                        borderWidth = 1, borderColor = Theme.line },
                    Label((npc.name or "熟人") .. "出现在这班兼职里。", {
                        flexGrow = 1, minWidth = 0, fontSize = 9, fontColor = Theme.muted }),
                } })
        end
        if event.interactionType == "SELECT_ITEM" then
            content:AddChild(Label("递出正确物品", { fontSize = 9, fontWeight = "bold", fontColor = Theme.muted }))
            content:AddChild(Components.ChoiceGrid(event.items, function(id) Submit(event, { id = id }) end))
        elseif event.interactionType == "FIND_OBJECT" then
            content:AddChild(Label("点击你发现的异常", { fontSize = 9, fontWeight = "bold", fontColor = Theme.muted }))
            content:AddChild(Components.ChoiceGrid(event.targets, function(id) Submit(event, { id = id }) end, true))
        elseif event.interactionType == "MATCH" then
            RenderMatch(event)
        elseif event.interactionType == "TIMING" then
            local window = event.timingWindow or { 0.4, 0.65 }
            content:AddChild(UI.Panel { width = "100%", paddingVertical = 15, gap = 8,
                alignItems = "center", children = {
                    Label("杠铃接近橙色区时点击", { fontSize = 9, fontColor = Theme.muted }),
                    Label(TimingText(event.timingPosition, window), {
                        width = "100%", fontSize = 18, textAlign = "center",
                        fontColor = Theme.accentDark, whiteSpace = "nowrap" }),
                    UI.Button { text = "现在", width = "100%", height = 42,
                        fontSize = 12, fontWeight = "bold", backgroundColor = Theme.header,
                        textColor = Theme.textOnDark, borderWidth = 2, borderColor = Theme.accent,
                        onClick = function() Submit(event, { action = "tap" }) end },
                } })
        end
        if message then content:AddChild(Label(message, { width = "100%", padding = 7,
            fontSize = 9, backgroundColor = Theme.accentSoft, fontColor = Theme.accentDark,
            borderLeftWidth = 3, borderLeftColor = Theme.accentDark })) end
        content:AddChild(UI.Button { text = "先回现场看看", width = "100%", height = 30,
            borderWidth = 0, backgroundColor = { 0, 0, 0, 0 }, textColor = Theme.muted,
            onClick = function()
                callbacks.onReturnGymPartTimeFloor()
                selectedMatchItemId = nil; message = nil; Render()
            end })
    end

    local function RenderFloor(shift)
        content:AddChild(UI.Panel { width = "100%", flexDirection = "row", alignItems = "center",
            children = {
                Label("健身房现场", { flexGrow = 1, fontSize = 13, fontWeight = "bold" }),
                Label(string.format("待处理 %d　已完成 %d", PendingCount(shift), shift.resolvedCount or 0), {
                    fontSize = 8, fontColor = Theme.muted }),
            } })
        content:AddChild(Components.AreaRows(shift, Activate))
        local urgent = nil
        for _, event in ipairs(shift.events or {}) do
            if event.state == "pending" and (not urgent or (event.priority or 1) > (urgent.priority or 1)) then
                urgent = event
            end
        end
        content:AddChild(Label(urgent and ("当前提示：" .. urgent.summary) or "当前提示：现场暂时正常。", {
            width = "100%", paddingTop = 3, fontSize = 8,
            fontColor = urgent and Theme.accentDark or Theme.muted }))
    end

    local function RenderSettlement(shift, status)
        content:AddChild(Label("兼职结束", { width = "100%", fontSize = 17,
            fontWeight = "bold", textAlign = "center" }))
        content:AddChild(Label(shift.evaluation or "正常下班", { width = "100%", fontSize = 11,
            fontWeight = "bold", textAlign = "center", fontColor = Theme.accentDark }))
        local rows = {
            { "基础工资", shift.baseReward or 0 },
            { "处理事件", tostring(shift.resolvedCount or 0) },
            { "及时处理", tostring(shift.timelyCount or 0) },
            { "遗漏事件", tostring(shift.expiredCount or 0) },
            { "表现奖励", shift.performanceBonus or 0 },
            { "NPC委托", shift.npcBonusEarned or 0 },
        }
        local children = {}
        for index, row in ipairs(rows) do
            local money = index == 1 or index >= 5
            table.insert(children, UI.Panel { width = "100%", minHeight = 28,
                flexDirection = "row", alignItems = "center",
                borderTopWidth = index > 1 and 1 or 0, borderTopColor = Theme.line,
                children = {
                    Label(row[1], { flexGrow = 1, fontSize = 9, fontColor = Theme.muted }),
                    money and MoneyDisplay.Amount(row[2], { label = "+", fontSize = 10,
                        iconSize = 11, fontColor = Theme.accentDark })
                        or Label(row[2], { fontSize = 10, fontWeight = "bold" }),
                } })
        end
        content:AddChild(UI.Panel { width = "100%", children = children })
        content:AddChild(UI.Panel { width = "100%", paddingVertical = 8, flexDirection = "row",
            borderTopWidth = 2, borderTopColor = Theme.lineStrong, children = {
                Label("本班获得", { flexGrow = 1, fontSize = 12, fontWeight = "bold" }),
                MoneyDisplay.Amount(shift.totalReward or shift.pendingReward or 0, {
                    label = "+", fontSize = 14, iconSize = 15, fontColor = Theme.accentDark }),
            } })
        content:AddChild(Label(string.format("本月兼职 %d / %d", status.used or 0,
            status.maximum or 2), { width = "100%", textAlign = "center", fontSize = 9 }))
        if not shift.settled then
            content:AddChild(UI.Button { text = "领取本班工资", width = "100%", height = 40,
                backgroundColor = Theme.header, textColor = Theme.textOnDark,
                borderWidth = 2, borderColor = Theme.accent, onClick = function()
                    local _, failure = callbacks.onSettleGymPartTime()
                    message = failure; Render()
                end })
        else
            content:AddChild(UI.Button { text = "结束兼职", width = "100%", height = 40,
                backgroundColor = Theme.header, textColor = Theme.textOnDark,
                borderWidth = 2, borderColor = Theme.accent, onClick = LeaveNow })
        end
    end

    Render = function()
        if not opened then return end
        topContent:ClearChildren(); content:ClearChildren(); footer:ClearChildren()
        local status = Status()
        local shift = status.currentShift
        if not shift then
            content:AddChild(Label(message or "当前没有正在进行的临时班。", {
                width = "100%", padding = 20, textAlign = "center", fontColor = Theme.muted }))
            return
        end
        topContent:AddChild(Components.StatusBar(shift, status))
        if shift.completed then RenderSettlement(shift, status)
        elseif exitConfirm then RenderExitConfirmation()
        elseif feedback then RenderFeedback()
        else
            local active = FindActiveEvent(shift)
            if active then RenderActiveEvent(active) else RenderFloor(shift) end
            footer:AddChild(Components.ExitButton(RequestExit))
        end
        UI.MarkLayoutDirty()
    end

    modal = UI.Modal {
        title = "健身房兼职", size = "md", isOpen = false,
        closeOnOverlay = false, closeOnEscape = false, showCloseButton = false,
        borderRadius = 0, borderWidth = 2, borderColor = Theme.lineStrong,
        headerBgColor = Theme.header, titleTextColor = Theme.textOnDark,
        contentPadding = { 10, 14, 10, 14 },
        children = { topContent, UI.ScrollView { width = "100%", maxHeight = 430,
            scrollY = true, showScrollbar = false, children = { content } }, footer },
    }

    function modal:OpenPartTime()
        message = nil; feedback = nil; exitConfirm = false; selectedMatchItemId = nil
        local shift, failure = callbacks.onStartGymPartTime()
        if not shift then message = failure or "暂时没有可接的临时班。" end
        opened = true
        if callbacks.onSetGymPartTimeTickListener then
            callbacks.onSetGymPartTimeTickListener(function()
                if opened then Render() end
            end)
        end
        Render(); self:Open()
    end

    return modal
end

return GymPartTimePanel
