local EconomyData = require("data.EconomyData")
local NpcData = require("data.NpcData")
local EffectExecutor = require("core.EffectExecutor")
local UnifiedState = require("core.UnifiedState")
local ActiveBuffSystem = require("simulation.ActiveBuffSystem")
local CareerMajorEventService = require("simulation.CareerMajorEventService")
local CareerLevelSystem = require("simulation.CareerLevelSystem")
local NpcEventService = require("simulation.NpcEventService")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local TrainingLocationService = require("simulation.TrainingLocationService")

local EconomySystem = {}

local ITEM_ID_ALIASES = {
    lifting_belt = "training_belt",
    knee_sleeves = "basic_knee_sleeves",
    ergonomic_neck_pillow = "ergonomic_pillow",
    water = "mineral_water",
    electrolyte = "electrolyte_drink",
}

local function CanonicalItemId(itemId)
    return ITEM_ID_ALIASES[itemId] or itemId
end

local function CopyArray(items)
    local result = {}
    for _, item in ipairs(items or {}) do table.insert(result, item) end
    return result
end

local function CopyItem(item)
    local result = {}
    for key, value in pairs(item or {}) do result[key] = value end
    return result
end

local function ToSet(items)
    local result = {}
    for _, item in ipairs(items or {}) do result[item] = true end
    return result
end

local function Contains(items, value)
    for _, item in ipairs(items or {}) do
        if item == value then return true end
    end
    return false
end

local function Record(state, ledger, sourceId, delta)
    local economy = state.economy
    economy.balance = math.max(0, economy.balance + delta)
    if delta >= 0 then economy.totalEarned = economy.totalEarned + delta
    else economy.totalSpent = economy.totalSpent - delta end
    if ledger then
        ledger.moneyChanges = ledger.moneyChanges or {}
        table.insert(ledger.moneyChanges, {
            sourceId = sourceId,
            delta = delta,
            balance = economy.balance,
        })
    end
    return economy.balance
end

function EconomySystem.Ensure(state)
    state.economy = state.economy or {}
    local economy = state.economy
    economy.balance = math.max(0, economy.balance or EconomyData.InitialBalance)
    economy.totalEarned = math.max(0, economy.totalEarned or 0)
    economy.totalSpent = math.max(0, economy.totalSpent or 0)
    economy.ownedItems = economy.ownedItems or {}
    economy.itemCharges = economy.itemCharges or {}
    economy.purchaseHistory = economy.purchaseHistory or {}
    economy.incomeSettlements = economy.incomeSettlements or {}
    economy.housingSettlements = economy.housingSettlements or {}
    economy.housingSettlementDetails = economy.housingSettlementDetails or {}
    economy.familyObligationSettlements = economy.familyObligationSettlements or {}
    economy.petCostSettlements = economy.petCostSettlements or {}
    economy.partnerMortgageMonthsPaid = math.max(0,
        math.min(EconomyData.Housing.partnerMortgageTotalMonths,
            economy.partnerMortgageMonthsPaid or 0))

    -- Renamed catalogue ids retain every old-save ownership effect.
    if economy.ownedItems.lifting_belt then economy.ownedItems.training_belt = true end
    if economy.ownedItems.knee_sleeves then economy.ownedItems.basic_knee_sleeves = true end
    if economy.ownedItems.ergonomic_neck_pillow then
        economy.ownedItems.ergonomic_pillow = true
    end

    state.enhancementSystem = state.enhancementSystem or {}
    local enhancement = state.enhancementSystem
    enhancement.mysteryDrugUses = enhancement.mysteryDrugUses or 0
    enhancement.hiddenVendingUnlocked = enhancement.hiddenVendingUnlocked == true
    enhancement.bodyStartsAccounting = enhancement.bodyStartsAccounting == true
    if enhancement.buffUntilMonth and not enhancement.activeBuffMigrated then
        local currentMonth = state.time and (state.time.absoluteMonth or state.time.month) or 1
        local remainingMonths = enhancement.buffUntilMonth - currentMonth + 1
        if remainingMonths > 0 and not ActiveBuffSystem.GetById(state, "drug_aru_high_purity") then
            table.insert(ActiveBuffSystem.Ensure(state), {
                id = "drug_aru_high_purity", name = "高纯度神秘药物",
                category = "drug", source = "aru vending machine",
                remainingMonths = remainingMonths,
                trainingGrowthModifier = 1.8,
                trainingEnergyCostMultiplier = 0.55,
                preventDietFatGain = true,
            })
        end
        enhancement.activeBuffMigrated = true
    end
    return economy
end

local function Enhancement(state)
    EconomySystem.Ensure(state)
    return state.enhancementSystem
end

function EconomySystem.UnlockAruoVending(state)
    local enhancement = Enhancement(state)
    enhancement.hiddenVendingUnlocked = true
    enhancement.unlockedMonth = enhancement.unlockedMonth
        or (state.time and (state.time.absoluteMonth or state.time.month) or 1)
    return enhancement
end

function EconomySystem.Balance(state)
    return EconomySystem.Ensure(state).balance
end

function EconomySystem.Owns(state, itemId)
    local owned = EconomySystem.Ensure(state).ownedItems
    local canonicalId = CanonicalItemId(itemId)
    if owned[canonicalId] == true or owned[itemId] == true then return true end
    for legacyId, currentId in pairs(ITEM_ID_ALIASES) do
        if currentId == canonicalId and owned[legacyId] == true then return true end
    end
    return false
end

function EconomySystem.ItemChargeCount(state, itemId)
    return math.max(0, EconomySystem.Ensure(state).itemCharges[itemId] or 0)
end

function EconomySystem.ConsumeItemCharge(state, itemId, amount)
    amount = math.max(1, math.floor(amount or 1))
    local economy = EconomySystem.Ensure(state)
    local current = EconomySystem.ItemChargeCount(state, itemId)
    if current < amount then return false end
    economy.itemCharges[itemId] = current - amount
    return true
