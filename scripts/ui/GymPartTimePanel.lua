local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")
local MoneyDisplay = require("ui.MoneyDisplay")
local Components = require("ui.GymPartTimeComponents")
local GymPartTimeData = require("data.GymPartTimeData")
local JournalView = require("ui.GymPartTimeJournalView")

local GymPartTimePanel = {}
local Label = Components.Label

local function Icon(path, size)
    return PixelIcon.Build(PixelIcon.Paths[path] or PixelIcon.Paths.clip, size or 20)
end

function GymPartTimePanel.Build(state, callbacks)
    callbacks = callbacks or {}
    local header = UI.Panel { width = "100%" }
    local content = UI.Panel { width = "100%", gap = 10 }
    local shiftStage = UI.Panel { width = "100%", height = 520,
        position = "relative", backgroundColor = Theme.header }
    local footer = UI.Panel { width = "100%", gap = 6 }
    local scroll = UI.ScrollView { width = "100%", height = 520, scrollY = true,
        showScrollbar = false, children = { content } }
    local bodyHost = UI.Panel { width = "100%", height = 520, flexShrink = 0 }
    local modal, opened = nil, false
    local page = "home"
    local selectedCategory = nil
    local selectedJournalEntry = nil
    local exitConfirm = false
    local message = nil
    local refs, cache = {}, {}
    local Render

    local function Status()
        return callbacks.getGymPartTimeStatus and callbacks.getGymPartTimeStatus()
            or { used = 0, maximum = 2, remaining = 2, journalUnlocked = {} }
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
        return UI.Button { text = text, width = "100%", height = 34, fontSize = 10,
            backgroundColor = { 0, 0, 0, 0 }, textColor = Theme.accentDark,
            borderWidth = 1, borderColor = Theme.line, onClick = onClick }
    end

    local function RenderHome(status)
        content:AddChild(UI.Panel { width = "100%", minHeight = 520,
            paddingHorizontal = 18, paddingVertical = 18, gap = 14,
            backgroundColor = Theme.header,
            children = {
                UI.Panel { width = "100%", minHeight = 190,
                    paddingHorizontal = 18, paddingVertical = 18, gap = 12,
                    backgroundColor = Theme.surfaceRaised, borderWidth = 2,
                    borderColor = Theme.lineStrong, children = {
                        Label("自动值班", { fontSize = 22, fontWeight = "bold" }),
                        Label("打一班临时工，赚点活钱。\n偶尔会碰见熟人，也会记下一些健身房见闻。", {
                            width = "100%", fontSize = 13, lineHeight = 1.5, fontColor = Theme.muted }),
                        Label(string.format("本月 %d / %d · 约34秒 · 精力 -%d",
                            status.used or 0, status.maximum or 2, status.energyCost or 5), {
                            fontSize = 12, fontWeight = "bold", fontColor = Theme.accentDark }),
                    } },
            } })
        footer:AddChild(UI.Button {
            text = status.canStart and "开始值班  →" or "本月临时班已接满",
            width = "100%", height = 42, fontSize = 11, fontWeight = "bold",
            disabled = not status.canStart, backgroundColor = Theme.header,
            textColor = Theme.textOnDark, borderWidth = 2, borderColor = Theme.accent,
            onClick = function()
                local shift, failure = callbacks.onStartGymPartTime()
                message = failure
                if shift then page = "shift" end
                Render()
            end,
        })
        footer:AddChild(JournalButton(string.format("查看值班日志  %d / %d",
            status.journalCount or 0, status.journalTotal or 0), function()
            page = "journal"; selectedCategory = nil; Render()
        end))
        footer:AddChild(JournalButton("暂不兼职", function() CloseModal(false) end))
    end

    local function RenderShift(shift)
        local time = Label(Components.FormatTime(shift.remainingTime), {
            width = "100%", textAlign = "center", fontSize = 17,
            fontWeight = "bold", whiteSpace = "nowrap" })
        local income = MoneyDisplay.Amount(shift.currentIncome or shift.baseReward or 0,
            { fontSize = 17, showIcon = false, fontColor = Theme.accentDark })
        local fill = UI.Panel { height = 8, width = "0%", backgroundColor = Theme.accent }
        local percent = Label("0%", { width = 46, flexShrink = 0, textAlign = "right",
            fontSize = 14, fontWeight = "bold" })
        refs.time, refs.income, refs.progress, refs.percent = time, income, fill, percent

        local workCard = UI.Panel { position = "absolute", left = 12, right = 12,
            top = 102, bottom = 58, paddingHorizontal = 14, paddingVertical = 12,
            backgroundColor = Theme.surfaceRaised, borderWidth = 2,
            borderColor = Theme.lineStrong, children = {} }
        workCard:AddChild(UI.Panel { width = "100%", height = 40,
            flexDirection = "row", alignItems = "center", gap = 10,
            children = { Icon("clock", 26), Label("正在值班……", {
                fontSize = 17, fontWeight = "bold" }) } })
        local logFrame = UI.Panel { width = "100%", height = 250,
            position = "relative", paddingHorizontal = 12, paddingVertical = 8,
            backgroundColor = Theme.surface, borderWidth = 1, borderColor = Theme.line }
        local logs = shift.logs or {}
        if #logs == 0 then
            logFrame:AddChild(Label("先在前台站一会儿。", { width = "100%", paddingVertical = 70,
                textAlign = "center", fontSize = 12, fontColor = Theme.muted }))
        end
        for _, item in ipairs(logs) do
            logFrame:AddChild(UI.Panel { width = "77%", height = 43, paddingVertical = 8,
                flexDirection = "row", alignItems = "center", gap = 13,
                borderBottomWidth = 1, borderBottomColor = Theme.surfaceMuted,
                children = {
                    Label(item.time or "", { width = 50, flexShrink = 0, fontSize = 11,
                        fontColor = Theme.muted, whiteSpace = "nowrap" }),
                    Label(item.text or "", { flexGrow = 1, minWidth = 0, fontSize = 12,
                        maxLines = 1, whiteSpace = "nowrap" }),
                } })
        end
        workCard:AddChild(logFrame)
        -- 本班抽中的 NPC 固定作为右下角贴纸展示；不参与日志排版。
        if shift.npcSticker then
            local sticker = Components.NpcSticker(shift.npcSticker)
            if sticker then logFrame:AddChild(sticker) end
        end
        shiftStage:AddChild(UI.Panel { position = "absolute", left = 12, right = 12, top = 10,
            height = 82, flexDirection = "row", backgroundColor = Theme.surfaceRaised,
            borderWidth = 2, borderColor = Theme.lineStrong, children = {
                UI.Panel { flexGrow = 2, flexBasis = 0, minWidth = 0,
                    paddingHorizontal = 12, justifyContent = "center", gap = 8,
                    borderRightWidth = 1, borderRightColor = Theme.line, children = {
                        UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
                            children = { Icon("liveStatus", 24), Label("本班进度", {
                                fontSize = 12, fontWeight = "bold" }) } },
                        UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
                            children = { UI.Panel { flexGrow = 1, minWidth = 0, height = 8,
                                backgroundColor = Theme.surfaceMuted, borderWidth = 1,
                                borderColor = Theme.lineStrong, children = { fill } }, percent } },
                    } },
                UI.Panel { flexGrow = 1, flexBasis = 0, minWidth = 0,
                    justifyContent = "center", alignItems = "center", gap = 5,
                    borderRightWidth = 1, borderRightColor = Theme.line, children = {
                        UI.Panel { flexDirection = "row", alignItems = "center", gap = 7,
                            children = { Icon("gymMoney", 22), Label("本班收入", {
                                fontSize = 11, fontWeight = "bold" }) } }, income,
                    } },
                UI.Panel { flexGrow = 1, flexBasis = 0, minWidth = 0,
                    justifyContent = "center", alignItems = "center", gap = 5, children = {
                        UI.Panel { flexDirection = "row", alignItems = "center", gap = 7,
                            children = { Icon("clock", 22), Label("剩余时间", {
                                fontSize = 11, fontWeight = "bold" }) } }, time,
                    } },
            } })
        shiftStage:AddChild(workCard)
        shiftStage:AddChild(UI.Panel { position = "absolute", left = 0, right = 0,
            top = 468, height = 40, zIndex = 60,
            justifyContent = "center", alignItems = "center", pointerEvents = "box-none",
            children = {
                UI.Button { width = 184, height = 36, text = "中途退出", fontSize = 12,
                    backgroundColor = Theme.surfaceRaised, hoverBackgroundColor = Theme.surface,
                    textColor = Theme.text, borderWidth = 1, borderColor = Theme.lineStrong,
                    onClick = function() exitConfirm = true; Render() end },
            } })
        RefreshDynamic(shift)
    end

    local function RenderExit()
        content:AddChild(UI.Panel { width = "100%", minHeight = 520,
            padding = 20, justifyContent = "center", backgroundColor = Theme.header,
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
        local settlement = UI.Panel { width = "100%", height = 520,
            position = "relative", backgroundColor = Theme.header }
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
        settlement:AddChild(UI.Panel { position = "absolute", left = 0, right = 0, top = 0,
            height = 96, paddingHorizontal = 22, flexDirection = "row", alignItems = "center", gap = 15,
            backgroundColor = Theme.header, children = {
                UI.Panel { width = 74, height = 74, flexShrink = 0,
                    justifyContent = "center", alignItems = "center",
                    children = { Icon("ribbon", 62) } },
                UI.Panel { flexGrow = 1, minWidth = 0, gap = 3, children = {
                    Label("兼职结束", { fontSize = 24, fontWeight = "bold", fontColor = Theme.textOnDark }),
                    UI.Panel { flexDirection = "row", alignItems = "center", gap = 10, children = {
                        Label("工资", { fontSize = 17, fontColor = Theme.textOnDark }),
                        Label(string.format("+%d 活钱", shift.pendingReward or 0), {
                            fontSize = 18, fontWeight = "bold", fontColor = Theme.accent }),
                    } },
                } },
            } })
        local body = UI.Panel { position = "absolute", left = 14, right = 14, top = 110,
            height = 270, padding = 12, flexDirection = "row", gap = 16,
            backgroundColor = Theme.surfaceRaised, borderWidth = 2,
            borderColor = Theme.lineStrong }
        local discoveries = UI.Panel { flexGrow = 1, flexBasis = 0, minWidth = 0,
            paddingRight = 14, gap = 7, borderRightWidth = 1, borderRightColor = Theme.line }
        discoveries:AddChild(Label("今日见闻", { fontSize = 16, fontWeight = "bold" }))
        for _, item in ipairs(shift.discoveries or {}) do
            discoveries:AddChild(UI.Panel { width = "100%", height = 49,
                paddingHorizontal = 9, flexDirection = "row", alignItems = "center", gap = 8,
                backgroundColor = Theme.surfaceRaised, borderWidth = 1, borderColor = Theme.line, children = {
                    Icon(item.icon, 25),
                    Label(item.title, { flexGrow = 1, minWidth = 0, fontSize = 11,
                        maxLines = 1, whiteSpace = "nowrap" }),
                    Label(item.isNew and "NEW" or "+2", { width = 34, textAlign = "right",
                        fontSize = 11, fontWeight = "bold",
                        fontColor = item.isNew and Theme.accentDark or Theme.muted }),
                } })
        end
        body:AddChild(discoveries)
        local journal = UI.Panel { flexGrow = 1.18, flexBasis = 0, minWidth = 0, gap = 9 }
        journal:AddChild(UI.Panel { width = "100%", flexDirection = "row", alignItems = "center",
            children = {
                Label("值班日志", { flexGrow = 1, fontSize = 16, fontWeight = "bold" }),
                Label(string.format("%d / %d", previewTotal, status.journalTotal or 0), {
                    fontSize = 13, fontWeight = "bold", fontColor = Theme.accentDark }),
            } })
        for _, category in ipairs(GymPartTimeData.JournalCategories or {}) do
            local count = previewCategory[category.id] or 0
            journal:AddChild(UI.Panel { width = "100%", height = 38,
                flexDirection = "row", alignItems = "center", gap = 8, children = {
                    Icon(category.icon, 22),
                    Label(category.name, { width = 72, flexShrink = 0, fontSize = 11 }),
                    UI.ProgressBar { flexGrow = 1, minWidth = 0, height = 7,
                        value = count, max = math.max(1, category.target), showLabel = false,
                        fillColor = Theme.accent, borderWidth = 0, borderRadius = 0 },
                    Label(string.format("%d / %d", count, category.target), {
                        width = 48, textAlign = "right", fontSize = 11, fontWeight = "bold" }),
                } })
        end
        body:AddChild(journal)
        settlement:AddChild(body)
        settlement:AddChild(UI.Panel { position = "absolute", left = 22, right = 22,
            top = 394, height = 58, paddingHorizontal = 13,
            flexDirection = "row", alignItems = "center", gap = 11,
            backgroundColor = Theme.surfaceRaised, borderWidth = 2, borderColor = Theme.lineStrong,
            children = {
                Icon("ribbon", 27),
                Label(reward and ("解锁奖励：" .. reward.name .. " · " .. reward.description)
                    or "本班记录已归档。下一项日志奖励仍在前面。", {
                    flexGrow = 1, minWidth = 0, fontSize = 12,
                    fontWeight = reward and "bold" or nil, maxLines = 2 }),
            } })
        settlement:AddChild(UI.Panel { position = "absolute", left = 72, right = 72,
            top = 466, height = 42, zIndex = 60,
            flexDirection = "row", gap = 18, children = {
                UI.Button { text = "结束兼职  →", flexGrow = 1, height = 42,
                    fontSize = 12, fontWeight = "bold", backgroundColor = Theme.header,
                    textColor = Theme.textOnDark, borderWidth = 2, borderColor = Theme.lineStrong,
                    onClick = function()
                if not shift.settled then
                    local settled, failure = callbacks.onSettleGymPartTime()
                    if not settled then message = failure; Render(); return end
                end
                CloseModal(true)
                    end },
                UI.Button { text = "查看日志", flexGrow = 1, height = 42,
                    fontSize = 12, backgroundColor = Theme.surfaceRaised,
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
        if not selectedCategory then
            content:AddChild(JournalView.BuildOverview(status, {
                onBack = function()
                    local shift = status.currentShift
                    page = shift and shift.completed and "settlement" or "home"
                    Render(); scroll:ScrollToTop()
                end,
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
                    onBack = function()
                        selectedCategory = nil; selectedJournalEntry = nil
                        Render(); scroll:ScrollToTop()
                    end,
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
        header:ClearChildren(); content:ClearChildren(); footer:ClearChildren()
        shiftStage:ClearChildren(); bodyHost:ClearChildren()
        local status = Status()
        local shift = status.currentShift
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
        if message then content:AddChild(Label(message, { width = "100%", padding = 8,
            fontSize = 9, fontColor = Theme.danger, backgroundColor = Theme.accentSoft })) end
        UI.MarkLayoutDirty()
    end

    modal = UI.Modal { title = "健身房兼职", size = "md", isOpen = false,
        closeOnOverlay = false, closeOnEscape = false, showCloseButton = false,
        borderRadius = 0, borderWidth = 2, borderColor = Theme.lineStrong,
        headerBgColor = Theme.header, titleTextColor = Theme.textOnDark,
        contentBgColor = Theme.header,
        headerStripeColor = Theme.accent, headerStripeHeight = 2,
        contentPadding = { 0, 0, 0, 0 }, contentGap = 0,
        footerPadding = { 6, 12, 9, 12 }, children = { header, bodyHost } }
    modal:SetFooter(footer)

    function modal:OpenPartTime()
        opened = true; message = nil; exitConfirm = false
        selectedCategory = nil; selectedJournalEntry = nil
        local status = Status()
        local shift = status.currentShift
        page = shift and (shift.completed and "settlement" or "shift") or "home"
        if callbacks.onSetGymPartTimeTickListener then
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
