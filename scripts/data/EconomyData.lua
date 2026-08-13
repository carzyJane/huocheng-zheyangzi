local EconomyData = {}

EconomyData.CurrencyName = "活钱"
EconomyData.CurrencyIcon = "image/ui/gym-part-time/shift-stats/income.png"
EconomyData.InitialBalance = 80

-- 消费入口统一价格规则。基础价格先降为原价的 1/3；解锁健身房老油条后
-- 再乘 85%。所有 UI、购买校验和实际扣款必须通过 EconomySystem 读取。
EconomyData.ConsumerPriceMultiplier = 1 / 3
EconomyData.GymJournalPurchaseMultiplier = 0.85

EconomyData.Housing = {
    alone = 40,
    shared = 20,
    partnerDatingRent = 10,
    partnerMarriedMortgage = 20,
    partnerMortgageTotalMonths = 120,
}

EconomyData.LivingCosts = {
    childMinimum = 10,
    childMaximum = 30,
    childEstimate = 20,
    elderMinimum = 10,
    elderMaximum = 30,
    elderEstimate = 20,
    alimony = 10,
    pet = 5,
}

EconomyData.MonthlyIncome = {
    student = 20,
    office_worker = 100,
    public_institution = 100,
    platform_worker = 100,
    family_caregiver = 60,
    freelancer = 87,
}

-- The UI still uses the existing uppercase tab ids. The public item schema uses
-- shopType/poolType/repeatable; `permanent` remains only as a compatibility hint
-- for older profile-history code and means "owned once", not "always stocked".
local function Item(definition)
    definition.weight = definition.weight or 10
    if definition.repeatable == nil then definition.repeatable = true end
    definition.permanent = definition.repeatable == false
    definition.maxOwned = definition.maxOwned
        or (definition.repeatable and nil or 1)
    return definition
end

local function StateDelta(target, delta)
    return { type = "STATE_DELTA", target = target, delta = delta }
end

