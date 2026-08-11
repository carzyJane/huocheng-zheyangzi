local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local BodyData = require("simulation.BodyData")
local HealthLocationEngine = require("simulation.HealthLocationEngine")
local PixelIcon = require("ui.PixelIcon")
local MoneyDisplay = require("ui.MoneyDisplay")
local UnifiedState = require("core.UnifiedState")
local DentalConditionService = require("simulation.DentalConditionService")

local BodyAnomalyPanel = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function BodyAnomalyPanel.BuildModal(callbacks)
    local canAffordCheck = not callbacks.getBalance or callbacks.getBalance() >= 200
    local actionNotice = Label("", {
        fontSize = 10,
        fontColor = Theme.accentDark,
        whiteSpace = "normal",
    })
    local modal = UI.Modal {
        title = "医院确认",
        size = "sm",
        isOpen = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        borderRadius = 0,
        contentPadding = { 18, 20, 16, 20 },
        contentGap = 10,
        onOpen = function() actionNotice:SetText("") end,
        children = {
            Label("要不去医院看看？", { fontSize = 16 }),
            Label("本次处理费用 200。会确认全部身体异常，随机让其中一项下降 1 级，健康 +35，并消耗 1 次本月健康现场处理机会。", {
                fontSize = 11,
                fontColor = Theme.muted,
                whiteSpace = "normal",
            }),
            actionNotice,
        },
    }
    modal:SetFooter(UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "space-between",
        gap = 10,
        children = {
            UI.Button {
                text = "再观察一阵",
                flexGrow = 1,
                height = 36,
                fontSize = 10,
                backgroundColor = Theme.surface,
                textColor = Theme.text,
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                borderRadius = 0,
                onClick = function()
                    modal:Close()
                    callbacks.onDeferDiagnosis()
                end,
            },
            UI.Button {
                flexGrow = 1,
                height = 36,
                paddingHorizontal = 9,
                flexDirection = "row",
                alignItems = "center",
                gap = 5,
                fontSize = 10,
                backgroundColor = canAffordCheck and Theme.accentSoft or Theme.surfaceMuted,
                hoverBackgroundColor = canAffordCheck and Theme.surfaceRaised or Theme.surfaceMuted,
                pressedBackgroundColor = canAffordCheck and Theme.backgroundSecondary or Theme.surfaceMuted,
                textColor = canAffordCheck and Theme.accentDark or Theme.disabled,
                borderWidth = 1,
                borderColor = canAffordCheck and Theme.accent or Theme.line,
                borderRadius = 0,
                disabled = not canAffordCheck,
                children = canAffordCheck and {
                    Label("去医院处理", { flexGrow = 1, fontSize = 10, fontColor = Theme.accentDark }),
                    MoneyDisplay.Amount(200, {
                        fontSize = 10, iconSize = 14, fontColor = Theme.accentDark,
                    }),
                } or {
                    Label("活钱不足", { fontSize = 10, fontColor = Theme.disabled }),
                },
                onClick = canAffordCheck and function()
                    modal:Close()
                    local ok, message = callbacks.onDiagnoseAnomalies()
                    if ok == false then
                        modal:Open()
                        actionNotice:SetText(message or "当前无法处理，请稍后再试。")
                    end
                end or nil,
            },
        },
    })
    return modal
end

