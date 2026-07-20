local UI = require("urhox-libs/UI")
local Definitions = require("data.Definitions")
local Theme = require("ui.Theme")

local AppView = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 14
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function Divider(color)
    return UI.Divider {
        thickness = 1,
        color = color or Theme.line,
        spacing = 0,
    }
end

local function ArchiveSection(code, title, rightText, children, props)
    props = props or {}
    local titleBar = props.titleBar == true
    local sectionChildren = {
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            paddingHorizontal = titleBar and 10 or 0,
            paddingVertical = titleBar and 8 or 0,
            paddingBottom = titleBar and 8 or 8,
            backgroundColor = titleBar and Theme.headerSecondary or props.backgroundColor or Theme.surface,
            children = {
                Label(title, {
                    flexGrow = 1,
                    fontSize = titleBar and 14 or 13,
                    fontColor = titleBar and Theme.textOnDark or Theme.text,
                }),
                Label(rightText or code, {
                    fontSize = 10,
                    fontColor = titleBar and Theme.textOnDark or Theme.info,
                    textAlign = "right",
                }),
            },
        },
        Divider(props.accentColor or Theme.lineStrong),
    }
    for _, child in ipairs(children or {}) do
        table.insert(sectionChildren, child)
    end

    return UI.Panel {
        width = "100%",
        paddingTop = props.paddingTop or 14,
        paddingBottom = props.paddingBottom or 14,
        paddingHorizontal = props.paddingHorizontal or 14,
        gap = props.gap or 10,
        backgroundColor = props.backgroundColor or Theme.surface,
        borderLeftWidth = props.borderLeftWidth or 1,
        borderLeftColor = props.borderLeftColor or Theme.line,
        borderRightWidth = props.borderRightWidth or 1,
        borderRightColor = props.borderRightColor or Theme.line,
        borderBottomWidth = props.borderBottomWidth or 1,
        borderBottomColor = props.borderBottomColor or Theme.line,
        children = sectionChildren,
    }
end

local function FieldRow(label, value, valueColor)
    return UI.Panel {
        width = "100%",
        minHeight = 24,
        flexDirection = "row",
        alignItems = "flex-start",
        children = {
            Label(label, {
                width = "42%",
                fontSize = 10,
                fontColor = Theme.muted,
            }),
            Label(value, {
                width = "58%",
                fontSize = 12,
                fontColor = valueColor or Theme.text,
                textAlign = "right",
            }),
        },
    }
end

local function StatusText(value, mode)
    if mode == "HIGH_GOOD" then
        if value >= 70 then return "状态良好" end
        if value >= 45 then return "尚可使用" end
        return "未达建议"
    end
    if value >= 70 then return "偏高" end
    if value >= 45 then return "已成为背景" end
    return "基本平稳"
end

local function ContextText(value)
    if value >= 67 then return "较高" end
    if value >= 40 then return "中等" end
    return "较低"
end

local function PrimaryAction(text, onClick, disabled)
    return UI.Button {
        text = text,
        width = 190,
        height = 42,
        alignSelf = "flex-end",
        disabled = disabled or false,
        backgroundColor = disabled and Theme.surfaceMuted or Theme.header,
        hoverBackgroundColor = disabled and Theme.surfaceMuted or Theme.headerSecondary,
        pressedBackgroundColor = disabled and Theme.surfaceMuted or Theme.lineStrong,
        textColor = disabled and Theme.muted or Theme.textOnDark,
        borderWidth = 1,
        borderColor = disabled and Theme.line or Theme.accent,
        borderRadius = 2,
        fontSize = 12,
        onClick = onClick,
    }
end

