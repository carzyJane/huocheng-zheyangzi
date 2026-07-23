local UI = require("urhox-libs/UI")
local SaveSystem = require("core.SaveSystem")
local GameState = require("core.GameState")
local MonthEngine = require("simulation.MonthEngine")
local AppView = require("ui.AppView")
local MonthlyScene = require("ui.MonthlyScene")
local UnifiedState = require("core.UnifiedState")
local HealthLocationEngine = require("simulation.HealthLocationEngine")
local GameOverResult = require("simulation.GameOverResult")
local Theme = require("ui.Theme")
local EconomySystem = require("simulation.EconomySystem")

local App = {}

-- 本地调试期间跳过“新建本人档案”和“本年度安排”。
-- 恢复正式开局流程时改为 false 即可，无需删除原有页面与回调。
local DEBUG_SKIP_PROFILE_AND_ANNUAL_PLAN = false
local DEBUG_INITIAL_WISH = "JUST_TRY"
local DEBUG_ANNUAL_COMMITMENT = "KEEP_REGULAR"
local DEBUG_ANNUAL_RANGE = { 2, 2 }

---@type table|nil
local state_ = nil
local pendingNewGame_ = nil
local mainViewProbeStartedAt_ = nil

local function NowMs()
    return GetTime():GetElapsedTime() * 1000
end

local function BuildEnteringView()
    return UI.Panel {
        width = "100%",
        height = "100%",
        pointerEvents = "box-none",
        justifyContent = "center",
        alignItems = "center",
        backgroundColor = Theme.backgroundSecondary,
        children = {
            UI.Panel {
                width = "86%",
                maxWidth = 420,
                paddingHorizontal = 18,
                paddingVertical = 22,
                gap = 8,
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                borderRadius = 0,
                backgroundColor = Theme.surface,
                children = {
                    UI.Label {
                        text = "正在把本人塞进这一年……",
                        fontSize = 15,
                        fontColor = Theme.text,
                    },
                    UI.Label {
                        text = "身体数据正在互相认识，稍等一下。",
                        fontSize = 10,
                        fontColor = Theme.muted,
                    },
                },
            },
        },
    }
end

local function Save()
    if state_ then
        SaveSystem.Save(state_)
    end
end

local function EnsureSceneObservationProgress()
    local progress = state_.sceneObservationProgress or {}
    progress.tutorialCompleted = progress.tutorialCompleted == true
    if progress.tutorialGuideCompleted == nil then
        progress.tutorialGuideCompleted = progress.tutorialCompleted
    else
        progress.tutorialGuideCompleted = progress.tutorialGuideCompleted == true
    end
    progress.tutorialSkipped = progress.tutorialSkipped == true
    progress.tutorialStep = math.max(1, math.min(3, progress.tutorialStep or 1))
    progress.discoveredHotspots = progress.discoveredHotspots or {}
    progress.discoveredHotspots.character = progress.discoveredHotspots.character == true
    progress.discoveredHotspots.equipment = progress.discoveredHotspots.equipment == true
    progress.discoveredHotspots.window = progress.discoveredHotspots.window == true
    progress.viewedObservationIds = progress.viewedObservationIds or {}
    progress.monthlyViewedHotspots = progress.monthlyViewedHotspots or {}
    progress.monthlyChangedHotspots = progress.monthlyChangedHotspots or {}
    state_.sceneObservationProgress = progress
    return progress
end

local function SyncSceneObservationState()
    if not state_ or not state_.initialized or not state_.currentLedger then return end
    local progress = EnsureSceneObservationProgress()
    local scene = MonthlyScene.Resolve(state_)
    local monthKey = scene.monthKey
    progress.monthlyViewedHotspots[monthKey] = progress.monthlyViewedHotspots[monthKey] or {
        character = false,
        equipment = false,
        window = false,
    }
    progress.monthlyChangedHotspots[monthKey] = progress.monthlyChangedHotspots[monthKey] or {
        character = false,
        equipment = false,
        window = false,
    }

    local previous = progress.lastSceneVariants
    if previous and progress.tutorialCompleted then
        for _, hotspot in ipairs({ "character", "equipment", "window" }) do
            local currentVariant = scene[hotspot .. "Variant"]
            if previous[hotspot] ~= currentVariant then
                progress.monthlyChangedHotspots[monthKey][hotspot] = true
                progress.monthlyViewedHotspots[monthKey][hotspot] = false
            end
        end
    end
    progress.lastSceneVariants = {
        character = scene.characterVariant,
        equipment = scene.equipmentVariant,
        window = scene.windowVariant,
    }
    progress.lastSceneMonthKey = monthKey
end

local function PrepareMonth()
    MonthEngine.PrepareMonth(state_)
    SyncSceneObservationState()
end

local function Contains(list, value)
    for _, item in ipairs(list or {}) do
        if item == value then return true end
    end
    return false
