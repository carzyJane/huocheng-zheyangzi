local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local MoneyDisplay = require("ui.MoneyDisplay")
local PixelIcon = require("ui.PixelIcon")
local Components = require("ui.GymPartTimeComponents")
local Games = require("ui.GymPartTimeGames")
local NpcData = require("data.NpcData")
local GymPartTimeData = require("data.GymPartTimeData")

local GymPartTimePanel = {}
local Label = Components.Label

local function FindActiveEvent(shift)
    for _, event in ipairs(shift and shift.events or {}) do
        if event.id == shift.activeEventId and event.state == "active" then return event end
    end
    return nil
end

function GymPartTimePanel.Build(state, callbacks)
    callbacks = callbacks or {}
    local topContent = UI.Panel { width = "100%", flexShrink = 0 }
    local content = UI.Panel { width = "100%", gap = 9 }
    local overlay = UI.Panel {
        position = "absolute", left = 0, right = 0, top = 0, bottom = 0,
        pointerEvents = "box-none",
    }
    local bodyScroll = UI.ScrollView {
        width = "100%", height = "100%", scrollY = true, showScrollbar = false,
        children = { content },
    }
    local bodyHost = UI.Panel {
        width = "100%", height = 390, flexShrink = 1,
        position = "relative",
        children = { bodyScroll, overlay },
    }
    local footer = UI.Panel { width = "100%" }
    local modal = nil
    local message = nil
    local exitConfirm = false
    local opened = false
    local uiState = { selectedMatchItemId = nil }
    local dynamicRefs = {}
    local dynamicCache = {}
    local lastPageKind = nil

    local function Status()
        return callbacks.getGymPartTimeStatus and callbacks.getGymPartTimeStatus()
            or { used = 0, remaining = 2, maximum = 2 }
    end

    local Render = nil

    local function FindActiveShiftEvent(shift)
        return FindActiveEvent(shift)
    end

    local function PageKind(shift)
        if not shift then return "empty" end
        if shift.completed then return "settlement" end
        if exitConfirm then return "exit-confirm" end
        if FindActiveEvent(shift) then return "event" end
        return "floor"
    end

    local function RefreshDynamic(shift)
        if not shift then return end
        local timeText = Components.FormatTime(shift.remainingTime)
        if dynamicRefs.timeLabel and dynamicCache.timeText ~= timeText then
            dynamicCache.timeText = timeText
            dynamicRefs.timeLabel:SetText(timeText)
        end
        local income = shift.completed and (shift.pendingReward or shift.currentIncome or 0)
            or (shift.currentIncome or shift.baseReward or 0)
        if dynamicRefs.incomeView and dynamicCache.income ~= income then
            dynamicCache.income = income
            MoneyDisplay.SetValue(dynamicRefs.incomeView, income)
        end
        if dynamicRefs.timingIndicator and dynamicRefs.timingTrack then
            local event = FindActiveShiftEvent(shift)
            local position = event and event.interactionType == "TIMING"
                and math.max(0, math.min(1, event.timingPosition or 0)) or nil
            local layout = dynamicRefs.timingTrack:GetLayout()
            local trackWidth = layout and layout.w or 0
            local translateX = position and trackWidth > 7
                and position * (trackWidth - 7) or nil
            if translateX and (not dynamicCache.timingX
                or math.abs(dynamicCache.timingX - translateX) >= 0.5) then
                dynamicCache.timingX = translateX
                -- Transform updates rendering only. It does not change Yoga geometry,
                -- so the moving marker cannot shake the surrounding modal.
                dynamicRefs.timingIndicator:SetStyle({ translateX = translateX })
            end
        end
    end

    local function StopTicking()
        opened = false
        if callbacks.onSetGymPartTimeTickListener then
            callbacks.onSetGymPartTimeTickListener(nil)
        end
    end

    local function LeaveNow()
        local shift = Status().currentShift
        if shift and shift.settled then
            if callbacks.onLeaveGymPartTimeSettlement then callbacks.onLeaveGymPartTimeSettlement() end
        elseif callbacks.onCancelGymPartTime then
            callbacks.onCancelGymPartTime()
        end
        StopTicking()
        modal:Close()
        if callbacks.onRefresh then callbacks.onRefresh() end
    end

    local function RequestExit()
        local shift = Status().currentShift
        if shift and not shift.settled then
            exitConfirm = true
            Render()
        else
            LeaveNow()
        end
    end

    local function Activate(eventId)
        local _, failure = callbacks.onActivateGymPartTimeEvent(eventId)
        message = failure
        uiState.selectedMatchItemId = nil
        Render()
        bodyScroll:ScrollToTop()
    end

    local function Submit(event, payload)
        local shift, failure = callbacks.onSubmitGymPartTimeInteraction(event.id, payload)
        message = failure
        if shift and event.state == "resolved" then
            uiState.selectedMatchItemId = nil
        end
        Render()
        bodyScroll:ScrollToTop()
    end

    local function RenderExitConfirmation()
        content:AddChild(UI.Panel {
            width = "100%", height = 360,
            paddingHorizontal = 10, paddingVertical = 16,
            justifyContent = "center", gap = 12,
            borderLeftWidth = 4, borderLeftColor = Theme.accentDark,
            children = {
                Label("确定结束本次兼职？", { fontSize = 15, fontWeight = "bold" }),
                Label("本次不计入本月兼职次数，也不会获得本班工资。", {
                    width = "100%", fontSize = 9, fontColor = Theme.muted }),
                UI.Panel { width = "100%", flexDirection = "row", gap = 8, children = {
                    UI.Button { text = "继续值班", flexGrow = 1, height = 40,
                        backgroundColor = Theme.header, textColor = Theme.textOnDark,
                        borderWidth = 2, borderColor = Theme.accent,
                        onClick = function() exitConfirm = false; Render() end },
                    UI.Button { text = "退出", flexGrow = 1, height = 40,
                        backgroundColor = Theme.surfaceRaised, textColor = Theme.muted,
                        borderWidth = 1, borderColor = Theme.line, onClick = LeaveNow },
                } },
            },
        })
    end

    local function RenderFloor(shift)
        local sticker = GymPartTimeData.GetDecorativeSticker(shift.decorativeStickerId)
        content:AddChild(Components.FloorHeading(shift, sticker))
        content:AddChild(Components.EventQueue(shift, Activate))
        if shift.timeExpired then
            content:AddChild(Label("本班时间已到，处理完手上的事情就可以下班。", {
                width = "100%", padding = 8, fontSize = 8,
                textAlign = "center", fontColor = Theme.accentDark,
                backgroundColor = Theme.accentSoft }))
        end
        footer:AddChild(Components.ExitButton(RequestExit))
    end

    local function RenderNpcIntro(event)
        if not event.npcId then return end
        local npc = NpcData.Get(event.npcId)
        if not npc then return end
        local imagePath = npc.profilePortrait or npc.portrait or npc.fullBodyPortrait
        content:AddChild(UI.Panel {
            width = "100%", minHeight = 70,
            paddingHorizontal = 8, paddingVertical = 6,
            flexDirection = "row", alignItems = "center", gap = 9,
            backgroundColor = Theme.backgroundSecondary,
            children = {
                UI.Panel { width = 58, height = 64, flexShrink = 0,
                    backgroundImage = imagePath, backgroundFit = "contain" },
                UI.Panel { flexGrow = 1, minWidth = 0, gap = 3, children = {
                    Label(npc.name or "熟人", {
                        fontSize = 10, fontWeight = "bold", fontColor = Theme.accentDark }),
                    Label(event.relationLine or event.prompt or "正好碰见了。", {
                        width = "100%", fontSize = 9, maxLines = 3 }),
                    (event.npcIntroRemaining or 0) > 0 and Label("倒计时已暂停", {
                        fontSize = 7, fontColor = Theme.muted }) or nil,
                } },
            },
        })
    end

    local function ReturnToFloor()
        callbacks.onReturnGymPartTimeFloor()
        uiState.selectedMatchItemId = nil
        message = nil
        Render()
        bodyScroll:ScrollToTop()
    end

    local function RenderActiveEvent(event)
        content:AddChild(Components.EventHeader(event))
        RenderNpcIntro(event)
        content:AddChild(Games.Build(event, {
            submit = function(payload) Submit(event, payload) end,
            rerender = Render,
            dynamicRefs = dynamicRefs,
        }, uiState))
        if message then
            content:AddChild(Label(message, {
                width = "100%", padding = 8, fontSize = 9,
                backgroundColor = Theme.accentSoft, fontColor = Theme.accentDark,
                borderLeftWidth = 3, borderLeftColor = Theme.accentDark }))
        end
        footer:AddChild(UI.Button {
            text = "先回现场看看", width = "100%", height = 30,
            borderWidth = 0, backgroundColor = { 0, 0, 0, 0 },
            textColor = Theme.muted, fontSize = 8, onClick = ReturnToFloor,
        })
    end

    local function SettlementRow(icon, label, value, emphasized)
        return UI.Panel {
            width = "100%", height = emphasized and 38 or 30,
            paddingHorizontal = 4,
            flexDirection = "row", alignItems = "center", gap = 7,
            borderBottomWidth = 1, borderBottomColor = Theme.line,
            children = {
                UI.Panel { width = 24, height = 24, flexShrink = 0,
                    justifyContent = "center", alignItems = "center",
                    children = { PixelIcon.Build(icon, emphasized and 20 or 18) } },
                Label(label, { flexGrow = 1, minWidth = 0, fontSize = 9,
                    maxLines = 1, whiteSpace = "nowrap", wordBreak = "normal",
                    fontWeight = emphasized and "bold" or nil }),
                Label(tostring(value), { width = 72, flexShrink = 0,
                    textAlign = "right", whiteSpace = "nowrap", wordBreak = "normal",
                    fontSize = emphasized and 12 or 10, fontWeight = "bold",
                    fontColor = emphasized and Theme.accentDark or Theme.text }),
            },
        }
    end

    local function SettlementStat(icon, label, value, accent)
        return UI.Panel { flexGrow = 1, flexBasis = 0, minWidth = 0,
            height = 62, justifyContent = "center", alignItems = "center", gap = 2,
            children = {
                PixelIcon.Build(icon, 18),
                Label(tostring(value), { fontSize = 13, fontWeight = "bold",
                    fontColor = accent or Theme.text,
                    whiteSpace = "nowrap", wordBreak = "normal", flexShrink = 0 }),
                Label(label, { fontSize = 8, fontColor = Theme.muted,
                    whiteSpace = "nowrap", wordBreak = "normal", flexShrink = 0 }),
            } }
    end

    local function FinishAndLeave()
        local shift, failure = callbacks.onSettleGymPartTime()
        if not shift then message = failure; Render(); return end
        LeaveNow()
    end

    local function RenderSettlement(shift, status)
        local sticker = GymPartTimeData.GetDecorativeSticker(shift.decorativeStickerId)
        local settlementFrame = UI.Panel {
            width = "100%", gap = 8,
        }
        settlementFrame:AddChild(UI.Panel { width = "100%", minHeight = 104,
            paddingVertical = 5,
            flexDirection = "row", alignItems = "center",
            children = {
                UI.Panel { flexGrow = 1, flexBasis = 0, minWidth = 0, height = 96,
                    flexDirection = "row", justifyContent = "center", alignItems = "center",
                    gap = 10, children = {
                        UI.Panel { width = 48, height = 48, flexShrink = 0,
                            justifyContent = "center", alignItems = "center",
                            backgroundColor = Theme.backgroundSecondary,
                            children = { PixelIcon.Build(PixelIcon.Paths.gymDumbbell, 38) } },
                        UI.Panel { minWidth = 0, gap = 3, children = {
                            Label("兼职结束", { fontSize = 16, fontWeight = "bold",
                                whiteSpace = "nowrap", wordBreak = "normal", flexShrink = 0 }),
                            Label("今天这班辛苦了。", {
                                fontSize = 8, fontColor = Theme.muted,
                                whiteSpace = "nowrap", wordBreak = "normal", flexShrink = 0 }),
                            Label(shift.evaluation or "正常下班", {
                                width = 74, flexShrink = 0, textAlign = "center",
                                paddingHorizontal = 5, paddingVertical = 4,
                                fontSize = 9, fontWeight = "bold",
                                whiteSpace = "nowrap", wordBreak = "normal",
                                fontColor = Theme.accentDark, backgroundColor = Theme.accentSoft }),
                        } },
                } },
                UI.Panel { flexGrow = 1, flexBasis = 0, minWidth = 0, height = 96,
                    justifyContent = "center", alignItems = "center", children = {
                        sticker and sticker.asset and UI.Panel {
                            width = 150, height = 96, flexShrink = 0,
                            pointerEvents = "none",
                            backgroundImage = sticker.asset,
                            backgroundFit = "contain",
                        } or nil,
                    } },
            },
            })
        local resultFrame = UI.Panel {
            width = "100%", gap = 0,
            borderWidth = 2, borderColor = Theme.lineStrong,
        }
        resultFrame:AddChild(UI.Panel { width = "100%", height = 64,
            flexDirection = "row", alignItems = "center",
            borderBottomWidth = 1, borderBottomColor = Theme.line,
            children = {
                SettlementStat(PixelIcon.Paths.clip, "处理", shift.resolvedCount or 0),
                UI.Divider { orientation = "vertical", thickness = 1,
                    color = Theme.line, spacing = 5 },
                SettlementStat(PixelIcon.Paths.clock, "及时", shift.timelyCount or 0,
                    Theme.accentDark),
                UI.Divider { orientation = "vertical", thickness = 1,
                    color = Theme.line, spacing = 5 },
                SettlementStat(PixelIcon.Paths.warning, "遗漏", shift.expiredCount or 0,
                    (shift.expiredCount or 0) > 0 and Theme.danger or Theme.text),
            } })
        resultFrame:AddChild(UI.Panel { width = "100%", paddingHorizontal = 8,
            paddingVertical = 5, gap = 0,
            backgroundColor = Theme.surfaceRaised, children = {
                SettlementRow(PixelIcon.Paths.gymMoney, "基础工资", "+" .. tostring(shift.baseReward or 0)),
                SettlementRow(PixelIcon.Paths.ribbon, "表现奖励", "+" .. tostring(shift.performanceBonus or 0)),
                (shift.npcBonusEarned or 0) > 0 and SettlementRow(
                    PixelIcon.Paths.relationship, "熟人委托", "+" .. tostring(shift.npcBonusEarned)) or nil,
                SettlementRow(PixelIcon.Paths.gymMoney, "本班收入",
                    "+" .. tostring(shift.totalReward or shift.pendingReward or 0), true),
            } })
        resultFrame:AddChild(SettlementRow(PixelIcon.Paths.calendar, "本月兼职",
            string.format("%d / %d", (status.used or 0) + (shift.settled and 0 or 1), status.maximum or 2), true))
        settlementFrame:AddChild(resultFrame)
        content:AddChild(settlementFrame)
        if message then content:AddChild(Label(message, {
            width = "100%", padding = 7, fontSize = 9,
            fontColor = Theme.danger, backgroundColor = Theme.accentSoft })) end
        footer:AddChild(UI.Button {
            text = "结束兼职  →", width = "100%", height = 42,
            fontSize = 11, fontWeight = "bold",
            backgroundColor = Theme.header, textColor = Theme.textOnDark,
            borderWidth = 2, borderColor = Theme.accent,
            onClick = shift.settled and LeaveNow or FinishAndLeave,
        })
    end

    Render = function()
        if not opened then return end
        dynamicRefs = {}
        dynamicCache = {}
        topContent:ClearChildren()
        content:ClearChildren()
        footer:ClearChildren()
        overlay:ClearChildren()
        local status = Status()
        local shift = status.currentShift
        local pageKind = PageKind(shift)
        local pageChanged = pageKind ~= lastPageKind
        if pageChanged and pageKind == "settlement" then
            -- An interaction can finish on the same tick as the timer. Do not carry
            -- that stale "shift ended" failure into the settlement summary.
            message = nil
        end
        if not shift then
            content:AddChild(Label(message or "当前没有正在进行的临时班。", {
                width = "100%", padding = 20,
                textAlign = "center", fontColor = Theme.muted }))
            lastPageKind = pageKind
            if pageChanged then bodyScroll:ScrollToTop() end
            return
        end
        topContent:AddChild(Components.StatusBar(shift, dynamicRefs))
        if shift.completed then
            RenderSettlement(shift, status)
        elseif exitConfirm then
            RenderExitConfirmation()
        else
            local active = FindActiveEvent(shift)
            if active then RenderActiveEvent(active) else RenderFloor(shift) end
        end
        local sticker = Components.NpcSticker(shift.activeSticker)
        if sticker then overlay:AddChild(sticker) end
        lastPageKind = pageKind
        RefreshDynamic(shift)
        UI.MarkLayoutDirty()
        if pageChanged then bodyScroll:ScrollToTop() end
    end

    modal = UI.Modal {
        title = "健身房兼职", size = "md", isOpen = false,
        closeOnOverlay = false, closeOnEscape = false, showCloseButton = false,
        borderRadius = 0, borderWidth = 2, borderColor = Theme.lineStrong,
        headerBgColor = Theme.header, titleTextColor = Theme.textOnDark,
        headerStripeColor = Theme.accent, headerStripeHeight = 2,
        contentPadding = { 8, 12, 8, 12 }, contentGap = 8,
        footerPadding = { 6, 12, 8, 12 },
        children = { topContent, bodyHost },
    }
    modal:SetFooter(footer)

    function modal:OpenPartTime()
        message = nil
        exitConfirm = false
        uiState.selectedMatchItemId = nil
        local shift, failure = callbacks.onStartGymPartTime()
        if not shift then message = failure or "暂时没有可接的临时班。" end
        opened = true
        if callbacks.onSetGymPartTimeTickListener then
            callbacks.onSetGymPartTimeTickListener(function(structureChanged)
                if not opened then return end
                local shift = Status().currentShift
                if structureChanged then
                    Render()
                else
                    RefreshDynamic(shift)
                end
            end)
        end
        Render()
        bodyScroll:ScrollToTop()
        self:Open()
    end

    return modal
end

return GymPartTimePanel
