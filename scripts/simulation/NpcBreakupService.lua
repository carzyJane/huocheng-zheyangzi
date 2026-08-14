local LifeBackgroundData = require("data.LifeBackgroundData")
local LifeStatusMajorEventData = require("data.LifeStatusMajorEventData")
local NpcData = require("data.NpcData")
local NpcEventData = require("data.NpcEventData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")

local NpcBreakupService = {}

local GIFTS = {
    levi = {
        speaker = "莱维",
        lines = {
            "莱维：\n“莱维莱维莱维！尽吾志而不可以至，无悔也……你先别删我训练视频。”",
        },
    },
    zhou_kai_dan = {
        speaker = "周开单",
        lines = {
            "周开单：\n“分手可以。你之前买的课不退。”",
        },
    },
    tang_bo = {
        speaker = "唐薄",
        lines = {
            "唐薄：\n“没关系。我再瘦一点，总会有人更爱我。”",
        },
    },
    lu_si = {
        speaker = "露斯",
        lines = {
            "露斯：\n“行。至少这次不是产品经理临时改需求。”",
        },
    },
    hao_tiantian = {
        speaker = "浩天天",
        lines = {
            "浩天天：\n“天啊仙女，男朋友权限被回收了。”",
            "浩天天：\n“那拍照权限还能保留吗？”",
        },
    },
    kun_kun = {
        speaker = "昆坤",
        lines = {
            "昆坤：\n“嗯，知道了。以前的照片也删掉。”",
            "隔了几秒，他又补了一句：\n\n昆坤：\n“特别是我还没练大的那些。”",
        },
    },
    bi_yi = {
        speaker = "毕仪",
        lines = {
            "毕仪：\n“关系结束了，不代表是谁的身体出了问题。”",
        },
    },
    jing_tai = {
        speaker = "静态",
        lines = {
            "静态：\n“累了就休息。关系也算运动。”",
            "她不会表现得特别伤心。之后在骑行道遇见时，她会假装在调码表。",
        },
    },
    qiao_mian = {
        speaker = "乔眠",
        lines = { "乔眠：\n“知道了。垫子还是可以躺，但不用再替我留位置。”" },
    },
    dai_quan = {
        speaker = "戴全",
        lines = { "戴全：\n“护腕不用还。它已经不属于双打识别系统了。”" },
    },
    zhen_ziran = {
        speaker = "甄自然",
        lines = { "甄自然：\n“以后遇见不用降速。也不用证明谁先到终点。”" },
    },
}

local STRANGER_LINES = {
    "好吧。健身房再见，就当彼此在组间休息。",
    "我会把你的备注改回全名。",
    "我们甚至没来得及互相记住。",
    "祝你下一个人，不问你今天练什么。",
    "原来办了年卡的人，也会提前退场。",
    "没事，我本来就没出现在你的人物图鉴里。",
    "以后遇见，就不要互相检查训练痕迹了。",
    "我们只是刚好有几个月，在使用彼此的人生。",
}

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

local function Contains(items, expected)
    for _, value in ipairs(items or {}) do
        if value == expected then return true end
    end
    return false
end

