local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local ProfileComponents = require("ui.ProfileComponents")
local EconomySystem = require("simulation.EconomySystem")
local EconomyData = require("data.EconomyData")
local ProfileTitlesSection = require("ui.ProfileTitlesSection")
local PixelIcon = require("ui.PixelIcon")
local MoneyDisplay = require("ui.MoneyDisplay")

local ProfileHistory = {}

local function Label(text, props)
    props = props or {}; props.text = text; props.fontColor = props.fontColor or Theme.text
    return UI.Label(props)
end

local function AbsoluteMonth(year, month)
    return ((year or 1) - 1) * 12 + (month or 1)
end

local function MonthLabel(absoluteMonth)
    absoluteMonth = math.max(1, absoluteMonth or 1)
    return string.format("第%d年%02d月", math.floor((absoluteMonth - 1) / 12) + 1,
        ((absoluteMonth - 1) % 12) + 1)
end

local function Add(groups, entry)
    groups[entry.absoluteMonth] = groups[entry.absoluteMonth] or {}
    table.insert(groups[entry.absoluteMonth], entry)
end

local function ImportantPurchase(item)
    return item and item.shopType == "self_help"
        and (item.category == "TRAINING" or item.category == "MAINTENANCE")
end

local function MedicalLabel(sourceId)
    sourceId = tostring(sourceId or ""):lower()
    if sourceId:find("hospital", 1, true) or sourceId:find("treatment", 1, true)
        or sourceId:find("dental", 1, true) or sourceId:find("prosthesis", 1, true) then
        return "医疗"
    end
    if sourceId:find("rehab", 1, true) or sourceId:find("massage", 1, true) then
        return "身体维护"
    end
    return nil
end

local function Collect(state)
    local groups = {}
    local economy = EconomySystem.Ensure(state)
    for _, ledger in ipairs(state.history or {}) do
        local absoluteMonth = ledger.absoluteMonth or AbsoluteMonth(ledger.year, ledger.month)
        local archive = ledger.archiveSummary or {
            ledger.settlement and ledger.settlement.headline or "月份已完成归档。",
            ledger.settlement and ledger.settlement.detail or nil,
        }
        Add(groups, { absoluteMonth = absoluteMonth, type = "月度", title = archive[1],
            detail = archive[2], priority = 10 })
        local event = ledger.responseEvent
        local eventCategory = event and tostring(event.category or ""):lower() or ""
        local eventSource = event and tostring(event.source or ""):lower() or ""
        if event and (eventCategory == "career" or eventSource == "career") then
            Add(groups, { absoluteMonth = absoluteMonth, type = "职业",
                title = event.title or "职业状态发生变化", detail = event.description, priority = 40 })
        elseif event and (eventCategory == "npc" or eventSource == "npc") then
            Add(groups, { absoluteMonth = absoluteMonth, type = "关系",
                title = event.title or "关系留下了一条记录", detail = event.description, priority = 35 })
        elseif event and event.title and (eventCategory == "forced_decision"
            or eventSource == "life" or eventSource == "body") then
            Add(groups, { absoluteMonth = absoluteMonth, type = "重大事件",
                title = event.title, detail = event.description, priority = 45 })
        end
        -- Read-only compatibility for records from the retired training-project demo.
        local project = ledger.trainingProject
        if project and project.id then
            local detail = project.completed
                and ((project.endingTitle or "课题完成") .. "：" .. (project.endingText or ""))
                or (project.statusText or "本月训练已进入课题记录。")
            Add(groups, { absoluteMonth = absoluteMonth, type = "训练课题",
                title = "《" .. (project.title or "训练课题") .. "》"
                    .. (project.phaseTitle and (" · " .. project.phaseTitle) or ""),
                detail = detail, priority = 38 })
        end
        for _, change in ipairs(ledger.importantMoneyChanges or ledger.moneyChanges or {}) do
            local kind = change.delta and change.delta < 0 and MedicalLabel(change.sourceId) or nil
            if kind then
                Add(groups, { absoluteMonth = absoluteMonth, type = kind,
                    title = kind == "医疗" and "完成了一次医疗处理" or "完成了一次身体维护",
                    detail = "该处理已经进入身体与财务记录。", amount = change.delta,
                    sourceId = change.sourceId, priority = 30 })
            end
        end
    end
    for _, purchase in ipairs(economy.purchaseHistory or {}) do
        local item = EconomyData.StoreById[purchase.itemId]
        if ImportantPurchase(item) then
            Add(groups, { absoluteMonth = purchase.absoluteMonth or 1, type = "身体维护",
                title = "购买「" .. (item.name or purchase.itemId) .. "」",
                detail = item.effectText, amount = -(purchase.price or 0), priority = 25 })
        end
    end
    for _, title in ipairs(ProfileTitlesSection.Collect(state)) do
        Add(groups, { absoluteMonth = title.year and AbsoluteMonth(title.year, title.month) or 1,
            type = "重大事件", title = "获得称号「" .. title.name .. "」",
            detail = title.description, priority = 50 })
    end
    for _, record in pairs(state.jingTaiSystem and state.jingTaiSystem.records or {}) do
        Add(groups, { absoluteMonth = record.acquiredMonth or 1, type = "重大事件",
            title = record.id == "alive_photo" and "一张没有用途的照片" or "永久记录",
            detail = record.text, priority = 50 })
    end
    return groups
