local DebtData = require("data.DebtData")
local EconomySystem = require("simulation.EconomySystem")

local DebtSystem = {}

function DebtSystem.Ensure(state)
    state.debtState = state.debtState or {}
    local debtState = state.debtState
    debtState.debts = debtState.debts or {}
    debtState.nextDebtSequence = math.max(1, debtState.nextDebtSequence or 1)
    for _, debt in ipairs(debtState.debts) do
        debt.principal = math.max(0, debt.principal or debt.originalPrincipal or 0)
        debt.interestRate = math.max(0, debt.interestRate or 0)
        debt.interestAmount = math.max(0, debt.interestAmount or 0)
        debt.totalPayable = math.max(0,
            debt.totalPayable or debt.originalPrincipal or debt.principal)
        debt.originalPrincipal = debt.principal
        debt.remainingPrincipal = math.max(0,
            debt.remainingPrincipal == nil and debt.totalPayable or debt.remainingPrincipal)
        debt.isPaidOff = debt.remainingPrincipal <= 0
    end
    return debtState
end

function DebtSystem.FindBySource(state, sourceEventId)
    for _, debt in ipairs(DebtSystem.Ensure(state).debts) do
        if debt.sourceEventId == sourceEventId then return debt end
    end
    return nil
end

function DebtSystem.Create(state, definition)
    local existing = definition.sourceEventId
        and DebtSystem.FindBySource(state, definition.sourceEventId) or nil
    if existing then return existing, false end
    local debtState = DebtSystem.Ensure(state)
    local principal = math.max(0, definition.principal or 0)
    local interestRate = math.max(0, definition.interestRate or 0)
    local interestAmount = math.floor(principal * interestRate + 0.5)
    local totalPayable = principal + interestAmount
    local debt = {
        id = string.format("debt_%d", debtState.nextDebtSequence),
        type = definition.type or "general",
        title = definition.title or "未命名债务",
        sourceEventId = definition.sourceEventId,
        principal = principal,
        originalPrincipal = principal,
        interestRate = interestRate,
        interestAmount = interestAmount,
        totalPayable = totalPayable,
        remainingPrincipal = totalPayable,
        createdMonth = definition.createdMonth,
        isPaidOff = principal <= 0,
        paidOffMonth = principal <= 0 and definition.createdMonth or nil,
        totalRepaid = 0,
    }
    debtState.nextDebtSequence = debtState.nextDebtSequence + 1
    table.insert(debtState.debts, debt)
    return debt, true
end

function DebtSystem.RepayFromMonthlyIncome(state, ledger, monthlyIncome)
    if not ledger or ledger.debtRepaymentApplied then return 0 end
    ledger.debtRepaymentApplied = true
    monthlyIncome = math.max(0, monthlyIncome or 0)
    local budget = math.min(
        EconomySystem.Balance(state),
        math.floor(monthlyIncome * DebtData.MonthlyIncomeRepaymentRatio + 0.5)
    )
    if budget <= 0 then
        ledger.debtRepayment = 0
        return 0
    end

    local totalRepaid = 0
    local repayments = {}
    for _, debt in ipairs(DebtSystem.Ensure(state).debts) do
        if budget <= 0 then break end
        if not debt.isPaidOff and debt.remainingPrincipal > 0 then
            local amount = math.min(budget, debt.remainingPrincipal)
            if EconomySystem.Spend(state, ledger, amount, "debt_repayment") then
                debt.remainingPrincipal = debt.remainingPrincipal - amount
                debt.totalRepaid = (debt.totalRepaid or 0) + amount
                budget = budget - amount
                totalRepaid = totalRepaid + amount
                debt.isPaidOff = debt.remainingPrincipal <= 0
                if debt.isPaidOff then
                    debt.paidOffMonth = state.time and state.time.absoluteMonth or nil
                end
                table.insert(repayments, {
                    debtId = debt.id,
                    amount = amount,
                    remainingPrincipal = debt.remainingPrincipal,
                })
            end
        end
    end
    ledger.debtRepayment = totalRepaid
    ledger.debtRepayments = repayments
    local totalRemaining = 0
    for _, debt in ipairs(DebtSystem.Ensure(state).debts) do
        totalRemaining = totalRemaining + (debt.remainingPrincipal or 0)
    end
    ledger.totalRemainingDebt = totalRemaining
    return totalRepaid
end

return DebtSystem
