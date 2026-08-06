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

return TutorialUnlockService