EconomyData.ShopItems = {
    ---------------------------------------------------------------------------
    -- 身体自救商店｜常驻训练装备
    ---------------------------------------------------------------------------
    Item {
        id = "training_belt", name = "力量腰带", shopType = "self_help",
        category = "TRAINING", poolType = "permanent", price = 900,
        effectText = "腰部风险 -10% / 重训收益 +5%",
        description = "不能替你发力，但能提醒你正在发力。",
        repeatable = false,
    },
    Item {
        id = "resistance_band", name = "弹力带", shopType = "self_help",
        category = "TRAINING", poolType = "permanent", price = 450,
        effectText = "每月首次训练额外健康 +3",
        description = "它最擅长把简单动作变得不简单。",
        repeatable = false,
    },
    Item {
        id = "lifting_straps", name = "拉力带", shopType = "self_help",
        category = "TRAINING", poolType = "permanent", price = 320,
        effectText = "拉类训练精力消耗 -2",
        description = "握不住的重量，现在可以暂时不讲道理。",
        repeatable = false,
    },
    Item {
        id = "wrist_wraps", name = "训练护腕", shopType = "self_help",
        category = "TRAINING", poolType = "permanent", price = 380,
        effectText = "上肢训练受伤概率 -6%",
        description = "手腕被保护了，重量依然没有变轻。",
        repeatable = false,
    },
    Item {
        id = "basic_knee_sleeves", name = "基础护膝", shopType = "self_help",
        category = "TRAINING", poolType = "permanent", price = 680,
        effectText = "膝部风险 -8%",
        description = "蹲下时更有安全感，站起来还是要靠自己。",
        repeatable = false,
    },

    ---------------------------------------------------------------------------
    -- 身体自救商店｜常驻身体维护
    ---------------------------------------------------------------------------
    Item {
        id = "foam_roller", name = "泡沫轴", shopType = "self_help",
        category = "MAINTENANCE", poolType = "permanent", price = 280,
        effectText = "每月可主动降低压力 3",
        description = "痛苦被重新命名为放松。",
        repeatable = false,
    },
    Item {
        id = "massage_ball", name = "按摩球", shopType = "self_help",
        category = "MAINTENANCE", poolType = "permanent", price = 160,
        effectText = "下肢异常持续时间有概率 -1 月",
        description = "滚到正确位置时，人会突然停止说话。",
        repeatable = true, maxOwned = 3, requiresAnomaly = true,
        requiredAnomalyParts = {
            knee = true, ankle = true, hip = true, leg = true, waist = true,
        },
        specialEffect = "massage_ball",
    },
    Item {
        id = "ice_pack", name = "冰敷袋", shopType = "self_help",
        category = "MAINTENANCE", poolType = "permanent", price = 220,
        effectText = "下一次急性伤病等级 -1",
        description = "哪里刚出事，就盖在哪里。",
        repeatable = true, maxOwned = 3, holdCharges = true,
        specialEffect = "ice_pack_charge",
    },
    Item {
        id = "heat_patch", name = "热敷贴", shopType = "self_help",
        category = "MAINTENANCE", poolType = "permanent", price = 150,
        effectText = "最严重身体异常持续时间 -1 月",
        description = "把身体投诉临时盖上一张温热的已读。",
        repeatable = true, maxOwned = 3, requiresAnomaly = true,
        specialEffect = "shorten_highest_anomaly",
    },
    Item {
        id = "sleep_mask", name = "遮光眼罩", shopType = "self_help",
        category = "MAINTENANCE", poolType = "permanent", price = 260,
        effectText = "休息月额外精力 +4",
        description = "世界消失以后，消息通知仍然存在。",
        repeatable = false,
    },
    Item {
        id = "ergonomic_pillow", name = "人体工学颈枕", shopType = "self_help",
        category = "MAINTENANCE", poolType = "permanent", price = 650,
        effectText = "坐班职业基础病恶化概率下降",
        description = "公司不会放过你，枕头准备试试。",
        repeatable = false,
    },

    ---------------------------------------------------------------------------
    -- 身体自救商店｜普通随机训练装备
    ---------------------------------------------------------------------------
    Item {
        id = "returned_weightlifting_shoes", name = "被退货的举重鞋",
        shopType = "self_help", category = "TRAINING", poolType = "random",
        price = 360, effectText = "力量训练精力消耗 -1",
        description = "鞋底很硬，上一位主人退货的理由写着人生方向不符。",
        repeatable = false, weight = 9,
    },
    Item {
        id = "secondhand_leather_belt", name = "二手牛皮腰带",
        shopType = "self_help", category = "TRAINING", poolType = "random",
        price = 420, effectText = "腰部风险 -5% / 重训收益 +2%",
        description = "皮面已经记住了另一个人的腹压。",
        repeatable = false, weight = 8,
    },
    Item {
        id = "overpadded_knee_sleeves", name = "过度加厚护膝",
        shopType = "self_help", category = "TRAINING", poolType = "random",
        price = 360, effectText = "膝部风险 -5%",
        description = "安全感很厚，膝盖弯起来需要提前预约。",
        repeatable = false, weight = 9,
    },
    Item {
        id = "unbranded_ankle_brace", name = "无牌护踝",
        shopType = "self_help", category = "TRAINING", poolType = "random",
        price = 180, effectText = "踝部风险 -5%",
        description = "没有品牌，左右脚也没有达成共识。",
        repeatable = false, weight = 10,
    },
    Item {
        id = "training_logbook", name = "训练日志本",
        shopType = "self_help", category = "TRAINING", poolType = "random",
        price = 120, effectText = "训练成长 +2%",
        description = "第一页写计划，后面几页负责记录计划如何改变。",
        repeatable = false, weight = 12,
    },
    Item {
        id = "coach_lost_stopwatch", name = "教练遗落的秒表",
        shopType = "self_help", category = "TRAINING", poolType = "random",
        price = 210, effectText = "耐力成长 +4%",
        description = "里面还存着一组没人承认做过的休息时间。",
        repeatable = false, weight = 9,
    },
    Item {
        id = "competition_leftover_chalk", name = "赛场剩余镁粉",
        shopType = "self_help", category = "TRAINING", poolType = "random",
        price = 90, effectText = "本月力量成长 +3%",
        description = "剩下的不多，足够让一双手看起来很有事情。",
        repeatable = true, maxOwned = 3, weight = 12,
        monthlyModifiers = { trainingStrengthGrowthMultiplier = 1.03 },
    },

    ---------------------------------------------------------------------------
    -- 身体自救商店｜普通随机身体维护
    ---------------------------------------------------------------------------
    Item {
        id = "sports_tape_bundle", name = "运动贴布组合装",
        shopType = "self_help", category = "MAINTENANCE", poolType = "random",
        price = 130, effectText = "最严重身体异常持续时间 -1 月",
        description = "颜色很多，医学意见只有一条：先贴上再说。",
        repeatable = true, maxOwned = 3, requiresAnomaly = true, weight = 12,
        specialEffect = "shorten_highest_anomaly",
    },
    Item {
        id = "one_time_physical_exam", name = "一次性体检套餐",
        shopType = "self_help", category = "MAINTENANCE", poolType = "random",
        price = 260, effectText = "健康 +3 / 压力 +1",
        description = "检查结果不会治病，但会把担心打印成两页。",
        repeatable = true, maxOwned = 3, weight = 7,
        effects = { StateDelta("liveState.health", 3), StateDelta("liveState.stress", 1) },
    },
    Item {
        id = "lost_and_found_towel", name = "健身房失物招领毛巾",
        shopType = "self_help", category = "MAINTENANCE", poolType = "random",
        price = 40, effectText = "压力 -3",
        description = "已经洗过。这个说明本身听起来很需要强调。",
        repeatable = true, maxOwned = 3, weight = 13,
        effects = { StateDelta("liveState.stress", -3) },
    },
    Item {
        id = "manual_free_massager", name = "没有说明书的按摩仪",
        shopType = "self_help", category = "MAINTENANCE", poolType = "random",
        price = 230, effectText = "压力 -5 / 小概率健康 -1",
        description = "按钮有六个，能确认用途的只有电源。",
        repeatable = true, maxOwned = 3, weight = 8,
        effects = { StateDelta("liveState.stress", -5) },
        specialEffect = "manual_free_massager",
    },
    Item {
        id = "slightly_cracked_foam_roller", name = "裂了一点的泡沫轴",
        shopType = "self_help", category = "MAINTENANCE", poolType = "random",
        price = 80, effectText = "压力 -3",
        description = "裂缝不影响滚动，只影响你对声音的信任。",
        repeatable = true, maxOwned = 3, weight = 12,
        effects = { StateDelta("liveState.stress", -3) },
    },
    Item {
        id = "suspicious_posture_brace", name = "可疑的矫姿背带",
        shopType = "self_help", category = "MAINTENANCE", poolType = "random",
        price = 190, effectText = "腰部风险 -3%",
        description = "穿上以后背挺直了，怀疑也跟着挺直了。",
        repeatable = false, weight = 9,
    },

    ---------------------------------------------------------------------------
    -- 自动贩卖机｜常驻商品
    ---------------------------------------------------------------------------
    Item {
        id = "mineral_water", name = "矿泉水", shopType = "vending",
        poolType = "permanent", price = 4, effectText = "精力 +2",
        description = "没什么用，但至少显得你来过。",
        effects = { StateDelta("liveState.energy", 2) },
    },
    Item {
        id = "electrolyte_drink", name = "电解质饮料", shopType = "vending",
        poolType = "permanent", price = 8, effectText = "精力 +5",
        description = "身体以为你很专业。",
        effects = { StateDelta("liveState.energy", 5) },
    },
    Item {
        id = "protein_bar", name = "蛋白棒", shopType = "vending",
        poolType = "permanent", price = 10, effectText = "健康 +3 / 压力 -1",
        description = "嚼起来像建筑材料。",
        effects = { StateDelta("liveState.health", 3), StateDelta("liveState.stress", -1) },
    },
    Item {
        id = "black_coffee", name = "黑咖啡", shopType = "vending",
        poolType = "permanent", price = 6, effectText = "精力 +4 / 压力 +1",
        description = "醒了，但事情也跟着醒了。",
        effects = { StateDelta("liveState.energy", 4), StateDelta("liveState.stress", 1) },
    },
    Item {
        id = "banana", name = "香蕉", shopType = "vending",
        poolType = "permanent", price = 5, effectText = "精力 +2 / 健康 +1",
        description = "不知道它是怎么被塞进机器里的。",
        effects = { StateDelta("liveState.energy", 2), StateDelta("liveState.health", 1) },
    },
    Item {
        id = "energy_gel", name = "能量胶", shopType = "vending",
        poolType = "permanent", price = 12,
        effectText = "下次耐力训练收益 +6% / 训练后精力 -2",
        description = "像在吞咽一段高浓度意志。",
        monthlyFlag = "energyGel",
    },

    ---------------------------------------------------------------------------
    -- 自动贩卖机｜普通随机商品
    ---------------------------------------------------------------------------
    Item {
        id = "canned_cold_brew", name = "罐装冷萃", shopType = "vending",
        poolType = "random", price = 9, effectText = "精力 +6 / 压力 +2",
        description = "冰得很具体，清醒得不负责任。",
        effects = { StateDelta("liveState.energy", 6), StateDelta("liveState.stress", 2) },
    },
    Item {
        id = "zero_calorie_jelly", name = "零卡果冻", shopType = "vending",
        poolType = "random", price = 6, effectText = "压力 -2",
        description = "嘴获得了甜味，身体没有收到会议邀请。",
        effects = { StateDelta("liveState.stress", -2) },
    },
    Item {
        id = "sea_salt_rice_ball", name = "海盐饭团", shopType = "vending",
        poolType = "random", price = 9, effectText = "精力 +4 / 健康 +1",
        description = "饭团从货道掉下来时，尊严也跟着扁了一点。",
        effects = { StateDelta("liveState.energy", 4), StateDelta("liveState.health", 1) },
    },
    Item {
        id = "instant_oat_cup", name = "即食燕麦杯", shopType = "vending",
        poolType = "random", price = 11, effectText = "精力 +3 / 健康 +2",
        description = "需要热水。机器只负责把问题交给你。",
        effects = { StateDelta("liveState.energy", 3), StateDelta("liveState.health", 2) },
    },
    Item {
        id = "high_protein_chips", name = "高蛋白薯片", shopType = "vending",
        poolType = "random", price = 12, effectText = "健康 +2 / 压力 +1",
        description = "营养成分很努力，口感选择了休息。",
        effects = { StateDelta("liveState.health", 2), StateDelta("liveState.stress", 1) },
    },
    Item {
        id = "mystery_flavor_protein_drink", name = "神秘口味蛋白饮",
        shopType = "vending", poolType = "random", price = 13,
        effectText = "健康 +2 / 精力 +2",
        description = "配料表写得很清楚，口味仍然没有答案。",
        effects = { StateDelta("liveState.health", 2), StateDelta("liveState.energy", 2) },
    },
    Item {
        id = "dented_energy_drink", name = "凹罐能量饮料", shopType = "vending",
        poolType = "random", price = 7, effectText = "精力 +7 / 健康 -1 / 压力 +2",
        description = "罐子受过伤，里面的内容决定继续上班。",
        effects = {
            StateDelta("liveState.energy", 7), StateDelta("liveState.health", -1),
            StateDelta("liveState.stress", 2),
        },
    },
    Item {
        id = "sports_gummies", name = "运动软糖", shopType = "vending",
        poolType = "random", price = 8, effectText = "精力 +4",
        description = "看起来像奖励，实际属于补给。",
        effects = { StateDelta("liveState.energy", 4) },
    },
    Item {
        id = "salt_tablets", name = "盐丸", shopType = "vending",
        poolType = "random", price = 7, effectText = "精力 +3 / 健康 +1",
        description = "吞下去以后，水突然有了工作安排。",
        effects = { StateDelta("liveState.energy", 3), StateDelta("liveState.health", 1) },
    },
    Item {
        id = "liquid_chalk_sachet", name = "液体镁粉小袋", shopType = "vending",
        poolType = "random", price = 8, effectText = "本月力量成长 +2%",
        description = "打开以后，手和口袋都获得了永久证词。",
        monthlyModifiers = { trainingStrengthGrowthMultiplier = 1.02 },
    },
    Item {
        id = "meal_replacement_shake", name = "代餐奶昔", shopType = "vending",
        poolType = "random", price = 14, effectText = "精力 +3 / 健康 +3",
        description = "一顿饭被压缩成了几口需要摇匀的意见。",
        effects = { StateDelta("liveState.energy", 3), StateDelta("liveState.health", 3) },
    },
    Item {
        id = "tuna_can", name = "金枪鱼罐头", shopType = "vending",
        poolType = "random", price = 12, effectText = "健康 +4 / 压力 +1",
        description = "机器里没有开罐器。它对售后保持沉默。",
        effects = { StateDelta("liveState.health", 4), StateDelta("liveState.stress", 1) },
    },
    Item {
        id = "very_sour_vitamin_drink", name = "超酸维生素饮料",
        shopType = "vending", poolType = "random", price = 8,
        effectText = "健康 +2 / 压力 +2",
        description = "第一口负责维生素，后面几口负责反省。",
        effects = { StateDelta("liveState.health", 2), StateDelta("liveState.stress", 2) },
    },
    Item {
        id = "high_fiber_biscuits", name = "高纤维饼干", shopType = "vending",
        poolType = "random", price = 7, effectText = "健康 +2 / 压力 -1",
        description = "干得很稳定，吃完以后水的地位明显上升。",
        effects = { StateDelta("liveState.health", 2), StateDelta("liveState.stress", -1) },
    },
    Item {
        id = "half_energy_bar", name = "半根能量棒", shopType = "vending",
        poolType = "random", price = 3, effectText = "精力 +2",
        description = "另一半去向不明，包装对此没有解释。",
        effects = { StateDelta("liveState.energy", 2) },
    },
    Item {
        id = "limited_packaging_water", name = "限量包装普通水",
        shopType = "vending", poolType = "random", price = 6,
        effectText = "精力 +2", description = "水没有限量，包装替它完成了营销。",
        effects = { StateDelta("liveState.energy", 2) },
    },

    ---------------------------------------------------------------------------
    -- NPC 彩蛋商品（与普通商品共用卡片，不展示来源标签）
    ---------------------------------------------------------------------------
    Item {
        id = "npc_kunkun_tight_vest", name = "过紧训练背心",
        shopType = "self_help", category = "TRAINING", poolType = "npc",
        price = 320, effectText = "力量训练收益 +2%",
        description = "标签上的尺码，被人用黑笔涂掉了。",
        repeatable = false,
        unlockCondition = { npcId = "kun_kun", relationStage = "KNOWN" },
    },
    Item {
        id = "npc_laiwei_accounting_wraps", name = "账面护腕",
        shopType = "self_help", category = "TRAINING", poolType = "npc",
        price = 260, effectText = "训练总结偶尔显示账面重量 +10kg，实际收益不变",
        description = "戴上它以后，你开始使用“差不多”这个单位。",
        repeatable = false,
        unlockCondition = { eventId = "levi_vest" },
    },
    Item {
        id = "npc_tangbo_large_bottle", name = "巨型渐变水壶",
        shopType = "self_help", category = "TRAINING", poolType = "npc",
        price = 180, effectText = "每月首次训练精力 +1",
        description = "容量很大。真正喝进去的部分很少。",
        repeatable = false,
        unlockCondition = { npcId = "tang_bo", relationStage = "KNOWN" },
    },
    Item {
        id = "npc_lusi_bitter_coffee", name = "异常苦的黑咖啡",
        shopType = "vending", poolType = "npc", price = 7,
        effectText = "精力 +4 / 压力 +2",
        description = "杯身上印着：今天也没有必要开心。",
        effects = { StateDelta("liveState.energy", 4), StateDelta("liveState.stress", 2) },
        repeatable = true,
        unlockCondition = { npcId = "lu_si", relationStage = "KNOWN" },
    },
    Item {
        id = "npc_haotiantian_fairy_water", name = "仙女补给水",
        shopType = "vending", poolType = "npc", price = 6,
        effectText = "精力 +2 / 压力 -1",
        description = "普通矿泉水。瓶盖上贴了一颗歪掉的钻。",
        effects = { StateDelta("liveState.energy", 2), StateDelta("liveState.stress", -1) },
        repeatable = true,
        unlockCondition = { npcId = "hao_tiantian", relationStage = "FRIEND" },
    },
    Item {
        id = "npc_zhoukaidan_trial_coupon", name = "十二节私教体验券",
        shopType = "self_help", category = "TRAINING", poolType = "npc",
        price = 0, effectText = "领取后立即排入一次私教推销事件",
        description = "体验券共十二节。体验部分只有第一节。",
        repeatable = false, buttonText = "免费领取",
        specialEffect = "zhou_trial_coupon",
        unlockCondition = { eventId = "zhou_intro" },
    },
    Item {
        id = "npc_aruo_loose_powder", name = "写着“若”的散装粉",
        shopType = "vending", poolType = "npc", price = 15,
        effectText = "精力 +5 / 压力 -3 / 健康 -2",
        description = "包装袋上只写了一个若字。",
        effects = {
            StateDelta("liveState.energy", 5), StateDelta("liveState.stress", -3),
            StateDelta("liveState.health", -2),
        },
        repeatable = true,
        unlockCondition = { npcId = "a_ruo", relationStage = "KNOWN" },
    },
    Item {
        id = "high_purity_mystery_drug", name = "高纯度神秘药物",
        shopType = "vending", poolType = "npc", price = 80,
        effectText = "健康 -60 / 压力 -60 / 精力 +60 / 三个月高纯度增幅",
        description = "纯度高得可以听见肝脏关门。每局最多使用两次。",
        repeatable = true, maxOwned = 2, incompatibleTags = { "drug" },
        unlockCondition = {
            npcId = "a_ruo", eventId = "aruo_pure_vending",
            flag = "hiddenVendingUnlocked",
        },
        effects = {
            StateDelta("liveState.health", -60), StateDelta("liveState.stress", -60),
            StateDelta("liveState.energy", 60),
        },
    },
}

