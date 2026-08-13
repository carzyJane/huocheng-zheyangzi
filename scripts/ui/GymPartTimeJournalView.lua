local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")
local Components = require("ui.GymPartTimeComponents")
local Data = require("data.GymPartTimeData")

local JournalView = {}
local Label = Components.Label

local function Icon(name, size, muted)
    local props = muted and { opacity = 0.28 } or nil
    return PixelIcon.Build(PixelIcon.Paths[name] or PixelIcon.Paths.clip, size or 24, props)
end

local function EntryArtwork(entry, width, height)
    if entry and entry.journalImage then
        return UI.Panel { width = width, height = height, flexShrink = 0,
            backgroundImage = entry.journalImage, backgroundFit = "contain",
            backgroundRepeat = "no-repeat", backgroundPosition = "center",
            pointerEvents = "none" }
    end
    return Icon(entry and entry.icon, math.min(width, height), false)
end

local function CategoryArtwork(category, width, height)
    if category and category.categoryImage then
        return UI.Panel { width = width, height = height, flexShrink = 0,
            backgroundImage = category.categoryImage, backgroundFit = "contain",
            backgroundRepeat = "no-repeat", backgroundPosition = "center",
            pointerEvents = "none" }
    end
    return Icon(category and category.icon, math.min(width, height))
end

local function Progress(value, maximum, width)
    return UI.ProgressBar { width = width or "100%", height = 9,
        value = value or 0, max = math.max(1, maximum or 1), showLabel = false,
        fillColor = Theme.accent, backgroundColor = Theme.surfaceMuted,
        borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 6 }
end

local function FlexibleProgress(value, maximum)
    return UI.ProgressBar { flexGrow = 1, minWidth = 0, height = 9,
        value = value or 0, max = math.max(1, maximum or 1), showLabel = false,
        fillColor = Theme.accent, backgroundColor = Theme.surfaceMuted,
        borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 6 }
end

local function Header(title, progressText, onBack)
    return UI.Panel { width = "100%", height = 42, flexShrink = 0,
        paddingHorizontal = 10, flexDirection = "row", alignItems = "center",
        borderBottomWidth = 1, borderBottomColor = Theme.line,
        children = {
            Label(title, {
                flexGrow = 1, minWidth = 0, height = 24, verticalAlign = "middle",
                fontSize = 13, fontWeight = "bold", fontColor = Theme.muted }),
            Label(progressText, { width = 72, height = 24, flexShrink = 0,
                textAlign = "right", verticalAlign = "middle", fontSize = 13,
                fontWeight = "bold", fontColor = Theme.accentDark,
                whiteSpace = "nowrap", wordBreak = "normal" }),
        } }
end

local function NextReward(categoryId, current)
    return Data.NextReward(categoryId, current)
end

local function RewardSummary(reward, current)
    if not reward then return "本分类奖励已全部生效" end
    return string.format("%d / %d · %s\n%s", current or 0,
        reward.threshold or 0, reward.name, reward.description)
end

local function CategoryEntries(categoryId)
    local entries = {}
    for _, entry in ipairs(Data.JournalEntries or {}) do
        if entry.category == categoryId then table.insert(entries, entry) end
    end
    return entries
end

local function RecordInfo(record)
    if type(record) ~= "table" then return 1, 1, 1 end
    local year = record.firstYear or 1
    local month = record.firstMonth
    if not month and type(record.monthKey) == "string" then
        year, month = record.monthKey:match("^(%d+)%-(%d+)$")
    end
    return tonumber(year) or 1, tonumber(month) or 1, math.max(1, record.encounterCount or 1)
end

