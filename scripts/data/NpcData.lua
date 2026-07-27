local NpcData = {}

NpcData.Order = {
    "tang_bo", "levi", "lu_si", "hao_tiantian", "kun_kun", "a_ruo", "zhou_kai_dan",
}

local GENERIC_STAGES = {
    { id = "FAMILIAR_FACE", minTrust = -100, label = "眼熟" },
    { id = "ACQUAINTED", minTrust = 25, minInteractions = 2, label = "熟悉" },
    { id = "TRUSTED", minTrust = 55, minInteractions = 4, label = "信任" },
    { id = "BEST_FRIEND", minTrust = 100, minInteractions = 6, label = "挚友" },
}

NpcData.Npcs = {
    kun_kun = {
        id = "kun_kun", name = "昆坤", number = "NPC-002", avatarText = "昆",
        gender = "male", genderLabel = "男",
        identity = "健身自媒体博主", subtitle = "冷面、精瘦、数据正确",
        schedule = "常在健身房录像，出现时间相当规律",
        description = "常年体脂低于 10% 的健身自媒体博主。相信努力、重复和数据，害怕停止进步。",
        shortDescription = "冷面精瘦的健身博主，食物没味道，训练录像有剪辑。",
        defaultStateText = "正在调整手机支架，今天据说不是拍脸。",
        unknownDescription = "莱维声称和他很熟，但对方似乎没有同步这段关系。",
        category = "gym", relationshipType = "unlocked",
        romanceAvailable = true, friendshipAvailable = true,
        personalityTags = { "冷面小帅", "数据饮食", "努力人设", "害怕停滞", "健身博主" },
        catchphrases = { "数据是对的。", "观众只需要结果。", "光线好。" },
        profileFields = {
            age = { value = "27 岁", requiredAwareness = "INTRODUCED" },
            occupation = { value = "健身自媒体博主", requiredAwareness = "INTRODUCED" },
            schedule = { value = "健身房固定录像", requiredAwareness = "FAMILIAR" },
            trainingIdentity = { value = "低体脂、数据化增肌", requiredAwareness = "TRUSTED" },
        },
        homeLocations = { "gym", "commercial_gym" },
        relationshipStages = {
            { id = "STRANGER", minTrust = -100, label = "陌生人" },
            { id = "ACQUAINTED", minTrust = 15, minInteractions = 3, label = "认识" },
            { id = "FAMILIAR", minTrust = 35, minInteractions = 7, label = "熟人" },
            { id = "CLOSE", minTrust = 55, minInteractions = 11, label = "人设之外" },
            { id = "LOVER", minTrust = 60, requiredRelationshipResult = "LOVER", label = "恋人" },
            { id = "BEST_FRIEND", minTrust = 60, requiredRelationshipResult = "BEST_FRIEND", label = "挚友" },
        },
        eventPools = { intro = {}, common = {}, story = {}, cross = {}, deep = {}, final = {} },
        endingComments = {
            { id = "kunkun_health_zero", endReasons = { health_zero_continue_training = true }, text = "数据记录到最后一行。身体没有继续配合。", weight = 10 },
            { id = "kunkun_high_workout", minWorkoutCount = 80, text = "训练量是对的。只是身体不再接受这个答案。", weight = 8 },
            { id = "kunkun_low_relation", maxRelationship = 30, text = "{subject}偶尔出现在我的视频里。后来剪掉了。会破坏画面的自律感。", weight = 5 },
        },
    },
    tang_bo = {
        id = "tang_bo", name = "唐薄", number = "NPC-003", avatarText = "薄",
        gender = "female", genderLabel = "女",
        identity = "事业编制", subtitle = "稳定地练不出东西", schedule = "工作日下班后",
        description = "三大项总和常年稳定在 60kg，训练的三分之一用于确认镜子有没有正常工作。",
        shortDescription = "三大项总和 60kg，拍照时的核心比训练时稳定。",
        defaultStateText = "刚发完“今天又练了”，图片里依然看不出练了什么。",
        unknownDescription = "似乎是莱维特别在意的一个观众。",
        category = "gym", relationshipType = "unlocked",
        romanceAvailable = true, friendshipAvailable = true,
        personalityTags = { "拍照算有氧", "薄肌信徒", "编制内自律", "98% 男粉", "恐惧练壮" },
        catchphrases = { "今天又练了。", "我不想练壮。", "这张腰太粗。" },
        profileFields = {
            publicIdentity = { value = "事业编制 / 健身账号博主", requiredAwareness = "INTRODUCED" },
            schedule = { value = "工作日下班后", requiredAwareness = "FAMILIAR" },
            trainingIdentity = { value = "三大项总和常年 60kg", requiredAwareness = "TRUSTED" },
        },
        homeLocations = { "gym", "commercial_gym" },
        relationshipStages = {
            { id = "FAMILIAR_FACE", minTrust = -100, label = "眼熟" },
            { id = "ACQUAINTED", minTrust = 15, minInteractions = 3, label = "认识" },
            { id = "TRUSTED", minTrust = 35, minInteractions = 7, label = "熟人" },
            { id = "CLOSE", minTrust = 55, minInteractions = 11, label = "朋友" },
            { id = "MUTUAL_LIKES", minTrust = 60, requiredRelationshipResult = "MUTUAL_LIKES", label = "互赞之交" },
            { id = "LOVER", minTrust = 60, requiredRelationshipResult = "LOVER", label = "恋人" },
            { id = "BEST_FRIEND", minTrust = 60, requiredRelationshipResult = "BEST_FRIEND", label = "挚友" },
        },
        eventPools = { intro = {}, common = {}, story = {}, cross = {}, deep = {}, final = {} },
        endingComments = {
            { id = "tang_last_angle", endReasons = { health_zero_continue_training = true }, text = "{subject}最后一组练得不太好看。可惜这次不能删掉重拍。", weight = 10 },
            { id = "tang_high_workout", minWorkoutCount = 80, text = "训练次数挺好看的，结局角度不太行。", weight = 8 },
            { id = "tang_fallback", text = "{subject}总说数据不重要。现在系统把数据全留下了。", weight = 6 },
        },
    },
    levi = {
        id = "levi", name = "莱维", displayName = "莱维", number = "NPC-004", avatarText = "莱",
        identity = "健身房常客", subtitle = "胸有大志，腿无下文", schedule = "随训练月份出现",
        description = "胸有大志，腿无下文。实际推七十，开口就是九十。",
        shortDescription = "胸有大志，腿无下文。实际推七十，开口就是九十。",
        defaultStateText = "正在确认整个力量区有没有注意到他。",
        realName = "嘉豪", realNameHidden = true,
        category = "gym", relationshipType = "unlocked",
        romanceAvailable = true, friendshipAvailable = true,
        personalityTags = {
            "纸包鸡", "胸部信徒", "重量播报员", "水平膨胀", "腿日逃犯",
            "渴望关注", "小美雷达", "热心", "嘴硬",
        },
        catchphrases = {
            "莱维！莱维！莱维！", "尽吾志而不可以至，无悔也！",
            "刚才那组状态一般。", "我不是在看点赞，我在监测平台流量。",
        },
        homeLocations = { "gym", "commercial_gym" },
        relationshipStages = {
            { id = "STRANGER", minTrust = -100, label = "陌生人" },
            { id = "FAMILIAR", minTrust = 20, label = "眼熟" },
            { id = "ACQUAINTANCE", minTrust = 40, label = "熟人",
                stateText = "他练胸时像在竞选。练腿时像在请病假。" },
            { id = "CLOSE", minTrust = 60, label = "亲近" },
            { id = "PAST_REVEALED", minTrust = 75, requiredEvents = { "levi_past_name" }, label = "揭露过往" },
            { id = "LOVER", minTrust = 80, requiredRelationshipResult = "LOVER", label = "恋人" },
            { id = "BEST_FRIEND", minTrust = 80, requiredRelationshipResult = "BEST_FRIEND", label = "挚友" },
        },
        eventPools = { intro = {}, common = {}, story = {}, cross = {}, deep = {}, final = {} },
        endingComments = {
            { id = "levi_knew_it", text = "我当时就看出{subject}状态不对。只是当时没说。", weight = 10 },
            { id = "levi_health_zero", endReasons = { health_zero_continue_training = true }, text = "健康归零其实也能练，前提是……算了，{subject}已经试过了。", weight = 8 },
            { id = "levi_low_relation", maxRelationship = 30, text = "{subject}动作其实有问题。我本来准备下次讲。", weight = 5 },
        },
    },
    lu_si = {
        id = "lu_si", name = "露斯", number = "NPC-007", avatarText = "露",
        gender = "female", genderLabel = "女",
        identity = "互联网 UI 设计师", subtitle = "短发，纸包鸡，工作话题易燃",
        schedule = "前期常在健身房，后期主要出现在网球场",
        description = "白天根据产品意见修改页面，晚上曾经根据镜子意见修改自己。嘴毒，脾气火爆，后来开始把身体真正用在生活里。",
        shortDescription = "互联网 UI 设计师，短发纸包鸡，嘴比社交礼仪先到现场。",
        defaultStateText = "第一次见面时，她已经替你完成了立场判断。",
        category = "gym", relationshipType = "unlocked",
        romanceAvailable = true, friendshipAvailable = true,
        personalityTags = { "短发", "纸包鸡", "嘴毒", "产品易燃", "网球搭档", "身体主权" },
        profileFields = {
            publicIdentity = { value = "互联网 UI 设计师", requiredAwareness = "INTRODUCED" },
            schedule = { value = "健身房 / 网球场", requiredAwareness = "FAMILIAR" },
            trainingIdentity = { value = "健美三分化转网球专项", requiredAwareness = "TRUSTED" },
        },
        homeLocations = { "gym", "commercial_gym", "tennis_court" },
        relationshipStages = {
            { id = "STRANGER", minTrust = -100, label = "陌生人" },
            { id = "ACQUAINTED", minTrust = 15, minInteractions = 3, label = "认识的人" },
            { id = "FAMILIAR", minTrust = 35, minInteractions = 7, label = "熟人" },
            { id = "FRIEND", minTrust = 55, minInteractions = 11, label = "朋友" },
            { id = "CLOSE", minTrust = 75, minInteractions = 15, label = "亲密" },
            { id = "LOVER", minTrust = 80, requiredRelationshipResult = "LOVER", label = "恋人" },
            { id = "BEST_FRIEND", minTrust = 80, requiredRelationshipResult = "BEST_FRIEND", label = "挚友" },
        },
        eventPools = { intro = {}, common = {}, story = {}, cross = {}, deep = {}, final = {} },
        endingComments = {
            { id = "lusi_fallback", text = "我早就觉得{subject}这个人会把日子过成事故复盘。", weight = 6 },
        },
    },
    hao_tiantian = {
        id = "hao_tiantian", name = "浩天天", number = "NPC-008", avatarText = "浩",
        gender = "male", genderLabel = "男",
        identity = "大学生", subtitle = "启动很慢的留学预备仙女",
        schedule = "前期跟露斯去网球场，熟悉后也会出现在健身房",
        description = "露斯的弟弟。初见安静礼貌，熟悉后会突然尖叫、自言自语，并认真替所有人拍照。",
        shortDescription = "露斯的弟弟，身体不太听话，情绪加载完成后音量很足。",
        defaultStateText = "站在露斯旁边，正在安静研究球拍。",
        unknownDescription = "露斯带来的陌生男生，四肢似乎还没有连接完成。",
        category = "life", relationshipType = "unlocked",
        romanceAvailable = false, friendshipAvailable = true,
        personalityTags = { "露斯的弟弟", "仙女摄影师", "启动较慢", "史诗级练腿", "准备留学" },
        catchphrases = { "天啊，仙女！", "我完全名媛啊。", "今天史诗级练腿。" },
        profileFields = {
            publicIdentity = { value = "大学生 / 露斯的弟弟", requiredAwareness = "INTRODUCED" },
            schedule = { value = "网球场 / 健身房", requiredAwareness = "FAMILIAR" },
            trainingIdentity = { value = "网球协调测试转固定器械训练", requiredAwareness = "TRUSTED" },
        },
        homeLocations = { "tennis_court" },
        relationshipStages = {
            { id = "STRANGER", minTrust = -100, label = "陌生人" },
            { id = "ACQUAINTED", minTrust = 12, minInteractions = 3, label = "认识的人" },
            { id = "FAMILIAR", minTrust = 30, minInteractions = 7, label = "熟人" },
            { id = "FRIEND", minTrust = 50, minInteractions = 12, label = "朋友" },
            { id = "CLOSE", minTrust = 70, minInteractions = 18, label = "远程仙女" },
            { id = "BEST_FRIEND", minTrust = 80, requiredRelationshipResult = "BEST_FRIEND", label = "挚友" },
        },
        eventPools = { intro = {}, common = {}, story = {}, cross = {}, deep = {}, final = {} },
        endingComments = {
            { id = "hao_fallback", text = "仙女，你怎么把人生练成机场行李超重了。", weight = 6 },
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