local function Index(items)
    local result = {}
    for _, item in ipairs(items) do result[item.id] = item end
    return result
end

local function Filter(items, shopType)
    local result = {}
    for _, item in ipairs(items) do
        if item.shopType == shopType then table.insert(result, item) end
    end
    return result
end

EconomyData.ById = Index(EconomyData.ShopItems)
EconomyData.VendingItems = Filter(EconomyData.ShopItems, "vending")
EconomyData.StoreItems = Filter(EconomyData.ShopItems, "self_help")
EconomyData.VendingById = Index(EconomyData.VendingItems)
EconomyData.StoreById = Index(EconomyData.StoreItems)

-- Old saves and old purchase records keep resolving after the renamed catalogue
-- is loaded. These aliases never enter the new monthly draw pools.
EconomyData.VendingById.water = EconomyData.VendingById.mineral_water
EconomyData.VendingById.electrolyte = EconomyData.VendingById.electrolyte_drink

local legacyStoreItems = {
    shaker = Item {
        id = "shaker", name = "摇摇杯", shopType = "self_help", category = "TRAINING",
        poolType = "legacy", price = 250, effectText = "旧版蛋白奶昔价格 -2",
        description = "已从新货架下架。", repeatable = false,
    },
    ancestral_massage_gun = Item {
        id = "ancestral_massage_gun", name = "祖传筋膜枪", shopType = "self_help",
        category = "MAINTENANCE", poolType = "legacy", price = 850,
        effectText = "每月可主动降低压力 5", description = "已从新货架下架。",
        repeatable = false,
    },
}
for id, item in pairs(legacyStoreItems) do EconomyData.StoreById[id] = item end
EconomyData.StoreById.lifting_belt = EconomyData.StoreById.training_belt
EconomyData.StoreById.knee_sleeves = EconomyData.StoreById.basic_knee_sleeves
EconomyData.StoreById.ergonomic_neck_pillow = EconomyData.StoreById.ergonomic_pillow

return EconomyData
