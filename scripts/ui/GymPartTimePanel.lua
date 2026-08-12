local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")
local MoneyDisplay = require("ui.MoneyDisplay")
local Components = require("ui.GymPartTimeComponents")
local GymPartTimeData = require("data.GymPartTimeData")

local GymPartTimePanel = {}
local Label = Components.Label

local function Icon(path, size)
    return PixelIcon.Build(PixelIcon.Paths[path] or PixelIcon.Paths.clip, size or 20)
end

function GymPartTimePanel.Build(state, callbacks)
    callbacks = callbacks or {}
    local header = UI.Panel { width = "100%" }
    local content = UI.Panel { width = "100%", gap = 10 }
    local footer = UI.Panel { width = "100%", gap = 6 }
    local scroll = UI.ScrollView { width = "100%", height = 420, scrollY = true,
        showScrollbar = false, children = { content } }
    local modal, opened = nil, false
    local page = "home"
    local selectedCategory = nil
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
    end

    local function JournalButton(text, onClick)
        return UI.Button { text = text, width = "100%", height = 34, fontSize = 10,
            backgroundColor = { 0, 0, 0, 0 }, textColor = Theme.accentDark,
            borderWidth = 1, borderColor = Theme.line, onClick = onClick }
    end

    local function RenderHome(status)
        content:AddChild(UI.Panel { width = "100%", minHeight = 130,
            paddingHorizontal = 10, paddingVertical = 14, gap = 8,
            borderBottomWidth = 1, borderBottomColor = Theme.line,
            children = {
                Label("自动值班", { fontSize = 20, fontWeight = "bold" }),
                Label("打一班临时工，赚点活钱。\n偶尔会碰见熟人，也会记下一些健身房见闻。", {
                    width = "100%", fontSize = 11, lineHeight = 1.5, fontColor = Theme.muted }),
                Label(string.format("本月 %d / %d · 约34秒 · 精力 -%d",
                    status.used or 0, status.maximum or 2, status.energyCost or 5), {
                    fontSize = 10, fontColor = Theme.accentDark }),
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
            width = 62, textAlign = "right", fontSize = 16, fontWeight = "bold" })
        local income = MoneyDisplay.Amount(shift.currentIncome or shift.baseReward or 0,
            { fontSize = 15, showIcon = false, fontColor = Theme.accentDark })
        local fill = UI.Panel { height = 5, width = "0%", backgroundColor = Theme.accent }
        refs.time, refs.income, refs.progress = time, income, fill
        header:AddChild(UI.Panel { width = "100%", paddingHorizontal = 8, paddingBottom = 8, gap = 6,
            children = {
                UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", children = {
                    Label("本班收入", { flexGrow = 1, fontSize = 9, fontColor = Theme.muted }), income,
                    Label("剩余", { marginLeft = 18, fontSize = 9, fontColor = Theme.muted }), time,
                } },
                UI.Panel { width = "100%", height = 5, backgroundColor = Theme.backgroundSecondary,
                    children = { fill } },
            } })
        content:AddChild(Label("正在值班……", { fontSize = 19, fontWeight = "bold", paddingTop = 8 }))
        content:AddChild(Label("健身房没有真正安静的时候。", { fontSize = 10, fontColor = Theme.muted }))
        local logs = shift.logs or {}
        if #logs == 0 then
            content:AddChild(Label("先在前台站一会儿。", { width = "100%", paddingVertical = 28,
                textAlign = "center", fontSize = 11, fontColor = Theme.muted }))
        end
        for _, item in ipairs(logs) do
            content:AddChild(UI.Panel { width = "100%", minHeight = 42, paddingVertical = 8,
                flexDirection = "row", gap = 10, borderBottomWidth = 1, borderBottomColor = Theme.line,
                children = {
                    Label(item.time or "", { width = 45, flexShrink = 0, fontSize = 8, fontColor = Theme.muted }),
                    Label(item.text or "", { flexGrow = 1, minWidth = 0, fontSize = 11 }),
                } })
        end
        if shift.activeSticker then
            local sticker = Components.NpcSticker(shift.activeSticker)
            if sticker then content:AddChild(sticker) end
        end
        footer:AddChild(UI.Panel { width = "100%", paddingTop = 8,
            borderTopWidth = 1, borderTopColor = Theme.line,
            children = { JournalButton("中途退出", function() exitConfirm = true; Render() end) } })
        RefreshDynamic(shift)
    end

    local function RenderExit()
        content:AddChild(UI.Panel { width = "100%", minHeight = 300,
            justifyContent = "center", gap = 12, children = {
                Label("确定中途退出？", { fontSize = 18, fontWeight = "bold" }),
                Label("本班不计次数，也不会获得工资、见闻或日志奖励。", {
                    width = "100%", fontSize = 11, lineHeight = 1.5, fontColor = Theme.muted }),
            } })
        footer:AddChild(UI.Button { text = "继续值班", width = "100%", height = 40,
            backgroundColor = Theme.header, textColor = Theme.textOnDark,
            onClick = function() exitConfirm = false; Render() end })
        footer:AddChild(JournalButton("确认退出", function()
            callbacks.onCancelGymPartTime(); page = "home"; exitConfirm = false; CloseModal(false)
        end))
    end

    local function RenderSettlement(shift)
        content:AddChild(Label("兼职结束", { fontSize = 21, fontWeight = "bold", paddingTop = 8 }))
        content:AddChild(Label(shift.shiftDescription or "今天这班辛苦了。", {
            fontSize = 11, fontColor = Theme.muted }))
        content:AddChild(UI.Panel { width = "100%", paddingVertical = 12,
            borderTopWidth = 1, borderBottomWidth = 1,
            borderTopColor = Theme.line, borderBottomColor = Theme.line, gap = 7,
            children = {
                Label(string.format("基础工资                         +%d", shift.baseReward or 0), { fontSize = 11 }),
                Label(string.format("本班额外                         +%d", shift.bonusReward or 0), { fontSize = 11 }),
                (shift.duplicateTip or 0) > 0 and Label(string.format("重复见闻小费                     +%d", shift.duplicateTip), { fontSize = 11 }) or nil,
                Label(string.format("本班收入                         +%d 活钱", shift.pendingReward or 0), {
                    fontSize = 14, fontWeight = "bold", fontColor = Theme.accentDark }),
            } })
        content:AddChild(Label("今日见闻", { fontSize = 15, fontWeight = "bold", paddingTop = 4 }))
        for _, item in ipairs(shift.discoveries or {}) do
            content:AddChild(UI.Panel { width = "100%", minHeight = 40, paddingVertical = 7,
                flexDirection = "row", alignItems = "center", gap = 8,
                borderBottomWidth = 1, borderBottomColor = Theme.line, children = {
                    Icon(item.icon, 22),
                    Label(item.title, { flexGrow = 1, minWidth = 0, fontSize = 11 }),
                    Label(item.isNew and "NEW" or "+2 小费", { flexShrink = 0, fontSize = 9,
                        fontWeight = "bold", fontColor = item.isNew and Theme.accentDark or Theme.muted }),
                } })
        end
        for _, reward in ipairs(shift.unlockedRewards or {}) do
            content:AddChild(UI.Panel { width = "100%", padding = 10, gap = 4,
                backgroundColor = Theme.accentSoft, borderLeftWidth = 3,
                borderLeftColor = Theme.accentDark, children = {
                    Label("★ 日志奖励解锁 · " .. reward.name, { fontSize = 11, fontWeight = "bold" }),
                    Label(reward.description, { width = "100%", fontSize = 9, fontColor = Theme.muted }),
                } })
        end
        footer:AddChild(UI.Button { text = "结束兼职  →", width = "100%", height = 42,
            fontSize = 11, fontWeight = "bold", backgroundColor = Theme.header,
            textColor = Theme.textOnDark, borderWidth = 2, borderColor = Theme.accent,
            onClick = function()
                if not shift.settled then
                    local settled, failure = callbacks.onSettleGymPartTime()
                    if not settled then message = failure; Render(); return end
                end
                CloseModal(true)
            end })
        footer:AddChild(JournalButton("查看值班日志", function()
            page = "journal"; selectedCategory = nil; Render()
        end))
    end

    local function RenderJournal(status)
        local unlocked = status.journalUnlocked or {}
        if not selectedCategory then
            content:AddChild(Label("值班日志", { fontSize = 20, fontWeight = "bold", paddingTop = 8 }))
            content:AddChild(Label(string.format("已记录 %d / %d", status.journalCount or 0,
                status.journalTotal or 0), { fontSize = 10, fontColor = Theme.muted }))
            for _, category in ipairs(GymPartTimeData.JournalCategories or {}) do
                content:AddChild(UI.Button { width = "100%", height = 58,
                    backgroundColor = { 0, 0, 0, 0 }, borderWidth = 0,
                    borderBottomWidth = 1, borderBottomColor = Theme.line,
                    onClick = function() selectedCategory = category.id; Render() end,
                    children = { UI.Panel { width = "100%", height = "100%", flexDirection = "row",
                        alignItems = "center", gap = 10, children = {
                            Icon(category.icon, 25),
                            Label(category.name, { flexGrow = 1, fontSize = 12, fontWeight = "bold" }),
                            Label(string.format("%d / %d  ›", (status.categoryProgress or {})[category.id] or 0,
                                category.target or 0), { fontSize = 10, fontColor = Theme.accentDark }),
                        } } } })
            end
        else
            local categoryName = selectedCategory
            for _, category in ipairs(GymPartTimeData.JournalCategories or {}) do
                if category.id == selectedCategory then categoryName = category.name; break end
            end
            content:AddChild(Label(categoryName, { fontSize = 19, fontWeight = "bold", paddingTop = 8 }))
            for _, entry in ipairs(GymPartTimeData.JournalEntries or {}) do
                if entry.category == selectedCategory then
                    local known = unlocked[entry.id] ~= nil
                    content:AddChild(UI.Panel { width = "100%", minHeight = 43, paddingVertical = 8,
                        flexDirection = "row", alignItems = "center", gap = 9,
                        borderBottomWidth = 1, borderBottomColor = Theme.line, children = {
                            Icon(known and entry.icon or "lock", 21),
                            Label(known and entry.title or "？？？", { fontSize = 11,
                                fontColor = known and Theme.text or Theme.muted }),
                        } })
                end
            end
        end
        footer:AddChild(JournalButton(selectedCategory and "返回分类" or "返回", function()
            if selectedCategory then selectedCategory = nil; Render()
            else
                local shift = status.currentShift
                page = shift and shift.completed and "settlement" or "home"; Render()
            end
        end))
    end

    Render = function()
        if not opened then return end
        refs, cache = {}, {}
        header:ClearChildren(); content:ClearChildren(); footer:ClearChildren()
        local status = Status()
        local shift = status.currentShift
        if exitConfirm then RenderExit()
        elseif page == "journal" then RenderJournal(status)
        elseif shift and shift.completed then page = "settlement"; RenderSettlement(shift)
        elseif shift then page = "shift"; RenderShift(shift)
        else page = "home"; RenderHome(status) end
        if message then content:AddChild(Label(message, { width = "100%", padding = 8,
            fontSize = 9, fontColor = Theme.danger, backgroundColor = Theme.accentSoft })) end
        UI.MarkLayoutDirty()
    end

    modal = UI.Modal { title = "健身房兼职", size = "md", isOpen = false,
        closeOnOverlay = false, closeOnEscape = false, showCloseButton = false,
        borderRadius = 0, borderWidth = 2, borderColor = Theme.lineStrong,
        headerBgColor = Theme.header, titleTextColor = Theme.textOnDark,
        headerStripeColor = Theme.accent, headerStripeHeight = 2,
        contentPadding = { 10, 12, 8, 12 }, contentGap = 6,
        footerPadding = { 6, 12, 9, 12 }, children = { header, scroll } }
    modal:SetFooter(footer)

    function modal:OpenPartTime()
        opened = true; message = nil; exitConfirm = false; selectedCategory = nil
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
