local EconomyData = require("data.EconomyData")
local EffectExecutor = require("core.EffectExecutor")
local UnifiedState = require("core.UnifiedState")
local ActiveBuffSystem = require("simulation.ActiveBuffSystem")
local CareerMajorEventService = require("simulation.CareerMajorEventService")

local EconomySystem = {}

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
    economy.purchaseHistory = economy.purchaseHistory or {}
    economy.incomeSettlements = economy.incomeSettlements or {}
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

function EconomySystem.VendingItemsForState(state)
    local enhancement = Enhancement(state)
    local hasActiveDrugBuff = ActiveBuffSystem.HasCategory(state, "drug")
    local result = {}
    for _, item in ipairs(EconomyData.VendingItems) do
        if not item.hidden or (enhancement.hiddenVendingUnlocked
            and (enhancement.mysteryDrugUses < 2 or hasActiveDrugBuff)) then
            table.insert(result, item)
        end
    end
    return result
end

function EconomySystem.Balance(state)
    return EconomySystem.Ensure(state).balance
end

function EconomySystem.Owns(state, itemId)
    return EconomySystem.Ensure(state).ownedItems[itemId] == true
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
    Record(state, ledger, sourceId or "expense", -amount)
    return true
end

function EconomySystem.MonthlyIncomeFor(state)
    local amount
    if state.employmentStatus == "unemployed" or state.incomeMode == "unemployed" then
        amount = 0
    elseif state.incomeMode == "post_unemployment_fixed" then
        amount = state.fixedMonthlyIncome or 50
    elseif state.incomeMode == "career_major_fixed" then
        amount = math.max(0, state.fixedMonthlyIncome or 0)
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

function EconomySystem.MonthlyIncomeText(state, amount)
    local identity = state.identity or {}
    local category = identity.category or state.occupation or "student"
    local subtype = identity.subtype
    local prefix = "本月生活折现成功"
    if state.employmentStatus == "unemployed" or state.incomeMode == "unemployed" then
        return "本月没有工资到账，活钱 +0"
    elseif state.incomeMode == "post_unemployment_fixed" then
        return string.format("神秘零活款到账，活钱 +%d", amount or 0)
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
    local amount = EconomySystem.MonthlyIncomeFor(state)
    EconomySystem.Earn(state, ledger, amount, "monthly_income")
    economy.incomeSettlements[settlementKey] = amount
    ledger.monthlyIncomeCredited = true
    ledger.monthlyIncome = amount
    ledger.monthlyIncomeSettlementKey = settlementKey
    state.lastMonthlyIncome = amount
    return amount
end

