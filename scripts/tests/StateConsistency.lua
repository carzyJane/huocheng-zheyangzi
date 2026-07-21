local UnifiedState = require("core.UnifiedState")

local StateConsistency = {}

local function NewState()
    return {
        liveState = { health = 72, energy = 41, stress = 63 },
        activeAnomalies = {},
        stateHistory = {},
        playerStats = {
            weight = 62.4,
            bodyFat = 24.7,
            muscleMass = 23.8,
            strength = 10,
            endurance = 30,
        },
    }
end

local function NewLedger()
    return { year = 1, month = 3, statChanges = {}, stateHistory = {} }
end

function StateConsistency.Run()
    local state = NewState()
    local ledger = NewLedger()
    local before = { health = 72, energy = 41, stress = 63 }
    UnifiedState.ApplyEffects(state, ledger, "free_evening", {
        { type = "STATE_DELTA", target = "liveState.health", delta = -2 },
        { type = "STATE_DELTA", target = "liveState.energy", delta = -16 },
        { type = "STATE_DELTA", target = "liveState.stress", delta = 5 },
        { type = "ABNORMAL_PART", partId = "waist", label = "腰部", level = 3, duration = 2 },
    })
    UnifiedState.ApplyGlobalRules(state, ledger, "free_evening", { "high_consumption" })
    UnifiedState.RecordStateSnapshot(state, ledger, "free_evening", "train_as_planned", before)

    assert(state.liveState.health == 68, "low energy high-consumption choice must add health cost")
    assert(state.liveState.energy == 23, "high pressure must add the configured energy cost")
    assert(state.liveState.stress == 68, "stress must update the global live state")
    assert(state.activeAnomalies.waist.level == 3, "waist anomaly must be structured")
    assert(#state.stateHistory == 1, "state process must be retained for monthly averages")
    assert(UnifiedState.HealthLabel(68) == "尚可")
    assert(UnifiedState.EnergyLabel(25) == "较低")
    assert(UnifiedState.StressLabel(68) == "偏高")

    local healthBefore = state.liveState.health
    UnifiedState.BeginMonth(state)
    assert(state.liveState.health == healthBefore, "ordinary monthly recovery must not repair health directly")
    assert(state.liveState.energy > 25, "energy may recover between months")
    print("[StateConsistency] all tests passed")
    return true
end

return StateConsistency
