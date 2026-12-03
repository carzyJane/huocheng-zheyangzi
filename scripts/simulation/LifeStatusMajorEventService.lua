local LifeStatusMajorEventData = require("data.LifeStatusMajorEventData")
local LifeBackgroundData = require("data.LifeBackgroundData")
local MajorEventScheduler = require("simulation.MajorEventScheduler")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local StudentCareerSystem = require("simulation.StudentCareerSystem")

local LifeStatusMajorEventService = {}

local CHECK_CHANCE = 30
local PITY_CHECKS = 4
local GLOBAL_COOLDOWN_MONTHS = 12
local DIMENSION_COOLDOWN_MONTHS = 24
local DIMENSIONS = { "relationship", "residence", "care", "pet" }

local function ReplacePlain(text, source, replacement)
    if not text or not source or source == "" then return text end
    return text:gsub(source, function() return replacement end)
end

local function PersonalizePartnerText(text, partnerName)
    if not text or not partnerName then return text end
    local personalized = text
    -- Replace longer phrases first so the result never becomes "你的莱维".
    personalized = ReplacePlain(personalized, "你的对象", partnerName)
    personalized = ReplacePlain(personalized, "你或伴侣", "你或" .. partnerName)
    personalized = ReplacePlain(personalized, "对象", partnerName)
    personalized = ReplacePlain(personalized, "伴侣", partnerName)
    personalized = ReplacePlain(personalized, "对方", partnerName)
    return personalized
end

local function PersonalizeChoice(choice, partnerName)
    local copy = {}
    for key, value in pairs(choice or {}) do copy[key] = value end
    copy.text = PersonalizePartnerText(choice and choice.text, partnerName)
    local relationshipChangeLabel = nil
    for _, effect in ipairs(choice and choice.effects or {}) do
        if effect.type == "CHANGE_LIFE_STATUS" and effect.dimension == "relationship" then
            if effect.value == "married" then
                relationshipChangeLabel = "生活状态变更：与" .. partnerName .. "已婚"
            elseif effect.value == "dating" then
                relationshipChangeLabel = "生活状态变更：与" .. partnerName .. "恋爱中"
            end
        end
    end
    if choice and choice.resultText then
        copy.resultText = {}
        for _, line in ipairs(choice.resultText) do
            local personalized = PersonalizePartnerText(line, partnerName)
            if relationshipChangeLabel and personalized:find("生活状态变更：", 1, true) == 1 then
                personalized = relationshipChangeLabel
            end
            table.insert(copy.resultText, personalized)
        end
    end
    return copy
end

function LifeStatusMajorEventService.PersonalizeEvent(state, event)
    if not event or event.dimension ~= "relationship" then return event end
    local background = state.lifeBackground or {}
    local partnerName = LifeBackgroundData.PartnerName(background)
    if background.partnerType ~= "npc" or not background.partnerNpcId
        or not partnerName
        or (background.relationship ~= "dating" and background.relationship ~= "married") then
        return event
    end
    local copy = {}
    for key, value in pairs(event) do copy[key] = value end
    copy.title = PersonalizePartnerText(event.title, partnerName)
    copy.body = PersonalizePartnerText(event.body, partnerName)
    copy.eventBadge = "⌂ " .. partnerName
        .. (background.relationship == "married" and "·婚姻" or "·恋爱")
    copy.choices = {}
    for _, choice in ipairs(event.choices or {}) do
        table.insert(copy.choices, PersonalizeChoice(choice, partnerName))
    end
    return copy
end

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

local function CurrentStatus(state, dimension)
    local background = state.lifeBackground or {}
    return background[dimension]
end

local function NewDimensionProgress(state, dimension)
    local now = CurrentMonth(state)
    return {
        currentStatus = CurrentStatus(state, dimension),
        -- Existing saves have no earlier status timeline. Treat the current
        -- background as having been present since game start instead of making
        -- long-running players wait another full milestone cycle.
        monthsInStatus = math.max(0, now - 1),
        lastResolvedMonth = nil,
        statusChangedMonth = 0,
    }