end

local function Render()
    local callbacks = {
        getBalance = function()
            return state_ and EconomySystem.Balance(state_) or 0
        end,
        onCreateGame = function(initialWish, commitment, annualRange, registration)
            if pendingNewGame_ then return end
            pendingNewGame_ = {
                initialWish = initialWish,
                commitment = commitment,
                annualRange = annualRange,
                registration = registration,
                stage = "release_setup",
                startedAt = NowMs(),
            }
        end,
        onNavigate = function(pageId)
            state_.currentPage = pageId
            if pageId == "LOCATIONS" then HealthLocationEngine.EnsureMonth(state_) end
            Save()
            Render()
        end,
        onResolveHealthLocation = function(locationId, choiceId)
            local result = HealthLocationEngine.Resolve(state_, locationId, choiceId)
            if result then
                SyncSceneObservationState()
                Save()
            end
            return result
        end,
        onResolveNpcLocationEvent = function(locationId, eventId, choiceId)
            local result = HealthLocationEngine.ResolveNpcIntro(
                state_, locationId, eventId, choiceId
            )
            if result then
                SyncSceneObservationState()
                Save()
            end
            return result
        end,
        onResolveTrainingLocation = function(trainingLocationId, choiceId)
            local result = HealthLocationEngine.ResolveTrainingLocation(
                state_, trainingLocationId, choiceId
            )
            if result then
                SyncSceneObservationState()
                Save()
            end
            return result
        end,
        onPurchaseVendingItem = function(itemId)
            local result = EconomySystem.PurchaseVending(state_, state_.currentLedger, itemId)
            if result and result.ok then Save() end
            return result
        end,
        onPurchaseStoreItem = function(itemId)
            local result = EconomySystem.PurchaseStoreItem(state_, state_.currentLedger, itemId)
            if result and result.ok then Save() end
            return result
        end,
        onUseMassageGun = function()
            local result = EconomySystem.UseMassageGun(state_, state_.currentLedger)
            if result and result.ok then Save() end
            return result
        end,
        onRefresh = function()
            Save()
            Render()
        end,
        onDiagnoseAnomalies = function()
            local ledger = state_.currentLedger
            if ledger and not ledger.settlement
                and HealthLocationEngine.IsServiceAvailable(state_, "HOSPITAL") then
                local result = HealthLocationEngine.Resolve(
                    state_, "HOSPITAL", "diagnose_anomalies"
                )
                if result then
                    SyncSceneObservationState()
                    Save()
                    Render()
                end
            end
        end,
        onDeferDiagnosis = function()
            UnifiedState.DeferDiagnosis(state_)
            local ledger = state_.currentLedger
            if ledger and not ledger.settlement then
                ledger.healthLocations = nil
                HealthLocationEngine.GenerateMonth(state_, ledger)
            end
            Save()
            Render()
        end,
        onProfileTabChange = function(tabId)
            state_.profileTabId = tabId
            state_.profileNpcId = nil
            Save()
        end,
        onOpenNpc = function(npcId)
            state_.currentPage = "PROFILE"
            state_.profileTabId = "RELATIONS"
            state_.profileNpcId = npcId
            Save()
            Render()
        end,
        onCloseNpc = function()
            state_.profileNpcId = nil
            state_.profileTabId = "RELATIONS"
            Save()
            Render()
        end,
        onPrepareMonth = function()
            PrepareMonth()
            Save()
            Render()
        end,
        onResolveMonth = function(choiceId)
            if MonthEngine.ResolveMonth(state_, choiceId) then
                SyncSceneObservationState()
                Save()
                Render()
            end
        end,
        onObserveScene = function(hotspot, observationId, monthKey)
            local progress = EnsureSceneObservationProgress()
            local completedBefore = progress.tutorialCompleted
            progress.discoveredHotspots[hotspot] = true
            if not Contains(progress.viewedObservationIds, observationId) then
                table.insert(progress.viewedObservationIds, observationId)
            end
            progress.monthlyViewedHotspots[monthKey] = progress.monthlyViewedHotspots[monthKey] or {}
            progress.monthlyViewedHotspots[monthKey][hotspot] = true
            progress.tutorialCompleted = progress.discoveredHotspots.character
                and progress.discoveredHotspots.equipment
                and progress.discoveredHotspots.window
            if hotspot == "character" then MonthEngine.MarkBodyAdviceViewed(state_) end
            Save()
            return progress.tutorialCompleted and not completedBefore
        end,
        onSceneTutorialNext = function()
            local progress = EnsureSceneObservationProgress()
            if progress.tutorialStep >= 3 then
                progress.tutorialGuideCompleted = true
            else
                progress.tutorialStep = progress.tutorialStep + 1
            end
            Save()
            Render()
        end,
        onSceneTutorialSkip = function()
            local progress = EnsureSceneObservationProgress()
            progress.tutorialSkipped = true
            progress.tutorialGuideCompleted = true
            Save()
            Render()
        end,
        onBeginNextYearPlan = function()
            if DEBUG_SKIP_PROFILE_AND_ANNUAL_PLAN then
                GameState.AdvanceMonth(state_)
                GameState.RegisterAnnualPlan(state_, DEBUG_ANNUAL_COMMITMENT, DEBUG_ANNUAL_RANGE)
                state_.currentYearReport = nil
                PrepareMonth()
                Save()
                Render()
            else
                -- 保留年度总结页面，在其上方打开下一年度计划弹窗。
                state_.phase = "ANNUAL_PLAN"
                Save()
                Render()
            end
        end,
        onRegisterAnnualPlan = function(commitment, annualRange)
            GameState.AdvanceMonth(state_)
            GameState.RegisterAnnualPlan(state_, commitment, annualRange)
            state_.currentYearReport = nil
            PrepareMonth()
            Save()
            Render()
        end,
        onNextMonth = function()
            if state_.time.month == 12 and state_.currentYearReport then
                state_.phase = "YEAR_REPORT"
            else
                GameState.AdvanceMonth(state_)
                PrepareMonth()
            end
            Save()
            Render()
        end,
        onRestartGame = function()
            if SaveSystem.Reset() then
                state_ = nil
                Render()
            end
        end,
    }

    local startedAt = NowMs()
    local root = AppView.Build(state_, callbacks)
    local buildMs = NowMs() - startedAt
    UI.SetRoot(root, true)
    if buildMs >= 8 then
        print(string.format("[Performance] AppView.Build %.1fms", buildMs))
    end
