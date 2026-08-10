local DebtData = {}

-- 每次有月收入到账时，用本月收入的这一比例偿还未结清债务。
-- 放在数据层，后续调整平衡时不需要改事件 UI 或债务逻辑。
DebtData.MonthlyIncomeRepaymentRatio = 0.25

DebtData.FatherMedicalLoan = {
    principal = 100000,
    type = "medical_emergency",
    title = "父亲医疗应急借款",
}

return DebtData