end

function EconomySystem.CanAfford(state, amount)
    return EconomySystem.Balance(state) >= (amount or 0)
end

function EconomySystem.Earn(state, ledger, amount, sourceId)
    EconomySystem.Ensure(state)
    return Record(state, ledger, sourceId or "income", math.max(0, amount or 0))
end

function EconomySystem.Spend(state, ledger, amount, sourceId)
    amount = math.max(0, amount or 0)
    if not EconomySystem.CanAfford(state, amount) then return false end
    if amount == 0 then return true end
    Record(state, ledger, sourceId or "expense", -amount)
    -- Monthly living costs are recorded directly during settlement and never
    -- enter this path. Debt auto-repayment is the one passive Spend call; all
    -- other calls originate from a player-confirmed choice, location or item.
    if sourceId ~= "debt_repayment" then
        state.uiState = state.uiState or {}
        state.uiState.tutorialFlags = state.uiState.tutorialFlags or {}
        if state.uiState.tutorialFlags.firstActiveSpendMoneyGuideShown ~= true then
            state.uiState.pendingActiveSpendMoneyGuide = true
        end
    end
    return true
end

function EconomySystem.ConsumeActiveSpendMoneyGuideTrigger(state)
    local uiState = state and state.uiState or nil
    if not uiState or uiState.pendingActiveSpendMoneyGuide ~= true then return false end
    uiState.pendingActiveSpendMoneyGuide = nil
    return true
end

local function CaregiverFreelancerIncome(state)
    local dual = state.dualCareer or {}
    local household = dual.householdAllowance or 60
    local freelance = CareerLevelSystem.IncomeFor(state, dual.freelanceBaseIncome or 20)
    freelance = math.max(0, math.floor(
        freelance * CareerMajorEventService.IncomeMultiplier(state) + 0.5
    ))
    return household + freelance
end

function EconomySystem.MonthlyIncomeFor(state)
    local amount
    if state.employmentStatus == "unemployed" or state.incomeMode == "unemployed" then
        amount = 0
    elseif state.incomeMode == "post_unemployment_fixed" then
        amount = state.fixedMonthlyIncome or 50
    elseif state.incomeMode == "career_major_fixed" then
        amount = math.max(0, state.fixedMonthlyIncome or 0)
    elseif state.incomeMode == "caregiver_freelancer" then
        return CaregiverFreelancerIncome(state)
    else
        local category = state.identity and state.identity.category or state.occupation or "student"
        if category == "student" then
            amount = EconomyData.MonthlyIncome.student or 20
        elseif state.incomeMode == "post_student_random" then
            amount = math.random(50, 150)
        else
            amount = EconomyData.MonthlyIncome[category] or 100
        end
    end
    return math.max(0, math.floor(amount * CareerMajorEventService.IncomeMultiplier(state) + 0.5))
end

-- UI-only estimate. Unlike MonthlyIncomeFor this never rolls randomness, so opening
-- the profile cannot change the simulation RNG or silently alter future income.
function EconomySystem.EstimatedMonthlyIncomeFor(state)
    local amount
    if state.employmentStatus == "unemployed" or state.incomeMode == "unemployed" then
        amount = 0
    elseif state.incomeMode == "post_unemployment_fixed" then
        amount = state.fixedMonthlyIncome or 50
    elseif state.incomeMode == "career_major_fixed" then
        amount = math.max(0, state.fixedMonthlyIncome or 0)
    elseif state.incomeMode == "caregiver_freelancer" then
        return CaregiverFreelancerIncome(state)
    elseif state.incomeMode == "post_student_random" then
        amount = state.lastMonthlyIncome and state.lastMonthlyIncome > 0
            and state.lastMonthlyIncome or 100
    else
        local category = state.identity and state.identity.category or state.occupation or "student"
        amount = EconomyData.MonthlyIncome[category] or 100
    end
    return math.max(0, math.floor(amount * CareerMajorEventService.IncomeMultiplier(state) + 0.5))
end

function EconomySystem.MonthlyIncomeText(state, amount)
    local identity = state.identity or {}
    local category = identity.category or state.occupation or "student"
    local subtype = identity.subtype
    local prefix = "本月生活折现成功"
    if state.employmentStatus == "unemployed" or state.incomeMode == "unemployed" then
        return "本月没有工资到账，活钱 +0"
    elseif state.incomeMode == "post_unemployment_fixed" then
        return string.format("神秘零活款到账，活钱 +%d", amount or 0)
    elseif state.incomeMode == "caregiver_freelancer" then
        local dual = state.dualCareer or {}
        local household = dual.householdAllowance or 60
        return string.format("家用 +%d · 自由职业收入 +%d，活钱合计 +%d",
            household, math.max(0, (amount or 0) - household), amount or 0)
    elseif category == "office_worker" then
        prefix = "本月受气费到账"
    elseif category == "public_institution" and subtype == "medical_care" then
        prefix = "夜班折旧补偿到账"
    elseif category == "public_institution" then
        prefix = "耐心损耗折现成功"
    elseif category == "student" then
        prefix = "家庭生存拨款到账"
    elseif category == "freelancer" then
        prefix = "一笔拖了两个月的尾款到账"
    elseif category == "family_caregiver" then
        prefix = "从家庭公共账户里抠出一点"
    elseif category == "platform_worker" then
        prefix = "爬楼折旧补偿到账"
    end
    return string.format("%s，活钱 +%d", prefix, amount or 0)
end

