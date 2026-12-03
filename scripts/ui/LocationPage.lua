local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local EconomyPanel = require("ui.EconomyPanel")
local EconomySystem = require("simulation.EconomySystem")
local LocationPresentationData = require("data.LocationPresentationData")
local MonthlyHealthComponents = require("ui.MonthlyHealthComponents")
local TrainingLocationComponents = require("ui.TrainingLocationComponents")
local PermanentServiceComponents = require("ui.PermanentServiceComponents")
local NpcPreviewRow = require("ui.NpcPreviewRow")
local MoneyDisplay = require("ui.MoneyDisplay")
local StudentCareerSystem = require("simulation.StudentCareerSystem")
local NpcData = require("data.NpcData")
local ActiveBuffSystem = require("simulation.ActiveBuffSystem")
local JingTaiService = require("simulation.JingTaiService")
local ZhouKaidanService = require("simulation.ZhouKaidanService")
local HealthLocationEngine = require("simulation.HealthLocationEngine")
local CarAccidentService = require("simulation.CarAccidentService")
local CarAccidentData = require("data.CarAccidentData")
local DebtData = require("data.DebtData")
local TextLayout = require("ui.TextLayout")
local BodyInjurySystem = require("simulation.BodyInjurySystem")
local GymPartTimeEntry = require("ui.GymPartTimeEntry")

local LocationPage = {}
local TrainingChallengeService = require("simulation.TrainingChallengeService")
local PENDING_EVENT_NOTICE = "请先完成第一次事件。"

local function Money(value)
    local s = tostring(math.max(0, math.floor(value or 0))):reverse()
        :gsub("(%d%d%d)", "%1,"):reverse()
    if s:sub(1, 1) == "," then s = s:sub(2) end
    return "¥" .. s
end

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function ChangeText(change)
    if change.text then return string.format("%s　%s", change.label, change.text) end
    local delta = change.delta or 0
    return string.format("%s　%s%s", change.label, delta > 0 and "+" or "", tostring(delta))
end

local function HealthScenePresentation(location)
    local presentation = {}
    for key, value in pairs(location) do presentation[key] = value end
    presentation.description = (location.description or "")
        :gsub("本月可能遇见：[^。]+。", "")
        :gsub("本月可能遇见：[^。]+$", "")
    return presentation
end

