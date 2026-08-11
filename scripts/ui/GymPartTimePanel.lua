local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local MoneyDisplay = require("ui.MoneyDisplay")
local PixelIcon = require("ui.PixelIcon")
local Components = require("ui.GymPartTimeComponents")

local GymPartTimePanel = {}
local Label = Components.Label

local function CompletedTaskCount(shift)
    return shift and shift.completedTasks or 0
end

local function FirstIncompleteTask(shift)
    for _, task in ipairs(shift and shift.tasks or {}) do
        if not task.completed then return task end
    end
    return nil
end

local function Evaluation(shift)
    local mistakes = shift and shift.mistakes or 0
    if mistakes == 0 then return "馆务高手" end
    if mistakes <= 2 then return "熟练员工" end
    if mistakes <= 4 then return "正常下班" end
    return "手忙脚乱"
end

-- The progress value is presentation-only. Actual wages still come exclusively
-- from GymPartTimeService.SettleShift after all three tasks are complete.
local function DisplayIncome(shift)
    if not shift then return 0 end
    if shift.pendingReward then return shift.pendingReward end
    local totalTasks = math.max(1, #(shift.tasks or {}))
    local accrued = math.floor((shift.baseReward or 0) * CompletedTaskCount(shift) / totalTasks)
    local encounter = shift.npcEncounter
    if encounter then
        for _, task in ipairs(shift.tasks or {}) do
            if task.id == encounter.taskId and task.completed then
                accrued = accrued + (shift.npcBonus or 0)
                break
            end
        end
    end
    return accrued
end

local function SortOptions(task)
    local ordered = {}
    for _, option in ipairs(task.prompt and task.prompt.options or {}) do
        if option.id == task.prompt.correct then table.insert(ordered, 1, option)
        else table.insert(ordered, option) end
    end
    return ordered
end

function GymPartTimePanel.Build(state, callbacks)
    callbacks = callbacks or {}
    local content = UI.Panel { width = "100%", gap = 10 }
    local message = nil
    local feedback = nil
    local exitConfirm = false
    local modal = nil

    local function Status()
        return callbacks.getGymPartTimeStatus and callbacks.getGymPartTimeStatus()
            or { used = 0, remaining = 2, maximum = 2 }
    end

    local Render = nil
    local function LeaveNow()
        local status = Status()
        local shift = status.currentShift
        if shift and shift.settled then
            if callbacks.onLeaveGymPartTimeSettlement then
                callbacks.onLeaveGymPartTimeSettlement()
            end
        elseif callbacks.onCancelGymPartTime then
            callbacks.onCancelGymPartTime()
        end
        modal:Close()
        if callbacks.onRefresh then callbacks.onRefresh() end
    end

    local function RequestExit()
        local shift = Status().currentShift
        if shift and CompletedTaskCount(shift) > 0 and not shift.settled then
            exitConfirm = true
            Render()
        else
            LeaveNow()
        end
    end

    local function AddTopState(shift, status)
        content:AddChild(Components.StatusBar(
            DisplayIncome(shift), CompletedTaskCount(shift), #(shift.tasks or {}),
            status.used or 0, status.maximum or 2
        ))
        content:AddChild(Components.Steps(shift.tasks or {}))
    end

    local function RenderExitConfirmation(shift)
        content:AddChild(UI.Panel {
            width = "100%", padding = 13, gap = 9,
            borderWidth = 2, borderColor = Theme.lineStrong,
            borderLeftWidth = 4, borderLeftColor = Theme.accentDark,
            backgroundColor = Theme.surface,
            children = {
                UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
                    children = {
                        PixelIcon.Build(PixelIcon.Paths.warning, 22),
                        Label("确定退出本次兼职？", { fontSize = 14, fontWeight = "bold" }),
                    } },
                Label(string.format("已经完成 %d / %d 项任务。退出后本次进度不会保留。",
                    CompletedTaskCount(shift), #(shift.tasks or {})), {
                    width = "100%", fontSize = 10, whiteSpace = "normal",
                }),
                Label("不会扣除兼职次数，也不会获得本班工资。", {
                    width = "100%", fontSize = 9, fontColor = Theme.muted,
                }),
                UI.Panel { width = "100%", flexDirection = "row", gap = 8, children = {
                    UI.Button { text = "继续兼职", flexGrow = 1, height = 36, fontSize = 9,
                        borderWidth = 2, borderColor = Theme.accent,
                        backgroundColor = Theme.header, textColor = Theme.textOnDark,
                        onClick = function() exitConfirm = false; Render() end },
                    UI.Button { text = "确认退出", flexGrow = 1, height = 36, fontSize = 9,
                        borderWidth = 1, borderColor = Theme.line,
                        backgroundColor = Theme.surfaceRaised, textColor = Theme.muted,
                        onClick = LeaveNow },
                } },
            },
        })
    end

    local function RenderFeedback(shift)
        content:AddChild(UI.Panel {
            width = "100%", padding = 14, gap = 8, alignItems = "center",
            borderWidth = 2, borderColor = Theme.success,
            backgroundColor = Theme.surfaceRaised,
            children = {
                Label("✓ 已处理", { fontSize = 16, fontWeight = "bold", fontColor = Theme.success }),
                Label(feedback.taskTitle .. "已经完成。", { fontSize = 10 }),
                UI.Panel { flexDirection = "row", alignItems = "center", gap = 7, children = {
                    Label("本班收入", { fontSize = 9, fontColor = Theme.muted }),
                    MoneyDisplay.Amount(feedback.incomeAfter, {
                        fontSize = 13, iconSize = 14, fontColor = Theme.accentDark,
                    }),
                    feedback.earned > 0 and Label("+" .. tostring(feedback.earned), {
                        fontSize = 9, fontColor = Theme.accentDark,
                    }) or nil,
                } },
                Label(string.format("任务完成 %d / %d", feedback.completed, #(shift.tasks or {})), {
                    fontSize = 9, fontColor = Theme.muted,
                }),
                UI.Button { text = shift.completed and "查看本班结算  →" or "进入下一任务  →",
                    width = "100%", height = 38, fontSize = 10, fontWeight = "bold",
                    borderWidth = 2, borderColor = Theme.accent,
                    backgroundColor = Theme.header, textColor = Theme.textOnDark,
                    onClick = function() feedback = nil; message = nil; Render() end },
            },
        })
    end

    local function RenderSettlement(shift, status)
        content:AddChild(Label("兼职结束", {
            width = "100%", fontSize = 17, fontWeight = "bold", textAlign = "center",
        }))
        content:AddChild(Label(string.format("完成任务 %d / %d　·　%s",
            CompletedTaskCount(shift), #(shift.tasks or {}), Evaluation(shift)), {
            width = "100%", fontSize = 9, fontColor = Theme.muted, textAlign = "center",
        }))
        local rows = {
            { "基础工资", shift.baseReward or 0 },
            { "工作表现", shift.performanceBonus or 0 },
            { "NPC委托", shift.npcBonus or 0 },
        }
        local rowChildren = {}
        for index, row in ipairs(rows) do
            table.insert(rowChildren, UI.Panel {
                width = "100%", minHeight = 30, flexDirection = "row", alignItems = "center",
                borderTopWidth = index > 1 and 1 or 0, borderTopColor = Theme.line,
                children = {
                    Label(row[1], { flexGrow = 1, fontSize = 9, fontColor = Theme.muted }),
                    MoneyDisplay.Amount(row[2], { label = "+", fontSize = 10, iconSize = 12,
                        fontColor = Theme.accentDark, labelColor = Theme.accentDark }),
                },
            })
        end
        content:AddChild(UI.Panel { width = "100%", padding = 11, gap = 2,
            borderWidth = 1, borderColor = Theme.line, backgroundColor = Theme.surface,
            children = rowChildren })
        content:AddChild(UI.Panel { width = "100%", paddingVertical = 9,
            flexDirection = "row", alignItems = "center",
            borderTopWidth = 2, borderTopColor = Theme.lineStrong,
            children = {
                Label("本班获得", { flexGrow = 1, fontSize = 12, fontWeight = "bold" }),
                MoneyDisplay.Amount(shift.totalReward or shift.pendingReward or 0, {
                    label = "+", fontSize = 14, iconSize = 16, fontColor = Theme.accentDark,
                    labelColor = Theme.accentDark,
                }),
            } })
        content:AddChild(Label(string.format("本月兼职 %d / %d", status.used or 0,
            status.maximum or 2), { width = "100%", fontSize = 10, textAlign = "center" }))
        if status.remaining == 0 then
            content:AddChild(Label("本月已经没有可接的临时班了。", {
                width = "100%", fontSize = 9, textAlign = "center", fontColor = Theme.disabled,
            }))
        end
        content:AddChild(UI.Button { text = "结束兼职", width = "100%", height = 40,
            fontSize = 10, fontWeight = "bold", borderWidth = 2, borderColor = Theme.accent,
            backgroundColor = Theme.header, textColor = Theme.textOnDark, onClick = LeaveNow })
    end

    local function Submit(task, option)
        local shift = Status().currentShift
        local incomeBefore = DisplayIncome(shift)
        local completedBefore = CompletedTaskCount(shift)
        local resolved, failure = callbacks.onSubmitGymPartTimeTask(task.id, option.id)
        if failure then
            message = failure
            Render()
            return
        end
        if resolved and CompletedTaskCount(resolved) > completedBefore then
            local incomeAfter = DisplayIncome(resolved)
            feedback = {
                taskTitle = task.title,
                earned = math.max(0, incomeAfter - incomeBefore),
                incomeAfter = incomeAfter,
                completed = CompletedTaskCount(resolved),
            }
        end
        message = nil
        Render()
    end

    Render = function()
        content:ClearChildren()
        local status = Status()
        local shift = status.currentShift
        if not shift then
            content:AddChild(Label(message or "当前没有正在进行的临时班。", {
                width = "100%", paddingVertical = 20, textAlign = "center", fontColor = Theme.muted,
            }))
            content:AddChild(UI.Button { text = "关闭", width = "100%", height = 36,
                borderWidth = 1, borderColor = Theme.line, backgroundColor = Theme.surface,
                onClick = LeaveNow })
            return
        end
        if shift.settled then
            RenderSettlement(shift, status)
            return
        end
        AddTopState(shift, status)
        if exitConfirm then RenderExitConfirmation(shift); return end
        if feedback then RenderFeedback(shift); return end
        local task = FirstIncompleteTask(shift)
        if task then
            content:AddChild(Components.TaskPanel(task, shift.npcEncounter))
            content:AddChild(Label("—  可选处理  —", {
                width = "100%", fontSize = 10, fontWeight = "bold",
                textAlign = "center", fontColor = Theme.lineStrong,
            }))
            if message then
                content:AddChild(Label(message, { width = "100%", padding = 7,
                    fontSize = 9, fontColor = Theme.accentDark,
                    backgroundColor = Theme.accentSoft,
                    borderLeftWidth = 3, borderLeftColor = Theme.accentDark }))
            end
            for index, option in ipairs(SortOptions(task)) do
                local role = option.id == task.prompt.correct and "primary"
                    or (index == 2 and "secondary" or "light")
                content:AddChild(Components.ActionButton(option.text, role, function()
                    Submit(task, option)
                end))
            end
        elseif shift.completed then
            content:AddChild(UI.Panel { width = "100%", padding = 12, gap = 7,
                alignItems = "center", borderWidth = 2, borderColor = Theme.success,
                backgroundColor = Theme.surfaceRaised, children = {
                    Label("三项馆务任务已经完成。", { fontSize = 12, fontWeight = "bold" }),
                    Label("工资会在确认结算后到账，本月兼职次数也将在此时计入。", {
                        width = "100%", fontSize = 8, fontColor = Theme.muted,
                        textAlign = "center", whiteSpace = "normal" }),
                    UI.Button { text = "结算本班工资  →", width = "100%", height = 40,
                        fontSize = 10, fontWeight = "bold", borderWidth = 2,
                        borderColor = Theme.accent, backgroundColor = Theme.header,
                        textColor = Theme.textOnDark, onClick = function()
                            local _, failure = callbacks.onSettleGymPartTime()
                            message = failure
                            Render()
                        end },
                } })
        end
        content:AddChild(Components.ExitButton(RequestExit))
    end

    modal = UI.Modal {
        title = "健身房兼职",
        size = "md",
        isOpen = false,
        closeOnOverlay = false,
        closeOnEscape = false,
        showCloseButton = false,
        borderRadius = 0,
        borderWidth = 2,
        borderColor = Theme.lineStrong,
        headerBgColor = Theme.header,
        titleTextColor = Theme.textOnDark,
        contentPadding = { 12, 14, 12, 14 },
        children = {
            UI.ScrollView {
                width = "100%", maxHeight = 570,
                scrollY = true, showScrollbar = true,
                children = { content },
            },
        },
    }

    function modal:OpenPartTime()
        message = nil
        feedback = nil
        exitConfirm = false
        local shift, failure = callbacks.onStartGymPartTime()
        if not shift then message = failure or "暂时没有可接的临时班。" end
        Render()
        self:Open()
    end

    return modal
end

return GymPartTimePanel
