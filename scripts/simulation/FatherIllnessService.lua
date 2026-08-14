local ActiveBuffSystem = require("simulation.ActiveBuffSystem")
local DebtData = require("data.DebtData")
local DebtSystem = require("simulation.DebtSystem")
local EconomySystem = require("simulation.EconomySystem")
local FatherEventData = require("data.FatherEventData")
local MajorMedicalEventPolicy = require("simulation.MajorMedicalEventPolicy")
local UnifiedState = require("core.UnifiedState")

local FatherIllnessService = {}

FatherIllnessService.TriggerMonthForTesting = 2
FatherIllnessService.DeathDelayMonths = 6
FatherIllnessService.RecoveryDelayMonths = 6
FatherIllnessService.TreatmentCost = DebtData.FatherTreatmentCost

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

function FatherIllnessService.Ensure(state)
    state.fatherIllnessState = state.fatherIllnessState or {}
    local illness = state.fatherIllnessState
    illness.status = illness.status or "not_occurred"
    illness.hasOccurred = illness.hasOccurred == true
    illness.fatherIllnessUntreated = illness.fatherIllnessUntreated == true
    illness.fatherDeathTriggered = illness.fatherDeathTriggered == true
    illness.fatherDeceased = illness.fatherDeceased == true
    illness.fatherDeathNoticeShown = illness.fatherDeathNoticeShown == true
    illness.recoveryTriggered = illness.recoveryTriggered == true
    illness.recoveryNoticePending = illness.recoveryNoticePending == true
    illness.recoveryNoticeShown = illness.recoveryNoticeShown == true
    illness.loanEligibilityUnlocked = illness.loanEligibilityUnlocked == true
    if illness.treatmentPaidMonth and not illness.recoveryTriggered then
        local sixMonthDue = illness.treatmentPaidMonth
            + FatherIllnessService.RecoveryDelayMonths
        if not illness.recoveryDueMonth or illness.recoveryDueMonth > sixMonthDue then
            illness.recoveryDueMonth = sixMonthDue
        end
    end
    illness.fatherDeathDueMonth = illness.fatherDeathDueMonth
        or illness.hospitalizationDueMonth
    if illness.hospitalizationTriggered then illness.fatherDeathTriggered = true end
    -- 旧版住院通知尚未处理的存档迁移到新的去世通知。
    if illness.pendingForcedEvent == "father_hospitalized" then
        illness.pendingForcedEvent = "father_death"
        illness.fatherDeathTriggered = true
        illness.status = "father_death_pending"
    end
    if illness.fatherIllnessUntreated and illness.hospitalizationAcknowledged
        and not illness.fatherDeceased and not illness.pendingForcedEvent then
        illness.pendingForcedEvent = "father_death"
        illness.fatherDeathTriggered = true
        illness.status = "father_death_pending"
    end
    DebtSystem.Ensure(state)
    return illness
end

function FatherIllnessService.PendingType(state)
    local illness = FatherIllnessService.Ensure(state)
    if illness.pendingForcedEvent == "father_illness" then return "FATHER_ILLNESS_EVENT" end
    if illness.pendingForcedEvent == "father_death" then return "FATHER_DEATH_EVENT" end
    return nil
end

function FatherIllnessService.ApplyPendingPhase(state)
    local pending = FatherIllnessService.PendingType(state)
    if pending then
        state.phase = pending
        state.currentPage = "MONTH"
    end
    return pending
end

function FatherIllnessService.CheckAfterSettlement(state)
    local illness = FatherIllnessService.Ensure(state)
    local now = CurrentMonth(state)
    if not illness.hasOccurred and MajorMedicalEventPolicy.CanTriggerFatherIllness(state) then
        illness.hasOccurred = true
        illness.status = "pending_initial_decision"
        illness.occurrenceMonth = now
        illness.pendingForcedEvent = "father_illness"
        illness.returnPhase = "MONTH_RESULT"
        MajorMedicalEventPolicy.MarkTriggered(
            state, "father_illness", FatherIllnessService.TreatmentCost
        )
        FatherIllnessService.ApplyPendingPhase(state)
        return true
    end
    if illness.fatherIllnessUntreated and not illness.fatherDeathTriggered
        and now >= (illness.fatherDeathDueMonth or math.huge) then
        illness.fatherDeathTriggered = true
        illness.status = "father_death_pending"
        illness.pendingForcedEvent = "father_death"
        illness.returnPhase = "MONTH_RESULT"
        FatherIllnessService.ApplyPendingPhase(state)
        return true
    end
    if illness.treatmentPaidMonth and not illness.recoveryTriggered
        and now >= (illness.recoveryDueMonth or math.huge) then
        illness.recoveryTriggered = true
        illness.recoveryNoticePending = true
        illness.status = "recovered"
        return true
    end
    return false
end

local function FinishInitialDecision(state, choice, status)
    local illness = FatherIllnessService.Ensure(state)
    illness.initialChoice = choice
    illness.status = status
    illness.pendingForcedEvent = nil
    illness.adMessage = nil
    state.phase = illness.returnPhase or "MONTH_RESULT"
    illness.returnPhase = nil
    return true
end

local function MarkTreated(state, choice, status)
    local illness = FatherIllnessService.Ensure(state)
    illness.fatherIllnessUntreated = false
    illness.treatmentPaidMonth = CurrentMonth(state)
    illness.recoveryDueMonth = illness.treatmentPaidMonth
        + FatherIllnessService.RecoveryDelayMonths
    return FinishInitialDecision(state, choice, status)
