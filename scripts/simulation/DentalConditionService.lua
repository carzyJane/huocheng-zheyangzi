local DentalConditionData = require("data.DentalConditionData")
local DebtSystem = require("simulation.DebtSystem")
local DebtData = require("data.DebtData")
local EconomySystem = require("simulation.EconomySystem")
local UnifiedState = require("core.UnifiedState")

local DentalConditionService = {}

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

function DentalConditionService.Ensure(state)
    state.dentalCondition = state.dentalCondition or {}
    local dental = state.dentalCondition
    dental.active = dental.active == true
    dental.untreatedMonths = math.max(0, dental.untreatedMonths or 0)
    dental.rootCanalTriggered = dental.rootCanalTriggered == true
    dental.pendingForcedEvent = dental.pendingForcedEvent
    state.specialHealthCapPenalties = state.specialHealthCapPenalties or {}
    local expectedPenalty = dental.active
        and DentalConditionData.Discomfort.healthCapPenalty or nil
    if state.specialHealthCapPenalties.dental_discomfort ~= expectedPenalty then
        state.specialHealthCapPenalties.dental_discomfort = expectedPenalty
        UnifiedState.RecalculateHealthCap(state)
    end
    return dental
end

function DentalConditionService.IsActive(state)
    return DentalConditionService.Ensure(state).active
end

local function SyncPenalty(state, ledger, sourceId)
    local dental = DentalConditionService.Ensure(state)
    state.specialHealthCapPenalties = state.specialHealthCapPenalties or {}
    state.specialHealthCapPenalties.dental_discomfort = dental.active
        and DentalConditionData.Discomfort.healthCapPenalty or nil
    UnifiedState.RecalculateHealthCap(state, ledger, sourceId or "dental_condition")
end

function DentalConditionService.Start(state, ledger, sourceId)
    local dental = DentalConditionService.Ensure(state)
    if dental.active then return false end
    dental.active = true
    dental.startedMonth = CurrentMonth(state)
    dental.untreatedMonths = 0
    dental.lastProgressMonth = dental.startedMonth
    dental.rootCanalTriggered = false
    dental.pendingForcedEvent = nil
    SyncPenalty(state, ledger, sourceId or "dental_discomfort_started")
    return true
end

function DentalConditionService.Treat(state, ledger, sourceId)
    local dental = DentalConditionService.Ensure(state)
    if not dental.active then return false end
    dental.active = false
    dental.treatedMonth = CurrentMonth(state)
    dental.pendingForcedEvent = nil
    dental.lastTreatmentSource = sourceId
    SyncPenalty(state, ledger, sourceId or "dental_discomfort_treated")
    return true
end

function DentalConditionService.AdvanceMonth(state, ledger)
    local dental = DentalConditionService.Ensure(state)
    if not dental.active or dental.pendingForcedEvent then return false end
    local now = CurrentMonth(state)
    if now <= (dental.lastProgressMonth or dental.startedMonth or now) then return false end
    dental.lastProgressMonth = now
    dental.untreatedMonths = dental.untreatedMonths + 1
    UnifiedState.ApplyDelta(
        state, ledger, "dental_discomfort_monthly", "liveState.stress",
        DentalConditionData.Discomfort.monthlyStress
    )
    if dental.untreatedMonths >= DentalConditionData.Discomfort.forcedMonth then
        dental.pendingForcedEvent = "root_canal"
        dental.rootCanalTriggered = true
    elseif dental.untreatedMonths >= DentalConditionData.Discomfort.dangerMonth
        and math.random(1, 100) <= DentalConditionData.Discomfort.dangerChancePercent then
        dental.pendingForcedEvent = "root_canal"
        dental.rootCanalTriggered = true
    end
    return true
end

function DentalConditionService.MonthlyEcho(state)
    local dental = DentalConditionService.Ensure(state)
    if not dental.active then return nil end
    local echoes = DentalConditionData.MonthlyEchoes
    return echoes[(dental.untreatedMonths % #echoes) + 1]
end

function DentalConditionService.BuildPendingEvent(state)
    local dental = DentalConditionService.Ensure(state)
    if dental.pendingForcedEvent ~= "root_canal" then return nil end
    return {
        id = "dental_root_canal_forced",
        kind = "DENTAL_FORCED_EVENT",
        category = "body",
        source = "body",
        handlingPriority = "forced",
        title = "今晚睡不了",
        body = [[你原本只是觉得那颗牙有点不舒服。

凌晨两点，它突然决定认真起来。

你翻了个身。

又翻回来。

没有任何一边比较好。

第二天，医生看了一会儿片子。

医生：“拖得有点久了。”]],
        choices = {
            {
                id = "dental_root_canal_pay",
                text = "治疗",
                cost = DentalConditionData.RootCanal.cost,
                dentalTreatment = "root_canal_cash",
                consequenceHint = "根管治疗并安装牙冠｜活钱 -1000",
                resultText = { "根管治疗和牙冠安装完成。", "牙齿停止继续记账。" },
                effects = {},
            },
            {
                id = "dental_root_canal_debt",
                text = "余额不足，进入医疗债务",
                dentalTreatment = "root_canal_debt",
                requiresInsufficientDentalCash = true,
                consequenceHint = "医疗债务 1000｜利率 2%｜总债务 1020",
                resultText = { "医院完成了治疗。", "费用没有消失，只是改成以后慢慢偿还。" },
                effects = {},
            },
        },
    }
end

function DentalConditionService.BlockReasonForChoice(state, choice)
    if choice and choice.requiresInsufficientDentalCash
        and EconomySystem.CanAfford(state, DentalConditionData.RootCanal.cost) then
        return "当前活钱足以直接支付治疗费。"
    end
    return nil
end

function DentalConditionService.ResolveChoice(state, ledger, choice)
    if choice.createsDentalDiscomfort then
        return DentalConditionService.Start(
            state, ledger, "choice:" .. tostring(choice.id)
        )
    end
    if choice.treatsDentalImmediately then return true end
    if choice.dentalTreatment == "root_canal_cash" then
        UnifiedState.ApplyDelta(
            state, ledger, "dental_root_canal_relief", "liveState.stress", -10
        )
        return DentalConditionService.Treat(state, ledger, "dental_root_canal_cash")
    end
    if choice.dentalTreatment == "root_canal_debt" then
        local treatment = DentalConditionData.RootCanal
        local definition = DebtData.DentalRootCanalLoan
        DebtSystem.Create(state, {
            sourceEventId = "dental_root_canal",
            type = definition.type,
            title = definition.title,
            principal = treatment.cost,
            interestRate = definition.interestRate,
            createdMonth = CurrentMonth(state),
        })
        UnifiedState.ApplyDelta(
            state, ledger, "dental_root_canal_relief", "liveState.stress", -10
        )
        return DentalConditionService.Treat(state, ledger, "dental_root_canal_debt")
    end
    return true
end

return DentalConditionService
