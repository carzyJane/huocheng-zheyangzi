local ActiveBuffSystem = {}

local function CopyTable(source)
    local result = {}
    for key, value in pairs(source or {}) do result[key] = value end
    return result
end

function ActiveBuffSystem.Ensure(state)
    state.activeBuffs = state.activeBuffs or {}
    local normalized = {}
    for _, buff in ipairs(state.activeBuffs) do
        if type(buff) == "table" and buff.id and (buff.remainingMonths or 0) > 0 then
            buff.category = buff.category or "other"
            buff.source = buff.source or "unknown"
            buff.name = buff.name or buff.id
            table.insert(normalized, buff)
        end
    end
    state.activeBuffs = normalized
    return state.activeBuffs
end

function ActiveBuffSystem.GetById(state, buffId)
    for _, buff in ipairs(ActiveBuffSystem.Ensure(state)) do
        if buff.id == buffId then return buff end
    end
    return nil
end

function ActiveBuffSystem.GetByCategory(state, category)
    for _, buff in ipairs(ActiveBuffSystem.Ensure(state)) do
        if buff.category == category and (buff.remainingMonths or 0) > 0 then return buff end
    end
    return nil
end

function ActiveBuffSystem.HasCategory(state, category)
    return ActiveBuffSystem.GetByCategory(state, category) ~= nil
end

function ActiveBuffSystem.ApplyToLedger(state, ledger)
    if not ledger then return end
    ledger.appliedActiveBuffIds = ledger.appliedActiveBuffIds or {}
    for _, buff in ipairs(ActiveBuffSystem.Ensure(state)) do
        if not ledger.appliedActiveBuffIds[buff.id] then
            ledger.trainingGrowthModifier = (ledger.trainingGrowthModifier or 1)
                * (buff.trainingGrowthModifier or 1)
            ledger.trainingEnergyCostMultiplier = (ledger.trainingEnergyCostMultiplier or 1)
                * (buff.trainingEnergyCostMultiplier or 1)
            ledger.trainingStrengthGrowthMultiplier =
                (ledger.trainingStrengthGrowthMultiplier or 1)
                * (buff.strengthGrowthMultiplier or 1)
            ledger.trainingMuscleGrowthMultiplier =
                (ledger.trainingMuscleGrowthMultiplier or 1)
                * (buff.muscleGrowthMultiplier or 1)
            ledger.trainingFatLossMultiplier = (ledger.trainingFatLossMultiplier or 1)
                * (buff.fatLossMultiplier or 1)
            if buff.preventDietFatGain then ledger.preventDietFatGain = true end
            ledger.appliedActiveBuffIds[buff.id] = true
        end
    end
end

function ActiveBuffSystem.Add(state, ledger, definition)
    if not definition or not definition.id then
        return { ok = false, message = "药物记录缺少编号。身体拒绝接收匿名作用。" }
    end
    local category = definition.category or "other"
    local active = ActiveBuffSystem.GetByCategory(state, category)
    if active then
        return {
            ok = false,
            activeBuff = active,
            message = "当前已有" .. active.name .. "，不能重复使用。",
        }
    end
    local buff = CopyTable(definition)
    buff.remainingMonths = math.max(1, math.floor(buff.remainingMonths or 1))
    table.insert(ActiveBuffSystem.Ensure(state), buff)
    ActiveBuffSystem.ApplyToLedger(state, ledger)
    return { ok = true, buff = buff }
end

function ActiveBuffSystem.AdvanceMonth(state, ledger)
    if ledger and ledger.activeBuffsAdvanced then return ActiveBuffSystem.Ensure(state) end
    local remaining = {}
    for _, buff in ipairs(ActiveBuffSystem.Ensure(state)) do
        buff.remainingMonths = (buff.remainingMonths or 1) - 1
        if buff.remainingMonths > 0 then table.insert(remaining, buff) end
    end
    state.activeBuffs = remaining
    if ledger then ledger.activeBuffsAdvanced = true end
    return remaining
end

function ActiveBuffSystem.BlockReasonForChoice(state, choice)
    local category = choice and choice.blockedByActiveBuffCategory
    if not category then return nil, nil end
    local active = ActiveBuffSystem.GetByCategory(state, category)
    if not active then return nil, nil end
    return choice.blockedText or ("当前已有" .. active.name .. "，不能重复使用"), active
end

return ActiveBuffSystem