end

function FatherIllnessService.PayCashForTreatment(state)
    local illness = FatherIllnessService.Ensure(state)
    if illness.pendingForcedEvent ~= "father_illness"
        or not EconomySystem.Spend(
            state, state.currentLedger, FatherIllnessService.TreatmentCost,
            "father_medical_treatment"
        ) then return false end
    return MarkTreated(state, "paid_cash", "treated")
end

function FatherIllnessService.UnlockMedicalLoan(state)
    local illness = FatherIllnessService.Ensure(state)
    if illness.pendingForcedEvent ~= "father_illness" then return false end
    illness.loanEligibilityUnlocked = true
    illness.adMessage = "已获得低息医疗借款资格。借款只用于支付本次治疗费。"
    return true
end

local function BorrowAndTreat(state)
    local illness = FatherIllnessService.Ensure(state)
    if illness.pendingForcedEvent ~= "father_illness" then return false end
    if not illness.loanEligibilityUnlocked then return false end
    local definition = DebtData.FatherMedicalLoan
    local debt = DebtSystem.Create(state, {
        sourceEventId = "father_illness_treatment",
        type = definition.type,
        title = definition.title,
        principal = definition.principal,
        interestRate = definition.interestRate,
        createdMonth = CurrentMonth(state),
    })
    illness.medicalLoanDebtId = debt.id
    illness.medicalLoanKind = "medical"
    illness.medicalLoanPrincipal = debt.principal
    illness.medicalLoanInterestRate = debt.interestRate
    illness.medicalLoanInterestAmount = debt.interestAmount
    illness.medicalLoanTotalPayable = debt.totalPayable
    illness.medicalLoanRemainingDebt = debt.remainingPrincipal
    illness.medicalLoanPaidOff = debt.isPaidOff
    return MarkTreated(state, "medical_loan", "treated_with_debt")
end

function FatherIllnessService.UseMedicalLoanForTreatment(state)
    return BorrowAndTreat(state)
end

function FatherIllnessService.DeferTreatment(state)
    local illness = FatherIllnessService.Ensure(state)
    if illness.pendingForcedEvent ~= "father_illness" then return false end
    illness.fatherIllnessUntreated = true
    illness.fatherDeathDueMonth = (illness.occurrenceMonth or CurrentMonth(state))
        + FatherIllnessService.DeathDelayMonths
    return FinishInitialDecision(state, "untreated", "waiting_for_death")
end

function FatherIllnessService.AcknowledgeDeath(state)
    local illness = FatherIllnessService.Ensure(state)
    if illness.pendingForcedEvent ~= "father_death" then return false end
    illness.fatherDeceased = true
    illness.fatherDeathNoticeShown = true
    illness.fatherDeathMonth = CurrentMonth(state)
    illness.status = "father_deceased"
    illness.pendingForcedEvent = nil
    ActiveBuffSystem.Add(state, state.currentLedger, {
        id = "father_mourning",
        category = "mourning",
        source = "father death",
        name = "孝期",
        description = "一些小时候的细节反复回来。",
        remainingMonths = 12,
        monthlyStressDelta = 10,
        monthlyEnergyDelta = -10,
    })
    state.phase = illness.returnPhase or "MONTH_RESULT"
    illness.returnPhase = nil
    return true
end

function FatherIllnessService.ApplyMourningMonth(state, ledger)
    if not ledger or ledger.fatherMourningApplied then return false end
    local buff = ActiveBuffSystem.GetById(state, "father_mourning")
    if not buff then return false end
    ledger.fatherMourningApplied = true
    local memoryIndex = math.max(1, math.min(#FatherEventData.MourningMemories,
        #FatherEventData.MourningMemories - (buff.remainingMonths or 12) + 1))
    ledger.fatherMemoryText = FatherEventData.MourningMemories[memoryIndex]
    ledger.fatherMemoryIndex = memoryIndex
    UnifiedState.ApplyDelta(state, ledger, "father_mourning:stress",
        "liveState.stress", buff.monthlyStressDelta or 10)
    UnifiedState.ApplyDelta(state, ledger, "father_mourning:energy",
        "liveState.energy", buff.monthlyEnergyDelta or -10)
    return true
end

function FatherIllnessService.IsRecoveryNoticePending(state)
    return FatherIllnessService.Ensure(state).recoveryNoticePending == true
end

function FatherIllnessService.AcknowledgeRecovery(state)
    local illness = FatherIllnessService.Ensure(state)
    if not illness.recoveryNoticePending then return false end
    illness.recoveryNoticePending = false
    illness.recoveryNoticeShown = true
    illness.recoveryNoticeShownMonth = CurrentMonth(state)
    return true
end

function FatherIllnessService.SyncLoanSnapshot(state)
    local illness = FatherIllnessService.Ensure(state)
    if not illness.medicalLoanDebtId then return nil end
    local debt = DebtSystem.FindBySource(state, "father_illness_treatment")
    if debt then
        illness.medicalLoanPrincipal = debt.principal
        illness.medicalLoanInterestRate = debt.interestRate
        illness.medicalLoanInterestAmount = debt.interestAmount
        illness.medicalLoanTotalPayable = debt.totalPayable
        illness.medicalLoanRemainingDebt = debt.remainingPrincipal
        illness.medicalLoanPaidOff = debt.isPaidOff
    end
    return debt
end

return FatherIllnessService