function JournalView.BuildOverview(status, callbacks)
    callbacks = callbacks or {}
    local root = UI.Panel { width = "100%", minHeight = 520,
        paddingHorizontal = 12, paddingTop = 10, paddingBottom = 16, flexShrink = 0,
        gap = 14, backgroundColor = Theme.surface }
    root:AddChild(Label("在这里待久了，什么都见得到。", {
        width = "100%", paddingHorizontal = 4, fontSize = 13,
        lineHeight = 1.5, fontColor = Theme.text }))
    root:AddChild(UI.Panel { width = "100%", height = 60, flexShrink = 0,
        paddingHorizontal = 14, flexDirection = "row", alignItems = "center", gap = 12,
        backgroundColor = Theme.surfaceRaised, borderWidth = 1,
        borderColor = Theme.lineStrong, borderRadius = 6, children = {
            Label("总进度", { width = 72, flexShrink = 0, fontSize = 14,
                fontWeight = "bold", whiteSpace = "nowrap", wordBreak = "normal" }),
            FlexibleProgress(status.journalCount, status.journalTotal),
            Label(string.format("%d / %d", status.journalCount or 0, status.journalTotal or 0), {
                width = 64, flexShrink = 0, textAlign = "right", fontSize = 14,
                fontWeight = "bold", whiteSpace = "nowrap", wordBreak = "normal" }),
        } })

    local list = UI.Panel { width = "100%", flexShrink = 0,
        backgroundColor = Theme.surfaceRaised, borderWidth = 1,
        borderColor = Theme.lineStrong, borderRadius = 6, overflow = "hidden" }
    for categoryIndex, category in ipairs(Data.JournalCategories or {}) do
        local count = (status.categoryProgress or {})[category.id] or 0
        local reward = NextReward(category.id, count)
        local hasNew = (status.journalNewCategories or {})[category.id] == true
        list:AddChild(UI.Button { width = "100%", height = 108, flexShrink = 0,
            paddingHorizontal = 14, paddingVertical = 12,
            backgroundColor = Theme.surfaceRaised, hoverBackgroundColor = Theme.backgroundSecondary,
            pressedBackgroundColor = Theme.surfaceRaised, borderWidth = 0,
            borderRadius = 0,
            borderBottomWidth = categoryIndex < #(Data.JournalCategories or {}) and 1 or 0,
            borderBottomColor = Theme.line,
            onClick = function() callbacks.onOpenCategory(category.id) end,
            children = { UI.Panel { flexGrow = 1, minWidth = 0, height = "100%",
                flexDirection = "row", alignItems = "center", gap = 10,
                children = {
                    UI.Panel { width = 48, height = 62, flexShrink = 0,
                        justifyContent = "center", alignItems = "center",
                        children = { CategoryArtwork(category, 48, 58) } },
                    UI.Panel { flexGrow = 1, minWidth = 0, gap = 7, children = {
                        UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
                            children = {
                                Label(category.name, { flexGrow = 1, minWidth = 0,
                                    fontSize = 16, fontWeight = "bold", whiteSpace = "nowrap",
                                    wordBreak = "normal" }),
                                Label(string.format("%d/%d", count, category.target), {
                                    width = 64, minWidth = 64, flexShrink = 0, textAlign = "right",
                                    fontSize = 12, fontWeight = "bold", fontColor = Theme.accentDark,
                                    whiteSpace = "nowrap", wordBreak = "normal" }),
                            } },
                        Progress(count, category.target),
                        Label(hasNew and "● 有新的" .. category.name or category.description, {
                            width = "100%", fontSize = 11, maxLines = 2, lineHeight = 1.35,
                            fontColor = hasNew and Theme.accentDark or Theme.muted }),
                    } },
                    UI.Panel { width = 156, height = "100%", flexShrink = 0,
                        justifyContent = "center", paddingLeft = 12, paddingRight = 2, gap = 5,
                        borderLeftWidth = 1, borderLeftColor = Theme.line, children = {
                            Label("下一奖励", { width = "100%", fontSize = 11,
                                fontColor = Theme.muted, whiteSpace = "nowrap",
                                wordBreak = "normal" }),
                            Label(RewardSummary(reward, count), { width = "100%", fontSize = 11,
                                lineHeight = 1.4, maxLines = 3, whiteSpace = "normal",
                                wordBreak = "break-word" }),
                        } },
                } } } })
    end
    root:AddChild(list)

    local rewards = {}
    for _, reward in ipairs(Data.JournalRewards or {}) do
        if (status.journalRewards or {})[reward.id] then table.insert(rewards, reward) end
    end
    local rewardBodyHeight = #rewards == 0 and 44 or (#rewards * 38)
    local rewardSection = UI.Panel { width = "100%",
        height = 42 + rewardBodyHeight, flexShrink = 0,
        backgroundColor = Theme.surfaceRaised, borderWidth = 1,
        borderColor = Theme.lineStrong, borderRadius = 6, overflow = "hidden" }
    rewardSection:AddChild(UI.Panel { width = "100%", height = 42, flexShrink = 0,
        paddingHorizontal = 14,
        flexDirection = "row", alignItems = "center", gap = 9,
        backgroundColor = Theme.backgroundSecondary, borderBottomWidth = 1, borderBottomColor = Theme.line,
        children = { Icon("ribbon", 21), Label("已生效奖励  " .. tostring(#rewards), {
            flexGrow = 1, minWidth = 0, fontSize = 14, fontWeight = "bold",
            whiteSpace = "nowrap", wordBreak = "normal" }) } })
    if #rewards == 0 then
        rewardSection:AddChild(Label("继续记录见闻，第一项日志奖励还在前面。", {
            width = "100%", height = 44, flexShrink = 0, paddingHorizontal = 14,
            paddingVertical = 12, fontSize = 12, fontColor = Theme.muted }))
    end
    for _, reward in ipairs(rewards) do
        rewardSection:AddChild(UI.Panel { width = "100%", height = 38, flexShrink = 0,
            paddingHorizontal = 14, flexDirection = "row", alignItems = "center", gap = 10,
            borderBottomWidth = 1, borderBottomColor = Theme.line, children = {
                Icon("ribbon", 18),
                Label(reward.name, { width = 126, flexShrink = 0, fontSize = 11,
                    fontWeight = "bold", whiteSpace = "nowrap", wordBreak = "normal" }),
                Label(reward.description, { flexGrow = 1, minWidth = 0, fontSize = 11,
                    maxLines = 1, whiteSpace = "nowrap", wordBreak = "normal",
                    fontColor = Theme.muted }),
            } })
    end
    root:AddChild(rewardSection)
    return root