end

local TAG_COLORS = {
    ["月度"] = Theme.success, ["身体维护"] = Theme.accentDark,
    ["医疗"] = Theme.info, ["职业"] = Theme.lineStrong,
    ["关系"] = Theme.accent, ["训练课题"] = Theme.success,
    ["重大事件"] = Theme.danger,
}

-- 年内时间轴只需要轻微区分条目，避免分隔线压过日期和正文。
local TIMELINE_LINE_LIGHT = { 194, 209, 199, 105 }

local function Entry(entry)
    local accent = TAG_COLORS[entry.type] or Theme.lineStrong
    local children = {
        UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
            children = {
                UI.Panel { paddingHorizontal = 6, paddingVertical = 2,
                    borderWidth = 1, borderColor = accent, backgroundColor = Theme.backgroundSecondary,
                    children = { Label(entry.type, { fontSize = 8, fontColor = accent }) } },
                Label(entry.title, { flexGrow = 1, minWidth = 0, fontSize = 11,
                    fontWeight = "bold", whiteSpace = "normal", maxLines = 2 }),
                entry.amount and MoneyDisplay.Amount(math.abs(entry.amount), {
                    fontSize = 8, iconSize = 11, fontColor = entry.amount < 0 and Theme.danger or Theme.success,
                    label = entry.amount < 0 and "-" or "+",
                    labelColor = entry.amount < 0 and Theme.danger or Theme.success,
                }) or nil,
            } },
    }
    if entry.detail and entry.detail ~= "" then
        table.insert(children, Label(entry.detail, { width = "100%", fontSize = 8,
            fontColor = Theme.muted, whiteSpace = "normal", wordBreak = "break-word" }))
    end
    return UI.Panel { width = "100%", paddingLeft = 11, paddingVertical = 8, gap = 5,
        borderLeftWidth = 2, borderLeftColor = accent, children = children }
end

function ProfileHistory.Build(state)
    local groups = Collect(state)
    local months = {}
    local total = 0
    for month, entries in pairs(groups) do
        table.insert(months, month); total = total + #entries
        table.sort(entries, function(a, b) return a.priority > b.priority end)
    end
    table.sort(months, function(a, b) return a > b end)
    if total == 0 then
        return ProfileComponents.ModuleCard("人生记录", "暂无", {
            Label("尚未形成值得归档的人生记录。", {
                width = "100%", paddingVertical = 20, textAlign = "center",
                fontSize = 11, fontColor = Theme.muted,
            }),
        })
    end
    local children = {
        UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", children = {
            Label("人生记录", { flexGrow = 1, fontSize = 14, fontWeight = "bold" }),
            Label(string.format("共 %d 条", total), { fontSize = 9, fontColor = Theme.muted }),
        } },
    }
    for _, month in ipairs(months) do
        table.insert(children, UI.Panel { width = "100%", marginTop = 5,
            flexDirection = "row", alignItems = "center", gap = 7, children = {
                PixelIcon.Build(PixelIcon.Paths.clock, 14),
                Label(MonthLabel(month), { width = 104, flexShrink = 0,
                    fontSize = 11, fontWeight = "bold",
                    whiteSpace = "nowrap", wordBreak = "normal" }),
                UI.Divider { flexGrow = 1, thickness = 1, color = TIMELINE_LINE_LIGHT },
            } })
        local monthEntries = groups[month]
        for index, entry in ipairs(monthEntries) do
            table.insert(children, Entry(entry))
            if index < #monthEntries then
                table.insert(children, UI.Divider {
                    thickness = 1, color = TIMELINE_LINE_LIGHT, spacing = 0,
                })
            end
        end
    end
    return UI.Panel { width = "100%", gap = 6, children = children }
end

return ProfileHistory