function EconomySystem.CreditMonthlyIncome(state, ledger)
    local economy = EconomySystem.Ensure(state)
    if ledger.monthlyIncomeCredited then return 0 end
    local year = ledger.year or (state.time and state.time.year) or 1
    local month = ledger.month or (state.time and state.time.month) or 1
    local settlementKey = string.format("%d-%02d", year, month)
    local settledAmount = economy.incomeSettlements[settlementKey]
    if settledAmount ~= nil then
        ledger.monthlyIncomeCredited = true
        ledger.monthlyIncome = settledAmount
        ledger.monthlyIncomeSettlementKey = settlementKey
        state.lastMonthlyIncome = settledAmount
        return 0
    end
    local amount = math.floor(EconomySystem.MonthlyIncomeFor(state)
        * (ledger.monthlyIncomeMultiplier or 1) + 0.5)
    EconomySystem.Earn(state, ledger, amount, "monthly_income")
    economy.incomeSettlements[settlementKey] = amount
    ledger.monthlyIncomeCredited = true
    ledger.monthlyIncome = amount
    ledger.monthlyIncomeSettlementKey = settlementKey
    state.lastMonthlyIncome = amount
    return amount
end

function EconomySystem.MonthlyHousingCostFor(state)
    local background = state.lifeBackground or {}
    local residence = background.residence
    if residence == "alone" then return EconomyData.Housing.alone end
    if residence == "shared" then return EconomyData.Housing.shared end
    if residence == "with_partner" and background.relationship == "dating" then
        return EconomyData.Housing.partnerDatingRent
    end
    if residence == "with_partner" and background.relationship == "married"
        and EconomySystem.Ensure(state).partnerMortgageMonthsPaid
            < EconomyData.Housing.partnerMortgageTotalMonths then
        return EconomyData.Housing.partnerMarriedMortgage
    end
    return 0
end

function EconomySystem.MonthlyHousingText(state, amount)
    local background = state.lifeBackground or {}
    local residence = background.residence
    if residence == "alone" then
        return string.format("本月独居住房支出，活钱 -%d", amount or 0)
    elseif residence == "shared" then
        return string.format("本月合租住房支出，活钱 -%d", amount or 0)
    elseif residence == "with_partner" and background.relationship == "dating" then
        return string.format("本月与伴侣同住房租，活钱 -%d", amount or 0)
    elseif residence == "with_partner" and background.relationship == "married" then
        local paid = EconomySystem.Ensure(state).partnerMortgageMonthsPaid
        return string.format("本月与伴侣同住房贷，活钱 -%d（%d / %d 个月）",
            amount or 0, paid, EconomyData.Housing.partnerMortgageTotalMonths)
    end
    return "本月没有住房支出"
end

function EconomySystem.ChargeMonthlyHousing(state, ledger)
    local economy = EconomySystem.Ensure(state)
    if ledger.monthlyHousingCharged then return 0 end
    local year = ledger.year or (state.time and state.time.year) or 1
    local month = ledger.month or (state.time and state.time.month) or 1
    local settlementKey = string.format("%d-%02d", year, month)
    local settledAmount = economy.housingSettlements[settlementKey]
    if settledAmount ~= nil then
        local detail = economy.housingSettlementDetails[settlementKey] or {}
        ledger.monthlyHousingCharged = true
        ledger.monthlyHousingCost = settledAmount
        ledger.monthlyHousingExpectedCost = detail.expectedCost or settledAmount
        ledger.monthlyHousingKind = detail.kind
        ledger.partnerMortgageMonthsPaid = detail.partnerMortgageMonthsPaid
        ledger.monthlyHousingSettlementKey = settlementKey
        return 0
    end

    local background = state.lifeBackground or {}
    local expectedCost = EconomySystem.MonthlyHousingCostFor(state)
    local chargedAmount = math.min(expectedCost, economy.balance)
    local kind = nil
    if background.residence == "with_partner" and background.relationship == "married" then
        kind = "partner_mortgage"
    elseif background.residence == "with_partner" and background.relationship == "dating" then
        kind = "partner_rent"
    elseif background.residence == "alone" then
        kind = "alone_housing"
    elseif background.residence == "shared" then
        kind = "shared_housing"
    end
    if chargedAmount > 0 then
        Record(state, ledger, "monthly_housing", -chargedAmount)
    end
    if kind == "partner_mortgage" and expectedCost > 0
        and chargedAmount == expectedCost then
        economy.partnerMortgageMonthsPaid = math.min(
            EconomyData.Housing.partnerMortgageTotalMonths,
            economy.partnerMortgageMonthsPaid + 1
        )
    end
    economy.housingSettlements[settlementKey] = chargedAmount
    economy.housingSettlementDetails[settlementKey] = {
        expectedCost = expectedCost,
        kind = kind,
        partnerMortgageMonthsPaid = economy.partnerMortgageMonthsPaid,
    }
    ledger.monthlyHousingCharged = true
    ledger.monthlyHousingCost = chargedAmount
    ledger.monthlyHousingExpectedCost = expectedCost
    ledger.monthlyHousingKind = kind
    ledger.partnerMortgageMonthsPaid = economy.partnerMortgageMonthsPaid
    ledger.monthlyHousingSettlementKey = settlementKey
    return chargedAmount
end