end

function App.Update()
    if mainViewProbeStartedAt_ then
        print(string.format(
            "[Performance] enter game visible %.1fms",
            NowMs() - mainViewProbeStartedAt_
        ))
        mainViewProbeStartedAt_ = nil
    end
    if not pendingNewGame_ then return end
    if pendingNewGame_.stage == "release_setup" then
        -- 不在按钮点击回调内部销毁按钮所在的整棵树。
        -- 先切到很轻的过渡页，下一帧再构建主界面。
        UI.SetRoot(BuildEnteringView(), true)
        pendingNewGame_.stage = "build_game"
        return
    end

    local request = pendingNewGame_
    pendingNewGame_ = nil
    local startedAt = NowMs()
    state_ = GameState.CreateNew(
        request.initialWish,
        request.commitment,
        request.annualRange,
        request.registration
    )
    PrepareMonth()
    Save()
    print(string.format(
        "[Performance] new game data ready %.1fms",
        NowMs() - startedAt
    ))
    mainViewProbeStartedAt_ = request.startedAt
    Render()
end

function App.Start()
    state_ = SaveSystem.Load()
    local needsUnifiedStateMigration = state_ and state_.initialized and state_.liveState == nil
    if DEBUG_SKIP_PROFILE_AND_ANNUAL_PLAN and (not state_ or not state_.initialized) then
        -- 正式的 BuildSetup / onCreateGame 入口仍保留，仅在调试模式下不展示。
        state_ = GameState.CreateNew(
            DEBUG_INITIAL_WISH,
            DEBUG_ANNUAL_COMMITMENT,
            DEBUG_ANNUAL_RANGE
        )
        PrepareMonth()
        Save()
    end
    if state_ and state_.initialized then
        UnifiedState.Ensure(state_)
        EconomySystem.Ensure(state_)
        if needsUnifiedStateMigration then
            MonthEngine.ReconcileCurrentLedger(state_)
        end
        if state_.phase == "GAME_OVER"
            and state_.currentYearReport
            and (not state_.currentYearReport.verdictTitle
                or not state_.currentYearReport.playerName) then
            state_.currentYearReport = GameOverResult.Build(
                state_, state_.currentLedger, "health_zero_continue_training"
            )
        end
    end
    if state_ and state_.body then
        state_.body.weightKg = state_.body.weightKg or 62.4
        state_.body.bodyFatPercent = state_.body.bodyFatPercent or 24.7
        state_.body.muscleMassKg = state_.body.muscleMassKg or 23.8
    end
    if state_ and not state_.annualPlans then
        state_.annualPlans = {
            {
                year = state_.time.year,
                commitment = "KEEP_REGULAR",
                hiddenWeeklyTargetRange = { 2, 2 },
                startedAtMonth = state_.time.absoluteMonth,
            },
        }
    end
    if state_ and state_.initialized and not state_.currentLedger then
        PrepareMonth()
    end
    if state_ and state_.initialized then
        EnsureSceneObservationProgress()
        HealthLocationEngine.EnsureMonth(state_)
        SyncSceneObservationState()
        Save()
    end
    Render()
end

function App.Stop()
    Save()
    state_ = nil
    pendingNewGame_ = nil
    mainViewProbeStartedAt_ = nil
end

return App
