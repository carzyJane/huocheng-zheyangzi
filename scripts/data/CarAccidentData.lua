local CarAccidentData = {}

CarAccidentData.TriggerMonthForTesting = 121
CarAccidentData.MinimumHealthCap = 40
CarAccidentData.InsuranceRate = 0.60
CarAccidentData.Treatments = {
    surgery = { title = "做手术", cost = 8000, healthLoss = 20, capLoss = 5 },
    conservative = { title = "保守治疗", cost = 2000, healthLoss = 25, capLoss = 15 },
}
CarAccidentData.Prostheses = {
    basic = { title = "基础义肢", cost = 6000, capGain = 15, injuryType = "basic_prosthesis" },
    sport = { title = "运动义肢", cost = 18000, capGain = 25, injuryType = "sport_prosthesis" },
}
CarAccidentData.PermanentRecords = {
    old_injury = { name = "旧伤：左腿", description = "高重量腿部训练受伤概率增加；长时间站立行为可能额外消耗精力。" },
    severe_injury = { name = "严重腿伤", description = "跑步与部分腿部训练受限，可用于后续义肢判断。" },
    basic_prosthesis = { name = "基础义肢", description = "可以正常行走和进行部分腿部训练，但仍然不能跑步。" },
    sport_prosthesis = { name = "运动义肢", description = "可以跑步，并进行绝大多数腿部训练。" },
    metal_plate = { name = "体内钢板", description = "比你的大部分健身房年卡坚持得更久。" },
    weather_station = { name = "人体气象台", description = "腿比天气 App 更早知道明天有雨。" },
    natural_walk_pro = { name = "自然步态 Pro", description = "你支付了199元。现在走路和昨天基本一样。" },
}

return CarAccidentData