function EconomySystem.ChargeMonthlyFamilyObligation(state, ledger)
    local economy = EconomySystem.Ensure(state)
    if ledger.monthlyFamilyObligationCharged then return 0 end
    local year = ledger.year or (state.time and state.time.year) or 1
    local month = ledger.month or (state.time and state.time.month) or 1
    local settlementKey = string.format("%d-%02d", year, month)
    local settled = economy.familyObligationSettlements[settlementKey]
    if settled then
        ledger.monthlyFamilyObligationCharged = true
        ledger.monthlyFamilyObligationKind = settled.kind
        ledger.monthlyFamilyObligationExpected = settled.expected
        ledger.monthlyFamilyObligationCost = settled.charged
        ledger.monthlyFamilyObligationSettlementKey = settlementKey
        return 0
    end
    local background = state.lifeBackground or {}
    local kind = background.care == "children" and "child"
        or background.care == "elder" and "elder"
        or background.divorceObligation
    if kind ~= "child" and kind ~= "elder" and kind ~= "alimony" then
        economy.familyObligationSettlements[settlementKey] = {
            kind = nil, expected = 0, charged = 0,
        }
        ledger.monthlyFamilyObligationCharged = true
        ledger.monthlyFamilyObligationSettlementKey = settlementKey
        return 0
    end
    local expected
    if kind == "child" then
        expected = math.random(
            EconomyData.LivingCosts.childMinimum,
            EconomyData.LivingCosts.childMaximum
        )
    elseif kind == "elder" then
        expected = math.random(
            EconomyData.LivingCosts.elderMinimum,
            EconomyData.LivingCosts.elderMaximum
        )
    else
        expected = EconomyData.LivingCosts.alimony
    end
    local charged = math.min(expected, EconomySystem.Balance(state))
    if charged > 0 then
        Record(state, ledger,
            kind == "child" and "monthly_child_cost"
                or kind == "elder" and "monthly_elder_care_cost"
                or "monthly_alimony",
            -charged)
    end
    ledger.monthlyFamilyObligationCharged = true
    ledger.monthlyFamilyObligationKind = kind
    ledger.monthlyFamilyObligationExpected = expected
    ledger.monthlyFamilyObligationCost = charged
    ledger.monthlyFamilyObligationSettlementKey = settlementKey
    economy.familyObligationSettlements[settlementKey] = {
        kind = kind, expected = expected, charged = charged,
    }
    return charged
end

function EconomySystem.ChargeMonthlyPetCost(state, ledger)
    local economy = EconomySystem.Ensure(state)
    if ledger.monthlyPetCostCharged then return 0 end
    local year = ledger.year or (state.time and state.time.year) or 1
    local month = ledger.month or (state.time and state.time.month) or 1
    local settlementKey = string.format("%d-%02d", year, month)
    local settled = economy.petCostSettlements[settlementKey]
    if settled ~= nil then
        ledger.monthlyPetCostCharged = true
        ledger.monthlyPetCost = settled
        ledger.monthlyPetCostSettlementKey = settlementKey
        return 0
    end
    local expected = state.lifeBackground and state.lifeBackground.pet == "has_pet"
        and EconomyData.LivingCosts.pet or 0
    local charged = math.min(expected, economy.balance)
    if charged > 0 then Record(state, ledger, "monthly_pet_cost", -charged) end
    economy.petCostSettlements[settlementKey] = charged
    ledger.monthlyPetCostCharged = true
    ledger.monthlyPetCost = charged
    ledger.monthlyPetCostExpected = expected
    ledger.monthlyPetCostSettlementKey = settlementKey
    return charged
end

local function CurrentMonthKey(state, ledger)
    local time = state.time or {}
    local absoluteMonth = time.absoluteMonth
        or (((ledger and ledger.year or time.year or 1) - 1) * 12
            + (ledger and ledger.month or time.month or 1))
    local year = ledger and ledger.year or time.year or math.floor((absoluteMonth - 1) / 12) + 1
    local month = ledger and ledger.month or time.month or ((absoluteMonth - 1) % 12) + 1
    return string.format("%d:%d-%02d", absoluteMonth, year, month)
end

local function EventCompleted(state, eventId)
    if not eventId then return true end
    if state.npcCompletedEvents and state.npcCompletedEvents[eventId] then return true end
    for _, npcState in pairs(state.npcStates or state.npcRelations or {}) do
        if npcState.completedEvents and npcState.completedEvents[eventId] then return true end
    end
    return false
end

local function RelationshipStageMet(state, npcId, requiredStage)
    if not requiredStage then return true end
    local npcState = state.npcStates and state.npcStates[npcId]
        or state.npcRelations and state.npcRelations[npcId]
    if not npcState or npcState.introCompleted ~= true then return false end
    if requiredStage == "KNOWN" then return true end
    local npc = NpcData.Get(npcId)
    local currentIndex, requiredIndex = nil, nil
    for index, stage in ipairs(npc and npc.relationshipStages or {}) do
        if stage.id == (npcState.stage or npcState.relationshipStage) then currentIndex = index end
        if stage.id == requiredStage then requiredIndex = index end
    end
    return currentIndex ~= nil and requiredIndex ~= nil and currentIndex >= requiredIndex
end

local function FlagMet(state, condition)
    if not condition.flag then return true end
    if state.flags and state.flags[condition.flag] == true then return true end
    if state.enhancementSystem and state.enhancementSystem[condition.flag] == true then return true end
    local npcState = condition.npcId and (state.npcStates and state.npcStates[condition.npcId]
        or state.npcRelations and state.npcRelations[condition.npcId]) or nil
    return npcState and npcState.revealedFlags
        and npcState.revealedFlags[condition.flag] == true or false
end

function EconomySystem.ItemUnlocked(state, item)
    local condition = item and item.unlockCondition
    if not condition then return true end
    if condition.npcId and not RelationshipStageMet(
        state, condition.npcId, condition.relationStage or "KNOWN"
    ) then return false end
    if condition.eventId and not EventCompleted(state, condition.eventId) then return false end
    if not FlagMet(state, condition) then return false end
    return true
end

local function IsEligibleForDraw(state, item, excludedIds)
    if excludedIds and excludedIds[item.id] then return false end
    if item.repeatable == false and EconomySystem.Owns(state, item.id) then return false end
    if item.poolType == "npc" and not EconomySystem.ItemUnlocked(state, item) then return false end
    if item.id == "high_purity_mystery_drug"
        and (Enhancement(state).mysteryDrugUses or 0) >= 2 then return false end
    return true
end

