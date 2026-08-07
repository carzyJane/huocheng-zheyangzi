local NpcEncounterService = require("simulation.NpcEncounterService")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local TrainingLocationEventData = require("data.TrainingLocationEventData")

local TrainingLocationService = {}

local DIAGNOSIS_MIGRATION_VERSION = 1
local REHAB_REFERRAL_MIGRATION_VERSION = 1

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

local function LedgerHasDiagnosisRecord(ledger)
    if type(ledger) ~= "table" then return false end
    if ledger.bodyAnomalyDiagnosed == true or ledger.diagnosisDecision ~= nil then
        return true
    end
    local diagnosisFact = ledger.facts and ledger.facts.BODY_ANOMALY_DIAGNOSED
    return diagnosisFact == true or (tonumber(diagnosisFact) or 0) > 0
end

local function HasDiagnosisRecord(state)
    if state.bodyAnomalyDiagnosisRecorded == true then return true end
    if #(state.diagnosisHistory or {}) > 0 or HasDiagnosedAnomaly(state, false) then
        state.bodyAnomalyDiagnosisRecorded = true
        return true
    end

    local migrationVersion = tonumber(state.bodyAnomalyDiagnosisMigrationVersion) or 0
    if migrationVersion >= DIAGNOSIS_MIGRATION_VERSION then return false end

    local found = false
    for _, ledger in ipairs(state.history or {}) do
        if LedgerHasDiagnosisRecord(ledger) then
            found = true
            break
        end
    end
    if not found then found = LedgerHasDiagnosisRecord(state.currentLedger) end

    state.bodyAnomalyDiagnosisMigrationVersion = DIAGNOSIS_MIGRATION_VERSION
    if found then state.bodyAnomalyDiagnosisRecorded = true end
    return found
end

local function LedgerHasCompletedHospitalVisit(ledger)
    if type(ledger) ~= "table" then return false end
    if ledger.rehabRoomReferralRecorded == true
        or ledger.hospitalVisitCompleted == true then
        return true
    end
    if ledger.serviceLocationHandledIds
        and ledger.serviceLocationHandledIds.HOSPITAL == true then
        return true
    end
    for _, location in ipairs(ledger.healthLocations or {}) do
        if location.id == "HOSPITAL" and location.handled == true then return true end
    end
    return false
end

local function HasRehabRoomReferral(state)
    if state.rehabRoomReferralRecorded == true then return true end
    local migrationVersion = tonumber(state.rehabRoomReferralMigrationVersion) or 0
    if migrationVersion >= REHAB_REFERRAL_MIGRATION_VERSION then return false end

    local found = false
    for _, ledger in ipairs(state.history or {}) do
        if LedgerHasCompletedHospitalVisit(ledger) then
            found = true
            break
        end
    end
    if not found then found = LedgerHasCompletedHospitalVisit(state.currentLedger) end
    if not found then
        for _, snapshot in ipairs(state.stateHistory or {}) do
            if snapshot.sourceEventId == "health_location:HOSPITAL" then
                found = true
                break
            end
        end
    end

    state.rehabRoomReferralMigrationVersion = REHAB_REFERRAL_MIGRATION_VERSION
    if found then state.rehabRoomReferralRecorded = true end
    return found
end