local function BuildArchiveHeader(state)
    return UI.Panel {
        width = "100%",
        paddingHorizontal = 16,
        paddingTop = 14,
        paddingBottom = 12,
        backgroundColor = Theme.header,
        borderBottomWidth = 1,
        borderBottomColor = Theme.lineStrong,
        gap = 7,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                children = {
                    Label("LIFE ADMINISTRATION ARCHIVE", {
                        flexGrow = 1,
                        fontSize = 10,
                        fontColor = Theme.textOnDark,
                    }),
                    UI.Panel {
                        width = 64,
                        height = 28,
                        justifyContent = "center",
                        alignItems = "center",
                        borderWidth = 1,
                        borderColor = Theme.lineStrong,
                        backgroundColor = Theme.headerSecondary,
                        children = {
                            Label(string.format("%02d / %02d", state.time.month, state.time.year), {
                                fontSize = 10,
                                fontColor = Theme.textOnDark,
                            }),
                        },
                    },
                },
            },
            Label("人生运行管理系统", { fontSize = 21, fontColor = Theme.textOnDark }),
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                gap = 12,
                flexWrap = "wrap",
                children = {
                    Label(string.format("档案编号  01-%02d-%02d", state.time.year, state.time.month), {
                        fontSize = 10,
                        fontColor = Theme.textOnDark,
                    }),
                    Label("当前身份  " .. state.identity.displayName, {
                        fontSize = 10,
                        fontColor = Theme.textOnDark,
                    }),
                    Label("身体版本  1.0", { fontSize = 10, fontColor = Theme.textOnDark }),
                    Label("运行状态  正常但有限", { fontSize = 10, fontColor = { 169, 196, 174, 255 } }),
                },
            },
        },
    }
end

local function BuildPixelScenePanel()
    return UI.Panel {
        width = "100%",
        height = 132,
        backgroundColor = Theme.surfaceMuted,
        borderWidth = 2,
        borderColor = Theme.lineStrong,
        borderRadius = 2,
        overflow = "hidden",
        children = {
            UI.Panel {
                position = "absolute",
                top = 8,
                left = 8,
                width = 72,
                bottom = 28,
                backgroundColor = { 82, 103, 94, 255 },
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                children = {
                    UI.Panel { position = "absolute", left = 10, top = 12, width = 8, height = 64, backgroundColor = Theme.header },
                    UI.Panel { position = "absolute", left = 48, top = 12, width = 8, height = 64, backgroundColor = Theme.header },
                    UI.Panel { position = "absolute", left = 10, top = 22, width = 46, height = 5, backgroundColor = Theme.lineStrong },
                    UI.Panel { position = "absolute", left = 10, top = 50, width = 46, height = 5, backgroundColor = Theme.lineStrong },
                },
            },
            UI.Panel {
                position = "absolute",
                top = 8,
                left = 86,
                right = 8,
                bottom = 28,
                backgroundColor = { 160, 190, 188, 255 },
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                children = {
                    UI.Panel { position = "absolute", left = "32%", top = 0, width = 4, height = "100%", backgroundColor = Theme.lineStrong },
                    UI.Panel { position = "absolute", left = "66%", top = 0, width = 4, height = "100%", backgroundColor = Theme.lineStrong },
                    UI.Panel { position = "absolute", left = 0, right = 0, bottom = 0, height = 25, backgroundColor = { 104, 135, 124, 255 } },
                    UI.Panel { position = "absolute", left = 12, bottom = 25, width = 18, height = 31, backgroundColor = { 80, 112, 106, 255 } },
                    UI.Panel { position = "absolute", left = 36, bottom = 25, width = 26, height = 43, backgroundColor = { 101, 129, 122, 255 } },
                    UI.Panel { position = "absolute", right = 18, bottom = 25, width = 32, height = 38, backgroundColor = { 71, 105, 100, 255 } },
                    UI.Panel { position = "absolute", left = "48%", bottom = 11, width = 22, height = 31, backgroundColor = Theme.header },
                    UI.Panel { position = "absolute", left = "45%", bottom = 39, width = 28, height = 17, backgroundColor = { 31, 48, 43, 255 } },
                    UI.Panel { position = "absolute", left = "42%", bottom = 6, width = 40, height = 7, backgroundColor = Theme.lineStrong },
                },
            },
            UI.Panel {
                position = "absolute",
                left = 0,
                right = 0,
                bottom = 0,
                height = 26,
                justifyContent = "center",
                paddingHorizontal = 9,
                backgroundColor = Theme.header,
                children = {
                    Label("论文没有进展。肩部成果已通过肉眼评审。", {
                        fontSize = 10,
                        fontColor = Theme.textOnDark,
                    }),
                },
            },
        },
    }
end

