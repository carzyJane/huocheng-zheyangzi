local EconomyData = require("data.EconomyData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local NpcBreakupService = require("simulation.NpcBreakupService")

local ZhouKaidanService = {}

local NPC_ID = "zhou_kai_dan"
local ROMANCE_TRUST_THRESHOLD = 55
local ROMANCE_SPEND_THRESHOLD = 150
local ROMANCE_PAID_CHOICE_THRESHOLD = 3

local function AppendResult(ledger, text)
    if not ledger or not text then return end
    ledger.selectedResultText = ledger.selectedResultText or {}
    if type(ledger.selectedResultText) == "table" then
        table.insert(ledger.selectedResultText, text)
    end
end

function ZhouKaidanService.EnsureStats(state)
    local npcState = NpcRelationshipService.EnsureState(state, NPC_ID)
    if not npcState then return nil end
    npcState.stats = npcState.stats or {}
    local stats = npcState.stats
    stats.totalSpend = math.max(0, tonumber(stats.totalSpend) or 0)
    stats.paidChoiceCount = math.max(0, tonumber(stats.paidChoiceCount) or 0)
    stats.hasAnnualPackage = stats.hasAnnualPackage == true
    stats.romanceFraudRevealed = stats.romanceFraudRevealed == true
    stats.romanceRouteClosed = stats.romanceRouteClosed == true
    stats.lastPurchaseAmount = math.max(0, tonumber(stats.lastPurchaseAmount) or 0)
    stats.lastLargePurchaseAmount = math.max(0, tonumber(stats.lastLargePurchaseAmount) or 0)
    stats.refundIssued = stats.refundIssued == true
    stats.refundAmount = math.max(0, tonumber(stats.refundAmount) or 0)
    stats.coachingEffectsActive = stats.coachingEffectsActive ~= false
    return stats
end

function ZhouKaidanService.RecordSpend(state, amount, hasAnnualPackage)
    local stats = ZhouKaidanService.EnsureStats(state)
    amount = math.max(0, math.floor(tonumber(amount) or 0))
    if not stats or amount <= 0 then return stats end
    stats.totalSpend = stats.totalSpend + amount
    stats.paidChoiceCount = stats.paidChoiceCount + 1
    stats.lastPurchaseAmount = amount
    if amount >= 50 then stats.lastLargePurchaseAmount = amount end
    if hasAnnualPackage == true then stats.hasAnnualPackage = true end
    return stats
end

function ZhouKaidanService.RomanceEligible(state)
    local npcState = NpcRelationshipService.EnsureState(state, NPC_ID)
    local stats = ZhouKaidanService.EnsureStats(state)
    if not npcState or not stats or (npcState.trust or 0) < ROMANCE_TRUST_THRESHOLD then
        return false
    end
    return stats.totalSpend >= ROMANCE_SPEND_THRESHOLD
        or stats.paidChoiceCount >= ROMANCE_PAID_CHOICE_THRESHOLD
        or stats.hasAnnualPackage == true
end

function ZhouKaidanService.BlockReasonForChoice(state, choice)
    if not choice or choice.requiresZhouRomanceEligibility ~= true then return nil end
    if ZhouKaidanService.RomanceEligible(state) then return nil end
    return "尚未满足恋人前置：累计消费 150、付费 3 次或购买年度课程，满足一项即可。"
end

function ZhouKaidanService.SpendEvaluation(totalSpend)
    totalSpend = math.max(0, tonumber(totalSpend) or 0)
    if totalSpend == 0 then
        return {
            "你没有购买任何课程。",
            "所以他始终没能完成这笔成交。",
        }
    elseif totalSpend < 100 then
        return {
            "你买过几节课。",
            "也买过几次被认真注视的感觉。",
        }
    elseif totalSpend < 250 then
        return {
            "你是周开单本月最大的订单。",
            "恋爱只是合同里没有列出的服务。",
        }
    end
    return {
        "你是他职业生涯中最成功的一次成交。",
        "也是他唯一不敢确认是否动过真心的客户。",
    }
end

local function RefundLastLargePurchase(state, ledger, stats)
    if stats.refundIssued then return 0 end
    local refund = stats.lastLargePurchaseAmount > 0
        and stats.lastLargePurchaseAmount or stats.lastPurchaseAmount
    refund = math.max(0, math.floor(refund or 0))
    if refund <= 0 then return 0 end
    state.economy = state.economy or {
        balance = EconomyData.InitialBalance,
        totalEarned = 0,
        totalSpent = 0,
        ownedItems = {},
        itemCharges = {},
        purchaseHistory = {},
        incomeSettlements = {},
    }
    local economy = state.economy
    economy.balance = math.max(0, (economy.balance or 0) + refund)
    economy.totalSpent = math.max(0, (economy.totalSpent or 0) - refund)
    ledger.moneyChanges = ledger.moneyChanges or {}
    table.insert(ledger.moneyChanges, {
        sourceId = "npc_refund:zhou_kai_dan:last_large_purchase",
        delta = refund,
        balance = economy.balance,
    })
    stats.refundIssued = true
    stats.refundAmount = refund
    AppendResult(ledger, "活钱 +" .. tostring(refund) .. "（退回最近一笔大额课程费用）")
    return refund
end

local function StopCoachingEffects(state, stats)
    stats.coachingEffectsActive = false
    local remaining = {}
    for _, buff in ipairs(state.activeBuffs or {}) do
        local source = tostring(buff.source or "")
        local id = tostring(buff.id or "")
        if source ~= NPC_ID and source ~= "zhou kaidan event"
            and not id:match("^zhou_kaidan_") then
            table.insert(remaining, buff)
        end
    end
    state.activeBuffs = remaining
end

function ZhouKaidanService.CloseRomance(state, ledger, mode)
    local npcState = NpcRelationshipService.EnsureState(state, NPC_ID)
    local stats = ZhouKaidanService.EnsureStats(state)
    if not npcState or not stats then return false end

    stats.romanceFraudRevealed = true
    stats.romanceRouteClosed = true
    npcState.revealedFlags.romance_fraud_revealed = true
    npcState.revealedFlags.romance_route_closed = true
    NpcBreakupService.EndRelationship(state, NPC_ID, {
        reasonType = "scam_ending",
        isActive = false,
        exitReason = "SCAM_ENDING",
        departureLabel = "永久离场",
        clearLocations = true,
        clearLifeBackground = true,
        relationshipValue = "single",
        flag = "romance_fraud_revealed",
        experienceId = "zhou_scam_relationship_ended",
        experienceText = "周开单的恋爱骗局暴露。关系结束后，他永久离开了原来的活动路线。",
        currentState = "骗局暴露后，他迅速离开门店，也避开了你会出现的日常生活路线。",
    })
    npcState = NpcRelationshipService.EnsureState(state, NPC_ID)
    StopCoachingEffects(state, stats)

    if mode == "refund" then RefundLastLargePurchase(state, ledger, stats) end
    if mode == "ask" then
        NpcRelationshipService.AddSharedExperience(state, NPC_ID, {
            id = "zhou_unconfirmed_sincerity",
            type = "RELATIONSHIP",
            text = "特殊记录：无法确认的真心",
        })
        AppendResult(ledger, "特殊记录：无法确认的真心")
    end
    NpcRelationshipService.AddSharedExperience(state, NPC_ID, {
        id = "zhou_romance_fraud_revealed",
        type = "RELATIONSHIP",
        text = "最开始的接近与告白参与了成交。周开单随后永久离场。",
    })
    for _, line in ipairs(ZhouKaidanService.SpendEvaluation(stats.totalSpend)) do
        AppendResult(ledger, line)
    end
    NpcRelationshipService.RefreshRelationshipStage(state, NPC_ID)
    return true
end

ZhouKaidanService.NpcId = NPC_ID
ZhouKaidanService.RomanceTrustThreshold = ROMANCE_TRUST_THRESHOLD
ZhouKaidanService.RomanceSpendThreshold = ROMANCE_SPEND_THRESHOLD
ZhouKaidanService.RomancePaidChoiceThreshold = ROMANCE_PAID_CHOICE_THRESHOLD

return ZhouKaidanService