end

local function RefreshLifeTags(state)
    state.lifeTags = LifeBackgroundData.Tags(state.lifeBackground)
end

function LifeStatusMajorEventService.Ensure(state)
    state.lifeMajorProgress = state.lifeMajorProgress or {
        completedEventIds = {},
        tags = {},
        pendingFollowups = {},
        dimensions = {},
        reservedEventId = nil,
        eligibleCheckCount = 0,
    }
    local progress = state.lifeMajorProgress
    progress.completedEventIds = progress.completedEventIds or {}
    progress.tags = progress.tags or {}
    progress.pendingFollowups = progress.pendingFollowups or {}
    progress.dimensions = progress.dimensions or {}
    progress.eligibleCheckCount = math.max(0, progress.eligibleCheckCount or 0)
    for _, dimension in ipairs(DIMENSIONS) do
        local dimensionProgress = progress.dimensions[dimension]
        if not dimensionProgress then
            dimensionProgress = NewDimensionProgress(state, dimension)
            progress.dimensions[dimension] = dimensionProgress
        end
        dimensionProgress.monthsInStatus = math.max(0, dimensionProgress.monthsInStatus or 0)
    end
    LifeStatusMajorEventService.SyncStatuses(state)
    return progress
end

function LifeStatusMajorEventService.SyncStatuses(state)
    local progress = state.lifeMajorProgress
    if not progress then return nil end
    local now = CurrentMonth(state)
    for _, dimension in ipairs(DIMENSIONS) do
        local dimensionProgress = progress.dimensions[dimension]
        local status = CurrentStatus(state, dimension)
        if dimensionProgress.currentStatus ~= status then
            local reserved = progress.reservedEventId
                and LifeStatusMajorEventData.Get(progress.reservedEventId) or nil
            if reserved and reserved.dimension == dimension
                and reserved.requiredStatus ~= status then
                MajorEventScheduler.CancelPending(state, reserved.id)
                progress.reservedEventId = nil
                progress.eligibleCheckCount = 0
                progress.lastCheckMonth = nil
                progress.lastRoll = nil
            end
            dimensionProgress.currentStatus = status
            dimensionProgress.monthsInStatus = 0
            dimensionProgress.statusChangedMonth = now
        end
    end
    return progress
end

local function Eligible(state, progress, event)
    local dimensionProgress = progress.dimensions[event.dimension]
    if not dimensionProgress then return false end
    return LifeStatusMajorEventService.IsAgeEligible(state, event)
        and CurrentStatus(state, event.dimension) == event.requiredStatus
        and (not event.requiredCareStatus
            or CurrentStatus(state, "care") == event.requiredCareStatus)
        and (not event.requiredNoChildPlan
            or not progress.familyPlanning
            or progress.familyPlanning.status ~= "WAITING")
        and dimensionProgress.monthsInStatus >= (event.minStatusMonths or 0)
        and not progress.completedEventIds[event.id]
end

function LifeStatusMajorEventService.IsAgeEligible(state, event)
    local definition = event and LifeStatusMajorEventData.Get(event.id)
    local adultOnly = definition and (definition.adultOnly
        or definition.requiredStatus == "married"
        or definition.requiredStatus == "divorced")
    return not adultOnly or not StudentCareerSystem.IsHighSchoolStudent(state)
end

local function DimensionReady(progress, event, now)
    local dimensionProgress = progress.dimensions[event.dimension]
    return not dimensionProgress.lastResolvedMonth
        or now - dimensionProgress.lastResolvedMonth >= DIMENSION_COOLDOWN_MONTHS
end

local function Weight(progress, event)
    local dimensionProgress = progress.dimensions[event.dimension]
    local elapsedMonths = math.max(
        0,
        (dimensionProgress.monthsInStatus or 0) - (event.minStatusMonths or 0)
    )
    return elapsedMonths <= 6 and 4 or (elapsedMonths <= 18 and 2 or 1)
