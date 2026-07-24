local NPC_ID = "levi"

local function Effects(relation, affinity, stateDelta, extra)
    local effects = {
        { type = "ADD_RELATION", npcId = NPC_ID, value = relation },
    }
    if affinity then
        table.insert(effects, {
            type = "ADD_NPC_AFFINITY", npcId = NPC_ID,
            key = affinity[1], value = affinity[2],
        })
    end
    if stateDelta then
        table.insert(effects, {
            type = "STATE_DELTA", target = "liveState." .. stateDelta[1], delta = stateDelta[2],
        })
    end
    for _, effect in ipairs(extra or {}) do table.insert(effects, effect) end
    return effects
end

local function Choice(id, text, feedback, relation, affinity, stateDelta, extra)
    return {
        id = id, text = text,
        resultText = { "莱维关系 " .. (relation >= 0 and "+" or "") .. tostring(relation), feedback },
        effects = Effects(relation, affinity, stateDelta, extra),
    }
end

local function Event(id, title, body, choices, options)
    options = options or {}
    return {
        id = id, title = title, body = body,
        category = "npc", source = "npc", eventCategory = "NPC_EVENT",
        eventNpcId = NPC_ID, eventBadge = "⚠️ 人物事件",
        handlingPriority = options.handlingPriority or "normal",
        type = options.type or "STORY", npcIds = { NPC_ID }, locationIds = { "gym" },
        priority = options.priority or 60, occupiesMajorSlot = options.occupiesMajorSlot ~= false,
        earliestMonth = options.earliestMonth or 1,
        preferredMonth = options.preferredMonth or options.earliestMonth or 1,
        expireMonth = options.expireMonth or 2400, canDefer = true,
        storyStage = options.storyStage,
        conditions = options.conditions or {},
        revealedFlags = options.revealedFlags,
        repeatable = options.repeatable,
        choices = choices,
    }
end

