local CareerLevelData = {}

CareerLevelData.BaseWorkIncome = 20
CareerLevelData.Levels = {
    { level = 1, requiredWorkCount = 0, incomeMultiplier = 1.0 },
    { level = 2, requiredWorkCount = 3, incomeMultiplier = 1.2 },
    { level = 3, requiredWorkCount = 7, incomeMultiplier = 1.5 },
    { level = 4, requiredWorkCount = 12, incomeMultiplier = 1.8 },
    { level = 5, requiredWorkCount = 20, incomeMultiplier = 2.2 },
}

return CareerLevelData
