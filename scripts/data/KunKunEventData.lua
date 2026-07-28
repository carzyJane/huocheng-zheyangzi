local NPC_ID = "kun_kun"
local LEVI_ID = "levi"
local A_RUO_ID = "a_ruo"

local function Effects(relation, options)
    options = options or {}
    local effects = { { type = "ADD_RELATION", npcId = NPC_ID, value = relation or 0 } }
    if options.affinity then
        table.insert(effects, {
            type = "ADD_NPC_AFFINITY", npcId = NPC_ID,
            key = options.affinity[1], value = options.affinity[2],
        })
    end
    if options.stateDelta then
        table.insert(effects, {
            type = "STATE_DELTA", target = "liveState." .. options.stateDelta[1],
            delta = options.stateDelta[2],
        })
    end
    for _, effect in ipairs(options.extra or {}) do table.insert(effects, effect) end
    return effects
end

local function Choice(id, text, feedback, relation, options)
    options = options or {}
    return {
        id = id, text = text,
        resultText = {
            "昆坤关系 " .. ((relation or 0) >= 0 and "+" or "") .. tostring(relation or 0),
            feedback,
        },
        effects = Effects(relation, options),
        relationshipRoute = options.relationshipRoute,
        consequenceHint = options.consequenceHint,
        deferEventCompletion = options.deferEventCompletion,
        blockedByActiveBuffCategory = options.blockedByActiveBuffCategory,
        blockedText = options.blockedText,
        blockedNpcText = options.blockedNpcText,
        resultTextByRelationshipResult = options.resultTextByRelationshipResult,
    }
end

local function IntroChoice(id, text, feedback, kunRelation, leviRelation)
    return {
        id = id, text = text,
        resultText = { "解锁人物：昆坤", feedback },
        effects = {
            { type = "ADD_RELATION", npcId = NPC_ID, value = kunRelation or 0 },
            { type = "ADD_RELATION", npcId = LEVI_ID, value = leviRelation or 0 },
        },
    }
end

local function Event(id, title, body, choices, options)
    options = options or {}
    return {
        id = id, title = title, body = body,
        category = "npc", source = "npc", eventCategory = "NPC_EVENT",
        eventNpcId = NPC_ID, eventBadge = "♟ 人物事件",
        handlingPriority = options.handlingPriority or "normal",
        type = options.type or "STORY",
        npcIds = options.npcIds or { NPC_ID },
        locationIds = options.locationIds or { "gym" },
        priority = options.priority or 70,
        occupiesMajorSlot = options.occupiesMajorSlot ~= false,
        earliestMonth = options.earliestMonth or 1,
        preferredMonth = options.preferredMonth or options.earliestMonth or 1,
        expireMonth = options.expireMonth or 2400,
        canDefer = true,
        storyStage = options.storyStage,
        conditions = options.conditions or {},
        revealedFlags = options.revealedFlags,
        awarenessReveals = options.awarenessReveals,
        ignoreLocationAvailability = options.ignoreLocationAvailability == true,
        relationshipNode = options.relationshipNode == true,
        relationshipNodeText = options.relationshipNodeText,
        bypassMidStageGate = options.bypassMidStageGate == true,
        repeatable = options.repeatable,
        choices = choices,
    }
end

