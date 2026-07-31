local NpcEncounterService = require("simulation.NpcEncounterService")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local TrainingLocationEventData = require("data.TrainingLocationEventData")

local TrainingLocationService = {}

TrainingLocationService.LocationIds = {
    "climbing_gym",
    "tennis_court",
    "cycling_route",
    "swimming_pool",
    "crossfit_box",
    "hyrox_point",
    "rehab_room",
    "hiking_route",
}

local LOCATION_SET = {}
for _, locationId in ipairs(TrainingLocationService.LocationIds) do
    LOCATION_SET[locationId] = true
end

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

local function ToSet(items)
    local result = {}
    for key, value in pairs(items or {}) do
        if type(key) == "number" then result[value] = true
        elseif value then result[key] = true end
    end
    return result
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = Copy(item) end
    return result
end

local function StatStage(score)
    score = score or 0
    if score < 20 then return 1 end
    if score < 40 then return 2 end
    if score < 60 then return 3 end
    if score < 80 then return 4 end
    return 5
end

local function NpcCompleted(state, npcId, eventId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    return npcState and npcState.completedEvents and npcState.completedEvents[eventId] == true
end

local function HasDiagnosedAnomaly(state, lowerBodyOnly)
    for anomalyId, anomaly in pairs(state.activeAnomalies or {}) do
        if anomaly.diagnosed == true then
            if not lowerBodyOnly then return true end
            local text = string.lower(tostring(anomalyId) .. " " .. tostring(anomaly.part or ""))
            if text:find("waist", 1, true) or text:find("knee", 1, true)
                or text:find("leg", 1, true) or text:find("hip", 1, true)
                or text:find("ankle", 1, true) or text:find("腰", 1, true)
                or text:find("膝", 1, true) or text:find("腿", 1, true)
                or text:find("髋", 1, true) or text:find("踝", 1, true) then
                return true
            end
        end
    end
    return false
end

local function HasTravelTag(state)
    local tags = state.lifeMajorProgress and state.lifeMajorProgress.tags or {}
    return tags.used_free_period_to_travel == true
        or tags.traveled_with_pet == true
        or tags.outdoor_trip_completed == true
        or tags.suburban_trip_completed == true
end

function TrainingLocationService.Ensure(state)
    state.trainingLocationStates = state.trainingLocationStates or {}
    state.trainingLocationProgress = state.trainingLocationProgress or {
        outdoorActivities = 0,
        lowImpactRecommended = false,
    }
    state.trainingLocationProgress.outdoorActivities =
        state.trainingLocationProgress.outdoorActivities or 0
    state.trainingLocationProgress.lowImpactRecommended =
        state.trainingLocationProgress.lowImpactRecommended == true
    state.trainingLocationProgress.locationStoryStages =
        state.trainingLocationProgress.locationStoryStages or {}
    local locationStoryStages = state.trainingLocationProgress.locationStoryStages
    if (state.trainingLocationStateVersion or 0) < 2 then
        local migratedBiYiStage = 0
        if NpcCompleted(state, "bi_yi", "biyi_friend_no_slimming")
            or NpcCompleted(state, "bi_yi", "biyi_lover_side_by_side") then
            migratedBiYiStage = 4
        elseif NpcCompleted(state, "bi_yi", "biyi_friend_no_leg_comments") then
            migratedBiYiStage = 3
        elseif NpcCompleted(state, "bi_yi", "biyi_relationship_route") then
            migratedBiYiStage = 2
        elseif NpcCompleted(state, "bi_yi", "biyi_unmapped_road") then
            migratedBiYiStage = 1
        end
        -- Watermelon and cycling CROSS events are deliberately excluded: old saves
        -- that saw them must not be mistaken for having completed Bi Yi's main route.
        locationStoryStages.biyi_cycling = math.max(
            locationStoryStages.biyi_cycling or 0,
            state.trainingLocationProgress.biyiCyclingStage or 0,
            migratedBiYiStage
        )
    end
    state.trainingLocationProgress.biyiCyclingStage =
        locationStoryStages.biyi_cycling or 0
    -- Deprecated compatibility mirrors are read only while migrating an old save.
    -- All current gameplay reads trainingLocationStates after this point.
    local legacyUnlocked = ToSet(state.unlockedTrainingLocations)
    local legacyNew = ToSet(state.newTrainingLocationIds)
    local legacyConditionMet = ToSet(state.trainingLocationConditionsMet)
    for _, locationId in ipairs(TrainingLocationService.LocationIds) do
        local locationState = state.trainingLocationStates[locationId]
        if not locationState then
            local status = legacyUnlocked[locationId] and "UNLOCKED"
                or (legacyConditionMet[locationId] and "CONDITION_MET" or "LOCKED")
            locationState = {
                status = status,
                conditionMetAt = legacyConditionMet[locationId] and CurrentMonth(state) or nil,
                unlockedAt = legacyUnlocked[locationId] and CurrentMonth(state) or nil,
                firstVisitedAt = nil,
                isNew = legacyUnlocked[locationId] and legacyNew[locationId] == true or false,
            }
            state.trainingLocationStates[locationId] = locationState
        end
        if locationState.status ~= "LOCKED" and locationState.status ~= "CONDITION_MET"
            and locationState.status ~= "UNLOCKED" then
            locationState.status = locationState.unlockedAt and "UNLOCKED" or "LOCKED"
        end
        locationState.isNew = locationState.isNew == true
    end
    state.trainingLocationStateVersion = 2
    TrainingLocationService.SyncLegacyTrainingLocationFields(state)
    return state.trainingLocationStates
end

function TrainingLocationService.SyncLegacyTrainingLocationFields(state)
    local unlocked, newlyUnlocked, conditionMet = {}, {}, {}
    for _, locationId in ipairs(TrainingLocationService.LocationIds) do
        local locationState = state.trainingLocationStates
            and state.trainingLocationStates[locationId] or nil
        if locationState then
            if locationState.status == "UNLOCKED" then
                table.insert(unlocked, locationId)
                if locationState.isNew then table.insert(newlyUnlocked, locationId) end
            elseif locationState.status == "CONDITION_MET" then
                table.insert(conditionMet, locationId)
            end
        end
    end
    -- Deprecated compatibility mirror.
    -- Do not use as the primary source of truth.
    -- Keep synchronized for old save migration.
    state.unlockedTrainingLocations = unlocked
    state.newTrainingLocationIds = newlyUnlocked
    state.trainingLocationConditionsMet = conditionMet
end

function TrainingLocationService.GetState(state, locationId)
    TrainingLocationService.Ensure(state)
    return state.trainingLocationStates[locationId]
end

function TrainingLocationService.IsUnlocked(state, locationId)
    local locationState = TrainingLocationService.GetState(state, locationId)
    return locationState and locationState.status == "UNLOCKED" or false
end

function TrainingLocationService.MarkConditionMet(state, locationId, sourceEventId)
    if not LOCATION_SET[locationId] then return false end
    local locationState = TrainingLocationService.GetState(state, locationId)
    if locationState.status ~= "LOCKED" then return false end
    locationState.status = "CONDITION_MET"
    locationState.conditionMetAt = CurrentMonth(state)
    locationState.conditionSourceEventId = sourceEventId
    locationState.isNew = false
    TrainingLocationService.SyncLegacyTrainingLocationFields(state)
    print("[TrainingLocationService] condition met: " .. locationId)
    return true
end

function TrainingLocationService.Unlock(state, locationId, sourceEventId)
    if not LOCATION_SET[locationId] then return false end
    local locationState = TrainingLocationService.GetState(state, locationId)
    if locationState.status == "UNLOCKED" then return false end
    local now = CurrentMonth(state)
    locationState.status = "UNLOCKED"
    locationState.conditionMetAt = locationState.conditionMetAt or now
    locationState.unlockedAt = now
    locationState.unlockSourceEventId = sourceEventId
    locationState.isNew = true
    locationState.nextUnlockPromptMonth = nil
    TrainingLocationService.SyncLegacyTrainingLocationFields(state)
    print("[TrainingLocationService] unlocked: " .. locationId)
    return true
end

function TrainingLocationService.MarkVisited(state, locationId)
    local locationState = TrainingLocationService.GetState(state, locationId)
    if not locationState or locationState.status ~= "UNLOCKED" then return false end
    local firstVisit = locationState.firstVisitedAt == nil
    local wasNew = locationState.isNew == true
    locationState.firstVisitedAt = locationState.firstVisitedAt or CurrentMonth(state)
    locationState.isNew = false
    TrainingLocationService.SyncLegacyTrainingLocationFields(state)
    return firstVisit or wasNew
end

function TrainingLocationService.DeferUnlock(state, locationId, months)
    local locationState = TrainingLocationService.GetState(state, locationId)
    if not locationState or locationState.status ~= "CONDITION_MET" then return false end
    locationState.nextUnlockPromptMonth = CurrentMonth(state) + math.max(1, months or 1)
    return true
end

function TrainingLocationService.CanPromptUnlock(state, locationId)
    local locationState = TrainingLocationService.GetState(state, locationId)
    if not locationState or locationState.status ~= "CONDITION_MET" then return false end
    return CurrentMonth(state) >= (locationState.nextUnlockPromptMonth or 0)
end

function TrainingLocationService.CheckConditions(state)
    local changed = {}
    TrainingLocationService.Ensure(state)
    local live = state.liveState or {}
    local stats = state.playerStats or {}
    local progress = state.trainingLocationProgress

    if NpcCompleted(state, "bi_yi", "biyi_gym_completed")
        and TrainingLocationService.MarkConditionMet(
            state, "climbing_gym", "biyi_gym_completed"
        ) then table.insert(changed, "climbing_gym") end

    if NpcCompleted(state, "lu_si", "lusi_change_training")
        and TrainingLocationService.MarkConditionMet(
            state, "tennis_court", "lusi_change_training"
        ) then table.insert(changed, "tennis_court") end

    if NpcCompleted(state, "bi_yi", "biyi_no_rollback")
        and TrainingLocationService.MarkConditionMet(
            state, "cycling_route", "biyi_no_rollback"
        ) then table.insert(changed, "cycling_route") end

    local swimmingReady = HasDiagnosedAnomaly(state, true)
        or (live.health or 100) < 45
        or progress.lowImpactRecommended == true
    if swimmingReady and TrainingLocationService.MarkConditionMet(
        state, "swimming_pool", "low_impact_training_recommended"
    ) then table.insert(changed, "swimming_pool") end

    if StatStage(stats.strength) >= 2 and StatStage(stats.endurance) >= 2
        and TrainingLocationService.MarkConditionMet(
            state, "crossfit_box", "functional_training_stage"
        ) then table.insert(changed, "crossfit_box") end

    if NpcCompleted(state, "jing_tai", "jing_tai_not_competing")
        and TrainingLocationService.MarkConditionMet(
            state, "hyrox_point", "jing_tai_not_competing"
        ) then table.insert(changed, "hyrox_point") end

    local hasDiagnosis = #(state.diagnosisHistory or {}) > 0 or HasDiagnosedAnomaly(state, false)
    if hasDiagnosis and not TrainingLocationService.IsUnlocked(state, "rehab_room") then
        TrainingLocationService.MarkConditionMet(state, "rehab_room", "body_anomaly_diagnosed")
        if TrainingLocationService.Unlock(state, "rehab_room", "body_anomaly_diagnosed") then
            table.insert(changed, "rehab_room")
        end
    end

    local hikingReady = (progress.outdoorActivities or 0) >= 3
        or StatStage(stats.endurance) >= 3
        or HasTravelTag(state)
    if hikingReady and TrainingLocationService.MarkConditionMet(
        state, "hiking_route", "outdoor_route_discovered"
    ) then table.insert(changed, "hiking_route") end

    return changed
end

function TrainingLocationService.SelectUnlockEvent(state)
    TrainingLocationService.CheckConditions(state)
    local candidates = {}
    for locationId, event in pairs(TrainingLocationEventData.UnlockEvents) do
        if TrainingLocationService.CanPromptUnlock(state, locationId) then
            local locationState = TrainingLocationService.GetState(state, locationId)
            table.insert(candidates, {
                event = event,
                conditionMetAt = locationState.conditionMetAt or CurrentMonth(state),
            })
        end
    end
    table.sort(candidates, function(a, b)
        if a.conditionMetAt ~= b.conditionMetAt then return a.conditionMetAt < b.conditionMetAt end
        if (a.event.priority or 0) ~= (b.event.priority or 0) then
            return (a.event.priority or 0) > (b.event.priority or 0)
        end
        return a.event.id < b.event.id
    end)
    return candidates[1] and Copy(candidates[1].event) or nil
end

function TrainingLocationService.GetNormalEvent(state, locationId)
    local definition = TrainingLocationEventData.NormalEvents[locationId]
    if not definition then return nil end
    local event = Copy(definition)
    local bonus = event.npcBonus
    if bonus and NpcRelationshipService.IsIntroduced(state, bonus.npcId)
        and NpcEncounterService.CanUseNormalInteraction(state, bonus.npcId, locationId) then
        for _, choice in ipairs(event.choices or {}) do
            if bonus.choiceIds[choice.id] then
                table.insert(choice.effects, {
                    type = "ADD_RELATION", npcId = bonus.npcId, value = bonus.relation or 2,
                })
            end
        end
        if locationId == "tennis_court" then
            event.title = "露斯已经占了一边场地"
            event.body = "露斯把备用球拍扔给你：“来都来了。先说好，我不维护新手自尊。”"
            event.choices[1].text = "和露斯认真对拉几局"
            event.choices[1].result = {
                "你和露斯追着球跑了几个来回。",
                "她说你反手像在提交一份没有保存的文件，但还是把下一球发了过来。",
            }
        end
    end
    if locationId == "cycling_route" then
        local biYiState = NpcRelationshipService.EnsureState(state, "bi_yi")
        if biYiState and biYiState.revealedFlags
            and biYiState.revealedFlags.parallel_cycling == true then
            for _, choice in ipairs(event.choices or {}) do
                for _, effect in ipairs(choice.effects or {}) do
                    if effect.type == "STATE_DELTA"
                        and effect.target == "liveState.stress" and effect.delta < 0 then
                        effect.delta = effect.delta - 2
                    end
                end
                choice.direction = (choice.direction or "") .. " / 并排效果"
            end
            event.body = event.body .. " 有人愿意把速度调到与你并排，路线因此少了一点考核感。"
        end
    end
    return event
end

function TrainingLocationService.RecordChoice(state, locationId, choice)
    local tagSet = {}
    for _, tag in ipairs(choice and choice.conditionTags or {}) do tagSet[tag] = true end
    if tagSet.LOW_IMPACT_CARDIO or tagSet.LOW_IMPACT_TRAINING_ADVICE
        or tagSet.LOW_IMPACT_RECOMMENDATION then
        state.trainingLocationProgress = state.trainingLocationProgress or {}
        state.trainingLocationProgress.lowImpactRecommended = true
    end
    if tagSet.OUTDOOR_ACTIVITY or tagSet.OUTDOOR_TIME then
        state.trainingLocationProgress = state.trainingLocationProgress or {}
        state.trainingLocationProgress.outdoorActivities =
            (state.trainingLocationProgress.outdoorActivities or 0) + 1
    end
    TrainingLocationService.CheckConditions(state)
end

function TrainingLocationService.ShortenAnomalyRecovery(state, ledger, sourceId)
    local UnifiedState = require("core.UnifiedState")
    local ids = {}
    for anomalyId in pairs(state.activeAnomalies or {}) do table.insert(ids, anomalyId) end
    table.sort(ids)
    local anomalyId = ids[1]
    if not anomalyId then return false end
    return UnifiedState.AdjustAnomaly(
        state, ledger, sourceId or "rehab_room", anomalyId, { monthsDelta = -1 }
    )
end

TrainingLocationService.markLocationConditionMet = TrainingLocationService.MarkConditionMet
TrainingLocationService.unlockTrainingLocation = TrainingLocationService.Unlock
TrainingLocationService.markTrainingLocationVisited = TrainingLocationService.MarkVisited
TrainingLocationService.SyncLegacy =
    TrainingLocationService.SyncLegacyTrainingLocationFields
TrainingLocationService.syncLegacyTrainingLocationFields =
    TrainingLocationService.SyncLegacyTrainingLocationFields

return TrainingLocationService
