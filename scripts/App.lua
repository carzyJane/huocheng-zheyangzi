local UI = require("urhox-libs/UI")
local SaveSystem = require("core.SaveSystem")
local GameState = require("core.GameState")
local MonthEngine = require("simulation.MonthEngine")
local AppView = require("ui.AppView")

local App = {}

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
            state_.phase = "ANNUAL_PLAN"
            Save()
            Render()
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