local Events = {
    Event("kunkun_intro", "《我跟他很熟》", [[莱维指着远处正在录像的男人。
“昆坤。我们这一带比较有实力的。我跟他很熟。”

莱维朝他喊：“坤总！”
昆坤摘下一边耳机：“你是？”
莱维沉默半秒：“莱维。”
昆坤点点头：“哦。”
他显然还是不知道。]], {
        IntroChoice("kunkun_intro_familiar", "你们确实很熟", "莱维决定忽略你的语气。", 0, 1),
        IntroChoice("kunkun_intro_unknown", "他是不是不认识你？", "“网红认识的人多。”昆坤因此注意到了你。", 2, -1),
        IntroChoice("kunkun_intro_nod", "朝昆坤点头", "昆坤也点了一下头。初始印象：莱维旁边的人。", 4, 0),
    }, { type = "INTRO", priority = 95, occupiesMajorSlot = false,
        bypassMidStageGate = true,
        conditions = {
            introCompleted = false,
            requiredIntroducedNpcIds = { LEVI_ID },
            requiredUnintroducedNpcIds = { NPC_ID },
        } }),

    Event("kunkun_not_filming_face", "《今天不是拍脸》", [[昆坤正在调整手机支架。
紧身黑色上衣，美式前刺，灯光正好落在侧脸上。
你问他为什么一直整理头发。
“今天风大。”
这里没有风。]], {
        Choice("kunkun_face_handsome", "你还挺帅的", "“光线好。”", 5),
        Choice("kunkun_face_camera", "你很懂镜头", "昆坤没有否认。", 6),
        Choice("kunkun_face_angle", "帮他调整角度", "他看完录像：“可以。”这是目前最高级别的表扬。", 8),
    }, { storyStage = 1, conditions = { introCompleted = true,
        minMonthsSinceIntroduction = 1, requiredEvents = { "kunkun_intro" } } }),

    Event("kunkun_data_is_right", "《数据是对的》", [[昆坤在吃饭。鸡胸、米饭、西兰花，每一样都像没有经历过调味。
“每天都吃这个？”
“差不多。”
“好吃吗？”
昆坤低头看了一眼：“数据是对的。”]], {
        Choice("kunkun_food_taste", "你没有味觉吗", "“小时候应该有。”", 5),
        Choice("kunkun_food_try", "尝一口", "你开始理解猫为什么会离家出走。压力上升。", 7,
            { stateDelta = { "stress", 2 } }),
        Choice("kunkun_food_normal", "给他一口正常人的食物", "“脂肪有点高。”但他没有吐出来。", 7),
    }, { storyStage = 2, conditions = { minMonthsSinceIntroduction = 2,
        requiredEvents = { "kunkun_not_filming_face" } } }),

    Event("kunkun_unpublished_set", "《没有发出去的那一组》", [[昆坤今天失败了三次。他沉默地删除录像。
晚上，你刷到他的新视频，画面里只有成功的最后一组。
配文：努力不会背叛你。
你知道，今天努力背叛了他三次。]], {
        Choice("kunkun_video_like", "给视频点赞", "第二天，昆坤主动向你点头。", 5),
        Choice("kunkun_video_failure", "评论：失败的也可以发", "评论很快消失。你发现他的人设经过剪辑。", 6, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "edited_persona_revealed", value = true },
        } }),
        Choice("kunkun_video_ask", "当面问他为什么不发失败", "“观众只需要结果。”", 7, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "edited_persona_revealed", value = true },
        } }),
    }, { storyStage = 3, conditions = { minMonthsSinceIntroduction = 3,
        requiredEvents = { "kunkun_data_is_right" } } }),

    Event("kunkun_body_refuses_overtime", "《身体拒绝加班》", [[昆坤吃得更干净、睡得更早、训练得更久。
但围度和重量已经几个月没有变化。
他盯着训练记录，像在看无法修复的系统错误。
“你觉得人有极限吗？”]], {
        Choice("kunkun_limit_yes", "有", "昆坤不喜欢这个答案。", -2),
        Choice("kunkun_limit_not_now", "有，但不一定是现在", "他重新翻开训练计划。", 6),
        Choice("kunkun_limit_levi", "莱维没有极限", "远处的莱维突然挺起胸。昆坤第一次笑了。", 8, { extra = {
            { type = "ADD_RELATION", npcId = LEVI_ID, value = 1 },
        } }),
    }, { storyStage = 4, conditions = { minMonthsSinceIntroduction = 4,
        requiredEvents = { "kunkun_unpublished_set" } } }),

    Event("kunkun_less_rice", "《再少一点》", [[昆坤把饭盒里的米减少了一半。
他已经很瘦，腹肌清晰得像印在身上。
“最近状态不够干。”
“还要多干？”
“镜头里不够。”
他的账号正在涨粉，食物正在消失。]], {
        Choice("kunkun_less_thin", "你已经够瘦了", "“够不够不是看现实，是看数据。”", -1),
        Choice("kunkun_less_tired", "你最近很累", "“视频里看不出来就行。”", 7),
        Choice("kunkun_less_return", "把他的米倒回来", "昆坤看着饭盒，没有阻止你。", 9),
    }, { storyStage = 5, conditions = { minMonthsSinceIntroduction = 5,
        requiredEvents = { "kunkun_body_refuses_overtime" } } }),

    Event("kunkun_aruo_intro", "《比努力更快的东西》", [[闭馆前，昆坤没有训练。他在自动贩卖机旁等人。
一个穿宽大外套、身体大得很不合理的男人走过来。
“你就是那个天天吃猫食的？”
昆坤：“莱维说你知道一些东西。”
男人笑了：“你们这些自然的，最后都会来问我。”
他看向你：“阿若。”]], {
        Choice("kunkun_aruo_what", "你们在聊什么？", "阿若：“营养。”昆坤：“高级营养。”", 3, { extra = {
            { type = "ADD_RELATION", npcId = A_RUO_ID, value = 1 },
            { type = "SET_NPC_AWARENESS", npcId = A_RUO_ID, value = "INTRODUCED" },
            { type = "SET_NPC_LOCATIONS", npcId = A_RUO_ID, value = { "gym", "commercial_gym" } },
        } }),
        Choice("kunkun_aruo_ignore", "装作没听见", "阿若：“这人挺懂事。”", 6, { extra = {
            { type = "SET_NPC_AWARENESS", npcId = A_RUO_ID, value = "INTRODUCED" },
            { type = "SET_NPC_LOCATIONS", npcId = A_RUO_ID, value = { "gym", "commercial_gym" } },
        } }),
        Choice("kunkun_aruo_levi", "莱维深蹲一百八？", "三个人同时沉默。阿若：“今天最严重的问题出现了。”", 7, { extra = {
            { type = "ADD_RELATION", npcId = A_RUO_ID, value = 2 },
            { type = "SET_NPC_AWARENESS", npcId = A_RUO_ID, value = "INTRODUCED" },
            { type = "SET_NPC_LOCATIONS", npcId = A_RUO_ID, value = { "gym", "commercial_gym" } },
        } }),
    }, { type = "CROSS", npcIds = { NPC_ID, A_RUO_ID }, priority = 105,
        awarenessReveals = { a_ruo = "SEEN" }, ignoreLocationAvailability = true,
        conditions = {
            requiredEvents = { "kunkun_less_rice" },
            requiredUnintroducedNpcIds = { A_RUO_ID },
            minMonthsSinceIntroduction = 6,
        } }),

    Event("kunkun_progress", "《努力终于有了回报》", [[昆坤开始快速进步。肩膀变圆，手臂逐渐把紧身上衣撑成包装袋。
他发布新视频：当你足够努力，身体会给你答案。
评论区有人问：自然吗？
昆坤没有回复。第二天，那条评论消失了。]], {
        Choice("kunkun_progress_fast", "最近进步很快", "“训练计划调整了。”", 2),
        Choice("kunkun_progress_aruo", "阿若给你的？", "昆坤看了你很久：“别在这里说。”", 6),
        Choice("kunkun_progress_shirt", "衣服要撑爆了", "“是该换了。”他心情似乎不错。", 8),
    }, { storyStage = 7, conditions = { minMonthsSinceIntroduction = 7,
        requiredEvents = { "kunkun_aruo_intro" } } }),

    Event("kunkun_effort_contains", "《努力里有什么》", [[昆坤让你帮他拍训练视频。镜头里的他已经比初遇时大了很多。
拍完后，他问：“看起来真实吗？”
“什么叫真实？”
“像是我自己练出来的。”]], {
        Choice("kunkun_effort_real", "你本来就很努力", "“这句话现在听起来很奇怪。”", 9),
        Choice("kunkun_effort_more", "但不只是努力", "“观众不需要知道全部。”", 2),
        Choice("kunkun_effort_levi", "像莱维练出来的", "“删了，重拍。”他的嘴角动了一下。", 8),
    }, { storyStage = 8, conditions = { minMonthsSinceIntroduction = 8,
        requiredEvents = { "kunkun_progress" } } }),

    Event("kunkun_pure_discipline", "《纯自律》", [[昆坤接到商务合作。品牌要求文案写：不靠捷径，只靠日复一日的坚持。
他盯着那句话很久，最后还是发了。
评论区都在夸他真实、自律、没有借口。
阿若留言：太屌利了。昆坤很快删掉。]], {
        Choice("kunkun_pure_lie", "这不算撒谎吗？", "“我确实每天训练。”", -2),
        Choice("kunkun_pure_refuse", "你可以不接", "“账号需要增长。”你发现他已经依赖这个人设。", 5, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "persona_dependency_revealed", value = true },
        } }),
        Choice("kunkun_pure_aruo", "阿若的评论挺真实", "昆坤直接把手机锁屏。", 6),
    }, { storyStage = 9, conditions = { minMonthsSinceIntroduction = 9,
        requiredEvents = { "kunkun_effort_contains" } } }),

    Event("kunkun_you_knew", "《你早就知道》", [[昆坤在更衣室里找到你。
“有人问我是不是自然。你什么都没说。”
他沉默很久：“你早就知道。为什么没告诉别人？”]], {
        Choice("kunkun_knew_his", "这是你的事", "昆坤点头。", 10),
        Choice("kunkun_knew_say", "因为你会自己说", "“我不一定会。”公开真相路线已留下入口。", 8, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "public_truth_seeded", value = true },
        } }),
        Choice("kunkun_knew_where", "我也不确定你会走到哪", "昆坤看着镜子里的自己：“我也不知道。”", 9),
    }, { type = "DEEP", priority = 105, storyStage = 10,
        conditions = { minTrust = 45, minMonthsSinceIntroduction = 10,
            requiredEvents = { "kunkun_pure_discipline" } } }),

    Event("kunkun_relationship_route", "《你看到的不是账号》", [[昆坤将手机递给你。里面有大量没有发布的录像：失败、发脾气、吃不下饭、深夜盯着数据。
还有刚开始问阿若时的照片。那时他很小，也很轻松。
“账号上的人不是假的，但也不是全部。”
“你看到的是剩下的部分。”]], {
        Choice("kunkun_route_friend", "成为挚友", "“我知道不用每次都表现得很好。但我还没学会。”", 12, {
            affinity = { "friend", 2 }, relationshipRoute = "friend",
            consequenceHint = "关系将进入挚友路线，之后无法改为恋人",
            extra = { { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" } },
        }),
        Choice("kunkun_route_lover", "成为恋人", "“这句话没有数据支撑。”你让他先试试。", 12, {
            affinity = { "romance", 2 }, relationshipRoute = "lover",
            consequenceHint = "关系将进入恋人路线，之后无法改为挚友",
            extra = { { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "LOVER" } },
        }),
        Choice("kunkun_route_wait", "还没准备好定义关系", "昆坤收回手机：“那先继续记录。”", 0, {
            deferEventCompletion = true,
            extra = { { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 59 } },
        }),
    }, { type = "FINAL", priority = 130, storyStage = 11, relationshipNode = true,
        relationshipNodeText = "账号是公开版本。这一次，他让你决定是否进入没有剪辑的部分。",
        conditions = { minTrust = 55, requiredEvents = { "kunkun_you_knew" } } }),

    Event("kunkun_together", "《一起吗》", [[昆坤坐在更衣室里。手机屏幕上，是他两年前的照片。
那时他很瘦，很干，穿着紧身黑色上衣，肩膀还没有把袖口完全撑开。
现在，他已经大了很多。
“阿若那里还有。”
你没有问是什么。
昆坤抬头看着你：“我不想一个人继续。”
“你要不要一起？”]], {
        Choice("kunkun_together_use", "和昆坤一起打药", "“那以后别骗我。”你们一起去了阿若那里。", 12, {
            blockedByActiveBuffCategory = "drug",
            blockedText = "当前已有药物作用，不能重复使用",
            blockedNpcText = "昆坤：“你身上的还没结束。叠加不是进步，是事故。”",
            resultTextByRelationshipResult = {
                BEST_FRIEND = {
                    "健康 -40｜精力 +30｜压力 -30｜获得共同用药 Buff（2 个月）",
                    "你们开始共享训练计划、饭盒和药物使用时间。你们谁也没有劝谁回头。",
                    "这可能是信任，也可能只是两个人共同保管一个不能公开的答案。",
                    "昆坤关系锁定：挚友｜阿若成为固定关联人物",
                    "药物只作用了两个月。那次共同选择留下的东西，比两个月久得多。",
                },
                LOVER = {
                    "健康 -40｜精力 +30｜压力 -30｜获得共同用药 Buff（2 个月）",
                    "昆坤会替你称米饭、记录训练，确认你有没有按时休息。",
                    "“药效正常。”过了一会儿，他又补充：“你也挺好看。”",
                    "昆坤关系锁定：恋人｜阿若成为固定关联人物",
                    "药物只作用了两个月。那次共同选择留下的东西，比两个月久得多。",
                },
            },
            extra = {
            { type = "STATE_DELTA", target = "liveState.health", delta = -40 },
            { type = "STATE_DELTA", target = "liveState.energy", delta = 30,
                ignoreStressRecoveryPenalty = true },
            { type = "STATE_DELTA", target = "liveState.stress", delta = -30 },
            { type = "ADD_ACTIVE_BUFF", value = {
                id = "drug_kunkun_shared", name = "共同用药", category = "drug",
                source = "kunkun event", remainingMonths = 2,
                strengthGrowthMultiplier = 1.5,
                muscleGrowthMultiplier = 1.5,
                fatLossMultiplier = 1.25,
                trainingEnergyCostMultiplier = 0.7,
                preventDietFatGain = true,
            } },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "shared_enhancement_route", value = true },
            { type = "SET_NPC_AWARENESS", npcId = A_RUO_ID, value = "INTRODUCED" },
            { type = "ADD_NPC_FLAG", npcId = A_RUO_ID, key = "fixed_kunkun_association", value = true },
            { type = "SET_NPC_LOCATIONS", npcId = A_RUO_ID, value = { "gym", "commercial_gym" } },
            { type = "SET_NPC_STATE_BY_RELATIONSHIP", npcId = NPC_ID, values = {
                BEST_FRIEND = "与你共享训练计划、饭盒和药物使用时间。谁也没有劝谁回头。",
                LOVER = "会替你称米饭、记录训练，也会在确认药效后补一句你挺好看。",
            } },
        } }),
        Choice("kunkun_together_stay", "拒绝，但陪着他", "“劝你和离开，是两件事。”隐藏路线：人设之外。", 15, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "outside_persona_route", value = true },
            { type = "SET_NPC_STATE", npcId = NPC_ID, value = "开始允许一部分生活不被账号验收。" },
        } }),
        Choice("kunkun_together_public", "要求他公开", "他停在编辑页面很久：“我还没准备好。”", -8, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "public_truth_route", value = true },
        } }),
        Choice("kunkun_together_levi", "加入，成为莱维", "你提到那个深蹲一百八的人。昆坤：“出去。”", 1),
    }, { type = "DEEP", priority = 120,
        conditions = { minTrust = 65, requiredEvents = { "kunkun_relationship_route" } } }),

    Event("kunkun_friend_emergency", "《紧急联系人》", [[昆坤把手机递给你：“填一下。”
你发现他在修改紧急联系人，里面只有你。
“阿若呢？”
“他不适合处理紧急情况。”]], {
        Choice("kunkun_emergency_fill", "填上自己的名字", "昆坤没有说谢谢，只确认号码没有填错。", 10, {
            affinity = { "friend", 1 }, extra = {
                { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "emergency_contact", value = true },
            },
        }),
    }, { type = "DEEP", conditions = { requiredRelationshipResult = "BEST_FRIEND",
        requiredEvents = { "kunkun_together" } } }),

    Event("kunkun_lover_spreadsheet", "《没有一列叫喜欢》", [[昆坤给你看一份表格。
体重、睡眠、训练、情绪、饮食，整整一万多行。
“为什么要记这些？”
“方便观察。”
“观察什么？”
昆坤移开视线：“你。”]], {
        Choice("kunkun_sheet_keep", "允许他继续观察", "那张表没有一列叫喜欢，但整张表都是。", 10, {
            affinity = { "romance", 1 }, extra = {
                { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "relationship_spreadsheet", value = true },
            },
        }),
    }, { type = "DEEP", conditions = { requiredRelationshipResult = "LOVER",
        requiredEvents = { "kunkun_together" } } }),

    Event("kunkun_gym_echo", "《今天的数据仍然正确》", [[昆坤又在称米饭、调整镜头、删除失败录像。
区别是，他现在会在你经过时摘下一边耳机。
“今天状态一般。”
这是他开始允许公开版本出现一点误差。]], {
        Choice("kunkun_echo_train", "陪他完成普通的一组", "这一组没有刷新纪录，也没有被删除。", 3),
        Choice("kunkun_echo_food", "问猫食味道有没有进步", "“没有。数据保持稳定。”", 2),
    }, { type = "COMMON", priority = 1, occupiesMajorSlot = false, repeatable = true,
        conditions = { introCompleted = true, maxTrust = 54 } }),
}

return { Events = Events }
