local Data = require("data.CareerLevelData")

local CareerLevelSystem = {}

local FORMAL_CAREERS = {
    student = true, office_worker = true, public_institution = true,
    platform_worker = true, family_caregiver = true, freelancer = true,
}

local function Category(state)
    return state.identity and state.identity.category or state.occupation or "student"
end

function CareerLevelSystem.LevelFor(workCount)
    local level = 1
    workCount = math.max(0, math.floor(workCount or 0))
    for _, config in ipairs(Data.Levels) do
        if workCount >= config.requiredWorkCount then level = config.level end
    end
    return level
end

function CareerLevelSystem.Ensure(state)
    local category = Category(state)
    if state.careerLevelCategory and state.careerLevelCategory ~= category then
        state.careerWorkCount = 0
        state.careerProgressKeys = {}
    end
    state.careerLevelCategory = category
    state.careerWorkCount = math.max(0, math.floor(state.careerWorkCount or 0))
    state.careerLevel = CareerLevelSystem.LevelFor(state.careerWorkCount)
    state.careerProgressKeys = state.careerProgressKeys or {}
    return state.careerLevel, state.careerWorkCount
end

function CareerLevelSystem.IsFormalCareer(state)
    return state and FORMAL_CAREERS[Category(state)] == true
        and state.employmentStatus ~= "unemployed"
        and state.incomeMode ~= "unemployed"
end

function CareerLevelSystem.ConfigForLevel(level)
    return Data.Levels[math.max(1, math.min(#Data.Levels, level or 1))]
end

function CareerLevelSystem.IncomeFor(state, baseIncome)
    local level = CareerLevelSystem.Ensure(state)
    local multiplier = CareerLevelSystem.ConfigForLevel(level).incomeMultiplier
    return math.floor((baseIncome or Data.BaseWorkIncome) * multiplier + 0.5)
end

function CareerLevelSystem.Progress(state)
    local level, count = CareerLevelSystem.Ensure(state)
    local nextConfig = Data.Levels[level + 1]
    return {
        level = level, workCount = count,
        nextRequiredCount = nextConfig and nextConfig.requiredWorkCount or nil,
        isMaxLevel = nextConfig == nil,
        text = nextConfig and string.format("职业 Lv.%d · 职业进度 %d / %d", level, count,
            nextConfig.requiredWorkCount) or string.format("职业 Lv.%d · 职业进度 MAX", level),
    }
end

function CareerLevelSystem.Reset(state)
    state.careerLevelCategory = Category(state)
    state.careerWorkCount = 0
    state.careerLevel = 1
    state.careerProgressKeys = {}
end

function CareerLevelSystem.ResolveFormalWork(state, ledger, settlementKey, baseIncome)
    if not CareerLevelSystem.IsFormalCareer(state) then return nil end
    CareerLevelSystem.Ensure(state)
    settlementKey = tostring(settlementKey or "formal_work")
    if state.careerProgressKeys[settlementKey] then return nil end
    state.careerProgressKeys[settlementKey] = true

    local oldLevel = state.careerLevel
    local oldCount = state.careerWorkCount
    local income = CareerLevelSystem.IncomeFor(state, baseIncome)
    state.careerWorkCount = oldCount + 1
    state.careerLevel = CareerLevelSystem.LevelFor(state.careerWorkCount)
    return {
        income = income, oldLevel = oldLevel, newLevel = state.careerLevel,
        oldCount = oldCount, newCount = state.careerWorkCount,
        leveledUp = state.careerLevel > oldLevel,
        oldMultiplier = CareerLevelSystem.ConfigForLevel(oldLevel).incomeMultiplier,
        newMultiplier = CareerLevelSystem.ConfigForLevel(state.careerLevel).incomeMultiplier,
    }
end

return CareerLevelSystem