local function RandomStock(pool, count, owned)
    local available = {}
    for _, item in ipairs(pool) do
        if not item.permanent or not owned[item.id] then table.insert(available, item.id) end
    end
    for index = #available, 2, -1 do
        local swapIndex = math.random(1, index)
        available[index], available[swapIndex] = available[swapIndex], available[index]
    end
    local result = {}
    for index = 1, math.min(count, #available) do table.insert(result, available[index]) end
    return result
end

function EconomySystem.EnsureMonth(state, ledger)
    local economy = EconomySystem.Ensure(state)
    ledger.economy = ledger.economy or {}
    local month = ledger.economy
    month.vendingPurchased = month.vendingPurchased == true
    month.vendingItemId = month.vendingItemId
    month.flags = month.flags or {}
    month.massageGunUsed = month.massageGunUsed == true
    month.foamRollerUsed = month.foamRollerUsed == true
    month.storePurchases = month.storePurchases or {}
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
    if not month.storeStock then
        local training, maintenance = {}, {}
        for _, item in ipairs(EconomyData.StoreItems) do
            table.insert(item.category == "TRAINING" and training or maintenance, item)
        end
        month.storeStock = {
            TRAINING = RandomStock(training, 3, economy.ownedItems),
            MAINTENANCE = RandomStock(maintenance, 3, economy.ownedItems),
        }
    end
    return month
end

function EconomySystem.VendingPrice(state, item)
    local price = item.price
    if item.id == "protein_shake" and EconomySystem.Owns(state, "shaker") then price = price - 2 end
    return math.max(0, price)
end

function EconomySystem.PurchaseVending(state, ledger, itemId)
    local month = EconomySystem.EnsureMonth(state, ledger)
    local item = EconomyData.VendingById[itemId]
    if not item then return { ok = false, message = "商品已经从机器里消失了。" } end
    if month.vendingPurchased then
        return { ok = false, message = "本月已经买过一件。机器拒绝继续参与营养规划。" }
    end
    local enhancement = Enhancement(state)
    if item.hidden and not enhancement.hiddenVendingUnlocked then
        return { ok = false, message = "这条货道目前只认识阿若。" }
    end
    if item.id == "high_purity_mystery_drug" then
        local activeDrug = ActiveBuffSystem.GetByCategory(state, "drug")
        if activeDrug then
            return {
                ok = false,
                message = "太屌利了。你身体里已经有人上班了，别再塞一个。",
                activeBuff = activeDrug,
            }
        end
        if enhancement.mysteryDrugUses >= 2 then
            return { ok = false, message = "这局已经用过两次。身体拒绝继续提供赊账额度。" }
        end
    end
    local price = EconomySystem.VendingPrice(state, item)
    if not EconomySystem.Spend(state, ledger, price, "vending:" .. item.id) then
        return { ok = false, message = "活钱不够。你的意志力暂不支持扫码。" }
    end
    UnifiedState.ApplyEffects(state, ledger, "vending:" .. item.id, item.effects)
    month.vendingPurchased = true
    month.vendingItemId = item.id
    if item.monthlyFlag then month.flags[item.monthlyFlag] = true end
    if item.id == "preworkout" then
        ledger.trainingGrowthModifier = (ledger.trainingGrowthModifier or 1) * 1.3
        state.comboEventState = state.comboEventState or {}
        state.comboEventState.bodyEventChanceBonus = math.max(
            state.comboEventState.bodyEventChanceBonus or 0, 5
        )
        state.comboEventState.bodyEventChanceBonusRemainingMonths = math.max(
            state.comboEventState.bodyEventChanceBonusRemainingMonths or 0, 2
        )
    elseif item.id == "high_purity_mystery_drug" then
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
    return {
        ok = true,
        message = item.name .. "已经当场解决。背包没有因此出现。",
        balance = EconomySystem.Balance(state),
        item = item,
    }
end

local function HighestAnomaly(state)
    local selectedId, selected = nil, nil
    for id, anomaly in pairs(state.activeAnomalies or {}) do
        if not selected or (anomaly.level or 1) > (selected.level or 1) then
            selectedId, selected = id, anomaly
        end
    end
    return selectedId, selected
end

local function IsInMonthlyStock(month, item)
    local stock = month.storeStock and month.storeStock[item.category] or {}
    for _, stockedId in ipairs(stock) do
        if stockedId == item.id then return true end
    end
    return false
end

function EconomySystem.PurchaseStoreItem(state, ledger, itemId)
    local economy = EconomySystem.Ensure(state)
    local month = EconomySystem.EnsureMonth(state, ledger)
    local item = EconomyData.StoreById[itemId]
    if not item then return { ok = false, message = "本月商店没有这件东西。" } end
    if not IsInMonthlyStock(month, item) then
        return { ok = false, message = "这件东西本月没上架。钱还在，缘分不在。" }
    end
    if item.permanent and economy.ownedItems[item.id] then
        return { ok = false, message = "已经买过了。身体拒绝重复报销。" }
    end
    if month.storePurchases[item.id] then
        return { ok = false, message = "本月已经买过一次。商店拒绝把自救做成批发。" }
    end
    local anomalyId, anomaly = HighestAnomaly(state)
    if item.requiresAnomaly and not anomaly then
        return { ok = false, message = "身体目前无异常。先别给正常皮肤贴工伤证明。" }
    end
    if not EconomySystem.Spend(state, ledger, item.price, "store:" .. item.id) then
        return { ok = false, message = "活钱不够。沉没成本也需要启动资金。" }
    end
    if item.permanent then economy.ownedItems[item.id] = true end
    month.storePurchases[item.id] = true
    table.insert(economy.purchaseHistory, {
        itemId = item.id,
        absoluteMonth = state.time and state.time.absoluteMonth or 1,
        price = item.price,
    })
    if item.id == "heat_patch" and anomalyId then
        UnifiedState.AdjustAnomaly(
            state, ledger, "store:heat_patch", anomalyId, { monthsDelta = -1 }
        )
    end
    return {
        ok = true,
        message = item.permanent and (item.name .. "已加入长期身体自救计划。")
            or (item.name .. "已经用掉。身体暂时少记一个月。"),
        balance = economy.balance,
        item = item,
    }
end

function EconomySystem.PurchasedThisMonth(state, ledger, itemId)
    local month = EconomySystem.EnsureMonth(state, ledger)
    return month.storePurchases[itemId] == true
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

function EconomySystem.MonthStock(state, ledger, category)
    local month = EconomySystem.EnsureMonth(state, ledger)
    local result = {}
    for _, itemId in ipairs(month.storeStock[category] or {}) do
        local item = EconomyData.StoreById[itemId]
        if item and (not item.permanent or not EconomySystem.Owns(state, item.id)) then
            table.insert(result, item)
        end
    end
    return result
end

function EconomySystem.ScaleRecoveryEffects(state, ledger, effects, locationId)
    local month = EconomySystem.EnsureMonth(state, ledger)
    if not EconomySystem.Owns(state, "foam_roller")
        or month.foamRollerUsed
        or (locationId ~= "MASSAGE" and locationId ~= "RECOVERY") then
        return effects
    end
    local scaled = {}
    local boosted = false
    for _, effect in ipairs(effects or {}) do
        local copy = {}
        for key, value in pairs(effect) do copy[key] = value end
        if copy.type == "STATE_DELTA" then
            local beneficial = (copy.target == "liveState.health" or copy.target == "liveState.energy")
                and copy.delta > 0
            beneficial = beneficial or (copy.target == "liveState.stress" and copy.delta < 0)
            if beneficial then
                local sign = copy.delta < 0 and -1 or 1
                copy.delta = sign * math.max(1, math.floor(math.abs(copy.delta) * 1.2 + 0.5))
                boosted = true
            end
        end
        table.insert(scaled, copy)
    end
    if boosted then month.foamRollerUsed = true end
    return scaled
end

return EconomySystem
