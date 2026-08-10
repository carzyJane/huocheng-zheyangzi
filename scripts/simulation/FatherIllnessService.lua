local DebtData = require("data.DebtData")
local DebtSystem = require("simulation.DebtSystem")
local EconomySystem = require("simulation.EconomySystem")

local FatherIllnessService = {}

FatherIllnessService.TriggerMonthForTesting = 12
FatherIllnessService.HospitalDelayMonths = 6
FatherIllnessService.TreatmentCost = DebtData.FatherMedicalLoan.principal

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

function FatherIllnessService.Ensure(state)
    state.fatherIllnessState = state.fatherIllnessState or {}
    local illness = state.fatherIllnessState
    illness.status = illness.status or "not_occurred"
    illness.hasOccurred = illness.hasOccurred == true
    illness.fatherIllnessUntreated = illness.fatherIllnessUntreated == true
    illness.hospitalizationTriggered = illness.hospitalizationTriggered == true
    illness.hospitalizationAcknowledged = illness.hospitalizationAcknowledged == true
    illness.loanEligibilityUnlocked = illness.loanEligibilityUnlocked == true
    DebtSystem.Ensure(state)
    return illness
end

function FatherIllnessService.PendingType(state)
    local illness = FatherIllnessService.Ensure(state)
    if illness.pendingForcedEvent == "father_illness" then return "FATHER_ILLNESS_EVENT" end
    if illness.pendingForcedEvent == "father_hospitalized" then
        return "FATHER_HOSPITALIZATION_EVENT"
    end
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
    if not illness.hasOccurred and now >= FatherIllnessService.TriggerMonthForTesting then
        illness.hasOccurred = true
        illness.status = "pending_initial_decision"
        illness.occurrenceMonth = now
        illness.pendingForcedEvent = "father_illness"
        illness.returnPhase = "MONTH_RESULT"
        FatherIllnessService.ApplyPendingPhase(state)
        return true
    end
    if illness.fatherIllnessUntreated
        and not illness.hospitalizationTriggered
        and now >= (illness.hospitalizationDueMonth or math.huge) then
        illness.hospitalizationTriggered = true
        illness.status = "hospitalized"
        illness.pendingForcedEvent = "father_hospitalized"
        illness.returnPhase = "MONTH_RESULT"
        FatherIllnessService.ApplyPendingPhase(state)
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

function FatherIllnessService.PayCashForTreatment(state)
    local illness = FatherIllnessService.Ensure(state)
    if illness.pendingForcedEvent ~= "father_illness"
        or not EconomySystem.Spend(
            state, state.currentLedger, FatherIllnessService.TreatmentCost,
            "father_medical_treatment"
        ) then return false end
    illness.fatherIllnessUntreated = false
    return FinishInitialDecision(state, "paid_cash", "treated")
end

function FatherIllnessService.UnlockMedicalLoan(state)
    local illness = FatherIllnessService.Ensure(state)
    if illness.pendingForcedEvent ~= "father_illness" then return false end
    illness.loanEligibilityUnlocked = true
    illness.adMessage = "已获得医疗应急借款资格。借款只用于支付本次治疗费。"
    return true
end

function FatherIllnessService.UseMedicalLoanForTreatment(state)
    local illness = FatherIllnessService.Ensure(state)
    if illness.pendingForcedEvent ~= "father_illness"
        or not illness.loanEligibilityUnlocked then return false end
    local debt = DebtSystem.Create(state, {
        sourceEventId = "father_illness_treatment",
        type = DebtData.FatherMedicalLoan.type,
        title = DebtData.FatherMedicalLoan.title,
        principal = DebtData.FatherMedicalLoan.principal,
        createdMonth = CurrentMonth(state),
    })
    illness.medicalLoanDebtId = debt.id
    illness.medicalLoanPrincipal = debt.originalPrincipal
    illness.medicalLoanRemainingDebt = debt.remainingPrincipal
    illness.medicalLoanPaidOff = debt.isPaidOff
    illness.fatherIllnessUntreated = false
    return FinishInitialDecision(state, "medical_loan", "treated_with_debt")
end

function FatherIllnessService.DeferTreatment(state)
    local illness = FatherIllnessService.Ensure(state)
    if illness.pendingForcedEvent ~= "father_illness" then return false end
    illness.fatherIllnessUntreated = true
    illness.hospitalizationDueMonth = (illness.occurrenceMonth or CurrentMonth(state))
        + FatherIllnessService.HospitalDelayMonths
    return FinishInitialDecision(state, "untreated", "waiting_for_hospitalization")
end

function FatherIllnessService.AcknowledgeHospitalization(state)
    local illness = FatherIllnessService.Ensure(state)
    if illness.pendingForcedEvent ~= "father_hospitalized" then return false end
    illness.hospitalizationAcknowledged = true
    illness.status = "hospitalization_notified"
    illness.pendingForcedEvent = nil
    state.phase = illness.returnPhase or "MONTH_RESULT"
    illness.returnPhase = nil
    return true
end

function FatherIllnessService.SyncLoanSnapshot(state)
    local illness = FatherIllnessService.Ensure(state)
    if not illness.medicalLoanDebtId then return nil end
    local debt = DebtSystem.FindBySource(state, "father_illness_treatment")
    if debt then
        illness.medicalLoanPrincipal = debt.originalPrincipal
        illness.medicalLoanRemainingDebt = debt.remainingPrincipal
        illness.medicalLoanPaidOff = debt.isPaidOff
    end
    return debt
end

return FatherIllnessService
