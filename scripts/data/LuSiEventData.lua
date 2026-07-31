local NPC_ID = "lu_si"
local TANG_BO_ID = "tang_bo"
local LEVI_ID = "levi"
local KUN_ID = "kun_kun"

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
        id = id,
        text = text,
        resultText = {
            "露斯关系 " .. ((relation or 0) >= 0 and "+" or "") .. tostring(relation or 0),
            feedback,
        },
        effects = Effects(relation, options),
        relationshipRoute = options.relationshipRoute,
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
        locationIds = options.locationIds or { "gym" },
        priority = options.priority or 75,
        occupiesMajorSlot = options.occupiesMajorSlot ~= false,
        earliestMonth = options.earliestMonth or 1,
        preferredMonth = options.preferredMonth or options.earliestMonth or 1,
        expireMonth = options.expireMonth or 2400,
        canDefer = true,
        storyStage = options.storyStage,
        conditions = options.conditions or {},
        revealedFlags = options.revealedFlags,
        awarenessReveals = options.awarenessReveals,
        relationshipNode = options.relationshipNode == true,
        relationshipNodeText = options.relationshipNodeText,
        openingCandidate = options.openingCandidate == true,
        repeatable = options.repeatable,
        trigger = options.trigger,
        locationId = options.locationId,
        eventType = options.eventType,
        choices = choices,
    }
end

