local UI = require("urhox-libs/UI")
local SaveSystem = require("core.SaveSystem")
local GameState = require("core.GameState")
local MonthEngine = require("simulation.MonthEngine")
local AppView = require("ui.AppView")

local App = {}

-- 本地调试期间跳过“新建本人档案”和“本年度安排”。
-- 恢复正式开局流程时改为 false 即可，无需删除原有页面与回调。
local DEBUG_SKIP_PROFILE_AND_ANNUAL_PLAN = true
local DEBUG_INITIAL_WISH = "JUST_TRY"
local DEBUG_ANNUAL_COMMITMENT = "KEEP_REGULAR"
local DEBUG_ANNUAL_RANGE = { 2, 2 }

---@type table|nil
local state_ = nil

local function Save()
    if state_ then
        SaveSystem.Save(state_)
    end
end

local function Render()
    local callbacks = {
        onCreateGame = function(initialWish, commitment, annualRange)
            state_ = GameState.CreateNew(initialWish, commitment, annualRange)
            MonthEngine.PrepareMonth(state_)
            Save()
            Render()
        end,
        onNavigate = function(pageId)
            state_.currentPage = pageId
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
            MonthEngine.PrepareMonth(state_)
            Save()
            Render()
        end,
        onResolveMonth = function(choiceId)
            if MonthEngine.ResolveMonth(state_, choiceId) then
                Save()
                Render()
            end
        end,
        onViewBodyAdvice = function()
            if MonthEngine.MarkBodyAdviceViewed(state_) then
                Save()
            end
        end,
        onBeginNextYearPlan = function()
            if DEBUG_SKIP_PROFILE_AND_ANNUAL_PLAN then
                GameState.AdvanceMonth(state_)
                GameState.RegisterAnnualPlan(state_, DEBUG_ANNUAL_COMMITMENT, DEBUG_ANNUAL_RANGE)
                state_.currentYearReport = nil
                MonthEngine.PrepareMonth(state_)
                Save()
                Render()
            else
                -- 正式流程入口暂时由本地调试开关跳过。
                state_.phase = "ANNUAL_PLAN"
                Save()
                Render()
            end
        end,
        onRegisterAnnualPlan = function(commitment, annualRange)
            GameState.AdvanceMonth(state_)
            GameState.RegisterAnnualPlan(state_, commitment, annualRange)
            state_.currentYearReport = nil
            MonthEngine.PrepareMonth(state_)
            Save()
            Render()
        end,
        onNextMonth = function()
            if state_.time.month == 12 and state_.currentYearReport then
                state_.phase = "YEAR_REPORT"
            else
                GameState.AdvanceMonth(state_)
                MonthEngine.PrepareMonth(state_)
            end
            Save()
            Render()
        end,
    }

    UI.SetRoot(AppView.Build(state_, callbacks), true)
end

function App.Start()
    state_ = SaveSystem.Load()
    if DEBUG_SKIP_PROFILE_AND_ANNUAL_PLAN and (not state_ or not state_.initialized) then
        -- 正式的 BuildSetup / onCreateGame 入口仍保留，仅在调试模式下不展示。
        state_ = GameState.CreateNew(
            DEBUG_INITIAL_WISH,
            DEBUG_ANNUAL_COMMITMENT,
            DEBUG_ANNUAL_RANGE
        )
        MonthEngine.PrepareMonth(state_)
        Save()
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
        MonthEngine.PrepareMonth(state_)
    end
    Render()
end

function App.Stop()
    Save()
    state_ = nil
end

return App