end

local function WeightedPick(progress, candidates)
    for _, event in ipairs(candidates) do
        if event.familyPlanningEvent == true then return event end
    end
    local total = 0
    for _, event in ipairs(candidates) do total = total + Weight(progress, event) end
    local roll = math.random(1, math.max(1, total))
    for _, event in ipairs(candidates) do
        roll = roll - Weight(progress, event)
        if roll <= 0 then return event end
    end
    return candidates[#candidates]
end

function LifeStatusMajorEventService.SelectCandidate(state)
    local progress = LifeStatusMajorEventService.Ensure(state)
    if not MajorEventScheduler.WorldStatusMajorReady(state) then return nil end
    if progress.reservedEventId then
        local reserved = LifeStatusMajorEventData.Get(progress.reservedEventId)
        if reserved and Eligible(state, progress, reserved) then
            return LifeStatusMajorEventService.PersonalizeEvent(state, reserved)
        end
        MajorEventScheduler.CancelPending(state, progress.reservedEventId)
        progress.reservedEventId = nil
    end

    local now = CurrentMonth(state)
    if progress.lastResolvedMonth
        and now - progress.lastResolvedMonth < GLOBAL_COOLDOWN_MONTHS then return nil end

    local candidates = {}
    for _, dimension in ipairs(DIMENSIONS) do
        local status = CurrentStatus(state, dimension)
        for _, event in ipairs(LifeStatusMajorEventData.ForStatus(dimension, status)) do
            if Eligible(state, progress, event) and DimensionReady(progress, event, now) then
                table.insert(candidates, event)
            end
        end
    end
    if #candidates == 0 then return nil end

    if progress.lastCheckMonth ~= now then
        progress.lastCheckMonth = now
        progress.eligibleCheckCount = progress.eligibleCheckCount + 1
        progress.lastRoll = math.random(1, 100)
    end
    if progress.eligibleCheckCount < PITY_CHECKS
        and (progress.lastRoll or 100) > CHECK_CHANCE then return nil end

    local selected = WeightedPick(progress, candidates)
    progress.reservedEventId = selected.id
    return LifeStatusMajorEventService.PersonalizeEvent(state, selected)
end

function LifeStatusMajorEventService.ResolveEvent(state, event)
    if not event or event.source ~= "life" or not event.isLifeStatusMajorEvent then return end
    local progress = LifeStatusMajorEventService.Ensure(state)
    local now = CurrentMonth(state)
    progress.completedEventIds[event.id] = true
    progress.reservedEventId = nil
    progress.lastResolvedMonth = now
    progress.eligibleCheckCount = 0
    progress.lastCheckMonth = nil
    progress.lastRoll = nil
    local dimensionProgress = progress.dimensions[event.dimension]
    if dimensionProgress then dimensionProgress.lastResolvedMonth = now end
end

local CompleteDueChildPlan

function LifeStatusMajorEventService.CompleteSettledMonth(state, ledger)
    local progress = LifeStatusMajorEventService.Ensure(state)
    local key = string.format("%d-%02d", ledger.year or 1, ledger.month or 1)
    if progress.lastSettledMonthKey == key then return false end
    progress.lastSettledMonthKey = key
    for _, dimension in ipairs(DIMENSIONS) do
        local dimensionProgress = progress.dimensions[dimension]
        if dimensionProgress.statusChangedMonth ~= CurrentMonth(state) then
            dimensionProgress.monthsInStatus = dimensionProgress.monthsInStatus + 1
        end
    end
    CompleteDueChildPlan(state, ledger, progress)
    return true
end

function LifeStatusMajorEventService.AddTag(state, tag)
    if tag then LifeStatusMajorEventService.Ensure(state).tags[tag] = true end
end

function LifeStatusMajorEventService.QueueFollowup(state, followupId)
    if not followupId then return end
    local progress = LifeStatusMajorEventService.Ensure(state)
    progress.pendingFollowups[followupId] = {
        queuedMonth = CurrentMonth(state),
    }
end

function LifeStatusMajorEventService.StartChildPlan(state, route, months)
    if not state or not state.lifeBackground
        or state.lifeBackground.relationship ~= "married"
        or state.lifeBackground.care ~= "none"
        or StudentCareerSystem.IsHighSchoolStudent(state) then return false end
    local progress = LifeStatusMajorEventService.Ensure(state)
    if progress.familyPlanning and progress.familyPlanning.status == "WAITING" then
        return false
    end
    local now = CurrentMonth(state)
    local delay = math.max(1, tonumber(months) or 12)
    progress.familyPlanning = {
        route = route or "birth",
        status = "WAITING",
        startedMonth = now,
        dueMonth = now + delay,
    }
    return true
end

CompleteDueChildPlan = function(state, ledger, progress)
    local plan = progress.familyPlanning
    if not plan or plan.status ~= "WAITING"
        or CurrentMonth(state) < (plan.dueMonth or math.huge) then return false end
    if StudentCareerSystem.IsHighSchoolStudent(state) then
        plan.status = "CANCELLED"
        return false
    end
    plan.status = "COMPLETED"
    plan.completedMonth = CurrentMonth(state)
    LifeStatusMajorEventService.ChangeStatus(state, "care", "children")
    progress.tags.child_arrived_after_family_plan = true
    ledger.selectedResultText = ledger.selectedResultText or {}
    table.insert(ledger.selectedResultText,
        "家庭计划完成：孩子出生了，生活状态变为“有孩子”，照护责任从本月开始。")
    ledger.familyPlanningOutcome = {
        route = plan.route,
        completedMonth = plan.completedMonth,
    }
    return true
end

function LifeStatusMajorEventService.ChangeStatus(state, dimension, value, options)
    if not dimension or not value then return false end
    if StudentCareerSystem.IsHighSchoolStudent(state)
        and ((dimension == "relationship" and (value == "married" or value == "divorced"))
            or (dimension == "residence" and value == "with_partner")
            or (dimension == "care" and value == "children")) then
        return false
    end
    options = options or {}
    state.lifeBackground = state.lifeBackground or {
        relationship = "single", residence = "alone", care = "none", pet = "none",
    }
    local background = state.lifeBackground
    if background[dimension] == value then return false end

    if dimension == "relationship" then
        local oldRelationship = background.relationship
        local endingRelationship = value == "single" or value == "divorced"
        if endingRelationship and background.partnerType == "npc" and background.partnerNpcId then
            NpcRelationshipService.RetireLifeEventPartner(
                state,
                background.partnerNpcId,
                options.breakupReason
                    or (value == "divorced" and "婚姻在生活事件中结束" or "关系在生活事件中结束"),
                {
                    shouldExitAfterBreakup = options.shouldExitAfterBreakup == true,
                    exitReason = options.exitReason,
                    departureLabel = options.departureLabel,
                }
            )
        end
        background.previousRelationship = oldRelationship
        background.relationship = value
        if endingRelationship then
            background.partnerType = nil
            background.partnerNpcId = nil
            background.partnerName = nil
            if background.residence == "with_partner" then background.residence = "alone" end
        end
    else
        background[dimension] = value
    end

    RefreshLifeTags(state)
    LifeStatusMajorEventService.Ensure(state)
    return true
end

LifeStatusMajorEventService.CheckChance = CHECK_CHANCE
LifeStatusMajorEventService.PityChecks = PITY_CHECKS
LifeStatusMajorEventService.GlobalCooldownMonths = GLOBAL_COOLDOWN_MONTHS
LifeStatusMajorEventService.DimensionCooldownMonths = DIMENSION_COOLDOWN_MONTHS

return LifeStatusMajorEventService
