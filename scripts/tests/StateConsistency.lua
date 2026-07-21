local UnifiedState = require("core.UnifiedState")
local BodyImpressions = require("simulation.BodyImpressions")
local FirstYearContent = require("data.FirstYearContent")
local RegistrationData = require("data.RegistrationData")
local LifeBackgroundData = require("data.LifeBackgroundData")
local GameState = require("core.GameState")
local ConditionEvaluator = require("core.ConditionEvaluator")
local RareTalentData = require("data.RareTalentData")
local HealthLocationEngine = require("simulation.HealthLocationEngine")

local StateConsistency = {}

local function NewState()
    return {
        liveState = { health = 72, energy = 41, stress = 63 },
        activeAnomalies = {},
        stateHistory = {},
        playerStats = {
            weight = 62.4,
            bodyFat = 24.7,
            muscleMass = 23.8,
            strength = 10,
            endurance = 30,
        },
    }
end

local function NewLedger()
    return { year = 1, month = 3, statChanges = {}, stateHistory = {} }
end

function StateConsistency.Run()
    assert(#RareTalentData.Items == 12, "rare talent pool must contain twelve talents")
    local talentWeight = 0
    for _, talent in ipairs(RareTalentData.Items) do talentWeight = talentWeight + talent.weight end
    assert(talentWeight == 100, "rare talent weights must total one hundred")
    assert(RareTalentData.Draw(1).id == "muscle_local_cache")
    assert(RareTalentData.Draw(100).id == "emergency_body_battery")
    local locationState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "office_worker", specializationId = "technical_role",
        bodyProfile = { health = 56, energy = 43, stress = 74 },
    })
    locationState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 6, maximum = 9 },
    }
    local locations = HealthLocationEngine.GenerateMonth(locationState, locationState.currentLedger)
    assert(#locations == 3, "each month must expose exactly three health locations")
    for _, location in ipairs(locations) do
        assert(#location.signals <= 2 and #location.impacts <= 3)
    end
    local locationResult = HealthLocationEngine.Resolve(locationState, "ACTIVITY", "planned_training")
    assert(locationResult and locationState.currentLedger.healthLocationHandledId == "ACTIVITY")
    assert(locations[1].locked and locations[3].locked, "unselected locations must lock immediately")
    assert(HealthLocationEngine.Resolve(locationState, "LOAD", "leave_to_sleep") == nil,
        "only one health location may be handled per month")
    local stressBeforeAuto = locationState.liveState.stress
    HealthLocationEngine.SettleUnprocessed(locationState, locationState.currentLedger)
    assert(locationState.liveState.stress == math.min(100, stressBeforeAuto + 2))
    assert(#RegistrationData.Identities == 6, "registration must expose six identity groups")
    assert(#RegistrationData.Genders == 3, "registration must expose male, female, and nonbinary choices")
    local roleCount = 0
    for _, identity in ipairs(RegistrationData.Identities) do
        roleCount = roleCount + math.max(1, #(identity.specializations or {}))
    end
    assert(roleCount == 9, "registration must expose the nine actual roles defined by RandomEvent.md")
    assert(#RegistrationData.FindIdentity("family_caregiver").specializations == 0)
    local caregiverProfile = RegistrationData.BuildProfile("family_caregiver", nil, 1, "female")
    assert(caregiverProfile.health == 58 and caregiverProfile.energy == 60 and caregiverProfile.stress == 84)
    local graduateProfile = RegistrationData.BuildProfile("student", "graduate_student", 1, "female")
    assert(graduateProfile.health == 73 and graduateProfile.energy == 82 and graduateProfile.stress == 48)
    local highSchoolProfile = RegistrationData.BuildProfile("student", "high_school_student", 1, "female")
    assert(highSchoolProfile.health == 78 and highSchoolProfile.energy == 94 and highSchoolProfile.stress == 40)
    local platformProfile = RegistrationData.BuildProfile("platform_worker", "delivery_rider", 1, "female")
    assert(platformProfile.health == 66 and platformProfile.energy == 36 and platformProfile.stress == 74)
    assert(caregiverProfile.energy > platformProfile.energy,
        "full-time caregivers must start with more energy than platform workers")
    assert(graduateProfile.entryReason:find("年卡", 1, true), "entry reason must end at a gym membership")
    local lifeBackground = {
        relationship = "single", residence = "alone", care = "none", pet = "has_pet",
    }
    assert(LifeBackgroundData.Summary(lifeBackground) == "单身 · 独居 · 无照护责任 · 有宠物")
    local normalizedCaregiver = LifeBackgroundData.Normalize(lifeBackground, "family_caregiver")
    assert(normalizedCaregiver.care ~= "none", "full-time caregivers must have a care responsibility")
    local invalidSingleResidence = LifeBackgroundData.Normalize({
        relationship = "single", residence = "with_partner", care = "none", pet = "none",
    })
    assert(invalidSingleResidence.residence == "alone", "single players cannot live with a partner")
    for _ = 1, 20 do
        local randomCaregiver = LifeBackgroundData.Random("family_caregiver")
        assert(randomCaregiver.care ~= "none")
        if randomCaregiver.relationship == "single" then
            assert(randomCaregiver.residence ~= "with_partner")
        end
    end
    local contextualProfile = RegistrationData.BuildProfile(
        "student", "graduate_student", 1, "female", lifeBackground
    )
    assert(contextualProfile.entryReason:find("研究生 / 博士生", 1, true))
    assert(contextualProfile.entryReason:find("独居", 1, true))
    local registeredState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        lifeBackground = lifeBackground,
    })
    assert(#registeredState.lifeTags == 4)
    assert(ConditionEvaluator.Check({ type = "LIFE_TAG", value = "pet:has_pet" }, registeredState, nil))
    assert(#FirstYearContent.CareerEvents == 6, "first-year graduate career pack must contain six events")
    assert(#FirstYearContent.NpcEvents == 6, "Lin Wen relationship line must span six first-year events")
    assert(#FirstYearContent.BodyEvents >= 3, "first year must include multiple structured body events")
    assert(BodyImpressions.GetBodyTypeLabel({
        muscleScore = 12, fatScore = 18, bodySizeScore = 20, bellyFatScore = 20,
    }, "female") == "皮包骨")
    assert(BodyImpressions.GetBodyTypeLabel({
        muscleScore = 15, fatScore = 48, bodySizeScore = 28, bellyFatScore = 45,
    }, "female") == "泡芙人")
    assert(BodyImpressions.GetBodyTypeLabel({
        muscleScore = 18, fatScore = 52, bodySizeScore = 38, bellyFatScore = 75,
    }, "female") == "藏肚小美")
    assert(BodyImpressions.GetBodyTypeLabel({
        muscleScore = 18, fatScore = 52, bodySizeScore = 38, bellyFatScore = 75,
    }, "male") == "藏肚小帅")
    assert(BodyImpressions.GetBodyTypeLabel({
        muscleScore = 20, fatScore = 47, bodySizeScore = 52, bellyFatScore = 45,
    }, "female") == "松软人类")
    assert(BodyImpressions.GetBodyTypeLabel({
        muscleScore = 18, fatScore = 75, bodySizeScore = 78, bellyFatScore = 68,
    }, "female") == "肉弹")

    local state = NewState()
    local ledger = NewLedger()
    local before = { health = 72, energy = 41, stress = 63 }
    UnifiedState.ApplyEffects(state, ledger, "free_evening", {
        { type = "STATE_DELTA", target = "liveState.health", delta = -2 },
        { type = "STATE_DELTA", target = "liveState.energy", delta = -16 },
        { type = "STATE_DELTA", target = "liveState.stress", delta = 5 },
        { type = "ABNORMAL_PART", partId = "waist", label = "腰部", level = 3, duration = 2 },
    })
    UnifiedState.ApplyGlobalRules(state, ledger, "free_evening", { "high_consumption" })
    UnifiedState.RecordStateSnapshot(state, ledger, "free_evening", "train_as_planned", before)

    assert(state.liveState.health == 68, "low energy high-consumption choice must add health cost")
    assert(state.liveState.energy == 23, "high pressure must add the configured energy cost")
    assert(state.liveState.stress == 68, "stress must update the global live state")
    assert(state.activeAnomalies.waist.level == 3, "waist anomaly must be structured")
    assert(#state.stateHistory == 1, "state process must be retained for monthly averages")
    assert(UnifiedState.HealthLabel(68) == "尚可")
    assert(UnifiedState.EnergyLabel(25) == "较低")
    assert(UnifiedState.StressLabel(68) == "偏高")

    local fragileRecovery = UnifiedState.RecoveryPlan(10)
    local normalRecovery = UnifiedState.RecoveryPlan(50)
    local strongRecovery = UnifiedState.RecoveryPlan(90)
    assert(fragileRecovery.energy == 10 and fragileRecovery.stress == 4 and fragileRecovery.health == 0)
    assert(normalRecovery.energy == 16 and normalRecovery.stress == 8 and normalRecovery.health == 0)
    assert(strongRecovery.energy == 24 and strongRecovery.stress == 12 and strongRecovery.health == 2)

    local healthBefore = state.liveState.health
    state.bodyImpressions = { scores = { recoveryScore = 70 } }
    UnifiedState.BeginMonth(state)
    assert(state.liveState.health == healthBefore, "active anomalies must block monthly health recovery")
    assert(state.liveState.energy == 43, "sleep-ready recovery must restore 20 energy")
    assert(state.liveState.stress == 58, "sleep-ready recovery must reduce 10 stress")
    assert(state.lastMonthStartRecovery.label == "睡醒又行了")

    local recoveredState = NewState()
    recoveredState.bodyImpressions = { monthKey = "year01-month03", scores = { recoveryScore = 90 } }
    UnifiedState.BeginMonth(recoveredState)
    assert(recoveredState.liveState.health == 74, "full recovery must restore health without anomalies")
    assert(recoveredState.liveState.energy == 65, "full recovery must restore 24 energy")
    assert(recoveredState.liveState.stress == 51, "full recovery must reduce 12 stress")
    print("[StateConsistency] all tests passed")
    return true
end

return StateConsistency
