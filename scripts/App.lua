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
local OccupationalConditionSystem = require("simulation.OccupationalConditionSystem")
local StudentCareerSystem = require("simulation.StudentCareerSystem")
local StudentCareerData = require("data.StudentCareerData")
local DebugTestSystem = require("simulation.DebugTestSystem")
local LifeBackgroundData = require("data.LifeBackgroundData")
local NpcData = require("data.NpcData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local NpcInterestService = require("simulation.NpcInterestService")
local LifeStatusMajorEventService = require("simulation.LifeStatusMajorEventService")
local NpcBreakupService = require("simulation.NpcBreakupService")
local NpcEventService = require("simulation.NpcEventService")
local TrainingLocationService = require("simulation.TrainingLocationService")
local TrainingProjectService = require("simulation.TrainingProjectService")
local TutorialUnlockService = require("simulation.TutorialUnlockService")
local GymPartTimeIntroService = require("simulation.GymPartTimeIntroService")
local BodyAgentService = require("simulation.BodyAgentService")
local StartPage = require("ui.StartPage")
local GameMeta = require("data.GameMeta")
local MainPageTutorial = require("ui.MainPageTutorial")
local GameEntryLoadingPage = require("ui.GameEntryLoadingPage")
local SurgeryTransitionPage = require("ui.SurgeryTransitionPage")
local UserSettings = require("core.UserSettings")
local BackgroundMusic = require("audio.BackgroundMusic")
local ClickSound = require("audio.ClickSound")
local StateTransaction = require("core.StateTransaction")
local FatherIllnessService = require("simulation.FatherIllnessService")
local CarAccidentService = require("simulation.CarAccidentService")
local SeriousInjuryService = require("simulation.SeriousInjuryService")
local MonthlyRecordService = require("simulation.MonthlyRecordService")
local GymPartTimeService = require("simulation.GymPartTimeService")
local AnnualMoneyReliefService = require("simulation.AnnualMoneyReliefService")
local DebtSystem = require("simulation.DebtSystem")

-- sdk 由 TapTap 宿主注入；通过 _G 获取，避免 Lua LSP 将宿主全局误报为未定义。
local sdk = rawget(_G, "sdk")

local function RequestRewardVideoAd(context, callback)
    context = context or "unknown"
    print("[Ad] request context=" .. context)
    if not sdk or not sdk.ShowRewardVideoAd then
        local result = { success = false, msg = "unsupported platform" }
        print("[Ad] unavailable context=" .. context .. " msg=" .. result.msg)
        callback(result)
        return false
    end
    local ok, failure = pcall(function()
        sdk:ShowRewardVideoAd(function(result)
            result = result or { success = false, msg = "empty callback result" }
            local outcome = result.success and "success"
                or result.msg == "embed manual close" and "manual_close"
                or result.msg == "unsupported platform" and "unsupported"
                or "failed"
            print(string.format(
                "[Ad] callback context=%s outcome=%s msg=%s",
                context, outcome, tostring(result.msg or "")
            ))
            callback(result)
        end)
    end)
    if not ok then
        local result = { success = false, msg = "sdk call failed" }
        print("[Ad] exception context=" .. context .. " error=" .. tostring(failure))
        callback(result)
        return false
    end
    return true
end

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
---@type integer|nil
local pendingNewGameSetupSlot_ = nil
---@type integer|nil
local newGameTargetSlot_ = nil
local mainViewProbeStartedAt_ = nil
local debugSnapshot_ = nil
local mainAssetsReady_ = false
local mainAssetDownloadStarted_ = false
local pendingInitialRender_ = false
local lastUpdateAt_ = nil
---@type table|nil
local autoEventNotice_ = nil
---@type Widget|nil
local autoEventNoticeWidget_ = nil
local showStartPage_ = true
---@type table|nil
local entryLoading_ = nil
---@type table|nil
local surgeryTransition_ = nil
local fadeMainOnNextRender_ = false
---@type string|nil
local startPageSceneLine_ = nil
---@type integer|nil
local startPageSaveUpdatedAt_ = nil
local startPageOpenLoadSave_ = false
---@type number|nil
local pendingMainScrollRestoreY_ = nil
local Render = nil
---@type fun(message: string, failure: any)
local ShowRecoveryPage = nil
---@type fun(): number
local NowMs = nil
local userSettings_ = nil
-- Entry is a one-shot transaction for the lifetime of App.Start(). Old UI
-- widgets may finish a delayed pointer gesture after SetRoot replaces them;
-- this latch prevents such callbacks from creating a second life/loading page.
local entryRequestConsumed_ = false

local function BeginNarrativeTransition(text, emphasis)
    surgeryTransition_ = {
        startedAt = NowMs(),
        root = SurgeryTransitionPage.Build({ text = text, emphasis = emphasis }),
    }
end
local tutorialHelpHintUntil_ = nil
local stateTransactionActive_ = false
local stateSaveDeferred_ = false
---@type string|nil
local pendingSaveFailure_ = nil
local fatherMedicalAdActive_ = false
local carAccidentMedicalAdActive_ = false
local seriousInjuryMedicalAdActive_ = false
---@type fun()|nil
local gymPartTimeTickListener_ = nil
local gymPartTimeLastUiTickAt_ = 0
local pendingMoneyGuideRender_ = false
-- Keep the first-spend sequence in three distinct updates: source popup is
-- closed by the source view, MONTH is rendered, then the guide is mounted.
-- This prevents a guide from sharing a frame with a just-destroyed Modal.
local pendingMoneyGuideOpen_ = false
local reopenMoneyReliefAfterGuide_ = false
-- Touch buttons dispatch their click from pointer-up. Replacing the complete UI
-- tree inside that callback can leave mobile input pointing at the destroyed
-- button, making the next tap appear unresponsive. Tutorial actions always
-- rebuild the page, so run them from the following Update instead.
---@type fun()|nil
local pendingTutorialAction_ = nil

local function DeferTutorialAction(action)
    if pendingTutorialAction_ then return end
    pendingTutorialAction_ = action
end

-- The project uses DWP (preload_groups is empty), so UI textures and the font
-- would otherwise start downloading only after the player presses Enter Game.
-- Start fetching the first-screen resources while the profile form is open.
local MAIN_VIEW_ASSETS = {
    "fonts/fusion-pixel-12px-monospaced-sc-latin-400-normal.ttf",
    "audio/sonican-sneaky-jazz-curious-loop-527153.mp3",
    "audio/mixkit-modern-technology-select-3124.wav",
    "image/ui/header-city.png",
    "image/ui/frame-outer-96.png",
    "image/ui/start-page-cover.png",
    "image/ui/gym-part-time/shift-stats/income.png",
    "image/ui/money/add.png",
    "image/ui/scene/scene-base.png",
    "image/ui/scene/window-sunny.png",
    "image/ui/scene/window-overcast.png",
    "image/ui/scene/window-rainy.png",
    "image/ui/scene/window-night.png",
    "image/ui/scene/equipment-default.png",
    "image/ui/scene/equipment-with-items.png",
    "image/ui/scene/character-neutral.png",
    "image/ui/scene/character-energetic.png",
    "image/ui/scene/character-tired.png",
    "image/ui/scene/character-exhausted.png",
    "image/ui/scene/character-unwell.png",
    "image/ui/scene/character-waist-pain.png",
    "image/ui/scene/character-empty.png",
    "image/ui/scene/cat-fat-black.png",
    "image/ui/observation-icons/message.png",
    "image/ui/gym-part-time/staff-cheer-sticker.png",
    "image/ui/gym-part-time/tangbo-sticker.png",
    "image/ui/gym-part-time/staff-money-sticker.png",
    "image/levi_avatar_20260729070114.png",
    "image/levi_portrait_smile_20260729070230.png",
    "image/levi_portrait_explain_20260729070143.png",
    "image/levi_fullbody_whey_20260729070333.png",
}

local function PreloadMainViewAssets()
    if mainAssetDownloadStarted_ then return end
    mainAssetDownloadStarted_ = true
    cache:DownloadResources(MAIN_VIEW_ASSETS, function(success, failedCount)
        mainAssetsReady_ = true
        print(string.format(
            "[Performance] main view assets ready success=%s failed=%d",
            tostring(success), failedCount or 0
        ))
    end)
end

local function DeepCopy(value, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local copied = {}
    seen[value] = copied
    for key, item in pairs(value) do
        copied[DeepCopy(key, seen)] = DeepCopy(item, seen)
    end
    return copied
end

NowMs = function()
    return GetTime():GetElapsedTime() * 1000
end

local function FormatSaveTime(timestamp)
    if not timestamp or timestamp <= 0 then return nil end
    local savedDate = os.date("%Y-%m-%d", timestamp)
    local currentDate = os.date("%Y-%m-%d")
    if savedDate == currentDate then
        return "今天 " .. os.date("%H:%M", timestamp)
    end
    return os.date("%Y-%m-%d %H:%M", timestamp)
end

local function DismissAutoEventNotice()
    autoEventNotice_ = nil
    if autoEventNoticeWidget_ then
        autoEventNoticeWidget_:SetVisible(false)
        autoEventNoticeWidget_ = nil
    end
end

local function IsPersistentFirstMonthNotice(notice)
    return notice and notice.persistentFirstMonth == true
end

local function RememberPersistentFirstMonthNotice()
    if not state_ then return end
    state_.uiState = state_.uiState or {}
    if IsPersistentFirstMonthNotice(autoEventNotice_) then
        state_.uiState.persistentFirstMonthAutoEventNotice = DeepCopy(autoEventNotice_)
    end
end

local function RestorePersistentFirstMonthNotice()
    if autoEventNotice_ or not state_ or not state_.time
        or state_.time.absoluteMonth ~= 1 then return end
    local uiState = state_.uiState or {}
    local stored = uiState.persistentFirstMonthAutoEventNotice
    if not stored or uiState.firstMonthAutoEventNoticeDismissed == true then return end
    autoEventNotice_ = DeepCopy(stored)
    autoEventNotice_.state = "visible"
    autoEventNotice_.expiresAt = nil
    autoEventNotice_.pausedAt = nil
    autoEventNotice_.pauseReasons = {}
end

local PERSISTENT_AUTO_EVENT_EFFECTS = {
    ABNORMAL_PART = true,
    ADD_ACTIVE_BUFF = true,
    ADD_CAREER_MODIFIER = true,
    ADD_CAREER_TAG = true,
    ADD_JING_TAI_RECORD = true,
    UNLOCK_BODY_AGENT_READER = true,
    SET_BODY_AGENT_EXPRESSION = true,
    ADD_LIFE_MAJOR_TAG = true,
    ADD_NPC_AFFINITY = true,
    ADD_NPC_COUNTER = true,
    ADD_NPC_FLAG = true,
    ADD_RELATION = true,
    ADD_SHARED_EXPERIENCE = true,
    ADJUST_MONTHLY_INCOME = true,
    CHANGE_CAREER = true,
    CHANGE_LIFE_STATUS = true,
    ENTER_UNEMPLOYMENT = true,
    QUEUE_LIFE_FOLLOWUP = true,
    ROLL_UNEMPLOYMENT = true,
    SET_NPC_AVAILABILITY = true,
    SET_NPC_AWARENESS = true,
    SET_NPC_LOCATIONS = true,
    SET_NPC_STATE = true,
    SET_NPC_STATE_BY_RELATIONSHIP = true,
    SET_NPC_TRUST = true,
    SET_RELATIONSHIP_RESULT = true,
    START_CHILD_PLAN = true,
    UNLOCK_ARUO_VENDING = true,
    UNLOCK_TRAINING_LOCATION = true,
}

local function IsToastEligible(event)
    if not event or event.kind == "RESOLVED_RESPONSE" then return false end
    if event.source == "npc" or event.category == "npc" then return false end
    if event.source == "body" or event.category == "body" or event.category == "body_combo" then
        return false
    end
    if event.handlingPriority == "forced" or event.handlingPriority == "major" then return false end
    if event.isCareerMajorEvent or event.isLifeStatusMajorEvent or event.relationshipNode then return false end
    if event.choices and #event.choices > 0 then return false end
    for _, effect in ipairs(event.effects or {}) do
        if PERSISTENT_AUTO_EVENT_EFFECTS[effect.type] then return false end
    end
    return true
end

local function PauseAutoEventNotice(reason)
    local notice = autoEventNotice_
    if not notice or notice.state ~= "visible" then return end
    notice.pauseReasons = notice.pauseReasons or {}
    if notice.pauseReasons[reason] then return end
    notice.pauseReasons[reason] = true
    if not notice.pausedAt then notice.pausedAt = NowMs() end
end

local function ResumeAutoEventNotice(reason)
    local notice = autoEventNotice_
    if not notice then return end
    notice.pauseReasons = notice.pauseReasons or {}
    notice.pauseReasons[reason] = nil
    if not notice.pausedAt or next(notice.pauseReasons) ~= nil then return end
    local pausedDuration = NowMs() - notice.pausedAt
    notice.pausedAt = nil
    if notice.expiresAt then notice.expiresAt = notice.expiresAt + pausedDuration end
end

local function AdvanceAutoEventNotice()
    local notice = autoEventNotice_
    if not notice then return end
    autoEventNoticeWidget_ = nil
    if IsPersistentFirstMonthNotice(notice)
        and state_ and state_.uiState
        and state_.uiState.firstMonthAutoEventNoticeDismissed == true then
        DismissAutoEventNotice()
        return
    end
    notice.currentIndex = (notice.currentIndex or 1) + 1
    if notice.currentIndex > #(notice.items or {}) then
        DismissAutoEventNotice()
        return
    end
    notice.state = "waiting"
    notice.expiresAt = nil
    notice.pausedAt = nil
    notice.pauseReasons = {}
    if Render then Render() end
end

local function BeginAutoEventNoticeExit()
    local notice = autoEventNotice_
    if not notice or notice.state == "exiting" then return end
    notice.state = "exiting"
    notice.expiresAt = nil
    notice.pausedAt = nil
    notice.pauseReasons = {}
    local widget = autoEventNoticeWidget_
    if widget and widget.PlayExit then
        widget:PlayExit(AdvanceAutoEventNotice)
    else
        AdvanceAutoEventNotice()
    end
end

local function QueueAutoEventNotice()
    DismissAutoEventNotice()
    if not state_ then return end
    local ledger = state_ and state_.currentLedger
    local items = {}
    local seen = {}
    state_.uiState = state_.uiState or {}
    state_.uiState.autoEventToastSeen = state_.uiState.autoEventToastSeen or {}
    local monthKey = string.format("%d-%02d", ledger and ledger.year or 1, ledger and ledger.month or 1)
    local monthSeen = state_.uiState.autoEventToastSeen[monthKey] or {}
    state_.uiState.autoEventToastSeen[monthKey] = monthSeen
    for _, event in ipairs(ledger and ledger.events or {}) do
        local eventKey = event.id or string.format("%s:%s", event.title or "", event.body or "")
        if IsToastEligible(event) and not seen[eventKey] and not monthSeen[eventKey] then
            seen[eventKey] = true
            monthSeen[eventKey] = true
            local summary = (event.body or "生活完成了一次不需要本人确认的操作。")
                :gsub("[\r\n]+", " ")
                :gsub("%s+", " ")
            local chars = {}
            for _, codepoint in utf8.codes(summary) do
                table.insert(chars, utf8.char(codepoint))
                if #chars >= 30 then break end
            end
            if #chars < (utf8.len(summary) or #chars) then table.insert(chars, "…") end
            table.insert(items, {
                id = "life:" .. tostring(eventKey),
                eventId = event.id,
                type = "life",
                severity = "normal",
                priority = 50,
                title = event.title or "一件普通事情发生了",
                summary = table.concat(chars),
            })
        end
    end
    for _, record in ipairs(MonthlyRecordService.BodyRecords(state_, ledger)) do
        local recordKey = record.id
        if not seen[recordKey] and not monthSeen[recordKey] then
            seen[recordKey] = true
            monthSeen[recordKey] = true
            table.insert(items, record)
        end
    end
    for _, record in ipairs(MonthlyRecordService.SpecialHealthRecords(ledger)) do
        local recordKey = record.id
        if not seen[recordKey] and not monthSeen[recordKey] then
            seen[recordKey] = true
            monthSeen[recordKey] = true
            table.insert(items, record)
        end
    end
    for _, record in ipairs(MonthlyRecordService.DiseaseRecords(ledger)) do
        local recordKey = record.id
        if not seen[recordKey] and not monthSeen[recordKey] then
            seen[recordKey] = true
            monthSeen[recordKey] = true
            table.insert(items, record)
        end
    end
    for _, record in ipairs(MonthlyRecordService.InjuryFeedbackRecords(ledger)) do
        local recordKey = record.id
        if not seen[recordKey] and not monthSeen[recordKey] then
            seen[recordKey] = true
            monthSeen[recordKey] = true
            table.insert(items, record)
        end
    end
    table.sort(items, function(a, b)
        if (a.priority or 0) == (b.priority or 0) then
            return tostring(a.id or a.title) < tostring(b.id or b.title)
        end
        return (a.priority or 0) > (b.priority or 0)
    end)
    if #items == 0 then return end
    autoEventNotice_ = {
        dateText = string.format("%02d.%02d", ledger.month or 1, 7),
        items = items,
        currentIndex = 1,
        state = "waiting",
        expiresAt = nil,
        pauseReasons = {},
        persistentFirstMonth = state_.time and state_.time.absoluteMonth == 1 or false,
    }
    RememberPersistentFirstMonthNotice()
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

local function BeginEntryLoading(reason)
    -- A pointer release or a delayed callback must never start a second entry
    -- sequence while the current loading page is still being consumed.
    if entryRequestConsumed_ or entryLoading_ then return false end
    entryRequestConsumed_ = true
    local characterAsset = nil
    if state_ and state_.initialized and state_.currentLedger then
        characterAsset = MonthlyScene.Resolve(state_).assets.character
    end
    local root = GameEntryLoadingPage.Build({ characterAsset = characterAsset })
    entryLoading_ = {
        reason = reason,
        startedAt = NowMs(),
        contentReady = false,
        finalShownAt = nil,
        root = root,
        mainPrepared = false,
        mainRoot = nil,
        compositeRoot = nil,
    }
    UI.SetRoot(root, true)
    return true
end

local function MarkEntryLoadingReady()
    if entryLoading_ then entryLoading_.contentReady = true end
end

local function TickEntryLoading(now)
    if not entryLoading_ then return false end
    local loading = entryLoading_
    local elapsed = now - loading.startedAt
    if loading.root and loading.root.UpdateLoading then
        loading.root:UpdateLoading(elapsed)
    end
    if loading.contentReady
        and elapsed >= GameEntryLoadingPage.MinimumDurationMs
        and not loading.finalShownAt then
        loading.finalShownAt = now
        if loading.root and loading.root.ShowFinal then loading.root:ShowFinal() end
    end
    if loading.finalShownAt
        then
        local closingElapsed = now - loading.finalShownAt
        local fadeStart = GameEntryLoadingPage.FinalDurationMs * 0.55
        local fadeDuration = GameEntryLoadingPage.FinalDurationMs - fadeStart
        if closingElapsed >= fadeStart and loading.root then
            loading.root:SetStyle({
                opacity = math.max(0, 1 - (closingElapsed - fadeStart) / fadeDuration),
            })
        end
    end
    if loading.finalShownAt
        and now - loading.finalShownAt >= GameEntryLoadingPage.FinalDurationMs then
        -- Clear the state before replacing the root. Render/layout callbacks may
        -- run synchronously, so they must observe that loading is already over.
        entryLoading_ = nil
        mainViewProbeStartedAt_ = loading.startedAt
        fadeMainOnNextRender_ = false

        -- The composite root only exists while the entry cover is visible.
        -- Leaving it installed after the cover is gone makes hit testing start
        -- from a stale wrapper instead of AppView. In particular, spotlight
        -- cards remain visible but their buttons can no longer receive input.
        -- Detach both children first, promote the already prepared AppView to
        -- the real UI root, and only then destroy the empty wrapper.
        local mainRoot = loading.mainRoot
        local compositeRoot = loading.compositeRoot
        if loading.root then
            loading.root:SetVisible(false)
            if compositeRoot then
                compositeRoot:RemoveChild(loading.root)
            end
            loading.root:Destroy()
            loading.root = nil
        end

        if compositeRoot and mainRoot then
            compositeRoot:RemoveChild(mainRoot)
            UI.SetRoot(mainRoot, false)
            compositeRoot:Destroy()
            print("[EntryLoading] promoted prepared AppView to UI root")
        elseif mainRoot then
            -- Defensive fallback for an interrupted composite setup.
            UI.SetRoot(mainRoot, false)
            print("[EntryLoading] promoted AppView without composite root")
        else
            print("[EntryLoading] warning: loading completed without prepared AppView")
        end

        loading.mainRoot = nil
        loading.compositeRoot = nil
        UI.Layout()
        if mainRoot and mainRoot.RefreshTutorialLayout then
            mainRoot:RefreshTutorialLayout()
            UI.Layout()
            mainRoot._tutorialViewportW = UI.GetWidth()
            mainRoot._tutorialViewportH = UI.GetHeight()
        end
        BackgroundMusic.Start(UserSettings.GetMusicVolume(userSettings_))
        return true
    end
    return true
end

local function Save()
    if not state_ then return false end
    if stateTransactionActive_ then
        stateSaveDeferred_ = true
        return true
    end
    local saved = SaveSystem.Save(state_)
    if not saved and not pendingSaveFailure_ then
        pendingSaveFailure_ = string.format(
            "slot %02d write failed",
            SaveSystem.GetActiveSlot()
        )
        print("[App] queued save recovery: " .. pendingSaveFailure_)
    end
    return saved
end

local function RestorePreDeathCheckpoint()
    if not state_ or state_.phase ~= "GAME_OVER"
        or type(state_.preDeathCheckpoint) ~= "table" then
        return true
    end

    state_ = DeepCopy(state_.preDeathCheckpoint)
    -- A restored life must not carry the rollback snapshot into later saves.
    -- The next fatal decision will create a fresh checkpoint of its own.
    state_.preDeathCheckpoint = nil
    if not Save() then
        print("[GameOver] checkpoint restored in memory but could not be persisted")
        return false
    end
    print("[GameOver] restored checkpoint before fatal choice")
    return true
end

local function SetMainPageTutorial(status, step)
    if not state_ then return end
    state_.uiState = state_.uiState or {}
    state_.uiState.tutorials = state_.uiState.tutorials or {}
    state_.uiState.tutorials[MainPageTutorial.Id] = {
        status = status,
        step = step,
    }
end

local function StartNextResultCoachGuide()
    if not state_ or not state_.uiState then return end
    local uiState = state_.uiState
    if uiState.resultCoachGuide and uiState.resultCoachGuide.status == "active" then return end
    local queue = uiState.resultCoachQueue or {}
    if #queue == 0 then
        uiState.resultCoachGuide = nil
        return
    end
    uiState.resultCoachGuide = table.remove(queue, 1)
    uiState.resultCoachGuide.status = "active"
    uiState.resultCoachGuide.step = 1
    uiState.resultCoachQueue = queue
    if uiState.resultCoachGuide.kind == "MONEY_RELIEF" then
        DismissAutoEventNotice()
        state_.currentPage = "MONTH"
    end
    TutorialUnlockService.PrepareAruoDrugGuideStep(state_, uiState.resultCoachGuide)
end

local function QueueResultCoachGuide(kind, targetId)
    if not state_ then return end
    state_.uiState = state_.uiState or {}
    local uiState = state_.uiState
    uiState.resultCoachQueue = uiState.resultCoachQueue or {}
    table.insert(uiState.resultCoachQueue, {
        kind = kind,
        targetId = targetId,
        status = "queued",
        step = 1,
    })
    StartNextResultCoachGuide()
end

local function QueueFirstActiveSpendMoneyGuide()
    if not state_ or not state_.initialized then return false end
    state_.uiState = state_.uiState or {}
    local uiState = state_.uiState
    uiState.tutorialFlags = uiState.tutorialFlags or {}
    if uiState.tutorialFlags.firstActiveSpendMoneyGuideShown == true then
        return false
    end
    uiState.tutorialFlags.firstActiveSpendMoneyGuideShown = true
    -- Source views close their own Modal before this function runs.  Do not
    -- pop an anonymous overlay here: it can remove the wrong layer while
    -- leaving the source Modal alive in the global input stack.
    DismissAutoEventNotice()
    state_.currentPage = "MONTH"
    return true
end

local function DetectFirstUnlockGuides()
    if not state_ or not state_.initialized then return false end
    state_.uiState = state_.uiState or {}
    local uiState = state_.uiState
    uiState.tutorialFlags = uiState.tutorialFlags or {}
    local aruoDrugTargetId = TutorialUnlockService.ClaimAruoDrugGuide(state_)
    if aruoDrugTargetId then
        QueueResultCoachGuide("ARUO_DRUG", aruoDrugTargetId)
    end
    local baseline = uiState.tutorialUnlockBaseline
    local currentNpcIds = {}
    local currentLocationIds = {}
    for npcId in pairs(state_.npcStates or state_.npcRelations or {}) do
        if NpcRelationshipService.IsIntroduced(state_, npcId) then
            currentNpcIds[npcId] = true
        end
    end
    TrainingLocationService.Ensure(state_)
    for locationId, locationState in pairs(state_.trainingLocationStates or {}) do
        if locationState.status == "UNLOCKED" then currentLocationIds[locationId] = true end
    end
    -- Existing saves establish a baseline silently. New saves create an empty
    -- baseline in GameState, allowing the first future unlock to be detected.
    if not baseline then
        uiState.tutorialUnlockBaseline = {
            npcIds = currentNpcIds,
            locationIds = currentLocationIds,
        }
        return true
    end
    baseline.npcIds = baseline.npcIds or {}
    baseline.locationIds = baseline.locationIds or {}
    local newNpcIds, newLocationIds = {}, {}
    local ledger = state_.currentLedger
    local unresolvedNpcIntroduction = ledger and ledger.responseEvent
        and (ledger.responseEvent.category == "npc" or ledger.responseEvent.source == "npc")
        and ledger.selectedChoiceId == nil
    -- NPC events may reveal a name while the decision card is merely being
    -- displayed. Wait for its choice to resolve before calling that a
    -- successful introduction.
    if not unresolvedNpcIntroduction then
        for npcId in pairs(currentNpcIds) do
            if not baseline.npcIds[npcId] then table.insert(newNpcIds, npcId) end
            baseline.npcIds[npcId] = true
        end
    end
    for locationId in pairs(currentLocationIds) do
        if not baseline.locationIds[locationId] then table.insert(newLocationIds, locationId) end
        baseline.locationIds[locationId] = true
    end
    table.sort(newNpcIds)
    table.sort(newLocationIds)
    if #newNpcIds > 0 and uiState.tutorialFlags.firstNpcUnlockGuideShown ~= true then
        uiState.tutorialFlags.firstNpcUnlockGuideShown = true
        QueueResultCoachGuide("NPC", newNpcIds[1])
    end
    if #newLocationIds > 0
        and uiState.tutorialFlags.firstSpecialLocationGuideShown ~= true then
        uiState.tutorialFlags.firstSpecialLocationGuideShown = true
        QueueResultCoachGuide("LOCATION", newLocationIds[1])
    end
    return #newNpcIds > 0 or #newLocationIds > 0 or aruoDrugTargetId ~= nil
end

local function EnsureSceneObservationProgress()
    local progress = state_.sceneObservationProgress or {}
    -- Remove obsolete guided-tour fields from existing saves.
    progress.tutorialCompleted = nil
    progress.tutorialGuideCompleted = nil
    progress.tutorialSkipped = nil
    progress.tutorialStep = nil
    progress.discoveredHotspots = progress.discoveredHotspots or {}
    progress.discoveredHotspots.character = progress.discoveredHotspots.character == true
    progress.discoveredHotspots.equipment = progress.discoveredHotspots.equipment == true
    progress.discoveredHotspots.window = progress.discoveredHotspots.window == true
    progress.viewedObservationIds = progress.viewedObservationIds or {}
    progress.monthlyViewedHotspots = progress.monthlyViewedHotspots or {}
    progress.monthlyChangedHotspots = progress.monthlyChangedHotspots or {}
    progress.monthlyCatInteractions = progress.monthlyCatInteractions or {}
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
    if previous then
        for _, hotspot in ipairs({ "character", "equipment", "window" }) do
            local currentVariant = scene[hotspot .. "Variant"]
            if hotspot == "character" then
                currentVariant = currentVariant .. ":"
                    .. tostring(scene.characterExpression or "default")
            elseif hotspot == "equipment" then
                currentVariant = currentVariant .. ":"
                    .. tostring(scene.equipmentObservationKey or "default")
            end
            if previous[hotspot] ~= currentVariant then
                progress.monthlyChangedHotspots[monthKey][hotspot] = true
                progress.monthlyViewedHotspots[monthKey][hotspot] = false
            end
        end
    end
    progress.lastSceneVariants = {
        character = scene.characterVariant .. ":"
            .. tostring(scene.characterExpression or "default"),
        equipment = scene.equipmentVariant .. ":"
            .. tostring(scene.equipmentObservationKey or "default"),
        window = scene.windowVariant,
    }
    progress.lastSceneMonthKey = monthKey
end

local function PrepareMonth()
    if not MonthEngine.PrepareMonth(state_) then return false end
    SyncSceneObservationState()
    QueueAutoEventNotice()
    return true
end

local function Contains(list, value)
    for _, item in ipairs(list or {}) do
        if item == value then return true end
    end
    return false
end

local function SyncNpcPartnerLifeBackground()
    if not state_ then return end
    for npcId, npcState in pairs(state_.npcStates or state_.npcRelations or {}) do
        if npcState.relationshipResult == "LOVER" then
            local background = state_.lifeBackground
            local npc = NpcData.Get(npcId)
            local npcName = npc and npc.name or "这个人"
            if not background or background.partnerType ~= "npc"
                or background.partnerNpcId ~= npcId
                or background.partnerName ~= npcName then
                LifeBackgroundData.SetNpcPartner(state_, npcId, npcName)
            end
            return
        end
    end
end

Render = function()
    autoEventNoticeWidget_ = nil
    gymPartTimeTickListener_ = nil
    if showStartPage_ then
        local openLoadSave = startPageOpenLoadSave_
        startPageOpenLoadSave_ = false
        local pageNames = {
            MONTH = "本月",
            LOCATIONS = "地点",
            PROFILE = "本人",
        }
        local saveSummaries = {}
        local hasSave = false
        local mostRecentSlotId, latestSaveTime = nil, -1
        local firstEmptySlotId = nil
        for _, slot in ipairs(SaveSystem.ListSlots()) do
            local slotState = slot.state
            local saveTimeText = FormatSaveTime(slot.modifiedAt)
            local summary = {
                id = slot.id,
                name = slot.name,
                occupied = slot.occupied,
            }
            if slotState then
                hasSave = true
                if (slot.modifiedAt or 0) > latestSaveTime then
                    mostRecentSlotId = slot.id
                    latestSaveTime = slot.modifiedAt or 0
                end
                summary.playerName = slotState.playerName or "本人"
                summary.survivalText = GameState.GetSurvivalText(slotState)
                summary.year = slotState.time and slotState.time.year or 1
                summary.month = slotState.time and slotState.time.month or 1
                summary.locationName = pageNames[slotState.currentPage] or "本月"
                summary.updatedText = saveTimeText and ("保存时间：" .. saveTimeText)
                    or "保存时间：未记录"
            elseif not firstEmptySlotId then
                firstEmptySlotId = slot.id
            end
            table.insert(saveSummaries, summary)
        end
        local activeSlot = SaveSystem.GetActiveSlot()
        local saveSummary = saveSummaries[activeSlot]
        if not saveSummary or not saveSummary.occupied then
            local recentSlot = mostRecentSlotId
            saveSummary = recentSlot and saveSummaries[recentSlot] or nil
            if recentSlot then
                SaveSystem.SetActiveSlot(recentSlot)
                state_ = SaveSystem.Load(recentSlot)
                if state_ then UnifiedState.Ensure(state_) end
            end
        end
        local saveTimeText = saveSummary and saveSummary.updatedText
            and saveSummary.updatedText:gsub("^保存时间：", "") or nil
        local continueSummary = saveSummary and (saveTimeText and string.format(
            "第 %d 年 %02d 月 · 上次保存于%s",
            saveSummary.year, saveSummary.month, saveTimeText
        ) or string.format(
            "第 %d 年 %02d 月 · 保存时间未记录",
            saveSummary.year, saveSummary.month
        )) or nil
        UI.SetRoot(StartPage.Build({
            gameName = GameMeta.Name,
            subtitle = GameMeta.Subtitle,
            version = GameMeta.Version,
            hasSaves = hasSave,
            saveSummary = saveSummary,
            saveSummaries = saveSummaries,
            saveSlotCount = SaveSystem.SlotCount,
            activeSaveSlot = SaveSystem.GetActiveSlot(),
            continueSummary = continueSummary,
            selectedActionId = hasSave and "CONTINUE_GAME" or "NEW_GAME",
            sceneLine = startPageSceneLine_ or StartPage.SceneLines[1],
            musicVolume = math.floor(UserSettings.GetMusicVolume(userSettings_) * 100 + 0.5),
            soundEnabled = UserSettings.GetSoundEnabled(userSettings_),
            openLoadSave = openLoadSave,
        }, {
            onNewGame = function(slotId)
                local requestedSlot = slotId or firstEmptySlotId or 1
                print(string.format(
                    "[App] preparing new game in slot %02d (occupied=%s)",
                    tonumber(requestedSlot) or -1,
                    tostring(saveSummaries[tonumber(requestedSlot) or -1]
                        and saveSummaries[tonumber(requestedSlot) or -1].occupied == true)
                ))
                if not SaveSystem.SetActiveSlot(requestedSlot) then
                    print("[App] new game rejected: invalid save slot " .. tostring(requestedSlot))
                    return false
                end
                if not SaveSystem.Reset(requestedSlot) then
                    print(string.format(
                        "[App] new game rejected: failed to clear slot %02d",
                        SaveSystem.GetActiveSlot()
                    ))
                    return false
                end
                -- A new setup transaction must not inherit an entry latch or pending
                -- request from the life that was showing before returning to title.
                pendingNewGame_ = nil
                entryLoading_ = nil
                entryRequestConsumed_ = false
                showStartPage_ = false
                state_ = nil
                newGameTargetSlot_ = SaveSystem.GetActiveSlot()
                print(string.format(
                    "[App] slot %02d cleared; new game setup queued",
                    SaveSystem.GetActiveSlot()
                ))
                -- Replace the root on the next update, after the current mobile
                -- touch/click dispatch has finished using the pressed widget.
                pendingNewGameSetupSlot_ = SaveSystem.GetActiveSlot()
                return true
            end,
            onContinueGame = hasSave and function()
                if not RestorePreDeathCheckpoint() then return false end
                showStartPage_ = false
                BeginEntryLoading("continue")
                return true
            end or nil,
            onLoadSave = function(slotId)
                local loaded = SaveSystem.Load(slotId)
                if not loaded or loaded.initialized ~= true then return false end
                state_ = loaded
                UnifiedState.Ensure(state_)
                showStartPage_ = false
                BeginEntryLoading("load-slot")
                return true
            end,
            onReplayMainPageTutorial = hasSave and function()
                SetMainPageTutorial("active", 1)
                state_.currentPage = "MONTH"
                showStartPage_ = false
                Save()
                Render()
            end or nil,
            onMusicVolumeChange = function(percent)
                UserSettings.SetMusicVolume(userSettings_, percent / 100)
                UserSettings.Save(userSettings_)
                BackgroundMusic.SetVolume(userSettings_.musicVolume)
            end,
            onSoundEnabledChange = function(enabled)
                UserSettings.SetSoundEnabled(userSettings_, enabled)
                UserSettings.Save(userSettings_)
                ClickSound.SetEnabled(enabled)
                if enabled then ClickSound.Play() end
            end,
        }), true)
        return
    end
    local function CareerActionBlocked()
        return StudentCareerSystem.PendingType(state_) ~= nil
            or FatherIllnessService.PendingType(state_) ~= nil
            or CarAccidentService.PendingType(state_) ~= nil
            or state_.phase == "STUDENT_CAREER_RESULT"
    end

    local function OpenPendingCareerEvent()
        local familyPending = FatherIllnessService.ApplyPendingPhase(state_)
        if familyPending then state_.currentPage = "MONTH" end
        if familyPending then return familyPending end
        local accidentPending = CarAccidentService.ApplyPendingPhase(state_)
        if accidentPending then state_.currentPage = "MONTH" end
        if accidentPending then return accidentPending end
        local pending = StudentCareerSystem.ApplyPendingPhase(state_)
        if pending then state_.currentPage = "MONTH" end
        return pending
    end

    -- A cleared/new slot intentionally has no state until SetupView submits the
    -- profile and annual plan. Progress restoration belongs only to initialized
    -- saves; touching state_.uiState here previously crashed every new-game entry.
    local guideStateChanged = false
    if state_ and state_.initialized then
        RestorePersistentFirstMonthNotice()
        guideStateChanged = DetectFirstUnlockGuides()
        local activeResultGuide = state_.uiState and state_.uiState.resultCoachGuide or nil
        if TutorialUnlockService.PrepareAruoDrugGuideStep(state_, activeResultGuide) then
            guideStateChanged = true
        end
    end
    local function ReturnToTitle(openLoadSave)
        Save()
        BackgroundMusic.Stop()
        pendingNewGame_ = nil
        pendingNewGameSetupSlot_ = nil
        newGameTargetSlot_ = nil
        entryLoading_ = nil
        entryRequestConsumed_ = false
        pendingInitialRender_ = false
        mainViewProbeStartedAt_ = nil
        fadeMainOnNextRender_ = false
        autoEventNotice_ = nil
        autoEventNoticeWidget_ = nil
        tutorialHelpHintUntil_ = nil
        showStartPage_ = true
        startPageOpenLoadSave_ = openLoadSave == true
        startPageSceneLine_ = StartPage.PickSceneLine()
        startPageSaveUpdatedAt_ = SaveSystem.GetLastModifiedTime()
        print("[App] returned to title; save preserved")
        Render()
    end
    local callbacks = nil
    callbacks = {
        onShowRareTalentAd = function(done)
            RequestRewardVideoAd("rare_talent", function(result)
                if result and result.success then
                    print("[Ad] rare talent rewarded video completed")
                    done(true)
                elseif result and result.msg == "embed manual close" then
                    print("[Ad] rare talent rewarded video closed before completion")
                    done(false, "需要完整观看广告才能抽取天赋。")
                elseif result and result.msg == "unsupported platform" then
                    print("[Ad] rewarded video unsupported on current platform")
                    done(false, "当前环境暂不支持广告，请在 TapTap 真机环境中重试。")
                else
                    print("[Ad] rare talent rewarded video failed: "
                        .. tostring(result and result.msg or "unknown error"))
                    done(false, "广告暂时无法播放，请稍后重试。")
                end
            end)
        end,
        getBalance = function()
            return state_ and EconomySystem.Balance(state_) or 0
        end,
        consumeMoneyReliefGuideReopen = function()
            if not reopenMoneyReliefAfterGuide_ then return false end
            reopenMoneyReliefAfterGuide_ = false
            return true
        end,
        isAnnualMoneyReliefClaimed = function()
            return AnnualMoneyReliefService.IsClaimed(state_)
        end,
        onWatchAnnualMoneyReliefAd = function(done)
            RequestRewardVideoAd("annual_money_relief", function(result)
                if result and result.success then
                    local reward, failure = AnnualMoneyReliefService.Claim(state_)
                    if reward then Save() end
                    done(reward, failure)
                elseif result and result.msg == "embed manual close" then
                    done(nil, "需要完整观看广告才能领取活钱。")
                elseif result and result.msg == "unsupported platform" then
                    done(nil, "当前环境暂不支持广告，请在 TapTap 真机环境中重试。")
                else
                    done(nil, "广告暂时无法播放，请稍后重试。")
                end
            end)
        end,
        getGymPartTimeStatus = function()
            return GymPartTimeService.Status(state_)
        end,
        onMarkGymJournalCategorySeen = function(categoryId)
            local result = GymPartTimeService.MarkJournalCategorySeen(state_, categoryId)
            Save()
            return result
        end,
        onStartGymPartTime = function()
            local shift, failure = GymPartTimeService.StartShift(state_)
            if shift then Save() end
            return shift, failure
        end,
        onWatchGymPartTimeExtraShiftAd = function(done)
            RequestRewardVideoAd("gym_extra_shift", function(result)
                if result and result.success then
                    local shift, failure = GymPartTimeService.GrantRewardAdExtraShiftAndStart(state_)
                    if shift then Save() end
                    done(shift, failure)
                elseif result and result.msg == "embed manual close" then
                    done(nil, "需要完整观看广告才能增加一次值班。")
                elseif result and result.msg == "unsupported platform" then
                    done(nil, "当前环境暂不支持广告，请在 TapTap 真机环境中重试。")
                else
                    done(nil, "广告暂时无法播放，请稍后重试。")
                end
            end)
        end,
        onSubmitGymPartTimeTask = function(taskId, optionId)
            local shift, failure = GymPartTimeService.SubmitTask(state_, taskId, optionId)
            if shift then Save() end
            return shift, failure
        end,
        onActivateGymPartTimeEvent = function(eventId)
            local event, failure = GymPartTimeService.ActivateEvent(state_, eventId)
            if event then Save() end
            return event, failure
        end,
        onSubmitGymPartTimeInteraction = function(eventId, payload)
            local shift, failure = GymPartTimeService.SubmitInteraction(state_, eventId, payload)
            if shift then Save() end
            return shift, failure
        end,
        onReturnGymPartTimeFloor = function()
            local shift = GymPartTimeService.ReturnToFloor(state_)
            if shift then Save() end
            return shift
        end,
        onSetGymPartTimeTickListener = function(listener)
            gymPartTimeTickListener_ = listener
            gymPartTimeLastUiTickAt_ = 0
        end,
        onSettleGymPartTime = function()
            local shift, failure = GymPartTimeService.SettleShift(state_, state_.currentLedger)
            if shift then Save() end
            return shift, failure
        end,
        onCancelGymPartTime = function()
            local result = GymPartTimeService.CancelShift(state_)
            Save()
            return result
        end,
        onLeaveGymPartTimeSettlement = function()
            local result = GymPartTimeService.LeaveSettlement(state_)
            Save()
            return result
        end,
        getAutoEventNotice = function()
            return autoEventNotice_
        end,
        getTutorialHelpHint = function()
            return tutorialHelpHintUntil_ and NowMs() < tutorialHelpHintUntil_
        end,
        onDismissTutorialHelpHint = function()
            tutorialHelpHintUntil_ = nil
            Render()
        end,
        onAutoEventNoticeMounted = function(widget)
            autoEventNoticeWidget_ = widget
            if autoEventNotice_ and autoEventNotice_.state == "waiting" then
                autoEventNotice_.state = "visible"
                if IsPersistentFirstMonthNotice(autoEventNotice_) then
                    autoEventNotice_.expiresAt = nil
                    RememberPersistentFirstMonthNotice()
                else
                    autoEventNotice_.expiresAt = NowMs() + 5000
                end
                if widget.PlayEnter then widget:PlayEnter() end
            elseif autoEventNotice_ and autoEventNotice_.state == "visible" then
                widget:SetStyle({ opacity = 1, translateX = 0 })
            elseif autoEventNotice_ and autoEventNotice_.state == "exiting" then
                if widget.PlayExit then
                    widget:PlayExit(AdvanceAutoEventNotice)
                else
                    AdvanceAutoEventNotice()
                end
            end
        end,
        onDismissAutoEventNotice = function()
            if IsPersistentFirstMonthNotice(autoEventNotice_) then
                state_.uiState = state_.uiState or {}
                state_.uiState.firstMonthAutoEventNoticeDismissed = true
                state_.uiState.persistentFirstMonthAutoEventNotice = nil
                Save()
            end
            BeginAutoEventNoticeExit()
        end,
        onPauseAutoEventNotice = function(reason)
            PauseAutoEventNotice(reason)
        end,
        onResumeAutoEventNotice = function(reason)
            ResumeAutoEventNotice(reason)
        end,
        -- Called by a source page immediately after a paid action.  It must
        -- close its own popups before App.Update replaces the page with the
        -- money guide.  The monthly reader/notice is also dismissed here so
        -- no transient layer survives the page transition.
        onPrepareAutomaticMoneyGuide = function()
            local uiState = state_ and state_.uiState
            if not uiState or uiState.pendingActiveSpendMoneyGuide ~= true then
                return false
            end
            DismissAutoEventNotice()
            return true
        end,
        onCreateGame = function(initialWish, commitment, annualRange, registration)
            if pendingNewGame_ or entryRequestConsumed_ then
                print(string.format(
                    "[App] new game creation ignored for slot %02d: request already active",
                    SaveSystem.GetActiveSlot()
                ))
                return
            end
            if not BeginEntryLoading("new_game") then
                print(string.format(
                    "[App] new game creation rejected for slot %02d: loading unavailable",
                    SaveSystem.GetActiveSlot()
                ))
                return
            end
            print(string.format(
                "[App] creating new game data for slot %02d",
                newGameTargetSlot_ or SaveSystem.GetActiveSlot()
            ))
            pendingNewGame_ = {
                saveSlot = newGameTargetSlot_ or SaveSystem.GetActiveSlot(),
                initialWish = initialWish,
                commitment = commitment,
                annualRange = annualRange,
                registration = registration,
                stage = "build_game",
                startedAt = NowMs(),
            }
        end,
        onNavigate = function(pageId)
            if (state_.phase == "MONTH_RESULT" or state_.phase == "YEAR_REPORT")
                and pageId == "LOCATIONS" then
                return false
            end
            if (FatherIllnessService.PendingType(state_)
                or CarAccidentService.PendingType(state_)) and pageId ~= "MONTH" then
                return false
            end
            if not IsPersistentFirstMonthNotice(autoEventNotice_) then
                DismissAutoEventNotice()
            end
            state_.currentPage = pageId
            if pageId == "LOCATIONS" then HealthLocationEngine.EnsureMonth(state_) end
            Save()
            Render()
        end,
        getMusicVolumePercent = function()
            return math.floor(UserSettings.GetMusicVolume(userSettings_) * 100 + 0.5)
        end,
        getSoundEnabled = function()
            return UserSettings.GetSoundEnabled(userSettings_)
        end,
        onSoundEnabledChange = function(enabled)
            UserSettings.SetSoundEnabled(userSettings_, enabled)
            UserSettings.Save(userSettings_)
            ClickSound.SetEnabled(enabled)
            if enabled then ClickSound.Play() end
        end,
        onMusicVolumeChange = function(percent)
            UserSettings.SetMusicVolume(userSettings_, percent / 100)
            UserSettings.Save(userSettings_)
            BackgroundMusic.SetVolume(userSettings_.musicVolume)
        end,
        onReplayMainPageTutorial = function()
            SetMainPageTutorial("active", 1)
            state_.currentPage = "MONTH"
            Save()
            Render()
        end,
        onAdvanceMainPageTutorial = function(step)
            DeferTutorialAction(function()
                local tutorial = state_.uiState and state_.uiState.tutorials
                    and state_.uiState.tutorials[MainPageTutorial.Id] or nil
                if not tutorial or tutorial.status ~= "active" then return end
                if step >= MainPageTutorial.StepCount() then
                    SetMainPageTutorial("completed", MainPageTutorial.StepCount())
                else
                    SetMainPageTutorial("active", step + 1)
                end
                Save()
                Render()
            end)
        end,
        onSkipMainPageTutorial = function()
            DeferTutorialAction(function()
                SetMainPageTutorial("completed", MainPageTutorial.StepCount())
                tutorialHelpHintUntil_ = nil
                Save()
                Render()
            end)
        end,
        onAdvanceResultCoachGuide = function(step)
            DeferTutorialAction(function()
                local uiState = state_.uiState or {}
                local guide = uiState.resultCoachGuide
                if not guide or guide.status ~= "active" then return end
                if step == 1 then
                    guide.step = 2
                    if guide.kind == "NPC" then
                        state_.currentPage = "PROFILE"
                        state_.profileTabId = "RELATIONS"
                        state_.profileNpcId = nil
                    elseif guide.kind == "ARUO_DRUG" then
                        state_.currentPage = "MONTH"
                    elseif guide.kind == "MONEY_RELIEF" then
                        DismissAutoEventNotice()
                        state_.currentPage = "MONTH"
                    else
                        state_.currentPage = "LOCATIONS"
                        uiState.locationPage = uiState.locationPage or {}
                        uiState.locationPage.specialLocationsExpanded = true
                        HealthLocationEngine.EnsureMonth(state_)
                    end
                elseif guide.kind == "NPC" and step < 4 then
                    guide.step = step + 1
                    if step == 3 then
                        state_.currentPage = "PROFILE"
                        state_.profileTabId = "RELATIONS"
                        state_.profileNpcId = guide.targetId
                    end
                elseif guide.kind == "ARUO_DRUG" and step < 5 then
                    guide.step = step + 1
                    if step == 2 then
                        state_.currentPage = "LOCATIONS"
                    elseif step == 4 then
                        state_.currentPage = "PROFILE"
                        state_.profileTabId = "RECORDS"
                        state_.profileNpcId = nil
                    end
                else
                    if guide.kind == "LOCATION" or guide.kind == "GYM_PART_TIME"
                        or guide.kind == "MONEY_RELIEF" then
                        state_.currentPage = "MONTH"
                    end
                    if guide.kind == "MONEY_RELIEF" then
                        reopenMoneyReliefAfterGuide_ = true
                    end
                    uiState.resultCoachGuide = nil
                    StartNextResultCoachGuide()
                end
                TutorialUnlockService.PrepareAruoDrugGuideStep(
                    state_, uiState.resultCoachGuide
                )
                Save()
                Render()
            end)
        end,
        onSkipResultCoachGuide = function()
            DeferTutorialAction(function()
                local uiState = state_.uiState or {}
                local guide = uiState.resultCoachGuide
                if guide and (guide.kind == "LOCATION" or guide.kind == "GYM_PART_TIME"
                    or guide.kind == "MONEY_RELIEF") then
                    state_.currentPage = "MONTH"
                end
                uiState.resultCoachGuide = nil
                StartNextResultCoachGuide()
                Save()
                Render()
            end)
        end,
        onSetSpecialLocationsExpanded = function(expanded)
            state_.uiState = state_.uiState or {}
            state_.uiState.locationPage = state_.uiState.locationPage or {}
            state_.uiState.locationPage.specialLocationsExpanded = expanded == true
            Save()
        end,
        onVisitTrainingLocation = function(locationId)
            local changed = TrainingLocationService.MarkVisited(state_, locationId)
            if changed then Save() end
            return changed
        end,
        onCommitLocationEntry = function(locationId, isTrainingLocation)
            DismissAutoEventNotice()
            if CareerActionBlocked() then return false end
            local committed = HealthLocationEngine.CommitLocationEntry(
                state_, locationId, isTrainingLocation == true
            )
            if committed then Save() end
            return committed
        end,
        onResolveHealthLocation = function(locationId, choiceId)
            DismissAutoEventNotice()
            if CareerActionBlocked() then return nil end
            if locationId == "HOSPITAL" and choiceId == "install_prosthesis" then
                if not CarAccidentService.OpenProsthesisAtHospital(state_) then return nil end
                Save()
                return { openHospitalProsthesis = true }
            end
            local result = HealthLocationEngine.Resolve(state_, locationId, choiceId)
            if result then
                SyncSceneObservationState()
                Save()
            end
            return result
        end,
        onResolveNpcLocationEvent = function(locationId, eventId, choiceId, options)
            DismissAutoEventNotice()
            if CareerActionBlocked() then return nil end
            options = options or {}
            local event = NpcEventService.Get(eventId)
            local selectedChoice = nil
            for _, choice in ipairs(event and event.choices or {}) do
                if choice.id == choiceId then
                    selectedChoice = choice
                    break
                end
            end
            local isNpcRomance = selectedChoice
                and selectedChoice.relationshipRoute == "lover"
            if isNpcRomance and StudentCareerSystem.IsHighSchoolStudent(state_) then return false end
            local romanceNpcId = isNpcRomance and event and event.npcIds
                and event.npcIds[1] or nil
            if isNpcRomance and LifeBackgroundData.HasExistingPartner(
                state_.lifeBackground, romanceNpcId
            ) and options.replaceExistingPartner ~= true then
                return "confirmation_required"
            end
            local replacedNpcId = isNpcRomance and options.replaceExistingPartner == true
                and state_.lifeBackground and state_.lifeBackground.partnerType == "npc"
                and state_.lifeBackground.partnerNpcId or nil
            local result = HealthLocationEngine.ResolveNpcLocationEvent(
                state_, locationId, eventId, choiceId
            )
            if result then
                if isNpcRomance and romanceNpcId then
                    local npc = NpcData.Get(romanceNpcId)
                    local replacementText = replacedNpcId
                        and NpcRelationshipService.RetireReplacedPartner(
                            state_, replacedNpcId, npc and npc.name or "这个人"
                        ) or nil
                    LifeBackgroundData.SetNpcPartner(
                        state_, romanceNpcId, npc and npc.name or "这个人"
                    )
                    if replacementText then
                        result.text = result.text or {}
                        table.insert(result.text, replacementText)
                    end
                end
                SyncSceneObservationState()
                Save()
            end
            return result
        end,
        onResolveTrainingLocation = function(trainingLocationId, choiceId)
            DismissAutoEventNotice()
            if CareerActionBlocked() then return nil end
            local result = HealthLocationEngine.ResolveTrainingLocation(
                state_, trainingLocationId, choiceId
            )
            if result then
                SyncSceneObservationState()
                Save()
            end
            return result
        end,
        onStartTrainingProject = function(projectId)
            DismissAutoEventNotice()
            if CareerActionBlocked() then return false end
            local started = TrainingProjectService.Start(state_, state_.currentLedger, projectId)
            if not started then return false end
            Save()
            Render()
            return true
        end,
        onChooseTrainingProjectAction = function(actionId)
            DismissAutoEventNotice()
            if CareerActionBlocked() then return false end
            local result = TrainingProjectService.ChooseAction(
                state_, state_.currentLedger, actionId
            )
            if not result then return false end
            SyncSceneObservationState()
            Save()
            Render()
            return true
        end,
        onPurchaseVendingItem = function(itemId)
            DismissAutoEventNotice()
            if CareerActionBlocked() then
                return { ok = false, message = "先把毕业或职业病处理完。贩卖机暂不参与人生转场。" }
            end
            local result = EconomySystem.PurchaseVending(state_, state_.currentLedger, itemId)
            if result and result.ok then Save() end
            return result
        end,
        onPurchaseStoreItem = function(itemId)
            DismissAutoEventNotice()
            if CareerActionBlocked() then
                return { ok = false, message = "强制事件还在门口。商店决定先不收这笔活钱。" }
            end
            local result = EconomySystem.PurchaseStoreItem(state_, state_.currentLedger, itemId)
            if result and result.ok then Save() end
            return result
        end,
        onUseMassageGun = function()
            DismissAutoEventNotice()
            if CareerActionBlocked() then
                return { ok = false, message = "身份还没落地，筋膜枪拒绝替系统转场。" }
            end
            local result = EconomySystem.UseMassageGun(state_, state_.currentLedger)
            if result and result.ok then Save() end
            return result
        end,
        onUseFoamRoller = function()
            DismissAutoEventNotice()
            if CareerActionBlocked() then
                return { ok = false, message = "身份还没落地，泡沫轴拒绝替系统转场。" }
            end
            local result = EconomySystem.UseFoamRoller(state_, state_.currentLedger)
            if result and result.ok then Save() end
            return result
        end,
        onRefresh = function(options)
            DismissAutoEventNotice()
            if options and options.preserveMainScroll and state_.currentPage == "LOCATIONS" then
                local currentRoot = UI.GetRoot()
                local mainScroll = currentRoot
                    and currentRoot:FindById("tutorial-main-scroll") or nil
                if mainScroll and mainScroll.GetScroll then
                    local _, scrollY = mainScroll:GetScroll()
                    pendingMainScrollRestoreY_ = scrollY or 0
                end
            end
            Save()
            Render()
        end,
        onCancelPendingLocationEntry = function(locationId, isTrainingLocation)
            local actionId = HealthLocationEngine.ActionId(locationId, isTrainingLocation)
            local cancelled = HealthLocationEngine.CancelPendingAction(state_, actionId)
            if cancelled then Save() end
            return cancelled
        end,
        onDiagnoseAnomalies = function()
            DismissAutoEventNotice()
            if CareerActionBlocked() then
                return false, "请先完成当前必须处理的事件。"
            end
            local ledger = state_.currentLedger
            if ledger and ledger.pendingLocationEntry
                and not HealthLocationEngine.IsPendingAction(ledger, "HOSPITAL") then
                return false, "请先完成第一次事件。"
            end
            if ledger and not ledger.settlement
                and HealthLocationEngine.IsServiceAvailable(state_, "HOSPITAL") then
                local result = HealthLocationEngine.Resolve(
                    state_, "HOSPITAL", "diagnose_anomalies"
                )
                if result then
                    SyncSceneObservationState()
                    Save()
                    Render()
                    return true
                end
            end
            return false, "本月可处理次数已经用完。"
        end,
        onDeferDiagnosis = function()
            DismissAutoEventNotice()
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
        onToggleNpcInterest = function(npcId)
            if not NpcInterestService.Toggle(state_, npcId) then return false end
            Save()
            Render()
            return true
        end,
        onOpenNpc = function(npcId)
            DismissAutoEventNotice()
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
        onStartNpcBreakup = function(npcId)
            DismissAutoEventNotice()
            local breakupEvent = NpcBreakupService.Begin(state_, npcId)
            if not breakupEvent then return false end
            if not NpcBreakupService.Complete(state_, npcId) then return false end
            breakupEvent.returnPhase = state_.phase
            state_.breakupEvent = breakupEvent
            state_.phase = "NPC_BREAKUP_EVENT"
            state_.currentPage = "PROFILE"
            Save()
            Render()
            return true
        end,
        onStartNpcDivorce = function(npcId)
            DismissAutoEventNotice()
            local divorceEvent = NpcBreakupService.BeginDivorce(state_)
            if not divorceEvent then return false end
            if npcId ~= nil and divorceEvent.npcId ~= npcId then return false end
            if not NpcBreakupService.CompleteDivorce(state_, divorceEvent) then return false end
            divorceEvent.returnPhase = state_.phase
            state_.breakupEvent = divorceEvent
            state_.phase = "NPC_BREAKUP_EVENT"
            state_.currentPage = "PROFILE"
            Save()
            Render()
            return true
        end,
        onConfirmMoveOut = function(residence)
            local background = state_ and state_.lifeBackground or nil
            if not background or background.residence == "with_partner" then return false end
            if residence ~= "alone" and residence ~= "with_parents"
                and residence ~= "shared" then return false end
            if residence == background.residence then return false end
            if not EconomySystem.Spend(state_, state_.currentLedger, 20, "moving_cost") then
                return false
            end
            background.residence = residence
            state_.lifeTags = LifeBackgroundData.Tags(background)
            Save()
            Render()
            return true
        end,
        onConfirmNpcBreakup = function(npcId)
            local breakupEvent = state_.breakupEvent
            if not breakupEvent or breakupEvent.npcId ~= npcId then return false end
            local returnToOverview = breakupEvent.separationKind == "DIVORCE"
            state_.phase = breakupEvent.returnPhase or "MONTH_ACTIVE"
            state_.breakupEvent = nil
            state_.currentPage = "PROFILE"
            state_.profileTabId = returnToOverview and "OVERVIEW" or "RELATIONS"
            state_.profileNpcId = nil
            Save()
            Render()
            return true
        end,
        onResolveNpcBreakupChoice = function(npcId, choiceId)
            local breakupEvent = state_.breakupEvent
            if not breakupEvent or breakupEvent.npcId ~= npcId then return false end
            if not NpcBreakupService.ResolveAfterChoice(state_, npcId, choiceId) then return false end
            state_.phase = breakupEvent.returnPhase or "MONTH_ACTIVE"
            state_.breakupEvent = nil
            state_.currentPage = "PROFILE"
            state_.profileTabId = "RELATIONS"
            state_.profileNpcId = npcId
            Save()
            Render()
            return true
        end,
        onPrepareMonth = function()
            DismissAutoEventNotice()
            if OpenPendingCareerEvent() then
                Save()
                Render()
                return
            end
            PrepareMonth()
            Save()
            Render()
        end,
        onResolveMonth = function(choiceId, options)
            DismissAutoEventNotice()
            if CareerActionBlocked() then return end
            options = options or {}
            local ledger = state_.currentLedger
            local selectedChoice = nil
            for _, choice in ipairs(ledger and ledger.responseEvent and ledger.responseEvent.choices or {}) do
                if choice.id == choiceId then
                    selectedChoice = choice
                    break
                end
            end
            local startsSurgeryTransition = selectedChoice
                and selectedChoice.seriousInjuryTreatment == "surgery"
            local isNpcRomance = selectedChoice and selectedChoice.relationshipRoute == "lover"
            if isNpcRomance and StudentCareerSystem.IsHighSchoolStudent(state_) then
                return false
            end
            local romanceNpcId = isNpcRomance and ledger.responseEvent.npcIds
                and ledger.responseEvent.npcIds[1] or nil
            if isNpcRomance and selectedChoice.disallowPartnerReplacement == true
                and LifeBackgroundData.HasExistingPartner(
                    state_.lifeBackground, romanceNpcId
                ) then return false end
            if isNpcRomance and LifeBackgroundData.HasExistingPartner(
                state_.lifeBackground, romanceNpcId
            ) and options.replaceExistingPartner ~= true then
                return "confirmation_required"
            end
            local replacedNpcId = isNpcRomance and options.replaceExistingPartner == true
                and state_.lifeBackground and state_.lifeBackground.partnerType == "npc"
                and state_.lifeBackground.partnerNpcId or nil
            -- Ordinary decisions use the last committed disk save for error
            -- rollback. Only an explicitly fatal choice needs an embedded
            -- checkpoint for the intentional "load before death" feature.
            ---@type table|nil
            local preChoiceCheckpoint = nil
            local resolved, failure = StateTransaction.Run({
                begin = function()
                    if stateTransactionActive_ then
                        error("another state transaction is already active")
                    end
                    stateTransactionActive_ = true
                    stateSaveDeferred_ = false
                end,
                resolve = function()
                    if StateTransaction.ChoiceNeedsDeathCheckpoint(selectedChoice) then
                        preChoiceCheckpoint = DeepCopy(state_)
                        preChoiceCheckpoint.preDeathCheckpoint = nil
                    end
                    return MonthEngine.ResolveMonth(state_, choiceId)
                end,
                afterResolve = function()
                    if startsSurgeryTransition and state_.phase ~= "GAME_OVER" then
                        BeginNarrativeTransition(SurgeryTransitionPage.Texts.surgery)
                    end
                    if state_.phase == "GAME_OVER" then
                        state_.preDeathCheckpoint = preChoiceCheckpoint
                    end
                    if isNpcRomance and romanceNpcId then
                        local npc = NpcData.Get(romanceNpcId)
                        local replacementText = replacedNpcId
                            and NpcRelationshipService.RetireReplacedPartner(
                                state_, replacedNpcId, npc and npc.name or "这个人"
                            ) or nil
                        LifeBackgroundData.SetNpcPartner(
                            state_, romanceNpcId, npc and npc.name or "这个人"
                        )
                        if replacementText and ledger then
                            ledger.directResult = ledger.directResult or {}
                            table.insert(ledger.directResult, replacementText)
                            if ledger.eventResultSnapshot then
                                ledger.eventResultSnapshot.resultText = ledger.directResult
                            end
                        end
                    end
                    SyncSceneObservationState()
                    QueueAutoEventNotice()
                end,
                render = Render,
                -- Bypass Save() while the transaction gate is active. This is
                -- the only disk write, after the result page is fully usable.
                commit = function()
                    return SaveSystem.Save(state_)
                end,
                finish = function()
                    stateTransactionActive_ = false
                    stateSaveDeferred_ = false
                end,
                rollback = function(transactionFailure)
                    print("[StateTransaction] month resolution rolled back\n"
                        .. tostring(transactionFailure))
                    autoEventNotice_ = nil
                    autoEventNoticeWidget_ = nil
                    local restored = SaveSystem.Load()
                    if restored then
                        state_ = restored
                        local recoveryOk, recoveryFailure = StateTransaction.Try(Render)
                        if not recoveryOk then
                            print("[StateTransaction] rollback render failed\n"
                                .. tostring(recoveryFailure))
                            ShowRecoveryPage(
                                "本次处理没有写入存档，但旧页面也未能恢复。请返回标题后重新读取。",
                                recoveryFailure
                            )
                        end
                    else
                        ShowRecoveryPage(
                            "没有找到可恢复的有效存档。本次异常状态不会继续写入。",
                            transactionFailure
                        )
                    end
                end,
            })
            if failure then return "resolve_failed" end
            return resolved
        end,
        onObserveScene = function(hotspot, observationId, monthKey)
            DismissAutoEventNotice()
            local progress = EnsureSceneObservationProgress()
            progress.discoveredHotspots[hotspot] = true
            if not Contains(progress.viewedObservationIds, observationId) then
                table.insert(progress.viewedObservationIds, observationId)
            end
            progress.monthlyViewedHotspots[monthKey] = progress.monthlyViewedHotspots[monthKey] or {}
            progress.monthlyViewedHotspots[monthKey][hotspot] = true
            if hotspot == "character" then MonthEngine.MarkBodyAdviceViewed(state_) end
            Save()
        end,
        onInteractCat = function(monthKey)
            DismissAutoEventNotice()
            local progress = EnsureSceneObservationProgress()
            if progress.monthlyCatInteractions[monthKey] then return false end
            progress.monthlyCatInteractions[monthKey] = true
            local ledger = state_.currentLedger
            UnifiedState.ApplyDelta(state_, ledger, "scene_cat_first_touch", "liveState.stress", -5)
            UnifiedState.ApplyDelta(state_, ledger, "scene_cat_first_touch", "liveState.energy", 5)
            Save()
            return true
        end,
        onBeginNextYearPlan = function()
            if OpenPendingCareerEvent() then
                Save()
                Render()
                return
            end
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
        onConfirmEndLife = function()
            if not state_ or state_.phase ~= "YEAR_REPORT" then return false end
            local ledger = state_.currentLedger
            if ledger then
                ledger.gameOver = true
                ledger.gameOverReason = GameOverResult.DeathReason.VOLUNTARY_END
            end
            state_.currentYearReport = GameOverResult.Build(
                state_, ledger, GameOverResult.DeathReason.VOLUNTARY_END
            )
            state_.phase = "GAME_OVER"
            state_.currentPage = "MONTH"
            Save()
            Render()
            return true
        end,
        onRegisterAnnualPlan = function(commitment, annualRange)
            if OpenPendingCareerEvent() then
                Save()
                Render()
                return
            end
            GameState.AdvanceMonth(state_)
            GameState.RegisterAnnualPlan(state_, commitment, annualRange)
            state_.currentYearReport = nil
            PrepareMonth()
            Save()
            Render()
        end,
        onNextMonth = function()
            DismissAutoEventNotice()
            if state_.time.month == 12 and state_.currentYearReport then
                state_.phase = "YEAR_REPORT"
            elseif OpenPendingCareerEvent() then
                -- 强制事件占住月份推进，处理完成后再进入下个月。
            else
                GameState.AdvanceMonth(state_)
                PrepareMonth()
            end
            Save()
            Render()
        end,
        onContinueStudentStage = function()
            local result = StudentCareerSystem.ContinueStudy(state_)
            if not result then return end
            state_.studentOccupationSelectionDraft = nil
            state_.studentCareerResult = {
                title = "《学籍已经续上，未来没有随单附赠》",
                body = result.text[1],
                text = { result.text[2], result.text[3] },
            }
            state_.phase = "STUDENT_CAREER_RESULT"
            Save()
            Render()
        end,
        onBeginStudentWorkforce = function()
            if not StudentCareerSystem.BeginWorkforceSelection(state_) then return end
            state_.studentOccupationSelectionDraft = state_.studentOccupationSelectionDraft or {}
            state_.phase = "STUDENT_OCCUPATION_SELECT"
            Save()
            Render()
        end,
        onUpdateStudentOccupationDraft = function(occupationId, specializationId)
            state_.studentOccupationSelectionDraft = {
                occupationId = occupationId,
                specializationId = specializationId,
            }
            Save()
        end,
        onSelectStudentOccupation = function(occupationId, specializationId)
            local result = StudentCareerSystem.TransitionToOccupation(
                state_, occupationId, specializationId
            )
            if not result then return end
            state_.studentOccupationSelectionDraft = nil
            state_.studentCareerResult = {
                title = "《学生身份已经停止续费》",
                body = result.text[1],
                text = { result.text[2], result.text[3] },
            }
            state_.phase = "STUDENT_CAREER_RESULT"
            Save()
            Render()
        end,
        onResolvePostStudentDisease = function()
            local result = StudentCareerSystem.ResolveOccupationalDisease(state_)
            if not result then return end
            local condition = result.condition
            local resultLine = result.type == "upgraded"
                and string.format("%s Lv.%d → Lv.%d", condition.name, result.previousLevel, condition.level)
                or string.format("%s Lv.%d", condition.name, condition.level)
            state_.studentCareerResult = {
                title = result.type == "upgraded"
                    and "《旧问题确认这不是偶发情况》"
                    or "《身体收下了迟到的入职礼物》",
                body = result.type == "upgraded"
                    and "原有职业基础病加重：" .. resultLine
                    or "职业基础病新增：" .. resultLine,
                text = {
                    result.reason,
                    result.type == "upgraded"
                        and (condition.level >= 4
                            and "该问题已经没有更高的等级可以申请。"
                            or "身体确认这不是偶发情况。")
                        or (StudentCareerData.AcquireAftermath[state_.occupation]
                            or "旧病不走，新病入住。"),
                },
            }
            state_.phase = "STUDENT_CAREER_RESULT"
            Save()
            Render()
        end,
        onConfirmResignation = function()
            local result = StudentCareerSystem.Resign(state_)
            if not result then return false end
            Save()
            Render()
            return true
        end,
        onEarlyDebtRepayment = function(amount)
            local result = DebtSystem.RepayEarly(state_, state_.currentLedger, amount)
            if result.ok then
                Save()
                Render()
            end
            return result
        end,
        onConfirmJobLoss = function()
            local result = StudentCareerSystem.EnterUnemployment(state_)
            if not result then return end
            state_.studentCareerResult = {
                title = "《离职祝福已经签收》",
                body = result.text[1],
                text = { result.text[2] },
            }
            state_.phase = "STUDENT_CAREER_RESULT"
            Save()
            Render()
        end,
        onPayFatherTreatment = function()
            if not FatherIllnessService.PayCashForTreatment(state_) then return false end
            BeginNarrativeTransition(
                SurgeryTransitionPage.Texts.fatherTreatment,
                SurgeryTransitionPage.Texts.fatherTreatmentEmphasis
            )
            Save()
            Render()
            return true
        end,
        onWatchSeriousInjuryMedicalLoanAd = function(choiceId)
            if seriousInjuryMedicalAdActive_
                or not SeriousInjuryService.CanUseEmergencyLoan(state_, choiceId) then
                return false
            end
            seriousInjuryMedicalAdActive_ = true
            local event = state_.currentLedger and state_.currentLedger.responseEvent or nil
            if event then event.medicalLoanAdMessage = nil end
            RequestRewardVideoAd("serious_injury_medical_loan", function(result)
                seriousInjuryMedicalAdActive_ = false
                local currentEvent = state_.currentLedger
                    and state_.currentLedger.responseEvent or nil
                if result and result.success
                    and SeriousInjuryService.AuthorizeEmergencyLoan(state_, choiceId) then
                    local resolved = callbacks.onResolveMonth(choiceId)
                    if not resolved and currentEvent then
                        currentEvent.medicalLoanAdMessage = "借款治疗没有完成，请稍后重试。"
                        Save()
                        Render()
                    end
                else
                    local message = result and result.msg or "unknown error"
                    if currentEvent then
                        currentEvent.medicalLoanAdMessage = message == "embed manual close"
                            and "需要完整观看广告，才能获得医疗应急借款。"
                            or message == "unsupported platform"
                                and "当前环境暂不支持广告，请在 TapTap 真机环境中重试。"
                            or "广告播放失败，请稍后重试。"
                    end
                    print("[SeriousInjury] rewarded ad failed: " .. tostring(message))
                    Save()
                    Render()
                end
            end)
            return true
        end,
        onWatchFatherMedicalLoanAd = function()
            if fatherMedicalAdActive_ then return false end
            local illness = FatherIllnessService.Ensure(state_)
            if illness.pendingForcedEvent ~= "father_illness"
                or illness.loanEligibilityUnlocked then return false end
            fatherMedicalAdActive_ = true
            illness.adMessage = nil
            RequestRewardVideoAd("father_medical_loan", function(result)
                fatherMedicalAdActive_ = false
                local current = FatherIllnessService.Ensure(state_)
                if result and result.success then
                    local unlocked = FatherIllnessService.UnlockMedicalLoan(state_)
                    if unlocked and FatherIllnessService.UseMedicalLoanForTreatment(state_) then
                        BeginNarrativeTransition(
                            SurgeryTransitionPage.Texts.fatherTreatment,
                            SurgeryTransitionPage.Texts.fatherTreatmentEmphasis
                        )
                    else
                        current.adMessage = "借款治疗没有完成，请稍后重试。"
                    end
                else
                    local message = result and result.msg or "unknown error"
                    print("[FatherIllness] rewarded ad failed: " .. tostring(message))
                    current.adMessage = message == "embed manual close"
                        and "需要完整观看广告，才能获得医疗应急借款资格。"
                        or message == "unsupported platform"
                            and "当前环境暂不支持广告，请在 TapTap 真机环境中重试。"
                        or "广告播放失败，请稍后重试。"
                end
                Save()
                Render()
            end)
            return true
        end,
        onUseFatherMedicalLoan = function()
            if not FatherIllnessService.UseMedicalLoanForTreatment(state_) then return false end
            BeginNarrativeTransition(
                SurgeryTransitionPage.Texts.fatherTreatment,
                SurgeryTransitionPage.Texts.fatherTreatmentEmphasis
            )
            Save()
            Render()
            return true
        end,
        onDeferFatherTreatment = function()
            if not FatherIllnessService.DeferTreatment(state_) then return false end
            Save()
            Render()
            return true
        end,
        onAcknowledgeFatherDeath = function()
            if not FatherIllnessService.AcknowledgeDeath(state_) then return false end
            BeginNarrativeTransition(SurgeryTransitionPage.Texts.fatherDeath)
            Save()
            Render()
            return true
        end,
        onAcknowledgeFatherRecovery = function()
            if not FatherIllnessService.AcknowledgeRecovery(state_) then return false end
            Save()
            Render()
            return true
        end,
        onCarAccidentPayTreatment = function(treatmentId)
            if not CarAccidentService.PayTreatment(state_, treatmentId) then return false end
            BeginNarrativeTransition(
                SurgeryTransitionPage.Texts.carAccidentTreatment,
                SurgeryTransitionPage.Texts.carAccidentTreatmentEmphasis
            )
            Save(); Render(); return true
        end,
        onCarAccidentNoMoney = function()
            if not CarAccidentService.ChooseNoMoney(state_) then return false end
            BeginNarrativeTransition(
                SurgeryTransitionPage.Texts.carAccidentGiveUp,
                SurgeryTransitionPage.Texts.carAccidentGiveUpEmphasis
            )
            Save(); Render(); return true
        end,
        onCarAccidentWatchLoanAd = function(purpose, options)
            if carAccidentMedicalAdActive_ then return false end
            local accident = CarAccidentService.Ensure(state_)
            local hospitalProsthesis = accident.prosthesisOfferSource == "hospital"
                and CarAccidentService.CanInstallAtHospital(state_)
            if (not accident.pendingForcedEvent and not hospitalProsthesis)
                or accident.loanEligibility[purpose] then return false end
            carAccidentMedicalAdActive_ = true
            accident.adMessage = nil
            RequestRewardVideoAd("car_accident_medical_loan:" .. tostring(purpose), function(result)
                carAccidentMedicalAdActive_ = false
                local current = CarAccidentService.Ensure(state_)
                if result and result.success then
                    local completed = false
                    if CarAccidentService.UnlockLoan(state_, purpose) then
                        local treatmentId = purpose:match("^treatment_(.+)$")
                        local prosthesisKind = purpose:match("^prosthesis_(.+)$")
                        if treatmentId then
                            completed = CarAccidentService.BorrowForTreatment(
                                state_, treatmentId
                            ) == true
                            if completed then
                                BeginNarrativeTransition(
                                    SurgeryTransitionPage.Texts.carAccidentTreatment,
                                    SurgeryTransitionPage.Texts.carAccidentTreatmentEmphasis
                                )
                            end
                        elseif prosthesisKind then
                            local fromHospital = current.prosthesisOfferSource == "hospital"
                            completed = CarAccidentService.InstallProsthesis(
                                state_, prosthesisKind, true
                            ) == true
                            if completed then
                                BeginNarrativeTransition(
                                    SurgeryTransitionPage.Texts.prosthesisInstalled,
                                    SurgeryTransitionPage.Texts.prosthesisInstalledEmphasis
                                )
                            end
                            if completed and fromHospital then
                                HealthLocationEngine.CompletePendingAction(
                                    state_, "HOSPITAL"
                                )
                            end
                        end
                    end
                    if not completed then
                        current.adMessage = "借款医疗操作没有完成，请稍后重试。"
                    end
                    result.medicalActionCompleted = completed
                else
                    current.adMessage = result and result.msg == "embed manual close"
                        and "需要完整观看广告，才能获得医疗应急借款资格。"
                        or result and result.msg == "unsupported platform"
                            and "当前环境暂不支持广告，请在 TapTap 真机环境中重试。"
                        or "广告播放失败，请稍后重试。"
                    print("[CarAccident] rewarded ad failed: "
                        .. tostring(result and result.msg or "unknown error"))
                end
                Save()
                if result and result.success and result.medicalActionCompleted then
                    Render()
                elseif options and options.onComplete then
                    options.onComplete(result)
                else
                    Render()
                end
            end)
            return true
        end,
        onCarAccidentUseTreatmentLoan = function(treatmentId)
            if not CarAccidentService.BorrowForTreatment(state_, treatmentId) then return false end
            BeginNarrativeTransition(
                SurgeryTransitionPage.Texts.carAccidentTreatment,
                SurgeryTransitionPage.Texts.carAccidentTreatmentEmphasis
            )
            Save(); Render(); return true
        end,
        onCarAccidentInstallProsthesis = function(kind, useLoan, options)
            local fromHospital = CarAccidentService.Ensure(state_).prosthesisOfferSource
                == "hospital"
            if fromHospital and not HealthLocationEngine.IsPendingAction(
                state_.currentLedger, "HOSPITAL"
            ) then return false end
            if not CarAccidentService.InstallProsthesis(state_, kind, useLoan) then return false end
            BeginNarrativeTransition(
                SurgeryTransitionPage.Texts.prosthesisInstalled,
                SurgeryTransitionPage.Texts.prosthesisInstalledEmphasis
            )
            if fromHospital then
                HealthLocationEngine.CompletePendingAction(state_, "HOSPITAL")
            end
            Save()
            if not (options and options.suppressRender) then Render() end
            return true
        end,
        onCarAccidentPostponeProsthesis = function(options)
            local fromHospital = CarAccidentService.Ensure(state_).prosthesisOfferSource
                == "hospital"
            if not CarAccidentService.PostponeProsthesis(state_) then return false end
            if fromHospital then
                HealthLocationEngine.CancelPendingAction(state_, "HOSPITAL")
            end
            Save()
            if not (options and options.suppressRender) then Render() end
            return true
        end,
        onCarAccidentResolveFollowup = function(choice)
            if not CarAccidentService.ResolveFollowup(state_, choice) then return false end
            Save(); Render(); return true
        end,
        onConfirmFreelancerTransition = function(choiceId)
            local result = choiceId == "reject_freelance_work"
                and StudentCareerSystem.RejectFreelancerTransition(state_)
                or StudentCareerSystem.BecomeFreelancerAfterUnemployment(state_)
            if not result then return end
            state_.studentCareerResult = {
                title = result.title or "《谋生方式已经无法归类》",
                body = result.text[1],
                text = { result.text[2], result.text[3] },
            }
            state_.phase = "STUDENT_CAREER_RESULT"
            Save()
            Render()
        end,
        onFinishStudentCareerResult = function()
            if state_.phase ~= "STUDENT_CAREER_RESULT" or not state_.studentCareerResult then return end
            state_.studentCareerResult = nil
            if state_.currentYearReport then
                state_.phase = "ANNUAL_PLAN"
            else
                GameState.AdvanceMonth(state_)
                PrepareMonth()
            end
            Save()
            Render()
        end,
        onDebugQuickJump = function(targetMonth, seed, health, energy, stress)
            local result = DebugTestSystem.QuickJump(
                state_, targetMonth, seed, health, energy, stress
            )
            Save()
            return result
        end,
        onDebugSimulateToMonth = function(targetMonth, seed)
            local result = DebugTestSystem.SimulateToMonth(state_, targetMonth, seed)
            Save()
            return result
        end,
        onDebugForceEvent = function(eventType, seed, bodyEventIndex)
            local result = DebugTestSystem.ForceEvent(
                state_, eventType, seed, bodyEventIndex
            )
            Save()
            return result
        end,
        onSaveDebugSnapshot = function()
            debugSnapshot_ = DeepCopy(state_)
            return { ok = true, message = "当前档案已保存为临时测试快照。退出游戏后快照会消失。" }
        end,
        onRestoreDebugSnapshot = function()
            if not debugSnapshot_ then
                return { ok = false, message = "还没有保存临时测试快照。" }
            end
            state_ = DeepCopy(debugSnapshot_)
            Save()
            return { ok = true, message = "临时测试快照已经恢复。关闭控制台后刷新页面。" }
        end,
        onRestartGame = function()
            if SaveSystem.Reset() then
                -- A finished life returns to the start page as a fresh entry
                -- transaction. The previous entry latch must not survive the
                -- death report, otherwise the next profile/annual-plan submit
                -- is silently rejected by onCreateGame.
                BackgroundMusic.Stop()
                state_ = nil
                debugSnapshot_ = nil
                pendingNewGame_ = nil
                pendingNewGameSetupSlot_ = nil
                newGameTargetSlot_ = nil
                entryLoading_ = nil
                surgeryTransition_ = nil
                entryRequestConsumed_ = false
                pendingInitialRender_ = false
                mainViewProbeStartedAt_ = nil
                fadeMainOnNextRender_ = false
                autoEventNotice_ = nil
                autoEventNoticeWidget_ = nil
                tutorialHelpHintUntil_ = nil
                showStartPage_ = true
                startPageSceneLine_ = StartPage.PickSceneLine()
                startPageSaveUpdatedAt_ = nil
                print("[GameOver] life reset; returned to start page")
                Render()
            end
        end,
        onLoadGame = function()
            DeferTutorialAction(function() ReturnToTitle(true) end)
        end,
        onReturnToTitle = function()
            -- Settings closes its own Modal first; wait for the next Update
            -- before replacing the root that dispatched this pointer gesture.
            DeferTutorialAction(function() ReturnToTitle(false) end)
        end,
    }

    local startedAt = NowMs()
    local root = AppView.Build(state_, callbacks)
    local buildMs = NowMs() - startedAt
    local displayRoot = root
    local preparingBehindLoading = entryLoading_ ~= nil
    if preparingBehindLoading then
        entryLoading_.mainPrepared = true
        entryLoading_.mainRoot = root
        entryLoading_.root:SetStyle({
            position = "absolute",
            left = 0, right = 0, top = 0, bottom = 0,
            width = "100%", height = "100%",
            zIndex = 9999,
            opacity = 1,
        })
        displayRoot = UI.Panel {
            width = "100%",
            height = "100%",
            pointerEvents = "box-none",
            children = { root, entryLoading_.root },
        }
        entryLoading_.compositeRoot = displayRoot
        -- Keep the existing loading widget alive while moving it under the
        -- composite root. It is destroyed only when the cover is removed.
        UI.SetRoot(displayRoot, false)
    elseif surgeryTransition_ and surgeryTransition_.root then
        displayRoot = UI.Panel {
            width = "100%", height = "100%",
            pointerEvents = "box-none",
            children = { root, surgeryTransition_.root },
        }
        UI.SetRoot(displayRoot, false)
    else
        UI.SetRoot(displayRoot, true)
    end
    if state_ and state_.initialized and not preparingBehindLoading then
        BackgroundMusic.Start(UserSettings.GetMusicVolume(userSettings_))
    elseif not preparingBehindLoading then
        BackgroundMusic.Stop()
    end
    -- The loading layer has already faded itself out. Keep the new root at a
    -- deterministic opacity: animating the root here races with coach-mark
    -- pulse animations created during this same render/layout pass.
    fadeMainOnNextRender_ = false
    root:SetStyle({ opacity = 1 })
    -- Coach marks depend on final Yoga coordinates. SetRoot only marks layout
    -- dirty, so measure after an explicit layout pass, then lay out the
    -- repositioned overlay once more.
    UI.Layout()
    if pendingMainScrollRestoreY_ ~= nil then
        local mainScroll = root:FindById("tutorial-main-scroll")
        if mainScroll then
            if mainScroll.UpdateContentSize then mainScroll:UpdateContentSize() end
            UI.Layout()
            mainScroll:SetScroll(0, pendingMainScrollRestoreY_)
        end
        pendingMainScrollRestoreY_ = nil
    end
    -- Result guides that must scroll to a newly rendered card are positioned
    -- on the next update, after ScrollView has measured its content height.
    if root.RefreshTutorialLayout and not root.PrepareResultCoachLayout then
        root:RefreshTutorialLayout()
        UI.Layout()
        root._tutorialViewportW = UI.GetWidth()
        root._tutorialViewportH = UI.GetHeight()
    end
    local totalMs = NowMs() - startedAt
    if totalMs >= 8 then
        print(string.format(
            "[Performance] AppView.Build %.1fms | SetRoot total %.1fms",
            buildMs, totalMs
        ))
    end
    -- Guide detection mutates UI metadata. Persist it only after the complete
    -- page has built and laid out, so a render failure cannot poison a save.
    if guideStateChanged then Save() end
end

local function LoadLastCommittedState()
    local restored = SaveSystem.Load()
    if type(restored) ~= "table" or restored.initialized ~= true then return false end
    state_ = restored
    return true
end

local function ResetEntryRuntime()
    pendingNewGame_ = nil
    pendingNewGameSetupSlot_ = nil
    newGameTargetSlot_ = nil
    entryLoading_ = nil
    entryRequestConsumed_ = false
    pendingInitialRender_ = false
    pendingTutorialAction_ = nil
    mainViewProbeStartedAt_ = nil
    fadeMainOnNextRender_ = false
end

ShowRecoveryPage = function(message, failure)
    if failure then
        print("[EntryRecovery] " .. tostring(failure))
    end
    BackgroundMusic.Stop()
    ResetEntryRuntime()
    stateTransactionActive_ = false
    stateSaveDeferred_ = false
    pendingSaveFailure_ = nil

    local function ReturnToTitle()
        LoadLastCommittedState()
        showStartPage_ = true
        startPageOpenLoadSave_ = false
        startPageSceneLine_ = StartPage.PickSceneLine()
        startPageSaveUpdatedAt_ = SaveSystem.GetLastModifiedTime()
        local ok, renderFailure = StateTransaction.Try(Render)
        if not ok then
            ShowRecoveryPage("标题页也未能完成显示，请重启游戏后再试。", renderFailure)
        end
    end

    local function RetryLoad()
        if not LoadLastCommittedState() then
            ShowRecoveryPage("没有找到可读取的有效存档。", "valid save missing")
            return
        end
        showStartPage_ = false
        entryRequestConsumed_ = false
        local ok, retryFailure = StateTransaction.Try(function()
            if not BeginEntryLoading("retry") then
                error("entry retry request was rejected")
            end
        end)
        if not ok then
            ShowRecoveryPage("重新读取仍未能开始，存档没有被改写。", retryFailure)
        end
    end

    UI.SetRoot(GameEntryLoadingPage.BuildFailure({
        message = message,
        onRetry = RetryLoad,
        onReturnToTitle = ReturnToTitle,
    }), true)
end

local function PrepareEntryMainSafely()
    local ok, failure = StateTransaction.Try(Render)
    if ok then return true end

    print("[EntryLoading] main view render failed\n" .. tostring(failure))
    LoadLastCommittedState()
    ShowRecoveryPage(
        "主页面没有完成构建。存档仍保留在上一次可用状态，你可以重试或先返回标题。",
        failure
    )
    return false
end

function App.Update()
    local updateAt = NowMs()
    if lastUpdateAt_ and updateAt - lastUpdateAt_ >= 500 then
        print(string.format("[Performance] frame gap %.1fms", updateAt - lastUpdateAt_))
    end
    lastUpdateAt_ = updateAt
    if pendingTutorialAction_ then
        local action = pendingTutorialAction_
        pendingTutorialAction_ = nil
        action()
        return
    end
    if pendingMoneyGuideOpen_ and not stateTransactionActive_ then
        pendingMoneyGuideOpen_ = false
        QueueResultCoachGuide("MONEY_RELIEF")
        Save()
        Render()
        return
    end
    if state_ and EconomySystem.ConsumeActiveSpendMoneyGuideTrigger(state_) then
        if QueueFirstActiveSpendMoneyGuide() then
            Save()
            pendingMoneyGuideRender_ = true
        end
    end
    if state_ then
        local partTimeChanged, partTimeNeedsSave, partTimeStructureChanged =
            GymPartTimeService.Tick(state_, updateAt)
        if partTimeNeedsSave then Save() end
        if partTimeChanged and gymPartTimeTickListener_
            and updateAt - gymPartTimeLastUiTickAt_ >= 90 then
            gymPartTimeLastUiTickAt_ = updateAt
            gymPartTimeTickListener_(partTimeStructureChanged == true)
        end
    end
    if pendingSaveFailure_ and not stateTransactionActive_ then
        local failure = pendingSaveFailure_
        pendingSaveFailure_ = nil
        ShowRecoveryPage(
            "本次进度未能安全写入。已有旧存档仍被保留，你可以重新读取或返回标题。",
            failure
        )
        return
    end
    if pendingMoneyGuideRender_ and not stateTransactionActive_ then
        pendingMoneyGuideRender_ = false
        Render()
        pendingMoneyGuideOpen_ = true
        return
    end
    if pendingNewGameSetupSlot_ then
        local requestedSlot = pendingNewGameSetupSlot_
        pendingNewGameSetupSlot_ = nil
        print(string.format("[App] opening new game setup for slot %02d", requestedSlot))
        local ok, failure = StateTransaction.Try(Render)
        if not ok then
            ShowRecoveryPage("新档案页面没有完成显示，请返回标题后重试。", failure)
        end
        return
    end
    local currentRoot = UI.GetRoot()
    if currentRoot and currentRoot._resultCoachLayoutPending
        and currentRoot.PrepareResultCoachLayout then
        local stage = currentRoot._resultCoachLayoutStage or "show"
        if stage == "wait_page" then
            if not currentRoot._resultCoachReadyAt then
                -- Let newly rendered location/NPC-detail content complete at
                -- least one ScrollView update before using its content height
                -- to clamp the tutorial's programmatic scroll.
                currentRoot._resultCoachReadyAt = updateAt + 220
            elseif updateAt >= currentRoot._resultCoachReadyAt then
                UI.Layout()
                currentRoot._resultCoachLayoutStage = "scroll"
                currentRoot._resultCoachReadyAt = nil
            end
        elseif stage == "scroll" then
            UI.Layout()
            local found = currentRoot:PrepareResultCoachLayout()
            currentRoot._resultCoachTargetAttempts =
                (currentRoot._resultCoachTargetAttempts or 0) + 1
            if found then
                -- SetScroll updates the scroll state immediately, but absolute
                -- child coordinates settle during following render frames.
                currentRoot._resultCoachLayoutStage = "wait_scroll"
                currentRoot._resultCoachReadyAt = updateAt + 180
            elseif currentRoot._resultCoachTargetAttempts >= 60 then
                -- Roughly one second at 60fps: allow the documented page-level
                -- fallback instead of leaving the guide invisible forever.
                currentRoot._resultCoachLayoutStage = "show"
            end
        elseif stage == "wait_scroll" then
            if updateAt >= (currentRoot._resultCoachReadyAt or updateAt) then
                UI.Layout()
                currentRoot._resultCoachLayoutStage = "show"
            end
        end
        if currentRoot._resultCoachLayoutStage == "show" then
            UI.Layout()
            if currentRoot.RefreshTutorialLayout then
                currentRoot:RefreshTutorialLayout()
                UI.Layout()
            end
            currentRoot._resultCoachLayoutPending = false
            currentRoot._tutorialViewportW = UI.GetWidth()
            currentRoot._tutorialViewportH = UI.GetHeight()
        end
    end
    if currentRoot and currentRoot.RefreshTutorialLayout then
        local layoutW, layoutH = UI.GetWidth(), UI.GetHeight()
        if currentRoot._tutorialViewportW ~= layoutW
            or currentRoot._tutorialViewportH ~= layoutH then
            UI.Layout()
            if currentRoot.PrepareResultCoachLayout then
                currentRoot:PrepareResultCoachLayout()
                UI.Layout()
            end
            currentRoot:RefreshTutorialLayout()
            UI.Layout()
            currentRoot._tutorialViewportW = layoutW
            currentRoot._tutorialViewportH = layoutH
        end
    end
    if pendingInitialRender_ then
        if mainAssetsReady_ then
            pendingInitialRender_ = false
            Render()
        end
        return
    end
    if mainViewProbeStartedAt_ then
        print(string.format(
            "[Performance] enter game visible %.1fms",
            NowMs() - mainViewProbeStartedAt_
        ))
        mainViewProbeStartedAt_ = nil
    end
    if autoEventNotice_ and autoEventNotice_.state == "visible"
        and not autoEventNotice_.pausedAt
        and autoEventNotice_.expiresAt
        and NowMs() >= autoEventNotice_.expiresAt then
        BeginAutoEventNoticeExit()
    end
    if tutorialHelpHintUntil_ and NowMs() >= tutorialHelpHintUntil_ then
        tutorialHelpHintUntil_ = nil
        Render()
        return
    end
    if pendingNewGame_ then
        if not mainAssetsReady_ then
            pendingNewGame_.stage = "wait_assets"
            TickEntryLoading(updateAt)
            return
        end
        if pendingNewGame_.stage == "wait_assets" then
            pendingNewGame_.stage = "build_game"
        end
        if pendingNewGame_.stage == "build_game" then
            local request = pendingNewGame_
            pendingNewGame_ = nil
            local startedAt = NowMs()
            if not SaveSystem.SetActiveSlot(request.saveSlot) then
                ShowRecoveryPage("目标存档槽位无效，请返回标题后重试。", "invalid new-game slot")
                return
            end
            state_ = GameState.CreateNew(
                request.initialWish,
                request.commitment,
                request.annualRange,
                request.registration
            )
            PrepareMonth()
            if not SaveSystem.Save(state_, request.saveSlot) then
                ShowRecoveryPage("新存档写入失败，请返回标题后重试。", "new-game save failed")
                return
            end
            newGameTargetSlot_ = nil
            print(string.format(
                "[App] new game committed to slot %02d",
                request.saveSlot
            ))
            print(string.format(
                "[Performance] new game data ready %.1fms",
                NowMs() - startedAt
            ))
            MarkEntryLoadingReady()
            if entryLoading_ and not entryLoading_.mainPrepared then
                PrepareEntryMainSafely()
            end
        end
    elseif entryLoading_ and mainAssetsReady_ then
        -- Continue/load-save paths already have their state. Resource readiness
        -- is the only remaining gate before the closing line can appear.
        MarkEntryLoadingReady()
        if not entryLoading_.mainPrepared then PrepareEntryMainSafely() end
    end
    if TickEntryLoading(updateAt) then return end
    if surgeryTransition_ then
        local elapsed = updateAt - surgeryTransition_.startedAt
        if surgeryTransition_.root and surgeryTransition_.root.UpdateTransition then
            surgeryTransition_.root:UpdateTransition(elapsed)
        end
        if elapsed >= SurgeryTransitionPage.DurationMs then
            surgeryTransition_ = nil
            Render()
        end
        return
    end
end

function App.Start()
    BackgroundMusic.Stop()
    stateTransactionActive_ = false
    stateSaveDeferred_ = false
    pendingSaveFailure_ = nil
    fatherMedicalAdActive_ = false
    carAccidentMedicalAdActive_ = false
    seriousInjuryMedicalAdActive_ = false
    userSettings_ = UserSettings.Load()
    ClickSound.Start(UserSettings.GetSoundEnabled(userSettings_))
    entryRequestConsumed_ = false
    surgeryTransition_ = nil
    lastUpdateAt_ = NowMs()
    showStartPage_ = true
    startPageSceneLine_ = StartPage.PickSceneLine()
    PreloadMainViewAssets()
    local initialSlot = SaveSystem.GetMostRecentSlot()
    SaveSystem.SetActiveSlot(initialSlot or SaveSystem.GetFirstEmptySlot() or 1)
    startPageSaveUpdatedAt_ = SaveSystem.GetLastModifiedTime()
    state_ = initialSlot and SaveSystem.Load(initialSlot) or nil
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
        OccupationalConditionSystem.EnsureAll(state_)
        StudentCareerSystem.Ensure(state_)
        BodyAgentService.Ensure(state_)
        SyncNpcPartnerLifeBackground()
        LifeStatusMajorEventService.Ensure(state_)
        FatherIllnessService.Ensure(state_)
        CarAccidentService.Ensure(state_)
        if needsUnifiedStateMigration then
            MonthEngine.ReconcileCurrentLedger(state_)
        end
        if state_.phase == "GAME_OVER"
            and state_.currentYearReport
            and (state_.currentYearReport.reportVersion ~= 2
                or not state_.currentYearReport.verdictTitle
                or not state_.currentYearReport.playerName) then
            state_.currentYearReport = GameOverResult.Build(
                state_, state_.currentLedger,
                state_.currentYearReport.endReason
                    or (state_.currentLedger and state_.currentLedger.gameOverReason)
                    or "health_zero_continue_training"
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
    if state_ and state_.initialized and not state_.currentLedger
        and not StudentCareerSystem.PendingType(state_)
        and not FatherIllnessService.PendingType(state_)
        and not CarAccidentService.PendingType(state_) then
        PrepareMonth()
    end
    if state_ and state_.initialized and FatherIllnessService.PendingType(state_) then
        FatherIllnessService.ApplyPendingPhase(state_)
    end
    if state_ and state_.initialized and not FatherIllnessService.PendingType(state_)
        and CarAccidentService.PendingType(state_) then
        CarAccidentService.ApplyPendingPhase(state_)
    end
    if state_ and state_.initialized and StudentCareerSystem.PendingType(state_)
        and state_.phase ~= "MONTH_RESULT"
        and state_.phase ~= "YEAR_REPORT"
        and state_.phase ~= "STUDENT_TRANSITION"
        and state_.phase ~= "STUDENT_OCCUPATION_SELECT"
        and state_.phase ~= "OCCUPATIONAL_DISEASE_EVENT"
        and state_.phase ~= "STUDENT_CAREER_RESULT"
        and state_.phase ~= "NPC_BREAKUP_EVENT" then
        StudentCareerSystem.ApplyPendingPhase(state_)
    end
    if state_ and state_.initialized then
        EnsureSceneObservationProgress()
        GymPartTimeIntroService.InjectIntoLoadedMonth(state_)
        if state_.currentLedger then
            -- Materialize and persist the monthly shop snapshot before the first
            -- page render, including saves created before shop snapshots existed.
            EconomySystem.EnsureMonth(state_, state_.currentLedger)
        end
        HealthLocationEngine.EnsureMonth(state_)
        SyncSceneObservationState()
        Save()
    end
    if not mainAssetsReady_ then
        pendingInitialRender_ = true
        UI.SetRoot(BuildEnteringView(), true)
    else
        Render()
    end
end

function App.Stop()
    BackgroundMusic.Stop()
    ClickSound.Stop()
    if stateTransactionActive_ then
        print("[StateTransaction] app stopped during mutation; skipped partial save")
    else
        Save()
    end
    state_ = nil
    pendingNewGame_ = nil
    pendingNewGameSetupSlot_ = nil
    newGameTargetSlot_ = nil
    entryLoading_ = nil
    surgeryTransition_ = nil
    fadeMainOnNextRender_ = false
    debugSnapshot_ = nil
    mainViewProbeStartedAt_ = nil
    pendingInitialRender_ = false
    pendingTutorialAction_ = nil
    lastUpdateAt_ = nil
    autoEventNotice_ = nil
    autoEventNoticeWidget_ = nil
    showStartPage_ = true
    startPageSceneLine_ = nil
    startPageSaveUpdatedAt_ = nil
    startPageOpenLoadSave_ = false
    entryRequestConsumed_ = false
    tutorialHelpHintUntil_ = nil
    stateTransactionActive_ = false
    stateSaveDeferred_ = false
    pendingSaveFailure_ = nil
    gymPartTimeTickListener_ = nil
    gymPartTimeLastUiTickAt_ = 0
end

return App