end

local function DetailPanel(entry, record, category, count)
    if not entry or not record then
        return UI.Panel { width = "100%", minHeight = 112,
            paddingHorizontal = 18, paddingVertical = 20,
            justifyContent = "center", alignItems = "center",
            borderTopWidth = 1, borderTopColor = Theme.line,
            children = { Label("选择一条已记录见闻，翻开它的详情。", {
                fontSize = 12, lineHeight = 1.5, fontColor = Theme.muted }) } }
    end
    local year, month, encounters = RecordInfo(record)
    return UI.Panel { width = "100%", minHeight = 142,
        paddingHorizontal = 18, paddingVertical = 16,
        flexDirection = "row", alignItems = "center", gap = 15,
        borderTopWidth = 1, borderTopColor = Theme.line,
        children = {
            UI.Panel { width = 86, height = 104, flexShrink = 0,
                justifyContent = "center", alignItems = "center",
                borderRightWidth = 1, borderRightColor = Theme.line,
                children = { EntryArtwork(entry, 76, 92) } },
            UI.Panel { flexGrow = 1, minWidth = 0, minHeight = 104,
                justifyContent = "center", gap = 8, children = {
                Label(entry.title, { width = "100%", fontSize = 16, fontWeight = "bold",
                    whiteSpace = "normal", wordBreak = "normal" }),
                Label(entry.description, { width = "100%", fontSize = 12,
                    lineHeight = 1.5, fontColor = Theme.muted,
                    whiteSpace = "normal", wordBreak = "normal" }),
                UI.Panel { width = "100%", paddingTop = 7, flexDirection = "row", gap = 14,
                    children = {
                        Label(string.format("首次记录：第%d年%02d月", year, month), { fontSize = 10 }),
                        Label(string.format("再次遇见：%d次", math.max(0, encounters - 1)), { fontSize = 10 }),
                        Label("来源：健身房兼职", { fontSize = 10 }),
                    } },
            } },
        } }