local function CandidateItems(state, shopType, poolType, category, excludedIds)
    local result = {}
    for _, item in ipairs(EconomyData.ShopItems) do
        if item.shopType == shopType and item.poolType == poolType
            and (not category or item.category == category)
            and IsEligibleForDraw(state, item, excludedIds) then
            table.insert(result, item)
        end
    end
    return result
end

local function WeightedDraw(items, count)
    local available = CopyArray(items)
    local result = {}
    for _ = 1, math.min(count or 1, #available) do
        local totalWeight = 0
        for _, item in ipairs(available) do totalWeight = totalWeight + math.max(1, item.weight or 10) end
        local roll = math.random(1, totalWeight)
        local selectedIndex = 1
        for index, item in ipairs(available) do
            roll = roll - math.max(1, item.weight or 10)
            if roll <= 0 then selectedIndex = index break end
        end
        local selected = table.remove(available, selectedIndex)
        table.insert(result, selected.id)
    end
    return result
end

local function DrawAvoidingPrevious(state, shopType, category, previousIds, count)
    local previous = ToSet(previousIds)
    local candidates = CandidateItems(state, shopType, "random", category, previous)
    local result = WeightedDraw(candidates, count)
    if #result >= (count or 1) then return result end

    -- Preserve the no-consecutive-repeat rule whenever enough fresh goods exist.
    -- If ownership has exhausted the fresh side of a small pool, backfill from
    -- last month's still-eligible goods instead of silently shrinking the shelf.
    local selected = ToSet(result)
    local fallback = {}
    for _, item in ipairs(CandidateItems(state, shopType, "random", category, nil)) do
        if not selected[item.id] then table.insert(fallback, item) end
    end
    for _, itemId in ipairs(WeightedDraw(fallback, (count or 1) - #result)) do
        table.insert(result, itemId)
    end
    return result
end

local function Shuffle(items)
    for index = #items, 2, -1 do
        local swapIndex = math.random(1, index)
        items[index], items[swapIndex] = items[swapIndex], items[index]
    end
    return items
end

local function InsertAtRandom(items, itemId)
    if not itemId then return items end
    table.insert(items, math.random(1, #items + 1), itemId)
    return items
end

local function PermanentSelfHelpIds(category)
    local result = {}
    for _, item in ipairs(EconomyData.StoreItems) do
        if item.poolType == "permanent" and item.category == category then
            table.insert(result, item.id)
        end
    end
    return result
end

function EconomySystem.RegenerateShopInventory(state, ledger)
    EconomySystem.Ensure(state)
    local previous = state.shopMonthlyState or {}
    local previousRandom = previous.selfHelpRandomItemIds or {}
    local previousNpcIds = {}
    if previous.selfHelpNpcItemId then previousNpcIds[previous.selfHelpNpcItemId] = true end
    if previous.vendingNpcItemId then previousNpcIds[previous.vendingNpcItemId] = true end

    local trainingRandom = DrawAvoidingPrevious(
        state, "self_help", "TRAINING", previousRandom.TRAINING, 3
    )
    local maintenanceRandom = DrawAvoidingPrevious(
        state, "self_help", "MAINTENANCE", previousRandom.MAINTENANCE, 3
    )
    local vendingPermanent = WeightedDraw(
        CandidateItems(state, "vending", "permanent", nil, nil), 3
    )
    local vendingRandom = DrawAvoidingPrevious(
        state, "vending", nil, previous.vendingRandomItemIds, 3
    )

    local selfHelpNpcItemId = nil
    local vendingNpcItemId = nil
    local npcShopRoll = math.random(1, 100)
    if npcShopRoll <= 25 then
        selfHelpNpcItemId = WeightedDraw(
            CandidateItems(state, "self_help", "npc", nil, previousNpcIds), 1
        )[1]
    elseif npcShopRoll <= 50 then
        vendingNpcItemId = WeightedDraw(
            CandidateItems(state, "vending", "npc", nil, previousNpcIds), 1
        )[1]
    end

    local selfHelpItemIds = {
        TRAINING = PermanentSelfHelpIds("TRAINING"),
        MAINTENANCE = PermanentSelfHelpIds("MAINTENANCE"),
    }
    for _, itemId in ipairs(trainingRandom) do table.insert(selfHelpItemIds.TRAINING, itemId) end
    for _, itemId in ipairs(maintenanceRandom) do
        table.insert(selfHelpItemIds.MAINTENANCE, itemId)
    end
    if selfHelpNpcItemId then
        local npcItem = EconomyData.StoreById[selfHelpNpcItemId]
        InsertAtRandom(selfHelpItemIds[npcItem.category], selfHelpNpcItemId)
    end

    local vendingItemIds = {}
    for _, itemId in ipairs(vendingPermanent) do table.insert(vendingItemIds, itemId) end
    for _, itemId in ipairs(vendingRandom) do table.insert(vendingItemIds, itemId) end
    Shuffle(vendingItemIds)
    InsertAtRandom(vendingItemIds, vendingNpcItemId)

    state.shopMonthlyState = {
        monthKey = CurrentMonthKey(state, ledger),
        selfHelpRandomItemIds = {
            TRAINING = trainingRandom,
            MAINTENANCE = maintenanceRandom,
        },
        selfHelpNpcItemId = selfHelpNpcItemId,
        selfHelpItemIds = selfHelpItemIds,
        vendingPermanentItemIds = vendingPermanent,
        vendingRandomItemIds = vendingRandom,
        vendingNpcItemId = vendingNpcItemId,
        vendingItemIds = vendingItemIds,
    }
    print("[EconomySystem] generated monthly shop snapshot: "
        .. state.shopMonthlyState.monthKey)
    return state.shopMonthlyState
end

function EconomySystem.EnsureShopMonthlyState(state, ledger)
    EconomySystem.Ensure(state)
    local snapshot = state.shopMonthlyState
    local monthKey = CurrentMonthKey(state, ledger)
    local hasCompleteSelfHelpSnapshot = snapshot
        and type(snapshot.selfHelpItemIds) == "table"
        and type(snapshot.selfHelpItemIds.TRAINING) == "table"
        and type(snapshot.selfHelpItemIds.MAINTENANCE) == "table"
        and type(snapshot.selfHelpRandomItemIds) == "table"
        and type(snapshot.selfHelpRandomItemIds.TRAINING) == "table"
        and type(snapshot.selfHelpRandomItemIds.MAINTENANCE) == "table"
    local hasCompleteVendingSnapshot = snapshot
        and type(snapshot.vendingItemIds) == "table"
        and type(snapshot.vendingPermanentItemIds) == "table"
        and type(snapshot.vendingRandomItemIds) == "table"
    if not snapshot or snapshot.monthKey ~= monthKey
        or not hasCompleteSelfHelpSnapshot or not hasCompleteVendingSnapshot then
        snapshot = EconomySystem.RegenerateShopInventory(state, ledger)
    end
    return snapshot
end

function EconomySystem.EnsureMonth(state, ledger)
    EconomySystem.Ensure(state)
    ledger.economy = ledger.economy or {}
    local month = ledger.economy
    month.vendingPurchased = month.vendingPurchased == true
    month.vendingItemId = month.vendingItemId
    month.flags = month.flags or {}
    month.massageGunUsed = month.massageGunUsed == true
    month.foamRollerUsed = month.foamRollerUsed == true
    month.storePurchases = month.storePurchases or {}
    month.storePurchaseCounts = month.storePurchaseCounts or {}
    for itemId, purchased in pairs(month.storePurchases) do
        if purchased == true and month.storePurchaseCounts[itemId] == nil then
            month.storePurchaseCounts[itemId] = 1
        end
    end
    ActiveBuffSystem.ApplyToLedger(state, ledger)
    local enhancement = Enhancement(state)
    local calendarMonth = ledger.month or (state.time and state.time.month) or 1
    if enhancement.bodyStartsAccounting and calendarMonth == 1
        and not ledger.bodyAccountingHealthCharged then
        UnifiedState.ApplyDelta(
            state, ledger, "enhancement:annual_body_accounting",
            "liveState.health", -3
        )
        ledger.bodyAccountingHealthCharged = true
    end

    local snapshot = EconomySystem.EnsureShopMonthlyState(state, ledger)
    -- Compatibility mirror for old UI/tests. New business logic reads the
    -- state-level snapshot as its sole source of truth.
    month.storeStock = {
        TRAINING = CopyArray(snapshot.selfHelpItemIds.TRAINING),
        MAINTENANCE = CopyArray(snapshot.selfHelpItemIds.MAINTENANCE),
    }
    month.vendingStock = CopyArray(snapshot.vendingItemIds)
    return month
end

function EconomySystem.ResolveItemForState(state, item)
    if not item then return nil end
    local resolved = CopyItem(item)
    if item.id == "npc_kunkun_tight_vest" and EventCompleted(state, "kunkun_progress") then
        resolved.name = "昆坤以前穿得下的背心"
        resolved.description = "衣服没有缩水。"
    elseif item.id == "npc_lusi_bitter_coffee"
        and TrainingLocationService.IsUnlocked(state, "tennis_court") then
        resolved.description = "今天还是没有必要开心，但可以去打球。"
    end
    return resolved
end

function EconomySystem.VendingItemsForState(state, ledger)
    local snapshot = EconomySystem.EnsureShopMonthlyState(state, ledger)
    local result = {}
    for _, itemId in ipairs(snapshot.vendingItemIds or {}) do
        local item = EconomyData.VendingById[itemId]
        if item then table.insert(result, EconomySystem.ResolveItemForState(state, item)) end
    end
    return result
end

function EconomySystem.VendingPrice(state, item)
    if not item then return 0 end
    local price = item.price
    if item.id == "protein_shake" and EconomySystem.Owns(state, "shaker") then price = price - 2 end
    local multiplier = EconomyData.ConsumerPriceMultiplier
    local journalRewards = state.gymPartTimeState and state.gymPartTimeState.journalRewards or {}
    if journalRewards.gym_old_hand == true then
        multiplier = multiplier * EconomyData.GymJournalPurchaseMultiplier
    end
    return math.max(1, math.floor(price * multiplier + 0.5))
end

function EconomySystem.StorePrice(state, item)
    if not item then return 0 end
    if (item.price or 0) <= 0 then return 0 end
    local multiplier = EconomyData.ConsumerPriceMultiplier
    local journalRewards = state.gymPartTimeState and state.gymPartTimeState.journalRewards or {}
    if journalRewards.gym_old_hand == true then
        multiplier = multiplier * EconomyData.GymJournalPurchaseMultiplier
    end
    return math.max(1, math.floor((item.price or 0) * multiplier + 0.5))
end

local function IsInMonthlyList(items, itemId)
    return Contains(items, CanonicalItemId(itemId))
end

local function ApplyMonthlyModifiers(ledger, item)
    for key, value in pairs(item.monthlyModifiers or {}) do
        if key:match("Multiplier$") then
            ledger[key] = (ledger[key] or 1) * value
        else
            ledger[key] = (ledger[key] or 0) + value
        end
    end
end

function EconomySystem.PurchaseVending(state, ledger, itemId)
    local month = EconomySystem.EnsureMonth(state, ledger)
    local canonicalId = CanonicalItemId(itemId)
    local item = EconomyData.VendingById[canonicalId]
    if not item then return { ok = false, message = "商品已经从机器里消失了。" } end
    local snapshot = EconomySystem.EnsureShopMonthlyState(state, ledger)
    if not IsInMonthlyList(snapshot.vendingItemIds, item.id) then
        return { ok = false, message = "这条货道本月没有这件东西。" }
    end
    if month.vendingPurchased then
        return { ok = false, message = "本月已经买过一件。机器拒绝继续参与营养规划。" }
    end
    if not EconomySystem.ItemUnlocked(state, item) then
        return { ok = false, message = "这条货道暂时没有响应。" }
    end
    local enhancement = Enhancement(state)
    for _, tag in ipairs(item.incompatibleTags or {}) do
        local activeBuff = ActiveBuffSystem.GetByCategory(state, tag)
        if activeBuff then
            return {
                ok = false,
                message = "太屌利了。你身体里已经有人上班了，别再塞一个。",
                activeBuff = activeBuff,
            }
        end
    end
    if item.id == "high_purity_mystery_drug" and enhancement.mysteryDrugUses >= 2 then
        return { ok = false, message = "这局已经用过两次。身体拒绝继续提供赊账额度。" }
    end
    local price = EconomySystem.VendingPrice(state, item)
    if not EconomySystem.Spend(state, ledger, price, "vending:" .. item.id) then
        return { ok = false, message = "活钱不够。你的意志力暂不支持扫码。" }
    end
    UnifiedState.ApplyEffects(state, ledger, "vending:" .. item.id, item.effects)
    ApplyMonthlyModifiers(ledger, item)
    month.vendingPurchased = true
    month.vendingItemId = item.id
    if item.monthlyFlag then month.flags[item.monthlyFlag] = true end

    if item.id == "high_purity_mystery_drug" then
        enhancement.mysteryDrugUses = enhancement.mysteryDrugUses + 1
        enhancement.lastUseMonth = state.time
            and (state.time.absoluteMonth or state.time.month) or 1
        ActiveBuffSystem.Add(state, ledger, {
            id = "drug_aru_high_purity", name = "高纯度神秘药物",
            category = "drug", source = "aru vending machine", remainingMonths = 3,
            trainingGrowthModifier = 1.8,
            trainingEnergyCostMultiplier = 0.55,
            preventDietFatGain = true,
        })
        if enhancement.mysteryDrugUses >= 2 then
            enhancement.bodyStartsAccounting = true
        end
    end
    local displayItem = EconomySystem.ResolveItemForState(state, item)
    return {
        ok = true,
        message = displayItem.name .. "已经当场解决。背包没有因此出现。",
        balance = EconomySystem.Balance(state),
        item = displayItem,
    }
end

local function HighestAnomaly(state, allowedParts)
    local selectedId, selected = nil, nil
    for id, anomaly in pairs(state.activeAnomalies or {}) do
        if (not allowedParts or allowedParts[id])
            and (not selected or (anomaly.level or 1) > (selected.level or 1)) then
            selectedId, selected = id, anomaly
        end
    end
    return selectedId, selected
end

function EconomySystem.StoreRequirementStatus(state, item)
    if not item or not item.requiresAnomaly then return true, nil end
    local _, anomaly = HighestAnomaly(state, item.requiredAnomalyParts)
    if anomaly then return true, nil end
    if item.requiredAnomalyParts then return false, "当前无下肢异常" end
    return false, "当前无身体异常"
end

local function StorePurchaseLimit(item)
    if item.repeatable == false then return 1 end
    return math.max(1, item.maxOwned or 1)
end

function EconomySystem.StorePurchaseStatus(state, ledger, item)
    local month = EconomySystem.EnsureMonth(state, ledger)
    local count = month.storePurchaseCounts[item.id] or 0
    local limit = StorePurchaseLimit(item)
    local owned = item.repeatable == false and EconomySystem.Owns(state, item.id)
    local charges = item.holdCharges and EconomySystem.ItemChargeCount(state, item.id) or 0
    local limitReached = owned or count >= limit or (item.holdCharges and charges >= limit)
    return {
        count = count,
        limit = limit,
        owned = owned,
        charges = charges,
        limitReached = limitReached,
    }
end

local function ResolveStoreSpecialEffect(state, ledger, item)
    if item.specialEffect == "shorten_highest_anomaly" then
        local anomalyId = HighestAnomaly(state)
        if anomalyId then
            UnifiedState.AdjustAnomaly(
                state, ledger, "store:" .. item.id, anomalyId, { monthsDelta = -1 }
            )
            return "最严重的身体异常少值班了一个月。"
        end
    elseif item.specialEffect == "massage_ball" then
        local lowerBodyParts = {
            knee = true, ankle = true, hip = true, leg = true, waist = true,
        }
        local anomalyId = HighestAnomaly(state, lowerBodyParts)
        if anomalyId and math.random(1, 100) <= 60 then
            UnifiedState.AdjustAnomaly(
                state, ledger, "store:" .. item.id, anomalyId, { monthsDelta = -1 }
            )
            return "滚到了正确位置。下肢异常持续时间 -1 月。"
        end
        return "你滚了很久。身体承认这个位置存在，但没有修改工期。"
    elseif item.specialEffect == "ice_pack_charge" then
        local economy = EconomySystem.Ensure(state)
        economy.itemCharges[item.id] = EconomySystem.ItemChargeCount(state, item.id) + 1
        return string.format("冰敷袋已备好。当前可用 %d 个。", economy.itemCharges[item.id])
    elseif item.specialEffect == "manual_free_massager" then
        if math.random(1, 100) <= 15 then
            UnifiedState.ApplyDelta(
                state, ledger, "store:" .. item.id, "liveState.health", -1
            )
            return "压力 -5，健康 -1。它按到了一个没有申请服务的地方。"
        end
        return "压力 -5。六个按钮里至少有一个完成了工作。"
    elseif item.specialEffect == "zhou_trial_coupon" then
        NpcRelationshipService.SetRevealedFlag(
            state, "zhou_kai_dan", "trial_coupon_claimed", true
        )
        NpcRelationshipService.QueuePendingEvent(
            state, "zhou_kai_dan", "zhou_trial_coupon_sales"
        )
        if ledger and not ledger.responseEvent and not ledger.settlement then
            ledger.responseEvent = NpcEventService.Get("zhou_trial_coupon_sales")
            return "体验券已经生效。周开单立刻接管了本月待处理事件。"
        end
        return "体验券已经生效。周开单把一次私教推销排进了下一个可用事件位。"
    end
    return nil
end

function EconomySystem.PurchaseStoreItem(state, ledger, itemId)
    local economy = EconomySystem.Ensure(state)
    local month = EconomySystem.EnsureMonth(state, ledger)
    local canonicalId = CanonicalItemId(itemId)
    local item = EconomyData.StoreById[canonicalId]
    if not item or item.poolType == "legacy" then
        return { ok = false, message = "本月商店没有这件东西。" }
    end
    local snapshot = EconomySystem.EnsureShopMonthlyState(state, ledger)
    if not IsInMonthlyList(snapshot.selfHelpItemIds[item.category], item.id) then
        return { ok = false, message = "这件东西本月没上架。钱还在，缘分不在。" }
    end
    if not EconomySystem.ItemUnlocked(state, item) then
        return { ok = false, message = "这件东西暂时没有出现在货架上。" }
    end
    local purchaseStatus = EconomySystem.StorePurchaseStatus(state, ledger, item)
    if purchaseStatus.owned then
        return { ok = false, message = "已经买过了。身体拒绝重复报销。" }
    end
    if purchaseStatus.limitReached then
        return { ok = false, message = "本月已经达到购买上限。商店拒绝把自救做成批发。" }
    end
    local requirementMet, requirementText = EconomySystem.StoreRequirementStatus(state, item)
    if not requirementMet then
        return {
            ok = false,
            message = requirementText == "当前无下肢异常"
                and "目前没有下肢异常。按摩球拒绝在无工单区域试运行。"
                or "身体目前无异常。先别给正常皮肤贴工伤证明。",
        }
    end
    local price = EconomySystem.StorePrice(state, item)
    if not EconomySystem.Spend(state, ledger, price, "store:" .. item.id) then
        return { ok = false, message = "活钱不够。沉没成本也需要启动资金。" }
    end

    if item.repeatable == false then economy.ownedItems[item.id] = true end
    month.storePurchaseCounts[item.id] = (month.storePurchaseCounts[item.id] or 0) + 1
    month.storePurchases[item.id] = true
    table.insert(economy.purchaseHistory, {
        itemId = item.id,
        absoluteMonth = state.time and state.time.absoluteMonth or 1,
        price = price,
    })

    UnifiedState.ApplyEffects(state, ledger, "store:" .. item.id, item.effects)
    ApplyMonthlyModifiers(ledger, item)
    local specialMessage = ResolveStoreSpecialEffect(state, ledger, item)
    local displayItem = EconomySystem.ResolveItemForState(state, item)
    return {
        ok = true,
        message = specialMessage or (item.repeatable == false
            and (displayItem.name .. "已加入长期身体自救计划。")
            or (displayItem.name .. "已经当场使用。")),
        balance = economy.balance,
        item = displayItem,
    }
end

function EconomySystem.PurchasedThisMonth(state, ledger, itemId)
    local item = EconomyData.StoreById[CanonicalItemId(itemId)]
    if not item then return false end
    return EconomySystem.StorePurchaseStatus(state, ledger, item).limitReached
end

function EconomySystem.UseMassageGun(state, ledger)
    local month = EconomySystem.EnsureMonth(state, ledger)
    if not EconomySystem.Owns(state, "ancestral_massage_gun") then
        return { ok = false, message = "你还没有这把祖传设备。" }
    end
    if month.massageGunUsed then
        return { ok = false, message = "本月已经按过了。继续按可能会发现新的部位。" }
    end
    local missed = math.random(1, 100) <= 15
    local effects = {
        { type = "STATE_DELTA", target = "liveState.stress", delta = -5 },
    }
    if missed then
        table.insert(effects, {
            type = "STATE_DELTA", target = "liveState.health", delta = -1,
        })
    end
    EffectExecutor.ApplyAll(effects, state, ledger, "equipment:massage_gun")
    month.massageGunUsed = true
    return {
        ok = true,
        message = missed and "压力 -5，健康 -1。它确实按到了一个地方，只是不是你想的地方。"
            or "压力 -5。今天居然按对了地方，祖传技术短暂通过验收。",
    }
end

function EconomySystem.UseFoamRoller(state, ledger)
    local month = EconomySystem.EnsureMonth(state, ledger)
    if not EconomySystem.Owns(state, "foam_roller") then
        return { ok = false, message = "你还没有泡沫轴。" }
    end
    if month.foamRollerUsed then
        return { ok = false, message = "本月已经滚过了。痛苦不支持重复报销。" }
    end
    UnifiedState.ApplyDelta(
        state, ledger, "equipment:foam_roller", "liveState.stress", -3
    )
    month.foamRollerUsed = true
    return { ok = true, message = "压力 -3。痛苦被成功重新命名为放松。" }
end

function EconomySystem.MonthStock(state, ledger, category)
    local snapshot = EconomySystem.EnsureShopMonthlyState(state, ledger)
    local result = {}
    for _, itemId in ipairs(snapshot.selfHelpItemIds[category] or {}) do
        local item = EconomyData.StoreById[itemId]
        if item then table.insert(result, EconomySystem.ResolveItemForState(state, item)) end
    end
    return result
end

-- Kept as a compatibility hook for the health-location engine. The new foam
-- roller effect is an explicit monthly action, so opening a recovery location
-- no longer consumes or silently amplifies it.
function EconomySystem.ScaleRecoveryEffects(state, ledger, effects, locationId)
    return effects
end

return EconomySystem
