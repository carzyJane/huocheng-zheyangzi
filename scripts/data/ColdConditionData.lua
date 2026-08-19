local ColdConditionData = {}

ColdConditionData.Stages = {
    cold = { label = "感冒", healthCap = 90, energyRecoveryMultiplier = 0.75 },
    lingering = { label = "感冒未愈", healthCap = 80, monthlyStress = 5, energyRecoveryMultiplier = 0.5 },
    pneumonia = { label = "肺炎", healthCap = 68, monthlyStress = 8, energyRecoveryMultiplier = 0.4 },
    pneumonia_recovery = { label = "肺炎恢复期", healthCap = 85, durationMonths = 2 },
    post_infection = { label = "感染后恢复期", healthCap = 95, durationMin = 1, durationMax = 2 },
    suspected_cardiac = { label = "疑似心脏异常", healthCap = 60 },
    myocarditis = { label = "心肌炎", healthCap = 40, durationMonths = 4 },
    myocarditis_recovery = { label = "心肌炎恢复期", healthCap = 70, durationMonths = 3 },
}

ColdConditionData.Onset = {
    baseMonthlyChance = 10,
    cooldownMinMonths = 2,
    cooldownMaxMonths = 4,
    highStressBonus = 4,
    veryHighStressBonus = 4,
    lowEnergyBonus = 4,
    veryLowEnergyBonus = 5,
    acuteExhaustionBonus = 5,
    maxMonthlyChance = 28,
}

ColdConditionData.Risk = {
    -- All numbers are game-simulation percentages, not medical statistics.
    cold = {
        rest = { worsen = 2, cardiac = 0, death = 0, recover = 75 },
        normal = { worsen = 12, cardiac = 0, death = 0, recover = 45 },
        high_load = { worsen = 24, cardiac = 0.4, death = 0.005, recover = 12 },
        high_intensity = { worsen = 35, cardiac = 1, death = 0.008, recover = 5 },
    },
    lingering = {
        rest = { worsen = 4, cardiac = 0.5, death = 0, recover = 55 },
        normal = { worsen = 18, cardiac = 2, death = 0.005, recover = 25 },
        high_load = { worsen = 32, cardiac = 6, death = 0.02, recover = 8 },
        high_intensity = { worsen = 45, cardiac = 12, death = 0.04, recover = 3 },
    },
    pneumonia = {
        rest = { worsen = 5, cardiac = 1, death = 0, recover = 35 },
        normal = { worsen = 18, cardiac = 3, death = 0.01, recover = 15 },
        high_load = { worsen = 35, cardiac = 8, death = 0.04, recover = 4 },
        high_intensity = { worsen = 50, cardiac = 15, death = 0.1, recover = 1 },
    },
    pneumonia_recovery = {
        rest = { worsen = 0, cardiac = 0, death = 0, recover = 100 },
        normal = { worsen = 0, cardiac = 0, death = 0, recover = 100 },
        high_load = { worsen = 8, cardiac = 0.5, death = 0, recover = 65 },
        high_intensity = { worsen = 15, cardiac = 1, death = 0.01, recover = 35 },
    },
    suspected_cardiac = {
        rest = { worsen = 3, cardiac = 0, death = 0, recover = 35 },
        normal = { worsen = 12, cardiac = 0, death = 0.03, recover = 10 },
        high_load = { worsen = 30, cardiac = 0, death = 0.1, recover = 0 },
        high_intensity = { worsen = 55, cardiac = 0, death = 0.8, recover = 0 },
    },
    post_infection = {
        rest = { worsen = 0, cardiac = 0, death = 0, recover = 100 },
        normal = { worsen = 0, cardiac = 0, death = 0, recover = 100 },
        high_load = { worsen = 5, cardiac = 0.2, death = 0, recover = 70 },
        high_intensity = { worsen = 10, cardiac = 0.5, death = 0.005, recover = 40 },
    },
}

ColdConditionData.Modifiers = {
    stress80 = { worsen = 8, cardiac = 2, death = 0.01 },
    stress60 = { worsen = 4, cardiac = 0.5, death = 0 },
    energy20 = { worsen = 10, cardiac = 3, death = 0.02 },
    energy35 = { worsen = 5, cardiac = 1, death = 0 },
    acuteExhaustion = { worsen = 8, cardiac = 3, death = 0.01 },
    health30 = { worsen = 4, cardiac = 1, death = 0.01 },
    medication = { worsenMultiplier = 0.5, cardiacMultiplier = 0.65 },
}

ColdConditionData.Hospital = { cost = 50, health = 5, stress = -5, medicationMonths = 1 }
ColdConditionData.CardiacCheck = { cost = 200, myocarditisChance = 45 }
ColdConditionData.Rest = { incomeMultiplier = 0.75 }

-- Recovery is the primary source of disease resistance. Body type only adds a
-- small flavour modifier so no appearance category becomes a mandatory build.
ColdConditionData.Resistance = {
    recoveryWeight = 0.85,
    neutralScore = 50,
    onsetChancePerPoint = 0.14,
    recoverChancePerPoint = 0.4,
    worsenChancePerPoint = 0.15,
    bodyTypeModifiers = {
        ["皮包骨"] = -4, ["泡芙人"] = -2, ["松软人类"] = 0,
        ["藏肚小美"] = -1, ["藏肚小帅"] = -1, ["藏肚人类"] = -1,
        ["肉弹"] = 0,
        ["薄肌小美"] = 2, ["薄肌小帅"] = 2, ["薄肌人类"] = 2,
        ["练过一点"] = 3, ["厚实选手"] = 4, ["钢筋身板"] = 4,
        ["坦克"] = 4, ["重装坦克"] = 4, ["人体雕像"] = 4,
        ["巨兽肉身"] = 4, ["山岳"] = 5,
    },
}

return ColdConditionData