function LocationPage.Build(state, callbacks)
    local ledger = state.currentLedger or {}
    local locations = ledger.healthLocations or {}
    state.uiState = state.uiState or {}
    state.uiState.locationPage = state.uiState.locationPage or {}
    local locationPageState = state.uiState.locationPage
    local eventModal = nil
    local noticeModal = nil
    local trainingModal = nil
    local transitioningToMoneyGuide = false
    local eventCloseButton = nil
    local trainingCloseButton = nil
    local eventFooter = nil
    local trainingFooter = nil
    local trainingRequiredFooter = nil
    local eventScrollView = nil
    local trainingScrollView = nil
    local actionsUsedLabel = nil
    local navigatingToNpc = false
    local pageNeedsRefresh = false
    local hospitalProsthesisOpen = false
    local prosthesisAdPlaying = false
    local openEventLocationId = nil
    local openTrainingLocationId = nil
    local monthClosed = ledger.settlement ~= nil or ledger.healthLocationsAutoSettled == true
    local eventContent = UI.Panel { width = "100%", gap = 10 }
    local noticeText = Label("", { fontSize = 12, fontColor = Theme.muted, whiteSpace = "normal" })
    local trainingContent = UI.Panel { width = "100%", gap = 9 }

    local function RemainingActions()
        return HealthLocationEngine.RemainingActions(state, ledger)
    end

    local function MonthlySceneActionsUsed()
        return math.min(
            HealthLocationEngine.ActionLimit(state),
            HealthLocationEngine.ActionsUsed(state, ledger)
        )
    end

    local function RefreshRemainingActionsLabel()
        if actionsUsedLabel then
            actionsUsedLabel:SetText(string.format(
                "已处理 %d / %d",
                MonthlySceneActionsUsed(),
                HealthLocationEngine.ActionLimit(state)
            ))
        end
    end

    local function TrainingEventTitle(event, title)
        local npcId = event and (event.eventNpcId
            or (event.npcIds and event.npcIds[1])
            or (event.participants and event.participants[1]))
        local npc = npcId and NpcData.Get(npcId) or nil
        if not npc then
            return Label(title, {
                width = "100%", flexShrink = 0, paddingHorizontal = 10,
                fontSize = 16, whiteSpace = "normal",
            })
        end
        local avatarChildren = {}
        if not npc.portrait then
            table.insert(avatarChildren, Label(npc.avatarText or "人", {
                fontSize = 10,
                fontWeight = "bold",
                fontColor = Theme.textOnDark,
                textAlign = "center",
            }))
        end
        return UI.Panel {
            width = "100%",
            minHeight = 34,
            flexShrink = 0,
            paddingHorizontal = 10,
            flexDirection = "row",
            alignItems = "center",
            gap = 8,
            children = {
                UI.Panel {
                    width = 30,
                    height = 30,
                    flexShrink = 0,
                    justifyContent = "center",
                    alignItems = "center",
                    borderWidth = 1,
                    borderColor = Theme.line,
                    backgroundColor = Theme.header,
                    backgroundImage = npc.portrait,
                    backgroundFit = npc.portrait and "cover" or nil,
                    children = avatarChildren,
                },
                Label(title, {
                    flexGrow = 1,
                    minWidth = 0,
                    fontSize = 16,
                    whiteSpace = "normal",
                }),
            },
        }
    end

    local function ResetTrainingScroll()
        if trainingScrollView then trainingScrollView:ScrollToTop() end
    end

    local function OpenNpcFromLocation(npcId)
        if not npcId or not callbacks.onOpenNpc or navigatingToNpc then return end
        navigatingToNpc = true
        -- Close the source modal before replacing the whole UI root. Without this guard,
        -- Modal:onClose refreshes the location page while App is already rendering the
        -- NPC profile, causing re-entrant SetRoot calls and an apparent full-page freeze.
        if trainingModal and trainingModal:IsOpen() then trainingModal:Close() end
        if eventModal and eventModal:IsOpen() then eventModal:Close() end
        if noticeModal and noticeModal:IsOpen() then noticeModal:Close() end
        callbacks.onOpenNpc(npcId)
    end

    -- A first paid action can be resolved while this page's event modal is
    -- still open. Close every local popup before App.Update changes to MONTH
    -- and mounts the guide; otherwise a destroyed-but-open Modal remains in
    -- UI's global overlay stack and swallows all subsequent taps.
    local function CloseForAutomaticMoneyGuide()
        if not callbacks.onPrepareAutomaticMoneyGuide
            or not callbacks.onPrepareAutomaticMoneyGuide() then
            return false
        end
        transitioningToMoneyGuide = true
        if trainingModal and trainingModal:IsOpen() then trainingModal:Close() end
        if eventModal and eventModal:IsOpen() then eventModal:Close() end
        if noticeModal and noticeModal:IsOpen() then noticeModal:Close() end
        return true
    end

    local function ShowNotice(message, title)
        noticeText:SetText(message)
        noticeModal:SetTitle(title or "地点提示")
        noticeModal:Open()
    end

    local function OnUnknownNpc(kind)
        if kind == "heard" then
            ShowNotice("有人在这里反复提到此人。你听说过，但还没有真正见过。", "听说过的人")
        elseif kind == "seen" then
            ShowNotice("你似乎见过此人几次，但你们还没有正式认识。", "见过的人")
        else
            ShowNotice("你暂时无法从这团像素中确认来者是谁。", "暂时无法确认")
        end
    end

    local function ShowResult(location, result)
        pageNeedsRefresh = true
        if eventScrollView then eventScrollView:ScrollToTop() end
        eventContent:ClearChildren()
        eventContent:AddChild(Label("处理结果", { fontSize = 10, fontColor = Theme.info }))
        for _, line in ipairs(result.text or {}) do
            local fontSize = 13
            local lineHeight = 1.55
            local contentWidth = math.max(180, math.min(480, UI.GetWidth()) - 40)
            eventContent:AddChild(Label(line, {
                width = "100%",
                minHeight = TextLayout.EstimateMinHeight(line, {
                    fontSize = fontSize,
                    lineHeight = lineHeight,
                    availableWidth = contentWidth,
                }),
                flexShrink = 0,
                paddingBottom = 3,
                fontSize = fontSize,
                lineHeight = lineHeight,
                verticalAlign = "top",
                whiteSpace = "normal",
                wordBreak = "break-word",
            }))
        end
        if #(result.changes or {}) > 0 then
            local changes = UI.Panel {
                width = "100%",
                padding = 10,
                gap = 5,
                backgroundColor = Theme.surfaceRaised,
                borderLeftWidth = 3,
                borderLeftColor = Theme.accentDark,
            }
            for _, change in ipairs(result.changes) do
                changes:AddChild(Label(ChangeText(change), { fontSize = 11 }))
            end
            eventContent:AddChild(changes)
        end
        eventModal:SetTitle(location.name .. " / 已处理")
        if eventFooter then eventModal:SetFooter(eventFooter) end
    end

    local function VenueRelationshipBlockReason(choice)
        local primaryNpcId = choice.npcId
        local primaryState = primaryNpcId and state.npcStates and state.npcStates[primaryNpcId]
        if choice.requiredRelationshipResult
            and (not primaryState
                or primaryState.relationshipResult ~= choice.requiredRelationshipResult) then
            return "当前关系分支不可用"
        end
        if choice.relationshipRoute == "lover" then
            for _, npcState in pairs(state.npcStates or {}) do
                if npcState.relationshipResult == "LOVER" and npcState.isActive ~= false then
                    return "你目前已经有一段需要认真对待的关系。"
                end
            end
        end
        if choice.requiresNoActiveAnomalies and next(state.activeAnomalies or {}) then
            return "当前康复疗程尚未结束"
        end
        if choice.requiresRehabBoundary then
            local gu = state.npcStates and state.npcStates.gu_huan
            local last = gu and gu.revealedFlags and gu.revealedFlags.last_rehab_intervention_month
            local now = state.time and (state.time.absoluteMonth or state.time.month) or 0
            if type(last) == "number" and now - last < 3 then return "职业边界尚未满足" end
        end
        return nil
    end

    local function ChoiceBlockReason(choice)
        return choice.relationshipRoute == "lover"
            and StudentCareerSystem.IsHighSchoolStudent(state)
            and "高中阶段暂不开放恋人分流"
            or VenueRelationshipBlockReason(choice)
            or ActiveBuffSystem.BlockReasonForChoice(state, choice)
            or JingTaiService.BlockReasonForChoice(state, choice)
            or ZhouKaidanService.BlockReasonForChoice(state, choice)
            or (choice.coldActionBlocked and "【心肌炎】期间禁止高强度训练。" or nil)
    end

    local function ChoiceIsAvailable(choice)
        return ChoiceBlockReason(choice) == nil
            and (not choice.cost or EconomySystem.CanAfford(state, choice.cost))
    end

    local function LocationHasAvailableChoice(location)
        for _, choice in ipairs(location.event and location.event.choices or {}) do
            if ChoiceIsAvailable(choice) then return true end
        end
        local npcEvent = location.npcLocationEvent or location.npcIntroEvent
        for _, choice in ipairs(npcEvent and npcEvent.choices or {}) do
            if ChoiceIsAvailable(choice) then return true end
        end
        return false
    end

    local function ShowHospitalProsthesis()
        hospitalProsthesisOpen = true
        eventModal:SetTitle("医院 / 安装义肢")
        eventContent:ClearChildren()
        eventContent:AddChild(Label("选择义肢方案", {
            fontSize = 16,
            fontWeight = "bold",
        }))
        eventContent:AddChild(Label(
            "【义肢不纳入员工医保理赔，安装费用不减免。】\n安装成功后消耗本月 1 次地点处理次数；查看方案、观看广告或暂时离开均不消耗次数。",
            { fontSize = 10, fontColor = Theme.muted, whiteSpace = "normal" }
        ))

        local accident = CarAccidentService.Ensure(state)
        local balance = EconomySystem.Balance(state)
        for _, kind in ipairs({ "basic", "sport" }) do
            local def = CarAccidentData.Prostheses[kind]
            local purpose = "prosthesis_" .. kind
            local canPay = balance >= def.cost
            local eligible = accident.loanEligibility[purpose] == true
            local interest = math.floor(
                def.cost * DebtData.CarAccidentMedicalLoan.interestRate + 0.5
            )
            local effectText = kind == "basic"
                and "健康上限 +15（不超过事故前上限）；恢复正常行走和部分腿部训练，仍不能跑步。"
                or "健康上限 +25（不超过事故前上限）；解锁跑步和绝大多数腿部训练。"
            local fundingText
            local actionText
            if canPay then
                fundingText = "当前现金 " .. Money(balance) .. "\n支付金额 " .. Money(def.cost)
                actionText = "支付并安装  " .. Money(def.cost)
            elseif eligible then
                fundingText = string.format(
                    "当前现金 %s\n借款利率 2%%　本金 %s　利息 %s　总债务 %s",
                    Money(balance), Money(def.cost), Money(interest), Money(def.cost + interest)
                )
                actionText = "使用医疗借款安装"
            else
                fundingText = string.format(
                    "当前现金 %s，钱不够。\n观看广告可解锁医疗应急借款资格。\n借款利率 2%%　本金 %s　利息 %s　总债务 %s",
                    Money(balance), Money(def.cost), Money(interest), Money(def.cost + interest)
                )
                actionText = "观看广告解锁借贷资格"
            end

            eventContent:AddChild(UI.Panel {
                width = "100%",
                padding = 12,
                gap = 7,
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                backgroundColor = Theme.surface,
                children = {
                    Label(def.title, { fontSize = 14, fontWeight = "bold" }),
                    Label(effectText, {
                        fontSize = 11,
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                    }),
                    Label(fundingText, {
                        fontSize = 9,
                        fontColor = Theme.muted,
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                    }),
                    UI.Button {
                        width = "100%",
                        height = 38,
                        text = actionText .. "  →",
                        fontSize = 10,
                        borderRadius = 0,
                        borderWidth = 1,
                        borderColor = Theme.accentDark,
                        backgroundColor = Theme.header,
                        textColor = Theme.textOnDark,
                        onClick = function()
                            if canPay or eligible then
                                local installed = callbacks.onCarAccidentInstallProsthesis(
                                    kind, not canPay, { suppressRender = true }
                                )
                                if installed then
                                    hospitalProsthesisOpen = false
                                    pageNeedsRefresh = true
                                    eventModal:Close()
                                end
                                return
                            end
                            prosthesisAdPlaying = true
                            eventModal:Close()
                            local started = callbacks.onCarAccidentWatchLoanAd(purpose, {
                                onComplete = function()
                                    prosthesisAdPlaying = false
                                    pageNeedsRefresh = true
                                end,
                            })
                            if not started then
                                prosthesisAdPlaying = false
                                ShowHospitalProsthesis()
                                eventModal:Open()
                            end
                        end,
                    },
                },
            })
        end
        if accident.adMessage then
            eventContent:AddChild(Label(accident.adMessage, {
                fontSize = 10,
                fontColor = Theme.accentDark,
                whiteSpace = "normal",
            }))
        end
        eventModal:SetFooter(eventFooter)
        UI.MarkLayoutDirty()
    end

    local function OpenLocation(location)
        if location.handled then
            local handledCount = HealthLocationEngine.LocationHandledCount(
                ledger, location.id, false
            )
            ShowNotice(string.format(
                "这个地点本月已处理%d次，本月可处理次数已用完。",
                handledCount
            ), "本月已处理")
            return
        end
        if location.locked then
            ShowNotice(ledger.pendingLocationEntry
                and PENDING_EVENT_NOTICE
                or "本月可处理次数已经用完。其他地方仍会继续运行。",
                "本月暂不可处理")
            return
        end
        local hasAvailableChoice = LocationHasAvailableChoice(location)
        if hasAvailableChoice then
            if callbacks.onCommitLocationEntry then
                if not callbacks.onCommitLocationEntry(location.id, false) then
                    ShowNotice(ledger.pendingLocationEntry
                        and PENDING_EVENT_NOTICE
                        or "本月可处理次数已经用完。",
                        "本月暂不可处理")
                    return
                end
                -- Persist the pending event before it resolves, but do not spend an action yet.
                -- Rebuilding keeps the same event available after the modal is closed.
                pageNeedsRefresh = true
            end
            RefreshRemainingActionsLabel()
        end
        openEventLocationId = location.id
        -- Viewing an unaffordable/blocked service must never trap input or spend
        -- the monthly action. The close footer remains available in every state.
        eventModal:SetFooter(eventFooter)
        local function AddChoiceButton(choice, onResolve)
            local blockedReason = ChoiceBlockReason(choice)
            local affordable = not blockedReason
                and (not choice.cost or EconomySystem.CanAfford(state, choice.cost))
            local choiceTitle = "□  " .. choice.text
            local choiceHeader = choice.cost and UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 7,
                children = {
                    Label(choiceTitle, { flexGrow = 1, fontSize = 13 }),
                    MoneyDisplay.Amount(choice.cost, {
                        fontSize = 11, iconSize = 15, fontColor = Theme.accentDark,
                    }),
                },
            } or Label(choiceTitle, { fontSize = 13 })
            local insufficientText = location.id == "STREET_STALL"
                and "活钱不够。摊主允许你站在旁边闻一会儿。"
                or "活钱不够。身体维护暂不支持赊账。"
            eventContent:AddChild(UI.Button {
                width = "100%",
                height = "auto",
                minHeight = 52,
                paddingHorizontal = 10,
                paddingVertical = 10,
                gap = 4,
                alignItems = "stretch",
                borderWidth = 1,
                borderColor = affordable and Theme.lineStrong or Theme.line,
                borderRadius = 2,
                backgroundColor = affordable and Theme.surface or Theme.surfaceMuted,
                hoverBackgroundColor = affordable and Theme.surfaceRaised or Theme.surfaceMuted,
                pressedBackgroundColor = affordable and Theme.backgroundSecondary or Theme.surfaceMuted,
                disabledBackgroundColor = Theme.surfaceMuted,
                disabled = not affordable,
                opacity = affordable and 1 or 0.62,
                onClick = affordable and function()
                    local result = onResolve(choice.id)
                    if type(result) == "table" then ShowResult(location, result) end
                end or nil,
                children = {
                    choiceHeader,
                    Label("可能方向：" .. (choice.direction or "关系变化"), {
                        fontSize = 9, fontColor = Theme.muted,
                        width = "100%", whiteSpace = "normal",
                        wordBreak = "break-word", lineHeight = 1.35,
                    }),
                    choice.coldRiskHint and Label(choice.coldRiskHint, {
                        fontSize = 9,
                        fontColor = choice.coldRiskHint:find("‼", 1, true)
                            and Theme.danger or Theme.accentDark,
                        whiteSpace = "normal",
                    }) or nil,
                    not affordable and Label(blockedReason or insufficientText, {
                        fontSize = 9,
                        fontColor = Theme.accentDark,
                    }) or nil,
                },
            })
        end

        local function ShowNpcLocationEvent(event)
            local eventLabel = event.formerLoverEvent == true and "前任偶遇"
                or (event.eventType == "FIRST_MEET" or event.type == "INTRO") and "初次相遇"
                or event.eventType == "REPEAT" and "地点偶遇"
                or "人物剧情"
            eventModal:SetTitle(location.name .. " / " .. eventLabel)
            eventContent:ClearChildren()
            eventContent:AddChild(Label(event.title, { fontSize = 16 }))
            eventContent:AddChild(Label(event.body, {
                fontSize = 12,
                fontColor = Theme.muted,
                whiteSpace = "normal",
            }))
            for _, choice in ipairs(event.choices or {}) do
                AddChoiceButton(choice, function(choiceId)
                    local result = callbacks.onResolveNpcLocationEvent(
                        location.id, event.id, choiceId, {
                            onResolved = function(result)
                                if type(result) == "table" then ShowResult(location, result) end
                            end,
                        }
                    )
                    CloseForAutomaticMoneyGuide()
                    return result
                end)
            end
        end

        eventModal:SetTitle(location.name)
        eventContent:ClearChildren()
        eventContent:AddChild(Label(location.event.title, { fontSize = 16 }))
        eventContent:AddChild(Label(location.event.body, {
            fontSize = 12,
            fontColor = Theme.muted,
            whiteSpace = "normal",
        }))
        for _, choice in ipairs(location.event.choices or {}) do
            AddChoiceButton(choice, function(choiceId)
                local result = callbacks.onResolveHealthLocation(location.id, choiceId)
                if type(result) == "table" and result.openHospitalProsthesis then
                    ShowHospitalProsthesis()
                    return nil
                end
                CloseForAutomaticMoneyGuide()
                return result
            end)
        end
        local npcLocationEvent = location.npcLocationEvent or location.npcIntroEvent
        if npcLocationEvent then
            eventContent:AddChild(UI.Panel {
                width = "100%",
                marginTop = 4,
                paddingHorizontal = 11,
                paddingVertical = 10,
                gap = 7,
                backgroundColor = Theme.backgroundSecondary,
                borderLeftWidth = 3,
                borderLeftColor = Theme.accentDark,
                children = {
                    Label(
                        location.npcLocationPrompt
                            or location.npcIntroPrompt
                            or "附近似乎发生了什么。",
                        {
                        fontSize = 11,
                        fontColor = Theme.text,
                        whiteSpace = "normal",
                    }),
                    UI.Button {
                        text = "看看发生了什么  →",
                        width = "100%",
                        height = 34,
                        fontSize = 10,
                        backgroundColor = Theme.surface,
                        textColor = Theme.text,
                        borderWidth = 1,
                        borderColor = Theme.lineStrong,
                        borderRadius = 0,
                        onClick = function() ShowNpcLocationEvent(npcLocationEvent) end,
                    },
                },
            })
        end
        eventModal:Open()
    end

    local function OpenTrainingLocation(location)
        if callbacks.onCommitLocationEntry then
            if not callbacks.onCommitLocationEntry(location.id, true) then
                ShowNotice(ledger.pendingLocationEntry
                    and PENDING_EVENT_NOTICE
                    or "本月可处理次数已经用完。",
                    "本月暂不可处理")
                return
            end
            pageNeedsRefresh = true
        end
        openTrainingLocationId = location.id
        if callbacks.onVisitTrainingLocation
            and callbacks.onVisitTrainingLocation(location.id) then
            location.status = "available"
            pageNeedsRefresh = true
        end
        RefreshRemainingActionsLabel()
        trainingModal:SetFooter(trainingRequiredFooter)
        trainingModal:SetTitle("特殊地点｜" .. location.title)
        trainingContent:ClearChildren()
        ResetTrainingScroll()

        local ShowTrainingResult = nil
        local function AddTrainingChoiceButton(choice, onResolve)
            local blockedReason = choice.relationshipRoute == "lover"
                and StudentCareerSystem.IsHighSchoolStudent(state)
                and "高中阶段暂不开放恋人分流"
                or VenueRelationshipBlockReason(choice)
                or ActiveBuffSystem.BlockReasonForChoice(state, choice)
                or JingTaiService.BlockReasonForChoice(state, choice)
                or ZhouKaidanService.BlockReasonForChoice(state, choice)
                or (choice.coldActionBlocked and "【心肌炎】期间禁止高强度训练。" or nil)
            local affordable = not choice.cost or EconomySystem.CanAfford(state, choice.cost)
            local enabled = blockedReason == nil and affordable
            local injuryWarning = BodyInjurySystem.WarningForChoice(state, choice)
            local titleChildren = {
                Label("□  " .. choice.text, { flexGrow = 1, fontSize = 13 }),
            }
            if choice.cost and choice.cost > 0 then
                table.insert(titleChildren, MoneyDisplay.Amount(choice.cost, {
                    fontSize = 10, iconSize = 14,
                    fontColor = affordable and Theme.accentDark or Theme.disabled,
                }))
            end
            trainingContent:AddChild(UI.Button {
                width = "100%",
                height = "auto",
                minHeight = 52,
                paddingHorizontal = 10,
                paddingVertical = 10,
                gap = 4,
                alignItems = "stretch",
                borderWidth = 1,
                borderColor = enabled and Theme.lineStrong or Theme.line,
                borderRadius = 0,
                backgroundColor = enabled and Theme.surface or Theme.surfaceMuted,
                hoverBackgroundColor = enabled and Theme.surfaceRaised or Theme.surfaceMuted,
                pressedBackgroundColor = enabled and Theme.backgroundSecondary or Theme.surfaceMuted,
                disabled = not enabled,
                opacity = enabled and 1 or 0.62,
                onClick = enabled and function()
                    local result = onResolve(choice.id)
                    if type(result) == "table" then ShowTrainingResult(result) end
                end or nil,
                children = {
                    UI.Panel {
                        width = "100%", flexDirection = "row", alignItems = "center",
                        gap = 8, children = titleChildren,
                    },
                    Label("可能方向：" .. (choice.direction or "训练变化"), {
                        fontSize = 9,
                        fontColor = Theme.muted,
                        width = "100%", whiteSpace = "normal",
                        wordBreak = "break-word", lineHeight = 1.35,
                    }),
                    injuryWarning and Label(injuryWarning, {
                        fontSize = 9,
                        fontColor = Theme.danger,
                        whiteSpace = "normal",
                    }) or nil,
                    choice.coldRiskHint and Label(choice.coldRiskHint, {
                        fontSize = 9,
                        fontColor = choice.coldActionBlocked and Theme.disabled
                            or (choice.coldRiskHint:find("‼", 1, true)
                                and Theme.danger or Theme.accentDark),
                        whiteSpace = "normal",
                    }) or nil,
                    blockedReason and Label(blockedReason, {
                        fontSize = 9,
                        fontColor = Theme.disabled,
                        whiteSpace = "normal",
                    }) or (not affordable and Label("活钱不够，器材暂不支持赊账。", {
                        fontSize = 9, fontColor = Theme.disabled,
                    }) or nil),
                },
            })
        end

        ShowTrainingResult = function(result)
            pageNeedsRefresh = true
            trainingContent:ClearChildren()
            ResetTrainingScroll()
            trainingContent:AddChild(Label("处理结果", {
                width = "100%", flexShrink = 0, paddingHorizontal = 10,
                fontSize = 10, fontColor = Theme.info,
            }))
            for _, line in ipairs(result.text or {}) do
                local unlockedNpcId = nil
                if line:find("已解锁：", 1, true) == 1 then
                    for _, npcId in ipairs(result.newlyIntroducedNpcIds or {}) do
                        local npc = NpcData.Get(npcId)
                        if npc and line:find(npc.name, 1, true) then
                            unlockedNpcId = npcId
                            break
                        end
                    end
                    if not unlockedNpcId then
                        for _, npcId in ipairs(NpcData.Order) do
                            local npc = NpcData.Get(npcId)
                            if npc and line:find(npc.name, 1, true) then
                                unlockedNpcId = npcId
                                break
                            end
                        end
                    end
                end
                local unlockedNpc = unlockedNpcId and NpcData.Get(unlockedNpcId) or nil
                if unlockedNpc then
                    local targetNpcId = unlockedNpcId
                    local nameStart, nameEnd = line:find(unlockedNpc.name, 1, true)
                    local prefix = line:sub(1, nameStart - 1)
                    local suffix = line:sub(nameEnd + 1)
                    trainingContent:AddChild(UI.Panel {
                        width = "100%",
                        minHeight = 28,
                        flexShrink = 0,
                        paddingHorizontal = 10,
                        flexDirection = "row",
                        alignItems = "center",
                        flexWrap = "wrap",
                        children = {
                            Label(prefix, {
                                flexShrink = 0, fontSize = 16,
                                fontWeight = "bold", whiteSpace = "nowrap",
                            }),
                            UI.Panel {
                                flexShrink = 0,
                                borderBottomWidth = 1,
                                borderBottomColor = Theme.accent,
                                cursor = "pointer",
                                onClick = function() OpenNpcFromLocation(targetNpcId) end,
                                children = {
                                    Label(unlockedNpc.name, {
                                        flexShrink = 0, fontSize = 16,
                                        fontWeight = "bold", fontColor = Theme.accent,
                                        whiteSpace = "nowrap",
                                    }),
                                },
                            },
                            suffix ~= "" and Label(suffix, {
                                flexShrink = 0, fontSize = 16,
                                fontWeight = "bold", whiteSpace = "nowrap",
                            }) or nil,
                        },
                    })
                else
                    trainingContent:AddChild(Label(line, {
                        width = "100%", flexShrink = 0, paddingHorizontal = 10,
                        fontSize = 13, lineHeight = 1.5, whiteSpace = "normal",
                    }))
                end
            end
            for _, change in ipairs(result.changes or {}) do
                trainingContent:AddChild(Label(ChangeText(change), {
                    width = "100%", flexShrink = 0, paddingHorizontal = 10,
                    fontSize = 11, fontColor = Theme.muted, whiteSpace = "normal",
                }))
            end
            trainingModal:SetTitle("特殊地点｜" .. location.title .. " · 已处理")
            if trainingFooter then trainingModal:SetFooter(trainingFooter) end
        end
        local pendingHere = HealthLocationEngine.IsPendingAction(
            ledger, HealthLocationEngine.ActionId(location.id, true)
        )
        if ledger.pendingLocationEntry and not pendingHere then
            trainingContent:AddChild(Label(PENDING_EVENT_NOTICE, {
                fontSize = 13,
                whiteSpace = "normal",
            }))
            if trainingFooter then trainingModal:SetFooter(trainingFooter) end
        elseif (RemainingActions() <= 0 and not pendingHere) or monthClosed then
            trainingContent:AddChild(Label("本月可处理次数已经用完。", {
                fontSize = 13,
                whiteSpace = "normal",
            }))
            trainingContent:AddChild(Label("你可以看看，但身体拒绝再次提交工单。", {
                fontSize = 12,
                fontColor = Theme.muted,
                whiteSpace = "normal",
            }))
            if trainingFooter then trainingModal:SetFooter(trainingFooter) end
        elseif location.handled and location.result then
            ShowTrainingResult(location.result)
            trainingContent:AddChild(Label("你可以看看，但身体拒绝再次提交工单。", {
                fontSize = 12,
                fontColor = Theme.muted,
                whiteSpace = "normal",
            }))
        elseif location.npcLocationEvent or location.npcIntroEvent then
            local npcLocationEvent = location.npcLocationEvent or location.npcIntroEvent
            trainingContent:AddChild(TrainingEventTitle(
                npcLocationEvent,
                location.npcLocationPrompt
                    or location.npcIntroPrompt
                    or npcLocationEvent.title
            ))
            trainingContent:AddChild(Label(npcLocationEvent.body, {
                width = "100%",
                flexShrink = 0,
                paddingHorizontal = 10,
                fontSize = 12,
                lineHeight = 1.55,
                fontColor = Theme.muted,
                whiteSpace = "normal",
            }))
            for _, choice in ipairs(npcLocationEvent.choices or {}) do
                local eventChoice = choice
                AddTrainingChoiceButton(eventChoice, function(choiceId)
                    local result = callbacks.onResolveNpcLocationEvent(
                        location.id, npcLocationEvent.id, choiceId, {
                            onResolved = function(result)
                                if type(result) == "table" then ShowTrainingResult(result) end
                            end,
                        }
                    )
                    CloseForAutomaticMoneyGuide()
                    return result
                end)
            end
        elseif location.event then
            trainingContent:AddChild(Label(location.event.title, {
                width = "100%", flexShrink = 0, paddingHorizontal = 10,
                fontSize = 16, whiteSpace = "normal",
            }))
            trainingContent:AddChild(Label(location.event.body, {
                width = "100%",
                flexShrink = 0,
                paddingHorizontal = 10,
                fontSize = 12,
                lineHeight = 1.55,
                fontColor = Theme.muted,
                whiteSpace = "normal",
            }))
            for _, choice in ipairs(location.event.choices or {}) do
                local trainingChoice = choice
                AddTrainingChoiceButton(trainingChoice, function(choiceId)
                    local result = callbacks.onResolveTrainingLocation(location.id, choiceId)
                    CloseForAutomaticMoneyGuide()
                    return result
                end)
            end
        else
            if trainingFooter then trainingModal:SetFooter(trainingFooter) end
            trainingContent:AddChild(Label(
                "这里属于长期训练地点池。本月训练次数仍由年度计划、精力、压力和身体状态自动结算。",
                { fontSize = 11, fontColor = Theme.muted, whiteSpace = "normal" }
            ))
            if #(location.npcPreviews or {}) > 0 then
                trainingContent:AddChild(NpcPreviewRow.Build {
                    label = "可能遇见：",
                    previews = location.npcPreviews,
                    maxVisible = 3,
                    onOpenNpc = OpenNpcFromLocation,
                    onUnknownNpc = OnUnknownNpc,
                })
            end
        end
        trainingModal:Open()
    end

    eventScrollView = UI.ScrollView {
        width = "100%",
        height = 390,
        minHeight = 180,
        flexShrink = 1,
        scrollX = false,
        scrollY = true,
        showScrollbar = true,
        scrollbarInteractive = true,
        bounces = true,
        children = { eventContent },
    }
    eventModal = UI.Modal {
        title = "健康现场",
        size = "md",
        isOpen = false,
        closeOnOverlay = false,
        closeOnEscape = false,
        showCloseButton = false,
        borderRadius = 0,
        contentPadding = { 18, 20, 16, 20 },
        contentGap = 10,
        onClose = function()
            local closedLocationId = openEventLocationId
            -- 激励视频必须先让弹窗退场，但此时不能刷新整棵 UI；
            -- 广告回调仍需要复用当前地点弹窗实例来恢复安装方案。
            if prosthesisAdPlaying then return end
            if transitioningToMoneyGuide then
                openEventLocationId = nil
                return
            end
            if hospitalProsthesisOpen and not prosthesisAdPlaying then
                hospitalProsthesisOpen = false
                if callbacks.onCarAccidentPostponeProsthesis then
                    callbacks.onCarAccidentPostponeProsthesis({ suppressRender = true })
                end
                pageNeedsRefresh = true
            end
            if not navigatingToNpc and openEventLocationId
                and callbacks.onCancelPendingLocationEntry
                and callbacks.onCancelPendingLocationEntry(openEventLocationId, false) then
                pageNeedsRefresh = true
            end
            openEventLocationId = nil
            if not navigatingToNpc and pageNeedsRefresh then
                pageNeedsRefresh = false
                callbacks.onRefresh({
                    preserveMainScroll = closedLocationId == "HOSPITAL"
                        or closedLocationId == "MASSAGE"
                        or closedLocationId == "STREET_STALL",
                })
            end
        end,
        children = { eventScrollView },
    }
    eventCloseButton = UI.Button {
        text = "关闭",
        width = 88,
        height = 34,
        fontSize = 10,
        backgroundColor = Theme.surface,
        textColor = Theme.text,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        borderRadius = 0,
        onClick = function() eventModal:Close() end,
    }
    eventFooter = UI.Panel {
        width = "100%",
        alignItems = "flex-end",
        children = { eventCloseButton },
    }
    noticeModal = UI.Modal {
        title = "地点提示",
        size = "sm",
        isOpen = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        borderRadius = 0,
        contentPadding = { 16, 18, 16, 18 },
        children = { noticeText },
    }
    trainingScrollView = UI.ScrollView {
        width = "100%",
        height = 400,
        minHeight = 180,
        flexShrink = 1,
        scrollX = false,
        scrollY = true,
        showScrollbar = true,
        scrollbarInteractive = true,
        bounces = true,
        children = { trainingContent },
    }
    trainingModal = UI.Modal {
        title = "训练去处",
        size = "md",
        isOpen = false,
        closeOnOverlay = false,
        closeOnEscape = false,
        showCloseButton = false,
        borderRadius = 0,
        contentPadding = { 18, 20, 16, 20 },
        contentGap = 10,
        onClose = function()
            if transitioningToMoneyGuide then
                openTrainingLocationId = nil
                return
            end
            if not navigatingToNpc and openTrainingLocationId
                and callbacks.onCancelPendingLocationEntry
                and callbacks.onCancelPendingLocationEntry(openTrainingLocationId, true) then
                pageNeedsRefresh = true
            end
            openTrainingLocationId = nil
            if not navigatingToNpc and pageNeedsRefresh then
                pageNeedsRefresh = false
                callbacks.onRefresh()
            end
        end,
        children = { trainingScrollView },
    }
    trainingCloseButton = UI.Button {
        text = "关闭",
        width = 88,
        height = 34,
        fontSize = 10,
        backgroundColor = Theme.surface,
        textColor = Theme.text,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        borderRadius = 0,
        onClick = function() trainingModal:Close() end,
    }
    trainingFooter = UI.Panel {
        width = "100%",
        alignItems = "flex-end",
        children = { trainingCloseButton },
    }
    trainingRequiredFooter = UI.Panel {
        width = "100%",
        paddingVertical = 8,
        children = {
            Label("* 必须处理该事件", {
                width = "100%",
                fontSize = 10,
                fontColor = Theme.danger,
                textAlign = "right",
                whiteSpace = "nowrap",
            }),
        },
    }

    local function InteractionState(location)
        local handledCount = HealthLocationEngine.LocationHandledCount(
            ledger, location.id, false
        )
        local permanentService = location.id ~= "LOAD"
            and location.id ~= "ACTIVITY" and location.id ~= "RECOVERY"
        local handled = not permanentService and (location.handled == true
            or handledCount >= HealthLocationEngine.ActionLimit(state))
        local pendingHere = location.entryCommitted == true
            and HealthLocationEngine.IsPendingAction(ledger, location.id)
        local locked = (monthClosed or (not permanentService and RemainingActions() <= 0))
            and not handled
        local actionText
        if pendingHere then
            actionText = "继续处理  →"
        elseif handledCount > 0 and not handled and not locked then
            actionText = "再次处理  →"
        elseif handledCount > 0 then
            actionText = string.format("本月已处理%d次", handledCount)
        elseif locked then
            actionText = "本月未处理"
        else
            actionText = "进入处理  →"
        end
        return handled, locked, actionText, handledCount
    end

    local healthScenes = {}
    local serviceEntries = {}
    for _, location in ipairs(locations) do
        local cardLocation = location
        local handled, locked, actionText, handledCount = InteractionState(cardLocation)
        local onUnavailable = function()
            ShowNotice(ledger.pendingLocationEntry
                and PENDING_EVENT_NOTICE
                or "本月可处理次数已经用完。这个地点仍会在月底进行轻量结算。",
                "本月暂不可处理")
        end
        if cardLocation.id == "LOAD" or cardLocation.id == "ACTIVITY" or cardLocation.id == "RECOVERY" then
            table.insert(healthScenes, {
                location = HealthScenePresentation(cardLocation),
                handled = handled,
                handledCount = handledCount,
                locked = locked,
                actionText = actionText,
                npcPreviews = LocationPresentationData.MonthlyNpcPreviews(state, cardLocation),
                onOpen = function() OpenLocation(cardLocation) end,
                onUnavailable = onUnavailable,
            })
        else
            table.insert(serviceEntries, {
                location = cardLocation,
                handled = handled,
                handledCount = handledCount,
                locked = locked,
                actionText = actionText,
                specialNpcPreviews = LocationPresentationData.ResolveNpcPreviews(
                    state,
                    cardLocation.specialNpcIds or {}
                ),
                onOpen = function() OpenLocation(cardLocation) end,
                onUnavailable = onUnavailable,
            })
        end
    end

    local specialLocations = LocationPresentationData.ResolveTrainingLocations(state)

    local economyPanel, economyOverlay = EconomyPanel.Build(state, callbacks)
    local actionLimit = HealthLocationEngine.ActionLimit(state)
    local monthlySceneHeader
    monthlySceneHeader, actionsUsedLabel = MonthlyHealthComponents.MonthlySceneHeader(
        MonthlySceneActionsUsed(), actionLimit
    )
    local monthlySceneChildren = {
        monthlySceneHeader,
        MonthlyHealthComponents.HealthSceneSection {
            scenes = healthScenes,
            onOpenNpc = OpenNpcFromLocation,
            onUnknownNpc = OnUnknownNpc,
        },
    }
    if callbacks.onChooseTrainingChallenge and not ledger.settlement then
        local focusLabel = Label("本月只安排一项专项。月末按实际训练结算。", {
            fontSize = 10, fontColor = Theme.muted, whiteSpace = "normal",
        })
        local function RefreshFocus()
            local selected = ledger.trainingChallengeChoice
            if not selected then return end
            for _, project in ipairs(TrainingChallengeService.Projects) do
                if selected.id == project.id then
                    local text = project.practice
                    for _, attempt in ipairs(project.attempts) do
                        if attempt.id == selected.action then text = attempt.title break end
                    end
                    focusLabel:SetText("本月安排：" .. project.title .. " · " .. text)
                    return
                end
            end
        end
        RefreshFocus()
        local projectChildren = { Label("专项训练", { fontSize = 14, fontWeight = "bold" }), focusLabel }
        for _, project in ipairs(TrainingChallengeService.Projects) do
            local hint = TrainingChallengeService.Restriction(state, project.id)
            local disabled = hint ~= nil or ledger.trainingBlocked == true
                or ((ledger.trainingPreview or {}).maximum or 0) <= 0
            local options = {
                Label(project.title, { fontSize = 12, fontWeight = "bold" }),
                Label(project.goal .. " · " .. (hint or TrainingChallengeService.Status(state, project.id)), {
                    fontSize = 10, fontColor = Theme.muted, whiteSpace = "normal", wordBreak = "break-word",
                }),
            }
            local function AddOption(id, title)
                table.insert(options, UI.Button {
                    text = title, width = "100%", height = 30, fontSize = 10,
                    disabled = disabled,
                    onClick = function()
                        if callbacks.onChooseTrainingChallenge(project.id, id) then RefreshFocus() end
                    end,
                })
            end
            AddOption("practice", project.practice)
            for _, attempt in ipairs(project.attempts) do AddOption(attempt.id, attempt.title) end
            table.insert(projectChildren, UI.Panel {
                width = "100%", padding = 8, gap = 5,
                backgroundColor = Theme.surface, children = options,
            })
        end
        table.insert(monthlySceneChildren, UI.Panel { width = "100%", gap = 8, children = projectChildren })
    end
    table.insert(monthlySceneChildren, TrainingLocationComponents.LockedLocationSection {
        locations = specialLocations,
        expanded = locationPageState.specialLocationsExpanded == true,
        onExpandedChange = function(expanded)
            locationPageState.specialLocationsExpanded = expanded == true
            if callbacks.onSetSpecialLocationsExpanded then
                callbacks.onSetSpecialLocationsExpanded(expanded)
            end
        end,
        onOpenLocation = OpenTrainingLocation,
        onUnavailable = function()
            ShowNotice(ledger.pendingLocationEntry
                and PENDING_EVENT_NOTICE
                or "本月可处理次数已经用完。",
                "本月暂不可处理")
        end,
        onOpenNpc = OpenNpcFromLocation,
        onUnknownNpc = OnUnknownNpc,
    })
    local sectionChildren = {
        UI.Panel {
            width = "100%",
            gap = 4,
            children = {
                Label("地点", {
                    fontSize = 22,
                    fontWeight = "bold",
                }),
                Label("在这里，你可以处理事件、使用服务或消费。", {
                    fontSize = 10,
                    fontColor = Theme.muted,
                    whiteSpace = "normal",
                }),
            },
        },
        GymPartTimeEntry.Build(
            callbacks.getGymPartTimeStatus and callbacks.getGymPartTimeStatus() or nil,
            callbacks.onOpenGymPartTime
        ),
        UI.Panel {
            width = "100%",
            gap = 10,
            paddingHorizontal = 1,
            children = monthlySceneChildren,
        },
    }
    table.insert(sectionChildren, PermanentServiceComponents.PermanentServiceSection {
        services = serviceEntries,
        onOpenNpc = OpenNpcFromLocation,
        onUnknownNpc = OnUnknownNpc,
    })
    table.insert(sectionChildren, economyPanel)
    table.insert(sectionChildren, Label("本页面根据身份、身体状态与本月事件自动生成。", {
        fontSize = 8,
        fontColor = Theme.disabled,
        textAlign = "right",
        marginTop = 8,
    }))
    if ledger.healthLocationsEasterEgg then
        table.insert(sectionChildren, Label("部分事实未经本人批准。", {
            fontSize = 9,
            fontColor = Theme.disabled,
            textAlign = "right",
        }))
    end
    local section = UI.Panel {
        width = "100%",
        gap = 19,
        paddingHorizontal = 7,
        paddingTop = 7,
        paddingBottom = 22,
        backgroundColor = Theme.background,
        children = sectionChildren,
    }
    return { section }, UI.Panel {
        position = "absolute",
        left = 0,
        right = 0,
        top = 0,
        bottom = 0,
        pointerEvents = "box-none",
        children = { eventModal, noticeModal, trainingModal, economyOverlay },
    }
end

return LocationPage
