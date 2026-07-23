local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local DebugTestPanel = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function Field(title, control)
    return UI.Panel {
        width = "100%",
        gap = 4,
        children = {
            Label(title, { fontSize = 8, fontColor = Theme.info }),
            control,
        },
    }
end

local function Action(text, onClick, emphasized)
    return UI.Button {
        text = text,
        flexGrow = 1,
        minWidth = 118,
        height = 38,
        fontSize = 10,
        borderRadius = 0,
        borderWidth = 1,
        borderColor = emphasized and Theme.accentDark or Theme.lineStrong,
        backgroundColor = emphasized and Theme.header or Theme.surface,
        hoverBackgroundColor = emphasized and Theme.headerSecondary or Theme.surfaceRaised,
        pressedBackgroundColor = Theme.surfaceMuted,
        textColor = emphasized and Theme.textOnDark or Theme.text,
        onClick = onClick,
    }
end

function DebugTestPanel.Build(state, callbacks)
    local targetMonthField = UI.TextField {
        width = "100%", height = 36,
        value = tostring(state.time.absoluteMonth or 1),
        placeholder = "例如 36",
        maxLength = 3,
        borderRadius = 0,
    }
    local seedField = UI.TextField {
        width = "100%", height = 36,
        value = "12345",
        placeholder = "固定种子便于复现",
        maxLength = 10,
        borderRadius = 0,
    }
    local healthField = UI.TextField {
        width = "100%", height = 36,
        value = tostring(state.liveState and state.liveState.health or 72),
        maxLength = 3, borderRadius = 0,
    }
    local energyField = UI.TextField {
        width = "100%", height = 36,
        value = tostring(state.liveState and state.liveState.energy or 65),
        maxLength = 3, borderRadius = 0,
    }
    local stressField = UI.TextField {
        width = "100%", height = 36,
        value = tostring(state.liveState and state.liveState.stress or 35),
        maxLength = 3, borderRadius = 0,
    }
    local bodyIndexField = UI.TextField {
        width = "100%", height = 36,
        value = "1", maxLength = 2, borderRadius = 0,
    }
    local forceDropdown = UI.Dropdown {
        width = "100%", height = 36,
        value = "reroll",
        borderRadius = 0,
        options = {
            { value = "reroll", label = "重新抽取本月事件" },
            { value = "body_event", label = "随机身体事件" },
            { value = "health_zero", label = "健康归零警告" },
            { value = "high_school", label = "高中毕业事件" },
            { value = "undergraduate", label = "大学毕业事件" },
            { value = "graduate", label = "研究生毕业事件" },
            { value = "phd", label = "博士毕业事件" },
            { value = "occupational_disease", label = "工作三年职业病事件" },
        },
    }
    local statusLabel = Label("测试状态：尚未执行操作。", {
        width = "100%",
        fontSize = 10,
        fontColor = Theme.muted,
        whiteSpace = "normal",
        wordBreak = "break-word",
        lineHeight = 1.45,
    })
    local currentLabel = Label("", {
        width = "100%", fontSize = 10, fontColor = Theme.text,
        whiteSpace = "normal", wordBreak = "break-word",
    })

    local function FormatStateValue(value)
        value = tonumber(value) or 0
        local rounded = math.floor(value + 0.5)
        if math.abs(value - rounded) < 0.001 then return tostring(rounded) end
        return string.format("%.1f", value)
    end

    local function RefreshCurrent()
        currentLabel:SetText(string.format(
            "当前：生存第 %d 个月｜第 %d 年 %02d 月｜健康 %s｜精力 %s｜压力 %s",
            math.floor(state.time.absoluteMonth or 1),
            math.floor(state.time.year or 1),
            math.floor(state.time.month or 1),
            FormatStateValue(state.liveState and state.liveState.health or 0),
            FormatStateValue(state.liveState and state.liveState.energy or 0),
            FormatStateValue(state.liveState and state.liveState.stress or 0)
        ))
    end

    local function ShowResult(result)
        result = result or { ok = false, message = "测试操作没有返回结果。" }
        statusLabel:SetText((result.ok and "测试成功：" or "测试停止：") .. result.message)
        statusLabel:SetFontColor(result.ok and Theme.success or Theme.accentDark)
        RefreshCurrent()
    end

    RefreshCurrent()

    local content = UI.Panel {
        width = "100%",
        gap = 14,
        children = {
            UI.Panel {
                width = "100%",
                padding = 10,
                gap = 5,
                borderWidth = 1,
                borderColor = Theme.line,
                borderRadius = 0,
                backgroundColor = Theme.backgroundSecondary,
                children = {
                    currentLabel,
                    Label("快速跳月只改变时间并重新抽事件；完整模拟会真实结算中间月份。", {
                        width = "100%", fontSize = 8, fontColor = Theme.muted,
                        whiteSpace = "normal", wordBreak = "break-word",
                    }),
                },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 8,
                children = {
                    UI.Panel { flexGrow = 1, flexBasis = 0, children = {
                        Field("目标生存月数", targetMonthField),
                    } },
                    UI.Panel { flexGrow = 1, flexBasis = 0, children = {
                        Field("随机种子", seedField),
                    } },
                },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 8,
                children = {
                    UI.Panel { flexGrow = 1, flexBasis = 0, children = { Field("健康", healthField) } },
                    UI.Panel { flexGrow = 1, flexBasis = 0, children = { Field("精力", energyField) } },
                    UI.Panel { flexGrow = 1, flexBasis = 0, children = { Field("压力", stressField) } },
                },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", flexWrap = "wrap", gap = 8,
                children = {
                    Action("快速跳到该月", function()
                        ShowResult(callbacks.onDebugQuickJump(
                            targetMonthField:GetValue(), seedField:GetValue(),
                            healthField:GetValue(), energyField:GetValue(), stressField:GetValue()
                        ))
                    end, true),
                    Action("完整模拟到该月", function()
                        ShowResult(callbacks.onDebugSimulateToMonth(
                            targetMonthField:GetValue(), seedField:GetValue()
                        ))
                    end, false),
                },
            },
            UI.Divider { thickness = 1, color = Theme.line, spacing = 2 },
            Label("强制事件", { fontSize = 12, fontWeight = "bold" }),
            Field("事件类型", forceDropdown),
            Field("身体事件序号", bodyIndexField),
            Action("立即生成所选事件", function()
                ShowResult(callbacks.onDebugForceEvent(
                    forceDropdown:GetValue(), seedField:GetValue(), bodyIndexField:GetValue()
                ))
            end, true),
            UI.Divider { thickness = 1, color = Theme.line, spacing = 2 },
            UI.Panel {
                width = "100%", flexDirection = "row", flexWrap = "wrap", gap = 8,
                children = {
                    Action("保存临时快照", function()
                        ShowResult(callbacks.onSaveDebugSnapshot())
                    end, false),
                    Action("恢复临时快照", function()
                        ShowResult(callbacks.onRestoreDebugSnapshot())
                    end, false),
                },
            },
            statusLabel,
        },
    }
    local scroll = UI.ScrollView {
        width = "100%",
        height = 470,
        minHeight = 260,
        flexShrink = 1,
        scrollY = true,
        showScrollbar = true,
        children = { content },
    }
    return UI.Modal {
        title = "测试控制台",
        size = "fullscreen",
        isOpen = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        borderRadius = 0,
        headerContentGap = 8,
        contentPadding = { 8, 14, 12, 14 },
        onClose = function() callbacks.onRefresh() end,
        children = { scroll },
    }
end

return DebugTestPanel
