local DebtData = {}

-- 每次有月收入到账时，用本月收入的这一比例偿还未结清债务。
-- 放在数据层，后续调整平衡时不需要改事件 UI 或债务逻辑。
DebtData.MonthlyIncomeRepaymentRatio = 0.25

DebtData.FatherTreatmentCost = 10000

DebtData.FatherMedicalLoan = {
    principal = DebtData.FatherTreatmentCost,
    interestRate = 0.02,
    type = "medical_emergency",
    title = "父亲医疗应急借款",
}

DebtData.CarAccidentMedicalLoan = {
    interestRate = 0.02,
    type = "medical_emergency",
    title = "车祸医疗应急借款",
}

DebtData.DentalRootCanalLoan = {
    principal = 1000,
    interestRate = 0.02,
    type = "medical_emergency",
    title = "牙齿急诊医疗债务",
}

return DebtData
