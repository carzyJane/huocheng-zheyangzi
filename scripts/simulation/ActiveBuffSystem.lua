local ActiveBuffSystem = {}

local RETIRED_MULTIPLIERS = {
    drug_aru_high_purity = {
        trainingGrowthModifier = 1.8,
        trainingEnergyCostMultiplier = 0.55,
    },
    drug_kunkun_shared = {
        trainingStrengthGrowthMultiplier = 1.5,
        trainingMuscleGrowthMultiplier = 1.5,
        trainingFatLossMultiplier = 1.25,
        trainingEnergyCostMultiplier = 0.7,
    },
}

local function CopyTable(source)
    local result = {}
    for key, value in pairs(source or {}) do result[key] = value end
    return result
end

local function RemoveRetiredLedgerEffects(ledger)
    if not ledger or ledger.settlement or not ledger.appliedActiveBuffIds then return end
    for id, multipliers in pairs(RETIRED_MULTIPLIERS) do
        if ledger.appliedActiveBuffIds[id] then
            for field, factor in pairs(multipliers) do
                if type(ledger[field]) == "number" then ledger[field] = ledger[field] / factor end
            end
            ledger.preventDietFatGain = nil
            ledger.appliedActiveBuffIds[id] = nil
        end
    end
end

function ActiveBuffSystem.IsRetired(buffId)
    return RETIRED_MULTIPLIERS[buffId] ~= nil
end

function ActiveBuffSystem.Ensure(state)
    RemoveRetiredLedgerEffects(state.currentLedger)
    state.activeBuffs = state.activeBuffs or {}
    local normalized = {}
    for _, buff in ipairs(state.activeBuffs) do
        if type(buff) == "table" and buff.id and not ActiveBuffSystem.IsRetired(buff.id)
            and (buff.remainingMonths or 0) > 0 then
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
    RemoveRetiredLedgerEffects(ledger)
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
        return { ok = false, message = "阶段效果缺少编号，无法登记。" }
    end
    if ActiveBuffSystem.IsRetired(definition.id) then
        return { ok = false, message = "这项旧版效果已结束。" }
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
