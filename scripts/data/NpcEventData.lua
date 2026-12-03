local NPC_ID = "levi"
local TANG_BO_ID = "tang_bo"

local function HearAboutTangBo()
    return {
        { type = "SET_NPC_AWARENESS", npcId = TANG_BO_ID, value = "HEARD_ABOUT" },
        { type = "SET_NPC_STATE", npcId = TANG_BO_ID,
            value = "似乎是莱维特别在意的一个观众。" },
    }
end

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

local function Choice(id, text, feedback, relation, affinity, stateDelta, extra, presentation)
    presentation = presentation or {}
    return {
        id = id, text = text,
        resultText = { "莱维关系 " .. (relation >= 0 and "+" or "") .. tostring(relation), feedback },
        effects = Effects(relation, affinity, stateDelta, extra),
        relationshipRoute = presentation.relationshipRoute,
        consequenceHint = presentation.consequenceHint,
    }
end

local function Event(id, title, body, choices, options)
    options = options or {}
    return {
        id = id, title = title, body = body,
        category = "npc", source = "npc", eventCategory = "NPC_EVENT",
        eventNpcId = NPC_ID, eventBadge = "♟ 人物事件",
        handlingPriority = options.handlingPriority or "normal",
        type = options.type or "STORY", npcIds = options.npcIds or { NPC_ID }, locationIds = { "gym" },
        priority = options.priority or 60, occupiesMajorSlot = options.occupiesMajorSlot ~= false,
        earliestMonth = options.earliestMonth or 1,
        preferredMonth = options.preferredMonth or options.earliestMonth or 1,
        expireMonth = options.expireMonth or 2400, canDefer = true,
        storyStage = options.storyStage,
        conditions = options.conditions or {},
        revealedFlags = options.revealedFlags,
        repeatable = options.repeatable,
        relationshipNode = options.relationshipNode == true,
        relationshipNodeText = options.relationshipNodeText,
        openingCandidate = options.openingCandidate == true,
        awarenessReveals = options.awarenessReveals,
        choices = choices,
    }
end

