local BodyAgentService = {}

local UNIQUE_THOUGHT_READER = "jing_tai"

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

function BodyAgentService.Ensure(state)
    state.bodyAgentSystem = state.bodyAgentSystem or {}
    local system = state.bodyAgentSystem

    -- The guided tour was removed from the game. New and legacy saves therefore
    -- treat the body-agent introduction as completed without restoring tutorial UI.
    system.guideCompleted = true
    system.thoughtReaders = system.thoughtReaders or {}
    if state.npcCompletedEvents
        and state.npcCompletedEvents.jing_tai_body_agent_meeting then
        system.thoughtReaders[UNIQUE_THOUGHT_READER] = true
    end
    return system
end

function BodyAgentService.HasCompletedGuide(state)
    return BodyAgentService.Ensure(state).guideCompleted == true
end

function BodyAgentService.UnlockThoughtReader(state, npcId)
    if npcId ~= UNIQUE_THOUGHT_READER then return false end
    BodyAgentService.Ensure(state).thoughtReaders[npcId] = true
    return true
end

function BodyAgentService.CanReadThoughts(state, npcId)
    if npcId ~= UNIQUE_THOUGHT_READER then return false end
    return BodyAgentService.Ensure(state).thoughtReaders[npcId] == true
end

function BodyAgentService.SetMonthlyExpression(state, expression)
    if not expression then return false end
    local system = BodyAgentService.Ensure(state)
    system.monthlyExpression = expression
    system.expressionMonth = CurrentMonth(state)
    return true
end

function BodyAgentService.GetMonthlyExpression(state)
    local system = BodyAgentService.Ensure(state)
    if system.expressionMonth ~= CurrentMonth(state) then
        system.monthlyExpression = nil
        system.expressionMonth = nil
        return nil
    end
    return system.monthlyExpression
end

return BodyAgentService