local function PixelMeter(label, value, stateText)
    local filled = math.max(0, math.min(5, math.floor(value / 20 + 0.5)))
    local blocks = {}
    for index = 1, 5 do
        table.insert(blocks, UI.Panel {
            width = 17,
            height = 11,
            backgroundColor = index <= filled and Theme.header or Theme.background,
            borderWidth = 1,
            borderColor = Theme.line,
        })
    end
    return UI.Panel {
        width = "100%",
        minHeight = 28,
        flexDirection = "row",
        alignItems = "center",
        children = {
            Label(label, { width = 76, fontSize = 11, fontColor = Theme.muted }),
            UI.Panel { flexDirection = "row", gap = 3, children = blocks },
            Label(stateText, { flexGrow = 1, fontSize = 12, textAlign = "right" }),
        },
    }
end

local function BuildSetup(callbacks)
    local selectedWish = nil
    local statusLabel = Label("处理状态：尚未选择", { fontSize = 10, fontColor = Theme.muted })
    local submitButton = nil
    local rows = {}
    local rowRefs = {}

    local function SelectWish(wish, index)
        selectedWish = wish.id
        for rowIndex, ref in ipairs(rowRefs) do
            local selected = rowIndex == index
            ref.panel:SetStyle({
                backgroundColor = selected and Theme.headerSecondary or Theme.surface,
                borderColor = selected and Theme.lineStrong or Theme.line,
                borderLeftWidth = selected and 3 or 1,
                borderLeftColor = selected and Theme.accent or Theme.line,
            })
            ref.marker:SetText((selected and "▣ " or "□ ") .. string.format("%02d", rowIndex))
            ref.marker:SetStyle({ fontColor = selected and Theme.accent or Theme.info })
            ref.text:SetStyle({ fontColor = selected and Theme.textOnDark or Theme.text })
        end
        statusLabel:SetText("处理状态：已选择 " .. string.format("%02d", index))
        submitButton:SetDisabled(false)
        submitButton:SetStyle({
            backgroundColor = Theme.header,
            borderColor = Theme.accent,
            textColor = Theme.textOnDark,
        })
    end

    for index, wish in ipairs(Definitions.Wishes) do
        local marker = Label("□ " .. string.format("%02d", index), {
            width = 50,
            fontSize = 10,
            fontColor = Theme.info,
        })
        local row = UI.Panel {
            width = "100%",
            minHeight = 50,
            paddingHorizontal = 12,
            paddingVertical = 10,
            flexDirection = "row",
            alignItems = "center",
            backgroundColor = Theme.surface,
            borderWidth = 1,
            borderColor = Theme.line,
            borderRadius = 2,
            children = { marker },
            onClick = function(self)
                SelectWish(wish, index)
            end,
        }
        local wishText = Label(wish.label, { flexGrow = 1, fontSize = 14 })
        row:AddChild(wishText)
        table.insert(rows, row)
        table.insert(rowRefs, { panel = row, marker = marker, text = wishText })
    end

    submitButton = PrimaryAction("建立本人档案  →", function(self)
        if selectedWish then
            callbacks.onCreateGame(selectedWish)
        end
    end, true)

    local content = {
        Label("REGISTRATION / 01", { fontSize = 10, fontColor = Theme.info }),
        Label("新建本人档案", { fontSize = 21 }),
        Label("当前生活身份　研究生 / 博士生", { fontSize = 11, fontColor = Theme.muted }),
        Divider(Theme.lineStrong),
        Label("请登记最初愿望。该记录不会锁定后续路线。", {
            fontSize = 15,
            fontColor = Theme.text,
        }),
    }
    for _, row in ipairs(rows) do
        table.insert(content, row)
    end
    table.insert(content, statusLabel)
    table.insert(content, submitButton)
    table.insert(content, Label("本页面由系统自动生成。提交内容允许在后续生活中发生偏离。", {
        fontSize = 9,
        fontColor = Theme.disabled,
        textAlign = "right",
    }))

    return UI.Panel {
        width = "100%",
        height = "100%",
        backgroundColor = Theme.background,
        justifyContent = "center",
        alignItems = "center",
        padding = 16,
        children = {
            UI.Panel {
                width = "100%",
                maxWidth = 470,
                padding = 18,
                gap = 11,
                backgroundColor = Theme.surface,
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                borderRadius = 2,
                children = content,
            },
        },
    }
end

