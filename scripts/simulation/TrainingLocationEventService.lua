local NpcEventService = require("simulation.NpcEventService")
local TrainingLocationService = require("simulation.TrainingLocationService")

local TrainingLocationEventService = {}

function TrainingLocationEventService.GetTrainingLocationEvent(locationId, state)
    if not TrainingLocationService.IsUnlocked(state, locationId) then return nil end

    local event = NpcEventService.SelectLocationVisitIntro(state, locationId)
    if event then return event end

    event = NpcEventService.SelectLocationVisitMainStory(state, locationId)
    if event then return event end

    event = NpcEventService.SelectLocationVisitCross(state, locationId)
    if event then return event end

    event = NpcEventService.SelectLocationVisitOneTime(state, locationId)
    if event then return event end

    event = NpcEventService.SelectFormerLoverEvent(
        state, locationId, { locationVisit = true }
    )
    if event then return event end

    event = NpcEventService.SelectLocationVisitRepeat(state, locationId)
    if event then return event end

    event = TrainingLocationService.GetNormalEvent(state, locationId)
    if event then
        event.trigger = "LOCATION_VISIT"
        event.locationId = locationId
        event.eventType = "NORMAL"
    end
    return event
end

TrainingLocationEventService.getTrainingLocationEvent =
    TrainingLocationEventService.GetTrainingLocationEvent

return TrainingLocationEventService
