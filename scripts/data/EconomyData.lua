local EconomyData = {}

EconomyData.CurrencyName = "活钱"
EconomyData.CurrencyIcon = "image/ui/living-money-icon.png"
EconomyData.InitialBalance = 80

EconomyData.MonthlyIncome = {
    student = 20,
    office_worker = 100,
    public_institution = 100,
    platform_worker = 100,
    family_caregiver = 60,
    freelancer = 87,
}

EconomyData.VendingItems = {
    {
        id = "water", name = "矿泉水", price = 4,
        effectText = "精力 +2", description = "没什么用，但至少显得你来过。",
        effects = { { type = "STATE_DELTA", target = "liveState.energy", delta = 2 } },
    },
    {
        id = "electrolyte", name = "电解质饮料", price = 8,
        effectText = "精力 +5", description = "身体以为你很专业。",
        effects = { { type = "STATE_DELTA", target = "liveState.energy", delta = 5 } },
    },
    {
        id = "protein_bar", name = "蛋白棒", price = 10,
        effectText = "健康 +3 / 压力 -1", description = "嚼起来像建筑材料。",
        effects = {
            { type = "STATE_DELTA", target = "liveState.health", delta = 3 },
            { type = "STATE_DELTA", target = "liveState.stress", delta = -1 },
        },
    },
    {
        id = "protein_shake", name = "蛋白奶昔", price = 14,
        effectText = "本月训练健康收益 +20%", description = "喝完立刻检查镜子。",
        monthlyFlag = "proteinShake",
    },
    {
        id = "black_coffee", name = "黑咖啡", price = 8,
        effectText = "精力 +8 / 压力 +3", description = "向未来的自己借一点命。",
        effects = {
            { type = "STATE_DELTA", target = "liveState.energy", delta = 8 },
            { type = "STATE_DELTA", target = "liveState.stress", delta = 3 },
        },
    },
    {
        id = "preworkout", name = "氮泵饮料", price = 16,
        effectText = "训练效果 +30% / 受伤风险上升", description = "心脏开始参与训练。",
        monthlyFlag = "preworkout",
    },
    {
        id = "diet_soda", name = "无糖汽水", price = 6,
        effectText = "压力 -4", description = "甜味没有，安慰还在。",
        effects = { { type = "STATE_DELTA", target = "liveState.stress", delta = -4 } },
    },
    {
        id = "banana", name = "香蕉", price = 7,
        effectText = "精力 +4 / 降低抽筋风险", description = "健身房唯一真正的食物。",
        effects = { { type = "STATE_DELTA", target = "liveState.energy", delta = 4 } },
        monthlyFlag = "banana",
    },
    {
        id = "high_purity_mystery_drug", name = "高纯度神秘药物", price = 80,
        effectText = "健康 -60 / 压力 -60 / 精力 +60 / 三个月高纯度增幅",
        description = "纯度高得可以听见肝脏关门。每局最多使用两次。",
        hidden = true,
        effects = {
            { type = "STATE_DELTA", target = "liveState.health", delta = -60 },
            { type = "STATE_DELTA", target = "liveState.stress", delta = -60 },
            { type = "STATE_DELTA", target = "liveState.energy", delta = 60 },
        },
    },
}

EconomyData.StoreItems = {
    {
        id = "shaker", category = "TRAINING", name = "摇摇杯", price = 250, permanent = true,
        effectText = "蛋白奶昔价格 -2", description = "密封与否，取决于你摇之前有没有认真看。",
    },
    {
        id = "resistance_band", category = "TRAINING", name = "弹力带", price = 450, permanent = true,
        effectText = "每月首次训练额外健康 +3", description = "看起来很轻，拉开以后开始谈条件。",
    },
    {
        id = "knee_sleeves", category = "TRAINING", name = "护膝", price = 700, permanent = true,
        effectText = "膝部异常风险 -10%", description = "膝盖没有变年轻，只是获得了包装。",
    },
    {
        id = "lifting_belt", category = "TRAINING", name = "力量腰带", price = 900, permanent = true,
        effectText = "腰部风险 -10% / 重训练收益 +5%", description = "不能替你发力，但看起来知道自己在干什么。",
    },
    {
        id = "heat_patch", category = "MAINTENANCE", name = "热敷贴", price = 150, permanent = false,
        effectText = "最严重异常持续时间 -1 月", description = "把身体投诉暂时盖上一张温热的已读。",
        requiresAnomaly = true,
    },
    {
        id = "foam_roller", category = "MAINTENANCE", name = "泡沫轴", price = 500, permanent = true,
        effectText = "每月首次按摩或恢复效果 +20%", description = "一根让你主动寻找疼痛的圆柱体。",
    },
    {
        id = "ergonomic_neck_pillow", category = "MAINTENANCE", name = "人体工学颈枕", price = 650, permanent = true,
        effectText = "坐班职业基础病恶化概率下降", description = "公司不会放过你，枕头准备试试。",
    },
    {
        id = "ancestral_massage_gun", category = "MAINTENANCE", name = "祖传筋膜枪", price = 850, permanent = true,
        effectText = "每月可主动降低压力 5", description = "祖传年份不详，震动倒是非常具体。",
    },
}

local function Index(items)
    local result = {}
    for _, item in ipairs(items) do result[item.id] = item end
    return result
end

EconomyData.VendingById = Index(EconomyData.VendingItems)
EconomyData.StoreById = Index(EconomyData.StoreItems)

return EconomyData