local function BuildMonthSummary(state, ledger)
    return ArchiveSection("MONTH STATUS", "本月系统状态", "AUTO", {
        PixelMeter("睡眠", ledger.context.sleepQuality, ContextText(ledger.context.sleepQuality)),
        PixelMeter("压力", state.visibleState.stress, StatusText(state.visibleState.stress, "PRESSURE")),
        PixelMeter("身体余量", state.visibleState.bodyReserve, StatusText(state.visibleState.bodyReserve, "HIGH_GOOD")),
        PixelMeter("训练惯性", math.max(0, math.min(100, 50 + state.tendencies.trainingStability * 4)), "维持"),
        Divider(Theme.line),
        FieldRow("健身房预计出现", string.format("%d ～ %d 次", ledger.trainingPreview.minimum, ledger.trainingPreview.maximum), Theme.info),
    }, { backgroundColor = Theme.surface, paddingTop = 10, paddingBottom = 12, titleBar = true })
end

local function BuildLogEntry(event, index, state)
    local dateText = string.format("%02d.%02d", state.time.month, math.min(28, 3 + index * 4))
    return UI.Panel {
        width = "100%",
        paddingLeft = 12,
        paddingVertical = 10,
        gap = 5,
        borderLeftWidth = 2,
        borderLeftColor = Theme.lineStrong,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 10,
                children = {
                    Label(dateText, { width = 46, fontSize = 10, fontColor = Theme.info }),
                    Label(event.title, { flexGrow = 1, fontSize = 14 }),
                    Label(event.status or "已归档", { fontSize = 10, fontColor = Theme.success }),
                },
            },
            UI.Panel {
                width = "100%",
                paddingLeft = 56,
                gap = 5,
                children = {
                    Label(event.body, { fontSize = 14, fontColor = Theme.text }),
                    event.handling and Label("处理意见：" .. event.handling, {
                        fontSize = 10,
                        fontColor = Theme.muted,
                    }) or UI.Box(0, 0),
                },
            },
        },
    }
end

local function BuildRecordedEvents(state, ledger)
    local entries = {}
    for index, event in ipairs(ledger.events) do
        table.insert(entries, BuildLogEntry(event, index, state))
        if index < #ledger.events then
            table.insert(entries, Divider(Theme.line))
        end
    end
    return ArchiveSection("REGISTERED", "已记录事项", string.format("%02d", #ledger.events), entries, {
        backgroundColor = Theme.background,
    })
end

local function BuildResponseSection(event, callbacks)
    local selectedChoiceId = nil
    local statusLabel = Label("处理状态：尚未提交", { fontSize = 10, fontColor = Theme.muted })
    local submitButton = nil
    local rows = {}
    local rowRefs = {}

    local function SelectChoice(choice, index)
        selectedChoiceId = choice.id
        for rowIndex, ref in ipairs(rowRefs) do
            local selected = rowIndex == index
            ref.panel:SetStyle({
                backgroundColor = selected and Theme.headerSecondary or Theme.surface,
                borderColor = selected and Theme.lineStrong or Theme.line,
                borderLeftWidth = selected and 3 or 1,
                borderLeftColor = selected and Theme.accent or Theme.line,
            })
            ref.marker:SetText((selected and "▣ " or "□ ") .. string.format("%02d", rowIndex))
            ref.marker:SetStyle({ fontColor = selected and Theme.accent or Theme.info })
            ref.text:SetStyle({ fontColor = selected and Theme.textOnDark or Theme.text })
        end
        statusLabel:SetText("处理状态：已选择 " .. string.format("%02d", index))
        submitButton:SetDisabled(false)
        submitButton:SetStyle({
            backgroundColor = Theme.header,
            borderColor = Theme.accent,
            textColor = Theme.textOnDark,
        })
    end

    for index, choice in ipairs(event.choices or {}) do
        local marker = Label("□ " .. string.format("%02d", index), {
            width = 50,
            fontSize = 10,
            fontColor = Theme.info,
        })
        local row = UI.Panel {
            width = "100%",
            minHeight = 50,
            paddingHorizontal = 12,
            paddingVertical = 10,
            flexDirection = "row",
            alignItems = "center",
            backgroundColor = Theme.surface,
            borderWidth = 1,
            borderColor = Theme.line,
            borderRadius = 2,
            children = { marker },
            onClick = function(self)
                SelectChoice(choice, index)
            end,
        }
        local choiceText = Label(choice.text, { flexGrow = 1, fontSize = 14 })
        row:AddChild(choiceText)
        table.insert(rows, row)
        table.insert(rowRefs, { panel = row, marker = marker, text = choiceText })
    end

    submitButton = PrimaryAction("提交处理意见  →", function(self)
        if selectedChoiceId then
            callbacks.onResolveMonth(selectedChoiceId)
        end
    end, true)

    local content = {
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            children = {
                UI.Panel {
                    width = 52,
                    minHeight = 72,
                    justifyContent = "center",
                    alignItems = "center",
                    borderRightWidth = 1,
                    borderRightColor = Theme.lineStrong,
                    children = {
                        Label("04", { fontSize = 18, fontColor = Theme.accent }),
                        Label("003", { fontSize = 10, fontColor = Theme.muted }),
                    },
                },
                UI.Panel {
                    flexGrow = 1,
                    paddingLeft = 13,
                    gap = 8,
                    children = {
                        Label(event.title, { fontSize = 17 }),
                        Label("林岚：今天来不来。", { fontSize = 14, fontColor = Theme.text }),
                        Label("你的腰今天也有一点不舒服。", { fontSize = 14, fontColor = Theme.muted }),
                    },
                },
            },
        },
        Label("处理意见，仅可提交一项：", { fontSize = 10, fontColor = Theme.muted }),
    }
    for _, row in ipairs(rows) do
        table.insert(content, row)
    end
    table.insert(content, UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        flexWrap = "wrap",
        gap = 8,
        children = {
            UI.Panel { flexGrow = 1, children = { statusLabel } },
            submitButton,
        },
    })

    return ArchiveSection("RESPONSE", "待本人处理", "RESPONSE 04-003", content, {
        backgroundColor = Theme.surface,
        borderLeftColor = Theme.accent,
        borderLeftWidth = 2,
        accentColor = Theme.accent,
        titleBar = true,
    })