local Events = {
    Event("levi_intro", "《莱维莱维莱维！》", [[莱维正在卧推。杠铃被人从后面扶回架上，他立刻坐起来：“莱维！莱维！莱维！”
保护他的会员说：“刚才我拉了挺多。”莱维没有听见。
他走向你：“莱维。刚才一百四，随便热一下。”杠铃两边似乎不是一百四。]], {
        Choice("levi_intro_three", "为什么喊三遍？", "“启动、发力、让所有人记住。”", 5, { "friend", 1 }),
        Choice("levi_intro_ninety", "刚才真有一百四？", "莱维看向远方：“按训练感受算，有。”", 5),
        Choice("levi_intro_blank", "闭嘴、微笑、放空", "你保持微笑，意识已经离开卧推区。", 1, nil, { "stress", -1 }),
        Choice("levi_intro_join", "加入，成为莱维", "你看向杠铃：“这至少一百。”莱维认真看你：“你懂训练。”", 6, nil, { "stress", -2 }, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
    }, { type = "INTRO", priority = 200, earliestMonth = 1, expireMonth = 2400, occupiesMajorSlot = false,
        openingCandidate = true,
        conditions = { introCompleted = false } }),

    Event("levi_vest", "《他推过一百二》", [[有人随口问莱维：“你卧推多少？”
莱维没有任何停顿：“一百二。”
你记得他刚才一百还需要保护。]], {
        Choice("levi_vest_notice", "你刚才不是一百吗？", "“刚才是疲劳状态。”", 4, { "friend", 1 }),
        Choice("levi_vest_again", "？我记得是一百二", "莱维看向你：“差不多，状态好。”", 5, nil, nil, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
        Choice("levi_vest_ignore", "闭嘴、微笑、放空", "数字仍在膨胀，你选择不参与统计。", 1, nil, { "stress", -1 }),
    }, { earliestMonth = 2, conditions = { introCompleted = true, minTrust = 0, requiredEvents = { "levi_intro" } } }),

    Event("levi_evidence", "《每一片都要说出来》", [[莱维连续第三次躺上卧推凳。腿日仍停留在口头计划。
他装上一片：“现在六十。”又装一片：“现在一百二。”
最后一片装完，他转向附近所有人：“今天不冲，保守一点。”
没有人问。]], {
        Choice("levi_evidence_film", "提醒他还没开始推", "“心理上已经开始了。”", 4),
        Choice("levi_evidence_real", "帮他向全场播报", "“莱维准备保守地震撼大家。”", 5, nil, nil, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
        Choice("levi_evidence_tilt", "闭嘴、微笑、放空", "你目睹了重量加载全过程，没有发表声明。", 1, nil, { "stress", -1 }),
    }, { earliestMonth = 3, conditions = { introCompleted = true, requiredEvents = { "levi_vest" } } }),

    Event("levi_press_conference", "《纸包鸡首次显形》", [[莱维穿着紧身背心，上半身充血明显。
他起身去拿水时，两条腿显得像是临时借来的。
“最近主要在优化上肢比例。”]], {
        Choice("levi_press_earth", "你是不练腿吗？", "“腿一直参与日常生活。”", 5, { "friend", 1 }),
        Choice("levi_press_reduce", "上肢比例确实越来越大", "“你观察得很专业。”", 4),
        Choice("levi_press_none", "加入，成为莱维", "“腿练太大会影响裤型。”莱维点头：“终于有人理解审美。”", 5, nil, { "stress", -2 }, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
    }, { earliestMonth = 4, conditions = { introCompleted = true, requiredEvents = { "levi_evidence" } } }),

    Event("levi_did_you_see", "《你刚才是不是看见了》", [[莱维完成一个新重量，全场无人回头。
他走到你旁边：“你刚才站这里吧？我只是确认视野。”]], {
        Choice("levi_see_praise", "看见了，挺厉害", "“一般，今天状态差。”", 5, { "romance", 1 }, { "stress", -4 }),
        Choice("levi_see_form", "最后一下动作散了", "十分钟后，他偷偷减重重做。", 6, { "friend", 2 }, { "health", 1 }),
        Choice("levi_see_other", "没看，我在看别人", "“别人有什么好看的？”", 3),
    }, { earliestMonth = 5, storyStage = 1, conditions = { minTrust = 20, requiredEvents = { "levi_press_conference" } } }),

    Event("levi_free_coaching", "《今天本来练腿》", [[莱维走进健身房：“今天腿日。”
十分钟后，他躺上卧推凳。
你：“不是练腿吗？”
“卧推需要腿驱。”]], {
        Choice("levi_coach_listen", "把他拖去深蹲架", "“训练计划需要尊重身体反馈。”", 5, { "friend", 2 }, { "health", 1 }),
        Choice("levi_coach_safe", "闭嘴、微笑、放空", "你接受了胸部也属于下肢训练体系。", 1, nil, { "stress", -1 }),
        Choice("levi_coach_reverse", "加入，成为莱维", "“那我也练腿驱。”你在旁边躺下。", 5, nil, { "stress", -2 }, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
    }, { earliestMonth = 6, conditions = { minTrust = 20, requiredEvents = { "levi_did_you_see" } } }),

    Event("levi_gym_situation", "《健身房局势有变》", [[莱维把你拉到饮水机旁。
“最近健身房局势复杂。”
“有人换计划，有人假装练腿，还有人看见别人新纪录都不鼓掌。”
你：“最后一个是谁？”
莱维：“<link url="npc:tang_bo">唐薄</link>。”
他停了一下，又补充：“也没什么。主要是她观察能力不行。”]], {
        Choice("levi_situation_listen", "继续听", "莱维完成了一次无人授权的公共信息广播。", 3,
            { "friend", 1 }, nil, HearAboutTangBo()),
        Choice("levi_situation_boundary", "你不要乱传", "“我在建设公共信息系统。”", 4,
            nil, nil, HearAboutTangBo()),
        Choice("levi_situation_tang", "为什么单独提唐薄？", "“她观察能力有问题，没看我。”", 3,
            nil, nil, HearAboutTangBo()),
    }, { earliestMonth = 7, storyStage = 1, revealedFlags = { tang_bo_name_heard = true },
        awarenessReveals = { tang_bo = "HEARD_ABOUT" },
        conditions = { minTrust = 20, requiredEvents = { "levi_free_coaching" } } }),

    Event("levi_questioned", "《半程也是一种全程》", [[莱维完成一次只下降到一半的卧推，坐起来宣布：“一百四拿下。”]], {
        Choice("levi_question_smile", "杠铃只走了一半", "“我主要练锁定。”", 5, { "friend", 1 }),
        Choice("levi_question_clear", "恭喜一百四厘米", "莱维沉默两秒：“你今天攻击性很强。”", 5),
        Choice("levi_question_sets", "加入，成为莱维", "你鼓掌：“动作幅度非常节能。”莱维：“高水平训练都讲效率。”", 6, nil, { "stress", -2 }, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
    }, { earliestMonth = 8, conditions = { minTrust = 20, requiredEvents = { "levi_gym_situation" } } }),

    Event("tang_bo_intro", "《那个观察能力有问题的人》", [[唐薄第一次进入健身房。
莱维原本在说话，看见她后突然挺胸、加片，声音提高一个档位。
“今天随便推一下。”
你：“她就是唐薄？”
莱维：“谁？”
你：“你已经看她三次了。”
莱维：“我在看她旁边的片。”]], {
        Choice("tang_bo_intro_notice", "向唐薄点头", "唐薄回了一个很轻的点头。莱维当场多做了一组。", 4),
        Choice("tang_bo_intro_plates", "帮莱维看她旁边的片", "你确认了，那些片从头到尾没有移动过。", 5,
            { "friend", 1 }),
        Choice("tang_bo_intro_ask", "你不是说她观察能力不行？", "“现在看起来有进步空间。”", 4),
    }, { type = "INTRO", npcIds = { NPC_ID, TANG_BO_ID }, earliestMonth = 9,
        priority = 180, storyStage = 2, occupiesMajorSlot = false,
        conditions = { introCompleted = true, minTrust = 40,
            requiredFlags = { tang_bo_name_heard = true },
            requiredEvents = { "levi_questioned" } } }),

    Event("levi_no_audience", "《没有观众的晚上》", [[健身房空得像已经倒闭。莱维做完一组，没有吼，也没有看镜子。
“今天人怎么这么少？”
“清静不好吗？”
“好。也不用这么好。”]], {
        Choice("levi_audience_film", "我帮你拍", "莱维立刻恢复供电。", 5, { "romance", 1 }),
        Choice("levi_audience_real", "不拍也算练过", "“你又开始讲哲学。”", 7, { "friend", 2 }),
        Choice("levi_audience_stay", "陪他安静练完", "临走前他说：“别告诉别人我今天没吵。”", 8, { "romance", 1 }, nil,
            { { type = "ADD_NPC_AFFINITY", npcId = NPC_ID, key = "friend", value = 1 } }),
    }, { earliestMonth = 10, storyStage = 2, conditions = { minTrust = 40, requiredEvents = { "tang_bo_intro" } } }),

    Event("levi_likes", "《小美进入力量区》", [[一名漂亮女生走进力量区。莱维立刻挺胸、收腹、加片、提高音量，
并把原本的十次组改成一次极限。
他小声对你说：“帮我保护，但别太明显。”]], {
        Choice("levi_likes_comment", "你是训练还是求偶？", "“我在展示综合运动能力。”", 5),
        Choice("levi_likes_phone", "闭嘴、微笑、放空", "你站在保护位，目睹自然界经典行为。", 1, nil, { "stress", -1 }),
        Choice("levi_likes_analyse", "加入，成为莱维", "你向附近宣布：“大家让一下，莱维准备做日常重量。”", 6, nil, { "stress", -2 }, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
    }, { earliestMonth = 10, conditions = { minTrust = 40, requiredEvents = { "levi_no_audience" } } }),

    Event("levi_louder_person", "《他只是在看器械》", [[莱维连续三次看向远处的小美。
你：“你在看什么？”
“看她旁边的器械空没空。”
你：“那是墙。”]], {
        Choice("levi_loud_talk", "继续拆穿", "“我在看墙面结构。”", 5, { "friend", 1 }),
        Choice("levi_loud_compete", "闭嘴、微笑、放空", "墙面结构今天格外迷人。", 1, nil, { "stress", -1 }),
        Choice("levi_loud_leave", "加入，成为莱维", "你也看过去：“墙不错。”莱维：“你也觉得？”", 5, nil, { "stress", -2 }, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
    }, { earliestMonth = 11, conditions = { minTrust = 40, requiredEvents = { "levi_likes" } } }),

    Event("levi_rescue", "《小美问他能推多少》", [[健身房里，一个女生随口问：“你卧推多少？”
莱维回答：“正常一百二，状态好一百四。”
你刚刚亲手保护了他的八十。]], {
        Choice("levi_rescue_thanks", "咳嗽", "莱维提高音量：“以前一百二。”", 4),
        Choice("levi_rescue_watch", "告诉她真实重量", "莱维：“训练数据属于个人隐私。”", 3, { "friend", 2 }),
        Choice("levi_rescue_public", "闭嘴、微笑、放空", "你亲眼看见八十公斤完成了品牌升级。", 1, nil, { "stress", -1 }),
        Choice("levi_rescue_join", "加入，成为莱维", "你补充：“他今天状态很差，平时更大。”莱维眼里出现战友之情。", 7, nil, { "stress", -2 }, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
    }, { earliestMonth = 12, conditions = { minTrust = 40, requiredEvents = { "levi_louder_person" } } }),

    Event("levi_chest_news", "《胸部充血新闻》", [[练完胸后，莱维在镜子前反复侧身。
“今天胸有点太满了。这件衣服可能限制发挥。”]], {
        Choice("levi_chest_clothes", "衣服确实辛苦", "莱维又换了一个角度确认。", 4),
        Choice("levi_chest_legs", "腿看起来没有受到限制", "“上下肢发展阶段不同。”", 5, { "friend", 1 }),
        Choice("levi_chest_join", "加入，成为莱维", "你也开始侧身：“我这边也有一点失控。”", 5, nil, { "stress", -2 }, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
    }, { earliestMonth = 13, conditions = { minTrust = 40, requiredEvents = { "levi_rescue" } } }),

    Event("levi_not_protagonist", "《今晚的主角不是他》", [[全场正在围观别人的深蹲纪录。莱维鼓了三下掌：“腿练太大也不一定协调。”
随后他回到卧推区疯狂加片。
你：“这不是你今天的重量。”
“小美刚才往这边看了。”]], {
        Choice("levi_protagonist_unload", "把片卸下来", "“你不能因为嫉妒我的志向，就限制我。”", 5, { "friend", 2 }, { "health", 3 }),
        Choice("levi_protagonist_spot", "做好保护", "莱维失败后立即说：“她刚才走动，影响我起桥。”", 5, nil, { "health", -2 }),
        Choice("levi_protagonist_blank", "闭嘴、微笑、放空", "你眼看一场求偶行为进入医疗风险阶段。", 1, nil, { "stress", -1 }),
        Choice("levi_protagonist_will", "加入，成为莱维", "你向周围大喊：“莱维今天保守冲一百！”莱维重新躺下：“尽吾志！”", 5, nil, { "health", -5 }, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
    }, { earliestMonth = 14, storyStage = 3, conditions = { minTrust = 60, requiredEvents = { "levi_chest_news" } } }),

    Event("levi_score_inflation", "《他的成绩出现通货膨胀》", [[你发现莱维的卧推成绩每讲一次都会增加。
第一次是八十，第二次是一百四，刚才已经变成“一百差一点”。]], {
        Choice("levi_inflation_audit", "让他统一口径", "“不同阶段不能横向比较。”", 6, { "friend", 1 }),
        Choice("levi_inflation_join", "替他更新成一百一", "莱维认真思考：“也不能太离谱。”", 5, nil, { "stress", -2 }, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
        Choice("levi_inflation_blank", "闭嘴、微笑、放空", "莱维的卧推成绩成功跑赢通货膨胀。", 1, nil, { "stress", -1 }),
    }, { earliestMonth = 15, conditions = { minTrust = 60, requiredEvents = { "levi_not_protagonist" } } }),

    Event("levi_jiahao_video", "《有人叫他嘉豪》", [[一段偷拍视频传开了，标题是《健身房嘉豪大型作法现场》。
莱维模仿视频里的自己：“角度不好，显腿短。”
他笑了一晚上，也一组都没练。]], {
        Choice("levi_jiahao_admit", "别笑了，你很介意", "莱维沉默了。", 6, { "romance", 1 }, { "stress", -4 }),
        Choice("levi_jiahao_defend", "爱表现不等于该被偷拍", "“给人看，不就是让人看吗？”“不是让人踩。”", 8, { "friend", 2 }, { "stress", -6 }),
        Choice("levi_jiahao_quiet", "以后小声一点", "“也是。”接下来一个月，力量区安静得不自然。", -5, nil, nil,
            { { type = "SET_NPC_AVAILABILITY", npcId = NPC_ID, temporarilyUnavailable = true, unavailableMonths = 1 } }),
    }, { earliestMonth = 16, priority = 90, revealedFlags = { jiahao_name_seen = true },
        conditions = { minTrust = 60, requiredEvents = { "levi_score_inflation" } } }),

    Event("levi_failure_video", "《失败录像禁止流出》", [[莱维挑战失败，冲向手机：“删掉。”
你：“失败不是过程吗？”
“过程不一定要有证据。”]], {
        Choice("levi_failure_delete", "删除", "他确认了三遍回收站。", 4, { "romance", 1 }),
        Choice("levi_failure_review", "问他愿不愿意一起复盘", "莱维点头：“那就一起看一遍，看完删掉。”", 6, { "friend", 1 }),
        Choice("levi_failure_name", "删掉录像，给训练写个标题", "莱维看到《尽吾志》：“你早就想好了吧？”", 5, nil, { "stress", -2 }),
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
        }, {
            relationshipRoute = "lover",
            consequenceHint = "关系将进入恋人路线，之后无法改为挚友",
        }),
        Choice("levi_route_friend", "看那个失败后还会偷看录像的人", "“安全监控是吧？”", 8, { "friend", 2 }, nil, {
            { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" },
            { type = "ADD_SHARED_EXPERIENCE", npcId = NPC_ID, value = {
                id = "levi_friend_unlocked", type = "RELATIONSHIP", text = "杠铃旁的目击证人",
            } },
        }, {
            relationshipRoute = "friend",
            consequenceHint = "关系将进入挚友路线，之后无法改为恋人",
        }),
        Choice("levi_route_wait", "我还没想清楚", "“也对。我这个人信息量比较大。”", 0, nil, nil, nil, {
            consequenceHint = "暂不分流，之后仍有机会决定",
        }),
    }, { type = "FINAL", earliestMonth = 20, priority = 120, conditions = {
        minTrust = 80, requiredEvents = { "levi_past_center" },
    }, relationshipNode = true,
        relationshipNodeText = "这次选择会改变你和莱维之后的相处方式。" }),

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
        Choice("levi_only_hug", "指出问题，再问他要不要拥抱", "莱维点头：“你的反馈体系很复杂。”", 8, { "romance", 1 }, { "health", 2 }),
        Choice("levi_only_post", "你不发吗？", "“明天再发，今天算内部消息。”", 7, { "romance", 1 }),
    }, { earliestMonth = 24, conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "levi_lover_private" } } }),

    Event("levi_lover_not_monitor", "《被看见不是被监管》", [[莱维状态不好，仍想挑战重量。
他看着你，等你替他决定。]], {
        Choice("levi_monitor_decide", "替他决定训练内容", "训练安全了，莱维觉得自己被接管了。", -3, nil, { "health", 2 }),
        Choice("levi_monitor_risk", "说明风险，让他自己决定", "他主动减重。", 7, { "romance", 1 }, { "health", 3 }),
        Choice("levi_monitor_safe", "陪他完成安全版本", "没有纪录，但这组确实发生过。", 6, { "romance", 1 }, { "health", 2 }),
    }, { earliestMonth = 25, conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "levi_lover_only_you" } } }),

    Event("levi_lover_wall", "《当着对象的面看墙》", [[莱维第三次看向远处的小美。
你：“墙好看吗？”
“主要看消防通道。”]], {
        Choice("levi_wall_boundary", "明确表达不舒服", "莱维不再狡辩：“行，我收敛。”", 7, { "romance", 1 }),
        Choice("levi_wall_blank", "闭嘴、微笑、放空", "你开始思考消防通道是否值得分手。", -1, nil, { "stress", -1 }),
        Choice("levi_wall_join", "加入，成为莱维", "你也看过去：“消防做得确实不错。”", 5, nil, { "stress", -2 }, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
    }, { earliestMonth = 26, conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "levi_lover_not_monitor" } } }),

    Event("levi_lover_honest_weight", "《对象在场，口径收缩》", [[有人问莱维：“你卧推多少？”
莱维看了你一眼：“一百二多。”
这是他第一次报出接近真实的数字。]], {
        Choice("levi_honest_ninety", "今天怎么不说一百四？", "“关系稳定以后，不需要过度包装。”", 7, { "romance", 1 }),
        Choice("levi_honest_join", "帮他报一百四", "莱维：“你不要带坏我。”", 5, nil, nil, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
        Choice("levi_honest_silent", "什么也不说", "莱维看向你：“是不是进步很大？”", 6),
    }, { earliestMonth = 27, conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "levi_lover_wall" } } }),

    Event("levi_lover_ending", "《散场以后，灯还亮着》", [[今天莱维获得了全场的注意。离开时，他仍在复述每个人的反应。
说到一半，他突然停下：“你今天开心吗？”]], {
        Choice("levi_lover_ending_stay", "告诉他今天的感受", "第二天他仍然喊三遍，喊完会回头确认你有没有跟上。", 8, { "romance", 1 }, nil,
            { { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "lover_ending_completed", value = true } }),
    }, { type = "DEEP", earliestMonth = 28, priority = 110,
        conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "levi_lover_honest_weight" } } }),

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

    Event("levi_friend_weight_audit", "《卧推成绩审计》", [[你拿出记录：“你到底能推多少？”
莱维：“看统计口径。”
你：“标准动作。”
莱维沉默：“一百二五。”]], {
        Choice("levi_audit_truth", "终于说实话了", "“这是内部审计口径。”", 7, { "friend", 1 }),
        Choice("levi_audit_brand", "对外还是一百四", "“朋友就该维护品牌。”", 5, nil, nil, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
        Choice("levi_audit_notice", "把一百二五写进健身房公告", "莱维试图抢走记录。", 5, nil, { "stress", -2 }),
    }, { earliestMonth = 26, conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "levi_friend_old_video" } } }),

    Event("levi_friend_leg_court", "《腿日终于开庭》", [[你堵在卧推区入口：“今天练腿。”
莱维：“我膝盖有预感。”
你：“你的膝盖没有发言权。”]], {
        Choice("levi_leg_complete", "陪他完成腿日", "第二天，莱维走路像刚学会使用双腿。", 8, { "friend", 1 }, { "health", 2 }),
        Choice("levi_leg_light", "允许他练轻重量", "“这算康复，不算腿日。”", 6, { "friend", 1 }),
        Choice("levi_leg_join", "加入，成为莱维", "两人最后还是去练胸。", 5, nil, { "stress", -2 }, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
    }, { earliestMonth = 27, conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "levi_friend_weight_audit" } } }),

    Event("levi_friend_ending", "《别看我，帮我看杠》", [[莱维准备挑战重要重量，周围全是手机。
他叫你站到保护位：“他们负责拍。你负责别让我死。”]], {
        Choice("levi_friend_ending_spot", "站到保护位", "第三声没有出现。结束后，他先问你有没有被碰到。", 8, { "friend", 1 }, { "health", 2 },
            { { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "friend_ending_completed", value = true } }),
    }, { type = "DEEP", earliestMonth = 28, priority = 110,
        conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "levi_friend_leg_court" } } }),

    Event("levi_gym_echo", "《今日重量口径更新》", [[莱维又在练胸。他说今天“保守一百二”，随后补充自己状态好时能到一百四五。
腿部训练计划仍在等待复杂理由审批。]], {
        Choice("levi_echo_notice", "今天到底算多少？", "“不同统计口径。”", 3, { "friend", 1 }),
        Choice("levi_echo_form", "闭嘴、微笑、放空", "莱维说完了。世界仍在正常运行。", 1, nil, { "stress", -1 }),
        Choice("levi_echo_again", "加入，成为莱维", "你们共同提高了本区域的噪声与自信水平。", 4, nil, { "stress", -2 }, {
            { type = "ADD_NPC_COUNTER", npcId = NPC_ID, key = "leviization", value = 1 },
        }),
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

local TangBoEventData = require("data.TangBoEventData")
for _, event in ipairs(TangBoEventData.Events) do
    table.insert(Events, event)
end

local LuSiEventData = require("data.LuSiEventData")
for _, event in ipairs(LuSiEventData.Events) do
    table.insert(Events, event)
end

local HaoTiantianEventData = require("data.HaoTiantianEventData")
for _, event in ipairs(HaoTiantianEventData.Events) do
    table.insert(Events, event)
end

local KunKunEventData = require("data.KunKunEventData")
for _, event in ipairs(KunKunEventData.Events) do
    table.insert(Events, event)
end

local ARuoEventData = require("data.ARuoEventData")
for _, event in ipairs(ARuoEventData.Events) do
    table.insert(Events, event)
end

local BiYiEventData = require("data.BiYiEventData")
for _, event in ipairs(BiYiEventData.Events) do
    table.insert(Events, event)
end

local LinWenEventData = require("data.LinWenEventData")
for _, event in ipairs(LinWenEventData.Events) do
    table.insert(Events, event)
end

local ZhouKaidanEventData = require("data.ZhouKaidanEventData")
for _, event in ipairs(ZhouKaidanEventData.Events) do
    table.insert(Events, event)
end

local ZhouXuEventData = require("data.ZhouXuEventData")
for _, event in ipairs(ZhouXuEventData.Events) do
    table.insert(Events, event)
end

local RelationshipPostEventData = require("data.RelationshipPostEventData")
for _, event in ipairs(RelationshipPostEventData.Events) do
    table.insert(Events, event)
end

local JingTaiEventData = require("data.JingTaiEventData")
for _, event in ipairs(JingTaiEventData.Events) do
    table.insert(Events, event)
end

local SpecialLocationNpcEventData = require("data.SpecialLocationNpcEventData")
for _, event in ipairs(SpecialLocationNpcEventData.Events) do
    table.insert(Events, event)
end

local FormerLoverEventData = require("data.FormerLoverEventData")
for _, event in ipairs(FormerLoverEventData.Events) do
    table.insert(Events, event)
end

local NewSpecialLocationNpcEventData = require("data.NewSpecialLocationNpcEventData")
for _, event in ipairs(NewSpecialLocationNpcEventData.Events) do
    table.insert(Events, event)
end

local VenueShortNpcEventData = require("data.VenueShortNpcEventData")
for _, event in ipairs(VenueShortNpcEventData.Events) do
    table.insert(Events, event)
end

-- Earlier versions saved event text inside the monthly ledger and review records.
-- Use the current definitions for these events without replaying their effects.
local RevisedEventIds = {
    lusi_office_intro = true,
    lusi_cutting_silence = true,
    lusi_product_is_anus = true,
    lusi_lover_friday_defense = true,
    lusi_friend_ending = true,
    levi_failure_video = true,
    levi_lover_only_you = true,
    tang_friend_delete_dm = true,
    tang_lover_no_pose = true,
    tang_lover_ex_like = true,
    zhou_old_abs = true,
    zhou_cross_aruo_success_case = true,
    linwen_aruo_insight = true,
    relationship_post_a_ruo_water_only = true,
    relationship_post_a_ruo_refuse_sale = true,
    relationship_post_a_ruo_low_tide = true,
    relationship_post_a_ruo_normal_manual = true,
    relationship_post_lu_si_lose_then_eat = true,
    relationship_post_lu_si_awkward_praise = true,
    hezu_intro_twenty_eighth = true,
    changxie_intro_low_speed = true,
    hyrox_jingtai_eight_km = true,
    aruo_head_arrived = true,
    aruo_vest_history = true,
    aruo_thursday_back = true,
    aruo_liver_muscle = true,
    aruo_androgen_weather = true,
    aruo_not_joking = true,
    aruo_recovery_thing = true,
    aruo_stopped_hesitation = true,
    aruo_blood_vessel_map = true,
    aruo_other_effort = true,
    aruo_impure_not_fake = true,
    aruo_body_remembers = true,
    aruo_not_persuading = true,
    aruo_rest_one_day = true,
    aruo_pure_vending = true,
    aruo_you_bought = true,
    aruo_you_didnt_buy = true,
    aruo_second_use = true,
    aruo_not_same_batch = true,
    aruo_cross_not_juice = true,
    aruo_cross_public_fridge = true,
    aruo_cross_precise_growth = true,
    aruo_cross_asking_for_friend = true,
    aruo_body_opinion = true,
    kunkun_aruo_intro = true,
    kunkun_progress = true,
    kunkun_effort_contains = true,
    kunkun_pure_discipline = true,
    kunkun_you_knew = true,
    kunkun_friend_ask_source = true,
    kunkun_lover_not_post_you = true,
    kunkun_lover_which_one = true,
    kunkun_together = true,
    biyi_friend_slight_disagreement = true,
    biyi_lover_not_smaller = true,
    biyi_lover_no_scale = true,
    jing_tai_unlock_hyrox = true,
    jing_cross_drug_joke_real = true,
}

return { Events = Events, RevisedEventIds = RevisedEventIds }
