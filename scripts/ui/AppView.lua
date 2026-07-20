local UI = require("urhox-libs/UI")
local Definitions = require("data.Definitions")
local Theme = require("ui.Theme")

local AppView = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 13
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function Card(children, props)
    props = props or {}
    props.width = props.width or "100%"
    props.padding = props.padding or 14
    props.gap = props.gap or 9
    props.backgroundColor = props.backgroundColor or Theme.surface
    props.borderWidth = props.borderWidth or 1
    props.borderColor = props.borderColor or Theme.border
    props.borderRadius = props.borderRadius or 3
    props.children = children
    return UI.Panel(props)
end

local function SectionTitle(code, title)
    local setupChildren = {
        Label("SYS-REG-001", { fontSize = 10, fontColor = Theme.blue }),
        Label("人生运行管理系统", { fontSize = 22 }),
        Label("新建本人档案", { fontSize = 14, fontColor = Theme.muted }),
        UI.Divider { thickness = 1, color = Theme.border, spacing = 3 },
        MetricRow("当前生活身份", "研究生 / 博士生"),
        Label("请登记最初愿望。该记录不会锁定后续路线。", {
            fontSize = 12,
            fontColor = Theme.muted,
        }),
    }
    for _, button in ipairs(wishButtons) do
        table.insert(setupChildren, button)
    end
    table.insert(setupChildren, statusLabel)
    table.insert(setupChildren, confirmButton)

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        gap = 8,
        children = {
            Label(code, { fontSize = 10, fontColor = Theme.blue }),
            Label(title, { fontSize = 15 }),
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

local function ContextText(value, inverse)
    if inverse then
        if value >= 67 then return "较差" end
        if value >= 40 then return "不稳定" end
        return "尚可"
    end
    if value >= 67 then return "较高" end
    if value >= 40 then return "中等" end
    return "较低"
end

local function MetricRow(name, value, color)
    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        children = {
            Label(name, { width = "58%", fontColor = Theme.muted }),
            Label(value, { width = "42%", fontColor = color or Theme.text, textAlign = "right" }),
        },
    }
end

local function BuildHeader(state)
    return UI.Panel {
        width = "100%",
        paddingHorizontal = 16,
        paddingVertical = 12,
        backgroundColor = Theme.surface,
        borderBottomWidth = 1,
        borderBottomColor = Theme.border,
        gap = 4,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                children = {
                    Label("人生运行管理系统", { flexGrow = 1, fontSize = 17 }),
                    Label(string.format("%02d月", state.time.month), { fontSize = 12, fontColor = Theme.blue }),
                },
            },
            Label("当前身份：" .. state.identity.displayName .. "　身体版本：1.0", {
                fontSize = 11,
                fontColor = Theme.muted,
            }),
        },
    }
end

local function EventCard(event, index)
    local prefix = event.kind == "AFTERMATH" and "OBS" or "LIFE"
    return Card({
        Label(string.format("%s-%02d-%03d", prefix, event.kind == "AFTERMATH" and 9 or 4, index), {
            fontSize = 10,
            fontColor = Theme.blue,
        }),
        Label("事项：" .. event.title, { fontSize = 14 }),
        Label(event.body, { fontSize = 13, fontColor = Theme.text }),
        UI.Divider { thickness = 1, color = Theme.border, spacing = 2 },
        Label("状态：" .. (event.status or "已归档"), { fontSize = 11, fontColor = Theme.green }),
        event.handling and Label("处理意见：" .. event.handling, { fontSize = 11, fontColor = Theme.muted }) or nil,
    })
end

local function BuildNavigation(state, callbacks)
    local pages = {
        { id = "MONTH", label = "本月" },
        { id = "LOCATIONS", label = "地点" },
        { id = "PROFILE", label = "本人" },
    }
    local children = {}
    for _, page in ipairs(pages) do
        local active = state.currentPage == page.id
        table.insert(children, UI.Button {
            text = page.label,
            flexGrow = 1,
            height = 44,
            backgroundColor = active and Theme.surfaceRaised or Theme.surface,
            textColor = active and Theme.text or Theme.muted,
            borderWidth = active and 1 or 0,
            borderColor = active and Theme.blue or Theme.surface,
            borderRadius = 2,
            onClick = function(self)
                callbacks.onNavigate(page.id)
            end,
        })
    end

    return UI.Panel {
        width = "100%",
        height = 58,
        padding = 7,
        gap = 6,
        flexDirection = "row",
        backgroundColor = Theme.surface,
        borderTopWidth = 1,
        borderTopColor = Theme.border,
        children = children,
    }
end