local function HasActiveAnomaly(state)
    return next(state.activeAnomalies or {}) ~= nil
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
                handledVisitCount = 0,
            }
            state.trainingLocationStates[locationId] = locationState
        end
        if locationState.status ~= "LOCKED" and locationState.status ~= "CONDITION_MET"
            and locationState.status ~= "UNLOCKED" then
            locationState.status = locationState.unlockedAt and "UNLOCKED" or "LOCKED"
        end
        locationState.isNew = locationState.isNew == true
        locationState.handledVisitCount = math.max(
            0, tonumber(locationState.handledVisitCount) or 0
        )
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

    local rehabSource = HasRehabRoomReferral(state) and "hospital_rehab_referral"
        or (HasDiagnosisRecord(state) and "body_anomaly_diagnosed" or nil)
    if rehabSource and not TrainingLocationService.IsUnlocked(state, "rehab_room") then
        TrainingLocationService.MarkConditionMet(state, "rehab_room", rehabSource)
        if TrainingLocationService.Unlock(state, "rehab_room", rehabSource) then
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
    local now = CurrentMonth(state)
    if locationId == "climbing_gym" then
        local qiao = NpcRelationshipService.EnsureState(state, "qiao_mian")
        if qiao and qiao.introCompleted and qiao.revealedFlags.route_preview_unlocked then
            event.body = event.body .. "\n\n乔眠预读：中等难度；预计精力 -6；主要成长为耐力；建议避开最后一个过度动态的点。"
            table.insert(event.choices, {
                id = "qiao_adjusted_route", text = "按乔眠建议调整路线",
                direction = "健康上升 / 耐力上升 / 精力消耗降低 / 受伤风险降低",
                result = { "你按乔眠的预读调整支点。", "训练收益没有减少，身体少提交了一点风险。" },
                effects = {
                    { type = "STATE_DELTA", target = "liveState.health", delta = 4 },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = -6 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = -3 },
                    { type = "STATE_DELTA", target = "playerStats.endurance", delta = 1 },
                    { type = "ADD_INJURY_RISK_REDUCTION_CHARGE", value = 1 },
                    { type = "ADD_RELATION", npcId = "qiao_mian", value = 2 },
                },
                conditionTags = { "CORE_STABILITY" }, specialFeature = "qiao_route_preview",
            })
            local lastRest = qiao.revealedFlags.last_brain_flash_rest_month or -999
            if qiao.revealedFlags.brain_flash_rest_unlocked and now - lastRest >= 3 then
                table.insert(event.choices, {
                    id = "qiao_brain_flash_rest", text = "和乔眠完成一次脑内首攀",
                    direction = "压力下降 / 不消耗精力 / 无训练成长",
                    result = { "你们躺在保护垫上完成了整条路线。", "系统认证：这次什么都没练，但确实休息了。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -8 },
                        { type = "ADD_RELATION", npcId = "qiao_mian", value = 1 },
                    },
                    conditionTags = { "LOW_INTENSITY_RECOVERY" }, specialFeature = "qiao_brain_rest",
                })
            end
        elseif TrainingLocationService.HandledVisitCount(state, locationId) == 0 then
            event.body = event.body .. "\n\n保护垫上有人躺着看墙。她没有起身，也没有解释。"
        end
    elseif locationId == "tennis_court" then
        local dai = NpcRelationshipService.EnsureState(state, "dai_quan")
        if dai and dai.introCompleted and dai.revealedFlags.racket_rental_unlocked then
            local freeReady = dai.revealedFlags.free_racket_trial_unlocked
                and now - (dai.revealedFlags.last_free_racket_month or -999) >= 3
            local function Rental(id, text, cost, effects, direction)
                table.insert(event.choices, {
                    id = id, text = text .. (freeReady and "｜本次免费试用" or ""),
                    cost = freeReady and 0 or cost, direction = direction,
                    result = { "戴全记录了球拍参数。", "训练结束后，他没有等你回答就生成了一份使用报告。" },
                    effects = effects, conditionTags = { "FOOTWORK", "OUTDOOR_TIME" },
                    specialFeature = freeReady and "dai_free_racket" or "dai_racket_rental",
                })
            end
            Rental("dai_racket_comfort", "租用舒适型球拍", 8, {
                { type = "STATE_DELTA", target = "liveState.health", delta = 3 },
                { type = "STATE_DELTA", target = "liveState.energy", delta = -3 },
                { type = "STATE_DELTA", target = "liveState.stress", delta = -4 },
                { type = "ADD_INJURY_RISK_REDUCTION_CHARGE", value = 1 },
                { type = "ADD_RELATION", npcId = "dai_quan", value = 1 },
            }, "精力消耗降低 / 受伤风险降低 / 成长略低")
            Rental("dai_racket_control", "租用控制型球拍", 12, {
                { type = "STATE_DELTA", target = "liveState.health", delta = 4 },
                { type = "STATE_DELTA", target = "liveState.energy", delta = -5 },
                { type = "STATE_DELTA", target = "liveState.stress", delta = -4 },
                { type = "STATE_DELTA", target = "playerStats.endurance", delta = 2 },
                { type = "ADD_RELATION", npcId = "dai_quan", value = 1 },
            }, "训练稳定 / 技术成长提高 / 无额外风险")
            Rental("dai_racket_attack", "租用进攻型球拍", 16, {
                { type = "STATE_DELTA", target = "liveState.health", delta = 4 },
                { type = "STATE_DELTA", target = "liveState.energy", delta = -9 },
                { type = "STATE_DELTA", target = "playerStats.strength", delta = 2 },
                { type = "ADD_INJURY_RISK_INCREASE_CHARGE", value = 1 },
                { type = "ADD_RELATION", npcId = "dai_quan", value = 1 },
            }, "训练成长提高 / 精力额外消耗 / 风险小幅增加")
        elseif TrainingLocationService.HandledVisitCount(state, locationId) == 0 then
            event.body = event.body .. "\n\n场边有人正在检查第三支球拍。比分还没有开始变化。"
        end
    elseif locationId == "cycling_route" then
        local zhen = NpcRelationshipService.EnsureState(state, "zhen_ziran")
        if zhen and zhen.introCompleted and zhen.revealedFlags.no_data_mode_unlocked then
            local growth = math.random(0, 2)
            table.insert(event.choices, {
                id = "zhen_no_data_ride", text = "选择无数据骑行",
                direction = "压力额外下降 / 精力消耗降低 / 成长随机",
                result = { "你关掉均速、排名和完成时间。", growth > 0
                    and "身体仍然记住了一部分成长。" or "也可能只是出去吹了一圈风。" },
                effects = {
                    { type = "STATE_DELTA", target = "liveState.health", delta = 3 },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = -5 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = -15 },
                    { type = "STATE_DELTA", target = "playerStats.endurance", delta = growth },
                    { type = "ADD_RELATION", npcId = "zhen_ziran", value = 2 },
                },
                conditionTags = { "CARDIO", "OUTDOOR_ACTIVITY" }, specialFeature = "zhen_no_data",
            })
            if zhen.revealedFlags.scenic_detour_unlocked then
                table.insert(event.choices, {
                    id = "zhen_scenic_route", text = "转入风景路线",
                    direction = "压力明显下降 / 精力消耗较低 / 不记录排名",
                    result = { "你们临时改道，骑进一条没有排行榜的路。", "路边出现了一张照片和一份刚好够吃的补给。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.health", delta = 2 },
                        { type = "STATE_DELTA", target = "liveState.energy", delta = -3 },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -20 },
                        { type = "ADD_MONEY", value = 3 },
                        { type = "ADD_RELATION", npcId = "zhen_ziran", value = 2 },
                    },
                    conditionTags = { "OUTDOOR_ACTIVITY", "LOW_INTENSITY_RECOVERY" },
                    specialFeature = "zhen_scenic_detour",
                })
            end
        elseif TrainingLocationService.HandledVisitCount(state, locationId) == 0 then
            event.body = event.body .. "\n\n前方有人关掉手机屏幕，又准确报出了自己的均速。"
        end
    elseif locationId == "swimming_pool" then
        local chi = NpcRelationshipService.EnsureState(state, "chi_zhou")
        if chi and chi.introCompleted and chi.revealedFlags.water_adjustment_unlocked then
            table.insert(event.choices, {
                id = "chizhou_water_adjustment", text = "听取池舟建议",
                direction = "受伤风险降低 / 精力消耗 -2 / 训练时间增加",
                result = { "池舟把入水角度重新讲了一遍。", "训练慢了一点，身体没有因此落后。" },
                effects = {
                    { type = "STATE_DELTA", target = "liveState.health", delta = 4 },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = -3 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = -5 },
                    { type = "STATE_DELTA", target = "playerStats.endurance", delta = 1 },
                    { type = "ADD_INJURY_RISK_REDUCTION_CHARGE", value = 1 },
                    { type = "ADD_RELATION", npcId = "chi_zhou", value = 2 },
                },
                conditionTags = { "LOW_IMPACT_CARDIO", "CARDIO" },
                specialFeature = "chizhou_water_adjustment",
            })
        end
    elseif locationId == "crossfit_box" then
        local he = NpcRelationshipService.EnsureState(state, "he_zu")
        if he and he.introCompleted and he.revealedFlags.leaderboard_challenge_unlocked then
            event.body = event.body .. "\n\n排行榜已经开放。贺组的成绩旁标着：动作有效性存疑。"
            table.insert(event.choices, {
                id = "hezu_leaderboard_normal", text = "提交普通成绩",
                direction = "稳定完成 / 无额外风险",
                result = { "你把完整动作提交到排行榜。", "成绩不夸张，因此看起来暂时可信。" },
                effects = {
                    { type = "STATE_DELTA", target = "liveState.health", delta = 3 },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = -6 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = -4 },
                    { type = "STATE_DELTA", target = "playerStats.endurance", delta = 1 },
                    { type = "ADD_RELATION", npcId = "he_zu", value = 1 },
                },
                conditionTags = { "CARDIO", "CORE_STABILITY" },
                specialFeature = "hezu_normal_score",
            })
            table.insert(event.choices, {
                id = "hezu_leaderboard_push", text = "挑战冲榜成绩",
                direction = "成长提高 / 压力额外下降 / 受伤风险上升",
                result = { "你追着计时器完成了冲榜。", "成长被放大，动作风险也没有缺席。" },
                effects = {
                    { type = "STATE_DELTA", target = "liveState.health", delta = 3 },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = -9 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = -7 },
                    { type = "STATE_DELTA", target = "playerStats.endurance", delta = 2 },
                    { type = "ADD_INJURY_RISK_INCREASE_CHARGE", value = 1 },
                    { type = "ADD_RELATION", npcId = "he_zu", value = 2 },
                },
                conditionTags = { "HIGH_IMPACT", "CARDIO", "CORE_STABILITY" },
                highIntensity = true,
                specialFeature = "hezu_leaderboard_push",
            })
        end
    elseif locationId == "hyrox_point" then
        local chang = NpcRelationshipService.EnsureState(state, "chang_xie")
        if chang and chang.introCompleted and chang.revealedFlags.conservative_pacing_unlocked then
            table.insert(event.choices, {
                id = "changxie_conservative_pace", text = "采用保守配速",
                direction = "精力消耗降低 / 风险下降 / 收益略降",
                result = { "你按常歇的配速低速推进。", "完成时间增加了，身体仍然完整抵达。" },
                effects = {
                    { type = "STATE_DELTA", target = "liveState.health", delta = 2 },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = -6 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = -4 },
                    { type = "STATE_DELTA", target = "playerStats.endurance", delta = 1 },
                    { type = "ADD_INJURY_RISK_REDUCTION_CHARGE", value = 1 },
                    { type = "ADD_RELATION", npcId = "chang_xie", value = 2 },
                },
                conditionTags = { "CARDIO", "LOW_INTENSITY_RECOVERY" },
                specialFeature = "changxie_conservative_pace",
            })
        end
    elseif locationId == "rehab_room" then
        local gu = NpcRelationshipService.EnsureState(state, "gu_huan")
        local lastIntervention = gu and gu.revealedFlags.last_rehab_intervention_month or -999
        if gu and gu.introCompleted and gu.revealedFlags.rehab_protection_unlocked
            and HasActiveAnomaly(state) and now - lastIntervention >= 12 then
            local isLover = gu.relationshipResult == "LOVER"
            table.insert(event.choices, {
                id = "guhuan_rehab_intervention",
                text = isLover and "采用顾缓留下的恢复方案" or "接受顾缓介入",
                direction = "健康 +3 / 精力 -2 / 压力 -2 / 降低一次受伤风险 / 异常恢复 -1个月",
                result = isLover
                    and { "你采用了顾缓留下的恢复方案。", "这次恢复不再由她直接处理。" }
                    or { "顾缓调整了恢复方案。", "身体异常的恢复进度向前走了一个月。" },
                effects = {
                    { type = "STATE_DELTA", target = "liveState.health", delta = 3 },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = -2 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
                    { type = "ADD_INJURY_RISK_REDUCTION_CHARGE", value = 1 },
                    { type = "ADD_RELATION", npcId = "gu_huan", value = 2 },
                },
                conditionTags = { "LOW_INTENSITY_RECOVERY" },
                shortenAnomalyRecovery = true,
                specialFeature = "guhuan_rehab_intervention",
            })
        end
    elseif locationId == "hiking_route" then
        local yue = NpcRelationshipService.EnsureState(state, "yue_zhen")
        if yue and yue.introCompleted and yue.revealedFlags.trail_discovery_unlocked then
            local discoveries = {
                { text = "便利店食品", energy = 3, stress = -3 },
                { text = "一张风景照片", energy = 0, stress = -6 },
                { text = "路边捡到的活钱", money = 6, stress = -2 },
                { text = "一件户外纪念品", health = 1, stress = -4 },
                { text = "一条没有标在首页的岔路", endurance = 1, stress = -4 },
                { text = "岳真的长文，只有精神价值", energy = 0, stress = -5 },
            }
            local found = discoveries[math.random(1, #discoveries)]
            local effects = {
                { type = "STATE_DELTA", target = "liveState.health", delta = found.health or 2 },
                { type = "STATE_DELTA", target = "liveState.energy", delta = found.energy or -4 },
                { type = "STATE_DELTA", target = "liveState.stress", delta = found.stress or -4 },
                { type = "ADD_RELATION", npcId = "yue_zhen", value = 2 },
            }
            if found.money then table.insert(effects, { type = "ADD_MONEY", value = found.money }) end
            if found.endurance then
                table.insert(effects, { type = "STATE_DELTA", target = "playerStats.endurance", delta = found.endurance })
            end
            table.insert(event.choices, {
                id = "yuezhen_trail_discovery", text = "和岳真查看途中发现",
                direction = "随机获得途中发现",
                result = { "徒步结束时，你们发现了：" .. found.text .. "。", "岳真认为这足以写进本次路线总结。" },
                effects = effects,
                conditionTags = { "OUTDOOR_ACTIVITY", "WALKING" },
                specialFeature = "yuezhen_trail_discovery",
            })
        end
    end
    return event
end

function TrainingLocationService.RecordChoice(state, locationId, choice)
    if locationId and LOCATION_SET[locationId] then
        local locationState = TrainingLocationService.GetState(state, locationId)
        if locationState then
            locationState.handledVisitCount = (locationState.handledVisitCount or 0) + 1
        end
    end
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
    if choice and choice.specialFeature == "qiao_brain_rest" then
        local npcState = NpcRelationshipService.EnsureState(state, "qiao_mian")
        if npcState then npcState.revealedFlags.last_brain_flash_rest_month = CurrentMonth(state) end
    elseif choice and choice.specialFeature == "dai_free_racket" then
        local npcState = NpcRelationshipService.EnsureState(state, "dai_quan")
        if npcState then npcState.revealedFlags.last_free_racket_month = CurrentMonth(state) end
    elseif choice and choice.specialFeature == "guhuan_rehab_intervention" then
        local npcState = NpcRelationshipService.EnsureState(state, "gu_huan")
        if npcState then
            npcState.revealedFlags.last_rehab_intervention_month = CurrentMonth(state)
        end
    end
    TrainingLocationService.CheckConditions(state)
end

function TrainingLocationService.HandledVisitCount(state, locationId)
    local locationState = TrainingLocationService.GetState(state, locationId)
    return locationState and (locationState.handledVisitCount or 0) or 0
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