function BodyAnomalyPanel.BuildSummary(state, onOpenHospital)
    local summary = BodyData.AnomalySummary(state)
    local dentalActive = DentalConditionService.IsActive(state)
    local locationActionAvailable = HealthLocationEngine.IsServiceAvailable(
        state, "HOSPITAL"
    )
    local statusColor = dentalActive and Theme.danger
        or ((summary.state == "CLEAR" or summary.state == "RECOVERY") and Theme.success
        or (summary.state == "SERIOUS" and Theme.danger
            or (summary.state == "UNDIAGNOSED" and Theme.accentDark or Theme.text)))
    local children = {
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            gap = 6,
            children = {
                PixelIcon.Build((summary.state == "CLEAR" or summary.state == "RECOVERY") and PixelIcon.Paths.health
                    or PixelIcon.Paths.hospital, 20),
                Label("身体异常", { flexGrow = 1, fontSize = 13, fontWeight = "bold" }),
                UI.Panel {
                    paddingHorizontal = 7,
                    paddingVertical = 3,
                    borderWidth = 1,
                    borderColor = statusColor,
                    borderRadius = 2,
                    backgroundColor = (summary.state == "CLEAR" or summary.state == "RECOVERY")
                        and Theme.backgroundSecondary or Theme.accentSoft,
                    children = {
                        Label(dentalActive and summary.state == "CLEAR"
                            and "牙齿待治疗" or summary.title, {
                            fontSize = 8, fontColor = statusColor,
                        }),
                    },
                },
            },
        },
    }
    local cap = UnifiedState.CalculateHealthCap(state)
    if cap.effective < cap.permanent then
        table.insert(children, UI.Panel {
            width = "100%",
            paddingHorizontal = 8,
            paddingVertical = 6,
            backgroundColor = Theme.accentSoft,
            borderLeftWidth = 2,
            borderLeftColor = Theme.accentDark,
            children = {
                Label(dentalActive and cap.highestAnomalyLevel == 0
                    and "牙齿不适暂时封住了部分健康可恢复空间。治疗后会重新开放，但不会自动补回当前健康。"
                    or "当前伤势暂时压缩了健康可恢复空间。伤势下降或得到治疗后会重新开放，但不会自动补回当前健康。", {
                    width = "100%", fontSize = 9, fontColor = Theme.accentDark,
                    whiteSpace = "normal", wordBreak = "break-word",
                }),
            },
        })
    end

    if summary.state == "CLEAR" and not dentalActive then
        table.insert(children, UI.Panel {
            width = "100%",
            minHeight = 48,
            justifyContent = "center",
            alignItems = "center",
            gap = 3,
            backgroundColor = Theme.backgroundSecondary,
            borderWidth = 1,
            borderColor = Theme.line,
            borderRadius = 2,
            children = {
                Label("无", { fontSize = 11, fontWeight = "bold", fontColor = Theme.success }),
                Label("身体无碍", { fontSize = 11, fontColor = Theme.success }),
            },
        })
    end

    if dentalActive then
        local dental = DentalConditionService.Ensure(state)
        table.insert(children, UI.Panel {
            width = "100%",
            minHeight = 48,
            paddingHorizontal = 8,
            paddingVertical = 7,
            gap = 3,
            borderWidth = 1,
            borderColor = Theme.danger,
            borderRadius = 2,
            backgroundColor = Theme.surfaceMuted,
            children = {
                Label("牙齿不适", {
                    fontSize = 11, fontWeight = "bold", fontColor = Theme.danger,
                }),
                Label(string.format(
                    "未治疗 %d 个月。不会自然恢复，可前往【地点－医院】治疗。",
                    dental.untreatedMonths or 0
                ), {
                    fontSize = 9, fontColor = Theme.muted, whiteSpace = "normal",
                }),
            },
        })
    end

    if #(summary.recoveryPhases or {}) > 0 then
        for _, phase in ipairs(summary.recoveryPhases or {}) do
            table.insert(children, UI.Panel {
                width = "100%",
                minHeight = 48,
                paddingHorizontal = 8,
                paddingVertical = 7,
                gap = 3,
                borderWidth = 1,
                borderColor = Theme.line,
                borderRadius = 2,
                backgroundColor = Theme.backgroundSecondary,
                children = {
                    Label("恢复期：" .. phase.part, {
                        fontSize = 11, fontWeight = "bold", fontColor = Theme.success,
                    }),
                    Label(string.format(
                        "剩余 %d 个月。已经不算伤病，但同部位复发最低为 Lv.2。",
                        phase.remainingMonths
                    ), {
                        fontSize = 9, fontColor = Theme.muted, whiteSpace = "normal",
                    }),
                },
            })
        end
    end

    if summary.state == "SERIOUS" then
        for _, injury in ipairs(summary.seriousInjuries or {}) do
            local progress = injury.remainingMonths
                and string.format("，预计还需 %d 个月", injury.remainingMonths) or ""
            table.insert(children, UI.Panel {
                width = "100%",
                minHeight = 58,
                paddingHorizontal = 8,
                paddingVertical = 8,
                gap = 4,
                borderWidth = 1,
                borderLeftWidth = 3,
                borderColor = Theme.danger,
                borderLeftColor = Theme.danger,
                borderRadius = 2,
                backgroundColor = Theme.surfaceMuted,
                children = {
                    Label("严重" .. injury.part .. "损伤", {
                        fontSize = 11, fontWeight = "bold", fontColor = Theme.danger,
                    }),
                    Label(injury.statusLabel .. progress, {
                        fontSize = 9, fontColor = Theme.muted, whiteSpace = "normal",
                    }),
                    Label(injury.status == "pending_treatment"
                        and "下个月将优先要求选择治疗方式。"
                        or (injury.status == "untreated"
                            and "可前往【地点－医院】重新选择治疗。"
                            or "恢复期间训练成长和精力消耗仍会受到影响。"), {
                        fontSize = 9, fontColor = Theme.accentDark, whiteSpace = "normal",
                    }),
                },
            })
        end
    end

    if summary.state == "UNDIAGNOSED" then
        if summary.hospitalAvailable and locationActionAvailable then
            table.insert(children, UI.Button {
                width = "100%",
                height = "auto",
                minHeight = 42,
                paddingHorizontal = 9,
                paddingVertical = 8,
                justifyContent = "center",
                alignItems = "stretch",
                borderWidth = 1,
                borderColor = Theme.accentDark,
                borderLeftWidth = 2,
                borderLeftColor = Theme.accentDark,
                borderRadius = 2,
                backgroundColor = Theme.accentSoft,
                hoverBackgroundColor = Theme.surfaceRaised,
                pressedBackgroundColor = Theme.backgroundSecondary,
                onClick = onOpenHospital,
                children = {
                    Label("有些不舒服", { fontSize = 11, fontWeight = "bold", fontColor = Theme.accentDark }),
                    Label("要不去医院看看？　→", { fontSize = 9, fontColor = Theme.accentDark }),
                },
            })
        elseif not locationActionAvailable then
            table.insert(children, Label("本月地点行动已经用完。医院建议下个月早点挂号。", {
                fontSize = 9, fontColor = Theme.disabled,
            }))
        else
            table.insert(children, Label("本月决定继续观察。医院提示将在之后再次出现。", {
                fontSize = 9, fontColor = Theme.disabled,
            }))
        end
    elseif summary.state == "DIAGNOSED" then
        for index = 1, math.min(2, #summary.anomalies) do
            local anomaly = summary.anomalies[index]
            table.insert(children, UI.Panel {
                width = "100%",
                minHeight = 36,
                paddingHorizontal = 8,
                paddingVertical = 7,
                flexDirection = "row",
                alignItems = "center",
                borderWidth = 1,
                borderColor = Theme.line,
                borderRadius = 2,
                backgroundColor = Theme.backgroundSecondary,
                children = {
                    Label(string.format("%s  Lv.%d", anomaly.part, anomaly.level), {
                        flexGrow = 1,
                        fontSize = 11,
                        fontWeight = "bold",
                    }),
                    Label(anomaly.levelLabel, { fontSize = 10, fontColor = Theme.muted }),
                },
            })
            table.insert(children, Label(string.format(
                "当前阶段预计还需 %d 个月。", anomaly.remainingMonths or 1
            ), { fontSize = 9, fontColor = Theme.disabled }))
            if (anomaly.level or 1) >= 2 then
                table.insert(children, Label(string.format(
                    "影响：训练成长 -%d%%。高负荷处理会增加恶化风险。",
                    math.floor((1 - (anomaly.trainingGrowthModifier or 1)) * 100 + 0.5)
                ), {
                    fontSize = 9,
                    fontColor = (anomaly.level or 1) >= 3 and Theme.danger or Theme.accentDark,
                    whiteSpace = "normal",
                }))
            end
        end
        if #summary.anomalies > 2 then
            table.insert(children, Label(string.format("另有 %d 项，详情请点击场景人物查看。", #summary.anomalies - 2), {
                fontSize = 9,
                fontColor = Theme.disabled,
            }))
        end
    end

    return UI.Panel {
        width = "100%",
        paddingHorizontal = 12,
        paddingVertical = 11,
        gap = 8,
        backgroundColor = Theme.surface,
        borderWidth = 1,
        borderColor = summary.state == "SERIOUS" and Theme.danger
            or ((summary.state == "CLEAR" or summary.state == "RECOVERY")
                and Theme.line or Theme.accentDark),
        borderRadius = 3,
        children = children,
    }
end

return BodyAnomalyPanel
