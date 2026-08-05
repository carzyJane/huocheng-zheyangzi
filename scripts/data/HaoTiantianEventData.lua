local NPC_ID = "hao_tiantian"
local LU_SI_ID = "lu_si"
local JING_TAI_ID = "jing_tai"
local KUN_ID = "kun_kun"
local TANG_ID = "tang_bo"
local LEVI_ID = "levi"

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
    local resultText = {
        "浩天天关系 " .. ((relation or 0) >= 0 and "+" or "") .. tostring(relation or 0),
        feedback,
    }
    for _, line in ipairs(options.resultExtra or {}) do table.insert(resultText, line) end
    return {
        id = id, text = text,
        resultText = resultText,
        effects = Effects(relation, options),
        relationshipRoute = options.relationshipRoute,
        disallowPartnerReplacement = options.disallowPartnerReplacement == true,
        consequenceHint = options.consequenceHint,
        deferEventCompletion = options.deferEventCompletion,
    }
end

local function Event(id, title, body, choices, options)
    options = options or {}
    local participants = options.npcIds or { NPC_ID }
    return {
        id = id, title = title, body = body,
        category = "npc", source = "npc", eventCategory = "NPC_EVENT",
        eventNpcId = NPC_ID, eventBadge = "♟ 人物事件",
        handlingPriority = options.handlingPriority or "normal",
        type = options.type or "STORY",
        npcIds = participants,
        participants = participants,
        locationIds = options.locationIds or { "gym", "tennis_court" },
        priority = options.priority or 72,
        occupiesMajorSlot = options.occupiesMajorSlot ~= false,
        earliestMonth = options.earliestMonth or 1,
        preferredMonth = options.preferredMonth or options.earliestMonth or 1,
        expireMonth = options.expireMonth or 2400,
        canDefer = true,
        storyStage = options.storyStage,
        conditions = options.conditions or {},
        revealedFlags = options.revealedFlags,
        awarenessReveals = options.awarenessReveals,
        linkedIntroduction = options.linkedIntroduction == true,
        ignoreLocationAvailability = options.ignoreLocationAvailability == true,
        relationshipNode = options.relationshipNode == true,
        relationshipNodeText = options.relationshipNodeText,
        bypassMidStageGate = options.bypassMidStageGate == true,
        repeatable = options.repeatable,
        cooldownMonths = options.cooldownMonths,
        chancePercent = options.chancePercent,
        trigger = options.trigger,
        locationId = options.locationId,
        eventType = options.eventType,
        formerLoverEvent = options.formerLoverEvent == true,
        formerLoverCooldownMonths = options.formerLoverCooldownMonths,
        choices = choices,
    }
end