local function GiftFor(npcId, npcName)
    local configured = GIFTS[npcId]
    if configured then
        return {
            speaker = configured.speaker,
            lines = configured.lines,
        }
    end
    local speaker = npcName or "陌生人"
    local line = STRANGER_LINES[math.random(1, #STRANGER_LINES)]
    return {
        speaker = speaker,
        lines = { speaker .. "：\n“" .. line .. "”" },
    }
end

local function DivorceGiftFor(npcId, npcName)
    local gift = GiftFor(npcId, npcName)
    local lines = {}
    for _, line in ipairs(gift.lines or {}) do
        local adapted = line:gsub("分手", "离婚")
            :gsub("男朋友权限", "配偶权限")
        table.insert(lines, adapted)
    end
    return { speaker = gift.speaker, lines = lines }
end

local function IsOriginalRelationshipEventForNpc(event, npcId)
    if not event or not Contains(event.npcIds, npcId) then return false end
    if event.formerLoverEvent == true or event.postExitEvent == true then return false end
    if event.conditions and event.conditions.requiredRelationshipResult == "LOVER" then
        return true
    end
    if event.relationshipNode == true then return true end
    for _, choice in ipairs(event.choices or {}) do
        if choice.relationshipRoute == "lover" then return true end
    end
    -- Former lovers only read formerLoverEvents. Any unresolved event from the
    -- original NPC pool would otherwise remain queued forever.
    return true
end

local function StopOriginalRelationshipEvents(state, npcId, npcState)
    local stoppedIds = {}
    local majorPending = state.majorEventScheduler and state.majorEventScheduler.pending
    for _, event in ipairs(NpcEventData.Events or {}) do
        if IsOriginalRelationshipEventForNpc(event, npcId) then
            stoppedIds[event.id] = true
            npcState.pendingEvents[event.id] = nil
            if majorPending then majorPending[event.id] = nil end
        end
    end
    local ledger = state.currentLedger
    if ledger and ledger.responseEvent and stoppedIds[ledger.responseEvent.id]
        and not ledger.selectedChoiceId then
        ledger.responseEvent = nil
    end
end

local function StopRelationshipLifeEvent(state, now, relationshipValue)
    local progress = state.lifeMajorProgress
    local majorPending = state.majorEventScheduler and state.majorEventScheduler.pending
    if progress and progress.reservedEventId then
        local reserved = LifeStatusMajorEventData.Get(progress.reservedEventId)
        if reserved and reserved.dimension == "relationship"
            and (reserved.requiredStatus == "dating" or reserved.requiredStatus == "married") then
            if majorPending then majorPending[reserved.id] = nil end
            progress.reservedEventId = nil
            progress.eligibleCheckCount = 0
            progress.lastCheckMonth = nil
            progress.lastRoll = nil
        end
    end
    local ledger = state.currentLedger
    local response = ledger and ledger.responseEvent or nil
    if response and response.isLifeStatusMajorEvent
        and response.dimension == "relationship"
        and (response.requiredStatus == "dating" or response.requiredStatus == "married")
        and not ledger.selectedChoiceId then
        if majorPending then majorPending[response.id] = nil end
        ledger.responseEvent = nil
    end
    if progress and progress.dimensions and progress.dimensions.relationship then
        local dimension = progress.dimensions.relationship
        dimension.currentStatus = relationshipValue or "single"
        dimension.monthsInStatus = 0
        dimension.statusChangedMonth = now
    end
end

function NpcBreakupService.CanBreakUp(state, npcId)
    local background = state and state.lifeBackground or nil
    if not background or background.relationship ~= "dating" then return false end
    if background.partnerType ~= "npc" then
        return npcId == nil
    end
    if not npcId or background.partnerNpcId ~= npcId then return false end
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    return background.partnerNpcId == npcId
        and npcState ~= nil
        and npcState.relationshipResult == "LOVER"
end

function NpcBreakupService.Begin(state, npcId)
    if not NpcBreakupService.CanBreakUp(state, npcId) then return nil end
    if npcId == nil then
        return {
            npcId = nil,
            npcName = "未具名恋人",
            speaker = "你",
            lines = {
                "你结束了这段没有写进通讯录详情里的恋爱。",
                "关系回到单身，日子继续往前走。",
            },
            title = "《关系已经结束》",
            startedMonth = CurrentMonth(state),
        }
    end
    local npc = NpcData.Get(npcId)
    local name = npc and npc.name or state.lifeBackground.partnerName or "这个人"
    local gift = GiftFor(npcId, name)
    local event = {
        npcId = npcId,
        npcName = name,
        speaker = gift.speaker,
        lines = gift.lines,
        title = "《关系已经结束》",
        startedMonth = CurrentMonth(state),
    }
    if npcId == "hao_tiantian" then
        event.afterChoices = {
            { id = "keep_photo", text = "可以。" },
            { id = "pause_contact", text = "暂时不要联系了。" },
            { id = "keep_overseas", text = "以后再说。" },
        }
    end
    return event
end

function NpcBreakupService.CanDivorce(state)
    return state ~= nil and state.lifeBackground ~= nil
        and state.lifeBackground.relationship == "married"
end

function NpcBreakupService.BeginDivorce(state)
    if not NpcBreakupService.CanDivorce(state) then return nil end
    -- 延迟加载，避免 EconomySystem -> EffectExecutor -> ZhouKaidanService
    -- -> NpcBreakupService 的模块初始化循环。
    local EconomySystem = require("simulation.EconomySystem")
    local background = state.lifeBackground
    local npcId = background.partnerType == "npc" and background.partnerNpcId or nil
    local npc = npcId and NpcData.Get(npcId) or nil
    local name = npc and npc.name or background.partnerName or "配偶"
    local gift = npcId and DivorceGiftFor(npcId, name) or {
        speaker = name,
        lines = {
            "你提出结束这段婚姻。",
            "有些共同生活留下的东西不会立刻消失，但关系本身到这里为止。",
        },
    }
    local currentBalance = EconomySystem.Balance(state)
    local propertyShare = math.floor(currentBalance / 3)
    return {
        npcId = npcId,
        npcName = name,
        speaker = gift.speaker,
        lines = gift.lines,
        title = "《婚姻已经结束》",
        separationKind = "DIVORCE",
        hasNpcPartner = npcId ~= nil,
        startedMonth = CurrentMonth(state),
        propertyShare = propertyShare,
        afterChoices = {
            { id = "divorce_keep_child", text = "要孩子", hint = "每个月孩子费用 10～30" },
            { id = "divorce_pay_alimony", text = "不要孩子", hint = "每个月赡养费 10" },
        },
    }
end

function NpcBreakupService.ResolveAfterChoice(state, npcId, choiceId)
    local event = state.breakupEvent
    if event and event.separationKind == "DIVORCE" then
        local background = state.lifeBackground
        if not background then return false end
        if choiceId == "divorce_keep_child" then
            background.care = "children"
            background.divorceObligation = "child"
        elseif choiceId == "divorce_pay_alimony" then
            background.care = "none"
            background.divorceObligation = "alimony"
        else
            return false
        end
        state.lifeTags = LifeBackgroundData.Tags(background)
        return true
    end
    if npcId ~= "hao_tiantian" then return false end
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState or npcState.relationshipResult ~= "FORMER_LOVER" then return false end
    local now = CurrentMonth(state)
    if choiceId == "keep_photo" then
        npcState.relationshipResult = nil
        npcState.relationshipStatus = nil
        npcState.relationshipType = "unlocked"
        npcState.breakupMonth = nil
        npcState.revealedFlags.can_rebuild_friendship = true
        npcState.currentState = "男朋友权限已经回收，拍照权限仍然保留。"
    elseif choiceId == "pause_contact" then
        npcState.temporarilyUnavailable = true
        npcState.unavailableUntilMonth = now + 6
        npcState.npcAvailable = false
        npcState.revealedFlags.no_contact_until_month = now + 6
        npcState.currentState = "暂时停止联系六个月。"
    elseif choiceId == "keep_overseas" then
        npcState.revealedFlags.keep_ordinary_overseas_videos = true
        npcState.currentState = "恋爱事件已经关闭，普通海外消息仍会保留。"
    else
        return false
    end
    return true
end

local function ClearLifeBackground(state, npcId, relationshipValue)
    local background = state.lifeBackground
    if not background or background.partnerType ~= "npc"
        or background.partnerNpcId ~= npcId then return false end
    background.previousRelationship = background.relationship
    background.relationship = relationshipValue or "single"
    background.partnerType = nil
    background.partnerNpcId = nil
    background.partnerName = nil
    if background.residence == "with_partner" then background.residence = "alone" end
    state.lifeTags = LifeBackgroundData.Tags(background)
    return true
end

function NpcBreakupService.EndRelationship(state, npcId, options)
    options = options or {}
    local npc = NpcData.Get(npcId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState then return nil end
    local now = CurrentMonth(state)
    local isActive = options.isActive ~= false
    NpcRelationshipService.SetFormerLover(state, npcId, {
        isActive = isActive,
        breakupMonth = now,
        exitReason = options.exitReason,
        departureLabel = options.departureLabel,
        clearLocations = options.clearLocations,
    })
    npcState = NpcRelationshipService.EnsureState(state, npcId)
    npcState.pendingEvents = npcState.pendingEvents or {}
    StopOriginalRelationshipEvents(state, npcId, npcState)

    local flag = options.flag
    if flag then npcState.revealedFlags[flag] = true end
    if options.clearLifeBackground == true then
        ClearLifeBackground(state, npcId, options.relationshipValue)
        StopRelationshipLifeEvent(state, now, options.relationshipValue)
    end

    local name = npc and npc.name or "这个人"
    local experienceText = options.experienceText
        or ("你与" .. name .. "结束了恋爱关系。你们成为前任。")
    NpcRelationshipService.AddSharedExperience(state, npcId, {
        id = options.experienceId
            or ("former_lover_" .. tostring(options.reasonType or "breakup") .. "_" .. tostring(now)),
        type = "RELATIONSHIP",
        text = experienceText,
    })
    if options.currentState then npcState.currentState = options.currentState end
    return npcState
end

function NpcBreakupService.RetireReplacedPartner(state, npcId, newPartnerName)
    local npc = NpcData.Get(npcId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npc or not npcState or npcState.relationshipResult ~= "LOVER" then return nil end
    local message = "你与" .. npc.name .. "的恋爱关系已经结束。"
        .. "你们成为前任，之后仍可能在原来的活动地点遇见。"
    if newPartnerName then
        message = message .. "系统已把“恋人”一栏改填为" .. newPartnerName
            .. "，但没有替任何人处理下一次见面。"
    end
    NpcBreakupService.EndRelationship(state, npcId, {
        reasonType = "replaced",
        isActive = true,
        flag = "replaced_by_new_partner",
        experienceId = "relationship_replaced_partner",
        experienceText = "你选择了别人。你与" .. npc.name
            .. "成为前任，但仍可能在原来的生活路线中遇见。",
        currentState = message,
    })
    return message
end

function NpcBreakupService.EndFromLifeEvent(state, npcId, reason, options)
    options = options or {}
    local npc = NpcData.Get(npcId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npc or not npcState or npcState.relationshipResult ~= "LOVER" then return nil end
    local shouldExit = options.shouldExitAfterBreakup == true
    local message
    if shouldExit then
        message = "你与" .. npc.name .. "的关系已经结束。"
            .. "此后" .. npc.name .. "离开了原来的活动路线。"
    else
        message = "你与" .. npc.name .. "的关系已经结束。"
            .. "你们成为前任，之后仍可能在原来的活动地点遇见。"
    end
    if reason then message = message .. "记录原因：" .. reason .. "。" end
    NpcBreakupService.EndRelationship(state, npcId, {
        reasonType = "life_event",
        isActive = not shouldExit,
        exitReason = shouldExit and (options.exitReason or "LIFE_EVENT_EXIT") or nil,
        departureLabel = shouldExit and (options.departureLabel or "已离开") or nil,
        clearLocations = shouldExit,
        flag = "life_event_relationship_ended",
        experienceId = "relationship_ended_by_life_event_" .. tostring(CurrentMonth(state)),
        experienceText = shouldExit
            and ("你们的关系在生活变化中结束。" .. npc.name .. "随后离开了原来的活动路线。")
            or ("你们的关系在生活变化中结束。" .. npc.name
                .. "仍会出现在原来的活动地点中。"),
        currentState = message,
    })
    return message
end

function NpcBreakupService.Complete(state, npcId)
    if not NpcBreakupService.CanBreakUp(state, npcId) then return false end
    if npcId == nil then
        local background = state.lifeBackground
        background.previousRelationship = background.relationship
        background.relationship = "single"
        background.partnerType = nil
        background.partnerNpcId = nil
        background.partnerName = nil
        if background.residence == "with_partner" then background.residence = "alone" end
        state.lifeTags = LifeBackgroundData.Tags(background)
        StopRelationshipLifeEvent(state, CurrentMonth(state), "single")
        return true
    end
    local npc = NpcData.Get(npcId)
    local now = CurrentMonth(state)
    local npcState = NpcBreakupService.EndRelationship(state, npcId, {
        reasonType = "manual",
        isActive = true,
        flag = "manual_breakup",
        clearLifeBackground = true,
        relationshipValue = "single",
        experienceId = "manual_breakup_" .. tostring(now),
        experienceText = "你主动结束了与" .. (npc and npc.name or "这个人")
            .. "的恋爱关系。你们成为前任，之后仍可能在原地点遇见。",
        currentState = "已经成为前任。你们仍会使用同一部分生活路线。",
    })
    return npcState ~= nil
end

function NpcBreakupService.CompleteDivorce(state, divorceEvent)
    if not NpcBreakupService.CanDivorce(state) then return false end
    local EconomySystem = require("simulation.EconomySystem")
    local background = state.lifeBackground
    local npcId = background.partnerType == "npc" and background.partnerNpcId or nil
    local npcState = npcId and NpcRelationshipService.EnsureState(state, npcId) or nil
    local now = CurrentMonth(state)
    local propertyShare = math.floor(EconomySystem.Balance(state) / 3)
    if propertyShare > 0 then
        EconomySystem.Spend(
            state, state.currentLedger, propertyShare, "divorce_property_split"
        )
    end
    if divorceEvent then divorceEvent.propertyShare = propertyShare end
    if npcId and npcState and npcState.relationshipResult == "LOVER" then
        local npc = NpcData.Get(npcId)
        return NpcBreakupService.EndRelationship(state, npcId, {
            reasonType = "manual_divorce",
            isActive = true,
            flag = "manual_divorce",
            clearLifeBackground = true,
            relationshipValue = "divorced",
            experienceId = "manual_divorce_" .. tostring(now),
            experienceText = "你主动结束了与" .. (npc and npc.name or "这个人")
                .. "的婚姻。你们成为前任，之后仍可能在原地点遇见。",
            currentState = "婚姻已经结束。你们成为前任，仍会使用同一部分生活路线。",
        }) ~= nil
    end

    background.previousRelationship = background.relationship
    background.relationship = "divorced"
    background.partnerType = nil
    background.partnerNpcId = nil
    background.partnerName = nil
    if background.residence == "with_partner" then background.residence = "alone" end
    state.lifeTags = LifeBackgroundData.Tags(background)
    StopRelationshipLifeEvent(state, now, "divorced")
    return true
end

NpcBreakupService.stopOriginalRelationshipEvents = StopOriginalRelationshipEvents

return NpcBreakupService