end

function JournalView.BuildCategory(status, categoryId, selectedId, callbacks)
    callbacks = callbacks or {}
    local category = Data.Category(categoryId) or Data.JournalCategories[1]
    local entries = CategoryEntries(category.id)
    local unlocked = status.journalUnlocked or {}
    local count = (status.categoryProgress or {})[category.id] or 0
    local reward = NextReward(category.id, count)
    local root = UI.Panel { width = "100%", minHeight = 520,
        paddingHorizontal = 12, paddingTop = 10, paddingBottom = 16, flexShrink = 0,
        gap = 12, backgroundColor = Theme.surface }
    root:AddChild(Header(category.name, string.format("%d / %d", count, category.target), callbacks.onBack))
    root:AddChild(Label(category.description, { width = "100%", paddingHorizontal = 16,
        flexShrink = 0,
        paddingVertical = 6, fontSize = 13, lineHeight = 1.5 }))
    root:AddChild(UI.Panel { width = "100%", minHeight = 84, flexShrink = 0,
        flexDirection = "row", alignItems = "stretch", gap = 14,
        children = {
            UI.Panel { flexGrow = 1, minWidth = 0, padding = 11, gap = 7,
                backgroundColor = Theme.surface, borderWidth = 1,
                borderColor = Theme.line, borderRadius = 6, children = {
                    UI.Panel { width = "100%", flexDirection = "row", children = {
                        Label("进度", { flexGrow = 1, fontSize = 12, fontWeight = "bold" }),
                        Label(string.format("%d / %d", count, category.target), { fontSize = 12, fontWeight = "bold" }),
                    } }, Progress(count, category.target),
                } },
            UI.Panel { width = 250, minHeight = 84, flexShrink = 0,
                paddingHorizontal = 10, paddingVertical = 9, gap = 5,
                backgroundColor = Theme.surface, borderWidth = 1,
                borderColor = Theme.line, borderRadius = 6, children = {
                    Label("下一奖励", { width = "100%", flexShrink = 0,
                        fontSize = 10, fontColor = Theme.muted }),
                    Label(RewardSummary(reward, count), { width = "100%", minHeight = 42,
                        flexShrink = 0, fontSize = 11, maxLines = 4, lineHeight = 1.35,
                        whiteSpace = "normal", wordBreak = "break-word" }),
                } },
        } })

    local collectionSection = UI.Panel { width = "100%",
        flexShrink = 0, backgroundColor = { 248, 250, 248, 255 },
        borderWidth = 1, borderColor = Theme.line, borderRadius = 6 }
    local rows = UI.Panel { width = "100%", paddingHorizontal = 12,
        paddingTop = 12, flexShrink = 0 }
    for startIndex = 1, #entries, 4 do
        local rowEnd = math.min(startIndex + 3, #entries)
        local hasFollowingRow = rowEnd < #entries
        local row = UI.Panel { width = "100%", flexDirection = "row", flexShrink = 0,
            borderBottomWidth = hasFollowingRow and 1 or 0,
            borderBottomColor = Theme.line }
        for index = startIndex, math.min(startIndex + 3, #entries) do
            local entry = entries[index]
            local record = unlocked[entry.id]
            local known = record ~= nil
            local selected = selectedId == entry.id
            local isLastColumn = index == rowEnd
            row:AddChild(UI.Button { flexGrow = 1, flexBasis = 0, minWidth = 0, height = 112,
                paddingHorizontal = 9, paddingTop = 12, paddingBottom = 10, gap = 5,
                backgroundColor = selected and Theme.accentSoft or { 0, 0, 0, 0 },
                hoverBackgroundColor = known and Theme.backgroundSecondary or { 0, 0, 0, 0 },
                pressedBackgroundColor = selected and Theme.accentSoft or Theme.backgroundSecondary,
                borderWidth = 0, borderRadius = 0,
                borderRightWidth = isLastColumn and 0 or 1,
                borderRightColor = Theme.line,
                borderBottomWidth = selected and 2 or 0,
                borderBottomColor = Theme.accentDark,
                onClick = function() callbacks.onSelectEntry(known and entry.id or nil) end,
                children = known and {
                    UI.Panel { width = "100%", height = 40, justifyContent = "center", alignItems = "center",
                        children = { EntryArtwork(entry, 52, 40) } },
                    Label(entry.title, { width = "100%", minHeight = 26,
                        textAlign = "center", fontSize = 10, fontWeight = "bold",
                        maxLines = 2, fontColor = known and Theme.text or Theme.muted }),
                    UI.Panel { width = "100%", height = 18, flexShrink = 0,
                        flexDirection = "row", justifyContent = "center", alignItems = "center",
                        gap = 3, children = {
                            Label("已记录", { fontSize = 9, fontColor = Theme.success,
                                whiteSpace = "nowrap", wordBreak = "normal" }),
                            UI.Panel { width = 11, height = 11, flexShrink = 0,
                                backgroundImage = "image/ui/gym-part-time/recorded-check.png",
                                backgroundFit = "contain", pointerEvents = "none" },
                        } },
                } or {
                    UI.Panel { width = "100%", flexGrow = 1, minHeight = 0,
                        justifyContent = "center", alignItems = "center", children = {
                            Label("？？？", { width = "100%", textAlign = "center",
                                fontSize = 14, fontWeight = "bold", fontColor = Theme.muted })
                        } },
                    Label("尚未发现", { width = "100%", height = 18, flexShrink = 0,
                        textAlign = "center", fontSize = 9, fontColor = Theme.muted }),
                } })
        end
        local itemCount = math.min(4, #entries - startIndex + 1)
        for _ = itemCount + 1, 4 do
            row:AddChild(UI.Panel { flexGrow = 1, flexBasis = 0, minWidth = 0, height = 112 })
        end
        rows:AddChild(row)
    end
    collectionSection:AddChild(rows)

    local selectedEntry = nil
    for _, entry in ipairs(entries) do if entry.id == selectedId then selectedEntry = entry; break end end
    collectionSection:AddChild(DetailPanel(selectedEntry,
        selectedEntry and unlocked[selectedEntry.id], category, count))
    root:AddChild(collectionSection)
    local remaining = reward and math.max(0, (reward.threshold or 0) - count) or 0
    root:AddChild(UI.Panel { width = "100%", minHeight = 48,
        paddingHorizontal = 12, paddingVertical = 10,
        flexDirection = "row", alignItems = "center", gap = 10,
        backgroundColor = Theme.surfaceRaised, borderWidth = 1,
        borderColor = Theme.line, borderRadius = 6, children = {
            CategoryArtwork(category, 28, 28),
            UI.Panel { width = 178, flexShrink = 0, minHeight = 24,
                flexDirection = "row", alignItems = "center", children = {
                    Label(category.name, { flexGrow = 1, minWidth = 0, fontSize = 11,
                        fontWeight = "bold", whiteSpace = "nowrap", wordBreak = "normal" }),
                    Label(string.format("%d / %d", count, category.target), {
                        width = 54, flexShrink = 0, textAlign = "right", fontSize = 11,
                        fontWeight = "bold", whiteSpace = "nowrap", wordBreak = "normal" }),
                } },
            Label(reward and string.format("再发现%d条，解锁：%s · %s", remaining,
                reward.name, reward.description) or "本分类奖励已经全部生效。", {
                flexGrow = 1, minWidth = 0, fontSize = 10, lineHeight = 1.35,
                whiteSpace = "normal", wordBreak = "normal", fontColor = Theme.muted }),
        } })
    return root
end

return JournalView