local Events = {
    Event("levi_intro", "《莱维莱维莱维！》", [[力量区突然传来怒吼：“莱维！莱维！莱维！”
杠铃落地。他向空气发表获奖感言：“尽吾志而不可以至，无悔也！”
他走到你面前：“莱维。刚才只是热身。”]], {
        Choice("levi_intro_three", "为什么喊三遍？", "“启动、发力、让所有人记住。”", 5, { "friend", 1 }),
        Choice("levi_intro_classics", "古文不是这么用的", "“能解释失败，就是好古文。”", 6),
        Choice("levi_intro_hello", "你好，莱维", "他愣了一下：“你记名字挺快。”", 5, { "romance", 1 }),
    }, { type = "INTRO", priority = 200, earliestMonth = 1, expireMonth = 2, occupiesMajorSlot = false,
        conditions = { introCompleted = false } }),

    Event("levi_vest", "《新背心不会自己说话》", [[莱维穿着新背心，从你面前经过第六次。
“今天空调是不是有点冷？”]], {
        Choice("levi_vest_notice", "衣服新的？", "“不新，第一次穿而已。”", 4, { "romance", 1 }),
        Choice("levi_vest_again", "你可以再走一遍", "他真的重新走了一遍。", 5, { "friend", 1 }),
        Choice("levi_vest_ignore", "不评价", "十分钟后他主动问：“显肩吗？”", 2),
    }, { earliestMonth = 2, conditions = { introCompleted = true, minTrust = 0, requiredEvents = { "levi_intro" } } }),

    Event("levi_evidence", "《这组必须留下证据》", [[莱维举着手机寻找摄影师。所有人突然开始研究地板。
他看向你：“你手稳吗？”]], {
        Choice("levi_evidence_film", "帮他拍", "“重量成功了，脸失败了，再来。”", 3, { "romance", 1 }, { "energy", -1 }),
        Choice("levi_evidence_real", "不拍也算练过", "“哲学上算，互联网上不算。”", 4, { "friend", 1 }),
        Choice("levi_evidence_tilt", "故意拍歪", "“你的构图攻击性很强。”", 2, nil, { "stress", -2 }),
    }, { earliestMonth = 3, conditions = { introCompleted = true, requiredEvents = { "levi_vest" } } }),

    Event("levi_press_conference", "《失败原因新闻发布会》", [[挑战失败后，莱维立刻发言：
“地板太软，气流不稳定，地球自转也有影响。”]], {
        Choice("levi_press_earth", "地球确实有责任", "地球没有回应，莱维视为默认。", 4, nil, { "stress", -2 }),
        Choice("levi_press_reduce", "重量太大，减一点", "他嘴上拒绝，下一组偷偷卸片。", 5, { "friend", 1 }, { "health", 1 }),
        Choice("levi_press_none", "没人问你", "“你说话像突然断电。”", 3),
    }, { earliestMonth = 4, conditions = { introCompleted = true, requiredEvents = { "levi_evidence" } } }),

    Event("levi_did_you_see", "《你刚才是不是看见了》", [[莱维完成一个新重量，全场无人回头。
他走到你旁边：“你刚才站这里吧？我只是确认视野。”]], {
        Choice("levi_see_praise", "看见了，挺厉害", "“一般，今天状态差。”", 5, { "romance", 1 }, { "stress", -4 }),
        Choice("levi_see_form", "最后一下动作散了", "十分钟后，他偷偷减重重做。", 6, { "friend", 2 }, { "health", 1 }),
        Choice("levi_see_other", "没看，我在看别人", "“别人有什么好看的？”", 3),
    }, { earliestMonth = 5, storyStage = 1, conditions = { minTrust = 20, requiredEvents = { "levi_press_conference" } } }),

    Event("levi_free_coaching", "《免费指导已经开始》", [[莱维突然出现在你身后：“你这个动作有一点问题。”
你：“哪里？”
“整体上。”]], {
        Choice("levi_coach_listen", "认真听", "免费的部分已经持续了二十分钟。", 3, nil, { "energy", 2 }),
        Choice("levi_coach_safe", "只听安全建议", "他删掉了十四分钟人生规划。", 4, { "friend", 1 }, { "health", 1 }),
        Choice("levi_coach_reverse", "反过来纠正他", "“我是在演示错误案例。”", 4, { "friend", 1 }),
    }, { earliestMonth = 6, conditions = { minTrust = 20, requiredEvents = { "levi_did_you_see" } } }),

    Event("levi_gym_situation", "《健身房局势有变》", [[莱维把你拉到饮水机旁：“最近健身房局势复杂。”
他汇报谁没来、谁换计划、谁买了假腰带，以及唐薄昨天练了什么。]], {
        Choice("levi_situation_listen", "继续听", "你获得了一份未经授权的力量区晨报。", 3),
        Choice("levi_situation_boundary", "你不要乱传", "“我在建设公共信息系统。”", 4, { "friend", 1 }),
        Choice("levi_situation_tang", "为什么单独提唐薄？", "“他观察能力有问题，没看我。”", 3),
    }, { earliestMonth = 7, conditions = { minTrust = 20, requiredEvents = { "levi_free_coaching" } } }),

    Event("levi_questioned", "《终于有人向他提问》", [[一个新人向莱维请教器械。莱维讲完动作，又送了十五分钟人生规划。
新人离开后，他若无其事：“我不喜欢教人。”]], {
        Choice("levi_question_smile", "你嘴角已经升天了", "莱维立刻管理了一下表情。", 4),
        Choice("levi_question_clear", "你讲得挺清楚", "“主要是天赋。”", 5, { "romance", 1 }),
        Choice("levi_question_sets", "你自己的组没做", "“坏了。”", 4, { "friend", 1 }),
    }, { earliestMonth = 8, conditions = { minTrust = 20, requiredEvents = { "levi_gym_situation" } } }),

    Event("levi_no_audience", "《没有观众的晚上》", [[健身房空得像已经倒闭。莱维做完一组，没有吼，也没有看镜子。
“今天人怎么这么少？”
“清静不好吗？”
“好。也不用这么好。”]], {
        Choice("levi_audience_film", "我帮你拍", "莱维立刻恢复供电。", 5, { "romance", 1 }),
        Choice("levi_audience_real", "不拍也算练过", "“你又开始讲哲学。”", 7, { "friend", 2 }),
        Choice("levi_audience_stay", "陪他安静练完", "临走前他说：“别告诉别人我今天没吵。”", 8, { "romance", 1 }, nil,
            { { type = "ADD_NPC_AFFINITY", npcId = NPC_ID, key = "friend", value = 1 } }),
    }, { earliestMonth = 9, storyStage = 2, conditions = { minTrust = 40, requiredEvents = { "levi_questioned" } } }),

    Event("levi_likes", "《点赞没有达到训练量》", [[莱维不停刷新视频。
“我不是看点赞。我在监测平台流量。”]], {
        Choice("levi_likes_comment", "点赞评论", "平台流量终于达到最低训练量。", 3, { "romance", 1 }, { "stress", -3 }),
        Choice("levi_likes_phone", "让他放下手机", "“最后刷新一次。”", 5, { "friend", 1 }),
        Choice("levi_likes_analyse", "帮他分析视频", "“开头确实不够抓人。”", 4, nil, nil,
            { { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "joint_filming_unlocked", value = true } }),
    }, { earliestMonth = 10, conditions = { minTrust = 40, requiredEvents = { "levi_no_audience" } } }),

    Event("levi_louder_person", "《来了一个比他更吵的人》", [[力量区出现另一位高音选手。
三分钟后，两人的怒吼已经形成跨器械对话。]], {
        Choice("levi_loud_talk", "你们在交流吗？", "“他先挑衅的。”", 4, nil, { "stress", -2 }),
        Choice("levi_loud_compete", "鼓励莱维压过他", "莱维强行加重，身体拒绝参与竞赛。", 3, nil, { "health", -4 }),
        Choice("levi_loud_leave", "把莱维拉走", "“保护城市噪声标准。”", 6, { "friend", 2 }),
    }, { earliestMonth = 11, conditions = { minTrust = 40, requiredEvents = { "levi_likes" } } }),

    Event("levi_rescue", "《顺手拯救了一条人命》", [[有人动作失控。莱维冲过来扶住杠铃。
危机解除后，他整理背心：“这种重量，我单手也能接。”]], {
        Choice("levi_rescue_thanks", "认真道谢", "“不用搞这么正式。”", 5, { "romance", 1 }),
        Choice("levi_rescue_watch", "你一直在看着吧？", "“公共区域要有安全意识。”", 6, { "friend", 1 }),
        Choice("levi_rescue_public", "当众宣传他的英雄行为", "五分钟后，他已经复述了三遍。", 5, nil, { "stress", -4 }),
    }, { earliestMonth = 12, conditions = { minTrust = 40, requiredEvents = { "levi_louder_person" } } }),

    Event("levi_not_protagonist", "《今晚的主角不是他》", [[全场正在围观别人的新纪录。莱维鼓了三下掌，转身给自己的杠铃加片。
“这不是你今天的重量。”
“临时有点志向。”]], {
        Choice("levi_protagonist_unload", "强行卸片", "“你又不是我教练。”片还是卸了。", 5, { "friend", 2 }, { "health", 3 }),
        Choice("levi_protagonist_spot", "做好保护，让他试", "莱维失败后，第一次没有找理由。", 6, { "romance", 1 }, { "health", -2 }),
        Choice("levi_protagonist_will", "尽吾志吧", "莱维挑战失败，腰也参与了剧情。", 2, nil, { "health", -6 }),
    }, { earliestMonth = 13, storyStage = 3, conditions = { minTrust = 60, requiredEvents = { "levi_rescue" } } }),

    Event("levi_jiahao_video", "《有人叫他嘉豪》", [[一段偷拍视频传开了，标题是《健身房嘉豪大型作法现场》。
莱维模仿视频里的自己：“角度不好，显腿短。”
他笑了一晚上，也一组都没练。]], {
        Choice("levi_jiahao_admit", "别笑了，你很介意", "莱维沉默了。", 6, { "romance", 1 }, { "stress", -4 }),
        Choice("levi_jiahao_defend", "爱表现不等于该被偷拍", "“给人看，不就是让人看吗？”“不是让人踩。”", 8, { "friend", 2 }, { "stress", -6 }),
        Choice("levi_jiahao_quiet", "以后小声一点", "“也是。”接下来一个月，力量区安静得不自然。", -5, nil, nil,
            { { type = "SET_NPC_AVAILABILITY", npcId = NPC_ID, temporarilyUnavailable = true, unavailableMonths = 1 } }),
    }, { earliestMonth = 14, priority = 90, revealedFlags = { jiahao_name_seen = true },
        conditions = { minTrust = 60, requiredEvents = { "levi_not_protagonist" } } }),

    Event("levi_failure_video", "《失败录像禁止流出》", [[莱维挑战失败，冲向手机：“删掉。”
你：“失败不是过程吗？”
“过程不一定要有证据。”]], {
        Choice("levi_failure_delete", "删除", "他确认了三遍回收站。", 4, { "romance", 1 }),
        Choice("levi_failure_review", "保留，仅供复盘", "“只在你手机里？”", 6, { "friend", 1 }),
        Choice("levi_failure_name", "命名为《尽吾志》", "“你早就想好了吧？”", 5, nil, { "stress", -2 }),
    }, { earliestMonth = 15, conditions = { minTrust = 60, requiredEvents = { "levi_jiahao_video" } } }),

    Event("levi_you_remember", "《你居然记得》", [[你提起莱维几个月前失败过的重量。
他愣住：“这个你还记得？”]], {
        Choice("levi_remember_words", "你说过，我就记得", "“你记性是不是太好了？”", 8, { "romance", 2 }),
        Choice("levi_remember_loud", "你说那么大声，很难忘", "“合理。”", 7, { "friend", 2 }),
        Choice("levi_remember_all", "我记得所有人的", "“也是。”", 3),
    }, { earliestMonth = 16, conditions = { minTrust = 60, requiredEvents = { "levi_failure_video" } } }),

    Event("levi_past_name", "《嘉豪是本名》", [[莱维让你帮忙翻旧视频。一张合照闪过，最边缘的人很瘦，低着头。
下面写着：嘉豪。
“本名。莱维是我在这里用的。”]], {
        Choice("levi_past_why", "为什么换名字？", "“那时候想当一个不一样的人。”", 6, { "friend", 1 }),
        Choice("levi_past_quiet", "以前的你很安静", "“安静得有点过头。”", 6, { "friend", 1 }),
        Choice("levi_past_call", "嘉豪", "莱维立刻抬头：“别乱叫。”", 7, { "romance", 1 }),
    }, { earliestMonth = 17, storyStage = 4, priority = 100, revealedFlags = { real_name_revealed = true },
        conditions = { minTrust = 75, requiredEvents = { "levi_you_remember" } } }),

    Event("levi_past_middle", "《原来你也在啊》", [[莱维看着旧合照：“以前有人问我，原来你那天也在啊。”
“他说完就忘了。我没忘。”]], {
        Choice("levi_middle_loud", "所以你现在这么吵？", "“至少不会有人问我来没来。”", 7, { "friend", 2 }),
        Choice("levi_middle_hurt", "那句话挺伤人的", "“也没严重到能生气。”", 8, { "romance", 1 }),
        Choice("levi_middle_seen", "现在没人漏得掉你", "“效果确实有点过头。”", 6),
    }, { earliestMonth = 18, conditions = { minTrust = 75, requiredEvents = { "levi_past_name" } } }),

    Event("levi_past_center", "《一个敢站在中间的人》", [[第一次办卡时，前台问他叫什么。
“我本来想说嘉豪。后来突然想，能不能先当另一个人。”
“一个敢站在镜子中间的人。”]], {
        Choice("levi_center_both", "嘉豪和莱维都是你", "“标准答案，但不算废话。”", 9, { "romance", 1 }),
        Choice("levi_center_gear", "莱维是嘉豪练出来的装备", "“这件装备现在有点超载。”", 8, { "friend", 1 }),
        Choice("levi_center_private", "私下可以叫你嘉豪吗？", "“偶尔。”", 9, { "romance", 2 }, nil,
            { { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "private_name_unlocked", value = true } }),
    }, { earliestMonth = 19, conditions = { minTrust = 75, requiredEvents = { "levi_past_middle" } } }),

    Event("levi_final_route", "《你到底在看什么》", [[今天所有人都围着莱维。散场后，他却没有走。
“他们看见的都是莱维。你知道嘉豪是谁。”
“所以你到底在看哪个？”]], {
        Choice("levi_route_lover", "两个都看", "他沉默片刻：“那我突然不知道该表演哪个。”", 8, { "romance", 2 }, nil, {
            { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "LOVER" },
            { type = "ADD_SHARED_EXPERIENCE", npcId = NPC_ID, value = {
                id = "levi_lover_unlocked", type = "RELATIONSHIP", text = "唯一不需要抢的镜头",
            } },
        }),
        Choice("levi_route_friend", "看那个失败后还会偷看录像的人", "“安全监控是吧？”", 8, { "friend", 2 }, nil, {
            { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" },
            { type = "ADD_SHARED_EXPERIENCE", npcId = NPC_ID, value = {
                id = "levi_friend_unlocked", type = "RELATIONSHIP", text = "杠铃旁的目击证人",
            } },
        }),
        Choice("levi_route_wait", "我还没想清楚", "“也对。我这个人信息量比较大。”", 0),
    }, { type = "FINAL", earliestMonth = 20, priority = 120, conditions = {
        minTrust = 80, requiredEvents = { "levi_past_center" },
    } }),

    Event("levi_lover_public_take", "《官宣需要重拍十八次》", [[莱维提出拍双人训练视频。
第十一次时，你已经失去灵魂。]], {
        Choice("levi_public_finish", "陪他拍完", "第十八条终于通过莱维质检。", 4, { "romance", 1 }, { "energy", -4 }),
        Choice("levi_public_ad", "我们在恋爱，不是拍广告", "“关系也需要视觉管理。”", 6, { "romance", 1 }),
        Choice("levi_public_natural", "直接发布最自然的一条", "评论区反响异常好。莱维开始怀疑前十七条。", 6, { "romance", 1 }, { "stress", -3 }),
    }, { earliestMonth = 21, conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "levi_final_route" } } }),

    Event("levi_lover_jealous", "《你夸别人时，他又开始热身》", [[你夸了别人。莱维开始绑腰带：
“我没有吃醋。我只是临时准备刷新纪录。”]], {
        Choice("levi_jealous_explain", "夸别人不等于不喜欢你", "“我知道。”他终于把片卸了。", 6, { "romance", 1 }, { "health", 2 }),
        Choice("levi_jealous_name", "你就是吃醋了", "“我只是在竞争。”", 5, { "romance", 1 }),
        Choice("levi_jealous_praise", "立刻补夸", "莱维停止加片，但病因仍在。", 3),
    }, { earliestMonth = 22, conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "levi_lover_public_take" } } }),

    Event("levi_lover_private", "《今天不公开》", [[莱维修好合照，却迟迟不发。
“训练视频别人骂就骂。这个不一样。”]], {
        Choice("levi_private_respect", "尊重他不发布", "手机被扣下，关系没有被拿去做流量测试。", 7, { "romance", 1 }, { "stress", -5 }),
        Choice("levi_private_later", "约定以后再发", "他把照片存进了一个名字很长的草稿箱。", 6, { "romance", 1 }),
        Choice("levi_private_hide", "认为他在隐藏你", "你们吵了一架，照片继续躺着。", -2),
    }, { earliestMonth = 23, conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "levi_lover_jealous" } } }),

    Event("levi_lover_only_you", "《今天这组只给你看》", [[清晨的健身房没人。莱维完成新重量，没有看手机。
他只看向你：“怎么样？”]], {
        Choice("levi_only_great", "很厉害", "“具体一点。”", 6, { "romance", 1 }),
        Choice("levi_only_hug", "指出问题后抱他", "“你的反馈体系很复杂。”", 8, { "romance", 1 }, { "health", 2 }),
        Choice("levi_only_post", "你不发吗？", "“明天再发，今天算内部消息。”", 7, { "romance", 1 }),
    }, { earliestMonth = 24, conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "levi_lover_private" } } }),

    Event("levi_lover_not_monitor", "《被看见不是被监管》", [[莱维状态不好，仍想挑战重量。
他看着你，等你替他决定。]], {
        Choice("levi_monitor_decide", "替他决定训练内容", "训练安全了，莱维觉得自己被接管了。", -3, nil, { "health", 2 }),
        Choice("levi_monitor_risk", "说明风险，让他自己决定", "他主动减重。", 7, { "romance", 1 }, { "health", 3 }),
        Choice("levi_monitor_safe", "陪他完成安全版本", "没有纪录，但这组确实发生过。", 6, { "romance", 1 }, { "health", 2 }),
    }, { earliestMonth = 25, conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "levi_lover_only_you" } } }),

    Event("levi_lover_ending", "《散场以后，灯还亮着》", [[今天莱维获得了全场的注意。离开时，他仍在复述每个人的反应。
说到一半，他突然停下：“你今天开心吗？”]], {
        Choice("levi_lover_ending_stay", "告诉他今天的感受", "第二天他仍然喊三遍，喊完会回头确认你有没有跟上。", 8, { "romance", 1 }, nil,
            { { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "lover_ending_completed", value = true } }),
    }, { type = "DEEP", earliestMonth = 26, priority = 110,
        conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "levi_lover_not_monitor" } } }),

    Event("levi_friend_phone", "《把手机给我》", [[莱维状态极差，却递来手机：“帮我拍。”
你没有接：“今天手机归我。”]], {
        Choice("levi_phone_take", "收走手机，禁止挑战", "他骂了两句，身体表示感谢。", 7, { "friend", 1 }, { "health", 4 }),
        Choice("levi_phone_safe", "只拍安全重量", "镜头有了，急诊没有。", 5, { "friend", 1 }, { "health", 2 }),
        Choice("levi_phone_normal", "照常拍摄", "视频拍到了，风险也拍到了。", 2, nil, { "health", -4 }),
    }, { earliestMonth = 21, conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "levi_final_route" } } }),

    Event("levi_friend_not_audience", "《朋友不是固定观众》", [[你几次没有回复训练视频。
莱维阴阳怪气：“最近挺忙啊，大人物。”]], {
        Choice("levi_friend_boundary", "我不可能每条都回复", "“那我发，你有空再看。”", 8, { "friend", 1 }),
        Choice("levi_friend_reply", "逐条补回复", "你完成了一次无薪平台审核。", 3, nil, { "energy", -4 }),
        Choice("levi_friend_failure", "发自己的失败录像", "莱维立刻开始分析动作。", 6, { "friend", 1 }, { "health", 1 }),
    }, { earliestMonth = 22, conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "levi_friend_phone" } } }),

    Event("levi_friend_broadcast", "《他把你的事情广播出去了》", [[莱维把你的训练成果告诉了所有人。
你进门时，突然收到集体祝贺。]], {
        Choice("levi_broadcast_ask", "要求以后先问你", "莱维第一次意识到，不是所有人都想当焦点。", 7, { "friend", 1 }),
        Choice("levi_broadcast_enjoy", "享受宣传", "你的训练成果获得了莱维牌扩音服务。", 5),
        Choice("levi_broadcast_gossip", "现场编造莱维八卦反击", "双方签订信息停火协议。", 6, { "friend", 1 }, { "stress", -3 }),
    }, { earliestMonth = 23, conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "levi_friend_not_audience" } } }),

    Event("levi_friend_no_reason", "《今天不需要讲道理》", [[莱维明显遇到了生活问题，却疯狂加片。
“没事。今天状态特别好。”]], {
        Choice("levi_reason_stay", "不追问，陪他训练", "结束后，他主动开口。", 8, { "friend", 1 }, { "stress", -5 }),
        Choice("levi_reason_call", "直接指出他在逃避", "两人大吵一架，最后说出真相。", 6, { "friend", 1 }),
        Choice("levi_reason_heavy", "陪他继续加重", "问题没有变轻，杠铃也没有。", 2, nil, { "health", -5 }),
    }, { earliestMonth = 24, conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "levi_friend_broadcast" } } }),

    Event("levi_friend_old_video", "《失败录像永久保存》", [[莱维找到早期训练录像。画面里的他动作混乱，像在争夺杠铃继承权。
他准备删除。]], {
        Choice("levi_old_keep", "留着，证明你以前更吵", "他发现这个论点无法反驳。", 6, { "friend", 1 }),
        Choice("levi_old_compare", "制作今昔对比", "他第一次公开不完美的旧版本。", 8, { "friend", 1 }),
        Choice("levi_old_delete", "尊重他删除", "录像消失了，发生过的训练没有。", 5, { "friend", 1 }),
    }, { earliestMonth = 25, conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "levi_friend_no_reason" } } }),

    Event("levi_friend_ending", "《别看我，帮我看杠》", [[莱维准备挑战重要重量，周围全是手机。
他叫你站到保护位：“他们负责拍。你负责别让我死。”]], {
        Choice("levi_friend_ending_spot", "站到保护位", "第三声没有出现。结束后，他先问你有没有被碰到。", 8, { "friend", 1 }, { "health", 2 },
            { { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "friend_ending_completed", value = true } }),
    }, { type = "DEEP", earliestMonth = 26, priority = 110,
        conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "levi_friend_old_video" } } }),

    Event("levi_gym_echo", "《莱维今天换了新东西》", [[他穿着新鞋经过你面前七次。
第八次直接问：“你眼睛今天是不是不舒服？”]], {
        Choice("levi_echo_notice", "鞋新的？", "“不新，今天第一次让人看见。”", 3, { "romance", 1 }),
        Choice("levi_echo_form", "鞋没问题，动作有一点", "他立刻要求提供完整检测报告。", 4, { "friend", 1 }),
        Choice("levi_echo_again", "你再走一遍", "他走了两遍，防止你漏看。", 2),
    }, { type = "COMMON", earliestMonth = 2, priority = 1, occupiesMajorSlot = false,
        repeatable = true, conditions = { introCompleted = true, maxTrust = 79 } }),
}

for _, event in ipairs(Events) do
    if event.id == "levi_final_route" then
        event.choices[3].effects = {
            { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 79 },
        }
        event.choices[3].resultText = { "仍然保持亲近", "“也对。我这个人信息量比较大。”" }
        event.choices[3].deferEventCompletion = true
        break
    end
end

return { Events = Events }
