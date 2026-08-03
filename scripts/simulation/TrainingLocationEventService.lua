local NpcEventService = require("simulation.NpcEventService")
local TrainingLocationService = require("simulation.TrainingLocationService")

local TrainingLocationEventService = {}

function TrainingLocationEventService.GetTrainingLocationEvent(locationId, state)
    if not TrainingLocationService.IsUnlocked(state, locationId) then return nil end

    local intro = NpcEventService.SelectLocationVisitIntro(state, locationId)
    local mainStory = NpcEventService.SelectLocationVisitMainStory(state, locationId)
    if intro and intro.deferForLocationMainStory == true and mainStory
        and TrainingLocationService.HandledVisitCount(state, locationId) < 2 then
        return mainStory
    end
    if intro then return intro end
    if mainStory then return mainStory end

    local event = NpcEventService.SelectLocationVisitCross(state, locationId)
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
