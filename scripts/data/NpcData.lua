local NpcData = {}

NpcData.Order = {
    "lin_wen", "tang_bo", "jiahao_laiwei", "kun_kun", "a_ruo", "zhou_kai_dan",
}

local LIN_WEN_STAGES = {
    { id = "FAMILIAR_FACE", minTrust = -100, label = "眼熟" },
    {
        id = "ACQUAINTED", minTrust = 25, minInteractions = 2, label = "熟悉",
        stateText = "她开始主动询问你的训练安排。",
    },
    {
        id = "TRUSTED", minTrust = 55, minInteractions = 4,
        requiredEvents = { "lin_wen_record" }, label = "信任",
        stateText = "你已经知道她保持过三项全国纪录。",
    },
    {
        id = "BEST_FRIEND", minTrust = 100, minInteractions = 6,
        requiredEvents = { "lin_wen_key" }, requiredRelationshipResult = "挚友", label = "挚友",
        stateText = "她把比赛装备柜的备用钥匙交给了你。",
    },
}

local GENERIC_STAGES = {
    { id = "FAMILIAR_FACE", minTrust = -100, label = "眼熟" },
    { id = "ACQUAINTED", minTrust = 25, minInteractions = 2, label = "熟悉" },
    { id = "TRUSTED", minTrust = 55, minInteractions = 4, label = "信任" },
    { id = "BEST_FRIEND", minTrust = 100, minInteractions = 6, label = "挚友" },
}