end

local function BuildMonthReport(ledger, callbacks)
    local actual = ledger.training.actualVisits
    local reportRows = {
        Label(ledger.settlement.headline, { fontSize = 17 }),
        Label(ledger.settlement.detail, { fontSize = 13, fontColor = Theme.muted }),
        Divider(Theme.line),
        FieldRow("预计到店", string.format("%d ～ %d 次", ledger.trainingPreview.minimum, ledger.trainingPreview.maximum), Theme.disabled),
        FieldRow("修订后实际到店", tostring(actual) .. " 次", Theme.accent),
        FieldRow("有效训练", tostring(ledger.training.effectiveSessions) .. " 次"),
        FieldRow("错过窗口", tostring(ledger.training.missedWindows) .. " 次"),
    }
    if ledger.selectedChoiceText then
        table.insert(reportRows, FieldRow("本人回应", ledger.selectedChoiceText))
    end
    table.insert(reportRows, UI.Panel {
        alignSelf = "flex-start",
        paddingHorizontal = 9,
        paddingVertical = 5,
        borderWidth = 1,
        borderColor = Theme.success,
        borderRadius = 2,
        children = {
            Label("已归档", { fontSize = 9, fontColor = Theme.success }),
        },
    })
    table.insert(reportRows, PrimaryAction("归档并进入下月  →", function(self)
        callbacks.onNextMonth()
    end, false))

    return ArchiveSection("MONTH CLOSE", "月末统一结算", "ARCHIVED", reportRows, {
        backgroundColor = Theme.surface,
        borderLeftColor = Theme.success,
        borderLeftWidth = 2,
        accentColor = Theme.success,
    })
end

local function BuildAftermath(event, state)
    return ArchiveSection("OBSERVATION", "最近观察", "OBS-04-009", {
        BuildLogEntry(event, 1, state),
    }, { backgroundColor = Theme.background })
end

