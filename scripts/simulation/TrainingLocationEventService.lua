local NpcEventService = require("simulation.NpcEventService")
local TrainingLocationService = require("simulation.TrainingLocationService")

local TrainingLocationEventService = {}

function TrainingLocationEventService.GetTrainingLocationEvent(locationId, state)
    if not TrainingLocationService.IsUnlocked(state, locationId) then return nil end

    local intro = NpcEventService.SelectLocationVisitIntro(state, locationId)
    if intro then
        if TrainingLocationService.HandledVisitCount(state, locationId) > 0 then
            local compatible = {}
            for key, value in pairs(intro) do compatible[key] = value end
            compatible.body = (intro.body or ""):gsub("你第一次来到", "你再次来到", 1)
            compatible.body = compatible.body:gsub("你第一次来", "你再次来到", 1)
            compatible.body = compatible.body:gsub("你第一次参加", "你再次来到这里参加", 1)
            return compatible
        end
        return intro
    end

    local focusedEvent = NpcEventService.SelectReservedInterestLocationEvent(state, locationId)
    if focusedEvent then return focusedEvent end

    local featuredEvent = NpcEventService.SelectLocationVisitFeatured(state, locationId)
    if featuredEvent then return featuredEvent end

    local event = NpcEventService.SelectLocationVisitPersonal(state, locationId)
    if event then return event end

    event = NpcEventService.SelectLocationVisitDeep(state, locationId)
    if event then return event end

    event = NpcEventService.SelectLocationVisitCross(state, locationId)
    if event then return event end

    event = NpcEventService.SelectLocationVisitRelationship(state, locationId)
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
