local LifeBackgroundData = require("data.LifeBackgroundData")
local RareTalentData = require("data.RareTalentData")
local OccupationalConditionSystem = require("simulation.OccupationalConditionSystem")
local EconomyData = require("data.EconomyData")
local StudentCareerSystem = require("simulation.StudentCareerSystem")
local TrainingLocationService = require("simulation.TrainingLocationService")
local HistoryArchive = require("core.HistoryArchive")

local GameState = {}

local function CreateAnnualPlan(year, commitment, range, startedAtMonth)
    return {
        year = year,
        commitment = commitment,
        hiddenWeeklyTargetRange = { range[1], range[2] },
        startedAtMonth = startedAtMonth,
        revision = nil,
    }
end

function GameState.CreateNew(initialWish, annualCommitment, annualRange, registration)
    registration = registration or {}
    local bodyProfile = registration.bodyProfile or {}
    local lifeBackground = LifeBackgroundData.Normalize(
        registration.lifeBackground, registration.identityId, registration.specializationId
    )
    local state = {
        saveVersion = 1,
        unifiedStateVersion = 3,
        initialized = true,
        playerName = registration.playerName or "本人",
        gender = registration.gender or "female",
        currentPage = "MONTH",
        phase = "MONTH_ACTIVE",
        uiState = {
            locationPage = {
                specialLocationsExpanded = false,
            },
            autoEventToastSeen = {},
            tutorials = {
                main_page_first_visit_v1 = {
                    status = "active",
                    step = 1,
                },
            },
            tutorialFlags = {
                firstNpcUnlockGuideShown = false,
                firstSpecialLocationGuideShown = false,
                aruoDrugUnlockGuideShown = false,
            },
            tutorialUnlockBaseline = {
                npcIds = {},
                locationIds = {},
            },
        },

        time = {
            absoluteMonth = 1,
            year = 1,
            month = 1,
            chapterId = (registration.identityId or "student") .. "_entry",
        },

        identity = {
            category = registration.identityId or "student",
            subtype = registration.specializationId
                or (not registration.identityId and "graduate_student" or nil),
            displayName = registration.specializationLabel
                and ((registration.identityLabel or "学生") .. " / " .. registration.specializationLabel)
                or (registration.identityLabel or "学生"),
            specializationName = registration.specializationLabel,
        },
        occupation = registration.identityId or "student",
        entryReason = registration.entryReason,
        lifeBackground = lifeBackground,
        lifeTags = LifeBackgroundData.Tags(lifeBackground),
        initialBodyRecord = bodyProfile,
        rareTalent = RareTalentData.Copy(registration.rareTalent),
        rareTalentDrawsRemaining = math.max(0, math.min(
            RareTalentData.MaxFreeDraws,
            registration.rareTalentDrawsRemaining or RareTalentData.MaxFreeDraws
        )),

        economy = {
            balance = EconomyData.InitialBalance,
            totalEarned = 0,
            totalSpent = 0,
            ownedItems = {},
            itemCharges = {},
            purchaseHistory = {},
        },
        gymPartTimeState = {
            monthKey = nil,
            usedThisMonth = 0,
            shiftSequence = 0,
            currentShift = nil,
            history = {},
            journalSchemaVersion = 2,
            journalUnlocked = {},
            journalRewards = {},
            journalNewCategories = {},
            shiftsWithoutNew = 0,
            shiftsWithoutNpc = 0,
            itemFamiliarity = {},
            unlocked = true,
            firstPromptShown = false,
        },
        debtState = {
            debts = {},
            nextDebtSequence = 1,
        },
        annualMoneyRelief = { claimedYears = {} },
        fatherIllnessState = {
            status = "not_occurred",
            hasOccurred = false,
            fatherIllnessUntreated = false,
            fatherDeathTriggered = false,
            fatherDeceased = false,
            fatherDeathNoticeShown = false,
            recoveryTriggered = false,
            recoveryNoticePending = false,
            recoveryNoticeShown = false,
            loanEligibilityUnlocked = false,
            pendingForcedEvent = nil,
        },
        carAccidentState = {
            status = "not_occurred",
            triggered = false,
            pendingForcedEvent = nil,
            legInjuryType = "none",
            permanentRecords = {},
        },
        majorMedicalEventPolicy = {
            expensiveEvents = {},
            fatherSurgeryDeferralCount = 0,
            levelFourSurgeryHistoryMigrated = true,
        },
        dentalCondition = {
            active = false,
            untreatedMonths = 0,
            rootCanalTriggered = false,
            pendingForcedEvent = nil,
        },
        shopMonthlyState = {},
        incomeMode = (registration.identityId or "student") == "student"
            and "student_fixed" or "occupation_fixed",
        enteredWorkforceFromStudent = false,
        education = { highestCompletedLevel = nil, history = {} },
        socialWork = {
            enabled = false,
            monthsWorkedAfterStudent = 0,
            firstOccupationAfterStudent = nil,
            occupationalDiseaseEventRequired = false,
            occupationalDiseaseEventResolved = false,
        },
        careerHistory = {},
        careerEventUsedIds = {},
        careerEventHistoryIndexedThrough = 0,
        careerProgressSettlementKeys = {},
        careerLevel = 1,
        careerWorkCount = 0,
        careerLevelCategory = registration.identityId or "student",
        careerProgressKeys = {},
        employmentStatus = "employed",
        totalSocialWorkMonths = 0,
        fixedMonthlyIncome = nil,
        lastMonthlyIncome = 0,
        unemploymentState = {
            triggerMonth = ({
                student = true,
                family_caregiver = true,
                freelancer = true,
            })[registration.identityId or "student"] and nil or 60,
            hasTriggered = false,
            isUnemployed = false,
            monthsUnemployed = 0,
            isResolved = false,
            previousOccupation = nil,
            pendingForcedEvent = nil,
        },

        initialWish = initialWish,
        annualPlans = {
            CreateAnnualPlan(1, annualCommitment, annualRange, 1),
        },
        currentYearReport = nil,
        sceneObservationProgress = {
            discoveredHotspots = {
                character = false,
                equipment = false,
                window = false,
            },
            viewedObservationIds = {},
            monthlyViewedHotspots = {},
            monthlyChangedHotspots = {},
            monthlyCatInteractions = {},
            lastSceneVariants = nil,
            lastSceneMonthKey = nil,
        },

        bodyAgentSystem = {
            -- The old guided tour no longer exists; the body agent is part of
            -- the normal monthly scene from the beginning of every save.
            guideCompleted = true,
            thoughtReaders = {},
        },

        liveState = {
            health = bodyProfile.health or 72,
            permanentMaxHealth = 100,
            maxHealth = 100,
            energy = bodyProfile.energy or 65,
            stress = bodyProfile.stress or 35,
        },

        activeAnomalies = {},
        bodyRecoveryPhases = {},
        seriousBodyInjuries = {},
        activeIllness = nil,
        coldCondition = {
            stage = nil,
            untreatedMonths = 0,
            cooldownUntilMonth = 0,
            medicationRemainingMonths = 0,
        },
        diagnosisHistory = {},
        bodyAnomalyDiagnosisRecorded = false,
        bodyAnomalyDiagnosisMigrationVersion = 1,
        rehabRoomReferralRecorded = false,
        rehabRoomReferralMigrationVersion = 1,
        stateHistory = {},
        monthTrainingDecision = nil,
        comboEventState = {
            lastTriggeredEventId = nil,
            lastTriggeredMonth = nil,
            lastMonthMatchedEventId = nil,
            monthsOutsideEventZone = {},
            bodyEventChanceBonus = 0,
            bodyEventChanceBonusRemainingMonths = 0,
        },
        crossEventBonuses = {
            injuryRiskReductionCharges = 0,
            injuryRiskIncreaseCharges = 0,
        },
        activeBuffs = {},

        bodyShapeScores = {
            muscleScore = 18,
            fatScore = 49,
            bodySizeScore = 35,
            bellyFatScore = 55,
        },
        bodyEchoCooldowns = {
            npcMonths = {},
            dimensionMonths = {},
        },
        bodyEchoHistory = {},

        playerStats = {
            weight = 62.4,
            bodyFat = 24.7,
            muscleMass = 23.8,
            strength = 10,
            endurance = 30,
        },

        body = {
            weightKg = 62.4,
            bodyFatPercent = 24.7,
            muscleMassKg = 23.8,
            muscle = 10,
            fatReserve = 45,
            strength = 10,
            conditioning = 30,
            movementExperience = 0,
        },

        tendencies = {
            appearanceFocus = 0,
            performanceDrive = 0,
            foodControl = 0,
            weightGainAcceptance = 0,
            movementRisk = 0,
            bodyRespect = 5,
            socialDisplay = 0,
            theoryReliance = 0,
            publicRealityGap = 0,
            jiahaoization = 0,
        },

        npcStates = {},
        npcCompletedEvents = {},
        npcEventHistoryIndexedThrough = 0,
        npcEventReviews = {},
        npcEventReviewHistoryIndexedThrough = 0,
        npcEventReviewVersion = 1,
        npcStateMigrationVersion = 7,
        npcLifecycleLastAdvancedMonth = nil,
        npcInterest = {
            version = 6,
            selectedNpcId = nil,
            selectedAtMonth = nil,
            guaranteeEligibleMonth = nil,
            guaranteePending = false,
        },

        trainingProjects = {
            version = 2,
            active = nil,
            history = {},
            completedIds = {},
        },
        currentLedger = nil,
        history = {},
        historyArchiveCompactedThrough = 0,
    }
    state.npcRelations = state.npcStates
    TrainingLocationService.Ensure(state)
    StudentCareerSystem.Ensure(state)
    state.occupationalConditions = {
        OccupationalConditionSystem.Create(state.identity.category, state),
    }
    state.occupationalCondition = state.occupationalConditions[1]
    OccupationalConditionSystem.Ensure(state)
    return state