NpcData.Npcs = {
    lin_wen = {
        id = "lin_wen",
        name = "林稳",
        number = "NPC-001",
        avatarText = "林",
        identity = "61 岁，退休物理教师",
        subtitle = "退休物理老师 / 长期训练者",
        description = "经常独自训练的年长女性。",
        unknownDescription = "一位训练时间很固定的年长女性",
        seenDescription = "你似乎见过她几次，她总在检查最小的杠铃片",
        defaultStateText = "她总是先热身很久，再轻轻拍三下杠铃。",
        schedule = "周二、周五",
        homeLocations = { "gym", "commercial_gym", "strength_gym" },
        relationshipStages = LIN_WEN_STAGES,
        profileFields = {
            publicIdentity = {
                value = "健身房常客", requiredAwareness = "INTRODUCED",
            },
            trainingIdentity = {
                value = "似乎长期进行力量训练", requiredAwareness = "FAMILIAR",
            },
            schedule = {
                value = "周二、周五附近", requiredAwareness = "FAMILIAR",
            },
            age = {
                value = "61 岁", requiredStage = "TRUSTED",
            },
            occupation = {
                value = "退休物理教师", requiredEvent = "lin_wen_record",
            },
            competition = {
                value = "过去参加过正式力量举比赛", requiredEvent = "lin_wen_record",
            },
            record = {
                value = "曾保持对应级别全国纪录", requiredFlag = "revealedRecord",
            },
        },
        eventPools = {
            intro = { "linwen_intro_small_plate" }, common = {}, story = {
                "lin_wen_small_plate", "lin_wen_commands", "lin_wen_heavy_set",
                "lin_wen_record", "lin_wen_last_meet", "lin_wen_key",
            }, cross = {}, deep = {}, final = {},
        },
        endingComments = {
            { id = "lin_stubborn", text = "训练可以停，嘴硬不会停。{subject}两个都没停。", weight = 10 },
            {
                id = "lin_health_zero", endReasons = { health_zero_continue_training = true },
                text = "身体早就告诉{subject}答案了。{subject}只是一直在改题目。", weight = 8,
            },
            {
                id = "lin_high_relation", minRelationship = 70,
                text = "{subject}不是不知道该停。{subject}只是不想承认这次必须停。", weight = 7,
            },
        },
    },
    kun_kun = {
        id = "kun_kun", name = "昆坤", number = "NPC-002", avatarText = "昆",
        identity = "健身房常客", subtitle = "健身小帅", schedule = "出现时间不固定",
        description = "资料尚未完整归档。", defaultStateText = "最近没有新的观察记录。",
        homeLocations = { "gym", "commercial_gym" }, relationshipStages = GENERIC_STAGES,
        eventPools = { intro = {}, common = {}, story = {}, cross = {}, deep = {}, final = {} },
        endingComments = {
            { id = "kunkun_health_zero", endReasons = { health_zero_continue_training = true }, text = "{subject}每次都说今天随便练练，结果把自己练没了。", weight = 10 },
            { id = "kunkun_high_workout", minWorkoutCount = 80, text = "{subject}办卡的时候我以为最多来两个月。现在看，是我低估{subject}了，也高估身体了。", weight = 8 },
            { id = "kunkun_low_relation", maxRelationship = 30, text = "我和{subject}也不算很熟。主要是每次来都一副今天要狠狠干的样子。", weight = 5 },
        },
    },
    tang_bo = {
        id = "tang_bo", name = "唐薄", number = "NPC-003", avatarText = "薄",
        identity = "健身内容创作者", subtitle = "健身账号博主", schedule = "尚未登记",
        description = "资料尚未完整归档。", defaultStateText = "最近没有新的观察记录。",
        homeLocations = {}, relationshipStages = GENERIC_STAGES,
        eventPools = { intro = {}, common = {}, story = {}, cross = {}, deep = {}, final = {} },
        endingComments = {
            { id = "tang_last_angle", endReasons = { health_zero_continue_training = true }, text = "{subject}最后一组练得不太好看。可惜这次不能删掉重拍。", weight = 10 },
            { id = "tang_high_workout", minWorkoutCount = 80, text = "训练次数挺好看的，结局角度不太行。", weight = 8 },
            { id = "tang_fallback", text = "{subject}总说数据不重要。现在系统把数据全留下了。", weight = 6 },
        },
    },
    jiahao_laiwei = {
        id = "jiahao_laiwei", name = "嘉豪莱维", number = "NPC-004", avatarText = "豪",
        identity = "健身房常客", subtitle = "健身房装哥", schedule = "尚未登记",
        description = "资料尚未完整归档。", defaultStateText = "最近没有新的观察记录。",
        homeLocations = {}, relationshipStages = GENERIC_STAGES,
        eventPools = { intro = {}, common = {}, story = {}, cross = {}, deep = {}, final = {} },
        endingComments = {
            { id = "jiahao_knew_it", text = "我当时就看出{subject}状态不对。只是当时没说。", weight = 10 },
            { id = "jiahao_health_zero", endReasons = { health_zero_continue_training = true }, text = "健康归零其实也能练，前提是……算了，{subject}已经试过了。", weight = 8 },
            { id = "jiahao_low_relation", maxRelationship = 30, text = "{subject}动作其实有问题。我本来准备下次讲。", weight = 5 },
        },
    },
    zhou_kai_dan = {
        id = "zhou_kai_dan", name = "周开单", number = "NPC-005", avatarText = "周",
        identity = "健身房销售", subtitle = "私教销售", schedule = "尚未登记",
        description = "资料尚未完整归档。", defaultStateText = "最近没有新的观察记录。",
        homeLocations = {}, relationshipStages = GENERIC_STAGES,
        eventPools = { intro = {}, common = {}, story = {}, cross = {}, deep = {}, final = {} },
        endingComments = {
            { id = "zhou_card", text = "我早说过，年卡不是复活币。{subject}不听。", weight = 10 },
            { id = "zhou_refund", endReasons = { health_zero_continue_training = true }, text = "人没了可以理解，卡是不退的。合同上写得很清楚。", weight = 8 },
            { id = "zhou_high_workout", minWorkoutCount = 80, text = "这张年卡确实练回本了。就是{subject}没回来。", weight = 8 },
        },
    },
    a_ruo = {
        id = "a_ruo", name = "阿若", number = "NPC-006", avatarText = "若",
        identity = "健身房常客", subtitle = "健美怪人", schedule = "尚未登记",
        description = "资料尚未完整归档。", defaultStateText = "最近没有新的观察记录。",
        homeLocations = {}, relationshipStages = GENERIC_STAGES,
        eventPools = { intro = {}, common = {}, story = {}, cross = {}, deep = {}, final = {} },
        endingComments = {
            { id = "aruo_health_bar", text = "太屌利了……{subject}把健康条打穿了，这操作很超前。", weight = 10 },
            { id = "aruo_anomaly", hasAnomaly = true, text = "身体出问题不能硬顶，要科学。像我这样。等一下，我刚才说到哪了？", weight = 8 },
            { id = "aruo_continue", lastChoiceType = "TRAIN", text = "{subject}最后还去训练了。太狠了。狠得有点不在了。", weight = 8 },
        },
    },
}

function NpcData.Get(npcId)
    return NpcData.Npcs[npcId]
end

function NpcData.StageLabel(npcId, stageId)
    local npc = NpcData.Get(npcId)
    for _, stage in ipairs(npc and npc.relationshipStages or {}) do
        if stage.id == stageId then return stage.label end
    end
    return "眼熟"
end

return NpcData