local function BuildSetup(callbacks)
    local selectedWish = nil
    local confirmButton = nil
    local statusLabel = nil
    local wishButtons = {}

    for _, wish in ipairs(Definitions.Wishes) do
        local button = UI.Button {
            text = wish.label,
            width = "100%",
            variant = "secondary",
            onClick = function(self)
                selectedWish = wish.id
                statusLabel:SetText("已登记：" .. wish.label)
                confirmButton:SetDisabled(false)
            end,
        }
        table.insert(wishButtons, button)
    end

    statusLabel = Label("尚未提交最初愿望", { fontSize = 11, fontColor = Theme.muted })
    confirmButton = UI.Button {
        text = "确认并建立本人档案",
        width = "100%",
        variant = "primary",
        disabled = true,
        onClick = function(self)
            if selectedWish then
                callbacks.onCreateGame(selectedWish)
            end
        end,
    }

    return UI.Panel {
        width = "100%",
        height = "100%",
        backgroundColor = Theme.background,
        justifyContent = "center",
        alignItems = "center",
        padding = 18,
        children = {
            Card(setupChildren, { maxWidth = 430, padding = 20, gap = 11 }),
        },
    }
end


local function BuildResponseCard(event, callbacks)
    local selectedChoiceId = nil
    local selectedLabel = nil
    local submitButton = nil
    local children = {
        Label("RESPONSE-04-003", { fontSize = 10, fontColor = Theme.orange }),
        Label("事项：" .. event.title, { fontSize = 14 }),
        Label(event.body),
        Label("请提交处理意见：", { fontSize = 11, fontColor = Theme.muted }),
    }

    selectedLabel = Label("未选择", { fontSize = 11, fontColor = Theme.muted })
    for _, choice in ipairs(event.choices or {}) do
        table.insert(children, UI.Button {
            text = choice.text,
            width = "100%",
            variant = "secondary",
            onClick = function(self)
                selectedChoiceId = choice.id
                selectedLabel:SetText("已选：" .. choice.text)
                submitButton:SetDisabled(false)
            end,
        })
    end

    submitButton = UI.Button {
        text = "确认提交",
        width = "100%",
        variant = "primary",
        disabled = true,
        onClick = function(self)
            if selectedChoiceId then
                callbacks.onResolveMonth(selectedChoiceId)
            end
        end,
    }
    table.insert(children, selectedLabel)
    table.insert(children, submitButton)
    return Card(children, { borderColor = Theme.orange })
end

local function BuildMonthPage(state, callbacks)
    local ledger = state.currentLedger
    local children = {}

    if not ledger then
        table.insert(children, Card({
            Label("月份数据尚未生成。"),
            UI.Button {
                text = "生成本月档案",
                variant = "primary",
                onClick = function(self) callbacks.onPrepareMonth() end,
            },
        }))
        return children
    end

    table.insert(children, Card({
        SectionTitle("MONTH-STATUS", "本月运行情况"),
        MetricRow("工作负荷", ContextText(ledger.context.workload, false), Theme.orange),
        MetricRow("日程稳定性", ContextText(ledger.context.scheduleStability, false)),
        MetricRow("睡眠情况", ContextText(ledger.context.sleepQuality, false)),
        MetricRow("身体配合度", StatusText(state.visibleState.bodyReserve, "HIGH_GOOD")),
        MetricRow("健身房预计出现", string.format("%d～%d 次", ledger.trainingPreview.minimum, ledger.trainingPreview.maximum), Theme.blue),
    }))

    table.insert(children, SectionTitle("REGISTERED", "本月已发生事项"))
    for index, event in ipairs(ledger.events) do
        table.insert(children, EventCard(event, index))
    end

    if state.phase == "MONTH_ACTIVE" and ledger.responseEvent then
        table.insert(children, SectionTitle("PENDING", "待本人处理"))
        table.insert(children, BuildResponseCard(ledger.responseEvent, callbacks))
    elseif state.phase == "MONTH_ACTIVE" then
        table.insert(children, UI.Button {
            text = "完成本月归档",
            width = "100%",
            variant = "primary",
            onClick = function(self) callbacks.onResolveMonth(nil) end,
        })
    end

    if state.phase == "MONTH_REPORT" and ledger.settlement then
        table.insert(children, SectionTitle("MONTH-CLOSE", "月末统一结算"))
        table.insert(children, Card({
            Label(ledger.settlement.headline, { fontSize = 16 }),
            Label(ledger.settlement.detail, { fontColor = Theme.muted }),
            UI.Divider { thickness = 1, color = Theme.border, spacing = 2 },
            MetricRow("实际到店", tostring(ledger.training.actualVisits) .. " 次"),
            MetricRow("有效训练", tostring(ledger.training.effectiveSessions) .. " 次"),
            MetricRow("错过窗口", tostring(ledger.training.missedWindows) .. " 次"),
            ledger.selectedChoiceText and MetricRow("本人回应", ledger.selectedChoiceText) or nil,
        }, { borderColor = Theme.gold }))

        table.insert(children, EventCard(ledger.aftermath, 1))
        table.insert(children, UI.Button {
            text = "归档并进入下月",
            width = "100%",
            variant = "primary",
            onClick = function(self) callbacks.onNextMonth() end,
        })
    end

    return children