local Events = {
    Event("lusi_office_intro", "《暴躁的同事也在健身房》", [[你在公司见过露斯。
她每天坐在显示器前，像一个随时准备弹出错误提示的系统窗口。

现在，她正在镜子前做侧平举。
她也看见了你。

“你也在这？”
“白天看产品围着一滩屎飞来飞去。”
她看了一眼旁边抢哑铃的人。
“晚上看果蝇围着哑铃飞来飞去。”]], {
        Choice("lusi_intro_no_work", "别在健身房聊工作", "“行。算你还有下班的能力。”", 5),
        Choice("lusi_intro_bad_project", "那个项目确实做得挺烂", "“不是挺烂。领导是肛门。”", 8),
        Choice("lusi_intro_forget", "假装不认识她", "“明天开会我会提醒大家，你出现了轻度失忆。”", -4),
    }, { type = "INTRO", priority = 210, earliestMonth = 1, expireMonth = 8,
        openingCandidate = true,
        occupiesMajorSlot = false, storyStage = 1,
        conditions = { introCompleted = false, requiredIdentityCategories = { "office_worker" } } }),

    Event("lusi_split_annoyed", "《今天练哪个部位都烦》", [[你问露斯今天练什么。
“胸和三头。昨天练背，前天练腿。”
她调节器械。
“每天选择一个部位，为生活承担责任。”]], {
        Choice("lusi_split_regular", "听起来很规律", "“监狱作息也很规律。”", 5),
        Choice("lusi_split_growth", "三分化增肌效率挺高", "“又一个把人当饲料配方的词。”", -3),
        Choice("lusi_split_rest", "那明天休息？", "“明天加班。换精神肌群训练。”", 3),
    }, { earliestMonth = 2, conditions = { introCompleted = true } }),

    Event("lusi_cutting_silence", "《减脂期禁言》", [[露斯坐在长凳上吃鸡胸肉。
她每嚼一下，世界就少一点希望。
你刚想说话，她抬起手。
“本人正在减脂。你接下来说的每个字，都可能成为呈堂证供。”]], {
        Choice("lusi_cut_sit", "安静坐下", "你们沉默地看着别人吃香蕉。", 5,
            { stateDelta = { "stress", -2 } }),
        Choice("lusi_cut_banana", "递给她一根香蕉", "“你递的是碳水，还是遗书？”她最后还是接了。", 5),
        Choice("lusi_cut_weight", "问她减了多少斤", "“你的体重已经不重要了。重要的是你的存活率。”", -4),
    }, { earliestMonth = 3, conditions = { requiredEvents = { "lusi_split_annoyed" } } }),

    Event("lusi_mirror_review", "《根据镜子意见修改自己》", [[露斯完成一组侧平举，又看了一眼镜子。
“白天根据产品意见修改页面。”
“晚上根据镜子意见修改自己。”
“全天都在等待验收。”]], {
        Choice("lusi_mirror_ignore", "你可以不看镜子", "“产品也可以不提意见。理论上都成立。”", 3),
        Choice("lusi_mirror_good", "其实已经练得不错了", "“谢谢。你的意见暂时进入需求池。”", 5),
        Choice("lusi_mirror_wider", "肩再宽一点会更好", "“你也进入需求池了。”", -4),
    }, { earliestMonth = 4, conditions = { requiredEvents = { "lusi_cutting_silence" } } }),

    Event("lusi_tang_aesthetic", "《唐薄的审美意见》", [[唐薄看着露斯训练。
“她是不是练得有点太厚了？腰看起来也不够细。”
露斯戴着耳机，但她显然听见了。]], {
        Choice("lusi_tang_defend", "人家练成什么样关你什么事", "唐薄撇了撇嘴。露斯离开前，轻轻碰了一下你的水瓶。", 7, { extra = {
            { type = "ADD_RELATION", npcId = TANG_BO_ID, value = -3 },
        } }),
        Choice("lusi_tang_repeat", "把这句话转告露斯", "“她的审美是一张被磨皮磨死的身份证。”", 3),
        Choice("lusi_tang_silent", "保持沉默", "“装没听见，也是健身房传统项目。”", -4),
    }, { type = "CROSS", npcIds = { NPC_ID, TANG_BO_ID }, earliestMonth = 5,
        conditions = { minTrust = 5 } }),

    Event("lusi_product_is_anus", "《领导是肛门》", [[露斯盯着手机。
“产品说按钮要再圆一点。”
一分钟后：“现在又说不要那么圆。”
她把手机倒扣。
“领导是肛门。所有人围着一滩屎飞来飞去。”]], {
        Choice("lusi_product_flies", "你们是在养果蝇", "“你很有天赋。考虑转行吗？”", 5),
        Choice("lusi_product_reason", "领导也有自己的考虑", "“你被夺舍了？”", -5),
        Choice("lusi_product_train", "先练，练完再骂", "“可以。分组处理屎。”", 5, { stateDelta = { "health", 2 } }),
    }, { earliestMonth = 6, storyStage = 2,
        conditions = { requiredEvents = { "lusi_mirror_review" } } }),

    Event("lusi_friday_1758", "《周五下班前》", [[周五，17:58。
群里弹出一条消息：大家晚上方便快速过一下吗？
露斯重新坐回椅子。
“测试真的很像那种。平时装死，一到周五下班就要搞事情。”]], {
        Choice("lusi_friday_leave", "让她直接下班", "她第一次露出接近笑容的东西。", 6,
            { stateDelta = { "stress", -6 } }),
        Choice("lusi_friday_stay", "留下来快速过一下", "三个小时后，露斯发来消息：这里已经完蛋了。", 0, { extra = {
            { type = "STATE_DELTA", target = "liveState.energy", delta = -5 },
            { type = "STATE_DELTA", target = "liveState.stress", delta = 5 },
        } }),
        Choice("lusi_friday_calm", "劝她不要这么暴躁", "“谢谢。我的皮质醇听完已经辞职了。”", -4),
    }, { earliestMonth = 7, conditions = { requiredEvents = { "lusi_product_is_anus" } } }),

    Event("lusi_cortisol", "《皮质醇爆炸》", [[露斯做完一组训练，没有继续加重量。
“本人最近因为使用健美练法，导致皮质醇爆炸。”
“工作已经在修改我。下班以后，我还在修改自己的肩、腿和体重。”
她停了一下：“有点没完了。”]], {
        Choice("lusi_cortisol_stop_cut", "那就暂停减脂", "“继续活着和继续减脂，确实发生了一点冲突。”", 6),
        Choice("lusi_cortisol_hold", "坚持一下就有结果了", "“产品也这么说。通常意味着还要改八版。”", -5),
        Choice("lusi_cortisol_other", "你想换种运动吗？", "“暂时没有。我只是开始怀疑，健身房里是不是只有镜子。”", 4, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "tennis_route_seeded", value = true },
        } }),
    }, { earliestMonth = 8, storyStage = 3,
        conditions = { requiredEvents = { "lusi_friday_1758" } } }),

    Event("lusi_net_place", "《一个有网的地方》", [[露斯带来了一支网球拍。
“朋友临时缺人，叫我去打了一次。”
你问她感觉怎么样。
“球一直飞，我一直追。整个过程没人让我修改按钮。”]], {
        Choice("lusi_net_like", "听起来你挺喜欢", "“不要这么快定义需求。”", 5),
        Choice("lusi_net_cut", "打网球也能减脂", "“不要把所有快乐重新包装成减脂。”", -5),
        Choice("lusi_net_take_me", "下次带我去", "“可以。但我不会维护新手自尊。”", 6),
    }, { earliestMonth = 9, conditions = { requiredEvents = { "lusi_cortisol" } } }),

    Event("lusi_change_training", "《痛定斯痛，改变训练方式》", [[露斯关掉原来的训练记录。
“本人决定减少健美式训练。”
“每天研究今天练胸、练背还是练腿，最后身体没分化明白，人格先分裂了。”
她开始做横向移动和转体练习。]], {
        Choice("lusi_change_tennis", "开始为网球训练了？", "“至少这些动作做完，身体真的会去一个地方。”", 6, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "tennis_training_route", value = true },
        } }),
        Choice("lusi_change_shape", "不继续追求体型了？", "“只是暂时不准备把自己当页面改。”", 6),
        Choice("lusi_change_waste", "以前的训练不是白练了吗？", "“做过的事不需要一辈子续费。”", 6),
    }, { earliestMonth = 10, storyStage = 4,
        conditions = { requiredEvents = { "lusi_net_place" } } }),

    Event("lusi_unlock_tennis", "《网球场》", [[露斯提到附近新开了一座网球场。
“地方很大。有风。没有镜子。”
“非常适合暂时停止观察自己。”]], {
        Choice("lusi_unlock_go", "记下地址", "网球场已解锁。露斯开始把更多晚上交给球场。", 7, { extra = {
            { type = "UNLOCK_TRAINING_LOCATION", value = "tennis_court" },
            { type = "SET_NPC_LOCATIONS", npcId = NPC_ID,
                value = { "gym", "commercial_gym", "tennis_court" } },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "tennis_court_unlocked", value = true },
        } }),
    }, { earliestMonth = 11, priority = 100,
        conditions = { requiredEvents = { "lusi_change_training" },
            requiredTrainingLocationCondition = "tennis_court" } }),

    Event("lusi_less_angry", "《最近没那么想骂人了》", [[露斯帮一个新手捡起滚走的水杯。
你问她最近是不是脾气变好了。
“最近打完球回家，脑子里想的是反手为什么出界。”
“没空继续想产品为什么不做人。”]], {
        Choice("lusi_less_cured", "网球把你治好了？", "“没有。只是给了我一些别的东西可以烦。”", 5),
        Choice("lusi_less_no_swear", "那以后不骂人了？", "“人类并没有整体进步。”", 5),
        Choice("lusi_less_work_ok", "看来工作也没那么糟", "“不要在这里突然提工作。”", -2, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "work_rage_active", value = true },
        } }),
    }, { earliestMonth = 12, storyStage = 5,
        conditions = { requiredEvents = { "lusi_unlock_tennis" } } }),

    Event("lusi_dont_mention_work", "《不要提工作》", [[露斯坐在球场边喝水。她今天输了好几局，却没有发火。
你顺口问了一句项目进度。
“产品决定推翻已经确认的方案，理由是不够年轻。”
“一个按钮是准备考研，还是准备去蹦迪？”]], {
        Choice("lusi_work_unask", "当我没问", "“来不及了。你已经把它召唤出来了。”", 5),
        Choice("lusi_work_play", "先打球，打完再骂", "“行。今天先骂球。”", 5, { stateDelta = { "stress", -6 } }),
        Choice("lusi_work_reason", "产品可能有自己的考虑", "“你今天不用上场了。”", -5),
    }, { earliestMonth = 13, locationIds = { "tennis_court" },
        locationId = "tennis_court", trigger = "LOCATION_VISIT", eventType = "NPC_STORY",
        conditions = { requiredEvents = { "lusi_less_angry" } } }),

    Event("lusi_gym_missing", "《健身房失踪人口》", [[你已经很久没有在健身房见到露斯。
你给她发消息。五分钟后，她回复：
在球场
发现外面有太阳
很震撼]], {
        Choice("lusi_missing_find", "去网球场找她", "露斯把备用球拍扔给你：“来都来了。”", 6, { extra = {
            { type = "STATE_DELTA", target = "liveState.health", delta = 3 },
            { type = "STATE_DELTA", target = "liveState.energy", delta = -3 },
            { type = "STATE_DELTA", target = "liveState.stress", delta = -4 },
        } }),
        Choice("lusi_missing_return", "问她什么时候回健身房", "“等我需要对着镜子重新审判自己的时候。”", 3),
        Choice("lusi_missing_tang", "发一张唐薄自拍的照片", "“不要在我吃饭的时候发。”特殊聊天已记录。", 4, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "gym_observation_chat", value = true },
        } }),
    }, { earliestMonth = 14, conditions = { requiredEvents = { "lusi_dont_mention_work" } } }),

    Event("lusi_tang_second_judgment", "《唐薄的第二次审判》", [[唐薄看着正在做移动训练的露斯。
“她现在练得越来越不像小美了。”
露斯停下脚步。]], {
        Choice("lusi_second_narrow", "那你对小美的定义也太窄了", "“这句话还行。”", 8, { extra = {
            { type = "ADD_RELATION", npcId = TANG_BO_ID, value = -3 },
        } }),
        Choice("lusi_second_divert", "替她转移话题", "唐薄立刻开始解释滤镜。露斯看了你一眼。", 5),
        Choice("lusi_second_self", "等露斯自己处理", "“放心。我没有打算长成你喜欢的样子。”", 3, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "permanent_hostility_tang_bo", value = true },
            { type = "ADD_NPC_FLAG", npcId = TANG_BO_ID, key = "permanent_hostility_lu_si", value = true },
        } }),
    }, { type = "CROSS", npcIds = { NPC_ID, TANG_BO_ID }, earliestMonth = 15,
        conditions = { minTrust = 45 } }),

    Event("lusi_useless_thing", "《没有用的事情》", [[你问露斯，打网球到底有什么用。
不能升职，不能涨工资，也不能让产品停止说话。
“没有用。所以才好。”
“我跑过去接这个球，不需要改善任何指标。人生里得有一点没人验收的东西。”]], {
        Choice("lusi_useless_counts", "接到了就算数", "“对。没有人明天开会说，昨天那一球要换个方向。”", 8),
        Choice("lusi_useless_miss", "没接到怎么办？", "“下一球。生活很少给这个选项。”", 6),
        Choice("lusi_useless_result", "还是得有点成果吧", "“你已经开始产品化我的业余生活了。”", -5),
    }, { earliestMonth = 16, storyStage = 6, locationIds = { "tennis_court" },
        locationId = "tennis_court", trigger = "LOCATION_VISIT", eventType = "NPC_STORY",
        conditions = { requiredEvents = { "lusi_gym_missing" } } }),

    Event("lusi_not_whole_evening", "《它不配拥有我整个晚上》", [[露斯今天的设计方案被推翻了第三次。
你原本以为她会骂一整晚。
但她只是把手机调成静音，塞进包里。
“现在还是很生气。但它不配拥有我整个晚上。”]], {
        Choice("lusi_evening_yours", "剩下的时间归你", "“目前归这筐球。”", 8),
        Choice("lusi_evening_tomorrow", "明天还是要处理", "“明天的我会处理。今天的我已经下班。”", 6),
        Choice("lusi_evening_put_down", "你真的放得下？", "“放不下。先放包里。”", 6),
    }, { earliestMonth = 17, locationIds = { "tennis_court" },
        locationId = "tennis_court", trigger = "LOCATION_VISIT", eventType = "NPC_STORY",
        revealedFlags = { life_boundary = true },
        conditions = { requiredEvents = { "lusi_useless_thing" } } }),

    Event("lusi_body_belongs", "《这具身体归谁》", [[一次连续加班后，露斯几天没有运动。
再次见面时，她坐在球场边。
“公司可以决定我几点开会，决定方案改几次。”
“但是这具身体还能去哪里，是我决定的。”
她站起来，把球拍递给你。
“今天还有一小时是我的。”]], {
        Choice("lusi_body_take_racket", "接过球拍", "工作群和修改意见被留在铁网外面。", 9),
        Choice("lusi_body_resign", "你也可以辞职", "“辞职只是换一个地方被拉群。我需要的是别的生活，不是别的公司 Logo。”", 6),
        Choice("lusi_body_control", "你已经掌控身体了吗？", "“没有。但至少还在和它商量。”", 9),
    }, { type = "DEEP", earliestMonth = 18, priority = 110, storyStage = 7,
        locationIds = { "tennis_court" }, locationId = "tennis_court",
        trigger = "LOCATION_VISIT", eventType = "NPC_STORY",
        revealedFlags = { body_autonomy = true },
        conditions = { minTrust = 65, requiredEvents = { "lusi_not_whole_evening" } } }),

    Event("lusi_relationship_route", "《不需要验收的关系》", [[打完球以后，露斯坐在场边。
“我最近发现一件麻烦的事。”
“和你待在一起的时候，我不需要一直解释自己。”
她看着你。
“现在需要确定，这是什么关系。”]], {
        Choice("lusi_route_lover", "恋人关系", "“命名很俗。但可以上线。”", 10, {
            affinity = { "romance", 2 }, relationshipRoute = "lover",
            consequenceHint = "关系将进入恋人路线，之后无法改为挚友",
            extra = { { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "LOVER" } },
        }),
        Choice("lusi_route_friend", "长期损友", "“可以。权限给高一点。”", 10, {
            affinity = { "friend", 2 }, relationshipRoute = "friend",
            consequenceHint = "关系将进入挚友路线，之后无法改为恋人",
            extra = { { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" } },
        }),
        Choice("lusi_route_wait", "先当球友", "“逃避需求确认。也行。”", 0, {
            deferEventCompletion = true,
            extra = { { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 79 } },
        }),
    }, { type = "FINAL", earliestMonth = 19, priority = 130, storyStage = 8,
        locationIds = { "tennis_court" }, locationId = "tennis_court",
        trigger = "LOCATION_VISIT", eventType = "NPC_STORY",
        relationshipNode = true,
        relationshipNodeText = "这次不是验收。只是确认你们准备以什么权限继续访问彼此。",
        conditions = { minTrust = 75, requiredEvents = { "lusi_body_belongs" } } }),

    Event("lusi_lover_normal_meal", "《减脂期已经结束》", [[你问露斯今晚吃什么。
她认真想了一会儿。
“吃饭。不是减脂餐，也不是奖励餐。就是普通人类吃饭。”]], {
        Choice("lusi_lover_eat", "去吃饭", "这一顿没有被命名成任何计划。", 7,
            { affinity = { "romance", 1 }, stateDelta = { "stress", -6 } }),
    }, { earliestMonth = 20, conditions = { requiredRelationshipResult = "LOVER",
        requiredEvents = { "lusi_relationship_route" } } }),

    Event("lusi_lover_cute", "《不许说我可爱》", [[露斯坐在地上缠手胶。
你说她这样有点可爱。
她停下动作：“撤回。”
你没有撤回。
“我警告你。”她耳朵已经红了。]], {
        Choice("lusi_lover_repeat_cute", "拒绝撤回", "称号已获得：违规形容者。", 9, { affinity = { "romance", 2 }, extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "illegal_adjective_title", value = true },
        } }),
    }, { earliestMonth = 21, locationIds = { "tennis_court" },
        locationId = "tennis_court", trigger = "LOCATION_VISIT", eventType = "NPC_STORY",
        conditions = { requiredRelationshipResult = "LOVER",
        requiredEvents = { "lusi_lover_normal_meal" } } }),

    Event("lusi_lover_friday_defense", "《周五保卫战》", [[周五晚上，公司群再次弹出消息。
露斯看了一眼，直接把手机关机。
“今天不处理。领导可以暂时保留肛门状态。”
她拉着你离开。]], {
        Choice("lusi_lover_leave", "一起离开", "本月的加班消息暂时失去管辖权。", 8, { affinity = { "romance", 1 }, stateDelta = { "stress", -8 }, extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "friday_overtime_immunity", value = true },
        } }),
    }, { earliestMonth = 22, conditions = { requiredRelationshipResult = "LOVER",
        requiredEvents = { "lusi_lover_cute" } } }),

    Event("lusi_lover_ending", "《她没有变温柔》", [[很多年后，露斯依然嘴毒。
依然会因为按钮错两像素而发火，也依然讨厌别人评价她的身体。
但每次离开球场，她都会确认你有没有跟上。
她从不说“等你”，只是走得比以前慢一点。]], {
        Choice("lusi_lover_ending_run", "继续一起运行", "不需要验收，长期运行正常。", 10, { affinity = { "romance", 1 }, extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "lover_ending_completed", value = true },
        } }),
    }, { type = "DEEP", earliestMonth = 23, priority = 115,
        locationIds = { "tennis_court" }, locationId = "tennis_court",
        trigger = "LOCATION_VISIT", eventType = "NPC_STORY",
        conditions = { requiredRelationshipResult = "LOVER",
            requiredEvents = { "lusi_lover_friday_defense" } } }),

    Event("lusi_friend_alive", "《活着没》", [[你有一阵子没有运动。
露斯发来消息：活着没
你回复：活着。
她很快回：那为什么不动，等待身体自动更新？]], {
        Choice("lusi_friend_move", "现在就动一下", "露斯召回事件已解锁。", 7, { affinity = { "friend", 1 }, stateDelta = { "health", 3 }, extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "recall_event_unlocked", value = true },
        } }),
    }, { earliestMonth = 20, conditions = { requiredRelationshipResult = "BEST_FRIEND",
        requiredEvents = { "lusi_relationship_route" } } }),

    Event("lusi_friend_group_funeral", "《工作群葬礼》", [[露斯把一整天的工作群截图发给你。
最后附上一张：这里已经完蛋了。
你回复：节哀。
她回复：明天还要上班，暂时不能哀。]], {
        Choice("lusi_friend_condolence", "发送电子花圈", "工作群仍然存活，你们的压力先下降了一点。", 7,
            { affinity = { "friend", 1 }, stateDelta = { "stress", -6 } }),
    }, { earliestMonth = 21, conditions = { requiredRelationshipResult = "BEST_FRIEND",
        requiredEvents = { "lusi_friend_alive" } } }),

    Event("lusi_friend_no_gossip", "《谁都不许蛐蛐》", [[唐薄在背后评价你的身材变化。
露斯正好经过。
“练成什么样，关你什么事？”
唐薄说自己只是随便聊聊。
“那你随便闭嘴。”]], {
        Choice("lusi_friend_accept", "等她吵完再道谢", "她离开时甚至没有通知你，自己刚替你吵完一架。", 8, { affinity = { "friend", 1 }, extra = {
            { type = "ADD_NPC_FLAG", npcId = TANG_BO_ID, key = "stopped_public_gossip_player", value = true },
        } }),
    }, { type = "CROSS", npcIds = { NPC_ID, TANG_BO_ID }, earliestMonth = 22,
        conditions = { requiredRelationshipResult = "BEST_FRIEND",
            requiredEvents = { "lusi_friend_group_funeral" } } }),

    Event("lusi_cross_voice_is_load", "《声音也是负重》", [[莱维正在向半个健身房讲解自己的训练计划。

莱维：“我现在主要追求神经募集。”

露斯摘下一边耳机。

露斯：“你先募集一下音量控制。”

莱维：“我声音大是因为呼吸有力。”

露斯：“那你快缺氧了。”]], {
        Choice("lusi_cross_voice_lower", "劝莱维降低音量",
            "莱维把音量降低了一个档位，仍然足够覆盖四分之一个健身房。", 2, {
                extra = {
                    { type = "ADD_RELATION", npcId = LEVI_ID, value = 1 },
                },
            }),
        Choice("lusi_cross_voice_headphones", "劝露斯戴回耳机",
            "露斯戴回耳机。莱维把这理解为公开课进入自主学习阶段。", -1, {
                extra = {
                    { type = "ADD_RELATION", npcId = LEVI_ID, value = 1 },
                },
            }),
        Choice("lusi_cross_voice_class", "加入莱维的公开课",
            "莱维立刻扩大授课范围。露斯确认神经募集已经影响到附近所有人的神经。", 0, {
                stateDelta = { "stress", 3 },
                extra = {
                    { type = "ADD_RELATION", npcId = LEVI_ID, value = 2 },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, LEVI_ID }, locationIds = { "gym" },
        priority = 18, occupiesMajorSlot = false, handlingPriority = "normal",
        conditions = {
            requiredIntroducedNpcIds = { NPC_ID, LEVI_ID },
            requiredAvailableNpcIds = { NPC_ID, LEVI_ID },
        } }),

    Event("lusi_cross_knowledge_system", "《知识体系》", [[昆坤正在给人解释动作细节。

露斯在旁边听了一会儿。

露斯：“这次居然说得没错。”

昆坤看了她一眼。

昆坤：“我平时也没错。”

露斯：“你拍视频的时候比较错。”

昆坤把手机收了起来。]], {
        Choice("lusi_cross_knowledge_support_kun", "支持昆坤的知识体系",
            "昆坤重新拿出手机，准备把这次支持剪进下一条视频。露斯拒绝出镜。", 0, {
                extra = {
                    { type = "ADD_RELATION", npcId = KUN_ID, value = 2 },
                },
            }),
        Choice("lusi_cross_knowledge_camera_off", "支持露斯关闭摄像头",
            "昆坤收起手机后重新讲了一遍。内容确实比镜头打开时准确。", 2, {
                extra = {
                    { type = "ADD_RELATION", npcId = KUN_ID, value = -1 },
                },
            }),
        Choice("lusi_cross_knowledge_demo", "要求现场演示",
            "昆坤完成了标准示范。露斯没有夸他，只撤回了半句质疑。", 1, {
                stateDelta = { "health", 1 },
                extra = {
                    { type = "ADD_RELATION", npcId = KUN_ID, value = 2 },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, KUN_ID }, locationIds = { "gym" },
        priority = 17, occupiesMajorSlot = false, handlingPriority = "normal",
        conditions = {
            requiredIntroducedNpcIds = { NPC_ID, KUN_ID },
            requiredAvailableNpcIds = { NPC_ID, KUN_ID },
        } }),

    Event("lusi_friend_ending", "《长期互相攻击》", [[多年后，你们已经不再频繁出现在健身房。
露斯仍然打网球。每次结束，她都会说：“你退步了。”
你提醒她：“你还是纸包鸡。”
两个人都没有否认。]], {
        Choice("lusi_friend_ending_attack", "保持稳定攻击", "长期互相攻击，未发现恶意。", 10, { affinity = { "friend", 1 }, extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "friend_ending_completed", value = true },
        } }),
    }, { type = "DEEP", earliestMonth = 23, priority = 115,
        locationIds = { "tennis_court" }, locationId = "tennis_court",
        trigger = "LOCATION_VISIT", eventType = "NPC_STORY",
        conditions = { requiredRelationshipResult = "BEST_FRIEND",
            requiredEvents = { "lusi_friend_no_gossip" } } }),
}

return { Events = Events }