local function BuildMonthPage(state, callbacks)
    local ledger = state.currentLedger
    if not ledger then
        return {
            ArchiveSection("MONTH", "本月档案", "NOT GENERATED", {
                Label("月份数据尚未生成。", { fontSize = 14 }),
                PrimaryAction("生成本月档案  →", function(self)
                    callbacks.onPrepareMonth()
                end, false),
            }),
        }
    end

    local children = { BuildPixelScenePanel(), BuildMonthSummary(state, ledger) }
    if state.phase == "MONTH_ACTIVE" and ledger.responseEvent then
        table.insert(children, BuildResponseSection(ledger.responseEvent, callbacks))
    elseif state.phase == "MONTH_ACTIVE" then
        table.insert(children, ArchiveSection("MONTH", "本月处理", "NO RESPONSE REQUIRED", {
            Label("本月没有向本人征求重大意见。", { fontSize = 14 }),
            PrimaryAction("完成本月归档  →", function(self)
                callbacks.onResolveMonth(nil)
            end, false),
        }))
    end
    table.insert(children, BuildRecordedEvents(state, ledger))
    if state.phase == "MONTH_REPORT" and ledger.settlement then
        table.insert(children, BuildMonthReport(ledger, callbacks))
        table.insert(children, BuildAftermath(ledger.aftermath, state))
    end
    return children
end

local function BuildLocationsPage(state)
    local entries = {
        Label("地点不是行动地图，而是本月生活的不同部门。", {
            fontSize = 12,
            fontColor = Theme.muted,
        }),
    }
    for index, location in ipairs(Definitions.Locations) do
        local detail = location.description
        if location.id == "GYM" and state.currentLedger and state.currentLedger.training then
            detail = detail .. "　本月已出现 " .. tostring(state.currentLedger.training.actualVisits) .. " 次。"
        elseif location.id == "GYM" and state.currentLedger then
            detail = detail .. string.format("　预计出现 %d ～ %d 次。", state.currentLedger.trainingPreview.minimum, state.currentLedger.trainingPreview.maximum)
        end
        table.insert(entries, UI.Panel {
            width = "100%",
            paddingVertical = 12,
            paddingLeft = 11,
            gap = 5,
            borderLeftWidth = 2,
            borderLeftColor = index == 2 and Theme.success or Theme.lineStrong,
            children = {
                UI.Panel {
                    width = "100%",
                    flexDirection = "row",
                    children = {
                        Label(string.format("%02d  %s", index, location.name), { flexGrow = 1, fontSize = 15 }),
                        Label(location.baseStatus, { fontSize = 10, fontColor = Theme.success }),
                    },
                },
                Label(detail, { fontSize = 13, fontColor = Theme.muted }),
            },
        })
        if index < #Definitions.Locations then
            table.insert(entries, Divider(Theme.line))
        end
    end
    return {
        ArchiveSection("LOCATION INDEX", "本月可用地点", string.format("%02d ENTRIES", #Definitions.Locations), entries, {
            backgroundColor = Theme.background,
        }),
    }
end

local function BodyDescription(state)
    if state.body.bodyDebt >= 6 then return "身体技术债已有明确记录。" end
    if state.visibleState.bodyReserve < 45 then return "身体已开始提交较频繁的意见。" end
    return "身体目前基本配合，但不承诺长期维持。"
end

