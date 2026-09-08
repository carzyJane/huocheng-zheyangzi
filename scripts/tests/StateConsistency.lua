local UnifiedState = require("core.UnifiedState")
local BodyImpressions = require("simulation.BodyImpressions")
local NpcEventData = require("data.NpcEventData")
local RegistrationData = require("data.RegistrationData")
local LifeBackgroundData = require("data.LifeBackgroundData")
local GameState = require("core.GameState")
local ConditionEvaluator = require("core.ConditionEvaluator")
local RareTalentData = require("data.RareTalentData")
local HealthLocationEngine = require("simulation.HealthLocationEngine")
local MonthlyScene = require("ui.MonthlyScene")
local MonthEngine = require("simulation.MonthEngine")
local Definitions = require("data.Definitions")
local BodyData = require("simulation.BodyData")
local EffectExecutor = require("core.EffectExecutor")
local BodyComboEventEngine = require("simulation.BodyComboEventEngine")
local BodyComboEventData = require("data.BodyComboEventData")
local CareerEventData = require("data.CareerEventData")
local CareerEventEngine = require("simulation.CareerEventEngine")
local GameOverResult = require("simulation.GameOverResult")
local GameEntryLoadingPage = require("ui.GameEntryLoadingPage")
local OccupationalConditionSystem = require("simulation.OccupationalConditionSystem")
local EconomyData = require("data.EconomyData")
local EconomySystem = require("simulation.EconomySystem")
local ActiveBuffSystem = require("simulation.ActiveBuffSystem")
local LocationPresentationData = require("data.LocationPresentationData")
local NpcPresentationData = require("data.NpcPresentationData")
local NpcData = require("data.NpcData")
local NpcEventService = require("simulation.NpcEventService")
local NpcEventReviewService = require("simulation.NpcEventReviewService")
local NpcEncounterService = require("simulation.NpcEncounterService")
local NpcInterestService = require("simulation.NpcInterestService")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local NpcUnlockResult = require("simulation.NpcUnlockResult")
local MajorEventScheduler = require("simulation.MajorEventScheduler")
local PixelIconData = require("data.PixelIconData")
local StudentCareerSystem = require("simulation.StudentCareerSystem")
local CareerMajorEventData = require("data.CareerMajorEventData")
local CareerMajorEventService = require("simulation.CareerMajorEventService")
local CareerLevelSystem = require("simulation.CareerLevelSystem")
local LifeStatusMajorEventData = require("data.LifeStatusMajorEventData")
local LifeStatusMajorEventService = require("simulation.LifeStatusMajorEventService")
local JingTaiEventData = require("data.JingTaiEventData")
local JingTaiService = require("simulation.JingTaiService")
local BodyAgentService = require("simulation.BodyAgentService")
local ZhouKaidanService = require("simulation.ZhouKaidanService")
local NpcBreakupService = require("simulation.NpcBreakupService")
local TrainingLocationEventData = require("data.TrainingLocationEventData")
local TrainingLocationService = require("simulation.TrainingLocationService")
local TrainingLocationEventService = require("simulation.TrainingLocationEventService")
local TrainingProjectService = require("simulation.TrainingProjectService")
local StateTransaction = require("core.StateTransaction")
local MajorMedicalEventPolicy = require("simulation.MajorMedicalEventPolicy")
local SaveCodec = require("core.SaveCodec")
local SaveSummary = require("core.SaveSummary")
local HistoryArchive = require("core.HistoryArchive")
local ResultValueFormatter = require("ui.ResultValueFormatter")
local ResultCoachMark = require("ui.ResultCoachMark")
local LocationChrome = require("ui.LocationChrome")
local MonthlyHealthComponents = require("ui.MonthlyHealthComponents")
local ProgressDiagnostics = require("core.ProgressDiagnostics")
local TutorialUnlockService = require("simulation.TutorialUnlockService")
local FatherIllnessService = require("simulation.FatherIllnessService")
local CarAccidentService = require("simulation.CarAccidentService")
local DebtSystem = require("simulation.DebtSystem")
local DebtData = require("data.DebtData")
local AnnualMoneyReliefService = require("simulation.AnnualMoneyReliefService")
local BodyInjurySystem = require("simulation.BodyInjurySystem")
local SeriousInjuryService = require("simulation.SeriousInjuryService")
local EmployeeMedicalInsuranceService = require("simulation.EmployeeMedicalInsuranceService")
local SmallBodyAccidentService = require("simulation.SmallBodyAccidentService")
local DentalConditionService = require("simulation.DentalConditionService")
local DentalConditionData = require("data.DentalConditionData")
local ColdConditionService = require("simulation.ColdConditionService")
local GymPartTimeService = require("simulation.GymPartTimeService")
local GymPartTimeData = require("data.GymPartTimeData")
local ProfileArchiveModel = require("ui.ProfileArchiveModel")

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

local function FindEvent(events, eventId)
    for _, event in ipairs(events or {}) do
        if event.id == eventId then return event end
    end
    return nil
end

function StateConsistency.Run()
    do
        local reliefState = { time = { year = 3 }, economy = { balance = 20,
            totalEarned = 0, totalSpent = 0 } }
        assert(not AnnualMoneyReliefService.IsClaimed(reliefState))
        local result = assert(AnnualMoneyReliefService.Claim(reliefState))
        assert(result.reward == 300 and EconomySystem.Balance(reliefState) == 320
            and AnnualMoneyReliefService.IsClaimed(reliefState),
            "annual rewarded relief must credit exactly 300 once per game year")
        assert(AnnualMoneyReliefService.Claim(reliefState) == nil,
            "annual rewarded relief must not be claimed twice in one game year")
        reliefState.time.year = 4
        assert(not AnnualMoneyReliefService.IsClaimed(reliefState)
            and AnnualMoneyReliefService.Claim(reliefState),
            "a new game year must restore the annual rewarded relief allowance")
    end
    do
        local expectedLevels = {
            [0] = 1, [2] = 1, [3] = 2, [6] = 2, [7] = 3,
            [11] = 3, [12] = 4, [19] = 4, [20] = 5, [100] = 5,
        }
        for workCount, expectedLevel in pairs(expectedLevels) do
            assert(CareerLevelSystem.LevelFor(workCount) == expectedLevel,
                "career level thresholds must use cumulative formal work counts")
        end
        local state = {
            identity = { category = "office_worker" }, occupation = "office_worker",
            employmentStatus = "employed", incomeMode = "occupation_fixed",
            careerWorkCount = 2, careerLevel = 1,
        }
        local promotion = assert(CareerLevelSystem.ResolveFormalWork(state, {}, "test:1"))
        assert(promotion.income == 20 and promotion.oldLevel == 1
            and promotion.newLevel == 2 and promotion.leveledUp,
            "promotion work must pay the old level rate and upgrade afterward")
        local nextWork = assert(CareerLevelSystem.ResolveFormalWork(state, {}, "test:2"))
        assert(nextWork.income == 24 and nextWork.newCount == 4,
            "the promoted multiplier must apply from the following formal work")
        assert(CareerLevelSystem.ResolveFormalWork(state, {}, "test:2") == nil,
            "the same formal work settlement must not grant progress twice")
    end
    local pendingLocationNavigationState = {
        phase = "MONTH_ACTIVE",
        currentPage = "LOCATIONS",
        currentLedger = {
            pendingLocationEntry = { locationId = "LOAD", isTrainingLocation = false },
        },
    }
    assert(not LocationChrome.IsBottomNavigationDisabled(
            pendingLocationNavigationState, "MONTH"
        ) and not LocationChrome.IsBottomNavigationDisabled(
            pendingLocationNavigationState, "PROFILE"
        ),
        "a pending location choice must not lock the player out of month and profile pages")
    assert(LocationChrome.IsBottomNavigationDisabled(
            { phase = "SOCIAL_JOB_LOSS_EVENT" }, "PROFILE"
        ),
        "mandatory career transitions must continue to lock unrelated pages")
    assert(LocationChrome.IsBottomNavigationDisabled({
            phase = "MONTH_ACTIVE",
            currentLedger = { responseEvent = { handling = "forced" } },
        }, "LOCATIONS"),
        "forced monthly body decisions must lock navigation away from the month page")
    assert(LocationChrome.IsBottomNavigationDisabled(
            { phase = "FATHER_ILLNESS_EVENT" }, "LOCATIONS"
        ) and LocationChrome.IsBottomNavigationDisabled(
            { phase = "FATHER_DEATH_EVENT" }, "PROFILE"
        ),
        "father medical events must lock every route away from the forced month page")
    assert(ResultCoachMark.StepCount("NPC") == 4
        and ResultCoachMark.TargetId({ kind = "NPC", step = 4, targetId = "levi" })
            == "tutorial-npc-event-review-levi"
        and ResultCoachMark.TargetScrollInset({ kind = "NPC", step = 4 }) == 56,
        "the NPC unlock guide must finish on the selected NPC's major-event review card")
    do
        local npcStates = { levi = { trust = 31 } }
        local condition = { id = "student_neck", level = 2 }
        local decision = { resolved = true, plannedVisits = 8, finalVisits = 5 }
        local snapshots = {}
        for index = 1, 30 do
            table.insert(snapshots, {
                year = 1,
                month = 3,
                sourceEventId = "codec_test_" .. index,
                before = { health = 70, energy = 50, stress = 30 },
                after = { health = 69, energy = 46, stress = 34 },
            })
        end
        local snapshot = snapshots[#snapshots]
        local oldLedger = {
            year = 1,
            month = 2,
            selectedChoiceId = "old_choice",
            diagnosisDecision = { month = 2, sourceEventId = "hospital_diagnosis" },
            serviceLocationHandledIds = { HOSPITAL = true },
            responseEvent = {
                id = "old_event",
                title = "旧事件",
                category = "npc",
                source = "npc",
                npcIds = { "levi" },
                choices = { { id = "unused_heavy_choice", effects = { { type = "STATE_DELTA" } } } },
            },
            events = { { id = "OFF-C-P01", category = "career", body = "不再需要的长正文" } },
            training = { plannedSessions = 8, actualVisits = 5, effectiveSessions = 4 },
            settlement = { headline = "旧月份", detail = "已经结算" },
            archiveSummary = { "旧月份", "已经结算" },
            moneyChanges = {
                { sourceId = "health_location_cost:HOSPITAL:treat", delta = -300 },
                { sourceId = "vending:water", delta = -4 },
            },
            context = { unusedLargeRuntimeField = string.rep("x", 200) },
        }
        local ledger = {
            year = 1,
            month = 3,
            settlement = { headline = "测试月份已结算" },
            monthTrainingDecision = decision,
            stateHistory = { snapshot },
        }
        local liveState = {
            initialized = true,
            saveVersion = 77,
            npcStates = npcStates,
            npcRelations = npcStates,
            occupationalConditions = { condition },
            occupationalCondition = condition,
            monthTrainingDecision = decision,
            stateHistory = snapshots,
            history = { oldLedger, ledger },
            currentLedger = ledger,
        }

        local persistent, conversionFailure = SaveCodec.ToPersistence(liveState, 1)
        assert(persistent, conversionFailure)
        assert(#cjson.encode(persistent) < #cjson.encode(liveState),
            "long-save persistence DTO must be smaller than the live state graph")
        assert(liveState.saveVersion == 77 and liveState.npcRelations == liveState.npcStates,
            "persistence conversion must not mutate live state")
        assert(persistent.saveVersion == 1
            and persistent.npcRelations == nil
            and persistent.occupationalCondition == nil
            and persistent.currentLedger == nil
            and persistent.history[1].historyEntryVersion == HistoryArchive.EntryVersion
            and persistent.history[1].context == nil
            and persistent.history[1].responseEvent.choices == nil
            and persistent.history[1].training.actualVisits == 5
            and persistent.history[1].bodyAnomalyDiagnosed == true
            and persistent.history[1].hospitalVisitCompleted == true
            and #persistent.history[1].importantMoneyChanges == 1
            and persistent.history[1].importantMoneyChanges[1].delta == -300
            and persistent.history[2].stateHistory == nil
            and #persistent.stateHistory == HistoryArchive.GlobalSnapshotLimit,
            "persistence DTO must remove known duplicate state mirrors")

        local decoded = cjson.decode(cjson.encode(persistent))
        local restored, restoreFailure = SaveCodec.Restore(decoded)
        assert(restored, restoreFailure)
        assert(restored.npcRelations == restored.npcStates
            and restored.occupationalCondition == restored.occupationalConditions[1]
            and restored.currentLedger == restored.history[2]
            and restored.currentLedger.monthTrainingDecision == restored.monthTrainingDecision
            and restored.currentLedger.stateHistory[1]
                == restored.stateHistory[#restored.stateHistory]
            and restored._saveCodec == nil,
            "decoded persistence DTO must restore all runtime aliases")

        local advancingLedger = {
            year = 1,
            month = 3,
            context = { temporary = string.rep("x", 100) },
            events = {},
            training = { actualVisits = 4, effectiveSessions = 3 },
            settlement = { headline = "已结算" },
        }
        local advancingState = {
            time = { absoluteMonth = 3, year = 1, month = 3 },
            history = { advancingLedger },
            currentLedger = advancingLedger,
            stateHistory = snapshots,
        }
        GameState.AdvanceMonth(advancingState)
        assert(advancingState.currentLedger == nil
            and advancingState.history[1].historyEntryVersion == HistoryArchive.EntryVersion
            and advancingState.history[1].context == nil
            and advancingState.historyArchiveCompactedThrough == 1
            and #advancingState.stateHistory == HistoryArchive.GlobalSnapshotLimit,
            "month advancement must compact appended live history and bound snapshots")

        local npcHistoryState = {
            history = {
                {
                    absoluteMonth = 7,
                    selectedChoiceId = "first_choice",
                    responseEvent = { id = "first_npc_event" },
                },
                {
                    absoluteMonth = 11,
                    selectedChoiceId = "second_choice",
                    responseEvent = { id = "second_npc_event" },
                },
            },
        }
        local completedMonths = NpcEventService.EnsureHistoryIndex(npcHistoryState)
        assert(completedMonths.first_npc_event == 7
            and completedMonths.second_npc_event == 11
            and npcHistoryState.npcEventHistoryIndexedThrough == 2,
            "legacy NPC completion history must be indexed in one pass")
        table.insert(npcHistoryState.history, {
            absoluteMonth = 15,
            selectedChoiceId = "repeat_choice",
            responseEvent = { id = "first_npc_event" },
        })
        completedMonths = NpcEventService.EnsureHistoryIndex(npcHistoryState)
        assert(completedMonths.first_npc_event == 15
            and npcHistoryState.npcEventHistoryIndexedThrough == 3,
            "NPC completion history indexing must process only appended months")

        local reviewState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
        reviewState.time = { absoluteMonth = 5, year = 1, month = 5 }
        local reviewEvent = FindEvent(NpcEventData.Events, "levi_vest")
        local reviewChoice = reviewEvent and reviewEvent.choices[1]
        reviewState.currentLedger = {
            absoluteMonth = 5,
            year = 1,
            month = 5,
            events = {},
            responseEvent = reviewEvent,
            selectedChoiceId = reviewChoice and reviewChoice.id,
            selectedChoiceText = reviewChoice and reviewChoice.text,
            selectedResultText = reviewChoice and reviewChoice.resultText,
        }
        NpcEventService.ResolveEvent(reviewState, reviewEvent, reviewChoice)
        local reviewRecords = NpcEventReviewService.GetRecords(reviewState, "levi")
        assert(#reviewRecords == 1
            and reviewRecords[1].eventId == "levi_vest"
            and reviewRecords[1].choiceId == "levi_vest_notice"
            and reviewRecords[1].absoluteMonth == 5
            and reviewRecords[1].title == reviewEvent.title
            and reviewRecords[1].choiceText == reviewChoice.text,
            "resolved authored NPC stories must create a compact event-review snapshot")
        NpcEventService.ResolveEvent(reviewState, reviewEvent, reviewChoice)
        assert(#NpcEventReviewService.GetRecords(reviewState, "levi") == 1,
            "re-indexing or resolving the same NPC event must not duplicate its review")
        local repeatEvent = FindEvent(NpcEventData.Events, "levi_gym_echo")
        NpcEventService.ResolveEvent(reviewState, repeatEvent, repeatEvent.choices[1])
        assert(#NpcEventReviewService.GetRecords(reviewState, "levi") == 1,
            "repeatable NPC flavour dialogue must stay out of major event reviews")

        local legacyReviewState = GameState.CreateNew(
            "JUST_TRY", "KEEP_REGULAR", { 2, 2 }
        )
        legacyReviewState.history = {
            {
                absoluteMonth = 17,
                year = 2,
                month = 5,
                responseEvent = { id = "levi_vest", title = "《他推过一百二》" },
                selectedChoiceId = "levi_vest_notice",
                selectedChoiceText = "你刚才不是一百吗？",
                selectedResultText = { "“刚才是疲劳状态。”" },
            },
        }
        legacyReviewState.npcEventReviews = nil
        legacyReviewState.npcEventReviewHistoryIndexedThrough = nil
        local legacyRecords = NpcEventReviewService.GetRecords(legacyReviewState, "levi")
        assert(#legacyRecords == 1
            and legacyRecords[1].eventId == "levi_vest"
            and legacyRecords[1].absoluteMonth == 17
            and legacyReviewState.npcEventReviewHistoryIndexedThrough == 1,
            "legacy compact history must migrate to event reviews with an incremental cursor")
        table.insert(legacyReviewState.history, {
            absoluteMonth = 18,
            responseEvent = { id = "levi_gym_echo" },
            selectedChoiceId = "levi_echo_notice",
        })
        assert(#NpcEventReviewService.GetRecords(legacyReviewState, "levi") == 1
            and legacyReviewState.npcEventReviewHistoryIndexedThrough == 2,
            "appended legacy history must be scanned once without importing repeatable events")

        local careerHistoryState = {
            history = {
                { events = { { id = "history_career_event", category = "career" } } },
            },
        }
        CareerEventEngine.MarkUsed(careerHistoryState, "current_career_event")
        assert(careerHistoryState.careerEventUsedIds.history_career_event == true
            and careerHistoryState.careerEventUsedIds.current_career_event == true
            and careerHistoryState.careerEventHistoryIndexedThrough == 1,
            "career history indexing must retain scanned and current event IDs")

        local summary, summaryFailure = SaveSummary.Build(liveState, 12345, 1)
        assert(summary, summaryFailure)
        assert(SaveSummary.Validate(summary, 12345, 1)
            and not SaveSummary.Validate(summary, 12346, 1)
            and summary.time.year == 1 and summary.time.month == 3,
            "save summaries must be lightweight and bound to the archive timestamp")

        local invalid, invalidFailure = SaveCodec.Restore({
            _saveCodec = { version = 999 },
        })
        assert(invalid == nil and invalidFailure,
            "unknown persistence codec versions must be rejected")
    end

    local diagnosticLines = ProgressDiagnostics.BuildLines({
        saveVersion = 1,
        playerName = "不得进入日志的姓名",
        userId = "不得进入日志的账号",
        time = { absoluteMonth = 9, year = 1 },
        npcInterest = { selectedNpcId = "bi_yi" },
        npcStates = {
            bi_yi = {
                introCompleted = true, storyStage = 4, trust = 31,
                interactionCount = 6, isActive = true,
                completedEvents = { biyi_intro = true }, pendingEvents = {},
                currentLocationIds = { "gym" },
            },
        },
    }, 1)
    local diagnosticText = table.concat(diagnosticLines, "\n")
    assert(diagnosticText:find("npc=bi_yi", 1, true)
        and diagnosticText:find("completed=biyi_intro", 1, true)
        and not diagnosticText:find("不得进入日志", 1, true),
        "progress diagnostics must expose event IDs without leaking free-form identity fields")
    assert(GameEntryLoadingPage.MinimumDurationMs >= 1200
        and GameEntryLoadingPage.FinalDurationMs >= 500,
        "game-entry loading ritual must remain visible long enough to read")
    assert(#GameEntryLoadingPage.StatusLines >= 15,
        "game-entry loading ritual must have enough status lines for slow loads")
    assert(GameEntryLoadingPage.StatusLines[1] ~= "正在加载资源",
        "game-entry loading copy must stay in-world instead of using generic loading text")
    assert(NpcPresentationData.Get(nil, "chi_zhou").locationLimited == true
        and NpcPresentationData.Get(nil, "qiao_mian").locationLimited == true
        and NpcPresentationData.Get(nil, "dai_quan").locationLimited == true
        and NpcPresentationData.Get(nil, "zhen_ziran").locationLimited == true
        and NpcPresentationData.Get(nil, "levi").locationLimited == false,
        "NPC presentation must expose the location-limited marker for relationship cards")
    local standardizedUnlock = NpcUnlockResult.Normalize({
        "解锁人物：周开单",
        "照片很好看。你开始重新检查镜子里的自己。",
    }, { "zhou_kai_dan" })
    assert(standardizedUnlock[1] == "已解锁：周开单"
        and standardizedUnlock[2] == "照片很好看。你开始重新检查镜子里的自己。"
        and #standardizedUnlock == 2,
        "every NPC introduction must produce one standardized unlock result line")
    local embeddedUnlock = NpcUnlockResult.Normalize({
        "解锁人物：毕仪。昆坤首次遭遇基因霸凌。",
    }, { "bi_yi" })
    assert(embeddedUnlock[1] == "已解锁：毕仪"
        and embeddedUnlock[2] == "昆坤首次遭遇基因霸凌。",
        "handwritten unlock prefixes must be normalized without losing their feedback")
    local function FindHealthLocation(state, locationId)
        for _, location in ipairs(state.currentLedger.healthLocations or {}) do
            if location.id == locationId then return location end
        end
        return nil
    end
    local function CountMonthlyHealthScenes(state)
        local count = 0
        for _, location in ipairs(state.currentLedger.healthLocations or {}) do
            if location.id == "LOAD" or location.id == "RECOVERY" or location.id == "ACTIVITY" then
                count = count + 1
            end
        end
        return count
    end
    local function AssertCharacter(liveState, expected, options)
        options = options or {}
        local characterState = {
            liveState = liveState,
            activeAnomalies = options.activeAnomalies or {},
            activeIllness = options.activeIllness,
            history = options.history or {},
        }
        local actual = MonthlyScene.ResolveCharacterState(characterState)
        assert(actual == expected, string.format("character state expected %s, got %s", expected, actual))
    end

    AssertCharacter({ health = 80, energy = 80, stress = 20 }, "unwell", {
        activeAnomalies = { shoulder = { part = "肩部", level = 2 } },
    })
    AssertCharacter({ health = 80, energy = 80, stress = 20 }, "sick", {
        activeIllness = { id = "zero_energy_illness", remainingMonths = 2 },
    })
    local pendingBlockedCharacter = {
        liveState = { health = 80, energy = 80, stress = 20 },
        activeAnomalies = { waist = { part = "腰部", level = 3 } }, history = {}, currentLedger = {
            trainingBlocked = true,
            responseEvent = { id = "waist_level_3_training_block" },
        },
    }
    assert(MonthlyScene.ResolveCharacterState(pendingBlockedCharacter) == "unwell",
        "a pending forced-stop choice must not hide the character before settlement")
    local absentCharacter = {
        liveState = { health = 80, energy = 80, stress = 20 },
        activeAnomalies = { waist = { part = "腰部", level = 3 } }, history = {},
        currentLedger = {
            trainingBlocked = true,
            training = { actualVisits = 0 },
            settlement = {},
        },
    }
    assert(MonthlyScene.ResolveCharacterState(absentCharacter) == "empty")
    local choiceAbsentCharacter = {
        liveState = { health = 51, energy = 0, stress = 61 },
        activeAnomalies = {}, history = {},
        monthTrainingDecision = {
            resolved = true, plannedVisits = 4, finalVisits = 0,
            absenceReason = "fatigue_choice",
        },
        currentLedger = { monthTrainingDecision = {} },
    }
    assert(MonthlyScene.ResolveCharacterState(choiceAbsentCharacter) == "empty",
        "a resolved zero-visit combo choice must immediately hide the character")
    local attendingUnwellCharacter = {
        liveState = { health = 20, energy = 10, stress = 90 },
        activeAnomalies = { wrist = { part = "手腕", level = 1 } }, history = {},
        currentLedger = {
            training = { actualVisits = 1 },
            settlement = {},
        },
    }
    assert(MonthlyScene.ResolveCharacterState(attendingUnwellCharacter) == "unwell",
        "an attending character with an anomaly must be unwell even at exhausted values")
    AssertCharacter({ health = 80, energy = 15, stress = 20 }, "exhausted")
    AssertCharacter({ health = 25, energy = 80, stress = 20 }, "exhausted")
    AssertCharacter({ health = 80, energy = 80, stress = 85 }, "exhausted")
    AssertCharacter({ health = 44, energy = 29, stress = 70 }, "exhausted")
    AssertCharacter({ health = 80, energy = 80, stress = 61 }, "neutral")
    AssertCharacter({ health = 49, energy = 39, stress = 20 }, "tired")
    AssertCharacter({ health = 80, energy = 80, stress = 75 }, "tired")
    AssertCharacter({ health = 70, energy = 60, stress = 44 }, "energetic")
    AssertCharacter({ health = 60, energy = 55, stress = 50 }, "neutral")

    assert(#RareTalentData.Items == 12, "rare talent pool must contain twelve talents")
    assert(#EconomyData.VendingItems == 26,
        "the vending catalogue must contain permanent, random, and NPC items")
    assert(#EconomyData.StoreItems == 28,
        "the self-help catalogue must contain both tabs and all three pool types")
    local economyPoolCounts = { permanent = 0, random = 0, npc = 0 }
    for _, item in ipairs(EconomyData.ShopItems) do
        assert(item.shopType and item.poolType and item.repeatable ~= nil
            and item.description and item.effectText,
            "every shop item must use the unified item schema")
        economyPoolCounts[item.poolType] = (economyPoolCounts[item.poolType] or 0) + 1
    end
    assert(economyPoolCounts.permanent == 17
        and economyPoolCounts.random == 29
        and economyPoolCounts.npc == 8,
        "the three shop pools must keep their complete catalogue sizes")
    assert(EconomyData.CurrencyName == "活钱"
        and EconomyData.CurrencyIcon == "image/ui/gym-part-time/shift-stats/income.png")
    local talentWeight = 0
    for _, talent in ipairs(RareTalentData.Items) do talentWeight = talentWeight + talent.weight end
    assert(talentWeight == 100, "rare talent weights must total one hundred")
    assert(RareTalentData.Draw(1).id == "muscle_local_cache")
    assert(RareTalentData.Draw(100).id == "emergency_body_battery")
    local locationState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        playerName = "小满",
        identityId = "office_worker", specializationId = "technical_role",
        bodyProfile = { health = 56, energy = 43, stress = 74 },
    })
    assert(locationState.playerName == "小满", "registration name must persist into game state")
    assert(locationState.initialAge == nil,
        "new profiles must not store a real player age")
    locationState.initialAge = 29
    UnifiedState.Ensure(locationState)
    assert(locationState.initialAge == nil,
        "loading a legacy save must discard its stored player age")
    assert(GameState.GetSurvivalText(locationState) == "1月",
        "the first active month must be shown as one month survived")
    assert(locationState.uiState.locationPage.specialLocationsExpanded == false,
        "the special-location section must start collapsed and keep a persistent UI state")
    locationState.time.absoluteMonth = 26
    locationState.time.year = 3
    locationState.time.month = 2
    assert(GameState.GetSurvivalMonths(locationState) == 26
        and GameState.GetSurvivalText(locationState) == "2年2月",
        "survival duration must advance from the absolute game month without deriving an age")
    locationState.time.absoluteMonth = 1
    locationState.time.year = 1
    locationState.time.month = 1
    assert(EconomySystem.Balance(locationState) == 80, "every new profile must start with balance 80")
    local removedEndingState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    removedEndingState.twentyYearEnding = { status = "PENDING" }
    removedEndingState.phase = "GAME_OVER"
    removedEndingState.currentYearReport = { endReason = "life_completed" }
    UnifiedState.Ensure(removedEndingState)
    assert(removedEndingState.twentyYearEnding == nil
        and removedEndingState.phase == "MONTH_RESULT"
        and removedEndingState.currentYearReport == nil,
        "legacy twenty-year ending saves must resume normal monthly play")
    locationState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 6, maximum = 9 },
    }
    local locations = HealthLocationEngine.GenerateMonth(locationState, locationState.currentLedger)
    assert(#locations == 5, "ordinary months must keep gym outside the health-scene list")
    assert(FindHealthLocation(locationState, "LOAD").name == "公司工位")
    assert(FindHealthLocation(locationState, "RECOVERY").name == "住处")
    assert(FindHealthLocation(locationState, "ACTIVITY") == nil)
    assert(FindHealthLocation(locationState, "HOSPITAL").name == "医院")
    assert(FindHealthLocation(locationState, "MASSAGE").name == "按摩店")
    assert(FindHealthLocation(locationState, "STREET_STALL").name == "路边摊")
    assert(CountMonthlyHealthScenes(locationState) == 2,
        "poor recovery should add home while ordinary gym stays in training locations")
    for _, location in ipairs(locations) do
        assert(#location.signals <= 2 and #location.impacts <= 3)
    end
    local trainingLocations = LocationPresentationData.ResolveTrainingLocations(locationState)
    assert(#trainingLocations == 8,
        "the special-location catalog must exclude the main-screen gym")
    local expectedLocationNpcIds = {
        climbing_gym = { "bi_yi", "qiao_mian" },
        tennis_court = { "lu_si", "hao_tiantian", "dai_quan" },
        cycling_route = { "bi_yi", "zhen_ziran" },
        swimming_pool = { "chi_zhou", "jing_tai", "hao_tiantian", "lu_si", "tang_bo" },
        crossfit_box = { "he_zu", "levi", "kun_kun", "zhou_kai_dan" },
        hyrox_point = { "chang_xie", "jing_tai", "hao_tiantian", "lu_si", "bi_yi" },
        rehab_room = { "gu_huan", "tang_bo", "levi", "kun_kun", "zhou_kai_dan", "lin_wen" },
        hiking_route = { "yue_zhen", "lin_wen", "tang_bo", "jing_tai", "bi_yi" },
    }
    for _, trainingLocation in ipairs(trainingLocations) do
        assert(trainingLocation.id ~= "gym",
            "the main-screen gym must never be duplicated in special locations")
        local expectedNpcIds = expectedLocationNpcIds[trainingLocation.id]
        assert(#trainingLocation.npcPoolIds == #expectedNpcIds,
            "special locations must not manufacture unknown NPC counts")
        local normalEvent = TrainingLocationEventData.NormalEvents[trainingLocation.id]
        for index, npcId in ipairs(expectedNpcIds) do
            assert(trainingLocation.npcPoolIds[index] == npcId
                and NpcData.Get(npcId)
                and (NpcEventService.HasConfiguredLocationContent(
                    npcId, trainingLocation.id
                ) or (normalEvent and normalEvent.npcBonus
                    and normalEvent.npcBonus.npcId == npcId)),
                "every displayed location NPC must have a profile and real location content")
        end
        assert(trainingLocation.expectedVisits == nil,
            "special locations must not promise unsupported visit counts")
    end
    for _, locationId in ipairs(TrainingLocationService.LocationIds) do
        local normalEvent = TrainingLocationEventData.NormalEvents[locationId]
        assert(normalEvent and normalEvent.trigger == "LOCATION_VISIT"
            and normalEvent.locationId == locationId
            and normalEvent.eventType == "NORMAL"
            and normalEvent.expectedVisits == nil
            and #(normalEvent.choices or {}) >= 3,
            "every special location must retain an actionable normal event")
    end
    assert(trainingLocations[1].id == "climbing_gym"
        and trainingLocations[1].iconPath == PixelIconData.climbingGym)
    assert(trainingLocations[2].id == "tennis_court"
        and trainingLocations[2].iconPath == PixelIconData.tennisCourt)
    assert(trainingLocations[1].status == "locked" and trainingLocations[1].unlockCondition,
        "future training locations must remain visible without entering gameplay logic")
    TrainingLocationService.Unlock(locationState, "climbing_gym", "test")
    TrainingLocationService.MarkVisited(locationState, "climbing_gym")
    local locationsAfterUnlock = LocationPresentationData.ResolveTrainingLocations(locationState)
    assert(#locationsAfterUnlock == 8 and locationsAfterUnlock[1].status == "available",
        "unlocking a venue must keep it inside the same special-location pool")
    local tennisState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "office_worker", specializationId = "technical_role",
    })
    TrainingLocationService.Unlock(tennisState, "tennis_court", "test")
    TrainingLocationService.MarkVisited(tennisState, "tennis_court")
    tennisState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 2, maximum = 4 },
    }
    HealthLocationEngine.GenerateMonth(tennisState, tennisState.currentLedger)
    local tennisLocations = LocationPresentationData.ResolveTrainingLocations(tennisState)
    local haoPreview = nil
    for _, preview in ipairs(tennisLocations[2].npcPreviews or {}) do
        if preview.npcId == "hao_tiantian" then haoPreview = preview break end
    end
    assert(#tennisLocations[2].npcPreviews == 3
        and haoPreview and haoPreview.state ~= "known"
        and haoPreview.name == nil and haoPreview.avatar == nil,
        "a real unintroduced tennis NPC must remain one non-clickable question preview")
    assert(tennisLocations[2].event
        and tennisLocations[2].event.id == "tennis_court_monthly_training"
        and tennisLocations[2].event.trigger == "LOCATION_VISIT"
        and tennisLocations[2].event.eventType == "NORMAL",
        "an unlocked tennis court must generate an actionable monthly event")
    local tennisResult = HealthLocationEngine.ResolveTrainingLocation(
        tennisState, "tennis_court", "tennis_rally"
    )
    assert(tennisResult
        and tennisState.currentLedger.healthLocationHandledId == "TRAINING:tennis_court",
        "handling the tennis event must consume the shared monthly action")

    local locationStatusState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    TrainingLocationService.MarkConditionMet(locationStatusState, "swimming_pool", "test")
    local swimmingCondition = TrainingLocationService.GetState(
        locationStatusState, "swimming_pool"
    )
    local conditionPresentation = LocationPresentationData.ResolveTrainingLocations(
        locationStatusState
    )[4]
    assert(swimmingCondition.status == "CONDITION_MET"
        and swimmingCondition.conditionMetAt == 1
        and conditionPresentation.status == "condition_met"
        and conditionPresentation.conditionMet == true,
        "special locations must retain the intermediate condition-met state")
    TrainingLocationService.Unlock(locationStatusState, "swimming_pool", "test_unlock")
    local newSwimming = TrainingLocationService.GetState(locationStatusState, "swimming_pool")
    assert(newSwimming.status == "UNLOCKED" and newSwimming.isNew == true,
        "a newly unlocked special location must display the new-location state")
    assert(TrainingLocationService.MarkVisited(locationStatusState, "swimming_pool")
        and newSwimming.firstVisitedAt == 1 and newSwimming.isNew == false,
        "opening a location detail must clear isNew without consuming an action")
    newSwimming.firstVisitedAt = nil
    newSwimming.isNew = false
    assert(TrainingLocationService.MarkVisited(locationStatusState, "swimming_pool")
        and newSwimming.firstVisitedAt == 1,
        "a migrated unlocked location must persist its first visit even without a new badge")

    local legacyLocationState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    legacyLocationState.trainingLocationStates = nil
    legacyLocationState.unlockedTrainingLocations = { "tennis_court" }
    legacyLocationState.newTrainingLocationIds = { "tennis_court" }
    legacyLocationState.trainingLocationConditionsMet = { "swimming_pool" }
    TrainingLocationService.Ensure(legacyLocationState)
    assert(TrainingLocationService.GetState(legacyLocationState, "tennis_court").status
            == "UNLOCKED"
        and TrainingLocationService.GetState(legacyLocationState, "tennis_court").isNew
        and TrainingLocationService.GetState(legacyLocationState, "swimming_pool").status
            == "CONDITION_MET",
        "legacy location arrays must migrate into the unified location-state map")
    TrainingLocationService.MarkVisited(legacyLocationState, "tennis_court")
    assert(#legacyLocationState.unlockedTrainingLocations == 1
        and legacyLocationState.unlockedTrainingLocations[1] == "tennis_court"
        and #legacyLocationState.newTrainingLocationIds == 0
        and legacyLocationState.trainingLocationConditionsMet[1] == "swimming_pool",
        "the compatibility mirrors must stay synchronized after unified-state changes")

    local conditionState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    conditionState.liveState.health = 40
    TrainingLocationService.CheckConditions(conditionState)
    assert(TrainingLocationService.GetState(conditionState, "swimming_pool").status
            == "CONDITION_MET"
        and TrainingLocationService.SelectUnlockEvent(conditionState).id
            == "unlock_swimming_pool",
        "low health must write the swimming condition and expose its unlock event")
    conditionState.liveState.health = 80
    conditionState.playerStats.strength = 25
    conditionState.playerStats.endurance = 25
    TrainingLocationService.CheckConditions(conditionState)
    assert(TrainingLocationService.GetState(conditionState, "crossfit_box").status
        == "CONDITION_MET", "strength and endurance stage two must unlock the CrossFit prompt")
    conditionState.activeAnomalies.knee = {
        part = "膝部", level = 2, remainingMonths = 3, diagnosed = true,
    }
    TrainingLocationService.CheckConditions(conditionState)
    assert(TrainingLocationService.GetState(conditionState, "rehab_room").status
        == "UNLOCKED", "a diagnosed abnormal part must directly unlock rehabilitation")
    local legacyDiagnosisState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    legacyDiagnosisState.bodyAnomalyDiagnosisRecorded = nil
    legacyDiagnosisState.bodyAnomalyDiagnosisMigrationVersion = nil
    legacyDiagnosisState.diagnosisHistory = {}
    legacyDiagnosisState.activeAnomalies = {}
    legacyDiagnosisState.history = {
        {
            year = 1, month = 2,
            diagnosisDecision = { month = 2, sourceEventId = "hospital_diagnosis" },
        },
    }
    TrainingLocationService.CheckConditions(legacyDiagnosisState)
    assert(legacyDiagnosisState.bodyAnomalyDiagnosisRecorded == true
        and legacyDiagnosisState.bodyAnomalyDiagnosisMigrationVersion == 1
        and TrainingLocationService.GetState(legacyDiagnosisState, "rehab_room").status
            == "UNLOCKED",
        "legacy diagnosis ledgers must migrate once and unlock rehabilitation")
    local legacyHospitalVisitState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 }
    )
    legacyHospitalVisitState.rehabRoomReferralRecorded = nil
    legacyHospitalVisitState.rehabRoomReferralMigrationVersion = nil
    legacyHospitalVisitState.currentLedger = {
        serviceLocationHandledIds = { HOSPITAL = true },
    }
    TrainingLocationService.CheckConditions(legacyHospitalVisitState)
    assert(legacyHospitalVisitState.rehabRoomReferralRecorded == true
        and legacyHospitalVisitState.rehabRoomReferralMigrationVersion == 1
        and TrainingLocationService.GetState(
            legacyHospitalVisitState, "rehab_room"
        ).status == "UNLOCKED",
        "a completed hospital visit in the current legacy ledger must unlock rehabilitation")
    local archivedHospitalVisitState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 }
    )
    archivedHospitalVisitState.rehabRoomReferralRecorded = nil
    archivedHospitalVisitState.rehabRoomReferralMigrationVersion = nil
    archivedHospitalVisitState.stateHistory = {
        { sourceEventId = "health_location:HOSPITAL" },
    }
    TrainingLocationService.CheckConditions(archivedHospitalVisitState)
    assert(TrainingLocationService.GetState(
        archivedHospitalVisitState, "rehab_room"
    ).status == "UNLOCKED",
        "a retained hospital snapshot must recover the rehabilitation referral")
    conditionState.playerStats.endurance = 45
    TrainingLocationService.CheckConditions(conditionState)
    assert(TrainingLocationService.GetState(conditionState, "hiking_route").status
        == "CONDITION_MET", "endurance stage three must expose the hiking unlock event")
    local hyroxConditionState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    NpcRelationshipService.CompleteIntroduction(hyroxConditionState, "jing_tai")
    NpcRelationshipService.MarkEventCompleted(
        hyroxConditionState, "jing_tai", "jing_tai_not_competing", 2
    )
    TrainingLocationService.CheckConditions(hyroxConditionState)
    assert(TrainingLocationService.GetState(hyroxConditionState, "hyrox_point").status
        == "CONDITION_MET", "Static's established story must expose the Hyrox invitation")

    local climbingStoryState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    climbingStoryState.time = { absoluteMonth = 10, year = 1, month = 10 }
    local climbingBiYi = NpcRelationshipService.CompleteIntroduction(
        climbingStoryState, "bi_yi"
    )
    climbingBiYi.introducedMonth = 1
    climbingBiYi.currentLocationIds = { "gym", "commercial_gym", "climbing_gym" }
    NpcRelationshipService.MarkEventCompleted(
        climbingStoryState, "bi_yi", "biyi_unlock_climbing", 6
    )
    TrainingLocationService.Unlock(climbingStoryState, "climbing_gym", "test")
    local climbingVenueEvent = TrainingLocationEventService.GetTrainingLocationEvent(
        "climbing_gym", climbingStoryState
    )
    assert(climbingVenueEvent and climbingVenueEvent.id ~= "biyi_climbing_timeout",
        "Bi Yi's core climbing story must not be consumed by a venue visit")
    local climbingMonthlyStory = NpcEventService.SelectStoryEvent(climbingStoryState, "gym")
    assert(climbingMonthlyStory and climbingMonthlyStory.id == "biyi_climbing_timeout"
        and climbingMonthlyStory.trigger ~= "LOCATION_VISIT",
        "Bi Yi's core climbing story must return to the monthly NPC scheduler")

    local cyclingStoryState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    cyclingStoryState.time = { absoluteMonth = 18, year = 2, month = 6 }
    local cyclingBiYi = NpcRelationshipService.CompleteIntroduction(
        cyclingStoryState, "bi_yi"
    )
    cyclingBiYi.introducedMonth = 1
    cyclingBiYi.trust = 60
    cyclingBiYi.currentLocationIds = {
        "gym", "commercial_gym", "climbing_gym", "cycling_route",
    }
    NpcRelationshipService.MarkEventCompleted(
        cyclingStoryState, "bi_yi", "biyi_unlock_cycling", 13
    )
    local cyclingKun = NpcRelationshipService.CompleteIntroduction(
        cyclingStoryState, "kun_kun"
    )
    cyclingKun.currentLocationIds = { "gym", "commercial_gym" }
    TrainingLocationService.Unlock(cyclingStoryState, "cycling_route", "test")
    local cyclingVenueStory = TrainingLocationEventService.GetTrainingLocationEvent(
        "cycling_route", cyclingStoryState
    )
    assert(cyclingVenueStory and cyclingVenueStory.id == "biyi_zero_kilometer"
        and cyclingVenueStory.trigger == "LOCATION_VISIT"
        and cyclingVenueStory.locationId == "cycling_route",
        "Bi Yi's optional zero-kilometer crossover must remain venue-limited")
    local cyclingMonthlyStory = NpcEventService.SelectStoryEvent(cyclingStoryState, "gym")
    assert(cyclingMonthlyStory and cyclingMonthlyStory.id == "biyi_unmapped_road"
        and cyclingMonthlyStory.trigger ~= "LOCATION_VISIT"
        and cyclingMonthlyStory.conditions.requiredEvents[1] == "biyi_unlock_cycling",
        "Bi Yi's core ending must progress monthly without consuming a cycling event")

    local oldCyclingSave = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local oldCyclingBiYi = NpcRelationshipService.CompleteIntroduction(oldCyclingSave, "bi_yi")
    oldCyclingBiYi.completedEvents.biyi_plan_no_watermelon = true
    oldCyclingSave.npcCompletedEvents.biyi_plan_no_watermelon = true
    oldCyclingSave.trainingLocationStateVersion = 1
    TrainingLocationService.Ensure(oldCyclingSave)
    assert(oldCyclingBiYi.completedEvents.biyi_unmapped_road ~= true
        and oldCyclingBiYi.completedEvents.biyi_relationship_route ~= true,
        "old venue-event saves must not fabricate Bi Yi core-story completion")

    local rehabState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    rehabState.activeAnomalies.waist = {
        part = "腰部", level = 2, remainingMonths = 3, diagnosed = true,
    }
    TrainingLocationService.Unlock(rehabState, "rehab_room", "test")
    rehabState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 2, maximum = 4 },
    }
    HealthLocationEngine.GenerateMonth(rehabState, rehabState.currentLedger)
    local rehabResult = HealthLocationEngine.ResolveTrainingLocation(
        rehabState, "rehab_room", "rehab_complete"
    )
    assert(rehabResult and rehabState.activeAnomalies.waist.remainingMonths == 2
        and rehabState.currentLedger.healthLocationHandledId == "TRAINING:rehab_room",
        "rehabilitation choices must shorten anomaly recovery and consume the action only on resolve")
    local trainingResult = HealthLocationEngine.ResolveTrainingLocation(
        locationState, "climbing_gym", "climbing_repeat_route"
    )
    assert(trainingResult
        and locationState.currentLedger.trainingLocationHandledIds.climbing_gym)
    assert(locationState.currentLedger.healthLocationHandledId == "TRAINING:climbing_gym",
        "handling a real special-location event must consume the monthly health-scene action")
    local locationResult = HealthLocationEngine.Resolve(locationState, "LOAD", "leave_to_sleep")
    assert(locationResult == nil,
        "a health scene must not remain actionable after a location event consumes the slot")
    assert(FindHealthLocation(locationState, "RECOVERY").locked,
        "all unselected monthly health scenes must lock immediately")
    assert(FindHealthLocation(locationState, "STREET_STALL").locked,
        "permanent services must share the monthly health-scene action")
    assert(HealthLocationEngine.Resolve(locationState, "RECOVERY", "serious_sleep") == nil,
        "only one health location may be handled per month")
    assert(HealthLocationEngine.Resolve(locationState, "MASSAGE", "serious_massage") == nil,
        "permanent services must not provide a second monthly handling action")
    local stressBeforeAuto = locationState.liveState.stress
    HealthLocationEngine.SettleUnprocessed(locationState, locationState.currentLedger)
    assert(locationState.liveState.stress == stressBeforeAuto + 2,
        "unprocessed automatic health scenes must still contribute their monthly settlement effects")

    local massageState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    massageState.economy.balance = 100
    massageState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    HealthLocationEngine.GenerateMonth(massageState, massageState.currentLedger)
    local energyBeforeMassage = massageState.liveState.energy
    assert(HealthLocationEngine.Resolve(massageState, "MASSAGE", "serious_massage"))
    assert(massageState.liveState.energy == math.min(100, energyBeforeMassage + 20)
        and EconomySystem.Balance(massageState) == 50,
        "massage must restore 20 energy and cost 50")
    assert(massageState.currentLedger.healthLocationHandledId == "MASSAGE",
        "massage must consume the shared monthly health-scene action")

    local healthySceneState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        bodyProfile = { health = 82, energy = 80, stress = 30 },
    })
    healthySceneState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    HealthLocationEngine.GenerateMonth(healthySceneState, healthySceneState.currentLedger)
    assert(CountMonthlyHealthScenes(healthySceneState) == 1,
        "a stable ordinary month should only expose the life-load health scene")

    local healthFirstState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        bodyProfile = { health = 76, energy = 68, stress = 42 },
    })
    healthFirstState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    TrainingLocationService.Unlock(healthFirstState, "swimming_pool", "test")
    HealthLocationEngine.GenerateMonth(healthFirstState, healthFirstState.currentLedger)
    assert(HealthLocationEngine.Resolve(healthFirstState, "LOAD", "leave_to_sleep"))
    assert(HealthLocationEngine.ResolveTrainingLocation(
        healthFirstState, "swimming_pool", "swim_slow"
    ) == nil, "a special-location event must not provide a second active handling action")
    assert(healthFirstState.currentLedger.healthLocationHandledId == "LOAD"
        and not healthFirstState.currentLedger.trainingLocationHandledIds.swimming_pool,
        "health scenes and special locations must share the single monthly handling slot")

    local unemployedLocationState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
            identityId = "office_worker", specializationId = "technical_role",
            bodyProfile = { health = 76, energy = 68, stress = 42 },
        }
    )
    unemployedLocationState.employmentStatus = "unemployed"
    unemployedLocationState.unemploymentState.isUnemployed = true
    unemployedLocationState.identity.category = "unemployed"
    unemployedLocationState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    TrainingLocationService.Unlock(unemployedLocationState, "rehab_room", "test")
    TrainingLocationService.Unlock(unemployedLocationState, "swimming_pool", "test")
    HealthLocationEngine.GenerateMonth(
        unemployedLocationState, unemployedLocationState.currentLedger
    )
    local unemployedCityWalk = FindHealthLocation(unemployedLocationState, "LOAD")
    assert(unemployedCityWalk and unemployedCityWalk.name == "City Walk"
        and unemployedCityWalk.status == "时间很充裕"
        and unemployedCityWalk.event.choices[1].id == "city_walk_wander"
        and unemployedCityWalk.event.choices[1].text == "闲逛"
        and unemployedCityWalk.event.choices[2].id == "city_walk_scavenge"
        and unemployedCityWalk.event.choices[2].text == "捡垃圾",
        "an unemployed player's permanent monthly location must become City Walk")
    assert(HealthLocationEngine.ActionLimit(unemployedLocationState) == 2
        and HealthLocationEngine.RemainingActions(unemployedLocationState) == 2
        and MonthlyHealthComponents.HeaderDescription(2)
            == "因为失业的原因你很闲，所以可以去的地方又多了。",
        "unemployment must grant two monthly location actions and explain the extra free time")
    local legacyUnemployedActionState = {
        employmentStatus = "unemployed",
        currentLedger = { healthLocationHandledId = "LOAD" },
    }
    assert(HealthLocationEngine.RemainingActions(legacyUnemployedActionState) == 1,
        "legacy unemployment saves must infer one remaining action from the old handled id")
    assert(HealthLocationEngine.CommitLocationEntry(
        unemployedLocationState, "LOAD", false
    ) and HealthLocationEngine.RemainingActions(unemployedLocationState) == 2
        and FindHealthLocation(unemployedLocationState, "HOSPITAL").locked ~= true
        and HealthLocationEngine.IsServiceAvailable(unemployedLocationState, "HOSPITAL"),
        "opening the first unemployed location must not spend or visually disable an action")
    local actionsUsedAfterFirstEntry = HealthLocationEngine.ActionsUsed(
        unemployedLocationState
    )
    assert(HealthLocationEngine.CommitLocationEntry(
        unemployedLocationState, "LOAD", false
    ) and HealthLocationEngine.ActionsUsed(unemployedLocationState)
            == actionsUsedAfterFirstEntry
        and HealthLocationEngine.RemainingActions(unemployedLocationState) == 2
        and unemployedLocationState.currentLedger.pendingLocationEntry.locationId == "LOAD",
        "reopening the first pending location must show the same event without spending again")
    assert(not HealthLocationEngine.CommitLocationEntry(
        unemployedLocationState, "HOSPITAL", false
    ) and HealthLocationEngine.RemainingActions(unemployedLocationState) == 2
        and FindHealthLocation(unemployedLocationState, "HOSPITAL").locked ~= true
        and unemployedLocationState.currentLedger.pendingLocationEntry.locationId == "LOAD",
        "another active-looking location must wait until the first pending event is completed")
    assert(HealthLocationEngine.Resolve(
        unemployedLocationState, "LOAD", "city_walk_wander"
    ) and HealthLocationEngine.RemainingActions(unemployedLocationState) == 1
        and FindHealthLocation(unemployedLocationState, "HOSPITAL").locked ~= true,
        "finishing the first unemployed location must leave every unhandled location available")
    for _, location in ipairs(unemployedLocationState.currentLedger.healthLocations) do
        assert(location.handled or location.locked ~= true,
            "no unhandled location may be disabled after the first unemployed action")
    end
    local unemployedTrainingLocations = LocationPresentationData.ResolveTrainingLocations(
        unemployedLocationState
    )
    ---@type table|nil
    local unemployedRehab = nil
    for _, location in ipairs(unemployedTrainingLocations) do
        if location.id == "rehab_room" then unemployedRehab = location break end
    end
    assert(unemployedRehab and not unemployedRehab.actionSpent,
        "the first unemployed location action must not disable special locations")
    assert(HealthLocationEngine.CommitLocationEntry(
        unemployedLocationState, "MASSAGE", false
    ) and HealthLocationEngine.RemainingActions(unemployedLocationState) == 1
        and FindHealthLocation(unemployedLocationState, "HOSPITAL").locked ~= true,
        "opening the second unemployed location must keep its action until a choice resolves")
    for _, location in ipairs(unemployedLocationState.currentLedger.healthLocations) do
        assert(location.handled or location.locked ~= true,
            "no location may visually disable while one action still remains")
    end
    assert(HealthLocationEngine.Resolve(
        unemployedLocationState, "MASSAGE", "serious_massage"
    ) and HealthLocationEngine.RemainingActions(unemployedLocationState) == 0,
        "the final unemployed action must be charged only after its choice resolves")
    for _, location in ipairs(unemployedLocationState.currentLedger.healthLocations) do
        assert(location.handled or location.locked == true,
            "every other unhandled location must disable only after no actions remain")
    end
    local exhaustedTrainingLocations = LocationPresentationData.ResolveTrainingLocations(
        unemployedLocationState
    )
    ---@type table|nil
    local exhaustedRehab = nil
    for _, location in ipairs(exhaustedTrainingLocations) do
        if location.id == "rehab_room" then exhaustedRehab = location break end
    end
    assert(exhaustedRehab and exhaustedRehab.actionSpent,
        "using the final unemployed action must disable unhandled special locations")
    assert(HealthLocationEngine.Resolve(
        unemployedLocationState, "HOSPITAL", "confirm_healthy"
    ) == nil, "unemployment must not provide a third monthly location action")

    local cityWalkIncomeState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
            identityId = "office_worker", specializationId = "technical_role",
        }
    )
    cityWalkIncomeState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    HealthLocationEngine.GenerateMonth(cityWalkIncomeState, cityWalkIncomeState.currentLedger)
    assert(FindHealthLocation(cityWalkIncomeState, "LOAD").name == "公司工位",
        "an employed player's load location must remain occupation-specific")
    cityWalkIncomeState.employmentStatus = "unemployed"
    cityWalkIncomeState.unemploymentState.isUnemployed = true
    HealthLocationEngine.GenerateMonth(cityWalkIncomeState, cityWalkIncomeState.currentLedger)
    local migratedCityWalk = FindHealthLocation(cityWalkIncomeState, "LOAD")
    assert(migratedCityWalk.name == "City Walk"
        and migratedCityWalk.event.choices[2].direction:find("0～10 活钱", 1, true),
        "an active month must migrate its old workplace card to City Walk after unemployment")
    local cityWalkBalanceBefore = EconomySystem.Balance(cityWalkIncomeState)
    local cityWalkResult = HealthLocationEngine.Resolve(
        cityWalkIncomeState, "LOAD", "city_walk_scavenge"
    )
    local cityWalkIncome = EconomySystem.Balance(cityWalkIncomeState) - cityWalkBalanceBefore
    assert(cityWalkResult and cityWalkIncome >= 0 and cityWalkIncome <= 10
        and table.concat(cityWalkResult.text or {}, " "):find(
            "活钱 +" .. tostring(cityWalkIncome), 1, true
        ), "picking up litter during City Walk must transparently award 0 to 10 cash")

    local repeatedUnemployedLocationState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
            identityId = "office_worker", specializationId = "technical_role",
            bodyProfile = { health = 76, energy = 68, stress = 42 },
        }
    )
    repeatedUnemployedLocationState.employmentStatus = "unemployed"
    repeatedUnemployedLocationState.unemploymentState.isUnemployed = true
    repeatedUnemployedLocationState.identity.category = "unemployed"
    repeatedUnemployedLocationState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    HealthLocationEngine.GenerateMonth(
        repeatedUnemployedLocationState,
        repeatedUnemployedLocationState.currentLedger
    )
    assert(HealthLocationEngine.CommitLocationEntry(
        repeatedUnemployedLocationState, "LOAD", false
    ) and HealthLocationEngine.Resolve(
        repeatedUnemployedLocationState, "LOAD", "city_walk_wander"
    ), "the first unemployed visit to a location must resolve normally")
    local repeatedLoad = FindHealthLocation(repeatedUnemployedLocationState, "LOAD")
    assert(HealthLocationEngine.LocationHandledCount(
            repeatedUnemployedLocationState.currentLedger, "LOAD", false
        ) == 1
        and repeatedLoad.handled ~= true
        and HealthLocationEngine.RemainingActions(repeatedUnemployedLocationState) == 1,
        "the first unemployed visit must show one handled visit without disabling the location")
    assert(HealthLocationEngine.CommitLocationEntry(
        repeatedUnemployedLocationState, "LOAD", false
    ) and HealthLocationEngine.RemainingActions(repeatedUnemployedLocationState) == 1,
        "opening the second visit at the same location must not charge it early")
    assert(HealthLocationEngine.Resolve(
        repeatedUnemployedLocationState, "LOAD", "city_walk_wander"
    ) and HealthLocationEngine.LocationHandledCount(
        repeatedUnemployedLocationState.currentLedger, "LOAD", false
    ) == 2 and repeatedLoad.handled == true
        and HealthLocationEngine.RemainingActions(repeatedUnemployedLocationState) == 0,
        "the second visit to the same location must resolve and record two handled visits")
    local stressBeforeRepeatedSettlement = repeatedUnemployedLocationState.liveState.stress
    HealthLocationEngine.SettleUnprocessed(
        repeatedUnemployedLocationState,
        repeatedUnemployedLocationState.currentLedger
    )
    assert(repeatedUnemployedLocationState.liveState.stress == stressBeforeRepeatedSettlement,
        "a location handled manually must not receive its automatic settlement again")

    local legacyRepeatedLocationState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
            identityId = "office_worker", specializationId = "technical_role",
        }
    )
    legacyRepeatedLocationState.employmentStatus = "unemployed"
    legacyRepeatedLocationState.unemploymentState.isUnemployed = true
    legacyRepeatedLocationState.identity.category = "unemployed"
    legacyRepeatedLocationState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        healthLocationActionsUsed = 1,
        healthLocationHandledId = "LOAD",
        healthLocationHandledIds = { LOAD = true },
        trainingLocationHandledIds = {},
        serviceLocationHandledIds = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    HealthLocationEngine.GenerateMonth(
        legacyRepeatedLocationState, legacyRepeatedLocationState.currentLedger
    )
    assert(HealthLocationEngine.LocationHandledCount(
            legacyRepeatedLocationState.currentLedger, "LOAD", false
        ) == 1
        and FindHealthLocation(legacyRepeatedLocationState, "LOAD").handled ~= true
        and HealthLocationEngine.CommitLocationEntry(
            legacyRepeatedLocationState, "LOAD", false
        ),
        "old unemployed saves with one handled location must migrate to a reusable first visit")

    local repeatedTrainingLocationState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
            identityId = "office_worker", specializationId = "technical_role",
        }
    )
    repeatedTrainingLocationState.employmentStatus = "unemployed"
    repeatedTrainingLocationState.unemploymentState.isUnemployed = true
    repeatedTrainingLocationState.identity.category = "unemployed"
    repeatedTrainingLocationState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    TrainingLocationService.Unlock(repeatedTrainingLocationState, "rehab_room", "test")
    HealthLocationEngine.GenerateMonth(
        repeatedTrainingLocationState, repeatedTrainingLocationState.currentLedger
    )
    assert(HealthLocationEngine.CommitLocationEntry(
        repeatedTrainingLocationState, "rehab_room", true
    ) and HealthLocationEngine.ResolveTrainingLocation(
        repeatedTrainingLocationState, "rehab_room", "rehab_complete"
    ), "the first special-location visit must resolve for an unemployed player")
    local repeatedTrainingLocations = LocationPresentationData.ResolveTrainingLocations(
        repeatedTrainingLocationState
    )
    ---@type table|nil
    local repeatedRehab = nil
    for _, location in ipairs(repeatedTrainingLocations) do
        if location.id == "rehab_room" then repeatedRehab = location break end
    end
    assert(repeatedRehab and repeatedRehab.handledCount == 1
        and repeatedRehab.handled ~= true and repeatedRehab.actionSpent ~= true,
        "a special location must remain active after its first unemployed visit")
    assert(HealthLocationEngine.CommitLocationEntry(
        repeatedTrainingLocationState, "rehab_room", true
    ) and HealthLocationEngine.ResolveTrainingLocation(
        repeatedTrainingLocationState, "rehab_room", "rehab_complete"
    ) and HealthLocationEngine.LocationHandledCount(
        repeatedTrainingLocationState.currentLedger, "rehab_room", true
    ) == 2, "the second unemployed action may also reuse the same special location")

    local committedEntryState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    committedEntryState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    HealthLocationEngine.GenerateMonth(committedEntryState, committedEntryState.currentLedger)
    assert(HealthLocationEngine.CommitLocationEntry(committedEntryState, "LOAD", false)
        and committedEntryState.currentLedger.healthLocationHandledId == nil
        and committedEntryState.currentLedger.pendingLocationEntry.locationId == "LOAD"
        and HealthLocationEngine.RemainingActions(committedEntryState) == 1
        and FindHealthLocation(committedEntryState, "HOSPITAL").locked ~= true,
        "opening a non-store location must persist its event without spending or disabling")
    assert(not HealthLocationEngine.CommitLocationEntry(
        committedEntryState, "HOSPITAL", false
    ) and HealthLocationEngine.RemainingActions(committedEntryState) == 1,
        "another location must show the pending-event prompt without consuming the action")
    assert(HealthLocationEngine.Resolve(committedEntryState, "LOAD", "leave_to_sleep")
        and committedEntryState.currentLedger.pendingLocationEntry == nil
        and committedEntryState.currentLedger.healthLocationHandledId == "LOAD"
        and HealthLocationEngine.RemainingActions(committedEntryState) == 0,
        "a resolved choice must clear its pending entry and consume the action")

    local legacyPendingState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    legacyPendingState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        healthLocationActionsUsed = 1,
        healthLocationHandledId = "LOAD",
        pendingLocationEntry = {
            locationId = "LOAD", isTrainingLocation = false, actionId = "LOAD",
        },
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    HealthLocationEngine.GenerateMonth(legacyPendingState, legacyPendingState.currentLedger)
    assert(HealthLocationEngine.ActionsUsed(legacyPendingState) == 0
        and HealthLocationEngine.RemainingActions(legacyPendingState) == 1
        and legacyPendingState.currentLedger.pendingLocationEntry.actionAccountingVersion == 2,
        "old saves must refund an action that was charged only for opening a pending event")
    assert(HealthLocationEngine.Resolve(legacyPendingState, "LOAD", "leave_to_sleep")
        and HealthLocationEngine.RemainingActions(legacyPendingState) == 0,
        "a migrated pending event must charge exactly once after its choice resolves")

    local committedTrainingState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    committedTrainingState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    TrainingLocationService.Unlock(committedTrainingState, "rehab_room", "test")
    TrainingLocationService.Unlock(committedTrainingState, "swimming_pool", "test")
    HealthLocationEngine.GenerateMonth(
        committedTrainingState, committedTrainingState.currentLedger
    )
    assert(HealthLocationEngine.CommitLocationEntry(
        committedTrainingState, "rehab_room", true
    ), "opening rehabilitation must persist its pending event without spending")
    ---@type table|nil
    local pendingRehab = nil
    ---@type table|nil
    local blockedSwimming = nil
    for _, location in ipairs(
        LocationPresentationData.ResolveTrainingLocations(committedTrainingState)
    ) do
        if location.id == "rehab_room" then pendingRehab = location end
        if location.id == "swimming_pool" then blockedSwimming = location end
    end
    assert(pendingRehab and pendingRehab.entryCommitted and not pendingRehab.actionSpent
        and blockedSwimming and not blockedSwimming.actionSpent
        and HealthLocationEngine.RemainingActions(committedTrainingState) == 1,
        "opening a training location must keep every venue visually active until a choice resolves")
    assert(HealthLocationEngine.CommitLocationEntry(
        committedTrainingState, "rehab_room", true
    ) and not HealthLocationEngine.CommitLocationEntry(
        committedTrainingState, "swimming_pool", true
    ), "only the pending training location may be reopened before choosing an action")
    assert(HealthLocationEngine.ResolveTrainingLocation(
        committedTrainingState, "rehab_room", "rehab_complete"
    ) and HealthLocationEngine.RemainingActions(committedTrainingState) == 0,
        "a training action must be charged only after its choice resolves")
    for _, location in ipairs(
        LocationPresentationData.ResolveTrainingLocations(committedTrainingState)
    ) do
        if location.id == "swimming_pool" then
            assert(location.actionSpent,
                "other training locations must disable after the final choice uses the action")
        end
    end

    local economyState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "student", specializationId = "graduate_student",
        bodyProfile = { health = 60, energy = 40, stress = 55 },
    })
    economyState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 6, maximum = 9 },
    }
    local economyMonth = EconomySystem.EnsureMonth(economyState, economyState.currentLedger)
    assert(#economyMonth.storeStock.TRAINING >= 8
        and #economyMonth.storeStock.TRAINING <= 9
        and #economyMonth.storeStock.MAINTENANCE == 9,
        "each self-help tab must show all permanent goods plus three random goods")
    local firstMonthlyVending = EconomySystem.VendingItemsForState(
        economyState, economyState.currentLedger
    )
    assert(#firstMonthlyVending >= 6 and #firstMonthlyVending <= 7,
        "the vending snapshot must contain three permanent, three random, and at most one NPC item")
    local firstVendingItem = firstMonthlyVending[1]
    local firstVendingPrice = EconomySystem.VendingPrice(economyState, firstVendingItem)
    assert(firstVendingPrice == math.max(1,
        math.floor(firstVendingItem.price / 3 + 0.5)),
        "vending prices must be reduced to one third of configured prices")
    local firstStoreItem = EconomySystem.MonthStock(
        economyState, economyState.currentLedger, "TRAINING"
    )[1]
    local baseStorePrice = EconomySystem.StorePrice(economyState, firstStoreItem)
    assert(baseStorePrice == math.max(1, math.floor(firstStoreItem.price / 3 + 0.5)),
        "self-help store prices must be reduced to one third of configured prices")
    economyState.gymPartTimeState.journalRewards.gym_old_hand = true
    assert(EconomySystem.StorePrice(economyState, firstStoreItem)
        == math.max(1, math.floor(firstStoreItem.price / 3 * 0.85 + 0.5))
        and EconomySystem.VendingPrice(economyState, firstVendingItem)
            == math.max(1, math.floor(firstVendingItem.price / 3 * 0.85 + 0.5)),
        "gym old hand reward must reduce both consumer entry prices by fifteen percent")
    economyState.gymPartTimeState.journalRewards.gym_old_hand = nil
    local storeBalanceBefore = EconomySystem.Balance(economyState)
    local storePurchase = EconomySystem.PurchaseStoreItem(
        economyState, economyState.currentLedger, firstStoreItem.id
    )
    assert(storePurchase.ok
        and EconomySystem.Balance(economyState) == storeBalanceBefore - baseStorePrice
        and economyState.economy.purchaseHistory[#economyState.economy.purchaseHistory].price
            == baseStorePrice,
        "self-help store display price, affordability and actual charge must match")
    local vendingPurchase = EconomySystem.PurchaseVending(
        economyState, economyState.currentLedger, firstVendingItem.id
    )
    assert(vendingPurchase.ok
        and EconomySystem.Balance(economyState) == 80 - firstVendingPrice)
    assert(not EconomySystem.PurchaseVending(
        economyState, economyState.currentLedger, firstMonthlyVending[2].id
    ).ok, "the vending machine must allow only one item per month")
    assert(EconomySystem.CreditMonthlyIncome(economyState, economyState.currentLedger) == 20)
    assert(EconomySystem.Balance(economyState) == 100 - firstVendingPrice,
        "students must receive twenty each month")
    assert(EconomySystem.CreditMonthlyIncome(economyState, economyState.currentLedger) == 0,
        "monthly income must never be credited twice")
    local stableSnapshot = economyState.shopMonthlyState
    local stableVendingIds = table.concat(stableSnapshot.vendingItemIds, ",")
    EconomySystem.EnsureMonth(economyState, economyState.currentLedger)
    assert(economyState.shopMonthlyState == stableSnapshot
        and table.concat(economyState.shopMonthlyState.vendingItemIds, ",") == stableVendingIds,
        "opening either shop repeatedly in one month must preserve the saved snapshot")

    local snapshotState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    snapshotState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
    }
    EconomySystem.EnsureMonth(snapshotState, snapshotState.currentLedger)
    local firstSnapshot = snapshotState.shopMonthlyState
    assert(firstSnapshot.selfHelpNpcItemId == nil and firstSnapshot.vendingNpcItemId == nil,
        "unknown NPCs must never contribute an item to a monthly snapshot")
    local previousTraining = {}
    local previousMaintenance = {}
    local previousVending = {}
    for _, id in ipairs(firstSnapshot.selfHelpRandomItemIds.TRAINING) do
        previousTraining[id] = true
    end
    for _, id in ipairs(firstSnapshot.selfHelpRandomItemIds.MAINTENANCE) do
        previousMaintenance[id] = true
    end
    for _, id in ipairs(firstSnapshot.vendingRandomItemIds) do previousVending[id] = true end
    snapshotState.time = { absoluteMonth = 2, year = 1, month = 2 }
    snapshotState.currentLedger = {
        year = 1, month = 2, facts = {}, statChanges = {}, stateHistory = {},
    }
    EconomySystem.EnsureMonth(snapshotState, snapshotState.currentLedger)
    local secondSnapshot = snapshotState.shopMonthlyState
    for _, id in ipairs(secondSnapshot.selfHelpRandomItemIds.TRAINING) do
        assert(not previousTraining[id], "training random goods must not repeat in consecutive months")
    end
    for _, id in ipairs(secondSnapshot.selfHelpRandomItemIds.MAINTENANCE) do
        assert(not previousMaintenance[id], "maintenance random goods must not repeat in consecutive months")
    end
    for _, id in ipairs(secondSnapshot.vendingRandomItemIds) do
        assert(not previousVending[id], "vending random goods must not repeat in consecutive months")
    end
    assert((secondSnapshot.selfHelpNpcItemId and 1 or 0)
        + (secondSnapshot.vendingNpcItemId and 1 or 0) <= 1,
        "the two stores must share a single monthly NPC-item slot")
    assert(EconomySystem.MonthlyIncomeFor(locationState) == 100,
        "office workers must receive one hundred per month")
    local freelanceIncomeState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "freelancer",
    })
    local caregiverIncomeState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "family_caregiver",
    })
    assert(EconomySystem.MonthlyIncomeFor(freelanceIncomeState) == 87)
    assert(EconomySystem.MonthlyIncomeFor(caregiverIncomeState) == 60)
    assert(EconomySystem.MonthlyIncomeText(freelanceIncomeState, 87)
        == "一笔拖了两个月的尾款到账，活钱 +87")

    local function NewHousingState(residence, balance, relationship)
        local housingState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
        housingState.lifeBackground = housingState.lifeBackground or {}
        housingState.lifeBackground.residence = residence
        if relationship then housingState.lifeBackground.relationship = relationship end
        housingState.economy.balance = balance
        return housingState
    end
    local aloneHousingState = NewHousingState("alone", 100)
    local aloneHousingLedger = { year = 1, month = 1 }
    assert(EconomySystem.MonthlyHousingCostFor(aloneHousingState) == 40
        and EconomySystem.ChargeMonthlyHousing(aloneHousingState, aloneHousingLedger) == 40
        and EconomySystem.Balance(aloneHousingState) == 60,
        "living alone must automatically cost forty each month")
    assert(EconomySystem.ChargeMonthlyHousing(aloneHousingState, aloneHousingLedger) == 0
        and EconomySystem.Balance(aloneHousingState) == 60,
        "monthly housing cost must never be charged twice")
    assert(EconomySystem.MonthlyHousingText(aloneHousingState, 40)
        == "本月独居住房支出，活钱 -40")

    local sharedHousingState = NewHousingState("shared", 100)
    assert(EconomySystem.MonthlyHousingCostFor(sharedHousingState) == 20
        and EconomySystem.ChargeMonthlyHousing(
            sharedHousingState, { year = 1, month = 1 }
        ) == 20
        and EconomySystem.Balance(sharedHousingState) == 80,
        "shared housing must automatically cost twenty each month")
    assert(EconomySystem.MonthlyHousingText(sharedHousingState, 20)
        == "本月合租住房支出，活钱 -20")

    local freeHousingState = NewHousingState("with_parents", 100)
    assert(EconomySystem.MonthlyHousingCostFor(freeHousingState) == 0
        and EconomySystem.ChargeMonthlyHousing(
            freeHousingState, { year = 1, month = 1 }
        ) == 0
        and EconomySystem.Balance(freeHousingState) == 100,
        "living with parents must not add a housing cost")
    freeHousingState.lifeBackground.residence = "with_partner"
    assert(EconomySystem.MonthlyHousingCostFor(freeHousingState) == 0,
        "partner housing without dating or marriage must not add a housing cost")

    local datingHousingState = NewHousingState("with_partner", 100, "dating")
    assert(EconomySystem.MonthlyHousingCostFor(datingHousingState) == 10
        and EconomySystem.ChargeMonthlyHousing(
            datingHousingState, { year = 1, month = 1 }
        ) == 10
        and EconomySystem.Balance(datingHousingState) == 90
        and EconomySystem.MonthlyHousingText(datingHousingState, 10)
            == "本月与伴侣同住房租，活钱 -10",
        "dating while living together must charge ten rent every month")

    local marriedHousingState = NewHousingState("with_partner", 3000, "married")
    local firstMortgageLedger = { year = 1, month = 1 }
    assert(EconomySystem.MonthlyHousingCostFor(marriedHousingState) == 20
        and EconomySystem.ChargeMonthlyHousing(
            marriedHousingState, firstMortgageLedger
        ) == 20
        and marriedHousingState.economy.partnerMortgageMonthsPaid == 1
        and EconomySystem.MonthlyHousingText(marriedHousingState, 20)
            == "本月与伴侣同住房贷，活钱 -20（1 / 120 个月）",
        "married partner housing must begin a saved ten-year mortgage")
    assert(EconomySystem.ChargeMonthlyHousing(
            marriedHousingState, firstMortgageLedger
        ) == 0 and marriedHousingState.economy.partnerMortgageMonthsPaid == 1,
        "rebuilding one month must not advance the mortgage twice")
    for mortgageMonth = 2, 120 do
        assert(EconomySystem.ChargeMonthlyHousing(marriedHousingState, {
            year = math.floor((mortgageMonth - 1) / 12) + 1,
            month = ((mortgageMonth - 1) % 12) + 1,
        }) == 20)
    end
    assert(marriedHousingState.economy.partnerMortgageMonthsPaid == 120
        and EconomySystem.MonthlyHousingCostFor(marriedHousingState) == 0
        and EconomySystem.ChargeMonthlyHousing(
            marriedHousingState, { year = 11, month = 1 }
        ) == 0,
        "the partner mortgage must stop after 120 fully paid months")

    local shortMortgageState = NewHousingState("with_partner", 5, "married")
    assert(EconomySystem.ChargeMonthlyHousing(
            shortMortgageState, { year = 1, month = 1 }
        ) == 5 and shortMortgageState.economy.partnerMortgageMonthsPaid == 0,
        "an underpaid mortgage month must not count toward the ten-year term")
    shortMortgageState.economy.balance = 20
    assert(EconomySystem.ChargeMonthlyHousing(
            shortMortgageState, { year = 1, month = 2 }
        ) == 20 and shortMortgageState.economy.partnerMortgageMonthsPaid == 1,
        "a later fully paid mortgage month must advance the saved term")

    local lowBalanceHousingState = NewHousingState("alone", 15)
    assert(EconomySystem.ChargeMonthlyHousing(
        lowBalanceHousingState, { year = 1, month = 1 }
    ) == 15 and EconomySystem.Balance(lowBalanceHousingState) == 0,
        "housing cost must stop at zero when available money is insufficient")

    local fatherCashState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    fatherCashState.time.absoluteMonth = 59
    fatherCashState.time.year = 5
    fatherCashState.time.month = 11
    fatherCashState.economy.totalEarned = 1500
    fatherCashState.currentLedger = { year = 5, month = 11, moneyChanges = {} }
    assert(not FatherIllnessService.CheckAfterSettlement(fatherCashState),
        "father illness must not trigger before an eligible year end")
    fatherCashState.time.absoluteMonth = 60
    fatherCashState.time.month = 12
    fatherCashState.currentLedger.month = 12
    assert(FatherIllnessService.CheckAfterSettlement(fatherCashState)
        and fatherCashState.phase == "FATHER_ILLNESS_EVENT",
        "father illness must force its saved decision state at an eligible year end")
    fatherCashState.economy.balance = 10000
    assert(FatherIllnessService.PayCashForTreatment(fatherCashState)
        and EconomySystem.Balance(fatherCashState) == 0
        and fatherCashState.fatherIllnessState.initialChoice == "paid_cash"
        and not fatherCashState.fatherIllnessState.fatherIllnessUntreated,
        "cash treatment must cost exactly ten thousand and finish the illness line")
    assert(not FatherIllnessService.CheckAfterSettlement(fatherCashState),
        "a treated father illness event must never trigger again")
    fatherCashState.time.absoluteMonth = 66
    fatherCashState.time.year = 6
    fatherCashState.time.month = 6
    assert(FatherIllnessService.CheckAfterSettlement(fatherCashState)
        and FatherIllnessService.IsRecoveryNoticePending(fatherCashState),
        "father recovery popup must appear six months after treatment")
    assert(FatherIllnessService.AcknowledgeRecovery(fatherCashState)
        and not FatherIllnessService.IsRecoveryNoticePending(fatherCashState),
        "father recovery notice must be acknowledged only once")

    local fatherLoanState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    fatherLoanState.time.absoluteMonth = 60
    fatherLoanState.time.year = 5
    fatherLoanState.time.month = 12
    fatherLoanState.economy.totalEarned = 1500
    fatherLoanState.currentLedger = { year = 5, month = 12, moneyChanges = {} }
    FatherIllnessService.CheckAfterSettlement(fatherLoanState)
    local balanceBeforeLoanAd = EconomySystem.Balance(fatherLoanState)
    assert(not FatherIllnessService.PayCashForTreatment(fatherLoanState),
        "insufficient cash must never be allowed to overdraw for treatment")
    assert(FatherIllnessService.UnlockMedicalLoan(fatherLoanState)
        and EconomySystem.Balance(fatherLoanState) == balanceBeforeLoanAd,
        "the rewarded ad must unlock borrowing without crediting the wallet")
    assert(FatherIllnessService.UseMedicalLoanForTreatment(fatherLoanState),
        "an unlocked medical loan must pay for this treatment directly")
    local medicalDebt = DebtSystem.FindBySource(fatherLoanState, "father_illness_treatment")
    assert(medicalDebt and medicalDebt.principal == 10000
        and medicalDebt.interestRate == 0.02
        and medicalDebt.interestAmount == 200
        and medicalDebt.totalPayable == 10200
        and medicalDebt.remainingPrincipal == 10200
        and not medicalDebt.isPaidOff
        and EconomySystem.Balance(fatherLoanState) == balanceBeforeLoanAd,
        "medical borrowing must create debt without passing money through the wallet")
    fatherLoanState.economy.balance = 180
    local repaymentLedger = { year = 2, month = 1, moneyChanges = {} }
    assert(DebtSystem.RepayFromMonthlyIncome(fatherLoanState, repaymentLedger, 100)
        == math.floor(100 * DebtData.MonthlyIncomeRepaymentRatio + 0.5)
        and medicalDebt.remainingPrincipal
            == 10200 - math.floor(100 * DebtData.MonthlyIncomeRepaymentRatio + 0.5),
        "monthly debt repayment must use the configured share of actual income")
    local debtSummary = DebtSystem.Summary(fatherLoanState, 100)
    assert(debtSummary.activeCount == 1 and debtSummary.monthlyRepayment == 25
        and debtSummary.estimatedMonths == math.ceil(debtSummary.totalRemaining / 25)
        and debtSummary.totalRepaid == 25,
        "profile debt summary must match the real monthly repayment ratio")
    assert(DebtSystem.RepayFromMonthlyIncome(fatherLoanState, repaymentLedger, 100) == 0,
        "debt repayment must never run twice for one monthly ledger")
    FatherIllnessService.SyncLoanSnapshot(fatherLoanState)
    local fatherLoanDto = SaveCodec.ToPersistence(fatherLoanState, 1)
    local restoredFatherLoan = fatherLoanDto and SaveCodec.Restore(fatherLoanDto) or nil
    assert(restoredFatherLoan
        and restoredFatherLoan.fatherIllnessState.initialChoice == "medical_loan"
        and restoredFatherLoan.fatherIllnessState.medicalLoanRemainingDebt
            == medicalDebt.remainingPrincipal
        and restoredFatherLoan.debtState.debts[1].remainingPrincipal
            == medicalDebt.remainingPrincipal,
        "medical debt and father illness resolution must survive save restoration")

    local deferredFatherState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    deferredFatherState.economy.totalEarned = 1500
    deferredFatherState.time = { absoluteMonth = 59, year = 5, month = 11 }
    MajorMedicalEventPolicy.MarkLevelFourSurgery(
        deferredFatherState, "waist_level_four_emergency"
    )
    deferredFatherState.time = { absoluteMonth = 60, year = 5, month = 12 }
    assert(not FatherIllnessService.CheckAfterSettlement(deferredFatherState)
        and deferredFatherState.majorMedicalEventPolicy.fatherSurgeryDeferralCount == 1,
        "a recent level-four surgery must defer an eligible father event by one year")
    deferredFatherState.time = { absoluteMonth = 71, year = 6, month = 11 }
    MajorMedicalEventPolicy.MarkLevelFourSurgery(
        deferredFatherState, "knee_level_four_emergency"
    )
    deferredFatherState.time = { absoluteMonth = 72, year = 6, month = 12 }
    assert(not FatherIllnessService.CheckAfterSettlement(deferredFatherState)
        and deferredFatherState.majorMedicalEventPolicy.fatherSurgeryDeferralCount == 2,
        "a second consecutive surgery year must record the second father deferral")
    deferredFatherState.time = { absoluteMonth = 83, year = 7, month = 11 }
    MajorMedicalEventPolicy.MarkLevelFourSurgery(
        deferredFatherState, "wrist_level_four_emergency"
    )
    deferredFatherState.time = { absoluteMonth = 84, year = 7, month = 12 }
    assert(FatherIllnessService.CheckAfterSettlement(deferredFatherState)
        and deferredFatherState.phase == "FATHER_ILLNESS_EVENT"
        and deferredFatherState.majorMedicalEventPolicy.fatherSurgeryDeferralCount == 0,
        "the father event must trigger on the third year despite another recent surgery")

    local legacyMajorEventState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 }
    )
    legacyMajorEventState.time = { absoluteMonth = 359, year = 30, month = 11 }
    legacyMajorEventState.currentLedger = {
        absoluteMonth = 359, year = 30, month = 11, moneyChanges = {},
    }
    assert(not FatherIllnessService.CheckAfterSettlement(legacyMajorEventState)
        and not CarAccidentService.CheckAfterSettlement(legacyMajorEventState),
        "an overdue legacy father event must reserve priority until the next year end")
    legacyMajorEventState.time = { absoluteMonth = 360, year = 30, month = 12 }
    legacyMajorEventState.currentLedger.absoluteMonth = 360
    legacyMajorEventState.currentLedger.month = 12
    assert(FatherIllnessService.CheckAfterSettlement(legacyMajorEventState)
        and legacyMajorEventState.phase == "FATHER_ILLNESS_EVENT"
        and not CarAccidentService.CheckAfterSettlement(legacyMajorEventState),
        "a decades-old save must receive the missed father event before a car accident")
    legacyMajorEventState.economy.balance = FatherIllnessService.TreatmentCost
    assert(FatherIllnessService.PayCashForTreatment(legacyMajorEventState))
    legacyMajorEventState.time = { absoluteMonth = 365, year = 31, month = 5 }
    assert(not CarAccidentService.CheckAfterSettlement(legacyMajorEventState),
        "father illness and car accident must never occur less than six months apart")
    legacyMajorEventState.time = { absoluteMonth = 372, year = 31, month = 12 }
    assert(CarAccidentService.CheckAfterSettlement(legacyMajorEventState),
        "an overdue legacy car accident may trigger after the high-cost cooldown")

    local untreatedFatherState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    untreatedFatherState.time.absoluteMonth = 60
    untreatedFatherState.time.year = 5
    untreatedFatherState.time.month = 12
    untreatedFatherState.economy.totalEarned = 1500
    untreatedFatherState.currentLedger = { year = 5, month = 12, moneyChanges = {} }
    FatherIllnessService.CheckAfterSettlement(untreatedFatherState)
    assert(FatherIllnessService.DeferTreatment(untreatedFatherState)
        and untreatedFatherState.fatherIllnessState.fatherIllnessUntreated
        and untreatedFatherState.fatherIllnessState.fatherDeathDueMonth == 66,
        "untreated father illness must persist a six-month death deadline")
    untreatedFatherState.time.absoluteMonth = 65
    assert(not FatherIllnessService.CheckAfterSettlement(untreatedFatherState))
    untreatedFatherState.time.absoluteMonth = 66
    untreatedFatherState.time.year = 6
    untreatedFatherState.time.month = 6
    assert(FatherIllnessService.CheckAfterSettlement(untreatedFatherState)
        and untreatedFatherState.phase == "FATHER_DEATH_EVENT"
        and untreatedFatherState.fatherIllnessState.fatherDeathTriggered,
        "untreated father illness must force the death notice in month eighteen")
    assert(FatherIllnessService.AcknowledgeDeath(untreatedFatherState)
        and untreatedFatherState.fatherIllnessState.fatherDeceased
        and not FatherIllnessService.CheckAfterSettlement(untreatedFatherState),
        "father death notification must persist and never repeat")
    local mourningBuff = ActiveBuffSystem.GetById(untreatedFatherState, "father_mourning")
    assert(mourningBuff and mourningBuff.remainingMonths == 12
        and mourningBuff.monthlyStressDelta == 10
        and mourningBuff.monthlyEnergyDelta == -10,
        "father death must add a visible twelve-month mourning buff")
    local mourningStressBefore = untreatedFatherState.liveState.stress
    local mourningEnergyBefore = untreatedFatherState.liveState.energy
    for mourningMonth = 1, 12 do
        local mourningLedger = {
            year = 2 + math.floor((mourningMonth - 1) / 12),
            month = ((mourningMonth + 5) % 12) + 1,
            statChanges = {}, stateHistory = {},
        }
        assert(FatherIllnessService.ApplyMourningMonth(
            untreatedFatherState, mourningLedger
        ) and mourningLedger.fatherMemoryIndex == mourningMonth
            and mourningLedger.fatherMemoryText,
            "each mourning month must apply one ordered childhood memory")
        if mourningMonth == 1 then
            assert(untreatedFatherState.liveState.stress
                    == math.min(100, mourningStressBefore + 10)
                and untreatedFatherState.liveState.energy
                    == math.max(0, mourningEnergyBefore - 10),
                "mourning must add ten stress and remove ten energy each month")
        end
        ActiveBuffSystem.AdvanceMonth(untreatedFatherState, mourningLedger)
    end
    assert(not ActiveBuffSystem.GetById(untreatedFatherState, "father_mourning"),
        "the mourning buff must disappear after twelve applied months")

    local studentCareerState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "student", specializationId = "high_school_student",
    })
    for completedMonth = 1, 35 do
        assert(StudentCareerSystem.CompleteSettledMonth(studentCareerState, {
            year = math.floor((completedMonth - 1) / 12) + 1,
            month = ((completedMonth - 1) % 12) + 1,
        }))
    end
    assert(studentCareerState.studentCareer.monthsInStage == 35
        and not studentCareerState.studentCareer.transitionRequired,
        "student graduation must not trigger before the thirty-sixth settled month")
    local graduationLedger = { year = 3, month = 12 }
    assert(StudentCareerSystem.CompleteSettledMonth(studentCareerState, graduationLedger))
    assert(studentCareerState.studentCareer.monthsInStage == 36
        and studentCareerState.studentCareer.transitionRequired
        and StudentCareerSystem.PendingType(studentCareerState) == "STUDENT_TRANSITION",
        "the thirty-sixth settled student month must require graduation handling")
    assert(not StudentCareerSystem.CompleteSettledMonth(studentCareerState, { year = 3, month = 12 })
        and studentCareerState.studentCareer.monthsInStage == 36,
        "rebuilding the same month must not advance student progress twice")
    local studyResult = StudentCareerSystem.ContinueStudy(studentCareerState)
    assert(studyResult and studentCareerState.studentCareer.stage == "undergraduate"
        and studentCareerState.studentCareer.monthsInStage == 0
        and studentCareerState.incomeMode == "student_fixed",
        "continuing study must reset only the new stage clock and keep student income")
    assert(studentCareerState.occupationRemarks[1] == "早八偶发"
        and studentCareerState.identity.subtype == "undergraduate_student",
        "continuing study must switch stage remarks and event-pool routing")
    assert(#studentCareerState.education.history == 1
        and studentCareerState.education.history[1].stage == "high_school")

    local phdCareerState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "student", specializationId = "phd_student",
    })
    phdCareerState.studentCareer.monthsInStage = 36
    phdCareerState.studentCareer.transitionRequired = true
    phdCareerState.studentCareer.transitionEventId = "PHD_STAGE_TRANSITION"
    assert(StudentCareerSystem.TransitionEvent(phdCareerState).continueStage == nil,
        "doctoral graduation must not expose another student stage")
    assert(StudentCareerSystem.BeginWorkforceSelection(phdCareerState))
    assert(StudentCareerSystem.TransitionToOccupation(
        phdCareerState, "office_worker", nil
    ) == nil, "occupations with specializations must reject an incomplete selection")
    local balanceBeforeWorkforce = EconomySystem.Balance(phdCareerState)
    local workforceResult = StudentCareerSystem.TransitionToOccupation(
        phdCareerState, "office_worker", "technical_role"
    )
    assert(workforceResult and phdCareerState.occupation == "office_worker"
        and phdCareerState.studentCareer == nil
        and phdCareerState.enteredWorkforceFromStudent
        and phdCareerState.socialWork.monthsWorkedAfterStudent == 0)
    assert(EconomySystem.Balance(phdCareerState) == balanceBeforeWorkforce,
        "confirming a post-student occupation must not immediately credit income")
    local firstWorkLedger = { year = 4, month = 1, statChanges = {} }
    local firstWorkIncome = EconomySystem.CreditMonthlyIncome(phdCareerState, firstWorkLedger)
    assert(firstWorkIncome >= 50 and firstWorkIncome <= 150,
        "the first complete post-student work month must credit between fifty and one hundred fifty")
    local workBalanceAfterIncome = EconomySystem.Balance(phdCareerState)
    assert(EconomySystem.CreditMonthlyIncome(
        phdCareerState, { year = 4, month = 1, statChanges = {} }
    ) == 0 and EconomySystem.Balance(phdCareerState) == workBalanceAfterIncome,
        "state-level income settlement must survive a rebuilt ledger")
    for workedMonth = 1, 35 do
        local absolute = 36 + workedMonth
        StudentCareerSystem.CompleteSettledMonth(phdCareerState, {
            year = math.floor((absolute - 1) / 12) + 1,
            month = ((absolute - 1) % 12) + 1,
        })
    end
    assert(phdCareerState.socialWork.monthsWorkedAfterStudent == 35
        and not phdCareerState.socialWork.occupationalDiseaseEventRequired,
        "post-student occupational disease must not trigger after thirty-five work months")
    StudentCareerSystem.CompleteSettledMonth(phdCareerState, { year = 6, month = 12 })
    assert(phdCareerState.socialWork.monthsWorkedAfterStudent == 36
        and StudentCareerSystem.PendingType(phdCareerState) == "OCCUPATIONAL_DISEASE_EVENT")
    local diseaseResult = StudentCareerSystem.ResolveOccupationalDisease(phdCareerState)
    assert(diseaseResult and diseaseResult.type == "added"
        and #phdCareerState.occupationalConditions == 2,
        "three years of work must add a new occupational condition without deleting the student condition")
    assert(StudentCareerSystem.ResolveOccupationalDisease(phdCareerState) == nil,
        "the post-student occupational disease event must resolve only once")
    local repeatedDisease = OccupationalConditionSystem.Grant(
        phdCareerState, "office_worker", "重复测试"
    )
    assert(repeatedDisease.type == "upgraded"
        and #phdCareerState.occupationalConditions == 2,
        "granting the same condition id must upgrade instead of duplicate")
    for _ = 1, 6 do
        OccupationalConditionSystem.Grant(phdCareerState, "office_worker", "封顶测试")
    end
    assert(repeatedDisease.condition.level == 4
        and #phdCareerState.occupationalConditions == 2,
        "occupational condition upgrades must stop at level four")

    local resignationState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
            identityId = "office_worker", specializationId = "technical_role",
        }
    )
    assert(StudentCareerSystem.CanResign(resignationState),
        "a normally employed character must be allowed to resign")
    local resignationResult = StudentCareerSystem.Resign(resignationState)
    local resignationHistory = resignationState.careerHistory[
        #resignationState.careerHistory
    ]
    assert(resignationResult
        and resignationState.employmentStatus == "unemployed"
        and resignationState.incomeMode == "unemployed"
        and resignationState.identity.displayName == "失业中"
        and resignationState.lastMonthlyIncome == 0
        and EconomySystem.MonthlyIncomeFor(resignationState) == 0
        and resignationState.unemploymentState.previousOccupation == "office_worker"
        and resignationState.unemploymentState.monthsUnemployed == 0,
        "resigning must enter the same immediate unemployment state as a job loss")
    assert(resignationHistory
        and resignationHistory.type == "job_loss"
        and resignationHistory.transitionType == "voluntary_resignation",
        "voluntary resignation must remain distinguishable in career history")
    assert(not StudentCareerSystem.CanResign(resignationState)
        and StudentCareerSystem.Resign(resignationState) == nil,
        "an unemployed character must not be able to resign repeatedly")
    for month = 1, 12 do
        local ledger = { year = 2, month = month, statChanges = {}, stateHistory = {} }
        assert(StudentCareerSystem.SettleEmploymentMonth(resignationState, ledger))
        StudentCareerSystem.CompleteSettledMonth(resignationState, ledger)
    end
    assert(resignationState.unemploymentState.monthsUnemployed == 12
        and StudentCareerSystem.PendingType(resignationState)
            == "UNEMPLOYMENT_TO_FREELANCER_EVENT"
        and StudentCareerSystem.BecomeFreelancerAfterUnemployment(resignationState),
        "resignation must reuse the twelve-month freelancer transition from job loss")

    local caregiverFreelancerState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, { identityId = "family_caregiver" }
    )
    caregiverFreelancerState.caregiverFreelanceState.pending = true
    local dualCareerResult = StudentCareerSystem.BecomeFreelancerAfterUnemployment(
        caregiverFreelancerState
    )
    assert(dualCareerResult and StudentCareerSystem.CanResign(caregiverFreelancerState),
        "a caregiver freelancer must receive the resignation action")
    local leaveFreelanceResult = StudentCareerSystem.Resign(caregiverFreelancerState)
    assert(leaveFreelanceResult
        and caregiverFreelancerState.dualCareer == nil
        and caregiverFreelancerState.occupation == "family_caregiver"
        and caregiverFreelancerState.identity.displayName == "全职照护者"
        and caregiverFreelancerState.employmentStatus == "employed"
        and caregiverFreelancerState.incomeMode == "family_caregiver_fixed"
        and EconomySystem.MonthlyIncomeFor(caregiverFreelancerState) == 60
        and not StudentCareerSystem.CanResign(caregiverFreelancerState),
        "resigning from the dual career must keep caregiving and its household income")

    for _, registration in ipairs({
        { identityId = "student", specializationId = "undergraduate_student" },
        { identityId = "family_caregiver" },
        { identityId = "freelancer" },
    }) do
        local stateWithoutResignation = GameState.CreateNew(
            "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, registration
        )
        assert(not StudentCareerSystem.CanResign(stateWithoutResignation)
            and StudentCareerSystem.Resign(stateWithoutResignation) == nil,
            "students, caregivers, and freelancers must not receive a resignation action")
    end
    local pendingJobLossState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, { identityId = "office_worker" }
    )
    pendingJobLossState.unemploymentState.pendingForcedEvent = "job_loss"
    assert(not StudentCareerSystem.CanResign(pendingJobLossState)
        and StudentCareerSystem.Resign(pendingJobLossState) == nil,
        "resignation must not bypass an already pending forced job-loss event")

    local unemploymentState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
            identityId = "office_worker", specializationId = "technical_role",
            bodyProfile = { health = 50, energy = 60, stress = 40 },
        }
    )
    assert(unemploymentState.unemploymentState.triggerMonth == 60,
        "social careers must use the fixed fifth-year unemployment trigger during testing")
    unemploymentState.totalSocialWorkMonths = 58
    StudentCareerSystem.CompleteSettledMonth(unemploymentState, { year = 5, month = 11 })
    assert(unemploymentState.totalSocialWorkMonths == 59
        and StudentCareerSystem.PendingType(unemploymentState) == nil,
        "job loss must not trigger in the fifty-ninth settled work month")
    StudentCareerSystem.CompleteSettledMonth(unemploymentState, { year = 5, month = 12 })
    assert(unemploymentState.totalSocialWorkMonths == 60
        and StudentCareerSystem.PendingType(unemploymentState) == "SOCIAL_JOB_LOSS_EVENT",
        "the sixtieth settled work month must require the job-loss event")
    local conditionsBeforeJobLoss = #unemploymentState.occupationalConditions
    local anomaliesBeforeJobLoss = unemploymentState.activeAnomalies
    assert(StudentCareerSystem.EnterUnemployment(unemploymentState)
        and StudentCareerSystem.EnterUnemployment(unemploymentState) == nil,
        "job loss must resolve exactly once")
    assert(unemploymentState.identity.displayName == "失业中"
        and unemploymentState.identity.category == "unemployed"
        and unemploymentState.identity.subtype == nil
        and unemploymentState.identity.specializationName == nil,
        "job loss must remove the previous occupation from the current identity")
    assert(EconomySystem.MonthlyIncomeFor(unemploymentState) == 0,
        "unemployed characters must receive zero monthly income")
    local beforeUnemployment = {
        health = unemploymentState.liveState.health,
        energy = unemploymentState.liveState.energy,
        stress = unemploymentState.liveState.stress,
    }
    for month = 1, 12 do
        local ledger = { year = 6, month = month, statChanges = {}, stateHistory = {} }
        assert(StudentCareerSystem.SettleEmploymentMonth(unemploymentState, ledger))
        assert(not StudentCareerSystem.SettleEmploymentMonth(unemploymentState, ledger),
            "the same unemployment month must not settle twice")
        StudentCareerSystem.CompleteSettledMonth(unemploymentState, ledger)
    end
    assert(unemploymentState.unemploymentState.monthsUnemployed == 12
        and unemploymentState.totalSocialWorkMonths == 60
        and StudentCareerSystem.PendingType(unemploymentState)
            == "UNEMPLOYMENT_TO_FREELANCER_EVENT",
        "twelve unemployment months must pause work tenure and require a livelihood transition")
    assert(math.abs(unemploymentState.liveState.health
            - math.min(100, beforeUnemployment.health + 9.6)) < 0.001
        and unemploymentState.liveState.energy == math.max(0, beforeUnemployment.energy - 12)
        and unemploymentState.liveState.stress == math.min(100, beforeUnemployment.stress + 12),
        "unemployment monthly body changes must settle exactly once after health scaling")
    assert(StudentCareerSystem.BecomeFreelancerAfterUnemployment(unemploymentState)
        and StudentCareerSystem.BecomeFreelancerAfterUnemployment(unemploymentState) == nil,
        "the post-unemployment freelancer transition must resolve exactly once")
    StudentCareerSystem.Ensure(unemploymentState)
    assert(unemploymentState.occupation == "freelancer"
        and unemploymentState.incomeMode == "post_unemployment_fixed"
        and EconomySystem.MonthlyIncomeFor(unemploymentState) == 50
        and unemploymentState.unemploymentState.isResolved,
        "post-unemployment freelance income must remain fixed after state migration")
    assert(#unemploymentState.occupationalConditions == conditionsBeforeJobLoss
        and unemploymentState.activeAnomalies == anomaliesBeforeJobLoss,
        "job loss and career transition must preserve existing body records")

    for _, exemptOccupation in ipairs({ "family_caregiver", "freelancer" }) do
        local exemptState = GameState.CreateNew(
            "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, { identityId = exemptOccupation }
        )
        assert(exemptState.unemploymentState.triggerMonth == nil,
            "caregivers and freelancers must not receive a job-loss trigger month")
        exemptState.totalSocialWorkMonths = 59
        StudentCareerSystem.CompleteSettledMonth(exemptState, { year = 5, month = 12 })
        assert(exemptState.totalSocialWorkMonths == 59
            and StudentCareerSystem.PendingType(exemptState) == nil
            and exemptState.employmentStatus == "employed",
            "caregivers and freelancers must bypass the forced unemployment event")
        exemptState.unemploymentState.pendingForcedEvent = "job_loss"
        StudentCareerSystem.Ensure(exemptState)
        assert(exemptState.unemploymentState.pendingForcedEvent == nil
            and StudentCareerSystem.EnterUnemployment(exemptState) == nil,
            "legacy pending job-loss events must be cleared for exempt occupations")
    end

    local legacyStudentState = {
        occupation = "student",
        identity = { category = "student", subtype = "博士生" },
        time = { year = 2, month = 4, absoluteMonth = 16 },
        occupationalCondition = OccupationalConditionSystem.Create("student"),
    }
    StudentCareerSystem.Ensure(legacyStudentState)
    OccupationalConditionSystem.EnsureAll(legacyStudentState)
    assert(legacyStudentState.studentCareer.stage == "phd"
        and #legacyStudentState.occupationalConditions == 1,
        "legacy student stages and single occupational conditions must migrate without duplication")

    local officeWorkState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "office_worker", specializationId = "technical_role",
        bodyProfile = { health = 60, energy = 60, stress = 50 },
    })
    officeWorkState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 6, maximum = 9 },
    }
    officeWorkState.careerWorkCount = 2
    officeWorkState.careerLevel = 1
    HealthLocationEngine.GenerateMonth(officeWorkState, officeWorkState.currentLedger)
    local regularWorkBalance = EconomySystem.Balance(officeWorkState)
    assert(HealthLocationEngine.Resolve(officeWorkState, "LOAD", "finish_load")
        and EconomySystem.Balance(officeWorkState) == regularWorkBalance
        and officeWorkState.careerWorkCount == 3
        and officeWorkState.currentLedger.careerPromotion
        and officeWorkState.currentLedger.careerPromotion.oldLevel == 1
        and officeWorkState.currentLedger.careerPromotion.newLevel == 2,
        "regular workplace handling must grant career progress without live money")

    local officeMoneyState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "office_worker", specializationId = "technical_role",
        bodyProfile = { health = 60, energy = 60, stress = 50 },
    })
    officeMoneyState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 6, maximum = 9 },
    }
    HealthLocationEngine.GenerateMonth(officeMoneyState, officeMoneyState.currentLedger)
    local officeBalanceBefore = EconomySystem.Balance(officeMoneyState)
    local officeEnergyBefore = officeMoneyState.liveState.energy
    local officeStressBefore = officeMoneyState.liveState.stress
    assert(HealthLocationEngine.Resolve(officeMoneyState, "LOAD", "work_for_cash"))
    local officeIncome = EconomySystem.Balance(officeMoneyState) - officeBalanceBefore
    assert(officeIncome >= 10 and officeIncome <= 20
        and officeMoneyState.careerWorkCount == 1,
        "workplace overtime must grant only the random overtime fee plus career progress")
    assert(officeMoneyState.liveState.energy <= officeEnergyBefore - 4
        and officeMoneyState.liveState.energy >= officeEnergyBefore - 8)
    assert(officeMoneyState.liveState.stress >= officeStressBefore + 3
        and officeMoneyState.liveState.stress <= officeStressBefore + 7)

    local storeState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    storeState.economy.balance = 2000
    storeState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
    }
    local storeMonth = EconomySystem.EnsureMonth(storeState, storeState.currentLedger)
    local beltPurchase = EconomySystem.PurchaseStoreItem(
        storeState, storeState.currentLedger, "training_belt"
    )
    assert(beltPurchase.ok and EconomySystem.Owns(storeState, "training_belt"))
    local trainingStockAfterPurchase = EconomySystem.MonthStock(
        storeState, storeState.currentLedger, "TRAINING"
    )
    local ownedBeltStillVisible = false
    for _, item in ipairs(trainingStockAfterPurchase) do
        if item.id == "training_belt" then ownedBeltStillVisible = true end
    end
    assert(ownedBeltStillVisible,
        "a permanent shelf item must remain visible after purchase so the UI can show owned state")
    assert(not EconomySystem.PurchaseStoreItem(
        storeState, storeState.currentLedger, "training_belt"
    ).ok, "permanent equipment must not be purchased twice")
    storeState.economy.ownedItems.lifting_belt = true
    EconomySystem.Ensure(storeState)
    assert(EconomySystem.Owns(storeState, "training_belt"),
        "legacy lifting-belt ownership must migrate to the renamed equipment id")
    assert(not EconomySystem.PurchaseStoreItem(
        storeState, storeState.currentLedger, "npc_kunkun_tight_vest"
    ).ok, "items outside the monthly stock must not be purchasable")
    storeState.activeAnomalies.waist = {
        part = "腰部", level = 1, remainingMonths = 2, diagnosed = true,
    }
    assert(EconomySystem.PurchaseStoreItem(
        storeState, storeState.currentLedger, "heat_patch"
    ).ok)
    assert(storeState.activeAnomalies.waist.remainingMonths == 1,
        "a heat patch must reduce the longest anomaly duration by one month")
    storeState.activeAnomalies.waist = nil
    storeState.activeAnomalies.shoulder = {
        part = "肩部", level = 1, remainingMonths = 2, diagnosed = true,
    }
    assert(not EconomySystem.PurchaseStoreItem(
        storeState, storeState.currentLedger, "massage_ball"
    ).ok, "a massage ball must require an eligible lower-body anomaly")
    storeState.activeAnomalies.shoulder = nil
    local foamPurchase = EconomySystem.PurchaseStoreItem(
        storeState, storeState.currentLedger, "foam_roller"
    )
    local stressBeforeFoamRoller = storeState.liveState.stress
    local foamResult = EconomySystem.UseFoamRoller(
        storeState, storeState.currentLedger
    )
    assert(foamPurchase.ok and foamResult.ok
        and storeState.liveState.stress == math.max(0, stressBeforeFoamRoller - 3)
        and not EconomySystem.UseFoamRoller(storeState, storeState.currentLedger).ok,
        "the foam roller must be an explicit once-per-month pressure action")
    assert(EconomySystem.PurchaseStoreItem(
        storeState, storeState.currentLedger, "ice_pack"
    ).ok)
    assert(EconomySystem.PurchaseStoreItem(
        storeState, storeState.currentLedger, "ice_pack"
    ).ok)
    assert(EconomySystem.PurchaseStoreItem(
        storeState, storeState.currentLedger, "ice_pack"
    ).ok)
    assert(not EconomySystem.PurchaseStoreItem(
        storeState, storeState.currentLedger, "ice_pack"
    ).ok and EconomySystem.ItemChargeCount(storeState, "ice_pack") == 3,
        "held recovery goods must stop at three charges")
    UnifiedState.ApplyAbnormalPart(
        storeState, storeState.currentLedger, "test:acute_injury",
        { partId = "shoulder", label = "肩部", level = 2, duration = 2 }
    )
    assert(storeState.activeAnomalies.shoulder.level == 1
        and EconomySystem.ItemChargeCount(storeState, "ice_pack") == 2,
        "the next acute injury must consume one ice pack and reduce its level by one")

    local couponState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    couponState.economy.balance = 100
    NpcRelationshipService.CompleteIntroduction(couponState, "zhou_kai_dan")
    NpcRelationshipService.MarkEventCompleted(couponState, "zhou_kai_dan", "zhou_intro")
    local couponLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
    }
    EconomySystem.EnsureMonth(couponState, couponLedger)
    table.insert(
        couponState.shopMonthlyState.selfHelpItemIds.TRAINING,
        "npc_zhoukaidan_trial_coupon"
    )
    local couponResult = EconomySystem.PurchaseStoreItem(
        couponState, couponLedger, "npc_zhoukaidan_trial_coupon"
    )
    assert(couponResult.ok and couponLedger.responseEvent
        and couponLedger.responseEvent.id == "zhou_trial_coupon_sales"
        and EconomySystem.Owns(couponState, "npc_zhoukaidan_trial_coupon")
        and #(couponLedger.moneyChanges or {}) == 0,
        "the free Zhou Kaidan coupon must immediately occupy an available response-event slot")

    local brokeHospitalState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    brokeHospitalState.economy.balance = 0
    brokeHospitalState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    UnifiedState.ApplyAbnormalPart(
        brokeHospitalState, brokeHospitalState.currentLedger, "broke_anomaly",
        { partId = "knee", label = "膝部", level = 1, duration = 2 }
    )
    HealthLocationEngine.GenerateMonth(brokeHospitalState, brokeHospitalState.currentLedger)
    assert(HealthLocationEngine.Resolve(
        brokeHospitalState, "HOSPITAL", "diagnose_anomalies"
    ) == nil, "hospital diagnosis must reject a player who cannot pay the examination fee")
    assert(brokeHospitalState.currentLedger.healthLocationHandledId == nil
        and EconomySystem.Balance(brokeHospitalState) == 0)
    assert(#RegistrationData.Identities == 6, "registration must expose six identity groups")
    local streetState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "student", specializationId = "graduate_student",
        bodyProfile = { health = 65, energy = 44, stress = 60 },
    })
    streetState.time.absoluteMonth = 3
    streetState.time.month = 3
    streetState.currentLedger = {
        year = 1, month = 3, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 6, maximum = 9 },
    }
    local streetLocations = HealthLocationEngine.GenerateMonth(streetState, streetState.currentLedger)
    assert(FindHealthLocation(streetState, "STREET_STALL").name == "路边摊",
        "the street stall must remain permanently visible")
    local bodyFatBeforeStall = streetState.playerStats.bodyFat
    local stressBeforeStall = streetState.liveState.stress
    local balanceBeforeStall = EconomySystem.Balance(streetState)
    assert(HealthLocationEngine.Resolve(streetState, "STREET_STALL", "eat_everything"))
    assert(streetState.playerStats.bodyFat > bodyFatBeforeStall,
        "eating at the street stall must increase internal body fat")
    assert(streetState.liveState.stress == math.max(0, stressBeforeStall - 20)
        and EconomySystem.Balance(streetState) == balanceBeforeStall - 50,
        "the street stall must reduce 20 stress and cost 50")
    assert(#RegistrationData.Genders == 3, "registration must expose male, female, and nonbinary choices")
    assert(#RegistrationData.RandomNames >= 10, "full random registration needs a usable neutral name pool")
    local expectedConditions = {
        student = "student_neck_stiffness",
        office_worker = "office_cervical_curve",
        public_institution = "public_lower_back_strain",
        platform_worker = "platform_knee_ankle_strain",
        family_caregiver = "caregiver_lumbosacral_strain",
        freelancer = "freelancer_circadian_drift",
    }
    for occupation, conditionId in pairs(expectedConditions) do
        local conditionState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
            identityId = occupation,
            bodyProfile = { health = 60, energy = 60, stress = 50 },
        })
        assert(conditionState.occupationalCondition.id == conditionId)
        assert(conditionState.occupationalCondition.level == 1)
        assert(#conditionState.occupationRemarks == 2)
        assert(next(conditionState.activeAnomalies) == nil,
            "occupational conditions must not be stored as active anomalies")
    end
    local occupationalProfile = RegistrationData.BuildProfile("platform_worker", "delivery_rider", 1, "female")
    assert(#occupationalProfile.bodyTags == 3)
    assert(occupationalProfile.bodyTags[1]:find("职业基础病：膝踝慢性劳损", 1, true))
    assert(occupationalProfile.bodyTags[2] == "工作即有氧")
    assert(occupationalProfile.bodyTags[3] == "下肢持续在线")
    local migratedConditionState = NewState()
    migratedConditionState.identity = { category = "office_worker" }
    UnifiedState.Ensure(migratedConditionState)
    assert(migratedConditionState.occupationalCondition.id == "office_cervical_curve")
    assert(#migratedConditionState.occupationRemarks == 2)
    OccupationalConditionSystem.ChangeOccupation(migratedConditionState, "freelancer")
    assert(migratedConditionState.occupationalCondition.id == "freelancer_circadian_drift")
    assert(#migratedConditionState.occupationalConditions == 2,
        "changing occupation must retain the previous occupational condition")
    assert(migratedConditionState.occupationRemarks[1] == "工位随机生成")
    local migratedNpcState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    migratedNpcState.unifiedStateVersion = 1
    migratedNpcState.npcStateMigrationVersion = nil
    migratedNpcState.npcStates = nil
    migratedNpcState.npcRelations = {
        lin_wen = {
            trust = 62, stage = "TRUSTED",
            sharedExperiences = { ["没有传播她过去的成绩"] = true },
            currentState = "旧存档状态仍在。", monthsSinceLastSeen = 2,
            relationshipResult = nil, revealedRecord = true,
        },
    }
    UnifiedState.Ensure(migratedNpcState)
    assert(migratedNpcState.npcStates == migratedNpcState.npcRelations)
    assert(migratedNpcState.npcStates.lin_wen == nil,
        "obsolete pre-framework Lin Wen data must be reset before the new story is introduced")
    local progressionLedger = { year = 1, month = 1, facts = {}, statChanges = {} }
    local progressionState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "office_worker",
    })
    for index = 1, 4 do
        OccupationalConditionSystem.AddRelief(progressionState, progressionLedger, 1, "test_relief_" .. index)
    end
    assert(progressionState.occupationalCondition.level == 0)
    assert(progressionState.occupationalCondition.status == "relieved")
    assert(OccupationalConditionSystem.Label(progressionState.occupationalCondition):find("已缓解", 1, true))
    for index = 1, 3 do
        OccupationalConditionSystem.AddAggravation(progressionState, progressionLedger, 1, "test_aggravation_" .. index)
    end
    assert(progressionState.occupationalCondition.level == 1)
    assert(progressionState.occupationalCondition.status == "active")
    progressionState.occupationalCondition.level = 2
    assert(MonthEngine.BodyEventChance(progressionState) == 20,
        "a recurring occupational condition must add ten percent body-event chance")
    assert(CareerEventEngine.Select(progressionState, 45, 1).polarity == "负面",
        "a recurring occupational condition must raise related negative career-event chance")
    local tagState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "platform_worker",
    })
    local tagLedger = { year = 1, month = 1, facts = {}, statChanges = {} }
    OccupationalConditionSystem.ApplyTags(tagState, tagLedger, "test_tags", {
        "LOW_IMPACT_CARDIO", "KNEE_STABILITY", "GLUTE_STRENGTH",
    }, "helpful")
    assert(tagState.occupationalCondition.reliefProgress == 1,
        "one activity must count at most one occupational-condition relief point")
    UnifiedState.ApplyAbnormalPart(tagState, tagLedger, "test_related_anomaly", {
        partId = "knee", label = "膝部", level = 1, duration = 1,
    })
    assert(tagState.occupationalCondition.aggravationProgress == 1)
    assert(tagState.activeAnomalies.knee ~= nil)
    local levelThreeState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "office_worker",
    })
    levelThreeState.occupationalCondition.level = 3
    local levelThreeLedger = {
        year = 1, month = 1, facts = {}, statChanges = {},
        training = { actualVisits = 4 }, careerEventPolarity = "正面",
    }
    OccupationalConditionSystem.SettleMonth(levelThreeState, levelThreeLedger)
    assert(levelThreeLedger.occupationalTrainingEfficiencyMultiplier == 0.9)
    local roleCount = 0
    for _, identity in ipairs(RegistrationData.Identities) do
        roleCount = roleCount + math.max(1, #(identity.specializations or {}))
    end
    assert(roleCount == 11,
        "registration must expose four student stages plus the seven non-student role variants")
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
    local caregiverStressState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "family_caregiver",
    })
    local freelancerStressState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "freelancer",
    })
    local caregiverStressMin, caregiverStressMax = MonthEngine.MonthlyWorkStressRange(caregiverStressState)
    local freelancerStressMin, freelancerStressMax = MonthEngine.MonthlyWorkStressRange(freelancerStressState)
    local caregiverEnergyMin, caregiverEnergyMax = MonthEngine.MonthlyLifeEnergyCostRange(caregiverStressState)
    local freelancerEnergyMin, freelancerEnergyMax = MonthEngine.MonthlyLifeEnergyCostRange(freelancerStressState)
    assert(caregiverStressMin == 5 and caregiverStressMax == 9)
    assert(freelancerStressMin == 1 and freelancerStressMax == 6)
    assert(caregiverEnergyMin == 9 and caregiverEnergyMax == 13)
    assert(freelancerEnergyMin == 6 and freelancerEnergyMax == 11)
    assert(graduateProfile.entryReason:find("年卡", 1, true), "entry reason must end at a gym membership")
    assert(graduateProfile.entryReason:find("实验", 1, true),
        "graduate registration copy must reflect the selected specialization")
    assert(highSchoolProfile.entryReason:find("体育课", 1, true),
        "high-school registration copy must reflect the selected specialization")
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
    local normalizedHighSchool = LifeBackgroundData.Normalize({
        relationship = "married", residence = "with_partner", care = "children", pet = "none",
    }, "student", "high_school_student")
    assert(normalizedHighSchool.relationship == "single")
    assert(normalizedHighSchool.residence == "with_parents")
    assert(normalizedHighSchool.care == "none")
    assert(#LifeBackgroundData.RelationshipOptions("high_school_student") == 2)
    assert(#LifeBackgroundData.ResidenceOptions("dating", "high_school_student") == 3)
    assert(#LifeBackgroundData.CareOptions("student", "high_school_student") == 2)
    for _ = 1, 30 do
        local randomHighSchool = LifeBackgroundData.Random("student", "high_school_student")
        assert(randomHighSchool.relationship ~= "married" and randomHighSchool.relationship ~= "divorced")
        assert(randomHighSchool.residence ~= "with_partner")
        assert(randomHighSchool.care ~= "children")
    end
    local highSchoolProfileWithInvalidBackground = RegistrationData.BuildProfile(
        "student", "high_school_student", 1, "female", {
            relationship = "divorced", residence = "with_partner", care = "children", pet = "none",
        }
    )
    assert(not highSchoolProfileWithInvalidBackground.entryReason:find("生活背景登记", 1, true))
    local highSchoolState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "student", specializationId = "high_school_student",
        lifeBackground = {
            relationship = "married", residence = "with_partner", care = "children", pet = "none",
        },
    })
    assert(highSchoolState.lifeBackground.relationship == "single")
    assert(highSchoolState.lifeBackground.residence == "with_parents")
    assert(highSchoolState.lifeBackground.care == "none")
    local contextualProfile = RegistrationData.BuildProfile(
        "student", "graduate_student", 1, "female", lifeBackground
    )
    assert(not contextualProfile.entryReason:find("当前身份细分登记", 1, true))
    assert(not contextualProfile.entryReason:find("生活背景登记", 1, true))
    local registeredState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        lifeBackground = lifeBackground,
    })
    assert(#registeredState.lifeTags == 4)
    assert(ConditionEvaluator.Check({ type = "LIFE_TAG", value = "pet:has_pet" }, registeredState, nil))
    assert(#CareerEventData.AllEvents == 114, "complete career event data must contain 114 unique events")
    local roleCases = {
        { "student", "high_school_student", "STU-H-" },
        { "student", "graduate_student", "STU-G-" },
        { "office_worker", "technical_role", "OFF-T-" },
        { "office_worker", "administrative_role", "OFF-A-" },
        { "public_institution", "medical_care", "PUB-M-" },
        { "public_institution", "education_role", "PUB-E-" },
        { "platform_worker", "delivery_rider", "PLT-R-" },
        { "family_caregiver", nil, "CAR-K-" },
        { "freelancer", nil, "FRE-" },
    }
    for _, role in ipairs(roleCases) do
        local roleState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
            identityId = role[1], specializationId = role[2],
        })
        local pool = CareerEventData.PoolFor(roleState)
        local positives, negatives, hasSpecific = 0, 0, false
        for _, event in ipairs(pool) do
            if event.polarity == "正面" then positives = positives + 1 else negatives = negatives + 1 end
            if event.id:sub(1, #role[3]) == role[3] then hasSpecific = true end
        end
        assert(#pool == 16 and positives == 8 and negatives == 8,
            "every actual role must receive a balanced sixteen-event career pool")
        assert(hasSpecific, "career pool must include the selected specialization: " .. role[3])
        assert(CareerEventEngine.Select(roleState, 1, 1).polarity == "正面")
        assert(CareerEventEngine.Select(roleState, 100, 1).polarity == "负面")
    end
    assert(#NpcEventData.Events >= 20, "Levi must have a complete staged NPC event line")
    assert(NpcData.Get("levi") and NpcData.Get("levi").name == "莱维")
    assert(NpcData.Get("jiahao_laiwei") == nil, "the obsolete public Jiahao-Levi identity must be removed")
    assert(NpcData.Get("levi").description:find("嘉豪", 1, true) == nil,
        "Levi's public profile must not reveal his real name")
    assert(NpcData.Get("levi").description:find("实际推七十", 1, true)
        and NpcData.Get("levi").personalityTags[1] == "纸包鸡",
        "Levi's public profile must establish his inflated bench-press persona")
    assert(NpcData.Get("tang_bo").gender == "female",
        "Tang Bo must be configured as a woman")
    local highSchoolRomanceState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "student", specializationId = "high_school_student" }
    )
    assert(StudentCareerSystem.IsHighSchoolStudent(highSchoolRomanceState),
        "high-school students must be detected for NPC romance route blocking")
    highSchoolRomanceState.time.absoluteMonth = 13
    assert(StudentCareerSystem.IsHighSchoolStudent(highSchoolRomanceState),
        "romance route blocking must remain while the player is still in high school")
    local undergraduateRomanceState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "student", specializationId = "undergraduate_student" }
    )
    assert(not StudentCareerSystem.IsHighSchoolStudent(undergraduateRomanceState),
        "non-high-school students must not be blocked by a hidden age rule")
    local leviEvents = {}
    for _, event in ipairs(NpcEventData.Events) do leviEvents[event.id] = event end
    assert(leviEvents.levi_intro.body:find("刚才九十", 1, true)
        and leviEvents.levi_vest.body:find("七十还需要保护", 1, true)
        and leviEvents.levi_evidence.body:find("腿日", 1, true),
        "Levi's first three events must expose inflated weights and his missing leg day")
    assert(leviEvents.levi_gym_situation.body:find("唐薄", 1, true)
        and leviEvents.levi_gym_situation.body:find('url="npc:tang_bo"', 1, true)
        and leviEvents.levi_gym_situation.awarenessReveals.tang_bo == "HEARD_ABOUT"
        and leviEvents.levi_gym_situation.revealedFlags.tang_bo_name_heard == true
        and leviEvents.tang_bo_intro.conditions.requiredEvents[1] == "levi_questioned"
        and leviEvents.tang_bo_intro.npcIds[2] == "tang_bo",
        "Tang Bo must be heard about late in stage one and introduced at stage two")
    local tangEventCount = 0
    for eventId in pairs(leviEvents) do
        if eventId:match("^tang_") then tangEventCount = tangEventCount + 1 end
    end
    assert(tangEventCount >= 24,
        "Tang Bo must have a complete staged event, branch, ending, and crossover line")
    local medicineBallEvent = leviEvents.tang_lusi_medicine_ball
    assert(medicineBallEvent and medicineBallEvent.type == "CROSS"
        and medicineBallEvent.npcIds[1] == "tang_bo"
        and medicineBallEvent.npcIds[2] == "lu_si"
        and medicineBallEvent.awarenessReveals.lu_si == "SEEN"
        and #medicineBallEvent.choices == 4,
        "the medicine-ball event must introduce Lu Si through Tang Bo's crossover line")
    assert(NpcData.Get("lu_si") and NpcData.Get("lu_si").gender == "female",
        "Lu Si must have a reusable NPC profile after her crossover introduction")
    local luSiEventCount = 0
    for eventId in pairs(leviEvents) do
        if eventId:match("^lusi_") then luSiEventCount = luSiEventCount + 1 end
    end
    assert(luSiEventCount >= 25,
        "Lu Si must have a complete staged, route, and ending event line")
    assert(NpcData.Get("hao_tiantian") and NpcData.Get("hao_tiantian").gender == "male"
        and NpcData.Get("hao_tiantian").personalityTags[1] == "露斯的弟弟"
        and NpcData.Get("hao_tiantian").personalityTags[2] == "仙女摄影师",
        "Hao Tiantian must expose his sibling and photographer identity in the reusable profile")
    local haoEventCount = 0
    for eventId in pairs(leviEvents) do
        if eventId:match("^hao_") then haoEventCount = haoEventCount + 1 end
    end
    assert(haoEventCount >= 33,
        "Hao Tiantian must include his friendship route, study-abroad arc, and remote videos")
    local haoIntroDefinition = leviEvents.hao_intro
    assert(haoIntroDefinition and haoIntroDefinition.type == "INTRO"
        and haoIntroDefinition.linkedIntroduction == true
        and haoIntroDefinition.locationIds[1] == "tennis_court"
        and haoIntroDefinition.npcIds[1] == "lu_si"
        and haoIntroDefinition.npcIds[2] == "hao_tiantian"
        and haoIntroDefinition.conditions.requiredEvents[1] == "lusi_unlock_tennis",
        "Hao Tiantian must be introduced by Lu Si at the unlocked tennis court")
    local haoPhotoEvent = leviEvents.hao_first_photo
    local foundFairyFlag = false
    for _, choice in ipairs(haoPhotoEvent and haoPhotoEvent.choices or {}) do
        for _, effect in ipairs(choice.effects or {}) do
            if effect.type == "ADD_NPC_FLAG" and effect.npcId == "hao_tiantian"
                and effect.key == "calls_player_fairy" then
                foundFairyFlag = true
            end
        end
    end
    assert(foundFairyFlag, "Hao Tiantian must start calling the player fairy after the first photo")
    local haoGymEvent = leviEvents.hao_tennis_not_for_all
    local foundHaoGymTransition = false
    for _, effect in ipairs(haoGymEvent.choices[1].effects or {}) do
        if effect.type == "SET_NPC_LOCATIONS" and effect.npcId == "hao_tiantian"
            and effect.value[1] == "gym" and effect.value[3] == "tennis_court" then
            foundHaoGymTransition = true
        end
    end
    assert(foundHaoGymTransition,
        "Hao Tiantian's tennis arc must add him to the gym encounter pool")
    local haoFriendRoute = leviEvents.hao_best_friend_route
    local haoFriendResult = false
    for _, choice in ipairs(haoFriendRoute and haoFriendRoute.choices or {}) do
        for _, effect in ipairs(choice.effects or {}) do
            if effect.type == "SET_RELATIONSHIP_RESULT" and effect.npcId == "hao_tiantian"
                and effect.value == "BEST_FRIEND" then
                haoFriendResult = true
            end
        end
    end
    assert(haoFriendRoute and haoFriendRoute.relationshipNode == true
        and haoFriendRoute.choices[1].relationshipRoute == "friend"
        and haoFriendResult
        and haoFriendRoute.ignoreLocationAvailability == true
        and not haoFriendRoute.conditions.excludedFlags
        and leviEvents.hao_friend_epic_photo.conditions.requiredRelationshipResult == "BEST_FRIEND"
        and leviEvents.hao_friend_afraid_abroad.conditions.requiredRelationshipResult == "BEST_FRIEND",
        "Hao Tiantian must unlock best friendship before his follow-ups, including old abroad saves")
    local haoLegacyAbroadState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local haoLegacyAbroadRelation = NpcRelationshipService.CompleteIntroduction(
        haoLegacyAbroadState, "hao_tiantian"
    )
    haoLegacyAbroadRelation.trust = 70
    haoLegacyAbroadRelation.temporarilyUnavailable = true
    haoLegacyAbroadRelation.currentLocationIds = {}
    haoLegacyAbroadRelation.completedEvents.hao_photograph_me = true
    haoLegacyAbroadRelation.completedEvents.hao_departure = true
    haoLegacyAbroadRelation.revealedFlags.studying_abroad = true
    NpcEventService.QueueDueEvents(haoLegacyAbroadState)
    assert(NpcEventService.SelectStoryEvent(haoLegacyAbroadState).id == "hao_best_friend_route",
        "an existing abroad save must still receive Hao Tiantian's best-friend confirmation")
    local haoDeparture = leviEvents.hao_departure
    assert(haoDeparture and haoDeparture.conditions.minMonthsSinceIntroduction == 24
        and haoDeparture.priority >= 170
        and haoDeparture.conditions.requiredEvents[1] == "hao_last_epic_leg_day",
        "Hao Tiantian must leave for study abroad after two years with fixed high priority")
    local departureMarksUnavailable = false
    for _, effect in ipairs(haoDeparture.choices[1].effects or {}) do
        if effect.type == "SET_NPC_AVAILABILITY" and effect.npcId == "hao_tiantian"
            and effect.temporarilyUnavailable == true then
            departureMarksUnavailable = true
        end
    end
    assert(departureMarksUnavailable
        and leviEvents.hao_jing_tai_reveal.ignoreLocationAvailability
        and leviEvents.hao_jing_tai_reveal.conditions.requiredEvents[1] == "hao_departure"
        and leviEvents.hao_video_foreign_gym.ignoreLocationAvailability,
        "study abroad must remove Hao Tiantian from physical encounters but preserve remote events")
    local haoIntroState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    haoIntroState.time.absoluteMonth = 12
    haoIntroState.time.month = 12
    local haoLuSiState = NpcRelationshipService.CompleteIntroduction(haoIntroState, "lu_si")
    NpcRelationshipService.MarkEventCompleted(haoIntroState, "lu_si", "lusi_unlock_tennis", 5)
    haoLuSiState.currentLocationIds = { "gym", "commercial_gym", "tennis_court" }
    TrainingLocationService.Unlock(haoIntroState, "tennis_court", "test:hao_intro")
    local locationHaoIntro = TrainingLocationEventService.GetTrainingLocationEvent(
        "tennis_court", haoIntroState
    )
    assert(locationHaoIntro and locationHaoIntro.id == "hao_intro"
        and locationHaoIntro.eventType == "FIRST_MEET",
        "a venue-specific first meeting must take priority when entering its location")
    local selectedHaoIntro = NpcEventService.SelectIntroEvent(
        haoIntroState, "hao_tiantian", "tennis_court"
    )
    assert(selectedHaoIntro and selectedHaoIntro.id == "hao_intro",
        "the tennis court must expose Hao Tiantian's linked introduction after Lu Si unlocks it")
    EffectExecutor.ApplyAll(
        selectedHaoIntro.choices[1].effects, haoIntroState, NewLedger(), "test:hao_intro"
    )
    NpcEventService.ResolveEvent(haoIntroState, selectedHaoIntro, selectedHaoIntro.choices[1])
    local introducedHaoState = NpcRelationshipService.GetState(haoIntroState, "hao_tiantian")
    assert(introducedHaoState.introCompleted and introducedHaoState.introducedMonth == 12,
        "linked introductions must timestamp the newly introduced participant")
    assert(NpcData.Get("kun_kun") and NpcData.Get("kun_kun").gender == "male"
        and NpcData.Get("kun_kun").profileFields.age == nil
        and NpcData.Get("kun_kun").personalityTags[1] == "冷面小帅",
        "Kun Kun must expose his creator identity and persona without a fixed age")
    local kunEventCount = 0
    for eventId in pairs(leviEvents) do
        if eventId:match("^kunkun_") then kunEventCount = kunEventCount + 1 end
    end
    assert(kunEventCount >= 23,
        "Kun Kun must include route follow-ups and the optional public-reaction branch")
    local kunIntroDefinition = leviEvents.kunkun_intro
    assert(kunIntroDefinition and kunIntroDefinition.type == "INTRO"
        and kunIntroDefinition.linkedIntroduction ~= true
        and kunIntroDefinition.bypassMidStageGate == true
        and #kunIntroDefinition.npcIds == 1
        and kunIntroDefinition.npcIds[1] == "kun_kun"
        and kunIntroDefinition.conditions.requiredIntroducedNpcIds[1] == "levi"
        and kunIntroDefinition.conditions.requiredUnintroducedNpcIds[1] == "kun_kun",
        "Kun Kun's introduction must require Levi but remain in the ordinary random newcomer pool")
    local kunWithoutLeviState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    assert(NpcEventService.SelectIntroEvent(kunWithoutLeviState, "kun_kun", "gym") == nil,
        "Kun Kun must never be introduced before Levi is known")
    local kunScheduleState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    kunScheduleState.time.absoluteMonth = 1
    kunScheduleState.time.month = 1
    local kunFirstEvent = NpcEventService.SelectMonthlyEvent(kunScheduleState, "gym")
    assert(kunFirstEvent and kunFirstEvent.id == "levi_intro",
        "Levi must still be introduced before Kun Kun becomes eligible")
    EffectExecutor.ApplyAll(
        kunFirstEvent.choices[1].effects, kunScheduleState, NewLedger(), "test:kun_levi_intro"
    )
    NpcEventService.ResolveEvent(kunScheduleState, kunFirstEvent, kunFirstEvent.choices[1])
    kunScheduleState.npcIntroductionSchedule.cooldownMonths = 0
    kunScheduleState.npcIntroductionSchedule.chancePercent = 0
    kunScheduleState.npcIntroductionSchedule.pityMonths = 2
    kunScheduleState.time.absoluteMonth = 2
    kunScheduleState.time.month = 2
    local kunFirstRoll = NpcEventService.SelectMonthlyEvent(kunScheduleState, "gym")
    assert(kunFirstRoll and kunFirstRoll.id ~= "kunkun_intro",
        "knowing Levi must make Kun Kun eligible without making the introduction immediate")
    kunScheduleState.time.absoluteMonth = 3
    kunScheduleState.time.month = 3
    local kunPityIntro = NpcEventService.SelectMonthlyEvent(kunScheduleState, "gym")
    assert(kunPityIntro and kunPityIntro.id == "kunkun_intro",
        "Kun Kun's introduction must respect the existing random newcomer pity scheduler")
    local kunAruoIntro = leviEvents.kunkun_aruo_intro
    assert(kunAruoIntro and kunAruoIntro.type == "CROSS"
        and kunAruoIntro.npcIds[2] == "a_ruo"
        and kunAruoIntro.awarenessReveals.a_ruo == "SEEN"
        and kunAruoIntro.ignoreLocationAvailability == true,
        "Kun Kun's middle arc must introduce A Ruo through the major-event scheduler")
    local aRuo = NpcData.Get("a_ruo")
    assert(aRuo and aRuo.gender == "male" and aRuo.romanceAvailable == false
        and aRuo.friendshipAvailable == true,
        "A Ruo must be a male friendship-only NPC")
    local aRuoEventCount = 0
    for eventId in pairs(leviEvents) do
        if eventId:match("^aruo_") then aRuoEventCount = aRuoEventCount + 1 end
    end
    assert(aRuoEventCount >= 23,
        "A Ruo must include his complete staged story and post-friendship events")
    assert(leviEvents.aruo_head_arrived.conditions.requiredEvents[1] == "kunkun_aruo_intro",
        "A Ruo's independent story must begin only after Kun Kun introduces him")
    local unlockEffectFound, bestFriendEffectFound = false, false
    for _, effect in ipairs(leviEvents.aruo_pure_vending.choices[1].effects or {}) do
        if effect.type == "UNLOCK_ARUO_VENDING" then unlockEffectFound = true end
        if effect.type == "SET_RELATIONSHIP_RESULT" and effect.npcId == "a_ruo"
            and effect.value == "BEST_FRIEND" then
            bestFriendEffectFound = true
        end
    end
    assert(unlockEffectFound and bestFriendEffectFound,
        "A Ruo's final relationship event must unlock both friendship and the hidden vending item")

    local aRuoIntroState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    aRuoIntroState.time = { absoluteMonth = 20, year = 2, month = 8 }
    NpcRelationshipService.CompleteIntroduction(aRuoIntroState, "kun_kun")
    EffectExecutor.ApplyAll(
        kunAruoIntro.choices[1].effects, aRuoIntroState, NewLedger(), "test:kunkun_aruo_intro"
    )
    NpcEventService.ResolveEvent(
        aRuoIntroState, kunAruoIntro, kunAruoIntro.choices[1]
    )
    local introducedAruo = NpcRelationshipService.GetState(aRuoIntroState, "a_ruo")
    assert(introducedAruo and introducedAruo.introCompleted
        and introducedAruo.completedEvents.kunkun_aruo_intro,
        "resolving Kun Kun's crossover must formally introduce A Ruo")

    local aRuoEconomyState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    aRuoEconomyState.time = { absoluteMonth = 20, year = 2, month = 8 }
    aRuoEconomyState.economy.balance = 1000
    local function HasAruoVendingItem(state)
        for _, item in ipairs(EconomySystem.VendingItemsForState(state, state.currentLedger)) do
            if item.id == "high_purity_mystery_drug" then return true end
        end
        return false
    end
    local function ForceVendingItem(state, ledger, itemId)
        EconomySystem.EnsureMonth(state, ledger)
        local snapshot = state.shopMonthlyState
        local found = false
        for _, stockedId in ipairs(snapshot.vendingItemIds) do
            if stockedId == itemId then found = true end
        end
        if not found then table.insert(snapshot.vendingItemIds, itemId) end
        ledger.economy.vendingStock = snapshot.vendingItemIds
    end
    assert(not HasAruoVendingItem(aRuoEconomyState),
        "A Ruo's hidden vending item must remain invisible before friendship unlock")
    NpcRelationshipService.CompleteIntroduction(aRuoEconomyState, "a_ruo")
    NpcRelationshipService.MarkEventCompleted(
        aRuoEconomyState, "a_ruo", "aruo_pure_vending"
    )
    EffectExecutor.Apply(
        { type = "UNLOCK_ARUO_VENDING" }, aRuoEconomyState, NewLedger(), "test:aruo_unlock"
    )
    assert(TutorialUnlockService.ClaimAruoDrugGuide(aRuoEconomyState)
            == "high_purity_mystery_drug"
        and aRuoEconomyState.uiState.tutorialFlags.aruoDrugUnlockGuideShown == true
        and TutorialUnlockService.ClaimAruoDrugGuide(aRuoEconomyState) == nil,
        "A Ruo's hidden drug unlock must claim exactly one result tutorial")
    assert(EconomySystem.ItemUnlocked(
        aRuoEconomyState, EconomyData.VendingById.high_purity_mystery_drug
    ) and not HasAruoVendingItem(aRuoEconomyState),
        "unlocking an NPC item must not reroll the already-saved current-month snapshot")
    local legacyAruoGuideState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    legacyAruoGuideState.enhancementSystem = { hiddenVendingUnlocked = true }
    legacyAruoGuideState.uiState.tutorialFlags.aruoDrugUnlockGuideShown = nil
    assert(TutorialUnlockService.ClaimAruoDrugGuide(legacyAruoGuideState)
            == "high_purity_mystery_drug"
        and TutorialUnlockService.ClaimAruoDrugGuide(legacyAruoGuideState) == nil,
        "legacy saves with the drug unlocked must receive the missing tutorial once")
    legacyAruoGuideState.currentPage = "PROFILE"
    assert(TutorialUnlockService.PrepareAruoDrugGuideStep(
            legacyAruoGuideState, { kind = "ARUO_DRUG", step = 1 }
        ) and legacyAruoGuideState.currentPage == "MONTH",
        "the first mystery-drug guide step must open the current-month page")
    legacyAruoGuideState.uiState.locationPage.specialLocationsExpanded = true
    assert(TutorialUnlockService.PrepareAruoDrugGuideStep(
            legacyAruoGuideState, { kind = "ARUO_DRUG", step = 3 }
        ) and legacyAruoGuideState.currentPage == "LOCATIONS"
        and legacyAruoGuideState.uiState.locationPage.specialLocationsExpanded == false,
        "spending-entry guide steps must collapse special locations before measuring")
    legacyAruoGuideState.uiState.locationPage.specialLocationsExpanded = true
    assert(TutorialUnlockService.PrepareAruoDrugGuideStep(
            legacyAruoGuideState, { kind = "ARUO_DRUG", step = 4 }
        ) and legacyAruoGuideState.uiState.locationPage.specialLocationsExpanded == false,
        "both spending-entry guide steps must keep special locations collapsed")
    assert(TutorialUnlockService.PrepareAruoDrugGuideStep(
            legacyAruoGuideState, { kind = "ARUO_DRUG", step = 5 }
        ) and legacyAruoGuideState.currentPage == "PROFILE"
        and legacyAruoGuideState.profileTabId == "RECORDS",
        "the final mystery-drug guide step must open profile records")
    aRuoEconomyState.time = { absoluteMonth = 21, year = 2, month = 9 }
    local firstDrugLedger = { year = 2, month = 8, facts = {}, statChanges = {}, stateHistory = {} }
    firstDrugLedger.month = 9
    ForceVendingItem(aRuoEconomyState, firstDrugLedger, "high_purity_mystery_drug")
    local firstDrugPurchase = EconomySystem.PurchaseVending(
        aRuoEconomyState, firstDrugLedger, "high_purity_mystery_drug"
    )
    assert(firstDrugPurchase.ok and aRuoEconomyState.enhancementSystem.mysteryDrugUses == 1
        and ActiveBuffSystem.GetById(aRuoEconomyState, "drug_aru_high_purity").remainingMonths == 3
        and firstDrugLedger.trainingGrowthModifier == 1.8
        and firstDrugLedger.trainingEnergyCostMultiplier == 0.55
        and firstDrugLedger.preventDietFatGain == true,
        "the first hidden purchase must apply its three-month enhancement immediately")
    aRuoEconomyState.time = { absoluteMonth = 22, year = 2, month = 10 }
    local overlapDrugLedger = { year = 2, month = 9, facts = {}, statChanges = {}, stateHistory = {} }
    overlapDrugLedger.month = 10
    ForceVendingItem(aRuoEconomyState, overlapDrugLedger, "high_purity_mystery_drug")
    assert(not EconomySystem.PurchaseVending(
        aRuoEconomyState, overlapDrugLedger, "high_purity_mystery_drug"
    ).ok, "an active drug buff must block another purchase before money or health changes")
    ActiveBuffSystem.AdvanceMonth(aRuoEconomyState, firstDrugLedger)
    ActiveBuffSystem.AdvanceMonth(aRuoEconomyState, overlapDrugLedger)
    local finalAruoBuffLedger = {
        year = 2, month = 10, facts = {}, statChanges = {}, stateHistory = {},
    }
    ActiveBuffSystem.AdvanceMonth(aRuoEconomyState, finalAruoBuffLedger)
    assert(not ActiveBuffSystem.HasCategory(aRuoEconomyState, "drug"),
        "A Ruo's drug buff must expire after exactly three settled months")
    aRuoEconomyState.time = { absoluteMonth = 24, year = 2, month = 12 }
    local secondDrugLedger = { year = 2, month = 11, facts = {}, statChanges = {}, stateHistory = {} }
    secondDrugLedger.month = 12
    ForceVendingItem(aRuoEconomyState, secondDrugLedger, "high_purity_mystery_drug")
    local secondDrugPurchase = EconomySystem.PurchaseVending(
        aRuoEconomyState, secondDrugLedger, "high_purity_mystery_drug"
    )
    assert(secondDrugPurchase.ok and aRuoEconomyState.enhancementSystem.mysteryDrugUses == 2
        and aRuoEconomyState.enhancementSystem.bodyStartsAccounting == true,
        "the second purchase must start body accounting")
    aRuoEconomyState.time = { absoluteMonth = 25, year = 3, month = 1 }
    local thirdDrugLedger = { year = 3, month = 1, facts = {}, statChanges = {}, stateHistory = {} }
    ForceVendingItem(aRuoEconomyState, thirdDrugLedger, "high_purity_mystery_drug")
    assert(not EconomySystem.PurchaseVending(
        aRuoEconomyState, thirdDrugLedger, "high_purity_mystery_drug"
    ).ok, "the hidden drug must never be usable more than twice per run")
    local loosePowderState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    loosePowderState.economy.balance = 100
    NpcRelationshipService.CompleteIntroduction(loosePowderState, "a_ruo")
    local loosePowderLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
    }
    local looseBefore = {
        health = loosePowderState.liveState.health,
        energy = loosePowderState.liveState.energy,
        stress = loosePowderState.liveState.stress,
    }
    ForceVendingItem(loosePowderState, loosePowderLedger, "npc_aruo_loose_powder")
    local loosePowderResult = EconomySystem.PurchaseVending(
        loosePowderState, loosePowderLedger, "npc_aruo_loose_powder"
    )
    assert(loosePowderResult.ok
        and loosePowderState.liveState.health == looseBefore.health - 2
        and loosePowderState.liveState.energy == math.min(100, looseBefore.energy + 5)
        and loosePowderState.liveState.stress == math.max(0, looseBefore.stress - 3)
        and not ActiveBuffSystem.HasCategory(loosePowderState, "drug"),
        "A Ruo's loose powder must apply only its instant values and never create a drug buff")
    local bodyAccountingChanceState = NewState()
    bodyAccountingChanceState.enhancementSystem = { bodyStartsAccounting = true }
    assert(MonthEngine.BodyEventChance(bodyAccountingChanceState) == 20,
        "body accounting must permanently add ten points to body-event chance")
    local accountingHospitalState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    accountingHospitalState.enhancementSystem = { bodyStartsAccounting = true }
    accountingHospitalState.activeAnomalies = {
        waist = { part = "腰部", level = 2, remainingMonths = 2, diagnosed = true },
    }
    accountingHospitalState.currentLedger = {
        year = 1, month = 2, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    HealthLocationEngine.GenerateMonth(
        accountingHospitalState, accountingHospitalState.currentLedger
    )
    local accountingHospital = FindHealthLocation(accountingHospitalState, "HOSPITAL")
    local accountingTreatmentCost = nil
    for _, choice in ipairs(accountingHospital.event.choices or {}) do
        if choice.id == "treat_random_anomaly" then accountingTreatmentCost = choice.cost end
    end
    assert(accountingTreatmentCost == 300,
        "body accounting must raise injury treatment from 200 to 300")
    local accountingHealthyState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    accountingHealthyState.enhancementSystem = { bodyStartsAccounting = true }
    accountingHealthyState.currentLedger = {
        year = 1, month = 2, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    HealthLocationEngine.GenerateMonth(
        accountingHealthyState, accountingHealthyState.currentLedger
    )
    local accountingHealthyHospital = FindHealthLocation(accountingHealthyState, "HOSPITAL")
    assert(accountingHealthyHospital.event.choices[1].cost == 150,
        "body accounting must raise a healthy hospital visit from 100 to 150")
    local annualAccountingState = NewState()
    annualAccountingState.time = { absoluteMonth = 25, year = 3, month = 1 }
    annualAccountingState.enhancementSystem = { bodyStartsAccounting = true }
    local annualAccountingLedger = {
        year = 3, month = 1, facts = {}, statChanges = {}, stateHistory = {},
    }
    local healthBeforeAnnualCharge = annualAccountingState.liveState.health
    EconomySystem.EnsureMonth(annualAccountingState, annualAccountingLedger)
    EconomySystem.EnsureMonth(annualAccountingState, annualAccountingLedger)
    assert(annualAccountingState.liveState.health == healthBeforeAnnualCharge - 3,
        "body accounting must reduce health exactly once each January")
    local bodyAccountingReportState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    bodyAccountingReportState.enhancementSystem = { bodyStartsAccounting = true }
    local bodyAccountingReport = GameOverResult.Build(
        bodyAccountingReportState, NewLedger(), "energy_zero"
    )
    assert(bodyAccountingReport.specialRecords[1]
        == "曾两次要求身体替自己承担决定。"
        and bodyAccountingReport.finalResultDescription:find("特殊记录", 1, true),
        "body accounting must leave its promised special record in the final report")
    local biYi = NpcData.Get("bi_yi")
    assert(biYi and biYi.gender == "female"
        and biYi.identity == "互联网后端工程师"
        and biYi.romanceAvailable == true and biYi.friendshipAvailable == true
        and biYi.description:find("梨形身材", 1, true)
        and biYi.description:find("唐薄那种纤细的身形", 1, true),
        "Bi Yi must expose her backend-engineer identity and both relationship routes")
    local biYiEventCount = 0
    for eventId in pairs(leviEvents) do
        if eventId:match("^biyi_") then biYiEventCount = biYiEventCount + 1 end
    end
    assert(biYiEventCount >= 27,
        "Bi Yi must include both three-event relationship follow-up routes")
    local biYiIntro = leviEvents.biyi_intro
    assert(biYiIntro and biYiIntro.type == "INTRO"
        and biYiIntro.npcIds[1] == "bi_yi" and biYiIntro.npcIds[2] == "kun_kun"
        and biYiIntro.conditions.requiredIntroducedNpcIds[1] == "kun_kun"
        and biYiIntro.conditions.requiredUnintroducedNpcIds[1] == "bi_yi"
        and biYiIntro.body:find("但他们不是我", 1, true),
        "Bi Yi's introduction must enter the ordinary newcomer pool only after Kun Kun is known")
    local biYiWithoutKun = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    assert(NpcEventService.SelectIntroEvent(biYiWithoutKun, "bi_yi", "gym") == nil,
        "Bi Yi must not be introduced before Kun Kun")
    local biYiIntroState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    biYiIntroState.time = { absoluteMonth = 12, year = 1, month = 12 }
    NpcRelationshipService.CompleteIntroduction(biYiIntroState, "kun_kun")
    local selectedBiYiIntro = NpcEventService.SelectIntroEvent(
        biYiIntroState, "bi_yi", "gym"
    )
    assert(selectedBiYiIntro and selectedBiYiIntro.id == "biyi_intro")
    EffectExecutor.ApplyAll(
        selectedBiYiIntro.choices[1].effects, biYiIntroState, NewLedger(),
        "test:biyi_intro"
    )
    NpcEventService.ResolveEvent(
        biYiIntroState, selectedBiYiIntro, selectedBiYiIntro.choices[1]
    )
    assert(NpcRelationshipService.GetState(biYiIntroState, "bi_yi").introCompleted,
        "resolving the gene-bullying introduction must unlock Bi Yi")
    local biYiAngle = leviEvents.biyi_kun_angle
    assert(biYiAngle and biYiAngle.type == "CROSS"
        and biYiAngle.occupiesMajorSlot == false
        and biYiAngle.npcIds[1] == "bi_yi" and biYiAngle.npcIds[2] == "kun_kun"
        and biYiAngle.body:find("不用找角度", 1, true)
        and biYiAngle.body:find("动态神经表现", 1, true),
        "the requested Kun Kun and Bi Yi photo scene must be a lightweight crossover event")
    local angleWithoutBiYiState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    NpcRelationshipService.CompleteIntroduction(angleWithoutBiYiState, "kun_kun")
    local angleBeforeBoth = NpcEventService.SelectLocationEvent(
        angleWithoutBiYiState, "gym", { allowMajor = false }
    )
    assert(not angleBeforeBoth or angleBeforeBoth.id ~= "biyi_kun_angle",
        "the photo crossover must not trigger before both NPCs are known")
    local angleBothState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    angleBothState.time = { absoluteMonth = 3, year = 1, month = 3 }
    local angleBiState = NpcRelationshipService.CompleteIntroduction(angleBothState, "bi_yi")
    NpcRelationshipService.CompleteIntroduction(angleBothState, "kun_kun")
    angleBiState.introducedMonth = 1
    local selectedAngle = NpcEventService.SelectLocationEvent(
        angleBothState, "gym", { allowMajor = false }
    )
    assert(selectedAngle and selectedAngle.id == "biyi_kun_angle",
        "the photo crossover must enter the random gym pool after both NPCs unlock")
    local climbingUnlockFound, cyclingUnlockFound = false, false
    for _, effect in ipairs(leviEvents.biyi_unlock_climbing.choices[1].effects or {}) do
        if effect.type == "UNLOCK_TRAINING_LOCATION" and effect.value == "climbing_gym" then
            climbingUnlockFound = true
        end
    end
    for _, effect in ipairs(leviEvents.biyi_unlock_cycling.choices[1].effects or {}) do
        if effect.type == "UNLOCK_TRAINING_LOCATION" and effect.value == "cycling_route" then
            cyclingUnlockFound = true
        end
    end
    assert(climbingUnlockFound and cyclingUnlockFound,
        "Bi Yi's story must unlock both the climbing gym and cycling route")
    assert(leviEvents.biyi_unlock_climbing.locationIds[1] == "gym"
        and leviEvents.biyi_unlock_cycling.locationIds[1] == "gym"
        and leviEvents.biyi_unlock_cycling.trigger ~= "LOCATION_VISIT",
        "Bi Yi's location unlocks must be delivered by the monthly NPC scheduler")
    assert(leviEvents.biyi_casual_tutorial.body:find("需求评审", 1, true)
        and leviEvents.biyi_unlock_climbing.body:find("粗得暂时有一点用", 1, true)
        and leviEvents.biyi_losing_wanted_body.body:find("不能带我上墙了", 1, true)
        and leviEvents.biyi_unlock_cycling.body:find("粗。但是能骑", 1, true)
        and leviEvents.biyi_unmapped_road.body:find("也穿习惯了", 1, true),
        "Bi Yi's body-image thread must progress without replacing her existing story arc")
    assert(leviEvents.biyi_unmapped_road.conditions.requiredEvents[1] == "biyi_unlock_cycling"
        and leviEvents.biyi_life_no_deploy.occupiesMajorSlot == false,
        "optional cycling events must not block Bi Yi's main ending")
    local biYiRoute = leviEvents.biyi_relationship_route
    assert(biYiRoute and biYiRoute.relationshipNode == true
        and biYiRoute.choices[1].relationshipRoute == "friend"
        and biYiRoute.choices[2].relationshipRoute == "lover",
        "Bi Yi must expose shared friend and lover routing through the existing relationship UI")
    assert(leviEvents.biyi_friend_no_leg_comments.conditions.requiredRelationshipResult
            == "BEST_FRIEND"
        and leviEvents.biyi_friend_no_slimming.conditions.requiredEvents[1]
            == "biyi_friend_no_leg_comments"
        and leviEvents.biyi_friend_slight_disagreement.type == "CROSS"
        and #leviEvents.biyi_friend_slight_disagreement.npcIds == 3,
        "Bi Yi's best-friend route must include two cycling scenes and a registered drug crossover")
    local biYiQueuedKunRoutes = {}
    for _, effect in ipairs(leviEvents.biyi_friend_slight_disagreement.choices[1].effects or {}) do
        if effect.type == "QUEUE_NPC_EVENT" then biYiQueuedKunRoutes[effect.eventId] = true end
    end
    assert(biYiQueuedKunRoutes.kunkun_friend_ask_source
        and biYiQueuedKunRoutes.kunkun_lover_which_one,
        "Bi Yi's warning must advance Kun Kun's drug prelude on either relationship route")
    assert(leviEvents.biyi_lover_not_smaller.conditions.requiredRelationshipResult == "LOVER"
        and leviEvents.biyi_lover_no_scale.conditions.requiredEvents[1]
            == "biyi_lover_not_smaller"
        and leviEvents.biyi_lover_side_by_side.trigger ~= "LOCATION_VISIT",
        "Bi Yi's lover route must end monthly while preserving the cycling-specific effect")
    local parallelState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local parallelBiYi = NpcRelationshipService.CompleteIntroduction(parallelState, "bi_yi")
    parallelBiYi.revealedFlags.parallel_cycling = true
    local parallelEvent = TrainingLocationService.GetNormalEvent(parallelState, "cycling_route")
    local parallelStressDelta = nil
    for _, effect in ipairs(parallelEvent.choices[1].effects or {}) do
        if effect.type == "STATE_DELTA" and effect.target == "liveState.stress" then
            parallelStressDelta = effect.delta
        end
    end
    assert(parallelStressDelta == -7
        and parallelEvent.choices[1].direction:find("并排效果", 1, true),
        "the permanent parallel flag must improve cycling stress recovery by two points")
    local linWen = NpcData.Get("lin_wen")
    assert(linWen and linWen.gender == "female"
        and linWen.romanceAvailable == false and linWen.friendshipAvailable == true
        and linWen.profileFields.age == nil
        and linWen.profileFields.trainingIdentity.requiredEvent == "linwen_record_happened",
        "Lin Wen must be a late-game friendship-only NPC without a fixed age")
    local linWenEventCount = 0
    for eventId in pairs(leviEvents) do
        if eventId:match("^linwen_") then linWenEventCount = linWenEventCount + 1 end
    end
    assert(linWenEventCount >= 19,
        "Lin Wen must include her core arc, optional NPC insights, crisis scene, and late quotes")
    local earlyLinState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    earlyLinState.time = { absoluteMonth = 59, year = 5, month = 11 }
    NpcRelationshipService.CompleteIntroduction(earlyLinState, "levi")
    assert(NpcEventService.SelectIntroEvent(earlyLinState, "lin_wen", "gym") == nil,
        "Lin Wen must not enter the newcomer pool before the sixtieth survival month")
    earlyLinState.time = { absoluteMonth = 60, year = 5, month = 12 }
    local selectedLinIntro = NpcEventService.SelectIntroEvent(earlyLinState, "lin_wen", "gym")
    assert(selectedLinIntro and selectedLinIntro.id == "linwen_intro"
        and selectedLinIntro.npcIds[2] == "levi",
        "Lin Wen's late introduction must use the existing gym NPC scheduler after Levi is known")
    EffectExecutor.ApplyAll(
        selectedLinIntro.choices[1].effects, earlyLinState, NewLedger(), "test:linwen_intro"
    )
    NpcEventService.ResolveEvent(
        earlyLinState, selectedLinIntro, selectedLinIntro.choices[1]
    )
    assert(NpcRelationshipService.GetState(earlyLinState, "lin_wen").introCompleted,
        "resolving the late introduction must formally unlock Lin Wen")
    local linFinal = leviEvents.linwen_breakfast
    assert(linFinal and linFinal.type == "FINAL" and linFinal.relationshipNode == true
        and #linFinal.choices == 1 and linFinal.choices[1].relationshipRoute == "friend",
        "Lin Wen's relationship ending must only expose the best-friend route")
    local linFriendResult, linTrustTarget = false, nil
    for _, effect in ipairs(linFinal.choices[1].effects or {}) do
        if effect.type == "SET_RELATIONSHIP_RESULT" and effect.value == "BEST_FRIEND" then
            linFriendResult = true
        elseif effect.type == "SET_NPC_TRUST" then
            linTrustTarget = effect.value
        end
    end
    assert(linFriendResult and linTrustTarget and linTrustTarget >= 70,
        "Lin Wen's breakfast ending must reliably lock the relationship as best friends")
    assert(leviEvents.linwen_no_answer_health.conditions.healthAtMost == 45
        and leviEvents.linwen_no_answer_injury.conditions.anomalyLevelAtLeast == 3,
        "Lin Wen's no-answer scene must react to low health or a serious body anomaly")
    local hundredYearState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    hundredYearState.time.absoluteMonth = 1200
    local hundredYearLin = NpcRelationshipService.CompleteIntroduction(hundredYearState, "lin_wen")
    hundredYearLin.trust = 75
    hundredYearLin.interactionCount = 10
    hundredYearLin.relationshipResult = "BEST_FRIEND"
    local hundredYearReport = GameOverResult.Build(hundredYearState, NewLedger(), "serious_injury")
    assert(hundredYearReport.npcComments[1]
        and hundredYearReport.npcComments[1].npcId == "lin_wen"
        and hundredYearReport.npcComments[1].comment:find("熬成了回忆", 1, true),
        "a player who survives one hundred years must receive Lin Wen's dedicated ending comment")
    local kunRoute = leviEvents.kunkun_relationship_route
    assert(kunRoute and kunRoute.relationshipNode == true
        and kunRoute.choices[1].relationshipRoute == "friend"
        and kunRoute.choices[2].relationshipRoute == "lover",
        "Kun Kun must expose the friend and lover relationship routes to the shared UI")
    assert(leviEvents.kunkun_friend_old_photo_business.conditions.requiredRelationshipResult
            == "BEST_FRIEND"
        and leviEvents.kunkun_friend_no_light_weight.conditions.requiredEvents[1]
            == "kunkun_friend_old_photo_business"
        and leviEvents.kunkun_friend_ask_source.conditions.requiredEvents[1]
            == "kunkun_friend_no_light_weight",
        "Kun Kun's best-friend route must contain all three new follow-up scenes")
    assert(leviEvents.kunkun_lover_three_mm.conditions.requiredRelationshipResult == "LOVER"
        and leviEvents.kunkun_lover_not_post_you.conditions.requiredEvents[1]
            == "kunkun_lover_three_mm"
        and leviEvents.kunkun_lover_public_reaction.conditions.requiredFlags.public_relationship_draft
            == true
        and leviEvents.kunkun_lover_public_reaction.conditions.requiredEvents[1]
            == "kunkun_lover_not_post_you"
        and leviEvents.kunkun_lover_which_one.conditions.requiredEvents[1]
            == "kunkun_lover_not_post_you",
        "Kun Kun's lover route must contain all follow-ups and a real public-reaction branch")
    local kunPublicState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local kunPublicRelation = NpcRelationshipService.CompleteIntroduction(kunPublicState, "kun_kun")
    kunPublicRelation.relationshipResult = "LOVER"
    kunPublicRelation.relationshipStatus = "LOVER"
    kunPublicRelation.completedEvents.kunkun_lover_not_post_you = true
    kunPublicRelation.revealedFlags.public_relationship_draft = true
    NpcEventService.QueueDueEvents(kunPublicState)
    assert(NpcEventService.SelectStoryEvent(kunPublicState).id == "kunkun_lover_public_reaction",
        "requesting a public relationship must schedule the actual account-reaction event")
    assert(leviEvents.kunkun_together.conditions.requiredFlags.drug_route_ready == true,
        "the shared-drug ending must wait for the selected route's new prelude")
    local delayedSourceChoice = leviEvents.kunkun_friend_ask_source.choices[1]
    assert(delayedSourceChoice.deferEventCompletion == true,
        "calling A Ruo unreliable must delay rather than complete the drug prelude")
    local sharedEnhancementFound = false
    local sharedDrugBuffFound = false
    local sharedRouteStateFound = false
    local sharedHealthDelta, sharedEnergyDelta, sharedStressDelta = nil, nil, nil
    for _, effect in ipairs(leviEvents.kunkun_together.choices[1].effects or {}) do
        if effect.type == "ADD_NPC_FLAG" and effect.key == "shared_enhancement_route" then
            sharedEnhancementFound = true
        elseif effect.type == "ADD_ACTIVE_BUFF" and effect.value
            and effect.value.id == "drug_kunkun_shared" then
            sharedDrugBuffFound = effect.value.category == "drug"
                and effect.value.remainingMonths == 2
        elseif effect.type == "STATE_DELTA" and effect.target == "liveState.health" then
            sharedHealthDelta = effect.delta
        elseif effect.type == "STATE_DELTA" and effect.target == "liveState.energy" then
            sharedEnergyDelta = effect.delta
        elseif effect.type == "STATE_DELTA" and effect.target == "liveState.stress" then
            sharedStressDelta = effect.delta
        elseif effect.type == "SET_NPC_STATE_BY_RELATIONSHIP" and effect.values then
            sharedRouteStateFound = effect.values.BEST_FRIEND ~= nil
                and effect.values.LOVER ~= nil
        end
    end
    assert(sharedEnhancementFound and sharedDrugBuffFound and sharedRouteStateFound
        and sharedHealthDelta == -40 and sharedEnergyDelta == 30 and sharedStressDelta == -30,
        "Kun Kun's max-level drug choice must apply the requested stats and two-month drug buff")
    local sharedDrugChoice = leviEvents.kunkun_together.choices[1]
    assert(sharedDrugChoice.blockedByActiveBuffCategory == "drug"
        and sharedDrugChoice.resultTextByRelationshipResult.BEST_FRIEND
        and sharedDrugChoice.resultTextByRelationshipResult.LOVER,
        "Kun Kun's shared-drug choice must support mutual exclusion and both relationship texts")
    local blockedKunkunDrugState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    NpcRelationshipService.CompleteIntroduction(blockedKunkunDrugState, "kun_kun")
    local blockedKunkunLedger = NewLedger()
    ActiveBuffSystem.Add(blockedKunkunDrugState, blockedKunkunLedger, {
        id = "drug_aru_high_purity", name = "高纯度神秘药物",
        category = "drug", source = "aru vending machine", remainingMonths = 1,
    })
    local blockedKunkunLive = UnifiedState.Ensure(blockedKunkunDrugState)
    local blockedKunkunBefore = {
        health = blockedKunkunLive.health,
        energy = blockedKunkunLive.energy,
        stress = blockedKunkunLive.stress,
        trust = NpcRelationshipService.GetState(blockedKunkunDrugState, "kun_kun").trust,
    }
    assert(EffectExecutor.ApplyAll(
        sharedDrugChoice.effects, blockedKunkunDrugState, blockedKunkunLedger,
        "test:kunkun_drug_overlap"
    ) == false, "direct effect execution must also reject overlapping drug buffs")
    assert(blockedKunkunLive.health == blockedKunkunBefore.health
        and blockedKunkunLive.energy == blockedKunkunBefore.energy
        and blockedKunkunLive.stress == blockedKunkunBefore.stress
        and NpcRelationshipService.GetState(blockedKunkunDrugState, "kun_kun").trust
            == blockedKunkunBefore.trust,
        "a blocked drug choice must not change stats or relationship values")
    local friendDrugState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    NpcRelationshipService.CompleteIntroduction(friendDrugState, "kun_kun")
    NpcRelationshipService.ResolveRelationshipResult(friendDrugState, "kun_kun", "BEST_FRIEND")
    local friendDrugLedger = NewLedger()
    local friendDrugLive = UnifiedState.Ensure(friendDrugState)
    local friendBefore = {
        health = friendDrugLive.health, energy = friendDrugLive.energy, stress = friendDrugLive.stress,
    }
    assert(EffectExecutor.ApplyAll(
        sharedDrugChoice.effects, friendDrugState, friendDrugLedger, "test:kunkun_friend_drug"
    ) == true)
    local sharedBuff = ActiveBuffSystem.GetById(friendDrugState, "drug_kunkun_shared")
    assert(friendDrugLive.health == math.max(0, friendBefore.health - 40)
        and friendDrugLive.energy == math.min(100, friendBefore.energy + 30)
        and friendDrugLive.stress == math.max(0, friendBefore.stress - 30)
        and sharedBuff and sharedBuff.remainingMonths == 2
        and friendDrugLedger.trainingStrengthGrowthMultiplier == 1.5
        and friendDrugLedger.trainingMuscleGrowthMultiplier == 1.5
        and friendDrugLedger.trainingEnergyCostMultiplier == 0.7,
        "Kun Kun's friendship route must apply exact immediate values and active training modifiers")
    assert(NpcRelationshipService.GetState(friendDrugState, "kun_kun").currentState
        :find("共享训练计划", 1, true),
        "Kun Kun's best-friend route must use its dedicated shared-drug text")
    local sharedDrugReport = GameOverResult.Build(friendDrugState, NewLedger(), "energy_zero")
    assert(table.concat(sharedDrugReport.specialRecords, " "):find("药物只作用了两个月", 1, true),
        "Kun Kun's shared-drug route must leave its promised final settlement record")
    friendDrugState.economy.balance = 500
    EconomySystem.UnlockAruoVending(friendDrugState)
    NpcRelationshipService.MarkEventCompleted(
        friendDrugState, "a_ruo", "aruo_pure_vending"
    )
    local vendingOverlapLedger = {
        year = 1, month = 4, facts = {}, statChanges = {}, stateHistory = {},
    }
    friendDrugState.time = { absoluteMonth = 4, year = 1, month = 4 }
    ForceVendingItem(friendDrugState, vendingOverlapLedger, "high_purity_mystery_drug")
    local vendingOverlapBalance = EconomySystem.Balance(friendDrugState)
    local vendingOverlapHealth = friendDrugState.liveState.health
    local vendingOverlapResult = EconomySystem.PurchaseVending(
        friendDrugState, vendingOverlapLedger, "high_purity_mystery_drug"
    )
    assert(not vendingOverlapResult.ok
        and EconomySystem.Balance(friendDrugState) == vendingOverlapBalance
        and friendDrugState.liveState.health == vendingOverlapHealth,
        "Kun Kun's active drug buff must block A Ruo's vending drug before charging or damage")
    ActiveBuffSystem.AdvanceMonth(friendDrugState, {})
    assert(ActiveBuffSystem.GetById(friendDrugState, "drug_kunkun_shared").remainingMonths == 1)
    ActiveBuffSystem.AdvanceMonth(friendDrugState, {})
    assert(not ActiveBuffSystem.HasCategory(friendDrugState, "drug"),
        "Kun Kun's shared-drug buff must disappear after two settled months")

    local loverDrugState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    NpcRelationshipService.CompleteIntroduction(loverDrugState, "kun_kun")
    NpcRelationshipService.CompleteIntroduction(loverDrugState, "a_ruo")
    NpcRelationshipService.ResolveRelationshipResult(loverDrugState, "kun_kun", "LOVER")
    assert(EffectExecutor.ApplyAll(
        sharedDrugChoice.effects, loverDrugState, NewLedger(), "test:kunkun_lover_drug"
    ) == true)
    assert(NpcRelationshipService.GetState(loverDrugState, "kun_kun").currentState
        :find("你挺好看", 1, true),
        "Kun Kun's lover route must use its dedicated shared-drug text")

    (function()
    local zhou = NpcData.Get("zhou_kai_dan")
    assert(zhou and zhou.gender == "male"
        and zhou.identity == "健身房私人教练"
        and zhou.romanceAvailable == true and zhou.friendshipAvailable == true
        and zhou.homeLocations[1] == "gym"
        and zhou.personalityTags[1] == "私人教练",
        "Zhou Kaidan must be a fully configured gym coach with friend and lover routes")
    local zhouEventCount = 0
    for eventId in pairs(leviEvents) do
        if eventId:match("^zhou_") then zhouEventCount = zhouEventCount + 1 end
    end
    assert(zhouEventCount >= 24 and leviEvents.zhou_intro.openingCandidate == true,
        "Zhou Kaidan must include his expanded best-friend arc and participate in the opening draw")
    local zhouRoute = leviEvents.zhou_relationship_route
    assert(zhouRoute and zhouRoute.relationshipNode == true
        and zhouRoute.title == "《不是因为业绩》"
        and zhouRoute.choices[1].relationshipRoute == "lover"
        and zhouRoute.choices[1].requiresZhouRomanceEligibility == true
        and zhouRoute.choices[2].relationshipRoute == "friend",
        "Zhou Kaidan must gate the romance confession while preserving the best-friend route")
    local directFriendUnlock = false
    for _, effect in ipairs(zhouRoute.choices[2].effects or {}) do
        if effect.type == "SET_RELATIONSHIP_RESULT" then directFriendUnlock = true end
    end
    local permanentFriendUnlock = false
    for _, choice in ipairs(leviEvents.zhou_friend_permanent_no_convert.choices or {}) do
        for _, effect in ipairs(choice.effects or {}) do
            if effect.type == "SET_RELATIONSHIP_RESULT" and effect.value == "BEST_FRIEND" then
                permanentFriendUnlock = true
            end
        end
    end
    assert(not directFriendUnlock and permanentFriendUnlock
        and leviEvents.zhou_friend_permanent_no_convert.relationshipNode == true,
        "Zhou Kaidan's friendship must unlock in Permanent No Conversion instead of the confession")
    assert(leviEvents.zhou_friend_sales_review.conditions.requiredEvents[1]
            == "zhou_friend_no_value"
        and leviEvents.zhou_friend_no_training.conditions.requiredEvents[1]
            == "zhou_friend_sales_review"
        and leviEvents.zhou_friend_price.conditions.requiredEvents[1]
            == "zhou_friend_no_training"
        and leviEvents.zhou_friend_final_no_sale.conditions.requiredEvents[1]
            == "zhou_friend_price",
        "Zhou Kaidan's best-friend follow-ups must form one ordered non-sales chain")
    local dinnerRecordsCourseSpend = false
    for _, effect in ipairs(leviEvents.zhou_friend_price.choices[1].effects or {}) do
        if effect.type == "ZHOU_RECORD_SPEND" then dinnerRecordsCourseSpend = true end
    end
    assert(leviEvents.zhou_friend_price.choices[1].cost == 10
        and not dinnerRecordsCourseSpend,
        "friendship dinner money must not count toward Zhou Kaidan's course-sales total")
    assert(leviEvents.zhou_last_sale
        and leviEvents.zhou_last_sale.systemTriggered == true
        and leviEvents.zhou_last_sale.handlingPriority == "forced"
        and leviEvents.zhou_last_sale.priority == 1000
        and not leviEvents.zhou_lover_exclusive
        and not leviEvents.zhou_lover_weight,
        "Zhou Kaidan's accepted confession must immediately lead to the forced fraud ending")
    assert(leviEvents.zhou_career_upgrade.type == "COMMON"
        and leviEvents.zhou_career_upgrade.ignoreLocationAvailability == true
        and leviEvents.zhou_career_upgrade.postExitEvent == true
        and leviEvents.zhou_new_feed.occupiesMajorSlot == false
        and leviEvents.zhou_new_feed.ignoreLocationAvailability == true
        and leviEvents.zhou_new_feed.postExitEvent == true
        and leviEvents.zhou_old_member.postExitEvent == true
        and leviEvents.zhou_last_photo.postExitEvent == true,
        "Zhou Kaidan's resignation and social feed must remain lightweight post-departure notices")

    local zhouFreeState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    NpcRelationshipService.CompleteIntroduction(zhouFreeState, "zhou_kai_dan")
    local zhouFreeRelation = NpcRelationshipService.GetState(zhouFreeState, "zhou_kai_dan")
    zhouFreeRelation.pendingEvents.zhou_lover_exclusive = true
    zhouFreeRelation.pendingEvents.zhou_lover_weight = true
    zhouFreeState.majorEventScheduler = { pending = {
        zhou_lover_exclusive = { id = "zhou_lover_exclusive" },
        zhou_lover_weight = { id = "zhou_lover_weight" },
    } }
    NpcRelationshipService.EnsureState(zhouFreeState, "zhou_kai_dan")
    assert(not zhouFreeRelation.pendingEvents.zhou_lover_exclusive
        and not zhouFreeRelation.pendingEvents.zhou_lover_weight
        and not zhouFreeState.majorEventScheduler.pending.zhou_lover_exclusive
        and not zhouFreeState.majorEventScheduler.pending.zhou_lover_weight,
        "removed stable-romance events must be purged from legacy NPC and major queues")
    NpcRelationshipService.SetTrust(zhouFreeState, "zhou_kai_dan", 55)
    assert(ZhouKaidanService.BlockReasonForChoice(zhouFreeState, zhouRoute.choices[1]),
        "a free Zhou Kaidan route must keep the romance choice disabled without blocking friendship")
    ZhouKaidanService.RecordSpend(zhouFreeState, 10, false)
    ZhouKaidanService.RecordSpend(zhouFreeState, 15, false)
    ZhouKaidanService.RecordSpend(zhouFreeState, 25, false)
    local zhouStats = ZhouKaidanService.EnsureStats(zhouFreeState)
    assert(zhouStats.totalSpend == 50 and zhouStats.paidChoiceCount == 3
        and not ZhouKaidanService.BlockReasonForChoice(zhouFreeState, zhouRoute.choices[1]),
        "three paid choices must unlock the Zhou Kaidan romance prerequisite without requiring 150 spend")

    local zhouAcceptedState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    zhouAcceptedState.time.absoluteMonth = 18
    zhouAcceptedState.time.month = 6
    zhouAcceptedState.economy.balance = 500
    NpcRelationshipService.CompleteIntroduction(zhouAcceptedState, "zhou_kai_dan")
    NpcRelationshipService.SetTrust(zhouAcceptedState, "zhou_kai_dan", 70)
    ZhouKaidanService.RecordSpend(zhouAcceptedState, 50, false)
    ZhouKaidanService.RecordSpend(zhouAcceptedState, 50, false)
    ZhouKaidanService.RecordSpend(zhouAcceptedState, 50, false)
    local acceptedLedger = NewLedger()
    assert(EffectExecutor.ApplyAll(
        zhouRoute.choices[1].effects,
        zhouAcceptedState,
        acceptedLedger,
        "test:zhou_relationship_route_accept"
    ))
    NpcEventService.ResolveEvent(
        zhouAcceptedState,
        zhouRoute,
        zhouRoute.choices[1]
    )
    local zhouAcceptedRelation = NpcRelationshipService.GetState(
        zhouAcceptedState, "zhou_kai_dan"
    )
    assert(zhouAcceptedRelation.relationshipResult == "LOVER"
        and zhouAcceptedRelation.completedEvents.zhou_relationship_route == true
        and zhouAcceptedRelation.pendingEvents.zhou_last_sale == true
        and NpcEventService.SelectSystemEvent(zhouAcceptedState).id == "zhou_last_sale",
        "accepting Zhou Kaidan's confession must automatically queue the forced fraud ending")

    local zhouLegacyLoverState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    zhouLegacyLoverState.time.absoluteMonth = 18
    zhouLegacyLoverState.time.month = 6
    NpcRelationshipService.CompleteIntroduction(zhouLegacyLoverState, "zhou_kai_dan")
    local zhouLegacyRelation = NpcRelationshipService.GetState(
        zhouLegacyLoverState, "zhou_kai_dan"
    )
    zhouLegacyRelation.relationshipResult = "LOVER"
    zhouLegacyRelation.relationshipStatus = "LOVER"
    zhouLegacyRelation.completedEvents.zhou_relationship_route = true
    NpcEventService.QueueDueEvents(zhouLegacyLoverState)
    assert(zhouLegacyRelation.pendingEvents.zhou_last_sale == true
        and NpcEventService.SelectSystemEvent(zhouLegacyLoverState).id == "zhou_last_sale",
        "existing lover saves must recover a missing Zhou Kaidan forced ending queue")

    local zhouEndingState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    NpcRelationshipService.CompleteIntroduction(zhouEndingState, "zhou_kai_dan")
    NpcRelationshipService.SetTrust(zhouEndingState, "zhou_kai_dan", 70)
    local zhouEndingRelation = NpcRelationshipService.GetState(zhouEndingState, "zhou_kai_dan")
    zhouEndingRelation.completedEvents.zhou_relationship_route = true
    zhouEndingRelation.relationshipResult = "LOVER"
    LifeBackgroundData.SetNpcPartner(zhouEndingState, "zhou_kai_dan", "周开单")
    ZhouKaidanService.RecordSpend(zhouEndingState, 70, false)
    zhouEndingState.economy.balance = 80
    zhouEndingState.economy.totalSpent = 70
    NpcEventService.QueueDueEvents(zhouEndingState)
    assert(NpcEventService.SelectSystemEvent(zhouEndingState).id == "zhou_last_sale",
        "the last-sale fraud reveal must outrank ordinary scheduled events")
    local refundLedger = NewLedger()
    refundLedger.selectedResultText = {}
    EffectExecutor.ApplyAll(
        leviEvents.zhou_last_sale.choices[2].effects,
        zhouEndingState,
        refundLedger,
        "test:zhou_last_sale_refund"
    )
    zhouEndingRelation = NpcRelationshipService.GetState(zhouEndingState, "zhou_kai_dan")
    zhouStats = ZhouKaidanService.EnsureStats(zhouEndingState)
    assert(zhouEndingState.economy.balance == 150
        and zhouEndingState.economy.totalSpent == 0
        and zhouStats.totalSpend == 70 and zhouStats.refundAmount == 70
        and refundLedger.moneyChanges[1].delta == 70
        and table.concat(refundLedger.selectedResultText, " "):find("活钱 +70", 1, true),
        "the refund ending must return the latest large purchase without erasing historical spend")
    assert(zhouEndingRelation.relationshipResult == "FORMER_LOVER"
        and zhouEndingRelation.relationshipStatus == "FORMER_LOVER"
        and zhouEndingRelation.relationshipType == "former_lover"
        and zhouEndingRelation.isActive == false
        and zhouEndingRelation.permanentlyGone == true
        and zhouEndingRelation.npcStatus == "departed"
        and zhouEndingRelation.exitReason == "SCAM_ENDING"
        and zhouStats.romanceFraudRevealed == true
        and zhouStats.romanceRouteClosed == true
        and zhouEndingState.lifeBackground.relationship == "single"
        and zhouEndingState.lifeBackground.partnerNpcId == nil,
        "the fraud ending must remove the lover label and permanently retire Zhou Kaidan")
    assert(NpcRelationshipService.RelationshipLabel(zhouEndingState, "zhou_kai_dan") == "前任"
        and not NpcEncounterService.CanAppear(zhouEndingState, "zhou_kai_dan", "gym"),
        "the scam-ending former lover must remain archived but leave every encounter pool")

    local regularOpeningState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "public_institution", specializationId = "medical_care" }
    )
    local regularOpening = NpcEventService.SelectMonthlyEvent(regularOpeningState, "gym")
    assert(regularOpening and (regularOpening.id == "levi_intro"
            or regularOpening.id == "zhou_intro"),
        "a non-office player's first NPC must be randomly selected from Levi and Zhou Kaidan")
    local repeatedRegularOpening = NpcEventService.SelectMonthlyEvent(regularOpeningState, "gym")
    assert(repeatedRegularOpening and repeatedRegularOpening.id == regularOpening.id,
        "the opening NPC draw must remain stable when the same month is rendered again")

    local officeLuSiState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "office_worker", specializationId = "technical_role" }
    )
    local officeOpening = NpcEventService.SelectMonthlyEvent(officeLuSiState, "gym")
    local officeOpeningIds = {
        lusi_office_intro = true, levi_intro = true, zhou_intro = true,
    }
    assert(officeOpening and officeOpeningIds[officeOpening.id] == true,
        "an office player's first NPC must be selected from Lu Si, Levi, and Zhou Kaidan")
    assert(NpcEventService.SelectMonthlyEvent(officeLuSiState, "gym").id == officeOpening.id,
        "an office opening draw must not reroll during repeated rendering")

    officeLuSiState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "office_worker", specializationId = "technical_role" }
    )
    local officeLuSiIntro = NpcEventService.Get("lusi_office_intro")
    EffectExecutor.ApplyAll(
        officeLuSiIntro.choices[1].effects,
        officeLuSiState,
        NewLedger(),
        "test:lusi_office_intro"
    )
    NpcEventService.ResolveEvent(
        officeLuSiState, officeLuSiIntro, officeLuSiIntro.choices[1]
    )
    officeLuSiState.npcIntroductionSchedule.chancePercent = 0
    officeLuSiState.npcIntroductionSchedule.pityMonths = 2
    officeLuSiState.npcIntroductionSchedule.cooldownMonths = 2

    local function ResolveNpcTestEvent(event, sourceId)
        EffectExecutor.ApplyAll(
            event.choices[1].effects, officeLuSiState, NewLedger(), sourceId
        )
        NpcEventService.ResolveEvent(officeLuSiState, event, event.choices[1])
    end

    officeLuSiState.time.absoluteMonth = 2
    officeLuSiState.time.month = 2
    local officeSecondNpcEvent = NpcEventService.SelectMonthlyEvent(officeLuSiState, "gym")
    assert(officeSecondNpcEvent and officeSecondNpcEvent.id == "lusi_split_annoyed",
        "an unrelated NPC introduction must not immediately follow Lu Si's introduction")
    ResolveNpcTestEvent(officeSecondNpcEvent, "test:lusi_split_before_new_npc")

    officeLuSiState.time.absoluteMonth = 3
    officeLuSiState.time.month = 3
    local officeThirdNpcEvent = NpcEventService.SelectMonthlyEvent(officeLuSiState, "gym")
    assert(officeThirdNpcEvent and officeThirdNpcEvent.id == "lusi_cutting_silence",
        "Lu Si must reach the middle of her opening arc before a random new NPC unlocks")
    ResolveNpcTestEvent(officeThirdNpcEvent, "test:lusi_cutting_before_new_npc")

    officeLuSiState.time.absoluteMonth = 4
    officeLuSiState.time.month = 4
    local officeFourthNpcEvent = NpcEventService.SelectMonthlyEvent(officeLuSiState, "gym")
    assert(officeFourthNpcEvent and officeFourthNpcEvent.id == "lusi_mirror_review",
        "the first failed new-NPC roll must leave room for the current character arc")
    ResolveNpcTestEvent(officeFourthNpcEvent, "test:lusi_mirror_before_new_npc")

    officeLuSiState.time.absoluteMonth = 5
    officeLuSiState.time.month = 5
    local officeFifthNpcEvent = NpcEventService.SelectMonthlyEvent(officeLuSiState, "gym")
    assert(officeFifthNpcEvent and (officeFifthNpcEvent.id == "levi_intro"
            or officeFifthNpcEvent.id == "zhou_intro"),
        "an unrelated NPC introduction must trigger by its eligible-month pity limit")

    local schedulerState = {
        time = { absoluteMonth = 10, month = 10 },
        history = {
            { selectedChoiceId = "npc_choice", responseEvent = {
                id = "previous_npc", category = "npc", source = "npc",
            } },
        },
    }
    local scheduledLifeEvent = { id = "life_major_test", source = "life", priority = 55, canDefer = true }
    local scheduledNpcEvent = { id = "npc_major_test", source = "npc", priority = 60, canDefer = true }
    local scheduled = MajorEventScheduler.Select(
        schedulerState, { scheduledNpcEvent, scheduledLifeEvent }
    )
    assert(scheduled and scheduled.id == "life_major_test",
        "the major-event scheduler must rotate away from the previous month's source")
    assert(MajorEventScheduler.IsPending(schedulerState, "npc_major_test"),
        "major events that lose the monthly slot must remain queued")
    MajorEventScheduler.MarkResolved(schedulerState, scheduled)
    assert(not MajorEventScheduler.IsPending(schedulerState, "life_major_test"),
        "resolved major events must leave the pending queue")
    local forcedMonthState = { time = { absoluteMonth = 11, month = 11 } }
    MajorEventScheduler.QueueCandidates(forcedMonthState, {
        { id = "career_waiting_behind_forced", category = "CAREER", canDefer = true },
        { id = "body_snapshot_during_forced", source = "body", canDefer = true },
    })
    assert(MajorEventScheduler.IsPending(forcedMonthState, "career_waiting_behind_forced"),
        "a deferrable major event must survive a month occupied by a forced event")
    assert(not MajorEventScheduler.IsPending(forcedMonthState, "body_snapshot_during_forced"),
        "body snapshots must be recalculated instead of remaining as stale pending events")

    assert(#CareerMajorEventData.Events == 45,
        "career major event V1 must contain five events for each of its nine job pools")
    for _, jobKey in ipairs({
        "high_school_student", "graduate_academic", "technical_role",
        "administrative_role", "medical_care", "education_role",
        "delivery_rider", "caregiver_child", "freelancer",
    }) do
        assert(#CareerMajorEventData.ForJob(jobKey) == 5,
            "each supported job detail must expose exactly five career major events: " .. jobKey)
    end
    local careerMajorChoiceIds = {}
    for _, event in ipairs(CareerMajorEventData.Events) do
        assert(#(event.choices or {}) == 4,
            "each career major event must expose exactly four choices: " .. event.id)
        for _, choice in ipairs(event.choices) do
            assert(not careerMajorChoiceIds[choice.id],
                "career major choice IDs must be globally unique: " .. choice.id)
            careerMajorChoiceIds[choice.id] = true
        end
    end
    assert(#CareerMajorEventData.ForJob("undergraduate_student") == 0,
        "undergraduates must not silently borrow graduate major events")

    assert(#LifeStatusMajorEventData.Events == 66,
        "life-status major events must include the additional married family-planning event")
    local lifeStatusPools = {
        relationship = { "single", "dating", "married", "divorced" },
        residence = { "alone", "with_partner", "with_parents", "shared" },
        care = { "none", "children", "elder" },
        pet = { "none", "has_pet" },
    }
    local lifeChoiceIds = {}
    for dimension, statuses in pairs(lifeStatusPools) do
        for _, status in ipairs(statuses) do
            local expectedCount = dimension == "relationship" and status == "married"
                and 6 or 5
            assert(#LifeStatusMajorEventData.ForStatus(dimension, status) == expectedCount,
                "each life-status pool must expose its configured event count: "
                    .. dimension .. ":" .. status)
        end
    end
    for _, event in ipairs(LifeStatusMajorEventData.Events) do
        assert(#(event.choices or {}) == 4,
            "each life-status major event must expose exactly four choices: " .. event.id)
        assert(event.priority == 42 and event.source == "life"
            and event.isLifeStatusMajorEvent == true,
            "life-status major events must use the shared major-event contract")
        for _, choice in ipairs(event.choices) do
            assert(not lifeChoiceIds[choice.id],
                "life-status major choice IDs must be globally unique: " .. choice.id)
            lifeChoiceIds[choice.id] = true
        end
    end

    local childPlanEvent = LifeStatusMajorEventData.Get("MAR-CHILD-01")
    assert(childPlanEvent and childPlanEvent.requiredStatus == "married"
        and childPlanEvent.requiredCareStatus == "none"
        and childPlanEvent.requiredNoChildPlan == true
        and #childPlanEvent.choices == 4,
        "the family-planning event must require marriage without an existing care duty")
    local birthPlanEffect = nil
    for _, effect in ipairs(childPlanEvent.choices[1].effects or {}) do
        if effect.type == "START_CHILD_PLAN" then birthPlanEffect = effect break end
    end
    assert(birthPlanEffect and birthPlanEffect.route == "birth"
        and birthPlanEffect.months == 12,
        "agreeing to childbirth must create an explicit twelve-month plan")

    local birthPlanState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { lifeBackground = {
            relationship = "married", residence = "with_partner",
            care = "none", pet = "none",
        } }
    )
    birthPlanState.time = { absoluteMonth = 10, year = 1, month = 10 }
    EffectExecutor.ApplyAll(
        childPlanEvent.choices[1].effects, birthPlanState, NewLedger(),
        "test:family_plan_birth"
    )
    local birthPlan = birthPlanState.lifeMajorProgress.familyPlanning
    assert(birthPlan and birthPlan.status == "WAITING"
        and birthPlan.startedMonth == 10 and birthPlan.dueMonth == 22
        and birthPlanState.lifeBackground.care == "none",
        "a birth plan must persist without granting child care early")
    birthPlanState.time = { absoluteMonth = 21, year = 2, month = 9 }
    LifeStatusMajorEventService.CompleteSettledMonth(
        birthPlanState, { year = 2, month = 9 }
    )
    assert(birthPlanState.lifeBackground.care == "none"
        and birthPlan.status == "WAITING",
        "a birth plan must not complete before twelve full months")
    birthPlanState.time = { absoluteMonth = 22, year = 2, month = 10 }
    local birthLedger = { year = 2, month = 10 }
    LifeStatusMajorEventService.CompleteSettledMonth(birthPlanState, birthLedger)
    assert(birthPlanState.lifeBackground.care == "children"
        and birthPlan.status == "COMPLETED"
        and birthPlan.completedMonth == 22
        and birthLedger.familyPlanningOutcome.route == "birth"
        and birthLedger.selectedResultText[1]:find("孩子出生了", 1, true),
        "the twelfth-month settlement must add a child and begin care responsibility")

    local adoptionState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { lifeBackground = {
            relationship = "married", residence = "with_partner",
            care = "none", pet = "none",
        } }
    )
    EffectExecutor.ApplyAll(
        childPlanEvent.choices[2].effects, adoptionState, NewLedger(),
        "test:family_plan_adoption"
    )
    assert(adoptionState.lifeBackground.care == "children"
        and not (adoptionState.lifeMajorProgress
            and adoptionState.lifeMajorProgress.familyPlanning),
        "agreeing to adoption must add the child without creating a birth countdown")

    local refusalState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { lifeBackground = {
            relationship = "married", residence = "with_partner",
            care = "none", pet = "none",
        } }
    )
    EffectExecutor.ApplyAll(
        childPlanEvent.choices[3].effects, refusalState, NewLedger(),
        "test:family_plan_refusal"
    )
    assert(refusalState.lifeBackground.care == "none"
        and not (refusalState.lifeMajorProgress
            and refusalState.lifeMajorProgress.familyPlanning),
        "refusing the child plan must not silently start a countdown or care duty")

    local lifeMajorState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "office_worker", specializationId = "technical_role" }
    )
    lifeMajorState.lifeBackground = {
        relationship = "single", residence = "alone", care = "none", pet = "none",
    }
    lifeMajorState.lifeTags = LifeBackgroundData.Tags(lifeMajorState.lifeBackground)
    lifeMajorState.time.absoluteMonth = 7
    lifeMajorState.time.month = 7
    local lifeProgress = LifeStatusMajorEventService.Ensure(lifeMajorState)
    for _, dimension in ipairs({ "relationship", "residence", "care", "pet" }) do
        lifeProgress.dimensions[dimension].monthsInStatus = 6
    end
    lifeProgress.eligibleCheckCount = 3
    local selectedLifeMajor = LifeStatusMajorEventService.SelectCandidate(lifeMajorState)
    assert(selectedLifeMajor and selectedLifeMajor.isLifeStatusMajorEvent,
        "the fourth eligible life-status check must guarantee one current-status milestone")
    assert(LifeStatusMajorEventService.SelectCandidate(lifeMajorState).id == selectedLifeMajor.id,
        "a reserved life-status major event must not reroll during repeated rendering")
    local reservedLifeEventId = selectedLifeMajor.id
    lifeMajorState.lifeBackground[selectedLifeMajor.dimension] = selectedLifeMajor.dimension == "pet"
        and "has_pet" or (selectedLifeMajor.dimension == "care" and "children"
            or (selectedLifeMajor.dimension == "residence" and "shared" or "dating"))
    LifeStatusMajorEventService.Ensure(lifeMajorState)
    assert(lifeProgress.reservedEventId == nil
        and not MajorEventScheduler.IsPending(lifeMajorState, reservedLifeEventId),
        "changing a life status must cancel a now-ineligible reserved event")

    lifeMajorState.lifeBackground = {
        relationship = "single", residence = "alone", care = "none", pet = "none",
    }
    LifeStatusMajorEventService.Ensure(lifeMajorState)
    for _, dimension in ipairs({ "relationship", "residence", "care", "pet" }) do
        lifeProgress.dimensions[dimension].monthsInStatus = 36
    end
    lifeProgress.eligibleCheckCount = 3
    selectedLifeMajor = LifeStatusMajorEventService.SelectCandidate(lifeMajorState)
    assert(selectedLifeMajor,
        "a life-status candidate must remain available after an unrelated status-pool reset")
    LifeStatusMajorEventService.ResolveEvent(lifeMajorState, selectedLifeMajor)
    MajorEventScheduler.MarkResolved(lifeMajorState, selectedLifeMajor)
    lifeMajorState.time.absoluteMonth = 8
    lifeMajorState.time.month = 8
    assert(LifeStatusMajorEventService.SelectCandidate(lifeMajorState) == nil,
        "career and life major events must leave the following month as a breathing month")
    lifeMajorState.time.absoluteMonth = 19
    lifeMajorState.time.month = 7
    lifeProgress.eligibleCheckCount = 3
    assert(LifeStatusMajorEventService.SelectCandidate(lifeMajorState),
        "life-status events must become globally eligible after twelve full months")

    local npcPartnerState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "office_worker", specializationId = "technical_role" }
    )
    local leviPartner = NpcRelationshipService.EnsureState(npcPartnerState, "levi")
    leviPartner.introCompleted = true
    leviPartner.relationshipResult = "LOVER"
    LifeBackgroundData.SetNpcPartner(npcPartnerState, "levi", "莱维")
    local personalizedDatingEvent = LifeStatusMajorEventService.PersonalizeEvent(
        npcPartnerState,
        LifeStatusMajorEventData.Get("DAT-M03")
    )
    assert(personalizedDatingEvent.title:find("莱维获得了", 1, true)
        and personalizedDatingEvent.body:find("莱维获得一份", 1, true)
        and personalizedDatingEvent.choices[2].text == "要求莱维放弃机会"
        and personalizedDatingEvent.eventBadge == "⌂ 莱维·恋爱",
        "dating life events must name the active NPC instead of a generic partner")
    local personalizedMarriageChoice = LifeStatusMajorEventService.PersonalizeEvent(
        npcPartnerState,
        LifeStatusMajorEventData.Get("DAT-M05")
    ).choices[1]
    assert(table.concat(personalizedMarriageChoice.resultText, " ")
        :find("生活状态变更：与莱维已婚", 1, true),
        "a marriage choice result must name the NPC it marries")
    assert(LifeStatusMajorEventService.ChangeStatus(
        npcPartnerState, "relationship", "married"
    ) and npcPartnerState.lifeBackground.partnerNpcId == "levi"
        and LifeBackgroundData.RelationshipLabel(npcPartnerState.lifeBackground) == "与莱维已婚",
        "marrying through a life event must preserve and name the current NPC partner")
    npcPartnerState.lifeBackground.partnerName = nil
    assert(LifeBackgroundData.RelationshipLabel(npcPartnerState.lifeBackground) == "与莱维已婚"
        and LifeStatusMajorEventService.PersonalizeEvent(
            npcPartnerState, LifeStatusMajorEventData.Get("MAR-M02")
        ).eventBadge == "⌂ 莱维·婚姻",
        "legacy NPC-partner saves must recover the missing partner name from the NPC archive")
    LifeBackgroundData.SetNpcPartner(npcPartnerState, "levi", "莱维")
    local personalizedMarriageEvent = LifeStatusMajorEventService.PersonalizeEvent(
        npcPartnerState,
        LifeStatusMajorEventData.Get("MAR-M02")
    )
    assert(npcPartnerState.lifeBackground.relationship == "married"
        and personalizedMarriageEvent.body:find("你或莱维", 1, true)
        and personalizedMarriageEvent.eventBadge == "⌂ 莱维·婚姻",
        "re-syncing an NPC name must preserve marriage and personalize marriage events")
    assert(LifeStatusMajorEventService.ChangeStatus(
        npcPartnerState, "relationship", "single"
    ) and npcPartnerState.lifeBackground.partnerNpcId == nil
        and leviPartner.relationshipResult == "FORMER_LOVER"
        and leviPartner.relationshipStatus == "FORMER_LOVER"
        and leviPartner.isActive == true
        and leviPartner.permanentlyGone == false
        and NpcEncounterService.CanAppear(npcPartnerState, "levi", "gym"),
        "an ordinary life-event breakup must preserve the former lover's original encounter locations")

    local movedPartnerState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "office_worker", specializationId = "technical_role" }
    )
    local movedLevi = NpcRelationshipService.CompleteIntroduction(movedPartnerState, "levi")
    movedLevi.relationshipResult = "LOVER"
    LifeBackgroundData.SetNpcPartner(movedPartnerState, "levi", "莱维")
    local distanceBreakupEffect = nil
    for _, effect in ipairs(LifeStatusMajorEventData.Get("DAT-M03").choices[3].effects) do
        if effect.type == "CHANGE_LIFE_STATUS" then distanceBreakupEffect = effect break end
    end
    assert(distanceBreakupEffect
        and distanceBreakupEffect.type == "CHANGE_LIFE_STATUS"
        and distanceBreakupEffect.shouldExitAfterBreakup == true
        and distanceBreakupEffect.exitReason == "MOVED_AWAY",
        "the distance breakup must explicitly opt into map departure")
    assert(LifeStatusMajorEventService.ChangeStatus(
        movedPartnerState,
        "relationship",
        "single",
        {
            shouldExitAfterBreakup = true,
            exitReason = "MOVED_AWAY",
            departureLabel = "已搬去外地",
            breakupReason = "对方前往另一座城市长期发展",
        }
    ) and movedLevi.relationshipResult == "FORMER_LOVER"
        and movedLevi.relationshipStatus == "FORMER_LOVER"
        and movedLevi.isActive == false
        and movedLevi.permanentlyGone == true
        and movedLevi.exitReason == "MOVED_AWAY"
        and movedLevi.departureLabel == "已搬去外地"
        and not NpcEncounterService.CanAppear(movedPartnerState, "levi", "gym"),
        "only an explicitly configured life-event departure may remove a former lover from the map")

    local manualBreakupState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "office_worker", specializationId = "technical_role" }
    )

    local genericBreakupState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "office_worker", specializationId = "technical_role" }
    )
    genericBreakupState.lifeBackground.relationship = "dating"
    genericBreakupState.lifeBackground.residence = "with_partner"
    genericBreakupState.lifeBackground.partnerType = nil
    genericBreakupState.lifeBackground.partnerNpcId = nil
    assert(NpcBreakupService.CanBreakUp(genericBreakupState, nil)
        and NpcBreakupService.Begin(genericBreakupState, nil)
        and NpcBreakupService.Complete(genericBreakupState, nil)
        and genericBreakupState.lifeBackground.relationship == "single"
        and genericBreakupState.lifeBackground.residence == "alone",
        "a generated non-NPC relationship must expose and complete the breakup action")

    manualBreakupState.time.absoluteMonth = 20
    manualBreakupState.time.month = 8
    NpcRelationshipService.CompleteIntroduction(manualBreakupState, "levi")
    local manualLevi = NpcRelationshipService.EnsureState(manualBreakupState, "levi")
    manualLevi.relationshipResult = "LOVER"
    LifeBackgroundData.SetNpcPartner(manualBreakupState, "levi", "莱维")
    local pendingLoverEvent = NpcEventService.Get("levi_lover_public_take")
    NpcRelationshipService.QueuePendingEvent(
        manualBreakupState, "levi", pendingLoverEvent.id
    )
    local manualLifeProgress = LifeStatusMajorEventService.Ensure(manualBreakupState)
    manualLifeProgress.reservedEventId = "DAT-M03"
    manualBreakupState.majorEventScheduler = { pending = {
        [pendingLoverEvent.id] = { id = pendingLoverEvent.id },
        ["DAT-M03"] = { id = "DAT-M03" },
    } }
    manualBreakupState.currentLedger = { responseEvent = pendingLoverEvent }
    local breakupEvent = NpcBreakupService.Begin(manualBreakupState, "levi")
    assert(breakupEvent and breakupEvent.title == "《关系已经结束》"
        and breakupEvent.lines[1]:find("你先别删我训练视频", 1, true),
        "manual breakup must open the configured short NPC farewell event")
    assert(NpcBreakupService.Complete(manualBreakupState, "levi")
        and manualLevi.relationshipResult == "FORMER_LOVER"
        and manualLevi.relationshipStatus == "FORMER_LOVER"
        and NpcRelationshipService.RelationshipLabel(manualBreakupState, "levi") == "前任"
        and manualLevi.isActive == true
        and manualLevi.permanentlyGone == false
        and manualLevi.temporarilyUnavailable == false
        and manualLevi.unavailableUntilMonth == nil
        and manualLevi.reconcileBlockedUntilMonth == nil
        and manualLevi.formerLoverStage == "AWKWARD"
        and manualLevi.formerLoverStatusText == "最近见面有些尴尬"
        and manualLevi.encounterRateMultiplier == 0.5
        and NpcEncounterService.CanAppear(manualBreakupState, "levi", "gym")
        and not NpcEncounterService.CanUseNormalInteraction(
            manualBreakupState, "levi", "gym"
        )
        and manualBreakupState.lifeBackground.relationship == "single"
        and manualBreakupState.lifeBackground.partnerNpcId == nil
        and manualBreakupState.currentLedger.responseEvent == nil
        and manualLevi.pendingEvents[pendingLoverEvent.id] == nil
        and manualBreakupState.majorEventScheduler.pending[pendingLoverEvent.id] == nil
        and manualBreakupState.majorEventScheduler.pending["DAT-M03"] == nil
        and manualLifeProgress.reservedEventId == nil
        and manualLifeProgress.dimensions.relationship.currentStatus == "single",
        "manual breakup must create an active awkward-stage ex and stop unresolved lover events")

    local npcDivorceState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "office_worker", specializationId = "technical_role" }
    )
    npcDivorceState.time = { absoluteMonth = 30, year = 3, month = 6 }
    local divorcedLevi = NpcRelationshipService.CompleteIntroduction(npcDivorceState, "levi")
    divorcedLevi.relationshipResult = "LOVER"
    LifeBackgroundData.SetNpcPartner(npcDivorceState, "levi", "莱维")
    npcDivorceState.lifeBackground.relationship = "married"
    npcDivorceState.lifeBackground.residence = "with_partner"
    npcDivorceState.lifeTags = LifeBackgroundData.Tags(npcDivorceState.lifeBackground)
    local npcDivorceProgress = LifeStatusMajorEventService.Ensure(npcDivorceState)
    npcDivorceProgress.reservedEventId = "MAR-M01"
    npcDivorceState.majorEventScheduler = { pending = {
        ["MAR-M01"] = { id = "MAR-M01" },
    } }
    npcDivorceState.currentLedger = {
        responseEvent = LifeStatusMajorEventData.Get("MAR-M01"),
    }
    local npcDivorceEvent = NpcBreakupService.BeginDivorce(npcDivorceState)
    assert(npcDivorceEvent and npcDivorceEvent.separationKind == "DIVORCE"
        and npcDivorceEvent.npcId == "levi"
        and npcDivorceEvent.title == "《婚姻已经结束》"
        and NpcBreakupService.CompleteDivorce(npcDivorceState)
        and divorcedLevi.relationshipResult == "FORMER_LOVER"
        and divorcedLevi.revealedFlags.manual_divorce == true
        and npcDivorceState.lifeBackground.relationship == "divorced"
        and npcDivorceState.lifeBackground.previousRelationship == "married"
        and npcDivorceState.lifeBackground.partnerNpcId == nil
        and npcDivorceState.lifeBackground.residence == "alone"
        and npcDivorceProgress.reservedEventId == nil
        and npcDivorceProgress.dimensions.relationship.currentStatus == "divorced"
        and npcDivorceState.currentLedger.responseEvent == nil,
        "divorcing an NPC spouse must reuse the former-lover flow and stop marriage events")

    local backgroundDivorceState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { lifeBackground = {
            relationship = "married", residence = "with_partner",
            care = "children", pet = "none",
        } }
    )
    local backgroundDivorceProgress = LifeStatusMajorEventService.Ensure(backgroundDivorceState)
    backgroundDivorceProgress.reservedEventId = "MAR-M01"
    backgroundDivorceState.majorEventScheduler = { pending = {
        ["MAR-M01"] = { id = "MAR-M01" },
    } }
    backgroundDivorceState.currentLedger = {
        responseEvent = LifeStatusMajorEventData.Get("MAR-M01"),
    }
    local backgroundDivorceEvent = NpcBreakupService.BeginDivorce(backgroundDivorceState)
    assert(backgroundDivorceEvent and backgroundDivorceEvent.npcId == nil
        and backgroundDivorceEvent.hasNpcPartner == false
        and NpcBreakupService.CompleteDivorce(backgroundDivorceState)
        and backgroundDivorceState.lifeBackground.relationship == "divorced"
        and backgroundDivorceState.lifeBackground.previousRelationship == "married"
        and backgroundDivorceState.lifeBackground.residence == "alone"
        and backgroundDivorceState.lifeBackground.care == "children"
        and backgroundDivorceProgress.reservedEventId == nil
        and backgroundDivorceProgress.dimensions.relationship.currentStatus == "divorced"
        and backgroundDivorceState.currentLedger.responseEvent == nil,
        "a background-only spouse must support the same divorce flow without inventing an NPC")

    manualLevi.formerLoverEncounterRollMonth = 20
    manualLevi.formerLoverEncounterRoll = 1
    local awkwardFormerEvent = NpcEventService.SelectFormerLoverEvent(manualBreakupState, "gym")
    assert(awkwardFormerEvent
        and awkwardFormerEvent.formerLoverEvent == true
        and awkwardFormerEvent.formerLoverStage == "AWKWARD"
        and awkwardFormerEvent.conditions.requiredRelationshipResult == "FORMER_LOVER",
        "an active former lover must read only the awkward former-lover pool during the first three months")
    local interactionCountBeforeFormerEvent = manualLevi.interactionCount
    NpcEventService.ResolveEvent(
        manualBreakupState,
        awkwardFormerEvent,
        awkwardFormerEvent.choices[1]
    )
    assert(manualLevi.interactionCount == interactionCountBeforeFormerEvent
        and manualLevi.lastSeenMonth == 20,
        "former-lover encounters may update recency but must not advance the old relationship track")
    local romanceAffinityBefore = manualLevi.affinities.romance
    assert(NpcRelationshipService.ChangeAffinity(
        manualBreakupState, "levi", "romance", 20
    ) == 0 and manualLevi.affinities.romance == romanceAffinityBefore,
        "former-lover events must not restart romance progress")
    manualBreakupState.time.absoluteMonth = 23
    manualBreakupState.time.month = 11
    NpcRelationshipService.EnsureState(manualBreakupState, "levi")
    manualLevi.formerLoverEncounterRollMonth = 23
    manualLevi.formerLoverEncounterRoll = 1
    local settledFormerEvent = NpcEventService.SelectFormerLoverEvent(manualBreakupState, "gym")
    assert(manualLevi.formerLoverStage == "SETTLED"
        and manualLevi.formerLoverStatusText == "已结束恋爱关系"
        and manualLevi.encounterRateMultiplier == 1
        and settledFormerEvent
        and settledFormerEvent.formerLoverStage == "SETTLED",
        "after three months an active former lover must return to the normal location rate and settled pool")

    local venueFormerState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "office_worker", specializationId = "technical_role" }
    )
    venueFormerState.time.absoluteMonth = 20
    venueFormerState.time.month = 8
    venueFormerState.employmentStatus = "unemployed"
    venueFormerState.unemploymentState.isUnemployed = true
    TrainingLocationService.Unlock(venueFormerState, "tennis_court", "test")
    TrainingLocationService.MarkVisited(venueFormerState, "tennis_court")
    local venueLuSi = NpcRelationshipService.CompleteIntroduction(venueFormerState, "lu_si")
    venueLuSi.relationshipResult = "LOVER"
    NpcBreakupService.EndRelationship(venueFormerState, "lu_si", {
        reasonType = "test_venue",
        isActive = true,
    })
    venueLuSi.formerLoverEncounterRollMonth = 20
    venueLuSi.formerLoverEncounterRoll = 1
    venueFormerState.currentLedger = {
        year = 2,
        month = 8,
        facts = {},
        statChanges = {},
        stateHistory = {},
        trainingPreview = { minimum = 2, maximum = 4 },
    }
    HealthLocationEngine.GenerateMonth(venueFormerState, venueFormerState.currentLedger)
    local venueRuntime = venueFormerState.currentLedger.trainingLocationEvents.tennis_court
    assert(venueRuntime.event.title == "风把球送回来"
        and venueRuntime.npcLocationEvent
        and venueRuntime.npcLocationEvent.formerLoverEvent == true
        and venueRuntime.npcLocationEvent.eventNpcId == "lu_si"
        and HealthLocationEngine.ResolveTrainingLocation(
            venueFormerState, "tennis_court", "tennis_rally"
        ) == nil,
        "a former lover at a special venue must replace ordinary NPC interaction with the former-lover pool")
    local venueInteractionCount = venueLuSi.interactionCount
    local venueFormerResult = HealthLocationEngine.ResolveNpcLocationEvent(
        venueFormerState,
        "tennis_court",
        venueRuntime.npcLocationEvent.id,
        venueRuntime.npcLocationEvent.choices[1].id
    )
    assert(venueFormerResult
        and not table.concat(venueFormerResult.text or {}, " "):find("已解锁：", 1, true)
        and venueLuSi.interactionCount == venueInteractionCount
        and venueLuSi.lastSeenMonth == 20
        and venueFormerState.currentLedger.healthLocationHandledId == "TRAINING:tennis_court",
        "special-venue former-lover encounters must resolve through the shared location event flow")
    assert(HealthLocationEngine.LocationHandledCount(
            venueFormerState.currentLedger, "tennis_court", true
        ) == 1
        and venueRuntime.npcLocationEvent == nil
        and venueRuntime.event and venueRuntime.event.id == "tennis_court_monthly_training"
        and venueRuntime.handled ~= true,
        "after a first NPC venue event, an unemployed player's reusable visit must switch to normal activity")
    assert(HealthLocationEngine.CommitLocationEntry(
        venueFormerState, "tennis_court", true
    ) and HealthLocationEngine.ResolveTrainingLocation(
        venueFormerState, "tennis_court", "tennis_rally"
    ) and HealthLocationEngine.LocationHandledCount(
        venueFormerState.currentLedger, "tennis_court", true
    ) == 2,
        "the second visit after an NPC venue event must resolve the normal activity")

    local careerMajorState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "student", specializationId = "high_school_student" }
    )
    local careerProgress = CareerMajorEventService.Ensure(careerMajorState)
    careerProgress.monthsInCurrentJob = 6
    careerProgress.eligibleCheckCount = 3
    local selectedCareerMajor = CareerMajorEventService.SelectCandidate(careerMajorState)
    assert(selectedCareerMajor and selectedCareerMajor.id == "HS-M01",
        "the fourth eligible check must guarantee the only available high-school milestone")
    assert(CareerMajorEventService.SelectCandidate(careerMajorState).id == selectedCareerMajor.id,
        "a reserved career major event must not reroll during repeated month rendering")
    CareerMajorEventService.ResolveEvent(careerMajorState, selectedCareerMajor)
    careerMajorState.time.absoluteMonth = 12
    careerMajorState.time.month = 12
    assert(CareerMajorEventService.SelectCandidate(careerMajorState) == nil,
        "career major events must remain locked during the twelve-month cooldown")
    careerMajorState.time.absoluteMonth = 13
    careerMajorState.time.month = 1
    careerProgress.monthsInCurrentJob = 18
    careerProgress.eligibleCheckCount = 3
    assert(CareerMajorEventService.SelectCandidate(careerMajorState),
        "career major events must become eligible again after twelve full months")

    local reservedBeforeCareerChange = careerProgress.reservedEventId
    careerMajorState.identity.category = "office_worker"
    careerMajorState.identity.subtype = "technical_role"
    local changedCareerProgress = CareerMajorEventService.Ensure(careerMajorState)
    assert(changedCareerProgress.currentJobKey == "technical_role"
        and changedCareerProgress.monthsInCurrentJob == 0
        and changedCareerProgress.reservedEventId == nil,
        "changing job detail must reset tenure and discard the old reserved career event")
    assert(not reservedBeforeCareerChange
            or not MajorEventScheduler.IsPending(careerMajorState, reservedBeforeCareerChange),
        "a career change must remove stale major events from the shared scheduler")

    local modifierLedger = { year = 2, month = 1 }
    CareerMajorEventService.AddModifier(careerMajorState, {
        id = "career_major_test_modifier",
        remainingMonths = 2,
        trainingVisitDelta = -2,
        trainingGainMultiplier = 0.8,
        incomeMultiplier = 0.5,
    })
    CareerMajorEventService.ApplyModifiers(careerMajorState, modifierLedger)
    CareerMajorEventService.ApplyModifiers(careerMajorState, modifierLedger)
    assert(modifierLedger.trainingSessionDelta == -2
        and modifierLedger.trainingGrowthModifier == 0.8,
        "career modifiers must apply once per ledger instead of stacking during rerendering")
    assert(CareerMajorEventService.IncomeMultiplier(careerMajorState) == 0.5,
        "active career modifiers must affect monthly income")
    CareerMajorEventService.CompleteSettledMonth(careerMajorState, modifierLedger)
    CareerMajorEventService.CompleteSettledMonth(careerMajorState, { year = 2, month = 2 })
    assert(CareerMajorEventService.IncomeMultiplier(careerMajorState) == 1,
        "career modifiers must disappear after their configured month count")

    local graduateCareerState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "student", specializationId = "graduate_student" }
    )
    assert(CareerMajorEventService.ChangeCareer(graduateCareerState, "office_technical")
        and graduateCareerState.occupation == "office_worker"
        and graduateCareerState.enteredWorkforceFromStudent
        and graduateCareerState.socialWork.enabled
        and graduateCareerState.socialWork.firstOccupationAfterStudent == "office_worker",
        "career-major graduation choices must initialize the existing social-career timeline")

    local careerLayoffState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "office_worker", specializationId = "technical_role" }
    )
    assert(CareerMajorEventService.EnterUnemployment(careerLayoffState)
        and careerLayoffState.employmentStatus == "unemployed"
        and careerLayoffState.unemploymentState.isUnemployed
        and careerLayoffState.unemploymentState.monthsUnemployed == 0,
        "career-major layoffs must enter the shared twelve-month unemployment flow")
    assert(not CareerMajorEventService.EnterUnemployment(careerLayoffState),
        "an already unemployed player must not re-enter unemployment")
    local exemptCareerLayoffState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "freelancer" }
    )
    assert(not CareerMajorEventService.EnterUnemployment(exemptCareerLayoffState)
        and exemptCareerLayoffState.employmentStatus == "employed",
        "career-major effects must preserve the freelancer and caregiver layoff exemption")

    local earlyMedicalState = GameState.CreateNew(
        "JUST_TRY", "KEEP_REGULAR", { 2, 2 },
        { identityId = "public_institution", specializationId = "medical_care" }
    )
    earlyMedicalState.activeAnomalies.waist = { part = "腰部", level = 2 }
    local medicalProgress = CareerMajorEventService.Ensure(earlyMedicalState)
    medicalProgress.monthsInCurrentJob = 2
    medicalProgress.eligibleCheckCount = 3
    local earlyMedicalEvent = CareerMajorEventService.SelectCandidate(earlyMedicalState)
    assert(earlyMedicalEvent and earlyMedicalEvent.id == "MED-M05",
        "the lower-intensity healthcare post must unlock early for a waist or lower-body anomaly")
    local forcedMonthSelected = MajorEventScheduler.Select(forcedMonthState, {
        { id = "career_waiting_behind_forced", category = "CAREER", canDefer = true },
    })
    assert(forcedMonthSelected
        and MajorEventScheduler.EventSource(forcedMonthSelected) == "career",
        "event-source normalization must support future uppercase career definitions")
    local tennisUnlockEvent = leviEvents.lusi_unlock_tennis
    assert(tennisUnlockEvent, "Lu Si's tennis-court unlock event must exist")
    local foundTennisUnlock, foundLocationUpdate = false, false
    for _, effect in ipairs(tennisUnlockEvent.choices[1].effects) do
        if effect.type == "UNLOCK_TRAINING_LOCATION" and effect.value == "tennis_court" then
            foundTennisUnlock = true
        end
        if effect.type == "SET_NPC_LOCATIONS" and effect.npcId == "lu_si" then
            foundLocationUpdate = true
        end
    end
    assert(foundTennisUnlock, "Lu Si's route must unlock the actual tennis-court location")
    assert(foundLocationUpdate, "Lu Si's tennis transition must update her active location pool")
    local tangRoute = leviEvents.tang_route
    assert(tangRoute and tangRoute.relationshipNode == true
        and tangRoute.choices[1].relationshipRoute == "mutual"
        and tangRoute.choices[2].relationshipRoute == "friend"
        and tangRoute.choices[3].relationshipRoute == "lover"
        and tangRoute.earliestMonth == 1 and tangRoute.preferredMonth == 1,
        "Tang Bo's relationship choice must expose all routes without a global month-23 gate")
    assert(leviEvents.tang_today_trained.earliestMonth == 1
        and leviEvents.tang_friend_old_photo.earliestMonth == 1
        and leviEvents.tang_lover_ending.earliestMonth == 1,
        "Tang Bo's whole authored route must be paced by prerequisites, not save age")
    local coreVenueLeaks = {
        "lusi_dont_mention_work", "lusi_useless_thing", "lusi_not_whole_evening",
        "lusi_body_belongs", "lusi_relationship_route", "lusi_lover_cute",
        "lusi_lover_ending", "lusi_friend_ending",
        "biyi_climbing_timeout", "biyi_route_not_decree",
        "biyi_spreadsheet_cannot_heal", "biyi_unlock_cycling",
        "biyi_unmapped_road", "biyi_relationship_route",
        "biyi_friend_no_leg_comments", "biyi_friend_no_slimming",
        "biyi_lover_side_by_side",
    }
    for _, eventId in ipairs(coreVenueLeaks) do
        local event = leviEvents[eventId]
        assert(event and event.trigger ~= "LOCATION_VISIT"
            and event.venueFeaturedEvent ~= true
            and event.locationIds[1] == "gym",
            "core NPC story must stay out of venue scheduling: " .. eventId)
    end
    assert(leviEvents.biyi_plan_no_watermelon.trigger == "LOCATION_VISIT"
        and leviEvents.biyi_plan_no_watermelon.repeatable == true
        and leviEvents.biyi_zero_kilometer.trigger == "LOCATION_VISIT"
        and leviEvents.biyi_zero_kilometer.type == "CROSS",
        "venues may retain repeatable or optional venue-limited NPC events")

    local femaleRouteState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    femaleRouteState.time = { absoluteMonth = 120, year = 10, month = 12 }
    local femaleBiYi = NpcRelationshipService.CompleteIntroduction(femaleRouteState, "bi_yi")
    femaleBiYi.trust = 65
    femaleBiYi.introducedMonth = 100
    NpcRelationshipService.MarkEventCompleted(
        femaleRouteState, "bi_yi", "biyi_unmapped_road", 17
    )
    assert(not TrainingLocationService.IsUnlocked(femaleRouteState, "cycling_route"),
        "the route regression must begin with cycling still locked")
    local selectedFemaleRoute = NpcEventService.SelectStoryEvent(femaleRouteState, "gym")
    assert(selectedFemaleRoute and selectedFemaleRoute.id == "biyi_relationship_route",
        "a female NPC's friend/lover choice must be reachable without a venue visit")
    for _, event in ipairs(NpcEventData.Events) do
        for _, choice in ipairs(event.choices or {}) do
            for _, effect in ipairs(choice.effects or {}) do
                assert(effect.key ~= "being_watched" and effect.key ~= "being_seen",
                    "Tang Bo must use the shared trust system without hidden dual counters")
            end
        end
    end
    assert(leviEvents.levi_likes.title:find("小美", 1, true)
        and leviEvents.levi_louder_person.body:find("那是墙", 1, true),
        "Levi must visibly perform and make excuses when Xiaomei appears")
    local routeEvent = leviEvents.levi_final_route
    assert(routeEvent.relationshipNode == true
        and routeEvent.choices[1].relationshipRoute == "lover"
        and routeEvent.choices[2].relationshipRoute == "friend",
        "relationship split events must expose route presentation metadata to the UI")
    assert(routeEvent.choices[1].consequenceHint:find("无法改为挚友", 1, true)
        and routeEvent.choices[2].consequenceHint:find("无法改为恋人", 1, true)
        and routeEvent.choices[3].deferEventCompletion == true,
        "relationship split choices must explain irreversible consequences and preserve defer")
    local leviState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    leviState.time.absoluteMonth = 1
    leviState.time.month = 1
    local leviIntro = NpcEventService.SelectMonthlyEvent(leviState, "gym")
    assert(leviIntro and leviIntro.id == "levi_intro", "Levi's introduction must lead the gym NPC pool")
    EffectExecutor.ApplyAll(leviIntro.choices[1].effects, leviState, NewLedger(), "test:levi_intro")
    NpcEventService.ResolveEvent(leviState, leviIntro, leviIntro.choices[1])
    local leviRelation = NpcRelationshipService.GetState(leviState, "levi")
    assert(leviRelation.introCompleted and leviRelation.trust == 5)
    assert(leviRelation.affinities.friend == 1 and leviRelation.affinities.romance == 0)
    local leviPresentation = NpcPresentationData.Get(leviState, "levi")
    local leviFullBody = NpcPresentationData.ResolveFullBody(leviPresentation, leviRelation)
    assert(leviFullBody == "image/levi_fullbody_whey_20260729070333.png",
        "Levi's full-body art must be available to the relationship detail page")
    leviState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {}, events = {},
        responseEvent = { id = "levi_intro", category = "npc", npcIds = { "levi" } },
    }
    assert(MonthlyScene.Resolve(leviState).npcScene == nil,
        "NPC full-body art must not be injected into the main monthly scene")
    for _ = 1, 3 do
        NpcRelationshipService.AddCounter(leviState, "levi", "leviization", 1)
    end
    assert(leviRelation.leviizationCount == 3
        and leviRelation.revealedFlags.auxiliary_levi_title
        and leviRelation.relationshipResult == nil,
        "joining Levi three times must unlock the auxiliary title without choosing a relationship route")
    assert(NpcEventService.SelectIntroEvent(leviState, "levi", "gym") == nil,
        "Levi's introduction must only happen once")
    local replacedPartnerState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local formerLevi = NpcRelationshipService.EnsureState(replacedPartnerState, "levi")
    formerLevi.introCompleted = true
    formerLevi.relationshipResult = "LOVER"
    local breakupText = NpcRelationshipService.RetireReplacedPartner(
        replacedPartnerState, "levi", "唐薄"
    )
    assert(breakupText and breakupText:find("仍可能", 1, true)
        and formerLevi.relationshipResult == "FORMER_LOVER"
        and formerLevi.relationshipStatus == "FORMER_LOVER"
        and formerLevi.isActive == true
        and formerLevi.permanentlyGone == false
        and NpcEncounterService.CanAppear(replacedPartnerState, "levi", "gym"),
        "replaced NPC lovers must become active former lovers without losing their original locations")
    local legacyLeviState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    legacyLeviState.npcStateMigrationVersion = 3
    legacyLeviState.npcStates = {
        jiahao_laiwei = { trust = 27, interactionCount = 3, sharedExperiences = {} },
        lin_wen = { trust = 80, interactionCount = 20, sharedExperiences = {} },
    }
    legacyLeviState.npcRelations = legacyLeviState.npcStates
    legacyLeviState.profileNpcId = "lin_wen"
    legacyLeviState.npcProfiles = { lin_wen = { name = "林稳" } }
    legacyLeviState.heardNpcIds = { "lin_wen", "levi" }
    legacyLeviState.currentLedger = {
        responseEvent = { id = "lin_old_event", eventNpcId = "lin_wen", npcIds = { "lin_wen" } },
    }
    NpcRelationshipService.MigrateLegacyState(legacyLeviState)
    assert(legacyLeviState.npcStates.jiahao_laiwei == nil
        and legacyLeviState.npcStates.levi.trust == 27
        and legacyLeviState.npcStateMigrationVersion == 7,
        "legacy Jiahao-Levi progress must migrate to the hidden-name Levi profile")
    assert(legacyLeviState.npcStates.lin_wen == nil
        and legacyLeviState.npcProfiles.lin_wen == nil
        and legacyLeviState.profileNpcId == nil
        and legacyLeviState.heardNpcIds[1] == "levi"
        and legacyLeviState.currentLedger.responseEvent == nil,
        "obsolete Lin Wen data must be purged once before her new framework story starts")
    assert(NpcData.Get("lin_wen") ~= nil,
        "Lin Wen must return to the active NPC registry")
    local currentLinSave = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    currentLinSave.npcStateMigrationVersion = 5
    local currentLinState = NpcRelationshipService.CompleteIntroduction(currentLinSave, "lin_wen")
    currentLinState.trust = 33
    currentLinSave.profileNpcId = "lin_wen"
    NpcRelationshipService.MigrateLegacyState(currentLinSave)
    assert(currentLinSave.npcStateMigrationVersion == 7
        and currentLinSave.npcStates.lin_wen.trust == 33
        and currentLinSave.profileNpcId == "lin_wen",
        "version-five saves must retain progress created by the restored Lin Wen framework")
    local legacyFormerSave = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    legacyFormerSave.npcStateMigrationVersion = 6
    local legacyFormer = NpcRelationshipService.CompleteIntroduction(legacyFormerSave, "levi")
    legacyFormer.relationshipResult = "FORMER_LOVER"
    legacyFormer.permanentlyGone = true
    legacyFormer.currentLocationIds = {}
    legacyFormer.departureLabel = "已永久离开"
    NpcRelationshipService.MigrateLegacyState(legacyFormerSave)
    assert(legacyFormerSave.npcStateMigrationVersion == 7
        and legacyFormer.relationshipStatus == "FORMER_LOVER"
        and legacyFormer.isActive == true
        and legacyFormer.permanentlyGone == false
        and legacyFormer.currentLocationIds == nil
        and legacyFormer.departureLabel == nil
        and NpcEncounterService.CanAppear(legacyFormerSave, "levi", "gym"),
        "legacy ordinary former lovers must be restored to their original encounter locations")
    local legacyScamSave = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    legacyScamSave.npcStateMigrationVersion = 6
    local legacyScam = NpcRelationshipService.CompleteIntroduction(
        legacyScamSave, "zhou_kai_dan"
    )
    legacyScam.relationshipResult = "RELATIONSHIP_ENDED"
    legacyScam.revealedFlags.romance_fraud_revealed = true
    NpcRelationshipService.MigrateLegacyState(legacyScamSave)
    assert(legacyScam.relationshipResult == "FORMER_LOVER"
        and legacyScam.relationshipStatus == "FORMER_LOVER"
        and legacyScam.isActive == false
        and legacyScam.permanentlyGone == true
        and legacyScam.exitReason == "SCAM_ENDING"
        and not NpcEncounterService.CanAppear(legacyScamSave, "zhou_kai_dan", "gym"),
        "legacy Zhou Kaidan scam endings must remain permanently inactive")
    end)()
    (function()
    assert(Definitions.FixedEvents == nil,
        "obsolete always-on fixed events must not return to the monthly pipeline")
    assert(Definitions.Locations == nil,
        "obsolete three-location definitions must not coexist with HealthLocationEngine")
    assert(#Definitions.BodyEvents == 16, "random body event pool must contain sixteen new-anomaly events")
    assert(#Definitions.BodyFollowupEvents == 3, "body event pool must contain three anomaly follow-ups")
    assert(#Definitions.SmallBodyAccidentEvents == 6,
        "small body accident pool must contain the five physical accidents and the dental event")
    assert(FindEvent(Definitions.SmallBodyAccidentEvents, "small_accident_bite"),
        "the bite accident must enter the small-accident pool")
    local expectedBodyEventIds = {
        shoulder_repetition_warning = true, shoulder_sleep_stiffness = true,
        shoulder_single_bag_load = true, shoulder_overhead_reach = true,
        knee_squat_depth_warning = true, knee_stairs_warning = true,
        knee_unstable_landing = true, knee_long_standing_leg_day = true,
        wrist_double_shift = true, wrist_pressing_angle = true,
        wrist_grocery_bags = true, wrist_fall_support = true,
        waist_after_long_sitting = true, waist_carrying_boxes = true,
        waist_bracing_lost = true, waist_bend_and_twist = true,
    }
    for _, event in ipairs(Definitions.BodyEvents) do
        assert(expectedBodyEventIds[event.id], "obsolete body event remains in pool: " .. tostring(event.id))
        expectedBodyEventIds[event.id] = nil
    end
    assert(next(expectedBodyEventIds) == nil, "the rebuilt body event pool is missing an event")
    local expectedFollowups = {
        existing_anomaly_warning = true,
        anomaly_compensation_warning = true,
        anomaly_false_recovery = true,
    }
    for _, event in ipairs(Definitions.BodyFollowupEvents) do
        assert(expectedFollowups[event.id], "obsolete anomaly follow-up remains: " .. tostring(event.id))
        expectedFollowups[event.id] = nil
    end
    assert(next(expectedFollowups) == nil)
    local accidentState = NewState()
    accidentState.time = { absoluteMonth = 5, month = 5, year = 1 }
    accidentState.liveState.energy = 18
    accidentState.activeAnomalies.waist = {
        part = "腰部", level = 2, remainingMonths = 2, diagnosed = true,
    }
    accidentState.economy = {
        balance = 500, totalEarned = 0, totalSpent = 0,
        ownedItems = {}, itemCharges = { ice_pack = 1 }, purchaseHistory = {},
        incomeSettlements = {},
    }
    local fiveKg = FindEvent(Definitions.SmallBodyAccidentEvents, "small_accident_five_kg")
    assert(SmallBodyAccidentService.IsEligible(accidentState, fiveKg, true))
    local preparedFiveKg = SmallBodyAccidentService.Prepare(accidentState, fiveKg)
    assert(preparedFiveKg.targetAnomalyId == "waist"
        and preparedFiveKg.choices[3].anomalyAdjustment.levelDelta == 2,
        "low energy must lock the accident target and increase worsening to two levels")
    preparedFiveKg.choices[3].anomalyAdjustment = {
        target = "highest", levelDelta = 1, resetMonths = 2,
    }
    local accidentLedger = NewLedger()
    assert(SmallBodyAccidentService.ResolveChoice(
        accidentState, accidentLedger, preparedFiveKg, preparedFiveKg.choices[2]
    ))
    assert(EconomySystem.ItemChargeCount(accidentState, "ice_pack") == 0,
        "the explicit ice-pack choice must consume exactly one charge")
    assert(SmallBodyAccidentService.BlockReasonForChoice(
        accidentState, preparedFiveKg.choices[2]
    ), "the ice-pack choice must be blocked after its last charge is consumed")
    local lookingDown = SmallBodyAccidentService.Prepare(
        accidentState,
        FindEvent(Definitions.SmallBodyAccidentEvents, "small_accident_looking_down")
    )
    assert(SmallBodyAccidentService.ResolveChoice(
        accidentState, accidentLedger, lookingDown, lookingDown.choices[2]
    ) and accidentLedger.bodyHighConsumptionRestrictions.waist,
        "resting after a small accident must record the target-part restriction for this month")
    preparedFiveKg.targetAnomalyId = nil
    preparedFiveKg.partId = nil
    preparedFiveKg.accidentTargetLabel = nil
    lookingDown.targetAnomalyId = nil
    lookingDown.partId = nil
    lookingDown.accidentTargetLabel = nil

    local biteState = NewState()
    biteState.time = { absoluteMonth = 4, month = 4, year = 1 }
    biteState.liveState.stress = 70
    biteState.economy = {
        balance = 500, totalEarned = 0, totalSpent = 0,
        ownedItems = {}, itemCharges = {}, purchaseHistory = {}, incomeSettlements = {},
    }
    local biteEvent = FindEvent(Definitions.SmallBodyAccidentEvents, "small_accident_bite")
    assert(SmallBodyAccidentService.IsEligible(biteState, biteEvent, true)
        and SmallBodyAccidentService.Prepare(biteState, biteEvent) == biteEvent,
        "high stress must allow the bite event even without an ordinary anomaly target")
    local biteLedger = NewLedger()
    assert(DentalConditionService.ResolveChoice(biteState, biteLedger, biteEvent.choices[2])
        and DentalConditionService.IsActive(biteState)
        and biteState.liveState.maxHealth == 95,
        "declining immediate dental care must create one persistent five-point cap penalty")
    biteState.time.absoluteMonth, biteState.time.month = 5, 5
    local stressBeforeDental = biteState.liveState.stress
    assert(DentalConditionService.AdvanceMonth(biteState, biteLedger)
        and biteState.dentalCondition.untreatedMonths == 1
        and biteState.liveState.stress == stressBeforeDental + 5,
        "untreated dental discomfort must add five stress and one untreated month exactly once")
    assert(not DentalConditionService.AdvanceMonth(biteState, biteLedger)
        and biteState.dentalCondition.untreatedMonths == 1,
        "dental monthly pressure must not settle twice in the same month")

    local originalDentalChance = DentalConditionData.Discomfort.dangerChancePercent
    DentalConditionData.Discomfort.dangerChancePercent = 0
    for month = 6, 9 do
        biteState.time.absoluteMonth, biteState.time.month = month, month
        DentalConditionService.AdvanceMonth(biteState, biteLedger)
    end
    DentalConditionData.Discomfort.dangerChancePercent = originalDentalChance
    assert(biteState.dentalCondition.untreatedMonths == 5
        and DentalConditionService.BuildPendingEvent(biteState).id == "dental_root_canal_forced",
        "untreated dental discomfort must force root-canal treatment no later than month five")
    biteState.economy.balance = 0
    local rootEvent = DentalConditionService.BuildPendingEvent(biteState)
    assert(DentalConditionService.ResolveChoice(biteState, biteLedger, rootEvent.choices[2])
        and not DentalConditionService.IsActive(biteState)
        and biteState.liveState.maxHealth == 100
        and DebtSystem.FindBySource(biteState, "dental_root_canal").totalPayable == 1020,
        "insufficient root-canal payment must create provider-paid medical debt and remove the condition")

    local dentalHospital = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    dentalHospital.time.absoluteMonth, dentalHospital.time.month = 4, 4
    dentalHospital.economy.balance = 500
    dentalHospital.currentLedger = {
        year = 1, month = 4, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    DentalConditionService.Start(dentalHospital, dentalHospital.currentLedger, "test:bite")
    HealthLocationEngine.GenerateMonth(dentalHospital, dentalHospital.currentLedger)
    local dentalLocation = FindHealthLocation(dentalHospital, "HOSPITAL")
    assert(dentalLocation.event.id == "hospital_dental_treatment"
        and HealthLocationEngine.Resolve(
            dentalHospital, "HOSPITAL", "treat_dental_discomfort"
        ) and not DentalConditionService.IsActive(dentalHospital)
        and dentalHospital.economy.balance == 300
        and dentalHospital.liveState.maxHealth == 100,
        "hospital dental treatment must cost two hundred, remove only dental discomfort, and restore capacity")

    local dentalSave = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    dentalSave.time.absoluteMonth, dentalSave.time.month = 8, 8
    DentalConditionService.Start(dentalSave, nil, "test:dental_save")
    dentalSave.dentalCondition.untreatedMonths = 3
    local dentalDto = SaveCodec.ToPersistence(dentalSave, 1)
    local restoredDental = dentalDto and SaveCodec.Restore(dentalDto) or nil
    assert(restoredDental and DentalConditionService.IsActive(restoredDental)
        and restoredDental.dentalCondition.untreatedMonths == 3
        and restoredDental.liveState.maxHealth == 95,
        "dental discomfort, untreated months, and its fixed cap penalty must survive save/load")
    assert(#BodyComboEventData.Events == 10,
        "body combo system must expose seven state events and three additional fatal-risk events")
    local comboState = NewState()
    comboState.time = { absoluteMonth = 1, month = 1, year = 1 }
    comboState.liveState = { health = 51, energy = 1, stress = 61 }
    local comboEvent = BodyComboEventEngine.Select(comboState)
    assert(comboEvent and comboEvent.id == "continue_this_month")
    assert(BodyComboEventEngine.Select(comboState) == nil,
        "a combo event must not repeat while the state remains in the same zone")
    local shutdownState = NewState()
    shutdownState.time = { absoluteMonth = 12, month = 12, year = 1 }
    shutdownState.liveState = { health = 17, energy = 1, stress = 87 }
    assert(BodyComboEventEngine.Select(shutdownState).id == "body_shutdown")
    shutdownState.time = { absoluteMonth = 13, month = 1, year = 2 }
    assert(BodyComboEventEngine.Select(shutdownState).id == "body_shutdown",
        "body shutdown must remain actionable in consecutive dangerous months")
    local healthZeroState = NewState()
    healthZeroState.time = { absoluteMonth = 2, month = 2, year = 1 }
    healthZeroState.liveState = { health = 0, energy = 0, stress = 100 }
    assert(BodyComboEventEngine.Select(healthZeroState).id == "health_zero_warning",
        "health zero must override every other body combo event")
    healthZeroState.time = { absoluteMonth = 3, month = 3, year = 1 }
    assert(BodyComboEventEngine.Select(healthZeroState).id == "health_zero_warning",
        "health-zero warning must remain actionable in consecutive months")
    local recoveredAfterStartState = NewState()
    recoveredAfterStartState.time = { absoluteMonth = 4, month = 4, year = 1 }
    recoveredAfterStartState.liveState.health = 9
    recoveredAfterStartState.healthZeroAtMonthStart = true
    assert(BodyComboEventEngine.Select(recoveredAfterStartState).id == "health_zero_warning",
        "month-start health zero must not be hidden by later automatic recovery")
    assert(BodyComboEventEngine.ResolveVisits("half", 4) == 2)
    assert(BodyComboEventEngine.ResolveVisits("planned_plus_one", 4) == 5)
    assert(Definitions.WaistBlockEvent.id == "waist_level_3_training_block")
    local chanceState = NewState()
    chanceState.time = { absoluteMonth = 1, month = 1, year = 1 }
    assert(MonthEngine.BodyEventChance(chanceState) == 10)
    chanceState.activeAnomalies.waist = { part = "腰部", level = 1, remainingMonths = 2 }
    assert(MonthEngine.BodyEventChance(chanceState) == 18)
    chanceState.activeAnomalies.shoulder = { part = "肩部", level = 1, remainingMonths = 2 }
    assert(MonthEngine.BodyEventChance(chanceState) == 26)
    BodyComboEventEngine.ApplyChanceBonus(chanceState, 15, 2)
    assert(MonthEngine.BodyEventChance(chanceState) == 30,
        "body-event probability including combo bonuses must remain capped at thirty percent")
    local reducedRiskState = NewState()
    reducedRiskState.time = { absoluteMonth = 1, month = 1, year = 1 }
    local reducedRiskLedger = NewLedger()
    reducedRiskLedger.facts = {}
    EffectExecutor.Apply({ type = "ADD_INJURY_RISK_REDUCTION_CHARGE", value = 1 },
        reducedRiskState, reducedRiskLedger, "cross_event_test")
    assert(MonthEngine.BodyEventChance(reducedRiskState) == 5,
        "a cross-event safety lesson must reduce the next body-event chance by five points")
    assert(MonthEngine.SelectBodyEventForTest(reducedRiskState, reducedRiskLedger, 6, 1) == nil
        and reducedRiskState.crossEventBonuses.injuryRiskReductionCharges == 0
        and reducedRiskLedger.injuryRiskReductionConsumed == true,
        "the one-use injury-risk reduction must be consumed by the next body-event check")
    local increasedRiskState = NewState()
    increasedRiskState.time = { absoluteMonth = 1, month = 1, year = 1 }
    local increasedRiskLedger = NewLedger()
    increasedRiskLedger.facts = {}
    EffectExecutor.Apply({ type = "ADD_INJURY_RISK_INCREASE_CHARGE", value = 1 },
        increasedRiskState, increasedRiskLedger, "cross_event_test")
    assert(MonthEngine.BodyEventChance(increasedRiskState) == 15,
        "a cross-event overload must increase the next body-event chance by five points")
    assert(MonthEngine.SelectBodyEventForTest(increasedRiskState, increasedRiskLedger, 16, 1) == nil
        and increasedRiskState.crossEventBonuses.injuryRiskIncreaseCharges == 0
        and increasedRiskLedger.injuryRiskIncreaseConsumed == true,
        "the one-use injury-risk increase must be consumed by the next body-event check")
    local depletedState = NewState()
    depletedState.liveState.energy = 10
    local depletedLedger = NewLedger()
    UnifiedState.ApplyGlobalRules(depletedState, depletedLedger, "depleted_choice", { "high_consumption" })
    assert(next(depletedState.activeAnomalies) == nil,
        "health, energy, and stress must not create a concrete body-part anomaly")

    local bodyEventState = NewState()
    bodyEventState.time = { absoluteMonth = 5, month = 5, year = 1 }
    local bodyLedger = NewLedger()
    bodyLedger.facts = {}
    assert(MonthEngine.SelectBodyEventForTest(bodyEventState, bodyLedger, 11, 1) == nil,
        "a roll above the base ten-percent chance must not create an anomaly")
    local secondLedger = NewLedger()
    secondLedger.facts = {}
    local randomBodyEvent = MonthEngine.SelectBodyEventForTest(bodyEventState, secondLedger, 10, 1)
    assert(randomBodyEvent and randomBodyEvent.category == "body")
    assert(next(bodyEventState.activeAnomalies) == nil,
        "selecting a body event must not create an anomaly before the player chooses")
    local adjustedChoice = randomBodyEvent.choices[2]
    EffectExecutor.ApplyAll(adjustedChoice.effects, bodyEventState, secondLedger, "choice:" .. adjustedChoice.id)
    assert(bodyEventState.activeAnomalies.shoulder.diagnosed == false)
    assert(BodyData.AnomalySummary(bodyEventState).state == "UNDIAGNOSED")
    local hiddenScene = MonthlyScene.Resolve(bodyEventState)
    assert(not hiddenScene.observations.characterObservation:find("肩部", 1, true),
        "scene observation must not reveal an undiagnosed body part")
    assert(hiddenScene.assets.cat == "image/ui/scene/cat-fat-black.png")
    assert(hiddenScene.observations.catObservation and hiddenScene.observationIds.cat,
        "the resident cat must expose a clickable scene observation")
    assert(MonthEngine.SelectBodyEventForTest(bodyEventState, secondLedger, 1, 2) == nil,
        "only one body-event roll is allowed per month")
    UnifiedState.DiagnoseAllAnomalies(bodyEventState)
    assert(bodyEventState.activeAnomalies.shoulder.diagnosed == true)
    assert(bodyEventState.activeAnomalies.shoulder.diagnosedMonth == 5)
    local diagnosedScene = MonthlyScene.Resolve(bodyEventState)
    assert(diagnosedScene.observations.characterObservation:find("肩部", 1, true),
        "scene observation must reveal a diagnosed body part")
    UnifiedState.ApplyAbnormalPart(bodyEventState, secondLedger, "repeat_shoulder", {
        partId = "shoulder", label = "肩部", level = 3, duration = 3,
    })
    assert(bodyEventState.activeAnomalies.shoulder.level == 3)
    assert(bodyEventState.activeAnomalies.shoulder.remainingMonths == 3)
    assert(bodyEventState.activeAnomalies.shoulder.diagnosed == true,
        "a diagnosed body part must remain diagnosed when the same part is affected again")

    local dangerousState = NewState()
    dangerousState.time = { absoluteMonth = 6, month = 6, year = 1 }
    dangerousState.liveState.energy = 18
    local dangerousLedger = NewLedger()
    dangerousLedger.facts = {}
    local dangerousEvent = MonthEngine.SelectBodyEventForTest(dangerousState, dangerousLedger, 10, 1)
    local dangerousChoice = dangerousEvent.choices[3]
    EffectExecutor.ApplyAll(dangerousChoice.effects, dangerousState, dangerousLedger, "choice:" .. dangerousChoice.id)
    UnifiedState.ApplyGlobalRules(dangerousState, dangerousLedger, "choice:" .. dangerousChoice.id, dangerousChoice.tags)
    assert(dangerousState.activeAnomalies.shoulder.level == 3,
        "a level-two anomaly must become level three after low-energy high consumption")

    local cooldownState = NewState()
    cooldownState.time = { absoluteMonth = 5, month = 5, year = 1 }
    cooldownState.history = {
        { year = 1, month = 4, responseEvent = { id = "shoulder_repetition_warning", partId = "shoulder" } },
    }
    local cooldownLedger = NewLedger()
    cooldownLedger.facts = {}
    local cooledEvent = MonthEngine.SelectBodyEventForTest(cooldownState, cooldownLedger, 10, 1)
    assert(cooledEvent.partId ~= "shoulder", "the same body part must cool down for two months")

    local forcedState = NewState()
    forcedState.time = { absoluteMonth = 8, month = 8, year = 1 }
    forcedState.activeAnomalies.waist = {
        part = "腰部", level = 3, remainingMonths = 2, diagnosed = false,
    }
    local forcedLedger = NewLedger()
    forcedLedger.facts = {}
    local forcedEvent = MonthEngine.SelectForcedTrainingEventForTest(forcedState, forcedLedger)
    assert(forcedEvent.id == "waist_level_3_training_block",
        "waist level three must bypass the random roll and force a training block event")

    local hospitalState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    hospitalState.economy.balance = 500
    hospitalState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 6, maximum = 9 },
    }
    HealthLocationEngine.GenerateMonth(hospitalState, hospitalState.currentLedger)
    assert(FindHealthLocation(hospitalState, "HOSPITAL").event.id == "hospital_clear")
    UnifiedState.ApplyAbnormalPart(hospitalState, hospitalState.currentLedger, "test_anomaly", {
        partId = "knee", label = "膝部", level = 2, duration = 2,
    })
    hospitalState.currentLedger.healthLocations = nil
    HealthLocationEngine.GenerateMonth(hospitalState, hospitalState.currentLedger)
    local unknownHospitalChoice = FindHealthLocation(hospitalState, "HOSPITAL").event.choices[1]
    assert(unknownHospitalChoice.text == "检查并处理身体异常"
        and not unknownHospitalChoice.direction:find("膝部", 1, true),
        "hospital must not reveal an undiagnosed body part")
    local hospitalLive = UnifiedState.Ensure(hospitalState)
    local beforeDiagnosis = {
        health = hospitalLive.health, energy = hospitalLive.energy, stress = hospitalLive.stress,
    }
    local balanceBeforeDiagnosis = EconomySystem.Balance(hospitalState)
    assert(HealthLocationEngine.Resolve(hospitalState, "HOSPITAL", "diagnose_anomalies"),
        "hospital diagnosis must refresh a stale monthly hospital event")
    assert(hospitalState.activeAnomalies.knee.diagnosed == true)
    assert(hospitalState.bodyAnomalyDiagnosisRecorded == true
        and TrainingLocationService.GetState(hospitalState, "rehab_room").status
            == "UNLOCKED"
        and hospitalState.currentLedger.trainingLocationEvents.rehab_room,
        "hospital diagnosis must immediately unlock and initialize rehabilitation")
    assert(EconomySystem.Balance(hospitalState) == balanceBeforeDiagnosis - 200,
        "hospital treatment with an anomaly must cost 200")
    assert(hospitalLive.health == math.min(100, beforeDiagnosis.health + 35),
        "hospital treatment must restore 35 health")
    assert(hospitalState.activeAnomalies.knee.level == 1,
        "hospital treatment must reduce one random anomaly by one level")
    assert(hospitalState.currentLedger.healthLocationHandledId == "HOSPITAL",
        "hospital diagnosis must consume the monthly health-scene action")
    assert(hospitalState.currentLedger.serviceLocationHandledIds.HOSPITAL,
        "hospital diagnosis must also prevent repeated hospital checks this month")
    assert(FindHealthLocation(hospitalState, "LOAD").locked,
        "hospital diagnosis must lock the unselected monthly health scenes")
    assert(hospitalLive.energy == beforeDiagnosis.energy
        and hospitalLive.stress == beforeDiagnosis.stress,
        "hospital treatment must not silently change energy or stress")

    local healthyHospitalState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        bodyProfile = { health = 40, energy = 60, stress = 40 },
    })
    healthyHospitalState.economy.balance = 500
    healthyHospitalState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    HealthLocationEngine.GenerateMonth(healthyHospitalState, healthyHospitalState.currentLedger)
    local healthyHospitalResult = HealthLocationEngine.Resolve(
        healthyHospitalState, "HOSPITAL", "confirm_healthy"
    )
    assert(healthyHospitalResult)
    assert(EconomySystem.Balance(healthyHospitalState) == 400,
        "hospital recovery without an anomaly must cost 100")
    assert(healthyHospitalState.liveState.health == 75,
        "hospital recovery without an anomaly must restore 35 health")
    assert(healthyHospitalState.currentLedger.healthLocationHandledId == "HOSPITAL")
    assert(healthyHospitalState.rehabRoomReferralRecorded == true
        and TrainingLocationService.GetState(healthyHospitalState, "rehab_room").status
            == "UNLOCKED"
        and healthyHospitalState.currentLedger.trainingLocationEvents.rehab_room,
        "the first completed hospital visit must unlock rehabilitation without a diagnosis")
    assert(healthyHospitalResult.text[3]
        == "医生告诉你，有个特殊的地方可以给你松松筋骨，但是也走不了医保。",
        "the first hospital result must explain the rehabilitation referral")

    local multipleAnomalyState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        bodyProfile = { health = 45, energy = 55, stress = 50 },
    })
    multipleAnomalyState.economy.balance = 500
    multipleAnomalyState.activeAnomalies = {
        knee = { part = "膝部", level = 2, remainingMonths = 2, diagnosed = true },
        shoulder = { part = "肩部", level = 3, remainingMonths = 2, diagnosed = true },
    }
    multipleAnomalyState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 4, maximum = 7 },
    }
    HealthLocationEngine.GenerateMonth(multipleAnomalyState, multipleAnomalyState.currentLedger)
    local multipleAnomalyHospital = FindHealthLocation(multipleAnomalyState, "HOSPITAL")
    local namedTreatmentChoices = {}
    for _, choice in ipairs(multipleAnomalyHospital.event.choices) do
        namedTreatmentChoices[choice.id] = choice
    end
    assert(namedTreatmentChoices.treat_anomaly_knee
        and namedTreatmentChoices.treat_anomaly_knee.text == "处理【膝部异常 Lv.2】"
        and namedTreatmentChoices.treat_anomaly_shoulder
        and namedTreatmentChoices.treat_anomaly_shoulder.text == "处理【肩部异常 Lv.3】",
        "hospital must provide one explicit option for each known treatable anomaly")
    local totalLevelsBefore = multipleAnomalyState.activeAnomalies.knee.level
        + multipleAnomalyState.activeAnomalies.shoulder.level
    assert(HealthLocationEngine.Resolve(
        multipleAnomalyState, "HOSPITAL", "treat_anomaly_knee"
    ))
    assert(multipleAnomalyState.activeAnomalies.knee.level == 1
        and multipleAnomalyState.activeAnomalies.shoulder.level == 3,
        "the selected known anomaly, rather than a random one, must be treated")
    local totalLevelsAfter = 0
    for _, activeAnomaly in pairs(multipleAnomalyState.activeAnomalies) do
        totalLevelsAfter = totalLevelsAfter + activeAnomaly.level
    end
    assert(totalLevelsAfter == totalLevelsBefore - 1,
        "a hospital visit with multiple anomalies must reduce exactly one random level")

    local zeroEnergyTrainingState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    zeroEnergyTrainingState.liveState.energy = 0
    zeroEnergyTrainingState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 6, maximum = 9 },
    }
    TrainingLocationService.Unlock(zeroEnergyTrainingState, "crossfit_box", "test")
    HealthLocationEngine.GenerateMonth(
        zeroEnergyTrainingState, zeroEnergyTrainingState.currentLedger
    )
    local zeroEnergyHealthBefore = zeroEnergyTrainingState.liveState.health
    HealthLocationEngine.ResolveTrainingLocation(
        zeroEnergyTrainingState, "crossfit_box", "crossfit_wod"
    )
    assert(zeroEnergyTrainingState.activeIllness
        and zeroEnergyTrainingState.activeIllness.id == "zero_energy_illness",
        "handling a real training-location event at zero energy must create an illness")
    assert(zeroEnergyTrainingState.currentLedger.illnessTriggered == true)
    assert(MonthlyScene.ResolveCharacterState(zeroEnergyTrainingState) == "sick")
    local healthAfterFirstIllness = zeroEnergyTrainingState.liveState.health
    UnifiedState.ApplyIllness(
        zeroEnergyTrainingState,
        zeroEnergyTrainingState.currentLedger,
        "month_training:zero_energy"
    )
    assert(zeroEnergyTrainingState.liveState.health == healthAfterFirstIllness,
        "the same zero-energy training month must not charge illness damage twice")
    assert(healthAfterFirstIllness < zeroEnergyHealthBefore + 6,
        "zero-energy location activity must leave a real health cost")

    local illnessHospitalState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    illnessHospitalState.economy.balance = 500
    illnessHospitalState.activeIllness = {
        id = "zero_energy_illness", label = "急性透支", remainingMonths = 2,
    }
    illnessHospitalState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 6, maximum = 9 },
    }
    local illnessLocations = HealthLocationEngine.GenerateMonth(
        illnessHospitalState, illnessHospitalState.currentLedger
    )
    assert(FindHealthLocation(illnessHospitalState, "HOSPITAL").event.id
        == "hospital_illness_treatment")
    assert(FindHealthLocation(illnessHospitalState, "HOSPITAL").event.choices[1].text
        == "处理【急性透支】",
        "hospital treatment must name the known acute illness")
    local illnessHealthBefore = illnessHospitalState.liveState.health
    assert(HealthLocationEngine.Resolve(
        illnessHospitalState, "HOSPITAL", "treat_acute_illness"
    ))
    assert(illnessHospitalState.activeIllness == nil,
        "the permanent hospital must be able to treat acute exhaustion")
    assert(illnessHospitalState.liveState.health == math.min(100, illnessHealthBefore + 35)
        and EconomySystem.Balance(illnessHospitalState) == 300,
        "acute illness treatment must restore 35 health and cost 200")
    end)()

    (function()
    local gameOverState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        playerName = "小满",
        identityId = "student", specializationId = "graduate_student",
        bodyProfile = { health = 0, energy = 20, stress = 80 },
    })
    gameOverState.activeAnomalies.waist = {
        part = "腰部", level = 3, remainingMonths = 2, diagnosed = true,
    }
    MonthEngine.PrepareMonth(gameOverState)
    assert(gameOverState.currentLedger.responseEvent.id == "health_zero_warning",
        "health-zero warning must outrank forced injury and ordinary monthly events")
    assert(gameOverState.currentLedger.responseEvent.source == "body"
        and gameOverState.currentLedger.responseEvent.handlingPriority == "forced",
        "fatal body events must combine a body source with forced handling")
    assert(MonthEngine.ResolveMonth(gameOverState, "health_zero_keep_training"))
    assert(gameOverState.phase == "GAME_OVER")
    assert(gameOverState.currentYearReport and gameOverState.currentYearReport.isGameOver == true)
    assert(gameOverState.currentYearReport.endReason == "health_zero_continue_training")
    assert(gameOverState.currentYearReport.verdictTitle == "你把自己练成了一次性耗材")
    assert(gameOverState.currentYearReport.finalResultTitle == "再去你会死")
    assert(#gameOverState.currentYearReport.replayItems >= 3
        and #gameOverState.currentYearReport.replayItems <= 5)
    assert(gameOverState.currentYearReport.reportVersion == 2
        and gameOverState.currentYearReport.totalMonths == 1
        and gameOverState.currentYearReport.finalBodyState.health == 0
        and #gameOverState.currentYearReport.legacyRecords >= 1,
        "game-over reports must expose the complete terminal-report presentation model")
    assert(#gameOverState.currentYearReport.historyRecords == 1
        and gameOverState.currentYearReport.historyRecords[1].gameOver == true)
    assert(gameOverState.currentYearReport.relatedNpcCount == 0)
    assert(#gameOverState.currentYearReport.npcComments == 0)
    assert(gameOverState.currentYearReport.playerName == "小满")
    local rebuiltGameOver = GameOverResult.Build(
        gameOverState, gameOverState.currentLedger, "health_zero_continue_training"
    )
    assert(#rebuiltGameOver.npcComments == 0,
        "game-over reports must not invent NPC comments while NPC events are disabled")
    assert(gameOverState.currentLedger.gameOver == true)
    assert(gameOverState.currentLedger.training == nil,
        "game over must bypass ordinary training simulation")
    assert(#gameOverState.history == 1 and gameOverState.history[1] == gameOverState.currentLedger)

    local healthZeroRestState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        bodyProfile = { health = 0, energy = 0, stress = 90 },
    })
    MonthEngine.PrepareMonth(healthZeroRestState)
    assert(MonthEngine.ResolveMonth(healthZeroRestState, "health_zero_stop"))
    assert(healthZeroRestState.phase == "MONTH_RESULT")
    assert(healthZeroRestState.currentLedger.training.actualVisits == 0)
    assert(healthZeroRestState.activeIllness == nil,
        "choosing emergency rest at zero health and energy must not create an illness")

    local forcedHospitalState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        bodyProfile = { health = 0, energy = 20, stress = 80 },
    })
    forcedHospitalState.economy.balance = 99
    MonthEngine.PrepareMonth(forcedHospitalState)
    assert(not MonthEngine.ResolveMonth(forcedHospitalState, "health_zero_hospital")
        and EconomySystem.Balance(forcedHospitalState) == 99
        and forcedHospitalState.phase == "MONTH_ACTIVE",
        "forced-event hospital choices must be unavailable below one hundred live money")
    forcedHospitalState.economy.balance = 100
    assert(MonthEngine.ResolveMonth(forcedHospitalState, "health_zero_hospital")
        and EconomySystem.Balance(forcedHospitalState) == 0
        and forcedHospitalState.liveState.health == 35
        and forcedHospitalState.currentLedger.training.actualVisits == 0,
        "forced-event hospital choices must charge one hundred, restore 35 health, and stop training")
    local noNpcGameOver = GameOverResult.Build(
        healthZeroRestState, healthZeroRestState.currentLedger, "health_zero_continue_training"
    )
    assert(noNpcGameOver.relatedNpcCount == 0 and #noNpcGameOver.npcComments == 0,
        "game-over results must not invent comments from NPCs the player never met")

    local jingTaiConfig = NpcData.Get("jing_tai")
    assert(jingTaiConfig and jingTaiConfig.name == "静态"
        and jingTaiConfig.number == "NPC-000",
        "Jing Tai must use the existing display name and the special NPC-000 archive number")
    assert(jingTaiConfig.category == "system" and #jingTaiConfig.homeLocations == 0,
        "Jing Tai must stay outside ordinary location and introduction pools")
    assert(jingTaiConfig.romanceAvailable == false
        and jingTaiConfig.friendshipAvailable == false
        and jingTaiConfig.hideRelationshipTrack == true,
        "Jing Tai must use the special relationship presentation without ordinary branches")
    assert(#JingTaiEventData.Events == 19,
        "Jing Tai must expose the opening foreshadow, staged line, body-agent events, Hyrox, and cross events")
    local jingTaiEventIds = {}
    local jingTaiSystemEventCount = 0
    local jingTaiCrossEventCount = 0
    for _, event in ipairs(JingTaiEventData.Events) do
        assert(not jingTaiEventIds[event.id],
            "Jing Tai event IDs must remain unique")
        jingTaiEventIds[event.id] = true
        if event.systemTriggered == true then jingTaiSystemEventCount = jingTaiSystemEventCount + 1 end
        if event.type == "CROSS" then jingTaiCrossEventCount = jingTaiCrossEventCount + 1 end
    end
    assert(jingTaiSystemEventCount == 10 and jingTaiCrossEventCount == 9,
        "Jing Tai must expose the opening foreshadow, staged content, and nine cross events")
    local requiredSpecialLocationContent = {
        swimming_pool = { featured = 1, cross = 2, repeatable = 1 },
        crossfit_box = { featured = 1, cross = 2, repeatable = 1 },
        hyrox_point = { featured = 1, cross = 2, repeatable = 1 },
        rehab_room = { featured = 0, cross = 4, repeatable = 1 },
        hiking_route = { featured = 1, cross = 3, repeatable = 1 },
    }
    for locationId, expected in pairs(requiredSpecialLocationContent) do
        local actual = { featured = 0, cross = 0, repeatable = 0 }
        for _, event in ipairs(NpcEventData.Events) do
            if event.trigger == "LOCATION_VISIT" and event.locationId == locationId then
                if event.venueFeaturedEvent then actual.featured = actual.featured + 1 end
                if event.type == "CROSS" then actual.cross = actual.cross + 1 end
                if event.repeatable then actual.repeatable = actual.repeatable + 1 end
            end
        end
        assert(actual.featured >= expected.featured and actual.cross >= expected.cross
            and actual.repeatable >= expected.repeatable,
            "every special location must contain featured NPC, CROSS, and repeat pools: "
                .. locationId)
    end

    local expectedCrossParticipants = {
        aruo_cross_not_juice = { "a_ruo", "hao_tiantian" },
        aruo_cross_public_fridge = { "a_ruo", "lu_si" },
        aruo_cross_precise_growth = { "a_ruo", "tang_bo" },
        aruo_cross_asking_for_friend = { "a_ruo", "levi" },
        hao_cross_photo_direction = { "hao_tiantian", "kun_kun" },
        hao_cross_mirror_sovereignty = { "hao_tiantian", "tang_bo" },
        hao_cross_epic_weight = { "hao_tiantian", "levi" },
        lusi_cross_voice_is_load = { "lu_si", "levi" },
        lusi_cross_knowledge_system = { "lu_si", "kun_kun" },
        zhou_cross_aruo_success_case = { "zhou_kai_dan", "a_ruo" },
        zhou_cross_hao_leaving_abroad = { "zhou_kai_dan", "hao_tiantian" },
        zhou_cross_lusi_emotion_course = { "zhou_kai_dan", "lu_si" },
        zhou_cross_free_assessment_end = { "zhou_kai_dan", "levi" },
        zhou_cross_thin_lead = { "zhou_kai_dan", "tang_bo" },
        zhou_cross_influencer_rate = { "zhou_kai_dan", "kun_kun" },
        zhou_cross_package_not_fracture = { "zhou_kai_dan", "tang_bo", "bi_yi" },
        zhou_cross_unconvertible = { "zhou_kai_dan", "lin_wen" },
        jing_tai_unlock_hyrox = { "jing_tai", "bi_yi", "lu_si", "hao_tiantian" },
        jing_cross_ed_fairy = { "jing_tai", "hao_tiantian", "lu_si" },
        jing_cross_cycling_judgment = { "jing_tai", "bi_yi", "levi" },
        jing_cross_drug_joke_real = { "jing_tai", "bi_yi", "a_ruo" },
        jing_cross_cold_handsome_invalid = { "jing_tai", "kun_kun", "tang_bo" },
        jing_cross_same_beginner_coach = { "jing_tai", "lin_wen" },
        jing_cross_first_aid_holder = { "jing_tai", "zhou_kai_dan", "levi" },
        jing_cross_buys_card = { "jing_tai", "zhou_kai_dan" },
        biyi_cross_nobody_agrees = { "bi_yi", "kun_kun", "a_ruo" },
        jing_cross_designer_after_work = { "jing_tai", "lu_si", "tang_bo" },
        swim_cross_fairies_water = { "jing_tai", "hao_tiantian", "lu_si" },
        swim_cross_no_beauty = { "jing_tai", "tang_bo" },
        crossfit_cross_voice = { "levi", "kun_kun" },
        crossfit_cross_timer = { "levi", "zhou_kai_dan" },
        hyrox_cross_sled_fairies = { "jing_tai", "hao_tiantian", "lu_si" },
        hyrox_cross_parallel_not_favor = { "jing_tai", "bi_yi" },
        rehab_cross_denial = { "tang_bo", "levi" },
        rehab_cross_empty_bar = { "levi", "kun_kun" },
        rehab_cross_no_compensation = { "tang_bo", "zhou_kai_dan" },
        rehab_cross_recovery_not_regression = { "lin_wen", "kun_kun" },
        hike_cross_no_mirror = { "lin_wen", "tang_bo" },
        hike_cross_route_plan = { "lin_wen", "jing_tai", "bi_yi" },
        hike_cross_more_than_gym = { "lin_wen", "jing_tai" },
    }
    for eventId, expectedParticipants in pairs(expectedCrossParticipants) do
        local crossEvent = FindEvent(NpcEventData.Events, eventId)
        assert(crossEvent and crossEvent.type == "CROSS"
            and crossEvent.participants == crossEvent.npcIds
            and #crossEvent.npcIds == #expectedParticipants,
            "cross event must register every real participant: " .. eventId)
        for index, npcId in ipairs(expectedParticipants) do
            assert(crossEvent.npcIds[index] == npcId,
                "cross event participant order mismatch: " .. eventId)
        end
    end

    (function()
    local event = FindEvent(NpcEventData.Events, "jing_cross_cold_handsome_invalid")
    assert(event and #event.choices == 3,
        "the cold-handsome cross event must expose all three decisions")
    for _, choice in ipairs(event.choices) do
        local state = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
        for _, npcId in ipairs(event.npcIds or {}) do
            NpcRelationshipService.CompleteIntroduction(state, npcId)
        end
        assert(MonthEngine.PrepareMonth(state))
        -- Reproduce a late-life mobile save without duplicating that complete
        -- state. The submit path must remain valid with hundreds of ledgers.
        state.history = {}
        for absoluteMonth = 1, 320 do
            table.insert(state.history, {
                absoluteMonth = absoluteMonth,
                year = math.floor((absoluteMonth - 1) / 12) + 1,
                month = ((absoluteMonth - 1) % 12) + 1,
                events = {},
                facts = {},
            })
        end
        state.currentLedger.responseEvent = event
        assert(MonthEngine.ResolveMonth(state, choice.id)
            and state.phase == "MONTH_RESULT"
            and state.currentLedger.selectedChoiceId == choice.id,
            "every cold-handsome choice must resolve on a long-history state: " .. choice.id)
        local snapshot = state.currentLedger.eventResultSnapshot
        assert(snapshot and type(snapshot.resultText) == "table"
            and type(snapshot.resultText[1]) == "string",
            "cold-handsome results must remain renderable after settlement: " .. choice.id)
    end
    end)()

    (function()
    local liveValue = 1
    local committed = false
    local rolledBack = false
    local finished = false
    local result, failure = StateTransaction.Run({
        resolve = function()
            liveValue = 2
            return true
        end,
        render = function()
            error("forced result-page failure")
        end,
        commit = function()
            committed = true
            return true
        end,
        finish = function()
            finished = true
        end,
        rollback = function()
            liveValue = 1
            rolledBack = true
        end,
    })
    assert(result == false and failure:find("forced result-page failure", 1, true)
        and liveValue == 1 and rolledBack and finished and not committed,
        "a failed result render must restore the committed state before any save")
    assert(not StateTransaction.ChoiceNeedsDeathCheckpoint({})
        and StateTransaction.ChoiceNeedsDeathCheckpoint({ gameOver = true }),
        "only explicitly fatal decisions may clone a death checkpoint")
    assert(type(GameEntryLoadingPage.BuildFailure) == "function",
        "entry render failures must have a recoverable page instead of a line-only screen")
    assert(ResultValueFormatter.Signed(2) == "+2"
        and ResultValueFormatter.Signed(0.5) == "+0.5"
        and ResultValueFormatter.Signed(-1.5) == "-1.5",
        "result pages must safely format fractional automatic-event deltas")
    end)()
    local firstBatchCrossIds = {
        "aruo_cross_not_juice",
        "aruo_cross_public_fridge",
        "aruo_cross_precise_growth",
        "aruo_cross_asking_for_friend",
        "hao_cross_photo_direction",
        "hao_cross_mirror_sovereignty",
        "zhou_cross_aruo_success_case",
        "zhou_cross_hao_leaving_abroad",
    }
    for _, eventId in ipairs(firstBatchCrossIds) do
        local event = FindEvent(NpcEventData.Events, eventId)
        assert(event and event.locationIds[1] == "gym"
            and event.handlingPriority == "normal"
            and event.occupiesMajorSlot == false
            and #event.choices == 3,
            "first-batch gym cross events must remain lightweight three-choice interactions: "
                .. eventId)
        assert(#(event.conditions.requiredIntroducedNpcIds or {}) == #event.npcIds
            and #(event.conditions.requiredAvailableNpcIds or {}) == #event.npcIds,
            "first-batch cross events must require every participant to be unlocked and available: "
                .. eventId)
    end
    for _, eventId in ipairs({
        "zhou_cross_aruo_success_case",
        "zhou_cross_hao_leaving_abroad",
    }) do
        local event = FindEvent(NpcEventData.Events, eventId)
        assert(event.conditions.excludedFlags.romance_route_closed == true,
            "Zhou Kaidan cross events must stop after the romance scam route closes: " .. eventId)
    end
    local haoLeavingCross = FindEvent(NpcEventData.Events, "zhou_cross_hao_leaving_abroad")
    assert(haoLeavingCross.conditions.requiredGlobalEvents[1] == "hao_luggage_limit",
        "Hao Tiantian's leaving-abroad cross event must wait until his luggage stage")
    local secondBatchCrossIds = {
        "hao_cross_epic_weight",
        "lusi_cross_voice_is_load",
        "lusi_cross_knowledge_system",
        "zhou_cross_lusi_emotion_course",
    }
    for _, eventId in ipairs(secondBatchCrossIds) do
        local event = FindEvent(NpcEventData.Events, eventId)
        assert(event and event.locationIds[1] == "gym"
            and event.handlingPriority == "normal"
            and event.occupiesMajorSlot == false
            and #event.choices == 3,
            "second-batch gym cross events must remain lightweight three-choice interactions: "
                .. eventId)
        assert(#(event.conditions.requiredIntroducedNpcIds or {}) == #event.npcIds
            and #(event.conditions.requiredAvailableNpcIds or {}) == #event.npcIds,
            "second-batch cross events must require every participant to be unlocked and available: "
                .. eventId)
    end
    local lusiEmotionCross = FindEvent(NpcEventData.Events, "zhou_cross_lusi_emotion_course")
    assert(lusiEmotionCross.conditions.excludedFlags.romance_route_closed == true,
        "Zhou Kaidan's emotion-course cross event must stop after the scam route closes")
    local cyclingJudgment = FindEvent(NpcEventData.Events, "jing_cross_cycling_judgment")
    assert(cyclingJudgment.trigger == "LOCATION_VISIT"
        and cyclingJudgment.locationId == "cycling_route"
        and cyclingJudgment.eventType == "NPC_STORY",
        "the cycling judgment cross event must only be dispatched by a cycling-route visit")
    local hyroxCross = FindEvent(NpcEventData.Events, "jing_tai_unlock_hyrox")
    local hyroxUnlockChoiceCount = 0
    for _, choice in ipairs(hyroxCross.choices or {}) do
        for _, effect in ipairs(choice.effects or {}) do
            if effect.type == "UNLOCK_TRAINING_LOCATION" and effect.value == "hyrox_point" then
                hyroxUnlockChoiceCount = hyroxUnlockChoiceCount + 1
            end
        end
    end
    assert(hyroxUnlockChoiceCount == 2,
        "two Hyrox cross-event choices must genuinely unlock the training location")
    local revealEvent = FindEvent(NpcEventData.Events, "hao_jing_tai_reveal")
    local departureEvent = FindEvent(NpcEventData.Events, "hao_departure")
    assert(revealEvent and departureEvent,
        "Hao Tiantian must nominate Jing Tai through the overseas friendship video")
    assert(departureEvent.conditions.requiredEvents[1] == "hao_last_epic_leg_day"
        and revealEvent.conditions.requiredEvents[1] == "hao_departure"
        and revealEvent.ignoreLocationAvailability == true,
        "Hao Tiantian must leave first and then reveal Jing Tai through a remote event")

    local jingTaiIntroState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    jingTaiIntroState.npcCompletedEvents.hao_departure = true
    jingTaiIntroState.npcCompletedEvents.hao_jing_tai_reveal = true
    jingTaiIntroState.history = {
        {
            year = 1,
            month = 12,
            selectedChoiceId = "hao_depart_fairy",
            responseEvent = { id = "hao_departure" },
        },
    }
    jingTaiIntroState.time.absoluteMonth = 13
    jingTaiIntroState.time.year = 2
    jingTaiIntroState.time.month = 1
    assert(NpcEventService.SelectSystemEvent(jingTaiIntroState) == nil,
        "Jing Tai must not appear during the first complete month after Hao Tiantian leaves")
    jingTaiIntroState.time.absoluteMonth = 14
    jingTaiIntroState.time.month = 2
    local dueJingTaiIntro = NpcEventService.SelectSystemEvent(jingTaiIntroState)
    assert(dueJingTaiIntro and dueJingTaiIntro.id == "jing_tai_intro_missing_button",
        "Jing Tai must formally appear two months after Hao Tiantian's departure")

    (function()
    local GymObservationData = require("data.GymObservationData")
    assert(#GymObservationData.Entries == 29,
        "the gym observation pool must contain all supplied absurd NPC lines and the cat line")
    local observationIds = {}
    local emptyObservationState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    for _, entry in ipairs(GymObservationData.Entries) do
        assert(not observationIds[entry.id], "gym observation IDs must remain unique")
        observationIds[entry.id] = true
        local eligibleWithoutNpc = MonthlyScene.GymObservationEligible(
            emptyObservationState, entry
        )
        assert(eligibleWithoutNpc == (#entry.npcIds == 0),
            "NPC gym observations must stay hidden until every participant is introduced: "
                .. entry.id)
    end

    local catObservation = MonthlyScene.ResolveGymObservation(emptyObservationState)
    assert(catObservation and catObservation.id == "cat_between_sets"
        and not MonthlyScene.BuildGymObservationText(catObservation):find("<link", 1, true),
        "the cat line must be the only available gym observation before meeting NPCs")

    NpcRelationshipService.CompleteIntroduction(emptyObservationState, "tang_bo")
    local tangKunObservation = nil
    for _, entry in ipairs(GymObservationData.Entries) do
        if entry.id == "tang_waits_for_kun" then tangKunObservation = entry break end
    end
    assert(tangKunObservation
        and not MonthlyScene.GymObservationEligible(emptyObservationState, tangKunObservation),
        "cross observations must not appear when only one participant is introduced")
    NpcRelationshipService.CompleteIntroduction(emptyObservationState, "kun_kun")
    assert(MonthlyScene.GymObservationEligible(emptyObservationState, tangKunObservation),
        "cross observations must unlock once every participant is introduced")

    for _, npcId in ipairs(NpcData.Order) do
        NpcRelationshipService.CompleteIntroduction(emptyObservationState, npcId)
    end
    for _, entry in ipairs(GymObservationData.Entries) do
        assert(MonthlyScene.GymObservationEligible(emptyObservationState, entry),
            "every supplied observation must become available after its NPCs are introduced")
        local linked = MonthlyScene.BuildGymObservationText(entry)
        for _, npcId in ipairs(entry.npcIds) do
            local npc = NpcData.Get(npcId)
            assert(linked:find('<link url="npc:' .. npcId .. '">' .. npc.name .. '</link>', 1, true),
                "every participant name must be an orange relationship-page link: " .. entry.id)
        end
    end
    end)()

    (function()
    local bodyAgentEvent = FindEvent(JingTaiEventData.Events, "jing_tai_body_agent_meeting")
    local bodyAgentEcho = FindEvent(JingTaiEventData.Events, "jing_tai_body_agent_echo")
    assert(bodyAgentEvent and bodyAgentEvent.chancePercent == 15
        and bodyAgentEvent.conditions.minTrust == 15
        and bodyAgentEvent.conditions.minInteractions == 3
        and bodyAgentEvent.conditions.requiredBodyAgentGuideCompleted == true,
        "the body-agent meeting must be a one-time low-probability familiar-stage event")
    assert(bodyAgentEcho and bodyAgentEcho.repeatable == true
        and bodyAgentEcho.cooldownMonths == 6
        and bodyAgentEcho.schedulerManagedPending == false,
        "only Jing Tai's small thought-reading follow-up may repeat without stale scheduling")

    local bodyAgentState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    bodyAgentState.sceneObservationProgress.tutorialCompleted = false
    bodyAgentState.sceneObservationProgress.tutorialGuideCompleted = nil
    NpcRelationshipService.CompleteIntroduction(bodyAgentState, "jing_tai")
    local bodyAgentNpcState = NpcRelationshipService.EnsureState(bodyAgentState, "jing_tai")
    NpcRelationshipService.SetTrust(bodyAgentState, "jing_tai", 15)
    bodyAgentNpcState.interactionCount = 2
    for _, event in ipairs(JingTaiEventData.Events) do
        if event.systemTriggered == true
            and event.id ~= bodyAgentEvent.id and event.id ~= bodyAgentEcho.id then
            bodyAgentState.npcCompletedEvents[event.id] = true
            bodyAgentNpcState.completedEvents[event.id] = true
        end
    end
    assert(BodyAgentService.HasCompletedGuide(bodyAgentState),
        "removed tutorial fields must not block body-agent-aware content in old saves")
    for month = 1, 36 do
        bodyAgentState.time.absoluteMonth = month
        bodyAgentState.time.year = math.floor((month - 1) / 12) + 1
        bodyAgentState.time.month = ((month - 1) % 12) + 1
        local selected = NpcEventService.SelectSystemEvent(bodyAgentState)
        assert(not selected or selected.id ~= bodyAgentEvent.id,
            "Jing Tai must reach at least three interactions before reading the body agent")
    end

    bodyAgentNpcState.interactionCount = 3
    local bodyAgentTriggerMonth = nil
    for month = 1, 120 do
        bodyAgentState.time.absoluteMonth = month
        bodyAgentState.time.year = math.floor((month - 1) / 12) + 1
        bodyAgentState.time.month = ((month - 1) % 12) + 1
        local firstSelection = NpcEventService.SelectSystemEvent(bodyAgentState)
        local secondSelection = NpcEventService.SelectSystemEvent(bodyAgentState)
        assert((firstSelection and firstSelection.id) == (secondSelection and secondSelection.id),
            "one-time event chance must remain stable across repeated scheduling in one month")
        if firstSelection and firstSelection.id == bodyAgentEvent.id then
            bodyAgentTriggerMonth = month
            break
        end
    end
    assert(bodyAgentTriggerMonth,
        "the low-probability body-agent event must eventually become eligible")
    local bodyAgentLedger = NewLedger()
    bodyAgentLedger.month = bodyAgentState.time.month
    assert(EffectExecutor.ApplyAll(
        bodyAgentEvent.choices[3].effects,
        bodyAgentState,
        bodyAgentLedger,
        "test:jing_tai_body_agent"
    ))
    NpcEventService.ResolveEvent(bodyAgentState, bodyAgentEvent, bodyAgentEvent.choices[3])
    assert(BodyAgentService.GetMonthlyExpression(bodyAgentState) == "BLACK_FACE"
        and BodyAgentService.CanReadThoughts(bodyAgentState, "jing_tai")
        and not BodyAgentService.CanReadThoughts(bodyAgentState, "levi"),
        "the black face must last for this month and thought reading must remain exclusive to Jing Tai")
    local blackFaceScene = MonthlyScene.Resolve(bodyAgentState)
    assert(blackFaceScene.characterExpression == "BLACK_FACE"
        and blackFaceScene.observations.characterObservation:find("黑脸", 1, true),
        "the monthly body-agent scene must immediately display the black-face result")
    bodyAgentState.time.absoluteMonth = bodyAgentTriggerMonth + 1
    bodyAgentState.time.month = (bodyAgentState.time.month % 12) + 1
    assert(BodyAgentService.GetMonthlyExpression(bodyAgentState) == nil,
        "the body-agent black face must expire after the event month")

    local bodyAgentRecordState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    EffectExecutor.ApplyAll(
        bodyAgentEvent.choices[1].effects,
        bodyAgentRecordState,
        NewLedger(),
        "test:jing_tai_body_agent_record"
    )
    EffectExecutor.ApplyAll(
        bodyAgentEvent.choices[2].effects,
        bodyAgentRecordState,
        NewLedger(),
        "test:jing_tai_body_agent_record"
    )
    assert(bodyAgentRecordState.jingTaiSystem.records.inner_meeting_room
        and bodyAgentRecordState.jingTaiSystem.records.fully_read,
        "both body-agent record choices must persist in Jing Tai's archive")

    bodyAgentState.history = {
        {
            absoluteMonth = bodyAgentTriggerMonth,
            selectedChoiceId = bodyAgentEvent.choices[3].id,
            responseEvent = { id = bodyAgentEvent.id },
        },
    }
    local bodyAgentEchoMonth = nil
    for month = bodyAgentTriggerMonth + 1, bodyAgentTriggerMonth + 120 do
        bodyAgentState.time.absoluteMonth = month
        bodyAgentState.time.year = math.floor((month - 1) / 12) + 1
        bodyAgentState.time.month = ((month - 1) % 12) + 1
        local selected = NpcEventService.SelectSystemEvent(bodyAgentState)
        if selected and selected.id == bodyAgentEcho.id then
            bodyAgentEchoMonth = month
            break
        end
    end
    assert(bodyAgentEchoMonth,
        "Jing Tai's thought-reading easter egg must enter the repeatable system pool")
    NpcEventService.ResolveEvent(bodyAgentState, bodyAgentEcho, bodyAgentEcho.choices[1])
    bodyAgentState.time.absoluteMonth = bodyAgentEchoMonth + 1
    bodyAgentState.time.month = ((bodyAgentEchoMonth) % 12) + 1
    local cooldownSelection = NpcEventService.SelectSystemEvent(bodyAgentState)
    assert(not cooldownSelection or cooldownSelection.id ~= bodyAgentEcho.id,
        "the body-agent easter egg must respect its six-month cooldown")
    end)()

    local jingTaiRescueState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "office_worker", specializationId = "technical_role",
        bodyProfile = { health = 0, energy = 0, stress = 100 },
    })
    NpcRelationshipService.CompleteIntroduction(jingTaiRescueState, "jing_tai")
    jingTaiRescueState.npcCompletedEvents.hao_departure = true
    jingTaiRescueState.npcCompletedEvents.jing_tai_intro_missing_button = true
    assert(MonthEngine.PrepareMonth(jingTaiRescueState)
        and jingTaiRescueState.currentLedger.responseEvent.id == "health_zero_warning")
    assert(MonthEngine.ResolveMonth(jingTaiRescueState, "health_zero_keep_training")
        and jingTaiRescueState.phase == "MONTH_RESULT",
        "the first qualifying health-zero death must be interrupted by Jing Tai")
    assert(jingTaiRescueState.liveState.health == 12
        and jingTaiRescueState.liveState.energy == 3
        and jingTaiRescueState.liveState.stress == 90,
        "Jing Tai's rescue month must settle at exactly 12 health, 3 energy, and 90 stress")
    assert(jingTaiRescueState.currentLedger.training.actualVisits == 0
        and jingTaiRescueState.currentLedger.jingTaiRescue == true
        and jingTaiRescueState.currentLedger.gameOver ~= true,
        "the rescue must cancel death and all training in the current month")
    assert(jingTaiRescueState.jingTaiSystem.rescueUsed
        and jingTaiRescueState.jingTaiSystem.secondLogin
        and jingTaiRescueState.jingTaiSystem.records.second_login,
        "the rescue must persist the one-use flag and second-login record")
    assert(NpcRelationshipService.RelationshipLabel(jingTaiRescueState, "jing_tai")
        == "共同存活者",
        "a rescued player and Jing Tai must immediately share the special survivor relationship")
    local rescueMonth = jingTaiRescueState.jingTaiSystem.rescueMonth
    jingTaiRescueState.time.absoluteMonth = rescueMonth + 1
    assert(JingTaiService.IsTrainingBlocked(jingTaiRescueState)
        and JingTaiService.BlockReasonForChoice(jingTaiRescueState, { highIntensity = true }),
        "the first full month after rescue must block high-risk training")
    jingTaiRescueState.time.absoluteMonth = rescueMonth + 2
    assert(JingTaiService.IsTrainingBlocked(jingTaiRescueState),
        "the second full month after rescue must remain blocked")
    jingTaiRescueState.time.absoluteMonth = rescueMonth + 3
    assert(not JingTaiService.IsTrainingBlocked(jingTaiRescueState),
        "Jing Tai's training lock must end after two complete months")

    local alivePhotoEvent = FindEvent(JingTaiEventData.Events, "jing_tai_alive_photo")
    local alivePhotoState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    EffectExecutor.ApplyAll(
        alivePhotoEvent.choices[1].effects,
        alivePhotoState,
        NewLedger(),
        "test:jing_tai_alive_photo"
    )
    assert(alivePhotoState.jingTaiSystem.records.alive_photo
        and alivePhotoState.jingTaiSystem.records.alive_photo.text
            == "一张你还活着时拍的照片。",
        "Jing Tai's final first-batch event must add the permanent alive-photo record")

    jingTaiRescueState.liveState.health = 0
    jingTaiRescueState.liveState.energy = 20
    jingTaiRescueState.liveState.stress = 80
    jingTaiRescueState.time.year = 1
    jingTaiRescueState.time.month = 4
    jingTaiRescueState.currentLedger = nil
    assert(MonthEngine.PrepareMonth(jingTaiRescueState))
    assert(MonthEngine.ResolveMonth(jingTaiRescueState, "health_zero_keep_training")
        and jingTaiRescueState.phase == "GAME_OVER",
        "Jing Tai must never rescue the same save a second time")
    assert(jingTaiRescueState.currentYearReport.systemNote:find(
        "这次我不能替你点返回了", 1, true
    ), "the second death report must contain Jing Tai's final message")

    local energyDeathState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        playerName = "阿关",
        identityId = "office_worker", specializationId = "technical_role",
        bodyProfile = { health = 60, energy = 0, stress = 60 },
    })
    MonthEngine.PrepareMonth(energyDeathState)
    assert(energyDeathState.currentLedger.responseEvent.id == "energy_zero_warning",
        "zero energy must preempt ordinary monthly events")
    assert(MonthEngine.ResolveMonth(energyDeathState, "energy_zero_keep_training")
        and energyDeathState.phase == "GAME_OVER"
        and energyDeathState.currentYearReport.endReason == "energy_zero"
        and energyDeathState.currentYearReport.verdictTitle == "长期透支，最终关机",
        "continuing training at zero energy must immediately end the run")

    local stressDeathState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "office_worker", specializationId = "technical_role",
        bodyProfile = { health = 60, energy = 60, stress = 100 },
    })
    MonthEngine.PrepareMonth(stressDeathState)
    assert(stressDeathState.currentLedger.responseEvent.id == "stress_overload_warning",
        "maximum stress must preempt ordinary monthly events")
    assert(MonthEngine.ResolveMonth(stressDeathState, "stress_overload_continue")
        and stressDeathState.phase == "GAME_OVER"
        and stressDeathState.currentYearReport.endReason == "stress_overload"
        and stressDeathState.currentYearReport.verdictTitle
            == "你成功坚持到了身体放弃坚持",
        "continuing the original plan at maximum stress must immediately end the run")

    local injuryDeathState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "office_worker", specializationId = "technical_role",
        bodyProfile = { health = 60, energy = 60, stress = 60 },
    })
    local insuredQuote = EmployeeMedicalInsuranceService.Quote(injuryDeathState, 1500)
    assert(insuredQuote.covered and insuredQuote.reduction == 900
        and insuredQuote.actualCost == 600,
        "employed players must receive 60 percent employee surgery coverage")
    local uninsuredState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "freelancer", bodyProfile = { health = 60, energy = 60, stress = 60 },
    })
    local uninsuredQuote = EmployeeMedicalInsuranceService.Quote(uninsuredState, 1500)
    assert(not uninsuredQuote.covered and uninsuredQuote.actualCost == 1500,
        "freelancers must not receive employee surgery coverage")
    injuryDeathState.activeAnomalies.waist = {
        partId = "waist", part = "腰部", level = 4, remainingMonths = 4,
        diagnosed = true,
    }
    MonthEngine.PrepareMonth(injuryDeathState)
    assert(injuryDeathState.currentLedger.responseEvent.id == "waist_level_four_emergency",
        "a level-four waist anomaly must use the emergency surgery event")
    local waistSurgeryChoice = injuryDeathState.currentLedger.responseEvent.choices[1]
    local waistBalanceBeforeLoan = EconomySystem.Balance(injuryDeathState)
    assert(not MonthEngine.ResolveMonth(injuryDeathState, "waist_level_four_surgery"),
        "an unaffordable level-four surgery must require rewarded-loan authorization")
    assert(SeriousInjuryService.CanUseEmergencyLoan(
        injuryDeathState, "waist_level_four_surgery"
    ) and SeriousInjuryService.AuthorizeEmergencyLoan(
        injuryDeathState, "waist_level_four_surgery"
    ), "a valid level-four emergency choice must accept ad-backed loan authorization")
    assert(MonthEngine.ResolveMonth(injuryDeathState, "waist_level_four_surgery")
        and injuryDeathState.phase == "MONTH_RESULT"
        and injuryDeathState.seriousBodyInjuries.waist
        and injuryDeathState.seriousBodyInjuries.waist.status == "recovering_surgery"
        and not injuryDeathState.activeAnomalies.waist
        and EconomySystem.Balance(injuryDeathState) == waistBalanceBeforeLoan
        and injuryDeathState.majorMedicalEventPolicy.lastLevelFourSurgeryMonth
            == injuryDeathState.time.absoluteMonth,
        "level-four waist surgery must enter postoperative recovery")
    local waistDebt = DebtSystem.FindBySource(
        injuryDeathState, "waist_level_four_surgery"
    )
    assert(waistDebt and waistDebt.principal == waistSurgeryChoice.cost
        and waistDebt.interestRate == 0.02,
        "the ad-backed level-four loan must fund the full insured treatment cost")
    local pendingInjuryEvent = SeriousInjuryService.BuildPendingEvent(injuryDeathState)
    assert(not pendingInjuryEvent,
        "completed emergency waist surgery must not leave another treatment prompt")

    local refusedWaistState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        identityId = "office_worker", specializationId = "technical_role",
        bodyProfile = { health = 60, energy = 60, stress = 60 },
    })
    refusedWaistState.activeAnomalies.waist = {
        partId = "waist", part = "腰部", level = 4, remainingMonths = 4,
        diagnosed = true,
    }
    MonthEngine.PrepareMonth(refusedWaistState)
    assert(MonthEngine.ResolveMonth(refusedWaistState, "waist_level_four_refuse_surgery")
        and refusedWaistState.phase == "GAME_OVER"
        and refusedWaistState.currentYearReport.gameOverReason == "waist_paralysis",
        "refusing level-four waist surgery must end the run through paralysis")

    for _, part in ipairs({
        { id = "wrist", label = "手腕" },
        { id = "shoulder", label = "肩部" },
        { id = "knee", label = "膝部" },
    }) do
        local emergencyState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
            identityId = "office_worker", specializationId = "technical_role",
            bodyProfile = { health = 60, energy = 60, stress = 60 },
        })
        emergencyState.activeAnomalies[part.id] = {
            partId = part.id, part = part.label, level = 4, remainingMonths = 2,
            diagnosed = true,
        }
        MonthEngine.PrepareMonth(emergencyState)
        assert(emergencyState.currentLedger.responseEvent.id
            == part.id .. "_level_four_emergency"
            and #emergencyState.currentLedger.responseEvent.choices == 3,
            part.label .. " level four must open a three-choice emergency event")
        assert(MonthEngine.ResolveMonth(
            emergencyState, "level_four_defer_" .. part.id
        ) and emergencyState.seriousBodyInjuries[part.id]
            and emergencyState.seriousBodyInjuries[part.id].status == "untreated",
            "refusing " .. part.label .. " emergency care must create untreated serious injury")
    end

    local overlappingRiskState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
        bodyProfile = { health = 0, energy = 0, stress = 100 },
    })
    overlappingRiskState.activeAnomalies.knee = { part = "膝部", level = 4 }
    MonthEngine.PrepareMonth(overlappingRiskState)
    assert(overlappingRiskState.currentLedger.responseEvent.id == "health_zero_warning",
        "overlapping fatal risks must follow health, energy, stress, injury priority")
    local crowdedGameOverState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    for index, npcId in ipairs({
        "tang_bo", "levi", "kun_kun", "a_ruo", "zhou_kai_dan",
    }) do
        crowdedGameOverState.npcRelations[npcId] = {
            trust = index * 10, interactionCount = index, sharedExperiences = {},
            monthsSinceLastSeen = 6 - index,
            introCompleted = true, awarenessStage = "INTRODUCED",
        }
    end
    local crowdedGameOver = GameOverResult.Build(
        crowdedGameOverState, nil, "health_zero_continue_training"
    )
    assert(crowdedGameOver.relatedNpcCount == 5 and #crowdedGameOver.npcComments == 4,
        "game-over summaries must count every introduced NPC while comments keep only four")
    assert(crowdedGameOver.npcComments[1].portrait
        and crowdedGameOver.npcComments[1].avatarText
        and crowdedGameOver.npcComments[1].avatar == nil,
        "game-over NPC comments must keep portrait resources separate from text fallbacks")

    local emptyCommentConfig = NpcData.Get("he_zu")
    local savedComments = emptyCommentConfig.endingComments
    emptyCommentConfig.endingComments = {
        { id = "invalid_blank", text = "   " },
        { id = "invalid_missing_text" },
    }
    local emptyCommentState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local emptyRelation = NpcRelationshipService.CompleteIntroduction(emptyCommentState, "he_zu")
    emptyRelation.trust = 30
    emptyRelation.interactionCount = 3
    local emptyCommentReport = GameOverResult.Build(
        emptyCommentState, nil, "stress_overload"
    )
    emptyCommentConfig.endingComments = savedComments
    assert(emptyCommentReport.npcComments[1]
        and emptyCommentReport.npcComments[1].comment:match("%S")
        and emptyCommentReport.npcComments[1].commentId:match("^global_"),
        "missing or blank NPC ending comments must safely use a global fallback")

    local priorityState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local priorityRelation = NpcRelationshipService.CompleteIntroduction(priorityState, "kun_kun")
    priorityRelation.trust = 80
    priorityRelation.interactionCount = 12
    priorityRelation.relationshipResult = "LOVER"
    local priorityReport = GameOverResult.Build(priorityState, nil, "serious_injury")
    assert(priorityReport.npcComments[1]
        and priorityReport.npcComments[1].commentId == "kunkun_serious_injury",
        "death-reason comments must outrank relationship-only and general comments")
    local aliasedReasonReport = GameOverResult.Build(
        priorityState, nil, "ENERGY_EXHAUSTED"
    )
    assert(aliasedReasonReport.endReason == "energy_zero",
        "public death-reason aliases must remain compatible with saved internal IDs")

    for _, npcId in ipairs(NpcData.Order) do
        local npc = NpcData.Get(npcId)
        local hasText = false
        for _, comment in ipairs(npc and npc.endingComments or {}) do
            if type(comment.text) == "string" and comment.text:match("%S") then
                hasText = true
                break
            end
        end
        assert(hasText, "every NPC must have at least one valid ending comment: " .. npcId)
    end
    end)()

    (function()
    local deferredState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    UnifiedState.ApplyAbnormalPart(deferredState, NewLedger(), "test_anomaly", {
        partId = "wrist", label = "手腕", level = 1, duration = 1,
    })
    UnifiedState.DeferDiagnosis(deferredState)
    assert(not BodyData.AnomalySummary(deferredState).hospitalAvailable)
    deferredState.time.absoluteMonth = 3
    deferredState.time.month = 3
    assert(BodyData.AnomalySummary(deferredState).hospitalAvailable,
        "hospital prompt must return after one full cooldown month")

    local rehabState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    rehabState.economy.balance = 500
    rehabState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 6, maximum = 9 },
    }
    UnifiedState.ApplyAbnormalPart(rehabState, rehabState.currentLedger, "test_anomaly", {
        partId = "knee", label = "膝部", level = 2, duration = 2,
    })
    UnifiedState.DiagnoseAllAnomalies(rehabState)
    HealthLocationEngine.GenerateMonth(rehabState, rehabState.currentLedger)
    assert(FindHealthLocation(rehabState, "HOSPITAL").event.id == "hospital_treatment")
    assert(HealthLocationEngine.Resolve(rehabState, "HOSPITAL", "treat_random_anomaly"))
    assert(rehabState.activeAnomalies.knee.level == 1,
        "one hospital visit must lower one diagnosed anomaly by one level")
    local cachedHospitalState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    cachedHospitalState.economy.balance = 500
    cachedHospitalState.currentLedger = {
        year = 1, month = 1, facts = {}, statChanges = {}, stateHistory = {},
        trainingPreview = { minimum = 6, maximum = 9 },
    }
    UnifiedState.ApplyAbnormalPart(cachedHospitalState, cachedHospitalState.currentLedger, "test_anomaly", {
        partId = "wrist", label = "手腕", level = 1, duration = 1,
    })
    UnifiedState.DiagnoseAllAnomalies(cachedHospitalState)
    HealthLocationEngine.GenerateMonth(cachedHospitalState, cachedHospitalState.currentLedger)
    cachedHospitalState.activeAnomalies = {}
    local cachedHospitalResult = HealthLocationEngine.Resolve(
        cachedHospitalState, "HOSPITAL", "treat_random_anomaly"
    )
    assert(cachedHospitalResult and EconomySystem.Balance(cachedHospitalState) == 400,
        "a cached injury visit must fall back to the 100-cost healthy recovery")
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
    assert(BodyImpressions.Description("藏肚人类"):find("腹部", 1, true),
        "neutral belly body type must have a dedicated description")
    assert(BodyImpressions.Description("薄肌人类"):find("训练痕迹", 1, true),
        "neutral lean-muscle body type must have a dedicated description")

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
    UnifiedState.RecordStateSnapshot(state, ledger, "free_evening", "high_consumption_test", before)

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
    assert(recoveredState.liveState.health == 73, "high health must receive diminished monthly recovery")
    assert(recoveredState.liveState.energy == 65, "full recovery must restore 24 energy")
    assert(recoveredState.liveState.stress == 51, "full recovery must reduce 12 stress")
    local nearlyFullState = NewState()
    nearlyFullState.liveState.energy = 98
    nearlyFullState.liveState.health = 96
    nearlyFullState.liveState.stress = 4
    nearlyFullState.bodyImpressions = { scores = { recoveryScore = 90 } }
    UnifiedState.BeginMonth(nearlyFullState)
    assert(nearlyFullState.liveState.energy == 99,
        "near-full energy must recover by its missing amount instead of receiving a flat bonus")
    assert(nearlyFullState.liveState.health == 96,
        "ordinary monthly recovery must not push very high health toward one hundred")
    end)()
    (function()
    local newNpcIds = { "qiao_mian", "dai_quan", "zhen_ziran" }
    for _, npcId in ipairs(newNpcIds) do
        local npc = NpcData.Get(npcId)
        assert(npc and npc.romanceAvailable and npc.friendshipAvailable,
            "new special-location NPCs must support both relationship routes")
    end
    assert(FindEvent(NpcEventData.Events, "qiaomian_intro_brain_flash")
        and FindEvent(NpcEventData.Events, "daiquan_intro_third_racket")
        and FindEvent(NpcEventData.Events, "zhenziran_intro_close_computer"),
        "each new venue NPC must have a real location introduction")
    assert(FindEvent(NpcEventData.Events, "qiaomian_friend_final")
        and FindEvent(NpcEventData.Events, "qiaomian_lover_final")
        and FindEvent(NpcEventData.Events, "daiquan_friend_final")
        and FindEvent(NpcEventData.Events, "daiquan_lover_final")
        and FindEvent(NpcEventData.Events, "zhenziran_friend_final")
        and FindEvent(NpcEventData.Events, "zhenziran_lover_final"),
        "each new venue NPC must have friend and lover endings")
    local qiaoRest = FindEvent(NpcEventData.Events, "qiaomian_rest_day")
    local qiaoOutside = FindEvent(NpcEventData.Events, "qiaomian_no_wall_meeting")
    local qiaoRoute = FindEvent(NpcEventData.Events, "qiaomian_relationship_route")
    local qiaoFriendBridge = FindEvent(NpcEventData.Events, "qiaomian_friend_rest_permission")
    local qiaoLoverBridge = FindEvent(NpcEventData.Events, "qiaomian_lover_first_rest_day")
    assert(qiaoRest and qiaoOutside and qiaoRoute and qiaoFriendBridge and qiaoLoverBridge,
        "Qiao Mian relationship routes must include rest and off-wall transition events")
    assert(qiaoRoute.conditions.minTrust == 35
        and qiaoRoute.conditions.requiredEvents[1] == "qiaomian_no_wall_meeting"
        and qiaoRoute.conditions.minMonthsSinceGlobalEvent.months == 1,
        "Qiao Mian relationship confirmation must not follow climbing progress immediately")
    assert(qiaoFriendBridge.conditions.requiredEvents[1] == "qiaomian_relationship_route"
        and qiaoLoverBridge.conditions.requiredEvents[1] == "qiaomian_relationship_route",
        "Qiao Mian route follow-ups must happen after relationship confirmation")
    local guBridge = FindEvent(NpcEventData.Events, "guhuan_after_work_no_chart")
    local guRoute = FindEvent(NpcEventData.Events, "guhuan_relation_change_file")
    local guFriendReverse = FindEvent(NpcEventData.Events, "guhuan_friend_reverse_check")
    local guFriendOutside = FindEvent(NpcEventData.Events, "guhuan_friend_no_clipboard_day")
    assert(guBridge and guRoute
        and guRoute.conditions.requiredEvents[1] == "guhuan_after_work_no_chart"
        and guRoute.conditions.minMonthsSinceGlobalEvent.months == 2,
        "Gu Huan romance must establish non-clinical contact before changing relationship")
    assert(guFriendReverse and guFriendOutside
        and guFriendReverse.conditions.requiredEvents[1] == "guhuan_friend_no_solution"
        and guFriendOutside.conditions.requiredEvents[1] == "guhuan_friend_reverse_check",
        "Gu Huan best-friend route must include real follow-up stories")

    local featureState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    for _, locationId in ipairs({ "climbing_gym", "tennis_court", "cycling_route" }) do
        TrainingLocationService.Unlock(featureState, locationId, "test:new_npc")
    end
    NpcRelationshipService.CompleteIntroduction(featureState, "qiao_mian")
    NpcRelationshipService.CompleteIntroduction(featureState, "dai_quan")
    NpcRelationshipService.CompleteIntroduction(featureState, "zhen_ziran")
    local qiao = NpcRelationshipService.EnsureState(featureState, "qiao_mian")
    local dai = NpcRelationshipService.EnsureState(featureState, "dai_quan")
    local zhen = NpcRelationshipService.EnsureState(featureState, "zhen_ziran")
    qiao.revealedFlags.route_preview_unlocked = true
    dai.revealedFlags.racket_rental_unlocked = true
    zhen.revealedFlags.no_data_mode_unlocked = true
    local climbing = TrainingLocationService.GetNormalEvent(featureState, "climbing_gym")
    local tennis = TrainingLocationService.GetNormalEvent(featureState, "tennis_court")
    local cycling = TrainingLocationService.GetNormalEvent(featureState, "cycling_route")
    local function HasChoice(event, choiceId)
        for _, choice in ipairs(event.choices or {}) do
            if choice.id == choiceId then return choice end
        end
        return nil
    end
    assert(HasChoice(climbing, "qiao_adjusted_route"),
        "Qiao Mian route preview must create a real adjusted climbing choice")
    assert(HasChoice(tennis, "dai_racket_comfort").cost == 8
        and HasChoice(tennis, "dai_racket_control").cost == 12
        and HasChoice(tennis, "dai_racket_attack").cost == 16,
        "Dai Quan racket rentals must use real money costs")
    assert(HasChoice(cycling, "zhen_no_data_ride"),
        "Zhen Ziran no-data mode must create a real cycling choice")
    end)()

    (function()
    local venueNpcIds = { "chi_zhou", "he_zu", "chang_xie", "gu_huan", "yue_zhen" }
    for _, npcId in ipairs(venueNpcIds) do
        local npc = NpcData.Get(npcId)
        assert(npc and npc.relationshipBranches == true
            and npc.romanceAvailable == true and npc.friendshipAvailable == true,
            "venue-only NPCs must expose the added friend and romance routes")
        assert(npc.portrait and npc.profilePortrait and npc.fullBodyPortrait,
            "venue-only NPCs must expose avatar and full-body artwork")
        assert(#(npc.relationshipStages or {}) == 3,
            "venue-only NPCs must expose exactly three relationship stages")
    end
    local requiredEventIds = {
        "chizhou_intro_water_feel", "chizhou_cap_direction",
        "chizhou_land_accident", "chizhou_explain_again",
        "hezu_intro_twenty_eighth", "hezu_valid_rep", "hezu_last_two",
        "hezu_board_maintenance", "changxie_intro_low_speed",
        "changxie_shoelace_cycle", "changxie_professional_pace",
        "changxie_do_not_lie", "guhuan_intro_yesterday", "guhuan_no_feeling",
        "guhuan_already_better", "guhuan_pain_scale",
        "yuezhen_intro_lost_contact", "yuezhen_three_day_food",
        "yuezhen_no_mans_land", "yuezhen_lightweight",
    }
    for _, eventId in ipairs(requiredEventIds) do
        local event = FindEvent(NpcEventData.Events, eventId)
        assert(event and event.trigger == "LOCATION_VISIT",
            "every venue-only personal event must stay inside its venue")
    end

    local expectedLocationByNpc = {
        chi_zhou = "swimming_pool",
        he_zu = "crossfit_box",
        chang_xie = "hyrox_point",
        gu_huan = "rehab_room",
        yue_zhen = "hiking_route",
    }
    local eventCounts, eventIds, choiceIds = {}, {}, {}
    for _, event in ipairs(NpcEventData.Events) do
        local expectedLocation = expectedLocationByNpc[event.eventNpcId]
        local eventPrefix = event.eventNpcId and event.eventNpcId:gsub("_", "") .. "_" or nil
        if expectedLocation and event.id:sub(1, #eventPrefix) == eventPrefix then
            assert(not eventIds[event.id], "venue short-line event IDs must be unique: " .. event.id)
            eventIds[event.id] = true
            assert(event.trigger == "LOCATION_VISIT" and event.locationId == expectedLocation,
                "venue short-line events must stay bound to their NPC venue: " .. event.id)
            local counts = eventCounts[event.eventNpcId] or { intro = 0, story = 0, cross = 0 }
            if event.type == "INTRO" then
                counts.intro = counts.intro + 1
            elseif event.type == "CROSS" then
                counts.cross = counts.cross + 1
            else
                counts.story = counts.story + 1
            end
            eventCounts[event.eventNpcId] = counts
            for _, choice in ipairs(event.choices or {}) do
                assert(not choiceIds[choice.id],
                    "venue short-line choice IDs must be unique: " .. choice.id)
                choiceIds[choice.id] = true
            end
        end
    end
    for npcId in pairs(expectedLocationByNpc) do
        local counts = eventCounts[npcId] or {}
        assert(counts.intro == 1 and counts.story == 10 and counts.cross == 2,
            "each venue NPC must have 1 intro, 3 personal, 2 cross and 7 relationship events: " .. npcId)
    end

    local featureState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local featureConfigs = {
        { npcId = "chi_zhou", locationId = "swimming_pool",
            flag = "water_adjustment_unlocked", choiceId = "chizhou_water_adjustment" },
        { npcId = "he_zu", locationId = "crossfit_box",
            flag = "leaderboard_challenge_unlocked", choiceId = "hezu_leaderboard_push" },
        { npcId = "chang_xie", locationId = "hyrox_point",
            flag = "conservative_pacing_unlocked", choiceId = "changxie_conservative_pace" },
        { npcId = "yue_zhen", locationId = "hiking_route",
            flag = "trail_discovery_unlocked", choiceId = "yuezhen_trail_discovery" },
    }
    for _, config in ipairs(featureConfigs) do
        TrainingLocationService.Unlock(featureState, config.locationId, "test:venue_short_npc")
        local npcState = NpcRelationshipService.CompleteIntroduction(featureState, config.npcId)
        npcState.revealedFlags[config.flag] = true
        local event = TrainingLocationService.GetNormalEvent(featureState, config.locationId)
        local found = false
        for _, choice in ipairs(event.choices or {}) do
            if choice.id == config.choiceId then found = true break end
        end
        assert(found, "venue-only NPC introductions must unlock a real venue function")
    end
    TrainingLocationService.Unlock(featureState, "rehab_room", "test:venue_short_npc")
    local guHuan = NpcRelationshipService.CompleteIntroduction(featureState, "gu_huan")
    guHuan.revealedFlags.rehab_protection_unlocked = true
    featureState.activeAnomalies.test_knee = {
        id = "test_knee", part = "膝部", level = 1, remainingMonths = 2, diagnosed = true,
    }
    local rehabEvent = TrainingLocationService.GetNormalEvent(featureState, "rehab_room")
    local hasIntervention = false
    for _, choice in ipairs(rehabEvent.choices or {}) do
        if choice.id == "guhuan_rehab_intervention" then
            hasIntervention = choice.shortenAnomalyRecovery == true
            break
        end
    end
    assert(hasIntervention, "Gu Huan must provide the annual rehab intervention")
    end)()

    (function()
    local venueNpcIds = { "chi_zhou", "he_zu", "chang_xie", "gu_huan", "yue_zhen" }
    local introIds = {
        "chizhou_intro_water_feel", "hezu_intro_twenty_eighth",
        "changxie_intro_low_speed", "guhuan_intro_yesterday",
        "yuezhen_intro_lost_contact",
    }
    for index, npcId in ipairs(venueNpcIds) do
        local npc = NpcData.Get(npcId)
        assert(npc and npc.romanceAvailable == true
            and npc.friendshipAvailable == true
            and npc.relationshipBranches == true
            and #(npc.relationshipStages or {}) == 3,
            "venue short-line NPCs must expose only three non-branching stages")
        assert(FindEvent(NpcEventData.Events, introIds[index]),
            "every venue short-line NPC must have a location introduction")
    end

    local featureState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    for _, locationId in ipairs({
        "swimming_pool", "crossfit_box", "hyrox_point", "rehab_room", "hiking_route",
    }) do
        TrainingLocationService.Unlock(featureState, locationId, "test:venue_short_npc")
    end
    for _, npcId in ipairs(venueNpcIds) do
        NpcRelationshipService.CompleteIntroduction(featureState, npcId)
        NpcRelationshipService.ChangeTrust(featureState, npcId, 8)
        NpcRelationshipService.RecordInteraction(featureState, npcId, { count = 1 })
        assert(NpcRelationshipService.RelationshipLabel(featureState, npcId) == "熟面孔",
            "venue short-line NPCs must use the dedicated three-stage labels")
    end
    featureState.npcStates.chi_zhou.revealedFlags.water_adjustment_unlocked = true
    featureState.npcStates.he_zu.revealedFlags.leaderboard_challenge_unlocked = true
    featureState.npcStates.chang_xie.revealedFlags.conservative_pacing_unlocked = true
    featureState.npcStates.gu_huan.revealedFlags.rehab_protection_unlocked = true
    featureState.npcStates.yue_zhen.revealedFlags.trail_discovery_unlocked = true
    featureState.activeAnomalies.knee = {
        part = "膝部", level = 1, remainingMonths = 2, diagnosed = true,
    }
    local expectedFeatures = {
        swimming_pool = "chizhou_water_adjustment",
        crossfit_box = "hezu_leaderboard_push",
        hyrox_point = "changxie_conservative_pace",
        rehab_room = "guhuan_rehab_intervention",
        hiking_route = "yuezhen_trail_discovery",
    }
    for locationId, choiceId in pairs(expectedFeatures) do
        local event = TrainingLocationService.GetNormalEvent(featureState, locationId)
        local found = false
        for _, choice in ipairs(event and event.choices or {}) do
            if choice.id == choiceId then found = true break end
        end
        assert(found, "venue NPC feature must create a real location choice: " .. choiceId)
    end
    end)()

    (function()
    local event = FindEvent(NpcEventData.Events, "jing_tai_lost_first_aid_card")
    assert(event and event.systemTriggered == true and event.systemFlavour == true,
        "Jing Tai first-aid card foreshadow must be part of the system event pool")
    assert(event.earliestMonth == 1 and event.expireMonth == 12
        and event.chancePercent == 24 and event.guaranteedFromMonth == 3
        and event.priority == 164
        and event.canDefer == false and event.conditionNpcId == "jing_tai",
        "Jing Tai first-aid card foreshadow must keep early randomness and become guaranteed from month three")

    local guaranteedState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    guaranteedState.time.absoluteMonth = 3
    assert(NpcEventService.SelectSystemEvent(guaranteedState).id
        == "jing_tai_lost_first_aid_card",
        "Jing Tai's hidden anomaly must pass its hidden-NPC condition and enter the month-three guarantee")

    local state = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local relation = NpcRelationshipService.GetState(state, "jing_tai")
    local turnOver = event.choices[1]
    local ledger = { facts = {}, selectedResultText = {} }
    EffectExecutor.ApplyAll(turnOver.effects, state, ledger, "jing_tai_card_turn_over")
    NpcEventService.ResolveEvent(state, event, turnOver)
    assert(event.category == "random" and event.source == "random"
        and #(event.npcIds or {}) == 0,
        "the first-aid card anomaly must use ordinary event handling, not NPC flow")
    assert(relation.introCompleted == false and relation.interactionCount == 0,
        "the first-aid card foreshadow must not introduce or interact with Jing Tai")
    assert(state.npcCompletedEvents[event.id] == true,
        "the first-aid card foreshadow must only occur once")

    local ignoredState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    EffectExecutor.ApplyAll(event.choices[2].effects, ignoredState, { facts = {} },
        "jing_tai_card_ignore")
    local ignoredRelation = NpcRelationshipService.GetState(ignoredState, "jing_tai")
    assert(not next(relation.revealedFlags) and not next(ignoredRelation.revealedFlags),
        "the first-aid card anomaly must not mutate Jing Tai's NPC state")

    local retainedState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local retainedJing = NpcRelationshipService.CompleteIntroduction(retainedState, "jing_tai")
    retainedJing.introducedMonth = 1
    retainedJing.completedEvents.jing_tai_passing_green = true
    retainedState.time.absoluteMonth = 8
    retainedState.activeAnomalies.shoulder = { level = 1, remainingMonths = 1 }
    NpcEventService.QueueDueEvents(retainedState)
    assert(retainedJing.pendingEvents.jing_tai_body_not_spec,
        "Jing Tai's anomaly-dependent stage must queue while a body anomaly is active")
    retainedState.activeAnomalies = {}
    assert(NpcEventService.SelectSystemEvent(retainedState).id == "jing_tai_body_not_spec",
        "the queued anomaly-dependent stage must survive recovery until it is shown")
    end)()

    (function()
    local state = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    state.time.absoluteMonth = 70
    state.time.year = 6
    state.time.month = 10
    local lin = NpcRelationshipService.CompleteIntroduction(state, "lin_wen")
    lin.introducedMonth = 60
    lin.completedEvents.linwen_intro = true
    local aruo = NpcRelationshipService.CompleteIntroduction(state, "a_ruo")
    aruo.introducedMonth = 60
    aruo.completedEvents.kunkun_aruo_intro = true
    local kun = NpcRelationshipService.CompleteIntroduction(state, "kun_kun")
    kun.introducedMonth = 60
    kun.completedEvents.kunkun_intro = true
    state.history = {
        { absoluteMonth = 66, selectedChoiceId = "test", responseEvent = {
            id = "test_lin_66", category = "npc", npcIds = { "lin_wen" },
        } },
        { absoluteMonth = 67, selectedChoiceId = "test", responseEvent = {
            id = "test_aruo_67", category = "npc", npcIds = { "a_ruo" },
        } },
        { absoluteMonth = 68, selectedChoiceId = "test", responseEvent = {
            id = "test_lin_68", category = "npc", npcIds = { "lin_wen" },
        } },
        { absoluteMonth = 69, selectedChoiceId = "test", responseEvent = {
            id = "test_aruo_69", category = "npc", npcIds = { "a_ruo" },
        } },
    }
    local rotated = NpcEventService.SelectStoryEvent(state, "gym")
    assert(rotated and rotated.id == "kunkun_not_filming_face",
        "the recent four-month window must break a Lin Wen/A Ruo alternating monopoly")
    assert(state.npcEventQueuedMonths.linwen_no_unsolicited_advice == 70
        and state.npcEventQueuedMonths.aruo_head_arrived == 70
        and state.npcEventQueuedMonths.kunkun_not_filming_face == 70,
        "NPC overdue urgency must begin when all event conditions first become eligible")
    end)()

    (function()
    local state = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local levi = NpcRelationshipService.CompleteIntroduction(state, "levi")
    NpcRelationshipService.CompleteIntroduction(state, "kun_kun")
    NpcRelationshipService.CompleteIntroduction(state, "jing_tai")
    NpcRelationshipService.CompleteIntroduction(state, "chi_zhou")
    assert(NpcInterestService.CanSelect(state, "levi")
        and not NpcInterestService.CanSelect(state, "jing_tai")
        and not NpcInterestService.CanSelect(state, "chi_zhou"),
        "interest selection must allow ordinary NPCs but exclude system and location-limited NPCs")

    state.npcInterest.selectedNpcId = "chi_zhou"
    state.npcInterest.selectedAtMonth = 1
    state.npcInterest.guaranteeEligibleMonth = 2
    state.npcInterest.guaranteePending = true
    NpcInterestService.Ensure(state)
    assert(state.npcInterest.selectedNpcId == nil
        and not state.npcInterest.guaranteePending,
        "old saves must clear a location-limited NPC interest selection")

    assert(NpcInterestService.Toggle(state, "levi")
        and NpcInterestService.IsSelected(state, "levi")
        and not NpcInterestService.IsActive(state),
        "interest selection must be stored now without affecting the current month")
    local currentMonthLedger = { year = 1, month = 1, events = {} }
    assert(not NpcInterestService.ApplyMonthlyEncounter(state, currentMonthLedger),
        "interest guarantee must not trigger in the selection month")

    GameState.AdvanceMonth(state)
    local nextMonthLedger = { year = 1, month = 2, events = {} }
    assert(not NpcInterestService.ApplyMonthlyEncounter(state, nextMonthLedger)
        and #nextMonthLedger.events == 0
        and NpcInterestService.IsActive(state)
        and NpcInterestService.IsGuaranteeDue(state),
        "interest must keep an authored-event guarantee without manufacturing a cameo")
    assert(levi.lastSeenMonth == nil and levi.interactionCount == 0,
        "selecting interest alone must not fabricate an encounter or relationship progress")

    assert(NpcInterestService.EventScoreBonus(state, {
        type = "STORY", npcIds = { "levi" },
    }) == NpcInterestService.PrimaryEventBonus
        and NpcInterestService.EventScoreBonus(state, {
            type = "CROSS", npcIds = { "kun_kun", "levi" },
        }) == NpcInterestService.CrossEventBonus
        and NpcInterestService.EventWeightMultiplier(state, {
            type = "COMMON", npcIds = { "levi" },
        }) == 1.75,
        "active interest must raise later authored-event scheduling alongside its authored guarantee")

    assert(NpcInterestService.Toggle(state, "kun_kun")
        and NpcInterestService.IsSelected(state, "kun_kun")
        and not NpcInterestService.IsSelected(state, "levi")
        and not NpcInterestService.IsActive(state),
        "selecting another NPC must switch the single focus and defer its effect to next month")
    assert(NpcInterestService.Toggle(state, "kun_kun")
        and NpcInterestService.SelectedNpcId(state) == nil,
        "selecting the focused NPC again must cancel interest")
    end)()

    (function()
    local state = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local levi = NpcRelationshipService.CompleteIntroduction(state, "levi")
    levi.introducedMonth = 1
    levi.completedEvents.levi_intro = true
    assert(NpcInterestService.Toggle(state, "levi"))
    GameState.AdvanceMonth(state)
    local focusedStory = NpcEventService.SelectStoryEvent(state, "gym")
    assert(focusedStory and focusedStory.id == "levi_vest"
        and NpcInterestService.ReservedAuthoredEventId(state) == nil,
        "the weighted story selector may identify the focused authored event")
    focusedStory = NpcEventService.SelectMonthlyEvent(state, "gym")
    assert(focusedStory and focusedStory.id == "levi_vest"
        and NpcInterestService.ReservedAuthoredEventId(state) == "levi_vest",
        "the monthly selector must reserve an eligible focused authored event")
    local ledger = {
        absoluteMonth = 2,
        year = 1,
        month = 2,
        events = {},
        responseEvent = focusedStory,
    }
    assert(NpcInterestService.ApplyMonthlyEncounter(state, ledger)
        and #ledger.events == 0 and not state.npcInterest.guaranteePending,
        "a pre-relationship authored event must fulfill the one-time guarantee without a cameo")
    end)()

    (function()
    local state = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    state.time.absoluteMonth = 7
    state.time.month = 7
    local biyi = NpcRelationshipService.CompleteIntroduction(state, "bi_yi")
    biyi.introducedMonth = 1
    biyi.trust = 30
    biyi.completedEvents.biyi_unlock_climbing = true
    TrainingLocationService.Unlock(state, "climbing_gym", "test:focused_biyi")
    assert(NpcInterestService.Toggle(state, "bi_yi"))
    GameState.AdvanceMonth(state)
    NpcEventService.SelectMonthlyEvent(state, "gym")
    assert(NpcInterestService.ReservedAuthoredEventId(state) == "biyi_climbing_timeout"
        and NpcInterestService.ReservedAuthoredLocationId(state) == "climbing_gym",
        "interest may reserve an eligible authored venue event without consuming it")
    local ledger = { absoluteMonth = 8, year = 1, month = 8, events = {} }
    assert(not NpcInterestService.ApplyMonthlyEncounter(state, ledger)
        and state.npcInterest.guaranteePending and #ledger.events == 0,
        "a reserved venue story must keep the guarantee pending without a generic cameo")
    local locationEvent = TrainingLocationEventService.GetTrainingLocationEvent(
        "climbing_gym", state
    )
    assert(locationEvent and locationEvent.id == "biyi_climbing_timeout",
        "entering the reserved venue must surface the focused NPC's authored story first")
    NpcEventService.ResolveEvent(state, locationEvent, locationEvent.choices[1])
    assert(not state.npcInterest.guaranteePending
        and NpcInterestService.ReservedAuthoredEventId(state) == nil,
        "a pre-relationship venue story must fulfill focus without forcing rapid story progress")
    end)()

    (function()
    local state = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local levi = NpcRelationshipService.CompleteIntroduction(state, "levi")
    NpcInterestService.Toggle(state, "levi")
    GameState.AdvanceMonth(state)
    levi.temporarilyUnavailable = true
    local delayedLedger = { year = 1, month = 2, events = {} }
    assert(not NpcInterestService.ApplyMonthlyEncounter(state, delayedLedger)
        and NpcInterestService.IsSelected(state, "levi"),
        "temporary absence must retain the selected interest without fabricating an encounter")
    GameState.AdvanceMonth(state)
    levi.temporarilyUnavailable = false
    local resumedLedger = { year = 1, month = 3, events = {} }
    assert(not NpcInterestService.ApplyMonthlyEncounter(state, resumedLedger)
        and levi.lastSeenMonth == nil and NpcInterestService.IsGuaranteeDue(state),
        "returning from absence must restore the authored guarantee without a synthetic cameo")

    local authoredState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local authoredLevi = NpcRelationshipService.CompleteIntroduction(authoredState, "levi")
    NpcInterestService.Toggle(authoredState, "levi")
    GameState.AdvanceMonth(authoredState)
    local authoredLedger = {
        year = 1,
        month = 2,
        events = {},
        responseEvent = {
            id = "test_focused_authored_event",
            npcIds = { "levi" },
            locationIds = { "gym" },
        },
    }
    assert(NpcInterestService.ApplyMonthlyEncounter(
        authoredState, authoredLedger, { canEncounter = false }
    ) and #authoredLedger.events == 0 and authoredLevi.lastSeenMonth == nil,
        "an authored focused-NPC event must fulfill focus without adding a synthetic encounter")
    end)()

    (function()
    local repeatState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    repeatState.time = { absoluteMonth = 30, year = 3, month = 6 }
    local aRuoState = NpcRelationshipService.CompleteIntroduction(repeatState, "a_ruo")
    aRuoState.currentLocationIds = { "gym", "commercial_gym" }
    for _, event in ipairs(NpcEventData.Events) do
        if event.eventNpcId == "a_ruo" and event.repeatable ~= true then
            NpcRelationshipService.MarkEventCompleted(
                repeatState, "a_ruo", event.id, event.storyStage
            )
        end
    end
    local repeatEvent = NpcEventService.SelectLocationEvent(
        repeatState, "gym", { allowMajor = false }
    )
    assert(repeatEvent and repeatEvent.id == "aruo_body_opinion",
        "an unused terminal NPC repeat may enter the ordinary monthly pool")
    NpcEventService.ResolveEvent(repeatState, repeatEvent, repeatEvent.choices[1])
    repeatState.time = { absoluteMonth = 31, year = 3, month = 7 }
    local immediateRepeat = NpcEventService.SelectLocationEvent(
        repeatState, "gym", { allowMajor = false }
    )
    assert(not immediateRepeat or immediateRepeat.id ~= "aruo_body_opinion",
        "the same repeatable NPC dialogue must not occupy consecutive months")
    repeatState.time = { absoluteMonth = 36, year = 3, month = 12 }
    local cooledRepeat = NpcEventService.SelectLocationEvent(
        repeatState, "gym", { allowMajor = false }
    )
    assert(not cooledRepeat or cooledRepeat.id ~= "aruo_body_opinion",
        "main-flow NPC dialogue must remain one-time even after its flavour cooldown")
    end)()

    (function()
    local zhouXu = NpcData.Get("zhou_xu")
    assert(zhouXu and zhouXu.category == "gym"
        and zhouXu.romanceAvailable and zhouXu.friendshipAvailable,
        "Zhou Xu must be registered as a full gym relationship NPC")
    assert(zhouXu.portrait == "image/npc_zhou_xu_avatar.png"
        and zhouXu.fullBodyPortrait == "image/npc_zhou_xu_fullbody.png",
        "Zhou Xu must use the extracted avatar and full-body assets")
    local count, ids = 0, {}
    for _, event in ipairs(NpcEventData.Events) do
        if event.eventNpcId == "zhou_xu" then
            count = count + 1
            assert(not ids[event.id], "Zhou Xu event IDs must be unique: " .. event.id)
            ids[event.id] = true
        end
    end
    assert(count >= 60, "Zhou Xu must expose the complete personal, branch and crossover package")
    local intro = FindEvent(NpcEventData.Events, "zhouxu_c01_venue_approval")
    local friendFinal = FindEvent(NpcEventData.Events, "zhouxu_f06_fixed_variable")
    local loverFinal = FindEvent(NpcEventData.Events, "zhouxu_r11_long_project")
    assert(intro and intro.type == "INTRO" and intro.openingCandidate,
        "Zhou Xu must enter through the mature random-introduction scheduler")
    assert(friendFinal and friendFinal.conditions.requiredRelationshipResult == "BEST_FRIEND"
        and loverFinal and loverFinal.conditions.requiredRelationshipResult == "LOVER",
        "Zhou Xu friend and lover endings must use mature relationship results")
    local optionalPublic = FindEvent(NpcEventData.Events, "zhouxu_c03_two_sets")
    local optionalCross = FindEvent(NpcEventData.Events, "zhouxu_k01_two_systems")
    local relationshipRepeat = FindEvent(NpcEventData.Events, "zhouxu_relationship_repeat")
    assert(optionalPublic and not NpcEventService.EventUsesMajorSlot(optionalPublic)
        and optionalCross and not NpcEventService.EventUsesMajorSlot(optionalCross),
        "Zhou Xu optional and crossover pools must not occupy the monthly major slot")
    assert(relationshipRepeat and relationshipRepeat.cooldownMonths == 4
        and not NpcEventService.EventUsesMajorSlot(relationshipRepeat)
        and relationshipRepeat.priority == 0,
        "Zhou Xu infrastructure repeat must wait four months and yield to ordinary interactions")
    end)()

    (function()
    local expectedNpcIds = {
        "kun_kun", "tang_bo", "levi", "lu_si", "lin_wen",
        "zhou_xu", "a_ruo", "bi_yi", "hao_tiantian",
    }
    local counts = {}
    for _, event in ipairs(NpcEventData.Events) do
        if event.relationshipPostRotation == true then
            counts[event.eventNpcId] = (counts[event.eventNpcId] or 0) + 1
            assert(event.repeatable == true and event.cooldownMonths == 12
                and event.occupiesMajorSlot == false
                and event.rotationPoolId == "relationship_post:" .. event.eventNpcId,
                "relationship post events must use the monthly non-major rotation contract")
            for _, choice in ipairs(event.choices or {}) do
                for _, effect in ipairs(choice.effects or {}) do
                    assert(effect.type ~= "ADD_RELATION" and effect.type ~= "ADD_NPC_AFFINITY",
                        "stable relationship rotation must not accelerate trust or affinity")
                end
            end
        end
    end
    for _, npcId in ipairs(expectedNpcIds) do
        assert(counts[npcId] == 5,
            "every requested NPC must have five post-relationship events: " .. npcId)
    end

    local remoteState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    local remoteHao = NpcRelationshipService.CompleteIntroduction(remoteState, "hao_tiantian")
    remoteHao.temporarilyUnavailable = true
    remoteHao.currentLocationIds = {}
    remoteHao.relationshipResult = "BEST_FRIEND"
    remoteHao.completedEvents.hao_remote_live_first = true
    assert(NpcInterestService.CanSelect(remoteState, "hao_tiantian"),
        "Hao Tiantian must remain focusable through authored remote contact abroad")
    assert(NpcInterestService.Toggle(remoteState, "hao_tiantian"))
    GameState.AdvanceMonth(remoteState)
    local remoteFocused = NpcEventService.SelectFocusedMonthlyEvent(
        remoteState, "gym", false
    )
    assert(NpcInterestService.IsRemoteGuaranteeDue(remoteState)
        and remoteFocused and remoteFocused.eventNpcId == "hao_tiantian"
        and remoteFocused.relationshipPostRotation == true,
        "focused overseas contact must enter the monthly flow without a gym visit")

    local state = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
    state.time = { absoluteMonth = 100, year = 9, month = 4 }
    local zhou = NpcRelationshipService.CompleteIntroduction(state, "zhou_xu")
    zhou.relationshipResult = "LOVER"
    zhou.completedEvents.zhouxu_r11_long_project = true
    assert(NpcInterestService.Toggle(state, "zhou_xu"))
    GameState.AdvanceMonth(state)

    local first = NpcEventService.SelectMonthlyEvent(state, "gym")
    assert(first and first.relationshipPostRotation == true
        and first.eventNpcId == "zhou_xu",
        "focus must fall back to the target NPC's authored relationship rotation")
    local firstLedger = {
        absoluteMonth = state.time.absoluteMonth,
        year = state.time.year,
        month = state.time.month,
        events = {},
        responseEvent = first,
    }
    assert(NpcInterestService.ApplyMonthlyEncounter(state, firstLedger)
        and #firstLedger.events == 0 and state.npcInterest.guaranteePending
        and not NpcInterestService.IsGuaranteeDue(state),
        "a relationship rotation must fulfill focus and schedule the next stable interval")

    local seen = {}
    for offset = 0, 4 do
        state.time.absoluteMonth = 101 + offset
        local event = NpcEventService.SelectLocationEvent(state, "gym", {
            allowMajor = false,
            focusedNpcId = "zhou_xu",
            relationshipPostOnly = true,
        })
        assert(event and not seen[event.id],
            "a relationship pool must not repeat before all five events are used")
        seen[event.id] = true
        NpcEventService.ResolveEvent(state, event, event.choices[1])
    end
    state.time.absoluteMonth = 106
    assert(NpcEventService.SelectLocationEvent(state, "gym", {
        allowMajor = false,
        focusedNpcId = "zhou_xu",
        relationshipPostOnly = true,
    }) == nil, "the next cycle must respect each event's twelve-month cooldown")
    end)()

    ;(function()
        local delayedAccident = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
        delayedAccident.history = {{
            absoluteMonth = 120, year = 10, month = 12,
            selectedChoiceId = "level_four_surgery_shoulder",
        }}
        delayedAccident.majorMedicalEventPolicy.levelFourSurgeryHistoryMigrated = nil
        delayedAccident.time = { absoluteMonth = 121, year = 11, month = 1 }
        delayedAccident.currentLedger = { events = {}, statChanges = {} }
        assert(not CarAccidentService.CheckAfterSettlement(delayedAccident)
            and delayedAccident.majorMedicalEventPolicy.lastLevelFourSurgeryMonth == 120,
            "old saves must recover the latest forced level-four surgery month")
        delayedAccident.time = { absoluteMonth = 125, year = 11, month = 5 }
        assert(not CarAccidentService.CheckAfterSettlement(delayedAccident),
            "a car accident must remain delayed before six full months have elapsed")
        delayedAccident.time = { absoluteMonth = 126, year = 11, month = 6 }
        assert(CarAccidentService.CheckAfterSettlement(delayedAccident),
            "a delayed car accident may trigger once six full months have elapsed")

        local fatherPriorityState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
        fatherPriorityState.time = { absoluteMonth = 126, year = 11, month = 6 }
        fatherPriorityState.currentLedger = { events = {}, statChanges = {} }
        fatherPriorityState.majorMedicalEventPolicy.fatherSurgeryDeferralCount = 1
        fatherPriorityState.majorMedicalEventPolicy.fatherLastSurgeryDeferralYear = 10
        assert(not CarAccidentService.CheckAfterSettlement(fatherPriorityState),
            "a pending annual father deferral must keep the car accident from stealing priority")

        local insured = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
        insured.time.absoluteMonth, insured.time.month = 121, 1
        insured.time.year = 11
        insured.currentLedger = { events = {}, statChanges = {} }
        insured.economy.balance = 10000
        assert(CarAccidentService.CheckAfterSettlement(insured)
            and insured.carAccidentState.hadInsurance
            and insured.carAccidentState.insuranceReason == "employee"
            and CarAccidentService.ActualCost(insured, 8000) == 3200,
            "a formal job accident must snapshot the 60% medical insurance reduction")
        assert(not CarAccidentService.UnlockLoan(insured, "treatment_unknown"),
            "car-accident loans must reject purposes outside the active event")
        local oldHealth = insured.liveState.health
        assert(CarAccidentService.PayTreatment(insured, "surgery")
            and insured.economy.balance == 6800
            and insured.liveState.health == oldHealth - 20
            and insured.liveState.maxHealth == 95
            and ActiveBuffSystem.GetById(insured, "post_surgery_recovery"),
            "surgery must charge the insured price and persist recovery/cap loss")
        assert(not CarAccidentService.UnlockLoan(insured, "treatment_surgery")
            and not CarAccidentService.BorrowForTreatment(insured, "surgery"),
            "a resolved car accident must reject stale treatment-loan callbacks")

        local uninsured = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {
            identityId = "freelancer",
        })
        uninsured.time.absoluteMonth, uninsured.time.month = 121, 1
        uninsured.time.year = 11
        uninsured.currentLedger = { events = {}, statChanges = {} }
        assert(CarAccidentService.CheckAfterSettlement(uninsured)
            and not uninsured.carAccidentState.hadInsurance
            and uninsured.carAccidentState.insuranceReason == "freelancer"
            and CarAccidentService.ActualCost(uninsured, 8000) == 8000,
            "freelancers must remain uninsured for the snapshotted accident")
        assert(CarAccidentService.ChooseNoMoney(uninsured)
            and uninsured.liveState.maxHealth == 70
            and uninsured.carAccidentState.legInjuryType == "severe_injury",
            "no treatment must reduce the existing health cap rather than assigning a fixed cap")
        uninsured.time.absoluteMonth = 123
        assert(CarAccidentService.CheckAfterSettlement(uninsured)
            and uninsured.carAccidentState.pendingForcedEvent == "prosthesis_offer",
            "the prosthesis offer must trigger two months after declining treatment")
        assert(CarAccidentService.UnlockLoan(uninsured, "prosthesis_basic")
            and CarAccidentService.InstallProsthesis(uninsured, "basic", true)
            and uninsured.liveState.maxHealth == 85
            and uninsured.carAccidentState.legInjuryType == "basic_prosthesis"
            and DebtSystem.FindBySource(uninsured, "car_accident_prosthesis_basic"),
            "a prosthesis loan must pay the provider directly and create persistent debt")
        assert(not CarAccidentService.UnlockLoan(uninsured, "prosthesis_basic")
            and not CarAccidentService.InstallProsthesis(uninsured, "basic", true),
            "a consumed prosthesis loan must not be reused after installation")

        local postponed = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
        postponed.time.absoluteMonth, postponed.time.month = 121, 1
        postponed.time.year = 11
        postponed.currentLedger = { events = {}, statChanges = {} }
        postponed.economy.balance = 20000
        CarAccidentService.CheckAfterSettlement(postponed)
        CarAccidentService.ChooseNoMoney(postponed)
        postponed.time.absoluteMonth, postponed.time.month = 123, 3
        CarAccidentService.CheckAfterSettlement(postponed)
        assert(CarAccidentService.PostponeProsthesis(postponed)
            and CarAccidentService.CanInstallAtHospital(postponed)
            and not CarAccidentService.CheckAfterSettlement(postponed),
            "postponing the prosthesis must dismiss the forced reminder permanently")
        postponed.time.absoluteMonth, postponed.time.month = 124, 4
        assert(not CarAccidentService.CheckAfterSettlement(postponed),
            "a dismissed prosthesis offer must not return in a later month")
        postponed.currentLedger = {
            year = 1, month = 6, facts = {}, statChanges = {}, stateHistory = {},
            trainingPreview = { minimum = 4, maximum = 7 },
        }
        HealthLocationEngine.GenerateMonth(postponed, postponed.currentLedger)
        local hospital = FindHealthLocation(postponed, "HOSPITAL")
        local hasProsthesisEntry = false
        for _, choice in ipairs(hospital.event.choices or {}) do
            if choice.id == "install_prosthesis" then hasProsthesisEntry = true end
        end
        assert(hasProsthesisEntry
            and HealthLocationEngine.CommitLocationEntry(postponed, "HOSPITAL", false)
            and CarAccidentService.OpenProsthesisAtHospital(postponed)
            and postponed.carAccidentState.pendingForcedEvent == nil
            and postponed.phase ~= "CAR_ACCIDENT_PROSTHESIS_OFFER"
            and HealthLocationEngine.ActionsUsed(postponed, postponed.currentLedger) == 0,
            "hospital prosthesis must stay in its location modal without entering a forced phase")
        assert(CarAccidentService.InstallProsthesis(postponed, "basic", false)
            and HealthLocationEngine.CompletePendingAction(postponed, "HOSPITAL")
            and HealthLocationEngine.ActionsUsed(postponed, postponed.currentLedger) == 1,
            "installing a prosthesis at hospital must consume exactly one monthly action")

        local accidentDto = SaveCodec.ToPersistence(uninsured, 1)
        local restored = accidentDto and SaveCodec.Restore(accidentDto) or nil
        assert(restored.carAccidentState.legInjuryType == "basic_prosthesis"
            and restored.carAccidentState.hadInsurance == false
            and DebtSystem.FindBySource(restored, "car_accident_prosthesis_basic"),
            "car accident insurance, injury route and debt must survive save/load")
    end)()

    (function()
        local capState = NewState()
        local clearCap = UnifiedState.CalculateHealthCap(capState)
        assert(clearCap.effective == 100 and clearCap.highestAnomalyLevel == 0,
            "a body without ordinary anomalies must keep a full temporary health cap")
        capState.activeAnomalies.waist = {
            part = "腰部", level = 2, remainingMonths = 2, diagnosed = true,
        }
        UnifiedState.RecalculateHealthCap(capState)
        assert(capState.liveState.maxHealth == 85,
            "a level-two ordinary anomaly must set the temporary health cap to eighty-five")
        capState.activeAnomalies.wrist = {
            part = "手腕", level = 1, remainingMonths = 1, diagnosed = true,
        }
        UnifiedState.RecalculateHealthCap(capState)
        assert(capState.liveState.maxHealth == 80,
            "one additional anomalous part must reduce the temporary cap by five")
        capState.activeAnomalies.shoulder = {
            part = "肩部", level = 1, remainingMonths = 1, diagnosed = true,
        }
        capState.activeAnomalies.knee = {
            part = "膝部", level = 1, remainingMonths = 1, diagnosed = true,
        }
        UnifiedState.RecalculateHealthCap(capState)
        assert(capState.liveState.maxHealth == 75,
            "additional-part health-cap loss must stop after ten points")

        local layeredCap = NewState()
        layeredCap.liveState = {
            health = 82, energy = 41, stress = 63,
            permanentMaxHealth = 85, maxHealth = 85,
        }
        layeredCap.activeAnomalies.knee = {
            part = "膝部", level = 2, remainingMonths = 2, diagnosed = true,
        }
        UnifiedState.RecalculateHealthCap(layeredCap)
        assert(layeredCap.liveState.maxHealth == 85 and layeredCap.liveState.health == 82,
            "an equal temporary cap must not bypass or damage the permanent cap")
        layeredCap.activeAnomalies.knee.level = 3
        UnifiedState.RecalculateHealthCap(layeredCap)
        assert(layeredCap.liveState.maxHealth == 70 and layeredCap.liveState.health == 70,
            "a lower temporary cap must clamp current health without changing permanent capacity")
        UnifiedState.AdjustAnomaly(
            layeredCap, nil, "cap_recovery_test", "knee", { levelDelta = -1 }
        )
        assert(layeredCap.liveState.maxHealth == 85
            and layeredCap.liveState.health == 70
            and layeredCap.liveState.permanentMaxHealth == 85,
            "injury recovery must reopen capacity without automatically restoring current health")
        layeredCap.specialHealthCapPenalties.dental = 5
        UnifiedState.RecalculateHealthCap(layeredCap)
        assert(layeredCap.liveState.maxHealth == 80,
            "special temporary conditions must apply after permanent and ordinary injury caps")

        local legacyCap = NewState()
        legacyCap.liveState = { health = 68, energy = 41, stress = 63, maxHealth = 85 }
        UnifiedState.Ensure(legacyCap)
        assert(legacyCap.liveState.permanentMaxHealth == 85,
            "legacy saves must migrate their old maxHealth into the permanent cap")

        local staged = NewState()
        staged.time = { absoluteMonth = 10, month = 10, year = 1 }
        staged.activeAnomalies.waist = {
            part = "腰部", level = 3, remainingMonths = 2,
            createdMonth = 10, diagnosed = true,
        }
        staged.bodyImpressions = { scores = { recoveryScore = 50 } }

        UnifiedState.BeginMonth(staged)
        assert(staged.activeAnomalies.waist.level == 3
            and staged.activeAnomalies.waist.remainingMonths == 2,
            "an anomaly must not recover in the month in which it appears")

        staged.time.absoluteMonth, staged.time.month = 11, 11
        UnifiedState.BeginMonth(staged)
        assert(staged.activeAnomalies.waist.level == 3
            and staged.activeAnomalies.waist.remainingMonths == 1,
            "natural recovery must only reduce the current stage countdown")

        staged.time.absoluteMonth, staged.time.month = 12, 12
        UnifiedState.BeginMonth(staged)
        assert(staged.activeAnomalies.waist.level == 2
            and staged.activeAnomalies.waist.remainingMonths == 2,
            "an anomaly must drop one level only after its stage countdown ends")

        staged.activeAnomalies.waist.level = 1
        staged.activeAnomalies.waist.remainingMonths = 1
        staged.activeAnomalies.waist.createdMonth = 12
        staged.time.absoluteMonth, staged.time.month = 13, 1
        UnifiedState.BeginMonth(staged)
        assert(not staged.activeAnomalies.waist
            and staged.bodyRecoveryPhases.waist
            and staged.bodyRecoveryPhases.waist.remainingMonths == 2,
            "a cleared level-one anomaly must enter a two-month recovery phase")

        local recoverySave = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
        recoverySave.bodyRecoveryPhases.waist = {
            part = "腰部", remainingMonths = 2, sourceLevel = 1, createdMonth = 13,
        }
        local recoveryDto = SaveCodec.ToPersistence(recoverySave, 1)
        local restoredRecovery = recoveryDto and SaveCodec.Restore(recoveryDto) or nil
        assert(restoredRecovery
            and restoredRecovery.bodyRecoveryPhases.waist
            and restoredRecovery.bodyRecoveryPhases.waist.remainingMonths == 2,
            "body recovery phases must survive save and load")

        UnifiedState.ApplyAbnormalPart(staged, staged.currentLedger, "reinjury", {
            partId = "waist", label = "腰部", level = 1, duration = 1,
        })
        assert(staged.activeAnomalies.waist.level == 2
            and not staged.bodyRecoveryPhases.waist,
            "an injury recurring during recovery must restart at no lower than level two")

        local frozen = NewState()
        frozen.time = { absoluteMonth = 2, month = 2, year = 1 }
        frozen.activeAnomalies.knee = {
            part = "膝部", level = 2, remainingMonths = 2,
            createdMonth = 1, diagnosed = true,
        }
        frozen.liveState.stress = 85
        frozen.bodyImpressions = { scores = { recoveryScore = 10 } }
        UnifiedState.BeginMonth(frozen)
        assert(frozen.liveState.stress >= 80
            and frozen.activeAnomalies.knee.remainingMonths == 2
            and frozen.lastBodyRecovery.frozenParts[1] == "knee",
            "stress at or above eighty must freeze staged anomaly recovery")

        local treated = NewState()
        treated.time = { absoluteMonth = 4, month = 4, year = 1 }
        treated.activeAnomalies.shoulder = {
            part = "肩部", level = 3, remainingMonths = 1,
            createdMonth = 3, diagnosed = true,
        }
        UnifiedState.AdjustAnomaly(
            treated, treated.currentLedger, "hospital_test", "shoulder", { levelDelta = -1 }
        )
        assert(treated.activeAnomalies.shoulder.level == 2
            and treated.activeAnomalies.shoulder.remainingMonths == 2,
            "hospital treatment must reduce one level and reset the new stage countdown")

        local felt = NewState()
        felt.bodyRecoveryPhases = {}
        felt.activeAnomalies.knee = {
            part = "膝部", level = 3, remainingMonths = 2, diagnosed = true,
        }
        local trainingEffects = BodyInjurySystem.TrainingEffects(felt)
        assert(trainingEffects.partId == "knee"
            and trainingEffects.growthMultiplier == 0.6
            and trainingEffects.extraEnergyCost == 4,
            "level-three injuries must materially reduce growth and increase training energy cost")
        felt.bodyRecoveryPhases.waist = {
            part = "腰部", remainingMonths = 2,
        }
        assert(BodyInjurySystem.EventWeightMultiplier(felt, "waist") == 1.6,
            "a recovering body part must receive the configured recurrence weight")
        local warningEvent = {
            category = "body", partId = "knee",
            choices = { { id = "push", text = "继续", highConsumption = true } },
        }
        BodyInjurySystem.DecorateEvent(felt, warningEvent)
        assert(warningEvent.choices[1].injuryWarning
            and warningEvent.choices[1].injuryWarning:find("膝部异常 Lv.3", 1, true),
            "dangerous choices must expose the active injury warning to the UI")
        local feedbackLedger = {
            selectedResultText = { "训练完成。" },
            bodyConditionChanges = {
                { kind = "LEVEL_WORSENED", partId = "knee", part = "膝部", level = 3 },
            },
        }
        BodyInjurySystem.AppendChoiceFeedback(
            felt, feedbackLedger, warningEvent, warningEvent.choices[1], 0
        )
        assert(#feedbackLedger.selectedResultText == 3
            and feedbackLedger.selectedResultText[2]:find("膝部", 1, true)
            and feedbackLedger.selectedResultText[3] == "【膝部异常升至 Lv.3】",
            "body-event results must include both physical feedback and level-change feedback")

        local serious = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
        serious.time.absoluteMonth, serious.time.month = 10, 10
        serious.activeAnomalies.shoulder = {
            part = "肩部", level = 4, remainingMonths = 2, diagnosed = true,
        }
        local seriousLedger = { year = 1, month = 10, statChanges = {} }
        assert(SeriousInjuryService.CreateFromLevelFour(
            serious, seriousLedger, "test:serious_injury"
        ) and serious.seriousBodyInjuries.shoulder
            and not serious.activeAnomalies.shoulder,
            "a level-four anomaly must convert into a separately persisted serious injury")
        local treatmentEvent = SeriousInjuryService.BuildPendingEvent(serious)
        assert(treatmentEvent and #treatmentEvent.choices == 3
            and treatmentEvent.choices[1].cost == 450
            and treatmentEvent.choices[2].cost == 440
            and treatmentEvent.choices[2].insuranceQuote.covered,
            "shoulder surgery must expose its employee-insured actual cost")

        local economicTreatment = GameState.CreateNew(
            "JUST_TRY", "KEEP_REGULAR", { 2, 2 }
        )
        economicTreatment.time.absoluteMonth, economicTreatment.time.month = 2, 2
        economicTreatment.economy.balance = 2000
        economicTreatment.activeAnomalies.shoulder = {
            part = "肩部", level = 4, remainingMonths = 2, diagnosed = true,
        }
        assert(SeriousInjuryService.CreateFromLevelFour(
            economicTreatment, nil, "test:economic_treatment"
        ) and MonthEngine.PrepareMonth(economicTreatment)
            and economicTreatment.currentLedger.responseEvent.id
                == "serious_injury_treatment_shoulder"
            and MonthEngine.ResolveMonth(
                economicTreatment, "serious_conservative_shoulder"
            ) and economicTreatment.economy.totalSpent >= 450
            and economicTreatment.seriousBodyInjuries.shoulder.status
                == "recovering_conservative",
            "forced serious-injury treatment must charge the configured amount and start recovery")
        local healthBeforeSurgery = serious.liveState.health
        assert(SeriousInjuryService.ResolveTreatment(
            serious, seriousLedger, "shoulder", "surgery", "test:surgery"
        ) and serious.seriousBodyInjuries.shoulder.status == "recovering_surgery"
            and serious.seriousBodyInjuries.shoulder.remainingMonths == 3
            and serious.liveState.health == healthBeforeSurgery - 8,
            "surgery must start its configured recovery and apply the short-term health cost")
        local seriousDto = SaveCodec.ToPersistence(serious, 1)
        local restoredSerious = seriousDto and SaveCodec.Restore(seriousDto) or nil
        assert(restoredSerious
            and restoredSerious.seriousBodyInjuries.shoulder
            and restoredSerious.seriousBodyInjuries.shoulder.remainingMonths == 3,
            "serious injury treatment state must survive save and load")
        for month = 11, 13 do
            serious.time.absoluteMonth, serious.time.month = month, ((month - 1) % 12) + 1
            SeriousInjuryService.AdvanceMonth(serious)
        end
        assert(not serious.seriousBodyInjuries.shoulder
            and serious.bodyRecoveryPhases.shoulder
            and serious.bodyRecoveryPhases.shoulder.remainingMonths == 2,
            "completed serious-injury treatment must transition into ordinary recovery phase")

        local deferred = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
        deferred.activeAnomalies.wrist = {
            part = "手腕", level = 4, remainingMonths = 2, diagnosed = true,
        }
        assert(SeriousInjuryService.CreateFromLevelFour(deferred, nil, "test:defer")
            and SeriousInjuryService.ResolveTreatment(
                deferred, nil, "wrist", "defer", "test:defer"
            ) and not SeriousInjuryService.BuildPendingEvent(deferred)
            and SeriousInjuryService.HospitalEvent(deferred),
            "deferral must dismiss the forced prompt while retaining hospital treatment access")

        local coldState = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 })
        coldState.time.absoluteMonth, coldState.time.month = 5, 5
        local coldLedger = { year = 1, month = 5, statChanges = {} }
        assert(ColdConditionService.SetStage(
            coldState, coldLedger, "cold", "test:cold"
        ) and coldState.liveState.maxHealth == 90
            and coldState.liveState.health <= 90,
            "a cold must cap health at 90 without restoring current health")
        coldState.activeAnomalies.knee = {
            part = "膝部", level = 2, remainingMonths = 2, diagnosed = true,
        }
        UnifiedState.RecalculateHealthCap(coldState, coldLedger, "test:combined_cap")
        assert(coldState.liveState.maxHealth == 85,
            "disease and ordinary injury caps must use the stricter shared health cap")
        coldState.activeAnomalies = {}
        UnifiedState.RecalculateHealthCap(coldState, coldLedger, "test:cold_cap")
        local highRisk = ColdConditionService.GetRisk(coldState, "high_intensity")
        assert(highRisk.suddenDeathChance < 0.01
            and ColdConditionService.FormatChance(highRisk.suddenDeathChance) == "<0.01%",
            "ordinary cold sudden-death risk must remain near zero and display transparently")
        local ordinaryOnset = ColdConditionService.OnsetChance(coldState)
        local ordinaryRecovery = ColdConditionService.GetRisk(coldState, "rest").recoverChance
        coldState.bodyImpressions = {
            bodyType = "山岳", scores = { recoveryScore = 100 },
        }
        local strongOnset = ColdConditionService.OnsetChance(coldState)
        local strongRecovery = ColdConditionService.GetRisk(coldState, "rest").recoverChance
        assert(strongOnset < ordinaryOnset and strongRecovery > ordinaryRecovery,
            "recovery and body type must materially improve disease resistance")
        local riskyChoice = { id = "test_training", highIntensity = true }
        ColdConditionService.DecorateChoice(coldState, riskyChoice, coldLedger)
        ColdConditionService.RecordAction(coldState, coldLedger, riskyChoice)
        assert(coldLedger.coldHighestRisk == riskyChoice.coldRiskSnapshot
            and riskyChoice.coldRiskHint == nil,
            "ordinary choices must retain one risk snapshot without exposing verbose risk copy")
        local exhaustionEvent = { id = "energy_zero_warning", choices = {
            { id = "energy_zero_rest", coldRest = true },
            { id = "energy_zero_keep_training", highIntensity = true, gameOver = true },
        } }
        ColdConditionService.DecorateEvent(coldState, exhaustionEvent, coldLedger)
        assert(exhaustionEvent.choices[1].coldRiskHint == nil
            and exhaustionEvent.choices[2].coldRiskHint
            and exhaustionEvent.choices[2].coldRiskHint:find("游戏模拟猝死概率", 1, true),
            "only the continue-training option in an exhaustion event may show cold risk copy")
        local hospitalHealth = coldState.liveState.health
        assert(ColdConditionService.ApplyHospitalRelief(coldState, coldLedger)
            and ColdConditionService.Stage(coldState) == "cold"
            and coldState.liveState.health == hospitalHealth,
            "hospital symptom relief must not directly cure the cold or secretly alter health")
        local restLedger = { year = 1, month = 5, statChanges = {} }
        local restChoice = { id = "cold_rest_at_home", coldRest = true }
        local restOutcome = ColdConditionService.ResolveMonth(
            coldState, restLedger, restChoice,
            { death = 101, cardiac = 101, recover = 0, worsen = 101 }
        )
        assert(restOutcome and ColdConditionService.Stage(coldState) == "post_infection"
            and coldState.liveState.maxHealth == 95,
            "sufficient rest must be able to move a cold into post-infection recovery")
        ColdConditionService.SetStage(coldState, coldLedger, nil, "test:reset_cold")
        ColdConditionService.SetStage(coldState, coldLedger, "cold", "test:long_cold")
        for month = 5, 7 do
            coldState.time.absoluteMonth, coldState.time.month = month, month
            ColdConditionService.ResolveMonth(coldState,
                { year = 1, month = month, statChanges = {} },
                { id = "keep_going" },
                { death = 101, cardiac = 101, recover = 101, worsen = 101 })
        end
        assert(ColdConditionService.Stage(coldState) == "pneumonia"
            and coldState.liveState.maxHealth == 68,
            "an infection that remains unresolved for three months must become pneumonia")
        ColdConditionService.SetStage(
            coldState, coldLedger, "suspected_cardiac", "test:cardiac"
        )
        assert(coldState.liveState.maxHealth == 60
            and ColdConditionService.ResolveCardiacCheck(coldState, coldLedger, 100)
            and ColdConditionService.Stage(coldState) == "post_infection",
            "cardiac examination must support ruling out myocarditis into recovery")
        ColdConditionService.SetStage(
            coldState, coldLedger, "myocarditis", "test:myocarditis"
        )
        local lockedChoice = { id = "test_heavy", highIntensity = true }
        ColdConditionService.DecorateChoice(coldState, lockedChoice, coldLedger)
        assert(coldState.liveState.maxHealth == 40 and lockedChoice.coldActionBlocked,
            "confirmed myocarditis must cap health at 40 and lock high-intensity training")
        local coldDto = SaveCodec.ToPersistence(coldState, 1)
        local restoredCold = coldDto and SaveCodec.Restore(coldDto) or nil
        assert(restoredCold and restoredCold.coldCondition
            and restoredCold.coldCondition.stage == "myocarditis",
            "cold and myocarditis state must survive save restoration")
    end)()

    -- Legacy interactive-work-order regression block is retained as migration
    -- documentation, but version 4 uses automatic shifts and journal draws.
    if false then (function()
        local partTimeState = GameState.CreateNew(
            "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {}
        )
        partTimeState.currentLedger = {
            year = 1, month = 1, statChanges = {},
            healthLocationActionsUsed = 99,
        }
        local ledger = partTimeState.currentLedger
        local initialBalance = EconomySystem.Balance(partTimeState)
        local initialEnergy = partTimeState.liveState.energy
        local healthActionsBefore = ledger.healthLocationActionsUsed
        local status = GymPartTimeService.Status(partTimeState)
        assert(status.used == 0 and status.remaining == 2 and status.canStart,
            "gym part-time work must begin each month with two independent shifts")
        local interactionTypes, hasHigh, hasLow = {}, false, false
        for _, definition in pairs(GymPartTimeData.Events) do
            interactionTypes[definition.interactionType] = true
            hasHigh = hasHigh or definition.priority == 3
            hasLow = hasLow or definition.priority == 1
        end
        assert(interactionTypes.SELECT_ITEM and interactionTypes.MATCH
            and interactionTypes.FIND_OBJECT and interactionTypes.HOLD
            and interactionTypes.DRAG_CLEAN and interactionTypes.TIMING
            and hasHigh and hasLow and #GymPartTimeData.NpcEvents >= 4
            and #GymPartTimeData.NpcStickers >= 3
            and #GymPartTimeData.DecorativeStickers == 3,
            "the event pool must provide five tactile interactions, priorities, and NPC gameplay")

        local legacyPartTimeState = GameState.CreateNew(
            "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {}
        )
        legacyPartTimeState.gymPartTimeState.monthKey = "1-01"
        legacyPartTimeState.gymPartTimeState.currentShift = {
            tasks = { { id = "front_desk", completed = false } }, settled = false,
        }
        local legacyStatus = GymPartTimeService.Status(legacyPartTimeState)
        assert(legacyStatus.currentShift == nil and legacyStatus.used == 0
            and legacyPartTimeState.gymPartTimeState.legacyShiftMigrated == true,
            "an unfinished legacy three-task shift must migrate without charging a chance")

        local tickProbeState = GameState.CreateNew(
            "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {}
        )
        assert(GymPartTimeService.StartShift(
            tickProbeState, { npcRoll = 101, stickerRoll = 101 }
        ))
        local tickChanged, _, structureChanged = GymPartTimeService.Tick(tickProbeState, 0)
        local secondChanged, _, secondStructureChanged =
            GymPartTimeService.Tick(tickProbeState, 1000)
        assert(tickChanged and structureChanged == false
            and secondChanged and secondStructureChanged == false,
            "ordinary countdown ticks must update labels without rebuilding the shift page")
        GymPartTimeService.CancelShift(tickProbeState)

        local cancelled = assert(GymPartTimeService.StartShift(
            partTimeState, { npcRoll = 101 }
        ))
        assert(cancelled.version == 3 and #cancelled.events == 2
            and cancelled.totalEventsTarget >= 5 and cancelled.totalEventsTarget <= 7
            and cancelled.decorativeStickerId ~= nil,
            "a dynamic shift must begin with two events and target five to seven total events")
        assert(GymPartTimeService.ActivateEvent(partTimeState, cancelled.events[1].id))
        GymPartTimeService.CancelShift(partTimeState)
        status = GymPartTimeService.Status(partTimeState)
        assert(status.used == 0 and status.remaining == 2
            and EconomySystem.Balance(partTimeState) == initialBalance,
            "leaving a partial shift must neither consume a chance nor pay wages")

        -- Five deterministic shift simulations protect the core promise of the
        -- minigame: changing queues, no duplicate event within one shift, and
        -- several different interaction rhythms rather than a fixed route.
        math.randomseed(20260811)
        local combinations, seenTypes = {}, {}
        for sample = 1, 5 do
            local sampleState = GameState.CreateNew(
                "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {}
            )
            local sampleShift = assert(GymPartTimeService.StartShift(
                sampleState, { npcRoll = 101, stickerRoll = 101 }
            ))
            GymPartTimeService.Tick(sampleState, 0)
            for secondTick = 1, 70 do
                GymPartTimeService.Tick(sampleState, secondTick * 1000)
            end
            local ids, unique = {}, {}
            for _, event in ipairs(sampleShift.events or {}) do
                assert(not unique[event.definitionId],
                    "one shift must not repeat the same event definition")
                unique[event.definitionId] = true
                seenTypes[event.interactionType] = true
                table.insert(ids, event.definitionId)
            end
            combinations[table.concat(ids, ">")] = true
        end
        local combinationCount, typeCount = 0, 0
        for _ in pairs(combinations) do combinationCount = combinationCount + 1 end
        for _ in pairs(seenTypes) do typeCount = typeCount + 1 end
        assert(combinationCount >= 2 and typeCount >= 5,
            "five simulated shifts must vary their event order and expose five interaction types")

        local first = assert(GymPartTimeService.StartShift(
            partTimeState, { npcRoll = 101 }
        ))
        GymPartTimeService.Tick(partTimeState, 0)
        for second = 1, 12 do GymPartTimeService.Tick(partTimeState, second * 1000) end
        assert(first.generatedCount >= 3,
            "new events must appear while a dynamic shift is running")
        local pendingCount = 0
        for _, event in ipairs(first.events) do
            if event.state == "pending" then pendingCount = pendingCount + 1 end
        end
        assert(pendingCount <= 3, "a shift must never expose more than three pending events")
        for second = 13, 70 do GymPartTimeService.Tick(partTimeState, second * 1000) end
        assert(first.completed and first.expiredCount > 0,
            "a shift must end normally even when some events are omitted")
        local settled = assert(GymPartTimeService.SettleShift(partTimeState, ledger))
        local paidBalance = EconomySystem.Balance(partTimeState)
        assert(paidBalance == initialBalance + settled.totalReward
            and GymPartTimeService.Status(partTimeState).used == 1
            and partTimeState.liveState.energy == initialEnergy - 5,
            "a completed shift must pay once, consume one chance, and cost energy")
        GymPartTimeService.SettleShift(partTimeState, ledger)
        assert(EconomySystem.Balance(partTimeState) == paidBalance,
            "settling the same shift twice must not duplicate wages")
        assert(partTimeState.liveState.energy == initialEnergy - 5,
            "settling the same shift twice must not duplicate the energy cost")
        GymPartTimeService.LeaveSettlement(partTimeState)

        local second = assert(GymPartTimeService.StartShift(
            partTimeState, { npcRoll = 101 }
        ))
        GymPartTimeService.Tick(partTimeState, 0)
        for secondTick = 1, 70 do
            GymPartTimeService.Tick(partTimeState, secondTick * 1000)
        end
        assert(GymPartTimeService.SettleShift(partTimeState, ledger))
        GymPartTimeService.LeaveSettlement(partTimeState)
        status = GymPartTimeService.Status(partTimeState)
        assert(status.used == 2 and status.remaining == 0 and not status.canStart
            and GymPartTimeService.StartShift(partTimeState) == nil,
            "the third gym part-time shift in one month must be unavailable")
        assert(partTimeState.liveState.energy == initialEnergy - 10,
            "two completed gym part-time shifts must consume energy twice")
        assert(ledger.healthLocationActionsUsed == healthActionsBefore,
            "gym part-time work must never touch health-location action usage")

        local partTimeDto = SaveCodec.ToPersistence(partTimeState, 1)
        local restoredPartTime = partTimeDto and SaveCodec.Restore(partTimeDto) or nil
        assert(restoredPartTime
            and GymPartTimeService.Status(restoredPartTime).used == 2,
            "gym part-time monthly usage must survive save restoration")
        GameState.AdvanceMonth(restoredPartTime)
        status = GymPartTimeService.Status(restoredPartTime)
        assert(status.used == 0 and status.remaining == 2,
            "advancing the month must independently restore two part-time shifts")
    end)() end

    (function()
        local partTimeState = GameState.CreateNew(
            "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {}
        )
        partTimeState.currentLedger = { year = 1, month = 1, statChanges = {},
            healthLocationActionsUsed = 7 }
        local ledger = partTimeState.currentLedger
        local balanceBefore = EconomySystem.Balance(partTimeState)
        local energyBefore = partTimeState.liveState.energy
        local shift = assert(GymPartTimeService.StartShift(partTimeState))
        assert(shift.version == GymPartTimeData.Version
            and shift.duration == 10 and shift.remainingTime == 10
            and not shift.events and not shift.completed,
            "automatic gym shifts must not expose legacy manual work orders")
        GymPartTimeService.Tick(partTimeState, 0)
        for second = 1, 40 do GymPartTimeService.Tick(partTimeState, second * 1000) end
        assert(shift.completed and #(shift.discoveries or {}) >= 1
            and #(shift.discoveries or {}) <= 3,
            "a completed automatic shift must prepare one to three journal discoveries")
        local unlockedBefore = GymPartTimeService.Status(partTimeState).journalCount
        GymPartTimeService.CancelShift(partTimeState)
        assert(GymPartTimeService.Status(partTimeState).journalCount == unlockedBefore
            and EconomySystem.Balance(partTimeState) == balanceBefore,
            "leaving before settlement must not grant wages or journal entries")

        shift = assert(GymPartTimeService.StartShift(partTimeState))
        GymPartTimeService.Tick(partTimeState, 0)
        for second = 1, 40 do GymPartTimeService.Tick(partTimeState, second * 1000) end
        local settled = assert(GymPartTimeService.SettleShift(partTimeState, ledger))
        assert(EconomySystem.Balance(partTimeState) == balanceBefore + settled.totalReward
            and partTimeState.liveState.energy == energyBefore - 5
            and GymPartTimeService.Status(partTimeState).used == 1
            and GymPartTimeService.Status(partTimeState).journalCount >= 1
            and ledger.healthLocationActionsUsed == 7,
            "settlement must atomically grant wages and journal entries without using location actions")
        local journalStatus = GymPartTimeService.Status(partTimeState)
        local newCategory = settled.discoveries and settled.discoveries[1]
            and settled.discoveries[1].category
        assert(newCategory and journalStatus.journalNewCategories[newCategory],
            "new journal discoveries must mark their category as unread")
        GymPartTimeService.MarkJournalCategorySeen(partTimeState, newCategory)
        assert(not GymPartTimeService.Status(partTimeState).journalNewCategories[newCategory],
            "opening a journal category must clear its unread marker")
        local paid = EconomySystem.Balance(partTimeState)
        GymPartTimeService.SettleShift(partTimeState, ledger)
        assert(EconomySystem.Balance(partTimeState) == paid,
            "automatic shift settlement must be idempotent")
        GymPartTimeService.LeaveSettlement(partTimeState)
        local fullStatus = GymPartTimeService.Status(partTimeState)
        assert(not fullStatus.canStart and fullStatus.canWatchAdForExtraShift,
            "using the base shift must expose one rewarded-ad extra shift")
        local extraShift = assert(GymPartTimeService.GrantRewardAdExtraShiftAndStart(partTimeState))
        assert(extraShift and GymPartTimeService.Status(partTimeState).maximum == 2
            and not GymPartTimeService.Status(partTimeState).canWatchAdForExtraShift,
            "reward completion must grant exactly one extra monthly shift and start it")
        GymPartTimeService.CancelShift(partTimeState)
        assert(GymPartTimeService.GrantRewardAdExtraShiftAndStart(partTimeState) == nil,
            "the rewarded-ad extra shift must not be granted twice in one month")
    end)()

    (function()
        local profileState = GameState.CreateNew(
            "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {}
        )
        profileState.economy.ownedItems.training_belt = true
        profileState.carAccidentState.permanentRecords.old_injury = true
        profileState.activeBuffs = {
            { id = "profile_temp", name = "测试恢复效果", category = "other",
                source = "test", remainingMonths = 2, monthlyEnergyDelta = 1 },
        }
        local profile = ProfileArchiveModel.Collect(profileState)
        assert(#profile.temporary >= 1 and #profile.longTerm >= 1
            and #profile.permanent == 1 and #profile.maintenance == 1
            and #profile.important <= 3,
            "profile archive model must separate current temporary, long-term, permanent, and maintenance data")
    end)()

    do
        local function LedgerFor(state, month, effectiveSessions)
            state.time.absoluteMonth = month
            state.time.year = 1
            state.time.month = month
            local ledger = {
                year = 1,
                month = month,
                facts = {},
                statChanges = {},
                trainingPreview = { minimum = 8, maximum = 8 },
                training = {
                    effectiveSessions = effectiveSessions,
                    actualVisits = effectiveSessions,
                    blocked = false,
                },
            }
            state.currentLedger = ledger
            return ledger
        end

        local function ResolveProjectEvent(state, ledger, choiceId)
            local event = assert(TrainingProjectService.BuildCandidate(state, ledger))
            assert(event.isTrainingProjectEvent and #event.choices == 2,
                "a training goal must use the existing event card with exactly two choices")
            ledger.responseEvent = event
            local selected = nil
            for _, choice in ipairs(event.choices) do
                if choice.id == choiceId then selected = choice break end
            end
            assert(selected, "the expected causal training-goal choice must exist")
            assert(EffectExecutor.ApplyAll(
                selected.effects, state, ledger, "choice:" .. selected.id
            ))
            assert(TrainingProjectService.ResolveEvent(state, ledger, event, selected),
                "the chosen monthly event must become this month's training-goal record")
            return event
        end

        local function CompleteProject(choiceIds, effectiveSessions)
            local projectState = GameState.CreateNew(
                "JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {}
            )
            local firstLedger = LedgerFor(projectState, 1, effectiveSessions[1])
            ResolveProjectEvent(projectState, firstLedger, choiceIds[1])
            assert(TrainingProjectService.SettleMonth(projectState, firstLedger))

            local projects = TrainingProjectService.Ensure(projectState)
            local phaseBeforeUnrelatedMonth = projects.active.currentPhase
            assert(TrainingProjectService.SettleMonth(projectState, {
                year = 1, month = 2, training = { effectiveSessions = 9 },
            }) == nil and projects.active.currentPhase == phaseBeforeUnrelatedMonth,
                "a month without the goal event must not advance the chain")

            local secondLedger = LedgerFor(projectState, 2, effectiveSessions[2])
            local secondEvent = ResolveProjectEvent(projectState, secondLedger, choiceIds[2])
            assert(secondEvent.body:find(firstLedger.trainingProject.actionText, 1, true)
                and secondEvent.body:find(firstLedger.trainingProject.status == "MET"
                    and "做到了" or "没有做到", 1, true),
                "the second event must state the first choice and its actual outcome")
            assert(TrainingProjectService.SettleMonth(projectState, secondLedger))

            local dto = assert(SaveCodec.ToPersistence(projectState, 1))
            projectState = assert(SaveCodec.Restore(cjson.decode(cjson.encode(dto))))

            local thirdLedger = LedgerFor(projectState, 3, effectiveSessions[3])
            local thirdEvent = ResolveProjectEvent(projectState, thirdLedger, choiceIds[3])
            assert(thirdEvent.body:find(secondLedger.trainingProject.actionText, 1, true),
                "the third event must name the decision that caused its current situation")
            local finalSnapshot = assert(TrainingProjectService.SettleMonth(projectState, thirdLedger))
            projects = TrainingProjectService.Ensure(projectState)
            assert(projects.active == nil and #projects.history == 1
                and finalSnapshot.completed == true,
                "the three-event training goal must complete once and leave active state")
            assert(TrainingProjectService.SettleMonth(projectState, thirdLedger) == finalSnapshot
                and #projects.history == 1,
                "training-goal settlement must be idempotent")
            local compact = HistoryArchive.CompactLedger(thirdLedger)
            assert(compact.trainingProject and compact.trainingProject.endingId,
                "the visible ending must survive history compaction")
            assert(thirdLedger.selectedResultText[#thirdLedger.selectedResultText]
                :find(finalSnapshot.endingTitle, 1, true),
                "the final event result must show its ending without a separate management screen")
            return projects.history[1]
        end

        local sustained = CompleteProject(
            { "restart_1_small", "restart_2_stabilize", "restart_3_keep" },
            { 1, 1, 1 }
        )
        assert(sustained.endingId == "SUSTAINED",
            "three stable successful events must produce the sustained ending")

        local adapted = CompleteProject(
            { "restart_1_small", "restart_2_stabilize", "restart_3_adapt" },
            { 1, 1, 1 }
        )
        assert(adapted.endingId == "ADAPTED",
            "choosing the adapted final route must produce the adapted ending")

        local deferred = CompleteProject(
            { "restart_1_small", "restart_2_retry", "restart_3_pause" },
            { 0, 0, 0 }
        )
        assert(deferred.endingId == "DEFERRED",
            "pausing an unsuccessful chain must produce the deferred ending")
    end

    print("[StateConsistency] all tests passed")
    return true
end

return StateConsistency