end

local function BuildLocationsPage(state)
    local children = {
        SectionTitle("LOCATIONS", "本月可用地点"),
        Label("地点不是行动地图，而是本月生活的不同部门。", {
            fontSize = 11,
            fontColor = Theme.muted,
        }),
    }

    for _, location in ipairs(Definitions.Locations) do
        local detail = location.description
        if location.id == "GYM" and state.currentLedger and state.currentLedger.training then
            detail = detail .. "　本月已出现 " .. tostring(state.currentLedger.training.actualVisits) .. " 次。"
        elseif location.id == "GYM" and state.currentLedger then
            detail = detail .. string.format("　预计出现 %d～%d 次。", state.currentLedger.trainingPreview.minimum, state.currentLedger.trainingPreview.maximum)
        end

        table.insert(children, Card({
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                children = {
                    Label(location.symbol .. " " .. location.name, { flexGrow = 1, fontSize = 15 }),
                    Label(location.baseStatus, { fontSize = 11, fontColor = Theme.green }),
                },
            },
            Label(detail, { fontSize = 12, fontColor = Theme.muted }),
        }))
    end

    return children
end

local function BodyDescription(state)
    if state.body.bodyDebt >= 6 then
        return "身体技术债已有明确记录。"
    elseif state.visibleState.bodyReserve < 45 then
        return "身体已开始提交较频繁的意见。"
    end
    return "身体目前基本配合，但不承诺长期维持。"
end

local function BuildProfilePage(state)
    local wish = Definitions.WishLabels[state.initialWish] or "未登记"
    local relation = state.npcRelations.lin_lan
    local experienceChildren = {}
    for text, present in pairs(relation.sharedExperiences) do
        if present then
            table.insert(experienceChildren, Label("· " .. text, { fontSize = 11, fontColor = Theme.muted }))
        end
    end
    if #experienceChildren == 0 then
        table.insert(experienceChildren, Label("· 暂无需要单独归档的共同经历", { fontSize = 11, fontColor = Theme.muted }))
    end

    return {
        SectionTitle("PERSONAL-FILE", "本人档案"),
        Card({
            MetricRow("当前生活身份", state.identity.displayName),
            MetricRow("最初愿望", wish),
            MetricRow("当前阶段身份", "尚未完成年度鉴定"),
            UI.Divider { thickness = 1, color = Theme.border, spacing = 2 },
            Label("身体状态", { fontSize = 11, fontColor = Theme.blue }),
            Label(BodyDescription(state)),
            MetricRow("精力", StatusText(state.visibleState.energy, "HIGH_GOOD")),
            MetricRow("压力", StatusText(state.visibleState.stress, "PRESSURE")),
            MetricRow("身体余量", StatusText(state.visibleState.bodyReserve, "HIGH_GOOD")),
        }),
        SectionTitle("NPC-FILE", "人物档案"),
        Card({
            Label("▣ 林岚", { fontSize = 16 }),
            Label("档案称号：本馆低频发言账户", { fontSize = 11, fontColor = Theme.muted }),
            MetricRow("通常出现", "周三、周六"),
            MetricRow("当前关系", relation.stage == "ACQUAINTED" and "熟悉" or "眼熟"),
            Label("最近观察：" .. relation.currentState, { fontSize = 12 }),
            Label("共同记录", { fontSize = 11, fontColor = Theme.blue }),
            table.unpack(experienceChildren),
        }),
        SectionTitle("ARCHIVE", "人生记录"),
        Card({
            Label("已归档月份：" .. tostring(#state.history), { fontSize = 13 }),
            Label(#state.history >= 3
                and "系统已获得足够记录，可以确认生活确实在持续发生。"
                or "继续推进月份后，更多记录将在此出现。", {
                fontSize = 12,
                fontColor = Theme.muted,
            }),
        }),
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
                    BuildHeader(state),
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
                                padding = 14,
                                gap = 12,
                                children = pageChildren,
                            },
                        },
                    },
                    BuildNavigation(state, callbacks),
                },
            },
        },
    }
end

return AppView