end

function GameState.GetSurvivalMonths(state)
    return math.max(1, state.time and state.time.absoluteMonth or 1)
end

function GameState.GetSurvivalText(state)
    local absoluteMonth = GameState.GetSurvivalMonths(state)
    local years = math.floor(absoluteMonth / 12)
    local months = absoluteMonth % 12
    if years > 0 and months > 0 then return string.format("%d年%d月", years, months) end
    if years > 0 then return string.format("%d年", years) end
    return string.format("%d月", months)
end

function GameState.RegisterAnnualPlan(state, commitment, annualRange)
    table.insert(state.annualPlans, CreateAnnualPlan(
        state.time.year,
        commitment,
        annualRange,
        state.time.absoluteMonth
    ))
end

function GameState.GetCurrentAnnualPlan(state)
    for index = #state.annualPlans, 1, -1 do
        if state.annualPlans[index].year == state.time.year then
            return state.annualPlans[index]
        end
    end
    return nil
end

function GameState.ReviseAnnualPlan(state, reason, newCommitment, annualRange)
    local plan = GameState.GetCurrentAnnualPlan(state)
    if not plan then return false end
    plan.revision = {
        reason = reason,
        previousCommitment = plan.commitment,
        newCommitment = newCommitment,
        revisedAtMonth = state.time.absoluteMonth,
    }
    plan.commitment = newCommitment
    plan.hiddenWeeklyTargetRange = { annualRange[1], annualRange[2] }
    return true
end

function GameState.AdvanceMonth(state)
    HistoryArchive.CompactCompletedHistory(state)
    HistoryArchive.TrimGlobalSnapshots(state)
    state.time.absoluteMonth = state.time.absoluteMonth + 1
    state.time.month = state.time.month + 1
    if state.time.month > 12 then
        state.time.month = 1
        state.time.year = state.time.year + 1
    end
    state.phase = "MONTH_ACTIVE"
    state.currentLedger = nil
    state.monthTrainingDecision = nil
end

return GameState
