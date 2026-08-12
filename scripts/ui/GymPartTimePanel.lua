local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")
local MoneyDisplay = require("ui.MoneyDisplay")
local Components = require("ui.GymPartTimeComponents")
local GymPartTimeData = require("data.GymPartTimeData")
local JournalView = require("ui.GymPartTimeJournalView")

local GymPartTimePanel = {}
local Label = Components.Label

local NPC_LOG_NAMES = { "周序", "莱维", "昆坤", "唐薄", "毕仪", "浩天天", "露斯", "林稳", "静态" }

local function FormatLogText(text)
    local formatted = tostring(text or "")
    for _, name in ipairs(NPC_LOG_NAMES) do
        formatted = formatted:gsub(name, string.format(
            '<link url="npc-name">%s</link>', name))
    end
    return formatted
end

local function Icon(path, size)
    return PixelIcon.Build(PixelIcon.Paths[path] or PixelIcon.Paths.clip, size or 20)
end

local function CurrentBodyHeight()
    local viewportHeight = UI.GetHeight() or 844
    return math.max(420, math.floor(viewportHeight * 0.9) - 72)
end

local function UnifiedBodyHeight()
    return math.floor(CurrentBodyHeight() * 0.85 + 0.5)
end

function GymPartTimePanel.Build(state, callbacks)
    callbacks = callbacks or {}
    local header = UI.Panel { width = "100%" }
    local content = UI.Panel { width = "100%", flexShrink = 0, gap = 10,
        paddingBottom = 20 }
    local shiftStage = UI.Panel { width = "100%", height = 520, flexShrink = 0,
        position = "relative", backgroundColor = Theme.surface }
    local footer = UI.Panel { width = "100%", gap = 6 }
    local scroll = UI.ScrollView { width = "100%", height = 520, scrollY = true,
        showScrollbar = false, scrollbarInteractive = true, bounces = false,
        children = { content } }
    local bodyHost = UI.Panel { width = "100%", height = 520, flexShrink = 0 }
    local modal, opened = nil, false
    local page = "home"
    local selectedCategory = nil
    local selectedJournalEntry = nil
    local exitConfirm = false
    local message = nil
    local refs, cache = {}, {}
    local journalBackAction = nil
    local adPending = false
    local Render

    local function Status()
        return callbacks.getGymPartTimeStatus and callbacks.getGymPartTimeStatus()
            or { used = 0, maximum = 1, remaining = 1, energyCost = 0,
                approximateSeconds = 30, journalUnlocked = {} }
    end

    local function StopTicking()
        opened = false
        if callbacks.onSetGymPartTimeTickListener then callbacks.onSetGymPartTimeTickListener(nil) end
    end

    local function CloseModal(clearShift)
        if clearShift then
            if callbacks.onLeaveGymPartTimeSettlement then callbacks.onLeaveGymPartTimeSettlement() end
        end
        StopTicking()
        modal:Close()
        if callbacks.onRefresh then callbacks.onRefresh() end
    end

    local function HideForRewardAd()
        -- Rewarded video is rendered above the game. Hide immediately instead
        -- of leaving the modal in its close animation behind the ad layer.
        modal:Close()
        modal.animProgress_ = 0
        modal.targetAnimProgress_ = 0
        UI.MarkLayoutDirty()
    end

    local function RestoreAfterRewardAd()
        if not opened then return end
        Render()
        modal:Open()
        UI.MarkLayoutDirty()
    end

    local function RefreshDynamic(shift)
        if not shift then return end
        local timeText = Components.FormatTime(shift.remainingTime)
        if refs.time and cache.time ~= timeText then refs.time:SetText(timeText); cache.time = timeText end
        local income = shift.currentIncome or shift.baseReward or 0
        if refs.income and cache.income ~= income then MoneyDisplay.SetValue(refs.income, income); cache.income = income end
        local progress = shift.duration and math.max(0, math.min(1,
            (shift.elapsedTime or 0) / math.max(1, shift.duration))) or 0
        if refs.progress and cache.progress ~= progress then
            refs.progress:SetStyle({ width = string.format("%.1f%%", progress * 100) })
            cache.progress = progress
        end
        local percentText = string.format("%d%%", math.floor(progress * 100 + 0.5))
        if refs.percent and cache.percent ~= percentText then
            refs.percent:SetText(percentText); cache.percent = percentText
        end
    end

    local function JournalButton(text, onClick)
        return UI.Button { text = text, width = "100%", height = 42, fontSize = 14,
            backgroundColor = { 0, 0, 0, 0 }, textColor = Theme.accentDark,
            borderWidth = 1, borderColor = Theme.line, onClick = onClick }
    end

    local function RenderHome(status)
        local function InfoCell(iconName, title, value, accent)
            return UI.Panel { flexGrow = 1, flexBasis = 0, minWidth = 0,
                height = 112, justifyContent = "center", alignItems = "center", gap = 7,
                children = {
                    Icon(iconName, 34),
                    Label(title, { width = "100%", textAlign = "center", fontSize = 13,
                        fontColor = Theme.muted, whiteSpace = "nowrap", wordBreak = "normal" }),
                    Label(value, { width = "100%", textAlign = "center", fontSize = 15,
                        fontWeight = "bold", fontColor = accent and Theme.accentDark or Theme.text,
                        whiteSpace = "nowrap", wordBreak = "normal" }),
                } }
        end
        local function InfoDivider()
            return UI.Divider { orientation = "vertical", variant = "dashed",
                thickness = 1, color = Theme.line, spacing = 7 }
        end
        content:AddChild(UI.Panel { width = "100%", minHeight = 410,
            paddingHorizontal = 20, paddingVertical = 20, gap = 18,
            backgroundColor = Theme.surface,
            children = {
                UI.Panel { width = "100%", minHeight = 176,
                    paddingVertical = 10, flexDirection = "row", alignItems = "center", gap = 18,
                    borderBottomWidth = 1, borderBottomColor = Theme.line, children = {
                        UI.Panel { width = 94, height = 112, flexShrink = 0,
                            justifyContent = "center", alignItems = "center",
                            children = { Icon("gymFrontDesk", 88) } },
                        UI.Panel { flexGrow = 1, minWidth = 0, gap = 10, children = {
                        Label("临时值班", { fontSize = 25, fontWeight = "bold" }),
                        Label("打一班临时工，赚点活钱。\n偶尔会碰见熟人，也会记下一些健身房见闻。", {
                            width = "100%", fontSize = 15, lineHeight = 1.5, fontColor = Theme.muted }),
                        } },
                    } },
                UI.Panel { width = "100%", height = 136, flexShrink = 0,
                    paddingHorizontal = 10, paddingVertical = 11,
                    flexDirection = "row", alignItems = "center",
                    backgroundColor = Theme.surfaceRaised,
                    borderWidth = 1, borderColor = Theme.line,
                    children = {
                        InfoCell("calendar", "本月", string.format("%d / %d",
                            status.used or 0, status.maximum or 1), true),
                        InfoDivider(),
                        InfoCell("gymMoney", "工资", "+20～30", true),
                        InfoDivider(),
                        InfoCell("clock", "花费", string.format("约%d秒",
                            status.approximateSeconds or 30), true),
                    } },
                UI.Divider { orientation = "horizontal", variant = "dashed",
                    thickness = 1, color = Theme.line, spacing = 5 },
                UI.Panel { width = "100%", minHeight = 58, flexShrink = 0,
                    paddingHorizontal = 14, flexDirection = "row", alignItems = "center", gap = 12,
                    backgroundColor = Theme.surfaceRaised,
                    borderWidth = 1, borderColor = Theme.line, children = {
                        Icon("clip", 27),
                        Label("可记录：馆务见闻 / 器械怪事 / 熟客记录 / 特殊情况", {
                            flexGrow = 1, minWidth = 0, fontSize = 13,
                            whiteSpace = "nowrap", wordBreak = "normal" }),
                    } },
            } })
        footer:AddChild(UI.Button {
            text = adPending and "广告准备中……"
                or (status.canStart and "看广告完成值班  →" or "本月临时班已接满"),
            width = "100%", height = 50, fontSize = 16, fontWeight = "bold",
            disabled = not status.canStart or adPending, backgroundColor = Theme.header,
            textColor = Theme.textOnDark, borderWidth = 2, borderColor = Theme.accent,
            onClick = function()
                if adPending or not callbacks.onWatchGymPartTimeAd then return end
                adPending = true; message = nil; Render()
                HideForRewardAd()
                callbacks.onWatchGymPartTimeAd(function(shift, failure)
                    adPending = false
                    message = failure
                    if shift then page = "settlement" end
                    RestoreAfterRewardAd()
                end)
            end,
        })
        footer:AddChild(JournalButton(string.format("查看值班日志     %d / %d",
            status.journalCount or 0, status.journalTotal or 0), function()
            page = "journal"; selectedCategory = nil; Render()
        end))
        footer:AddChild(JournalButton("暂不兼职", function() CloseModal(false) end))
    end

    local function RenderShift(shift)
        local stageHeight = UnifiedBodyHeight()
        local currentRecordHeight = math.max(380, CurrentBodyHeight() - 140)
        local workCardHeight = math.floor(currentRecordHeight * 0.8 + 0.5)
        local logFrameHeight = workCardHeight - 116
        local emptySticker = GymPartTimeData.DecorativeStickerAt(
            tonumber((shift.id or ""):match("(%d+)$")) or 1)
        local time = Label(Components.FormatTime(shift.remainingTime), {
            width = "100%", textAlign = "center", fontSize = 17,
            fontWeight = "bold", whiteSpace = "nowrap" })
        local income = MoneyDisplay.Amount(shift.currentIncome or shift.baseReward or 0,
            { fontSize = 17, showIcon = false, fontColor = Theme.accentDark })
        local fill = UI.Panel { height = 8, width = "0%", backgroundColor = Theme.accent }
        local percent = Label("0%", { width = 46, flexShrink = 0, textAlign = "right",
            fontSize = 14, fontWeight = "bold" })
        refs.time, refs.income, refs.progress, refs.percent = time, income, fill, percent

        shiftStage:SetStyle({ height = stageHeight })
        local workCard = UI.Panel { position = "absolute", left = 20, right = 20,
            top = 126, height = workCardHeight, paddingHorizontal = 14, paddingTop = 12,
            paddingBottom = 10, gap = 8,
            backgroundColor = Theme.surfaceRaised, borderWidth = 1,
            borderColor = Theme.lineStrong, children = {} }
        workCard:AddChild(UI.Panel { width = "100%", height = 34, flexShrink = 0,
            flexDirection = "row", alignItems = "center", gap = 9,
            borderBottomWidth = 1, borderBottomColor = Theme.line, children = {
                Label("值班记录", { flexGrow = 1, minWidth = 0,
                    fontSize = 17, fontWeight = "bold" }),
                Label("自动记录", { fontSize = 11, fontColor = Theme.muted,
                    whiteSpace = "nowrap", wordBreak = "normal" }),
            } })
        local logFrame = UI.Panel { width = "100%", height = logFrameHeight,
            position = "relative", paddingHorizontal = 8, paddingVertical = 5,
            backgroundColor = Theme.surface }
        local logs = shift.logs or {}
        logFrame:AddChild(UI.Panel { position = "absolute", right = 8, bottom = 8,
            width = 165, height = 110, pointerEvents = "none",
            backgroundImage = emptySticker and emptySticker.asset or nil,
            backgroundFit = "contain" })
        for _, item in ipairs(logs) do
            logFrame:AddChild(UI.Panel { width = "100%", minHeight = 34, paddingVertical = 7,
                flexDirection = "row", alignItems = "center", gap = 8,
                borderBottomWidth = 1, borderBottomColor = Theme.surfaceMuted,
                children = {
                    Label(item.time or "", { width = 42, flexShrink = 0, fontSize = 11,
                        fontColor = Theme.muted, whiteSpace = "nowrap" }),
                    UI.RichText { content = FormatLogText(item.text), flexGrow = 1,
                        minWidth = 0, fontSize = 13, lineHeight = 1.45,
                        fontColor = Theme.text, linkColor = Theme.accentDark,
                        pointerEvents = "none" },
                } })
        end
        workCard:AddChild(logFrame)
        shiftStage:AddChild(UI.Panel { position = "absolute", left = 20, right = 20, top = 18,
            height = 92, flexDirection = "row", alignItems = "stretch",
            backgroundColor = Theme.surfaceRaised, borderWidth = 1,
            borderColor = Theme.lineStrong, children = {
                UI.Panel { flexGrow = 1, minWidth = 0, justifyContent = "center",
                    paddingHorizontal = 14, gap = 8, children = {
                        UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
                            children = { Label("本班进度", { flexGrow = 1,
                                fontSize = 13, fontWeight = "bold" }), percent } },
                        UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
                            children = { UI.Panel { flexGrow = 1, minWidth = 0, height = 9,
                                backgroundColor = Theme.surface, borderWidth = 1,
                                borderColor = Theme.lineStrong, children = { fill } } } },
                    } },
                UI.Panel { width = 126, flexShrink = 0, justifyContent = "center",
                    alignItems = "center", gap = 4, borderLeftWidth = 1,
                    borderLeftColor = Theme.line, children = {
                        Label("本班收入", { width = "100%", textAlign = "center",
                            fontSize = 11, fontColor = Theme.muted }), income,
                    } },
                UI.Panel { width = 126, flexShrink = 0, justifyContent = "center",
                    alignItems = "center", gap = 4, borderLeftWidth = 1,
                    borderLeftColor = Theme.line, children = {
                        Label("剩余时间", { width = "100%", textAlign = "center",
                            fontSize = 11, fontColor = Theme.muted }), time,
                    } },
            } })
        workCard:AddChild(UI.Panel { width = "100%", height = 50, flexShrink = 0,
            justifyContent = "center", alignItems = "center", pointerEvents = "box-none",
            children = {
                UI.Button { width = 184, height = 42, text = "中途退出", fontSize = 13,
                    backgroundColor = { 0, 0, 0, 0 }, hoverBackgroundColor = Theme.surfaceRaised,
                    textColor = Theme.muted, borderWidth = 0, borderTopWidth = 1,
                    borderTopColor = Theme.surfaceMuted, borderRadius = 0,
                    onClick = function() exitConfirm = true; Render() end },
            } })
        shiftStage:AddChild(workCard)
        RefreshDynamic(shift)
    end

    local function RenderExit()
        local exitBodyHeight = math.max(320, UnifiedBodyHeight() - 103)
        content:AddChild(UI.Panel { width = "100%", height = exitBodyHeight,
            flexShrink = 0, padding = 20, justifyContent = "flex-end",
            backgroundColor = Theme.surface,
            children = { UI.Panel { width = "100%", minHeight = 230, padding = 22,
                justifyContent = "center", gap = 14, backgroundColor = Theme.surfaceRaised,
                borderWidth = 2, borderColor = Theme.lineStrong, children = {
                    Label("确定中途退出？", { fontSize = 20, fontWeight = "bold" }),
                    Label("本班不计次数，也不会获得工资、见闻或日志奖励。", {
                        width = "100%", fontSize = 13, lineHeight = 1.5, fontColor = Theme.muted }),
                } } } })
        footer:AddChild(UI.Button { text = "继续值班", width = "100%", height = 40,
            backgroundColor = Theme.header, textColor = Theme.textOnDark,
            onClick = function() exitConfirm = false; Render() end })
        footer:AddChild(JournalButton("确认退出", function()
            callbacks.onCancelGymPartTime(); page = "home"; exitConfirm = false; CloseModal(false)
        end))
    end

    local function RenderSettlement(shift, status)
        local settlement = UI.Panel { width = "100%", minHeight = 650, flexShrink = 0,
            paddingHorizontal = 20, paddingVertical = 14, gap = 14,
            backgroundColor = Theme.surface }
        local reward = (shift.unlockedRewards or {})[1]
        local previewCategory = {}
        for id, count in pairs(status.categoryProgress or {}) do previewCategory[id] = count end
        local previewTotal = status.journalCount or 0
        if not shift.settled then
            for _, item in ipairs(shift.discoveries or {}) do
                if item.isNew then
                    previewTotal = previewTotal + 1
                    previewCategory[item.category] = (previewCategory[item.category] or 0) + 1
                end
            end
        end
        local npcPortrait = shift.npcSticker and Components.NpcPortrait(shift.npcSticker, 86, 94)
        settlement:AddChild(UI.Panel { width = "100%", height = 104, flexShrink = 0,
            paddingHorizontal = 14, flexDirection = "row", alignItems = "center", gap = 13,
            backgroundColor = Theme.header, borderBottomWidth = 2,
            borderBottomColor = Theme.accent, children = {
                UI.Panel { width = 52, height = 52, flexShrink = 0,
                    backgroundImage = "image/gym-part-time-trophy_20260812071238.png",
                    backgroundFit = "contain" },
                UI.Panel { flexGrow = 1, minWidth = 0, gap = 3, children = {
                    Label("兼职结束", { width = "100%", fontSize = 18,
                        fontWeight = "bold", fontColor = Theme.textOnDark,
                        whiteSpace = "nowrap", wordBreak = "normal" }),
                    UI.Panel { width = "100%", flexDirection = "row", alignItems = "center",
                        gap = 10, children = {
                            Label("工资", { fontSize = 13, fontColor = Theme.textOnDark,
                                whiteSpace = "nowrap", wordBreak = "normal" }),
                            Label(string.format("+%d 活钱", shift.pendingReward or 0), {
                                fontSize = 15, fontWeight = "bold", fontColor = Theme.accent,
                                whiteSpace = "nowrap", wordBreak = "normal" }),
                        } },
                } },
                npcPortrait,
            } })
        local shiftLogs = UI.Panel { width = "100%", gap = 0, flexShrink = 0,
            backgroundColor = Theme.surfaceRaised, borderWidth = 1,
            borderColor = Theme.line, children = {
                Label("本班记录", { width = "100%", paddingHorizontal = 12,
                    paddingVertical = 9, fontSize = 17, fontWeight = "bold",
                    backgroundColor = Theme.backgroundSecondary }),
            } }
        for _, item in ipairs(shift.logs or {}) do
            shiftLogs:AddChild(UI.Panel { width = "100%", minHeight = 38,
                paddingHorizontal = 12, paddingVertical = 8,
                flexDirection = "row", alignItems = "center", gap = 8,
                borderTopWidth = 1, borderTopColor = Theme.line, children = {
                    Label("·", { width = 10, flexShrink = 0, fontSize = 14,
                        fontColor = item.kind == "npc" and Theme.accentDark or Theme.muted }),
                    UI.RichText { content = FormatLogText(item.text), flexGrow = 1,
                        minWidth = 0, fontSize = 13, lineHeight = 1.45,
                        fontColor = Theme.text, linkColor = Theme.accentDark,
                        pointerEvents = "none" },
                } })
        end
        settlement:AddChild(shiftLogs)
        local discoveries = UI.Panel { width = "100%", gap = 8, flexShrink = 0 }
        discoveries:AddChild(Label("今日见闻", { fontSize = 19, fontWeight = "bold" }))
        for _, item in ipairs(shift.discoveries or {}) do
            discoveries:AddChild(UI.Panel { width = "100%", minHeight = 54,
                paddingHorizontal = 12, flexDirection = "row", alignItems = "center", gap = 10,
                backgroundColor = Theme.surfaceRaised, borderBottomWidth = 1,
                borderBottomColor = Theme.line, children = {
                    Icon(item.icon, 30),
                    Label(item.title, { flexGrow = 1, minWidth = 0, fontSize = 15,
                        maxLines = 1, whiteSpace = "nowrap" }),
                    Label(item.isNew and "NEW" or "重复 · 小费 +2", {
                        width = 124, flexShrink = 0, textAlign = "right",
                        fontSize = 11, fontWeight = "bold", maxLines = 1,
                        whiteSpace = "nowrap", wordBreak = "normal",
                        fontColor = item.isNew and Theme.accentDark or Theme.muted }),
                } })
        end
        settlement:AddChild(discoveries)
        local journal = UI.Panel { width = "100%", gap = 7, paddingTop = 4, flexShrink = 0,
            borderTopWidth = 1, borderTopColor = Theme.line }
        journal:AddChild(UI.Panel { width = "100%", flexDirection = "row", alignItems = "center",
            children = {
                Label("值班日志", { flexGrow = 1, fontSize = 19, fontWeight = "bold" }),
                Label(string.format("%d / %d", previewTotal, status.journalTotal or 0), {
                    fontSize = 15, fontWeight = "bold", fontColor = Theme.accentDark }),
            } })
        for _, category in ipairs(GymPartTimeData.JournalCategories or {}) do
            local count = previewCategory[category.id] or 0
            journal:AddChild(UI.Panel { width = "100%", height = 34,
                flexDirection = "row", alignItems = "center", gap = 8, children = {
                    Icon(category.icon, 22),
                    Label(category.name, { width = 82, flexShrink = 0, fontSize = 13 }),
                    UI.ProgressBar { flexGrow = 1, minWidth = 0, height = 7,
                        value = count, max = math.max(1, category.target), showLabel = false,
                        fillColor = Theme.accent, borderWidth = 0, borderRadius = 0 },
                    Label(string.format("%d / %d", count, category.target), {
                        width = 64, minWidth = 64, flexShrink = 0,
                        textAlign = "right", fontSize = 13, fontWeight = "bold",
                        whiteSpace = "nowrap", wordBreak = "normal", maxLines = 1 }),
                } })
        end
        settlement:AddChild(journal)
        settlement:AddChild(UI.Panel { width = "100%", minHeight = 64, flexShrink = 0, paddingHorizontal = 13,
            flexDirection = "row", alignItems = "center", gap = 11,
            backgroundColor = Theme.surfaceRaised, borderLeftWidth = 3, borderLeftColor = Theme.accent,
            children = {
                Icon("ribbon", 27),
                UI.Panel { flexGrow = 1, minWidth = 0, height = 64,
                    justifyContent = "center", children = {
                        Label(reward and ("解锁奖励：" .. reward.name .. " · " .. reward.description)
                            or "下一项日志奖励仍在前面。继续值班会遇见更多记录。", {
                            width = "100%", fontSize = 14, lineHeight = 1.35,
                            fontWeight = reward and "bold" or nil, maxLines = 2 }),
                    } },
            } })
        footer:AddChild(UI.Panel { width = "100%", flexShrink = 0, flexDirection = "row", gap = 12, children = {
                UI.Button { text = "结束兼职  →", flexGrow = 1, height = 50,
                    fontSize = 16, fontWeight = "bold", backgroundColor = Theme.header,
                    textColor = Theme.textOnDark, borderWidth = 2, borderColor = Theme.lineStrong,
                    onClick = function()
                if not shift.settled then
                    local settled, failure = callbacks.onSettleGymPartTime()
                    if not settled then message = failure; Render(); return end
                end
                CloseModal(true)
                    end },
                UI.Button { text = "查看值班日志", flexGrow = 1, height = 50,
                    fontSize = 15, backgroundColor = Theme.surfaceRaised,
                    textColor = Theme.text, borderWidth = 1, borderColor = Theme.lineStrong,
                    onClick = function()
            if not shift.settled then
                local settled, failure = callbacks.onSettleGymPartTime()
                if not settled then message = failure; Render(); return end
            end
            page = "journal"; selectedCategory = nil; Render()
                    end },
            } })
        content:AddChild(settlement)
    end

    local function RenderJournal(status)
        local function BackFromJournal()
            if selectedCategory then
                selectedCategory = nil; selectedJournalEntry = nil
            else
                local currentShift = status.currentShift
                page = currentShift and currentShift.completed and "settlement" or "home"
            end
            Render(); scroll:ScrollToTop()
        end
        journalBackAction = BackFromJournal
        if not selectedCategory then
            content:AddChild(JournalView.BuildOverview(status, {
                onBack = BackFromJournal,
                onOpenCategory = function(categoryId)
                    selectedCategory = categoryId
                    selectedJournalEntry = nil
                    for _, entry in ipairs(GymPartTimeData.JournalEntries or {}) do
                        if entry.category == categoryId
                            and (status.journalUnlocked or {})[entry.id] then
                            selectedJournalEntry = entry.id
                            break
                        end
                    end
                    if callbacks.onMarkGymJournalCategorySeen then
                        callbacks.onMarkGymJournalCategorySeen(categoryId)
                    end
                    Render(); scroll:ScrollToTop()
                end,
            }))
        else
            content:AddChild(JournalView.BuildCategory(status, selectedCategory,
                selectedJournalEntry, {
                    onBack = BackFromJournal,
                    onSelectEntry = function(entryId)
                        selectedJournalEntry = entryId
                        Render()
                    end,
                }))
        end
    end

    Render = function()
        if not opened then return end
        refs, cache = {}, {}
        journalBackAction = nil
        header:ClearChildren(); content:ClearChildren(); footer:ClearChildren()
        shiftStage:ClearChildren(); bodyHost:ClearChildren()
        local status = Status()
        local shift = status.currentShift
        modal:SetTitle(page == "journal" and "值班日志" or "健身房兼职")
        if exitConfirm then RenderExit()
        elseif page == "journal" then RenderJournal(status)
        elseif shift and shift.completed then page = "settlement"; RenderSettlement(shift, status)
        elseif shift then page = "shift"; RenderShift(shift)
        else page = "home"; RenderHome(status) end
        if page == "shift" and shift and not shift.completed and not exitConfirm then
            bodyHost:AddChild(shiftStage)
        else
            bodyHost:AddChild(scroll)
        end
        local unifiedHeight = UnifiedBodyHeight()
        local footerHeight = 0
        if page == "home" then footerHeight = 161
        elseif exitConfirm then footerHeight = 103 end
        if page == "settlement" then footerHeight = 64 end
        local pageBodyHeight = math.max(320, unifiedHeight - footerHeight)
        scroll:SetStyle({ height = pageBodyHeight })
        scroll.props.showScrollbar = page == "journal" or page == "settlement"
        bodyHost:SetStyle({ height = pageBodyHeight })
        modal:SetSize("fullscreen")
        if page == "home" or page == "settlement" or exitConfirm then
            modal:SetFooter(footer)
        else
            modal:SetFooter(nil)
        end
        if message then content:AddChild(Label(message, { width = "100%", padding = 8,
            fontSize = 9, fontColor = Theme.danger, backgroundColor = Theme.accentSoft })) end
        UI.MarkLayoutDirty()
    end

    modal = UI.Modal { title = "健身房兼职", size = "md", isOpen = false,
        closeOnOverlay = false, closeOnEscape = false, showCloseButton = false,
        borderRadius = 0, borderWidth = 2, borderColor = Theme.lineStrong,
        headerBgColor = Theme.header, titleTextColor = Theme.textOnDark,
        titleFontSize = 24, titleFontWeight = "bold",
        contentBgColor = Theme.surface,
        headerStripeColor = Theme.accent, headerStripeHeight = 2,
        contentPadding = { 0, 0, 0, 0 }, contentGap = 0,
        footerPadding = { 6, 12, 9, 12 }, children = { header, bodyHost } }
    modal:SetFooter(footer)

    -- 日志页复用弹窗顶栏：右侧直接显示收集进度和返回箭头。
    local baseRenderHeader = modal.RenderHeader
    function modal:RenderHeader(nvg, x, y, width, title, showCloseButton, alpha)
        local nextY = baseRenderHeader(self, nvg, x, y, width, title, false, alpha)
        self.journalBackLayout_ = nil
        if page ~= "journal" then return nextY end
        local status = Status()
        local color = Theme.textOnDark
        nvgFontSize(nvg, 24)
        nvgTextAlign(nvg, NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)
        nvgFillColor(nvg, nvgRGBA(color[1], color[2], color[3], math.floor(255 * alpha)))
        nvgText(nvg, x + width - 54, y + 28,
            string.format("%d / %d", status.journalCount or 0, status.journalTotal or 0), nil)
        local arrowX, arrowY = x + width - 31, y + 28
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, arrowX + 5, arrowY - 7)
        nvgLineTo(nvg, arrowX - 2, arrowY)
        nvgLineTo(nvg, arrowX + 5, arrowY + 7)
        nvgStrokeColor(nvg, nvgRGBA(color[1], color[2], color[3], math.floor(255 * alpha)))
        nvgStrokeWidth(nvg, 2)
        nvgLineCap(nvg, NVG_SQUARE)
        nvgStroke(nvg)
        self.journalBackLayout_ = { x = x + width - 48, y = y + 8, w = 40, h = 40 }
        return nextY
    end

    local basePointerDown = modal.OnPointerDown
    function modal:OnPointerDown(event)
        local area = self.journalBackLayout_
        if area and event.x >= area.x and event.x <= area.x + area.w
            and event.y >= area.y and event.y <= area.y + area.h then
            if journalBackAction then journalBackAction() end
            return true
        end
        return basePointerDown(self, event)
    end

    function modal:OpenPartTime()
        opened = true; message = nil; exitConfirm = false; adPending = false
        selectedCategory = nil; selectedJournalEntry = nil
        local status = Status()
        local shift = status.currentShift
        -- Old saves may still contain a half-finished countdown shift.  The
        -- rewarded-video flow has no resumable floor, so safely discard it;
        -- StartShift never charged energy or monthly usage at this point.
        if shift and not shift.completed and callbacks.onCancelGymPartTime then
            callbacks.onCancelGymPartTime()
            status = Status()
            shift = status.currentShift
        end
        page = shift and (shift.completed and "settlement" or "shift") or "home"
        if page == "shift" and callbacks.onSetGymPartTimeTickListener then
            callbacks.onSetGymPartTimeTickListener(function(structureChanged)
                if not opened then return end
                local current = Status().currentShift
                if structureChanged or (current and current.completed) then Render()
                else RefreshDynamic(current) end
            end)
        end
        Render(); scroll:ScrollToTop(); self:Open()
    end

    return modal
end

return GymPartTimePanel
