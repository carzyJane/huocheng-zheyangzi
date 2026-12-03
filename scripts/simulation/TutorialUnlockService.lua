local TutorialUnlockService = {}

TutorialUnlockService.AruoDrugItemId = "high_purity_mystery_drug"

-- Returns the newly claimed tutorial target, or nil when there is nothing to show.
-- The claim is persisted in uiState so repeated renders and repeated unlock effects
-- cannot enqueue the same guide twice. Saves made before this guide existed are
-- intentionally eligible once when the unlocked state is detected.
function TutorialUnlockService.ClaimAruoDrugGuide(state)
    if not state or not state.initialized then return nil end
    local enhancement = state.enhancementSystem or {}
    if enhancement.hiddenVendingUnlocked ~= true then return nil end

    state.uiState = state.uiState or {}
    local flags = state.uiState.tutorialFlags or {}
    state.uiState.tutorialFlags = flags
    if flags.aruoDrugUnlockGuideShown == true then return nil end

    flags.aruoDrugUnlockGuideShown = true
    return TutorialUnlockService.AruoDrugItemId
end

-- Keeps every step on the page it is explaining. In particular, location-page
-- targets must be measured with the large special-location grid collapsed;
-- otherwise its changing height makes the spending-entry coach mark drift.
function TutorialUnlockService.PrepareAruoDrugGuideStep(state, guide)
    if not state or not guide or guide.kind ~= "ARUO_DRUG" then return false end

    local changed = false
    local step = math.max(1, math.min(tonumber(guide.step) or 1, 5))
    local function SetField(container, key, value)
        if container[key] == value then return end
        container[key] = value
        changed = true
    end

    if step <= 2 then
        SetField(state, "currentPage", "MONTH")
    elseif step <= 4 then
        SetField(state, "currentPage", "LOCATIONS")
        state.uiState = state.uiState or {}
        state.uiState.locationPage = state.uiState.locationPage or {}
        SetField(state.uiState.locationPage, "specialLocationsExpanded", false)
    else
        SetField(state, "currentPage", "PROFILE")
        SetField(state, "profileTabId", "RECORDS")
        SetField(state, "profileNpcId", nil)
    end
    if changed then
        print(string.format(
            "[Tutorial] training journal step %d prepared on %s",
            step, tostring(state.currentPage)
        ))
    end
    return changed
end

return TutorialUnlockService