local Events = {
    Event("hao_intro", "《露斯带了个四肢很多的人》", [[你进入网球场，看见露斯正在和一个陌生男生打球。
球飞向男生。他先往左跑，又发现球在右边，于是原地转了一圈。球落地。

“抱歉。”
露斯：“你跟球道什么歉？”

她朝你抬了抬球拍：“我弟，浩天天。”
浩天天抬头看你一眼：“你好。”随后立刻低头研究球拍。]], {
        Choice("hao_intro_greet", "和他打招呼", "他很轻地点头。初始印象：安静，身体不太听话。", 5),
        Choice("hao_intro_ball", "问球拍研究出结果了吗", "“它应该没有问题。”他说完，继续研究自己的手。", 6),
    }, { type = "INTRO", npcIds = { LU_SI_ID, NPC_ID }, locationIds = { "tennis_court" },
        locationId = "tennis_court", trigger = "LOCATION_VISIT", eventType = "FIRST_MEET",
        priority = 230, occupiesMajorSlot = false, linkedIntroduction = true,
        conditions = {
            requiredEvents = { "lusi_unlock_tennis" },
            requiredIntroducedNpcIds = { LU_SI_ID },
            requiredUnintroducedNpcIds = { NPC_ID },
        } }),

    Event("hao_how_is_tennis", "《你觉得怎么样》", [[你问浩天天第一次打网球感觉如何。
“有点难。”
露斯：“说完整一点。”
“特别难。”
下一颗球飞来，他闭上了眼睛。]], {
        Choice("hao_how_encourage", "至少眼睛闭得很果断", "浩天天认真思考这算不算夸奖。", 4),
        Choice("hao_how_watch_ball", "建议他先看球", "“我之前也有这个计划。”", 5),
    }, { storyStage = 1, conditions = { introCompleted = true, requiredEvents = { "hao_intro" } } }),

    Event("hao_first_hit", "《第一次打到》", [[浩天天挥拍，球竟然真的飞过了网。
他愣了两秒，突然小声尖叫：“啊！”
隔壁场地看过来。他迅速恢复安静：“对不起。”
露斯：“你叫什么？”
“我打到了。”]], {
        Choice("hao_hit_applaud", "替他小声鼓掌", "他也小声说：“谢谢。”", 5),
        Choice("hao_hit_louder", "这值得叫大声一点", "他摇头。刚才的情绪额度已经用完了。", 4),
    }, { conditions = { requiredEvents = { "hao_how_is_tennis" } } }),

    Event("hao_life_is_hard", "《人生很难》", [[浩天天连续漏掉三颗球。
露斯：“看落点。”
“我在看。”
“那你看见什么了？”
“看见人生很难。”
露斯让他少说废话。他又恢复安静。]], {
        Choice("hao_life_agree", "确实挺难", "他第一次主动朝你点头，像确认了一项共同结论。", 6),
        Choice("hao_life_ball", "先处理眼前这颗球", "“它也是人生的一部分。”", 4),
    }, { storyStage = 2, conditions = { minMonthsSinceIntroduction = 2,
        requiredEvents = { "hao_first_hit" } } }),

    Event("hao_thought_you_heard", "《我以为你听见了》", [[浩天天坐在场边看手机。
“这个人的照片为什么头这么小。腿也有一点奇怪。”
你没有反应。
“你在跟我说话？”
他抬头：“嗯。”
“那你为什么不看我？”
“我以为你在听。”]], {
        Choice("hao_heard_listen", "我现在开始听", "他从脑内对话的第七句继续讲了下去。", 6),
        Choice("hao_heard_signal", "下次先叫我一声", "“好的。”下次他仍然直接从中间开始。", 4),
    }, { conditions = { requiredEvents = { "hao_life_is_hard" } } }),

    Event("hao_first_photo", "《第一张照片》", [[你请浩天天帮忙拍照。他认真拍了十几张。
“这张挺好的。”
“哪里好？”
他放大照片：“像仙女。”
说完后，他自己先不好意思地笑了。]], {
        Choice("hao_photo_accept", "接受仙女评价", "从今天起，浩天天开始叫你仙女。", 7, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "calls_player_fairy", value = true },
        } }),
        Choice("hao_photo_him", "你拍得也挺仙女", "他低头笑了一下：“谢谢仙女。”", 8, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "calls_player_fairy", value = true },
        } }),
    }, { storyStage = 3, conditions = { minMonthsSinceIntroduction = 3,
        requiredEvents = { "hao_thought_you_heard" } } }),

    Event("hao_international_observer", "《国际观察员》", [[露斯和你打球。浩天天站在场边拍照。
露斯：“你不练？”
“我负责观察。”
“观察什么？”
“国际局势。”
露斯：“这里没有国际局势。”
浩天天指了指记分牌：“现在有。”]], {
        Choice("hao_observer_report", "请他提交观察报告", "报告内容：露斯目前领先，而且脾气稳定。", 6),
        Choice("hao_observer_join", "国际观察员也得下场", "他以设备故障为由继续坐着。", 4),
    }, { conditions = { minMonthsSinceIntroduction = 5,
        requiredEvents = { "hao_first_photo" } } }),

    Event("hao_fairy_shout", "《天啊，仙女》", [[你打出一颗好球。
浩天天突然大声尖叫：“天啊，仙女！”
整个球场安静了一秒。
“刚才那个特别厉害。”
露斯：“你能不能不要突然叫？”
“情绪发生得比较突然。”]], {
        Choice("hao_shout_thanks", "谢谢仙女解说员", "他的情绪又发生了一次，但这次控制在室内音量。", 7),
        Choice("hao_shout_warning", "下次先预告一下", "“尖叫如果预告，就不是尖叫了。”", 5),
    }, { storyStage = 4, conditions = { requiredEvents = { "hao_international_observer" },
        requiredFlags = { calls_player_fairy = true } } }),

    Event("hao_tennis_not_for_all", "《网球不适合所有人》", [[浩天天坐在场边揉手腕。
“这个运动需要同时判断方向、速度和自己的四肢。要求太多了。”
你邀请他去健身房。
“器械会移动吗？”
“一般不会。”
他明显松了一口气：“那可能比较适合我。”]], {
        Choice("hao_gym_invite", "带他认识固定不动的器械", "浩天天开始出现在健身房。", 8, { extra = {
            { type = "SET_NPC_LOCATIONS", npcId = NPC_ID,
                value = { "gym", "commercial_gym", "tennis_court" } },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "gym_unlocked", value = true },
        } }),
    }, { priority = 100, conditions = { minMonthsSinceIntroduction = 7,
        requiredEvents = { "hao_fairy_shout" } } }),

    Event("hao_epic_leg_day", "《史诗级练腿》", [[你问浩天天今天练什么。
“练腿。但我昨天也用了腿。走路算练腿吗？”
“应该不算。”
“那今天还是史诗级练腿。”

实际完成：三组腿举、两组腿屈伸、拍照二十分钟。]], {
        Choice("hao_leg_epic", "确认这是一场史诗", "本区域的史诗标准得到下调。", 6),
        Choice("hao_leg_more", "建议再加一组", "“史诗通常不需要续订。”", 5),
    }, { locationIds = { "gym" }, storyStage = 5,
        conditions = { minMonthsSinceIntroduction = 9, requiredEvents = { "hao_tennis_not_for_all" } } }),

    Event("hao_not_formal_set", "《这不算正式的一组》", [[浩天天尝试新动作。
开始前：“应该很简单。”
动作中：“等一下，这不简单。”
结束后：“刚才不算正式的一组。”
休息半分钟，他又补充：“换个角度看，我很有潜力。”]], {
        Choice("hao_set_count", "帮他把这组记上", "浩天天接受了这次非正式的正式记录。", 6),
        Choice("hao_set_potential", "潜力确实没有受伤", "“对，潜力完整保存。”", 5),
    }, { locationIds = { "gym" }, conditions = { requiredEvents = { "hao_epic_leg_day" } } }),

    Event("hao_weight_or_legend", "《重量还是传说》", [[莱维正在讲自己上次卧推的重量。
浩天天安静听完：“仙女，你这个重量有视频吗？”
莱维：“没有。”
浩天天点点头：“那它目前属于民间传说。”
露斯第一次没有让他闭嘴。]], {
        Choice("hao_legend_agree", "要求莱维保护民间文化", "莱维开始解释当时手机没电。", 7),
        Choice("hao_legend_stop", "替莱维结束发布会", "浩天天小声说：“传说得到妥善保护。”", 5),
    }, { locationIds = { "gym" },
        conditions = { minMonthsSinceIntroduction = 10, requiredEvents = { "hao_not_formal_set" } } }),

    Event("hao_free_photographer", "《免费摄影师》", [[每次请浩天天拍照，他都不会拒绝。
“拍正面还是侧面？显力量还是显得今天来过？”
他从不催你收腹，也不评价胖瘦，只会说：“正常站着就挺好的。”]], {
        Choice("hao_photo_normal", "正常站着拍一张", "照片没有审判你的身体。压力小幅下降。", 8, {
            stateDelta = { "stress", -4 }, extra = {
                { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "photography_unlocked", value = true },
            },
        }),
    }, { locationIds = { "gym" }, storyStage = 6,
        conditions = { minMonthsSinceIntroduction = 11, requiredEvents = { "hao_weight_or_legend" } } }),

    Event("hao_used_to_be_quiet", "《他以前不是这样的》", [[浩天天一边捡球一边念：“这个球是好的。这个球也有自己的故事。”
你问露斯：“他一直这样吗？”
“他一开始装得比较好。”
浩天天：“我没有装。熟了就有分享欲。”]], {
        Choice("hao_share_permission", "批准他的分享欲", "浩天天获得继续解除静音的许可。", 7),
        Choice("hao_quiet_version", "安静版已经下线了吗", "“可以偶尔兼容。”", 5),
    }, { conditions = { minMonthsSinceIntroduction = 13,
        requiredEvents = { "hao_free_photographer" } } }),

    Event("hao_socialite", "《我完全名媛啊》", [[你替浩天天拍照。
拍之前他说随便拍，拍完立刻凑过来：“这张肩膀很宽，但是脸有点呆。再来一张。”
看到最后一张，他突然尖叫：“天啊，我完全名媛啊。”]], {
        Choice("hao_socialite_confirm", "确认他的名媛身份", "固定口头禅已解锁：我完全名媛啊。", 7, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "full_socialite", value = true },
        } }),
    }, { storyStage = 7, conditions = { requiredEvents = { "hao_used_to_be_quiet" } } }),

    Event("hao_big_bite_meat", "《大口吃肉》", [[训练结束后，浩天天突然抬头：“我要大口吃肉。”
“吃什么？”
“不知道。先建立决心。”
后来他每次都可能宣布“刚大口吃肉”，即使实际只吃了一根烤肠。]], {
        Choice("hao_meat_support", "支持这项决心建设", "实际食物仍在等待立项。", 6),
        Choice("hao_meat_sausage", "请他先尊重烤肠", "“烤肠也曾经是肉。”", 5),
    }, { conditions = { minMonthsSinceIntroduction = 14, requiredEvents = { "hao_socialite" } } }),

    Event("hao_self_talk", "《自言自语权限》", [[你发现浩天天一个人在器械旁说话。
“这个重量可以。不对，有点重。但是重也有重的道理。”
“你跟谁说话？”
“我自己。”他想了想，“你也可以听。”]], {
        Choice("hao_self_listen", "旁听他的内部会议", "会议没有议程，但持续了很久。", 7),
        Choice("hao_self_minutes", "需要我做会议纪要吗", "“不用，我们没有结论。”", 5),
    }, { conditions = { minMonthsSinceIntroduction = 15, requiredEvents = { "hao_big_bite_meat" } } }),

    Event("hao_application_essay", "《申请文书》", [[浩天天对着电脑发呆。文档上只有一句：I am a highly motivated student.
“后面呢？”
“我发现这一句可能不准确。我正在重新认识自己。”
露斯路过：“他已经认识自己四十分钟了。”]], {
        Choice("hao_essay_help", "帮他写第二句", "第二句确认了他至少愿意重新认识自己。", 7),
        Choice("hao_essay_wait", "让他继续认识", "又过了二十分钟，文档仍然保持克制。", 5),
    }, { storyStage = 8, conditions = { minMonthsSinceIntroduction = 17,
        requiredEvents = { "hao_self_talk" } } }),

    Event("hao_language_exam", "《语言考试》", [[浩天天通过了语言考试。你祝贺他，他先点头：“谢谢。”
过了几秒，突然尖叫：“天啊！”
“你现在才反应过来？”
“刚才情绪还没加载好。”]], {
        Choice("hao_exam_loaded", "等他加载完再祝贺一次", "第二次祝贺成功进入系统。", 8),
        Choice("hao_exam_quiet", "提醒他这里不是考场", "“所以现在可以叫。”", 5),
    }, { conditions = { minMonthsSinceIntroduction = 18,
        requiredEvents = { "hao_application_essay" } } }),

    Event("hao_school_offer", "《学校录取》", [[浩天天收到录取邮件。
露斯问他想不想去。
“想。”
“确定？”
“不确定。想和确定可以不是同一件事。”
这是他少数没有用玩笑糊弄过去的时刻。]], {
        Choice("hao_offer_both", "可以一边想去，一边不确定", "他安静地点头。这次没有追加笑话。", 9),
        Choice("hao_offer_time", "先把录取当成一扇门", "“那我先站在门口。”", 7),
    }, { storyStage = 9, conditions = { minMonthsSinceIntroduction = 19,
        requiredEvents = { "hao_language_exam" } } }),

    Event("hao_sister_encouragement", "《姐姐式鼓励》", [[露斯：“去了就别天天说想家。”
浩天天：“那我说想你。”
“更不许。”
浩天天转头对你说：“她没有办法接受真情实感。”
露斯：“滚。”
“好的仙女。”]], {
        Choice("hao_sister_translate", "替露斯翻译：她会想你", "露斯让你也滚。浩天天认为翻译准确。", 8),
        Choice("hao_sister_record", "记录这次姐姐式鼓励", "记录被露斯要求立即销毁。", 6),
    }, { type = "CROSS", npcIds = { NPC_ID, LU_SI_ID },
        conditions = { minMonthsSinceIntroduction = 20, requiredEvents = { "hao_school_offer" } } }),

    Event("hao_cross_photo_direction", "《拍照指导》", [[浩天天把手机递给昆坤。

浩天天：“仙女，帮我拍一张。”

昆坤刚举起手机，浩天天突然皱眉。

浩天天：“不对，你站低一点。”

浩天天：“再歪一点，显我像偶然长这样。”

昆坤第一次被人指导如何拍健身照。]], {
        Choice("hao_cross_photo_keep_directing", "帮浩天天继续指挥",
            "昆坤完成了八次机位调整，第一次意识到自然感需要如此精确地部署。", 2, {
                extra = {
                    { type = "ADD_RELATION", npcId = KUN_ID, value = -1 },
                },
            }),
        Choice("hao_cross_photo_rescue", "解救昆坤",
            "昆坤把手机还给浩天天。浩天天决定改用延时摄影继续折磨三脚架。", 1, {
                extra = {
                    { type = "ADD_RELATION", npcId = KUN_ID, value = 2 },
                },
            }),
        Choice("hao_cross_photo_group", "要求三人合照",
            "照片里三个人都没有显得偶然，但至少全部进入了画面。", 2, {
                stateDelta = { "stress", -3 },
                extra = {
                    { type = "ADD_RELATION", npcId = KUN_ID, value = 1 },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, KUN_ID }, locationIds = { "gym" },
        priority = 20, occupiesMajorSlot = false, handlingPriority = "normal",
        conditions = {
            requiredIntroducedNpcIds = { NPC_ID, KUN_ID },
            requiredAvailableNpcIds = { NPC_ID, KUN_ID },
        } }),

    Event("hao_cross_mirror_sovereignty", "《镜面主权》", [[浩天天和唐薄同时站到了光线最好的一面镜子前。

唐薄：“我在拍训练记录。”

浩天天：“我也在记录仙女下凡。”

两人互相看了一眼。

浩天天：“你先吧，仙女。”

唐薄：“还是你先，仙女。”

十分钟后，谁都没有让开。]], {
        Choice("hao_cross_mirror_timer", "帮他们计时轮流使用",
            "两人各获得三分钟镜面使用权，并共同用掉七分钟调整第一张照片。", 1, {
                extra = {
                    { type = "ADD_RELATION", npcId = TANG_ID, value = 1 },
                },
            }),
        Choice("hao_cross_mirror_together", "建议直接合拍",
            "两位仙女终于同时进入画面。照片发布前经过了两套完全不同的修图流程。", 2, {
                stateDelta = { "stress", -3 },
                extra = {
                    { type = "ADD_RELATION", npcId = TANG_ID, value = 2 },
                },
            }),
        Choice("hao_cross_mirror_steal", "偷走镜子",
            "你当然搬不动镜子。两个人第一次同时转头看你，主权争议暂时结束。", 1, {
                stateDelta = { "stress", -5 },
                extra = {
                    { type = "ADD_RELATION", npcId = TANG_ID, value = 1 },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, TANG_ID }, locationIds = { "gym" },
        priority = 19, occupiesMajorSlot = false, handlingPriority = "normal",
        conditions = {
            requiredIntroducedNpcIds = { NPC_ID, TANG_ID },
            requiredAvailableNpcIds = { NPC_ID, TANG_ID },
        } }),

    Event("hao_cross_epic_weight", "《史诗级重量》", [[莱维刚做完一组卧推，立刻坐起来报重量。

莱维：“刚才其实还有余力。”

浩天天看了一眼杠铃。

浩天天：“天啊，史诗级空杆。”

莱维：“这不是空杆，这是热身逻辑。”

浩天天开始鼓掌。]], {
        Choice("hao_cross_epic_weight_clap", "跟着鼓掌",
            "莱维接受了双人掌声，并把热身逻辑临时升级为正式纪录。", 2, {
                stateDelta = { "stress", -2 },
                extra = {
                    { type = "ADD_RELATION", npcId = LEVI_ID, value = 1 },
                },
            }),
        Choice("hao_cross_epic_weight_plates", "帮莱维加片",
            "莱维：“终于有人尊重训练进度。”浩天天继续用史诗级语气播报每一片。", 1, {
                extra = {
                    { type = "ADD_RELATION", npcId = LEVI_ID, value = 2 },
                },
            }),
        Choice("hao_cross_epic_weight_stop", "告诉浩天天别再说了",
            "浩天天停止鼓掌。莱维却开始独立解释空杆为什么不属于空杆。", -1, {
                extra = {
                    { type = "ADD_RELATION", npcId = LEVI_ID, value = 1 },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, LEVI_ID }, locationIds = { "gym" },
        priority = 18, occupiesMajorSlot = false, handlingPriority = "normal",
        conditions = {
            requiredIntroducedNpcIds = { NPC_ID, LEVI_ID },
            requiredAvailableNpcIds = { NPC_ID, LEVI_ID },
        } }),

    Event("hao_protein_heir", "《蛋白粉继承人》", [[浩天天把没喝完的蛋白粉送给莱维。
莱维：“为什么给我？”
“你看起来需要相信它有效。”
“我本来就相信。”
“那就更适合你。”]], {
        Choice("hao_heir_witness", "见证继承仪式", "民间力量信仰完成了实物交接。", 6),
    }, { locationIds = { "gym" },
        conditions = { minMonthsSinceIntroduction = 21, requiredEvents = { "hao_sister_encouragement" },
            excludedFlags = { studying_abroad = true } } }),

    Event("hao_luggage_limit", "《行李限重》", [[浩天天拿着两件普通运动服，问你该带哪件。
你选了一件。他点头，把两件都塞进箱子。
“不是限重吗？”
“人的选择不能被航空公司压迫。”]], {
        Choice("hao_luggage_choose", "建议他压迫一下行李", "他开始认真称蛋白粉勺的重量。", 6),
        Choice("hao_luggage_both", "支持服装自由", "航空公司尚未对此表达支持。", 7),
    }, { conditions = { minMonthsSinceIntroduction = 22, requiredEvents = { "hao_protein_heir" },
        excludedFlags = { studying_abroad = true } } }),

    Event("hao_photograph_me", "《你也帮我拍一张》", [[浩天天第一次主动请你帮自己拍照。
他没有摆动作，也没有收腹，只是站在健身房最普通的位置。
看完后他说：“有点像证件照。但还挺像我的。”
过去两年里，他替所有人拍过照。这是他第一次认真留下自己。]], {
        Choice("hao_photo_keep", "告诉他这张值得留下", "他没有重拍，只把照片保存了下来。", 10),
        Choice("hao_photo_fairy", "这张也像仙女", "他笑了：“终于有人懂摄影了。”", 9),
    }, { locationIds = { "gym" }, storyStage = 10,
        conditions = { minMonthsSinceIntroduction = 22, requiredEvents = { "hao_luggage_limit" },
            excludedFlags = { studying_abroad = true } } }),

    Event("hao_best_friend_route", "《仙女内部群》", [[浩天天：“仙女，你现在是内部人员了。”

玩家：“什么内部？”

浩天天：“可以听我自言自语，还要继续给我拍照的内部。”]], {
        Choice("hao_group_confirm", "批准，我申请当群管理员。", "浩天天：“天啊仙女，你的权限好大。”", 10, {
            affinity = { "friend", 3 }, relationshipRoute = "friend",
            consequenceHint = "关系将锁定为挚友",
            resultExtra = { "【解锁关系：挚友】" },
            extra = {
                { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 80 },
                { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" },
                { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "fairy_inner_circle", value = true },
                { type = "SET_NPC_STATE", npcId = NPC_ID,
                    value = "你的训练照片已经占用他八个G。本人认为关系无需再次确认。" },
            },
        }),
        Choice("hao_group_pin", "我不想进群，我想单独置顶。", [[浩天天：“天啊仙女。”
浩天天：“你这是在跟我告白吗？”
玩家：“你可以理解快一点。”
浩天天：“我现在脑子里的四肢也很多。”]], 10, {
            affinity = { "romance", 3 }, relationshipRoute = "lover",
            disallowPartnerReplacement = true,
            consequenceHint = "关系将锁定为恋人，并留下照片记录",
            resultExtra = { "【解锁关系：恋人】", "获得记录：一张勉强能看的照片", "获得标记：单独置顶" },
            extra = {
                { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 80 },
                { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "LOVER" },
                { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "individually_pinned", value = true },
                { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "barely_usable_photo", value = true },
                { type = "ADD_SHARED_EXPERIENCE", npcId = NPC_ID, value = {
                    id = "hao_barely_usable_photo", type = "RELATIONSHIP",
                    text = "浩天天发来一张勉强能看的训练照片。",
                } },
                { type = "SET_NPC_STATE", npcId = NPC_ID,
                    value = "你被他单独置顶。海外男朋友产量等待上线。" },
            },
        }),
    }, { type = "FINAL", locationIds = { "gym" }, storyStage = 11, priority = 136,
        ignoreLocationAvailability = true,
        relationshipNode = true,
        relationshipNodeText = "七十多张照片里，大部分没有通过审美验收，关系已经通过。",
        conditions = { minTrust = 65, requiredEvents = { "hao_photograph_me" } } }),

    Event("hao_friend_epic_photo", "《史诗级拍照》", [[浩天天主动提出帮你拍训练视频。

你完成动作后，他低头检查画面。

浩天天：“史诗级。”

你凑过去。

画面里只有他的脸。

浩天天：“前置摄像头没关。”]], {
        Choice("hao_epic_reshoot", "让他重拍", "第二次终于拍到了你。获得训练记录。", 1, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "friend_training_record", value = true },
            { type = "ADD_SHARED_EXPERIENCE", npcId = NPC_ID, value = {
                id = "hao_training_video", type = "RELATIONSHIP", text = "浩天天替你补拍了一段训练记录。",
            } },
        } }),
        Choice("hao_epic_keep", "保存这段", "错误镜头被作为友谊素材永久保存。", 1, {
            stateDelta = { "stress", -5 },
        }),
        Choice("hao_epic_scream", "质问他为什么一直在尖叫", "浩天天：“这是辅助发力。”", 0),
    }, { type = "DEEP", locationIds = { "gym" }, priority = 128,
        conditions = { requiredRelationshipResult = "BEST_FRIEND",
            requiredEvents = { "hao_best_friend_route" }, excludedFlags = { studying_abroad = true } } }),

    Event("hao_friend_afraid_abroad", "《其实有一点害怕》", [[出国前一个月，浩天天突然不再说话。

你问他是不是舍不得。

浩天天：“没有。”

停了一会儿。

浩天天：“我只是不会在国外当仙女。”]], {
        Choice("hao_afraid_keep_fairy", "换个国家也可以继续发疯", "浩天天：“有道理。”", 1, {
            stateDelta = { "stress", -5 },
        }),
        Choice("hao_afraid_can_go", "害怕也可以去", "浩天天没有回答。第二天，他给你发来机票截图。", 2, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "ticket_screenshot_sent", value = true },
        } }),
    }, { type = "DEEP", locationIds = { "gym" }, priority = 130,
        conditions = { minMonthsSinceIntroduction = 23, requiredRelationshipResult = "BEST_FRIEND",
            requiredEvents = { "hao_friend_epic_photo" }, excludedFlags = { studying_abroad = true } } }),

    Event("hao_last_epic_leg_day", "《最后一次史诗级练腿》", [[出发前，浩天天完成最后一次训练。
仍然只有三组腿举和两组腿屈伸。
结束后，浩天天：“史诗完结。”
玩家：“以后不练了？”
浩天天：“国外也有腿。应该还能续集。”]], {
        Choice("hao_last_sequel", "等待海外续集", "史诗暂时进入跨国制作阶段。", 8),
    }, { locationIds = { "gym" }, conditions = { minMonthsSinceIntroduction = 23,
        requiredEvents = { "hao_friend_afraid_abroad" }, excludedFlags = { studying_abroad = true } } }),

    Event("hao_departure", "《本月没有浩天天》", [[你进入健身房。平时浩天天坐着拍照的位置空着。
训练结束后，你收到一段机场视频。

浩天天：“仙女，我走了。我姐应该没有哭。她那个表情可能只是皮质醇比较高。”

浩天天：“你继续练。但是不要突然变得特别励志，挺吓人的。”

视频结束前，他问：“我今天看起来怎么样？”]], {
        Choice("hao_depart_fairy", "像个仙女", "浩天天：“终于有人懂摄影了。”人物状态：国外留学。", 10, { extra = {
            { type = "SET_NPC_LOCATIONS", npcId = NPC_ID, value = {} },
            { type = "SET_NPC_AVAILABILITY", npcId = NPC_ID, temporarilyUnavailable = true },
            { type = "SET_NPC_STATE", npcId = NPC_ID, value = "国外留学，通过视频和消息继续出现。" },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "studying_abroad", value = true },
        } }),
        Choice("hao_depart_safe", "一路顺利", "浩天天：“好的仙女。落地以后汇报国际局势。”", 9, { extra = {
            { type = "SET_NPC_LOCATIONS", npcId = NPC_ID, value = {} },
            { type = "SET_NPC_AVAILABILITY", npcId = NPC_ID, temporarilyUnavailable = true },
            { type = "SET_NPC_STATE", npcId = NPC_ID, value = "国外留学，通过视频和消息继续出现。" },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "studying_abroad", value = true },
        } }),
        Choice("hao_depart_report", "到了记得报平安", "浩天天：“会的。情绪加载完也会汇报。”", 10, { extra = {
            { type = "SET_NPC_LOCATIONS", npcId = NPC_ID, value = {} },
            { type = "SET_NPC_AVAILABILITY", npcId = NPC_ID, temporarilyUnavailable = true },
            { type = "SET_NPC_STATE", npcId = NPC_ID, value = "国外留学，通过视频和消息继续出现。" },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "studying_abroad", value = true },
        } }),
    }, { type = "DEEP", locationIds = { "gym" }, priority = 170, storyStage = 12,
        conditions = { minMonthsSinceIntroduction = 24, requiredEvents = { "hao_last_epic_leg_day" },
            excludedFlags = { studying_abroad = true } } }),

    Event("hao_jing_tai_reveal", "《国外仙女视频》", [[浩天天出国后，突然给你打来视频。

镜头里是一块巨大牛排。

浩天天：“刚大口吃肉。”

浩天天：“国外健身房没有莱维。”

浩天天：“太安静了，我不习惯。”

他把镜头转向窗外。

浩天天：“不过我走之前，给健身房留下了一个仙女。”]], {
        Choice("hao_jing_tai_who", "问他留下了谁", "浩天天：“静态。她平时不出现，但是她有证。”", 7, { extra = {
            { type = "SET_NPC_AWARENESS", npcId = JING_TAI_ID, value = "HEARD_ABOUT" },
            { type = "SET_NPC_STATE", npcId = JING_TAI_ID,
                value = "一名未登记人物进入人物系统。编号格式异常。" },
        } }),
        Choice("hao_jing_tai_certificate", "她有什么证？", "浩天天：“能在人快不行的时候派上用场的证。”", 7, { extra = {
            { type = "SET_NPC_AWARENESS", npcId = JING_TAI_ID, value = "HEARD_ABOUT" },
            { type = "SET_NPC_STATE", npcId = JING_TAI_ID,
                value = "一名未登记人物进入人物系统。编号格式异常。" },
            } }),
    }, { type = "DEEP", locationIds = { "gym" }, priority = 185,
        ignoreLocationAvailability = true,
        conditions = { requiredEvents = { "hao_departure" },
            requiredFlags = { studying_abroad = true } } }),

    Event("hao_video_foreign_gym", "《国外健身房》", [[视频里，浩天天站在一排标注磅数的哑铃前。
“仙女，我今天举了一个史诗级重量。具体多少不知道。”
“我拒绝换算。”]], {
        Choice("hao_video_weight", "允许史诗使用当地单位", "海外史诗标准正式生效。", 6),
    }, { locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { requiredEvents = { "hao_jing_tai_reveal" }, requiredFlags = { studying_abroad = true } } }),

    Event("hao_video_first_snow", "《第一次下雪》", [[镜头里是一片模糊的白。
“天啊，下雪了。”
下一秒，浩天天在雪里滑了一跤。视频没有剪掉。]], {
        Choice("hao_snow_check", "确认仙女是否完整", "“完整。只是国际局势有点滑。”", 7),
    }, { locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { requiredEvents = { "hao_video_foreign_gym" } } }),

    Event("hao_video_cooking", "《我做饭了》", [[浩天天展示一锅颜色可疑的东西。
“这是鸡胸肉。”
你完全看不出来。
“它生前是。”]], {
        Choice("hao_food_alive", "建议先确认它已经熟了", "浩天天把镜头转向了微波炉。", 6),
        Choice("hao_food_epic", "评价为史诗级料理", "“名媛厨房首秀成功。”", 7),
    }, { locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { requiredEvents = { "hao_video_first_snow" } } }),

    Event("hao_video_friends", "《我好像交到朋友了》", [[镜头外有人叫浩天天的名字。
他转头回应，笑得很自然。
随后对着镜头说：“他们也开始叫我仙女了。”
“文化输出。”]], {
        Choice("hao_culture", "肯定这次文化输出", "仙女称呼完成跨境传播。", 8),
    }, { locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { requiredEvents = { "hao_video_cooking" } } }),

    Event("hao_video_leg_day", "《国外史诗级练腿》", [[浩天天坐在腿举机上：“今天史诗级练腿。”
镜头一转，重量比离开前还轻。
“这边的史诗标准不一样。”]], {
        Choice("hao_foreign_standard", "尊重当地史诗标准", "跨国训练体系保持了高度灵活。", 7),
    }, { locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { requiredEvents = { "hao_video_friends" } } }),

    Event("hao_video_miss_home", "《有一点想家》", [[镜头拍着宿舍窗外。
“今天突然有点想去原来的健身房坐一下。不练，就是坐一下。”
停顿几秒。
“不要告诉我姐。”]], {
        Choice("hao_miss_secret", "替他保密", "你没有告诉露斯，但露斯大概已经知道了。", 10),
        Choice("hao_miss_seat", "原来的位置还空着", "他沉默了一会儿：“那挺好的。”", 10),
    }, { type = "DEEP", locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { minTrust = 60, requiredEvents = { "hao_video_leg_day" } } }),

    Event("hao_remote_live_first", "《你先活一阵子》", [[你最近的身体和生活都不太顺利。浩天天主动发来视频。
“不练就不练。仙女，身体又不是作业。不交不会记过。”
“你先活一阵子。”
说完，他转动镜头：“你看，我把意面煮成一整块了。”]], {
        Choice("hao_live_first", "先活一阵子", "严肃气氛被一整块意面妥善接住。压力下降。", 10, {
            stateDelta = { "stress", -6 },
        }),
    }, { type = "DEEP", locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { minTrust = 70, requiredEvents = { "hao_video_miss_home" } } }),

    Event("hao_lover_epic_photo", "《史诗级拍照》", [[浩天天：“男朋友拍照是不是不用收费？”

玩家：“你以前也没付过。”

浩天天：“那我把本人抵在这里。”

玩家：“暂时不收。”]], {
        Choice("hao_lover_photo_accept", "暂时不收", "浩天天认为本人继续具有抵押价值。", 3),
    }, { type = "DEEP", locationIds = { "gym" }, priority = 129,
        conditions = { requiredRelationshipResult = "LOVER",
            requiredEvents = { "hao_best_friend_route" }, excludedFlags = { studying_abroad = true } } }),

    Event("hao_lover_afraid_abroad", "《其实有一点害怕》", [[浩天天：“我其实有一点害怕。”

玩家：“怕出国？”

浩天天：“怕出去以后，我们就变成以前认识的人。”

玩家：“你每天发视频就不会。”

浩天天：“那你不要嫌我烦。”]], {
        Choice("hao_lover_afraid_promise", "消息可以晚回，但不会不看", "海外男朋友产量获得继续上传许可。", 5),
    }, { type = "DEEP", locationIds = { "gym" }, priority = 131,
        conditions = { minMonthsSinceIntroduction = 23, requiredRelationshipResult = "LOVER",
            requiredEvents = { "hao_lover_epic_photo" }, excludedFlags = { studying_abroad = true } } }),

    Event("hao_lover_last_leg_day", "《最后一次史诗级练腿》", [[浩天天：“这是出国前最后一次史诗级练腿。”

玩家：“只是最后一次练腿？”

浩天天：“都不许说最后一次。”]], {
        Choice("hao_lover_last_continue", "那就等下一次", "这次训练照常完成。最后一次被改名为出国前的一次。", 8),
    }, { locationIds = { "gym" }, conditions = { minMonthsSinceIntroduction = 23,
        requiredRelationshipResult = "LOVER", requiredEvents = { "hao_lover_afraid_abroad" },
        excludedFlags = { studying_abroad = true } } }),

    Event("hao_lover_departure", "《本月没有浩天天》", [[浩天天：“天啊仙女，我真的要走了。”

玩家：“到了给我发消息。”

浩天天：“我会从机场开始发。”

玩家：“不用发那么多。”

浩天天：“异地男朋友不能突然降低产量。”]], {
        Choice("hao_lover_depart_message", "到了给我发消息", "浩天天从机场开始恢复海外男朋友产量。人物状态：国外留学。", 5, { extra = {
            { type = "SET_NPC_LOCATIONS", npcId = NPC_ID, value = {} },
            { type = "SET_NPC_AVAILABILITY", npcId = NPC_ID, temporarilyUnavailable = true },
            { type = "SET_NPC_STATE", npcId = NPC_ID, value = "国外留学。你仍被单独置顶。" },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "studying_abroad", value = true },
        } }),
    }, { type = "DEEP", locationIds = { "gym" }, priority = 171, storyStage = 12,
        conditions = { minMonthsSinceIntroduction = 24, requiredRelationshipResult = "LOVER",
            requiredEvents = { "hao_lover_last_leg_day" }, excludedFlags = { studying_abroad = true } } }),

    Event("hao_lover_jing_tai_reveal", "《国外仙女视频》", [[浩天天：“天啊仙女，海外男朋友试播。”

玩家：“画面很糊。”

浩天天：“感情清楚就行。”

玩家：“镜头转一下。”

浩天天：“你先夸我今天好看。”]], {
        Choice("hao_lover_reveal_static", "今天好看。镜头转一下", "浩天天接受跨国夸奖，并提起留在本地的静态。", 3, { extra = {
            { type = "SET_NPC_AWARENESS", npcId = JING_TAI_ID, value = "HEARD_ABOUT" },
            { type = "SET_NPC_STATE", npcId = JING_TAI_ID, value = "一名未登记人物进入人物系统。编号格式异常。" },
        } }),
    }, { type = "DEEP", locationIds = { "gym" }, priority = 186,
        ignoreLocationAvailability = true, conditions = { requiredRelationshipResult = "LOVER",
            requiredEvents = { "hao_lover_departure" }, requiredFlags = { studying_abroad = true } } }),

    Event("hao_lover_timezones", "《时差不是下线》", [[浩天天：“仙女，我们最近像两个不同时区的软件。”
玩家：“你也很久没回。”
浩天天：“我不知道你什么时候方便。”

玩家：“消息可以晚回，但不能不发。”
浩天天：“收到，恢复海外男朋友产量。”]], {
        Choice("hao_timezones_restore", "消息可以晚回，但不能不发", "海外男朋友恢复产量。", 5),
    }, { type = "DEEP", locationIds = { "gym" }, priority = 150,
        ignoreLocationAvailability = true, conditions = { requiredRelationshipResult = "LOVER",
            minMonthsSinceLastSeen = 2, requiredEvents = { "hao_lover_jing_tai_reveal" } } }),

    Event("hao_lover_foreign_gym", "《国外健身房》", [[浩天天：“这里的人都很壮。”
玩家：“你也不小。”
浩天天：“天啊，跨国夸奖。”

浩天天：“你再说一次，我录下来。”]], {
        Choice("hao_lover_foreign_repeat", "你也不小", "跨国夸奖被正式录音。", 3),
    }, { locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "hao_lover_jing_tai_reveal" } } }),

    Event("hao_lover_photo_direction", "《跨国摄影指导》", [[浩天天发来十二张自拍。
玩家：“第五张最好。”
浩天天：“为什么？”
玩家：“看起来最像你。”

浩天天：“其他十一张是谁？”
玩家：“完全名媛。”]], {
        Choice("hao_lover_photo_fifth", "第五张最好", "其他十一张继续保留完全名媛身份。", 4),
    }, { type = "DEEP", locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { minTrust = 82, requiredRelationshipResult = "LOVER",
            requiredEvents = { "hao_lover_foreign_gym" } } }),

    Event("hao_lover_first_snow", "《第一次下雪》", [[浩天天：“仙女，下雪了。”
玩家：“拍给我看。”
浩天天：“正在拍。”

浩天天：“但是你不在，怎么看都像背景图。”]], {
        Choice("hao_lover_snow_watch", "我在看", "这场雪终于从背景图变成了共同记录。", 3),
    }, { locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "hao_lover_foreign_gym" } } }),

    Event("hao_lover_cooking", "《我做饭了》", [[浩天天：“我做饭了。”
玩家：“能吃吗？”
浩天天：“能吃。”

玩家：“那你进步了。”
浩天天：“但不能因为这个催婚。”]], {
        Choice("hao_lover_food_progress", "先确认真的能吃", "催婚议题暂未进入本次厨房验收。", 2),
    }, { locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "hao_lover_first_snow" } } }),

    Event("hao_lover_friends", "《我好像交到朋友了》", [[浩天天：“我好像交到朋友了。”
玩家：“那我失宠了？”
浩天天：“他们是国外朋友。”

浩天天：“你是仙女总部。”]], {
        Choice("hao_lover_headquarters", "批准海外分部成立", "仙女总部地位保持稳定。", 2),
    }, { locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "hao_lover_cooking" } } }),

    Event("hao_lover_leg_day", "《国外史诗级练腿》", [[浩天天：“今天练腿了。”
玩家：“史诗级吗？”
浩天天：“重量是。”

浩天天：“但是没有免费摄影师，史诗感少了一半。”]], {
        Choice("hao_lover_leg_record", "先欠一张训练照", "跨国摄影订单进入待处理列表。", 2),
    }, { locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "hao_lover_friends" } } }),

    Event("hao_lover_miss_home", "《有一点想家》", [[浩天天：“我有一点想家。”
玩家：“只想家？”
浩天天：“你不要逼一个名媛说两次。”

玩家：“我也想你。”
浩天天：“天啊仙女，你早说。”]], {
        Choice("hao_lover_miss_you", "我也想你", "不用再逼名媛说第二次。", 5, { stateDelta = { "stress", -3 } }),
    }, { type = "DEEP", locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { minTrust = 60, requiredRelationshipResult = "LOVER",
            requiredEvents = { "hao_lover_leg_day" } } }),

    Event("hao_lover_not_disappeared", "《没有突然消失》", [[浩天天：“我以前以为出国以后，很多关系会自然消失。”
玩家：“我们没有。”
浩天天：“因为我每天都在发视频？”

玩家：“因为我每天都在看。”
浩天天：“天啊仙女。”]], {
        Choice("hao_lover_watch_daily", "因为我每天都在看", "这段关系没有被时差自动清理。", 6),
    }, { type = "DEEP", locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { minTrust = 86, requiredRelationshipResult = "LOVER",
            requiredEvents = { "hao_lover_miss_home" } } }),

    Event("hao_lover_live_first", "《你先活一阵子》", [[浩天天：“仙女，你先活一阵子。”
玩家：“这是什么鼓励？”
浩天天：“就是不要急着把自己耗完。”

浩天天：“我还没有回来。”]], {
        Choice("hao_lover_live_wait", "我等你回来", "你决定先不把自己耗完。", 4, { stateDelta = { "stress", -6 } }),
    }, { type = "DEEP", locationIds = { "gym" }, ignoreLocationAvailability = true,
        conditions = { minTrust = 70, requiredRelationshipResult = "LOVER",
            requiredEvents = { "hao_lover_miss_home" } } }),

    Event("hao_lover_next_photo", "《下一张不是你一个人》", [[浩天天：“我回来以后，你还给我拍照吗？”
玩家：“拍。”
浩天天：“这次不能只拍我。”

玩家：“那拍谁？”
浩天天：“拍我们。”]], {
        Choice("hao_lover_next_us", "拍我们", "恋爱结局《下一张不是你一个人》已解锁。", 6, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "overseas_pinned", value = true },
            { type = "SET_NPC_STATE", npcId = NPC_ID, value = "下一张照片不会只拍一个人。" },
        } }),
    }, { type = "FINAL", locationIds = { "gym" }, priority = 175,
        ignoreLocationAvailability = true, relationshipNode = true,
        relationshipNodeText = "时差没有让关系下线，下一张照片会拍两个人。",
        conditions = { minTrust = 92, requiredRelationshipResult = "LOVER",
            requiredEvents = { "hao_lover_live_first", "hao_lover_not_disappeared" } } }),

    Event("hao_lover_overseas_checkin", "《海外置顶》", [[浩天天发来一段没有剪辑的视频。

内容包括当地健身房、半份晚饭，以及一段忘记关掉镜头的天花板。

浩天天：“异地男朋友按时上线。”]], {
        Choice("hao_overseas_checkin_watch", "看完这次视频", "普通的一次联系让时差没有继续扩大。压力下降。", 1, {
            stateDelta = { "stress", -3 },
        }),
    }, { type = "COMMON", locationIds = { "gym" }, priority = 42,
        occupiesMajorSlot = false, ignoreLocationAvailability = true,
        repeatable = true, cooldownMonths = 2,
        conditions = { requiredRelationshipResult = "LOVER",
            requiredFlags = { studying_abroad = true, overseas_pinned = true } } }),

    Event("hao_former_overseas_message", "《普通海外消息》", [[浩天天发来一张国外健身房的照片。

没有男朋友试播，也没有关系确认。

只有一句：“今天这个器械很像国内那个。”]], {
        Choice("hao_former_overseas_reply", "回复一句收到", "普通海外联系被保留下来。", 0),
    }, { type = "COMMON", locationIds = { "gym" }, priority = 24,
        occupiesMajorSlot = false, ignoreLocationAvailability = true,
        repeatable = true, cooldownMonths = 2, formerLoverEvent = true,
        formerLoverCooldownMonths = 2, conditions = { requiredRelationshipResult = "FORMER_LOVER",
            requiredFlags = { keep_ordinary_overseas_videos = true } } }),

    Event("hao_rebuild_friendship", "《拍照权限还在》", [[浩天天发来一张普通训练照片。

浩天天：“男朋友权限没有了。”

浩天天：“但是拍照权限还在，对吧？”]], {
        Choice("hao_rebuild_friend_confirm", "批准恢复群管理员权限", "你们重新以挚友关系留在彼此的生活里。", 3, { extra = {
            { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 80 },
            { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "fairy_inner_circle", value = true },
        } }),
    }, { type = "DEEP", locationIds = { "gym" }, priority = 80,
        ignoreLocationAvailability = true, conditions = {
            requiredFlags = { can_rebuild_friendship = true },
        } }),

    Event("hao_lover_sister_knows", "《姐姐已经知道了》", [[露斯：“你最近怎么一直看手机？”
浩天天：“处理国际事务。”
玩家：“他还没出国。”

露斯：“那就是恋爱了。”
浩天天：“姐姐，你不要处理得这么快。”]], {
        Choice("hao_sister_knows_accept", "她处理得没错", "露斯认为这件事没有继续开会的必要。", 2),
    }, { type = "CROSS", npcIds = { NPC_ID, LU_SI_ID }, locationIds = { "gym", "tennis_court" },
        priority = 30, occupiesMajorSlot = false, conditions = { requiredRelationshipResult = "LOVER",
            requiredAvailableNpcIds = { NPC_ID, LU_SI_ID }, excludedFlags = { studying_abroad = true } } }),

    Event("hao_lover_epic_boyfriend", "《史诗级男朋友》", [[浩天天：“你觉得我像不像一个合格男朋友？”
莱维：“不知道。”
浩天天：“那你观察一下。”

莱维：“先把这组做完。”]], {
        Choice("hao_boyfriend_finish_set", "先把这组做完", "男朋友资格观察进入组间休息。", 2),
    }, { type = "CROSS", npcIds = { NPC_ID, LEVI_ID }, locationIds = { "gym" },
        priority = 29, occupiesMajorSlot = false, conditions = { requiredRelationshipResult = "LOVER",
            requiredAvailableNpcIds = { NPC_ID, LEVI_ID }, excludedFlags = { studying_abroad = true } } }),

    Event("hao_lover_mirror_upgrade", "《镜面主权升级》", [[唐薄：“谈恋爱以后还抢镜子？”
浩天天：“更要抢。”

唐薄：“为什么？”
浩天天：“仙女可能正在看我。”]], {
        Choice("hao_mirror_upgrade_watch", "我确实正在看", "镜面主权获得恋爱用途补充条款。", 2),
    }, { type = "CROSS", npcIds = { NPC_ID, TANG_ID }, locationIds = { "gym" },
        priority = 28, occupiesMajorSlot = false, conditions = { requiredRelationshipResult = "LOVER",
            requiredEvents = { "hao_cross_mirror_sovereignty" },
            requiredAvailableNpcIds = { NPC_ID, TANG_ID }, excludedFlags = { studying_abroad = true } } }),
}

return { Events = Events }
