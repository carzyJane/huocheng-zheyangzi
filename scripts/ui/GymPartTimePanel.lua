local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local MoneyDisplay = require("ui.MoneyDisplay")

local GymPartTimePanel = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 10
    props.whiteSpace = props.whiteSpace or "normal"
    props.wordBreak = props.wordBreak or "break-word"
    return UI.Label(props)
end

local function ActionButton(text, onClick, disabled, primary)
    return UI.Button {
        text = text,
        width = "100%",
        minHeight = 36,
        paddingHorizontal = 10,
        paddingVertical = 7,
        fontSize = 10,
        disabled = disabled == true,
        backgroundColor = primary and Theme.header or Theme.surface,
        hoverBackgroundColor = primary and Theme.headerSecondary or Theme.surfaceRaised,
        pressedBackgroundColor = Theme.backgroundSecondary,
        textColor = primary and Theme.textOnDark or Theme.text,
        borderWidth = 1,
        borderColor = primary and Theme.accent or Theme.lineStrong,
        borderRadius = 0,
        onClick = disabled and nil or onClick,
    }
end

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

function GymPartTimePanel.Build(state, callbacks)
    callbacks = callbacks or {}
    local content = UI.Panel { width = "100%", gap = 9 }
    local message = nil
    local modal = nil

    local function Status()
        return callbacks.getGymPartTimeStatus and callbacks.getGymPartTimeStatus()
            or { used = 0, remaining = 2, maximum = 2 }
    end

    local Render = nil
    local function CloseAndCancel()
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

    local function AddNpcEncounter(shift, task)
        local encounter = shift.npcEncounter
        if not encounter or encounter.taskId ~= task.id or not task.completed then return end
        content:AddChild(UI.Panel {
            width = "100%",
            padding = 9,
            gap = 3,
            backgroundColor = Theme.accentSoft,
            borderLeftWidth = 3,
            borderLeftColor = Theme.accentDark,
            children = {
                Label("兼职时遇见了一位熟人", {
                    fontSize = 9, fontColor = Theme.accentDark, fontWeight = "bold",
                }),
                Label(table.concat(encounter.lines or {}, "\n"), {
                    fontSize = 10, lineHeight = 1.3,
                }),
                encounter.bonus and Label(string.format("特殊委托奖励 +%d 活钱", encounter.bonus), {
                    fontSize = 9, fontColor = Theme.accentDark,
                }) or nil,
            },
        })
    end

    local function RenderSettlement(shift, status)
        content:AddChild(Label(">> 兼职结束 <<", {
            width = "100%", fontSize = 16, fontWeight = "bold", textAlign = "center",
        }))
        content:AddChild(Label(string.format("完成任务：%d / 3　评价：%s",
            CompletedTaskCount(shift), Evaluation(shift)), {
            width = "100%", fontSize = 10, fontColor = Theme.muted, textAlign = "center",
        }))
        local rows = {
            { "基础工资", shift.baseReward or 0 },
            { "工作表现", shift.performanceBonus or 0 },
            { "NPC委托", shift.npcBonus or 0 },
        }
        for _, row in ipairs(rows) do
            content:AddChild(UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                children = {
                    Label(row[1], { flexGrow = 1, fontSize = 10, fontColor = Theme.muted }),
                    MoneyDisplay.Amount(row[2], { fontSize = 10, iconSize = 13, fontColor = Theme.accentDark }),
                },
            })
        end
        content:AddChild(UI.Panel {
            width = "100%", paddingVertical = 8,
            borderTopWidth = 1, borderTopColor = Theme.lineStrong,
            flexDirection = "row", alignItems = "center",
            children = {
                Label("本次获得", { flexGrow = 1, fontSize = 12, fontWeight = "bold" }),
                MoneyDisplay.Amount(shift.totalReward or shift.pendingReward or 0, {
                    fontSize = 14, iconSize = 16, fontColor = Theme.accentDark,
                }),
            },
        })
        content:AddChild(Label(string.format("本月兼职：%d / %d",
            status.used or 0, status.maximum or 2), {
            width = "100%", fontSize = 10, textAlign = "center",
            fontColor = status.remaining == 0 and Theme.disabled or Theme.muted,
        }))
        if status.remaining == 0 then
            content:AddChild(Label("本月已经没有可接的临时班了。", {
                width = "100%", fontSize = 9, textAlign = "center", fontColor = Theme.disabled,
            }))
        end
        content:AddChild(ActionButton("离开", CloseAndCancel, false, true))
    end

    Render = function()
        content:ClearChildren()
        local status = Status()
        local shift = status.currentShift
        if not shift then
            content:AddChild(Label("当前没有正在进行的临时班。", {
                width = "100%", textAlign = "center", fontColor = Theme.muted,
            }))
            content:AddChild(ActionButton("关闭", CloseAndCancel, false, false))
            return
        end
        if shift.settled then
            RenderSettlement(shift, status)
            return
        end
        content:AddChild(UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            children = {
                Label("本次兼职", { flexGrow = 1, fontSize = 15, fontWeight = "bold" }),
                Label(string.format("完成 %d / 3", CompletedTaskCount(shift)), {
                    fontSize = 10, fontColor = Theme.accentDark, fontWeight = "bold",
                }),
            },
        })
        content:AddChild(Label(string.format("本班收入：%d　　本月剩余：%d 次",
            shift.pendingReward or 0, status.remaining or 0), {
            width = "100%", fontSize = 9, fontColor = Theme.muted,
        }))
        for index, task in ipairs(shift.tasks or {}) do
            content:AddChild(UI.Panel {
                width = "100%", minHeight = 28,
                paddingHorizontal = 8, paddingVertical = 5,
                flexDirection = "row", alignItems = "center",
                backgroundColor = task.completed and Theme.surfaceRaised or Theme.surface,
                borderWidth = 1,
                borderColor = task.completed and Theme.success or Theme.line,
                children = {
                    Label(string.format("%02d", index), {
                        width = 28, fontSize = 9,
                        fontColor = task.completed and Theme.success or Theme.disabled,
                    }),
                    Label(task.title, { flexGrow = 1, fontSize = 10 }),
                    Label(task.completed and "已完成" or "待处理", {
                        fontSize = 8,
                        fontColor = task.completed and Theme.success or Theme.accentDark,
                    }),
                },
            })
            AddNpcEncounter(shift, task)
        end
        if message then
            content:AddChild(Label(message, {
                width = "100%", padding = 7, fontSize = 9,
                fontColor = Theme.accentDark,
                backgroundColor = Theme.accentSoft,
                borderLeftWidth = 2, borderLeftColor = Theme.accentDark,
            }))
        end
        local task = FirstIncompleteTask(shift)
        if task then
            content:AddChild(UI.Panel {
                width = "100%", padding = 10, gap = 6,
                backgroundColor = Theme.backgroundSecondary,
                borderWidth = 1, borderColor = Theme.lineStrong,
                children = {
                    Label(task.title .. "｜" .. (task.prompt.item or "馆务任务"), {
                        fontSize = 11, fontWeight = "bold",
                    }),
                    Label(task.intro, { fontSize = 9, fontColor = Theme.muted }),
                    Label(task.prompt.question, { fontSize = 10 }),
                },
            })
            for _, option in ipairs(task.prompt.options or {}) do
                content:AddChild(ActionButton(option.text, function()
                    local _, failure = callbacks.onSubmitGymPartTimeTask(task.id, option.id)
                    message = failure
                    Render()
                end, false, false))
            end
        elseif shift.completed then
            content:AddChild(ActionButton("结算本班工资", function()
                local _, failure = callbacks.onSettleGymPartTime()
                message = failure
                Render()
            end, false, true))
        end
        content:AddChild(ActionButton("中途退出（不扣次数、不发工资）", CloseAndCancel, false, false))
    end

    modal = UI.Modal {
        title = "健身房兼职",
        size = "md",
        isOpen = false,
        closeOnOverlay = false,
        closeOnEscape = false,
        showCloseButton = false,
        borderRadius = 0,
        contentPadding = { 16, 18, 14, 18 },
        children = {
            UI.ScrollView {
                width = "100%", maxHeight = 540,
                scrollY = true, showScrollbar = true,
                children = { content },
            },
        },
    }

    function modal:OpenPartTime()
        message = nil
        local shift, failure = callbacks.onStartGymPartTime()
        if not shift then
            message = failure or "暂时没有可接的临时班。"
        end
        Render()
        self:Open()
    end

    return modal
end

return GymPartTimePanel
