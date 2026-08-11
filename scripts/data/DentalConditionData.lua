local DentalConditionData = {}

DentalConditionData.Discomfort = {
    healthCapPenalty = 5,
    monthlyStress = 5,
    initialTreatmentCost = 300,
    hospitalTreatmentCost = 200,
    dangerMonth = 3,
    forcedMonth = 5,
    dangerChancePercent = 35,
}

DentalConditionData.RootCanal = {
    cost = 1000,
}

DentalConditionData.MonthlyEchoes = {
    "牙齿：你下意识换到另一边嚼。",
    "牙齿：冰水碰到那颗牙的时候，你停了一下。",
    "牙齿：它今天很安静。你没有因此相信它已经好了。",
}

return DentalConditionData