local function BuildProfilePage(state)
    local relation = state.npcRelations.lin_lan
    local wish = Definitions.WishLabels[state.initialWish] or "未登记"
    local experiences = {}
    for text, present in pairs(relation.sharedExperiences) do
        if present then
            table.insert(experiences, Label("· " .. text, { fontSize = 12, fontColor = Theme.muted }))
        end
    end
    if #experiences == 0 then
        table.insert(experiences, Label("· 暂无需要单独归档的共同经历", { fontSize = 12, fontColor = Theme.muted }))
    end

    local personalRows = {
        FieldRow("当前生活身份", state.identity.displayName),
        FieldRow("最初愿望", wish),
        FieldRow("当前阶段身份", "尚未完成年度鉴定", Theme.disabled),
        Divider(Theme.line),
        Label("身体状态", { fontSize = 10, fontColor = Theme.info }),
        Label(BodyDescription(state), { fontSize = 14 }),
        FieldRow("精力", StatusText(state.visibleState.energy, "HIGH_GOOD")),
        FieldRow("压力", StatusText(state.visibleState.stress, "PRESSURE")),
        FieldRow("身体余量", StatusText(state.visibleState.bodyReserve, "HIGH_GOOD")),
    }

    local npcRows = {
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            children = {
                UI.Panel {
                    width = 44,
                    height = 44,
                    justifyContent = "center",
                    alignItems = "center",
                    borderWidth = 1,
                    borderColor = Theme.lineStrong,
                    children = { Label("▣", { fontSize = 18, fontColor = Theme.info }) },
                },
                UI.Panel {
                    flexGrow = 1,
                    paddingLeft = 11,
                    children = {
                        Label("林岚", { fontSize = 16 }),
                        Label("本馆低频发言账户", { fontSize = 10, fontColor = Theme.muted }),
                    },
                },
            },
        },
        FieldRow("通常出现", "周三、周六"),
        FieldRow("当前关系", relation.stage == "ACQUAINTED" and "熟悉" or "眼熟"),
        Label("最近观察：" .. relation.currentState, { fontSize = 13 }),
        Label("共同记录", { fontSize = 10, fontColor = Theme.info }),
    }
    for _, experience in ipairs(experiences) do
        table.insert(npcRows, experience)
    end

    return {
        ArchiveSection("PERSONAL FILE", "本人档案", "VERSION 1.0", personalRows, {
            backgroundColor = Theme.background,
        }),
        ArchiveSection("NPC FILE", "人物档案", "NPC-001", npcRows, {
            backgroundColor = Theme.background,
        }),
        ArchiveSection("ARCHIVE", "人生记录", string.format("%02d MONTHS", #state.history), {
            Label("已归档月份：" .. tostring(#state.history), { fontSize = 14 }),
            Label(#state.history >= 3
                and "系统已获得足够记录，可以确认生活确实在持续发生。"
                or "继续推进月份后，更多记录将在此出现。", {
                fontSize = 12,
                fontColor = Theme.muted,
            }),
        }, { backgroundColor = Theme.background }),
    }
end

local function BuildArchiveNavigation(state, callbacks)
    local pages = {
        { id = "MONTH", number = "01", label = "本月" },
        { id = "LOCATIONS", number = "02", label = "地点" },
        { id = "PROFILE", number = "03", label = "本人" },
    }
    local children = {}
    for _, page in ipairs(pages) do
        local active = state.currentPage == page.id
        table.insert(children, UI.Panel {
            flexGrow = 1,
            height = 48,
            justifyContent = "center",
            alignItems = "center",
            borderTopWidth = active and 2 or 1,
            borderTopColor = active and Theme.accent or Theme.line,
            backgroundColor = active and Theme.header or Theme.background,
            children = {
                Label(page.number .. "  " .. page.label, {
                    fontSize = 11,
                    fontColor = active and Theme.textOnDark or Theme.muted,
                }),
            },
            onClick = function(self)
                callbacks.onNavigate(page.id)
            end,
        })
    end
    return UI.Panel {
        width = "100%",
        height = 56,
        paddingHorizontal = 10,
        flexDirection = "row",
        backgroundColor = Theme.background,
        borderTopWidth = 1,
        borderTopColor = Theme.lineStrong,
        children = children,
    }
end

function AppView.Build(state, callbacks)
    if not state or not state.initialized then
        return BuildSetup(callbacks)
    end

    local pageChildren = nil
    if state.currentPage == "LOCATIONS" then
        pageChildren = BuildLocationsPage(state)
    elseif state.currentPage == "PROFILE" then
        pageChildren = BuildProfilePage(state)
    else
        pageChildren = BuildMonthPage(state, callbacks)
    end
    table.insert(pageChildren, Label("本页面由系统自动生成。部分事实未经本人批准。", {
        fontSize = 9,
        fontColor = Theme.disabled,
        textAlign = "right",
        marginTop = 6,
        marginBottom = 10,
    }))

    return UI.Panel {
        width = "100%",
        height = "100%",
        backgroundColor = Theme.background,
        children = {
            UI.SafeAreaView {
                width = "100%",
                height = "100%",
                nativeMenuInset = true,
                flexDirection = "column",
                children = {
                    BuildArchiveHeader(state),
                    UI.ScrollView {
                        width = "100%",
                        flexGrow = 1,
                        flexBasis = 0,
                        scrollY = true,
                        showScrollbar = false,
                        children = {
                            UI.Panel {
                                width = "100%",
                                maxWidth = 560,
                                alignSelf = "center",
                                paddingHorizontal = 12,
                                paddingTop = 10,
                                gap = 10,
                                children = pageChildren,
                            },
                        },
                    },
                    BuildArchiveNavigation(state, callbacks),
                },
            },
        },
    }
end

return AppView
