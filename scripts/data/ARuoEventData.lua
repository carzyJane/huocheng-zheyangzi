local NPC_ID = "a_ruo"
local KUN_ID = "kun_kun"
local HAO_ID = "hao_tiantian"
local LU_SI_ID = "lu_si"
local TANG_ID = "tang_bo"
local LEVI_ID = "levi"

local function Effects(relation, options)
    options = options or {}
    local effects = { { type = "ADD_RELATION", npcId = NPC_ID, value = relation or 0 } }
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
    return {
        id = id, text = text,
        resultText = {
            "阿若关系 " .. ((relation or 0) >= 0 and "+" or "") .. tostring(relation or 0),
            feedback,
        },
        effects = Effects(relation, options),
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
        type = options.type or "STORY", npcIds = participants,
        participants = participants,
        locationIds = options.locationIds or { "gym" },
        priority = options.priority or 68,
        occupiesMajorSlot = options.occupiesMajorSlot ~= false,
        earliestMonth = options.earliestMonth or 1,
        preferredMonth = options.preferredMonth or options.earliestMonth or 1,
        expireMonth = options.expireMonth or 2400, canDefer = true,
        storyStage = options.storyStage,
        conditions = options.conditions or {},
        revealedFlags = options.revealedFlags,
        repeatable = options.repeatable,
        relationshipNode = options.relationshipNode == true,
        relationshipNodeText = options.relationshipNodeText,
        choices = choices,
    }
end

local Events = {
    Event("aruo_head_arrived", "《头顶先到了》", [[自由重量区里，阿若的身体还没转过来，斜方肌已经先进入你的视野。
他穿着一件领口被剪到腹部的旧背心，胸口印着一只褪色的狼。
你多看了两秒。
他点点头：“太屌利了。”]], {
        Choice("aruo_head_nod", "也朝他点头", "这次交流没有主谓宾，但双方都认为已经完成。", 5),
        Choice("aruo_head_ask", "问什么太屌利了", "阿若认真想了想：“目前全部。”", 6),
    }, { storyStage = 1, conditions = { introCompleted = true,
        minMonthsSinceIntroduction = 1, requiredEvents = { "kunkun_aruo_intro" } } }),

    Event("aruo_vest_history", "《背心的历史》", [[阿若的背心侧面裂开了一条口子。
你提醒他。
“不是裂。这是散热系统。”
他继续训练。裂口又扩大了一点。
“升级了。”]], {
        Choice("aruo_vest_retro", "夸他的背心很复古", "阿若认为你具备基本审美。", 7),
        Choice("aruo_vest_new", "建议他买件新的", "“新的没有经历。”", 0),
        Choice("aruo_vest_trash", "这是不是垃圾桶捡的", "阿若看你的眼神第一次完全不需要翻译。", -8),
    }, { storyStage = 2, conditions = { minMonthsSinceIntroduction = 2,
        requiredEvents = { "aruo_head_arrived" } } }),

    Event("aruo_thursday_back", "《礼拜四的背》", [[阿若突然站到你旁边。
“你今天背练得不错。”
你说谢谢。
他摇头：“不是不错，是有点像礼拜四。”
你问是什么意思。
“太屌利了。”]], {
        Choice("aruo_thursday_translate", "申请翻译", "翻译系统返回：需要更多上下文。", 5),
        Choice("aruo_thursday_accept", "接受礼拜四评价", "阿若对你的理解能力表示认可。", 7),
    }, { conditions = { minMonthsSinceIntroduction = 3,
        requiredEvents = { "aruo_vest_history" } } }),

    Event("aruo_liver_muscle", "《肝也是肌肉》", [[你看到阿若一次吞下很多补剂。
你问他会不会伤身体。
阿若认真思考：“肝也是肌肉。练多了会强。”
停顿一下：“也可能会离职。”]], {
        Choice("aruo_liver_check", "提醒他定期检查身体", "阿若把这条建议放进了可能执行区。", 8),
        Choice("aruo_liver_what", "问他都吃了什么", "“颜色不一样，功能就不冲突。”药物话题已部分解锁。", 6, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "drug_topic_unlocked", value = true },
        } }),
        Choice("aruo_liver_leave", "默默走开", "阿若继续吞下一颗身份不明的胶囊。", 0),
    }, { storyStage = 3, conditions = { minMonthsSinceIntroduction = 4,
        requiredEvents = { "aruo_thursday_back" } } }),

    Event("aruo_androgen_weather", "《雄激素天气》", [[阿若今天训练得异常暴躁。杠铃落地后，他站在原地喘气。
“心情不好？”
“不是。今天雄激素有雨，气压也低。”
说完，他非常平静地去擦器械。]], {
        Choice("aruo_weather_umbrella", "建议下次带伞", "“伞会影响肩。”", 6),
        Choice("aruo_weather_notice", "至少他没有冲别人发火", "阿若并不具有明显攻击性，只是天气比较响。", 7),
    }, { storyStage = 4, conditions = { minMonthsSinceIntroduction = 5,
        requiredEvents = { "aruo_liver_muscle" } } }),

    Event("aruo_not_joking", "《他没有在开玩笑》", [[有人在旁边笑阿若说话抽象。
阿若没有生气，只认真解释：“我说得很清楚。身体听懂了。”
那个人笑得更厉害。
阿若低头整理护腕，不再说话。]], {
        Choice("aruo_joke_divert", "帮他把话题岔开", "阿若重新开始整理训练装备。", 8),
        Choice("aruo_joke_join", "一起笑", "这次他没有说太屌利了。", -7),
        Choice("aruo_joke_translate", "告诉对方他一直这么说话", "阿若看你一眼：“你有翻译证。”", 6, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "translator_certificate", value = true },
        } }),
    }, { conditions = { minMonthsSinceIntroduction = 6,
        requiredEvents = { "aruo_androgen_weather" } } }),

    Event("aruo_recovery_thing", "《恢复用的东西》", [[你看见昆坤在更衣室门口等阿若。
阿若递给他一个没有标签的小袋子。昆坤很快收起来。
“那是什么？”
“恢复用的。恢复到还没受伤之前。”
“昆坤受伤了吗？”
“还没有。”]], {
        Choice("aruo_recovery_ask", "继续追问", "阿若开始详细解释，内容反而更加可疑。", 6),
        Choice("aruo_recovery_lock", "记住这个袋子", "昆坤交叉记录已更新。", 7, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "kunkun_supply_observed", value = true },
        } }),
    }, { type = "CROSS", npcIds = { NPC_ID, KUN_ID }, storyStage = 5,
        conditions = { minMonthsSinceIntroduction = 7, requiredEvents = { "aruo_not_joking" } } }),

    Event("aruo_stopped_hesitation", "《停的是犹豫》", [[阿若说自己最近停药了。
“身体不舒服？”
“没有。”
“那为什么停？”
阿若沉默片刻：“我停的是犹豫。”
第二天，他看起来比之前更大了。]], {
        Choice("aruo_stop_definition", "这个定义有问题", "“定义也是会变大的。”", 6),
        Choice("aruo_stop_record", "记录他的停药口径", "阿若对记录行为保持警惕。", 5),
    }, { conditions = { minMonthsSinceIntroduction = 8,
        requiredEvents = { "aruo_recovery_thing" } } }),

    Event("aruo_blood_vessel_map", "《血管地图》", [[阿若对着镜子观察手臂。
“这条昨天没有。这条今天开始上班。”
你问他为什么记得这么清楚。
“身体是公司。我没有人事，所以不能随便裁。”
这一次，他没有说太屌利了。]], {
        Choice("aruo_map_care", "你其实很在意身体变化", "阿若没有否认，只把护腕重新系紧。", 9),
        Choice("aruo_map_company", "建议身体建立工会", "“已经有。疼痛是代表。”", 7),
    }, { storyStage = 6, conditions = { minMonthsSinceIntroduction = 9,
        requiredEvents = { "aruo_stopped_hesitation" } } }),

    Event("aruo_other_effort", "《里面还有别的努力》", [[阿若看着昆坤的新视频。
“他最近这个大，有点不完全属于他。”
你问什么意思。
“我之前给他的那个，纯度比较有社会经验。”
“里面还有别的努力。”]], {
        Choice("aruo_other_which", "里面到底有什么", "阿若开始回忆那批东西的社会关系。", 7),
        Choice("aruo_other_warn", "你应该提醒昆坤", "“我说过。他以为我夸他大。”", 8),
    }, { type = "CROSS", npcIds = { NPC_ID, KUN_ID }, storyStage = 7, priority = 100,
        conditions = { minTrust = 35, minMonthsSinceIntroduction = 10,
            requiredEvents = { "aruo_blood_vessel_map" } } }),

    Event("aruo_impure_not_fake", "《不纯不是假》", [[你追问昆坤用的东西有没有问题。
阿若有些不耐烦：“不是假。假是没有。这个是有太多。”
“多了什么？”
“有些我认识。有些和我还没熟。”]], {
        Choice("aruo_impure_warn", "要求他提醒昆坤", "“我说过。他以为我夸他大。”", 8),
        Choice("aruo_impure_tell", "立刻告诉昆坤", "昆坤收到了消息。阿若认为你的嘴没有安全锁。", -5, { extra = {
            { type = "ADD_NPC_FLAG", npcId = KUN_ID, key = "impure_drug_warning_received", value = true },
        } }),
        Choice("aruo_impure_watch", "暂时保密，继续观察", "“你这个嘴，有安全锁。”", 7, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "safe_mouth", value = true },
        } }),
    }, { storyStage = 8, conditions = { minMonthsSinceIntroduction = 11,
        requiredEvents = { "aruo_other_effort" } } }),

    Event("aruo_body_remembers", "《身体会记得》", [[阿若训练时突然扶住器械，只停了几秒便准备继续。
“心跳有点抢拍。”
你让他今天别练了。他第一次没有反驳。
他盯着自己的手：“身体记性太好。我都忘了，它还记得。”]], {
        Choice("aruo_remember_rest", "陪他坐一会儿", "阿若的健康隐患被正式写进人物记录。", 10, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "health_risk_revealed", value = true },
        } }),
        Choice("aruo_remember_check", "要求他去检查", "“可以。等心跳不插嘴。”", 8),
    }, { type = "DEEP", storyStage = 9, priority = 105,
        conditions = { minTrust = 40, minMonthsSinceIntroduction = 12,
            requiredEvents = { "aruo_impure_not_fake" } } }),

    Event("aruo_not_persuading", "《不是劝你》", [[阿若问你想不想试点“快的”。
你还没回答，他先补充：“我不是劝你。我只是负责让选择存在。”
“你可以不用。用了也别后悔。”
他想了一会儿：“后悔也是一种有氧。”]], {
        Choice("aruo_offer_refuse", "明确拒绝，但不评价他", "阿若接受了拒绝，也接受你没有把他改造成反面教材。", 12),
        Choice("aruo_offer_interest", "表现出兴趣", "隐藏商品前置条件已记录。", 7, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "mystery_drug_interest", value = true },
        } }),
        Choice("aruo_offer_accuse", "指责他害人", "“人不是我发明的。”", -8),
    }, { storyStage = 10, conditions = { minMonthsSinceIntroduction = 13,
        requiredEvents = { "aruo_body_remembers" } } }),

    Event("aruo_old_vest", "《旧背心》", [[阿若的背心彻底裂开了。你以为他终于会扔掉。
他却坐在更衣室里，一针一针地缝。
“这是我刚开始训练时买的。那时很瘦，也没有人认识我。”
“它看过我最小的时候。所以不能只看最大的。”]], {
        Choice("aruo_vest_keep", "帮他扶住裂开的布料", "针脚仍然很难看，但这件衣服被留下了。", 11),
        Choice("aruo_vest_understand", "它记得你的旧版本", "阿若点头：“衣服的人事比较完整。”", 9),
    }, { type = "DEEP", storyStage = 11,
        conditions = { minTrust = 50, minMonthsSinceIntroduction = 14,
            requiredEvents = { "aruo_not_persuading" } } }),

    Event("aruo_rest_one_day", "《停训一天》", [[阿若的身体状态明显不对，他仍准备继续训练。
休息时，他突然说：“你这个人不适合做生意。”
“但是适合活久一点。”]], {
        Choice("aruo_rest_wrist", "直接收走他的护腕", "阿若骂了你一句，随后坐下休息。", 12),
        Choice("aruo_rest_less", "劝他少做两组", "训练计划失去两组，身体获得一点谈判空间。", 6),
        Choice("aruo_rest_continue", "陪他继续练", "阿若的健康隐患加重。", -8, {
            stateDelta = { "health", -3 }, extra = {
                { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "health_risk_aggravated", value = true },
            },
        }),
    }, { type = "DEEP", priority = 115,
        conditions = { minTrust = 55, minMonthsSinceIntroduction = 15,
            requiredEvents = { "aruo_old_vest" } } }),

    Event("aruo_pure_vending", "《这次真的纯》", [[深夜，自动贩卖机发出奇怪的运转声。
阿若蹲在机器前，把一个黑色袋子塞进空货道。
“上新品。”
“这种东西能放自动贩卖机？”
“以前不能。现在机器认识我。”
机器掉出一瓶无糖乌龙茶。
阿若盯着茶：“太屌利了。它还在适应。”]], {
        Choice("aruo_vending_accept", "让机器继续适应", "关系升级：挚友。隐藏商品“高纯度神秘药物”已上架。", 12, { extra = {
            { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" },
            { type = "UNLOCK_ARUO_VENDING" },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "hidden_vending_unlocked", value = true },
        } }),
    }, { type = "FINAL", priority = 135, storyStage = 12, relationshipNode = true,
        relationshipNodeText = "阿若不要求你购买。他只是决定把危险的选择也交给你保管。",
        conditions = { minTrust = 60, requiredEvents = { "aruo_rest_one_day" } } }),

    Event("aruo_you_bought", "《你买了》", [[你购买神秘药物后，阿若没有表现得高兴。
“你买了。”
“你后悔卖给我？”
“商品没有后悔。人才有。”
他提醒你吃饭、睡觉和检查身体：“别把健康当赠品。”]], {
        Choice("aruo_bought_listen", "记住他的提醒", "阿若没有收回商品，也没有假装它安全。", 10),
    }, { conditions = { requiredEnhancementUnlocked = true, minEnhancementUses = 1,
        requiredEvents = { "aruo_pure_vending" } } }),

    Event("aruo_you_didnt_buy", "《你没买》", [[阿若偶尔检查自动贩卖机的货道。
“卖不出去？”
“不是卖不出去，是你还没打算拿自己付款。”
他点点头：“这样也太屌利了。”]], {
        Choice("aruo_no_buy_leave", "继续不买", "阿若不会因为你拒绝药物降低好感。", 8),
    }, { conditions = { requiredEnhancementUnlocked = true, maxEnhancementUses = 0,
        minMonthsSinceEnhancementUnlock = 3, requiredEvents = { "aruo_pure_vending" } } }),

    Event("aruo_second_use", "《第二次》", [[第二次使用后，阿若很久没有说话。
“你上次说不会再用了。”
你说这次情况不同。
阿若点头：“每次都不同。身体记的时候，都记成同一件事。”]], {
        Choice("aruo_second_admit", "承认身体会记账", "永久状态“身体开始记账”已记录。", 8, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "body_accounting_witnessed", value = true },
        } }),
    }, { type = "DEEP", priority = 110,
        conditions = { requiredEnhancementUnlocked = true, minEnhancementUses = 2,
            requiredEvents = { "aruo_you_bought" } } }),

    Event("aruo_not_same_batch", "《给昆坤的不是这个》", [[药物问题彻底暴露后，你质问阿若。
他承认当时也不知道那批东西混了什么。
“我以为只是差一点。后来才知道，差一点也会走很远。”
“给你的这个不是那个。但危险这种东西，不靠纯度消失。”]], {
        Choice("aruo_batch_accept", "接受这份不推卸的解释", "阿若人物主线完成。危险没有因此消失。", 10, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "main_story_completed", value = true },
        } }),
        Choice("aruo_batch_angry", "告诉他这仍然是他的责任", "“是。”阿若没有为自己开脱。", 8, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "main_story_completed", value = true },
        } }),
    }, { type = "DEEP", conditions = { minTrust = 65,
        requiredEvents = { "aruo_pure_vending", "aruo_other_effort" } } }),

    Event("aruo_cross_not_juice", "《不是果汁》", [[浩天天拿起阿若的摇摇杯，闻了一下。

浩天天：“什么口味？荔枝仙女？”

阿若：“别喝，太屌利了。”

浩天天立刻尖叫，把杯子放回原位。

浩天天：“它刚才是不是在冒烟？”]], {
        Choice("aruo_cross_not_juice_rinse", "让浩天天赶紧漱口",
            "浩天天漱了三次口。阿若确认他没有真正摄入任何需要写说明书的东西。", 1, {
                extra = {
                    { type = "ADD_RELATION", npcId = HAO_ID, value = 2 },
                },
            }),
        Choice("aruo_cross_not_juice_ask", "问阿若里面是什么",
            "阿若：“荔枝味的恢复材料。”浩天天认为这句解释比冒烟更危险。", 2, {
                extra = {
                    { type = "ADD_RELATION", npcId = HAO_ID, value = 1 },
                },
            }),
        Choice("aruo_cross_not_juice_protein", "假装那只是蛋白粉",
            "浩天天接受了这个版本。摇摇杯没有发表异议。", 1, {
                stateDelta = { "stress", -2 },
                extra = {
                    { type = "ADD_RELATION", npcId = HAO_ID, value = 1 },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, HAO_ID }, locationIds = { "gym" },
        priority = 24, occupiesMajorSlot = false, handlingPriority = "normal",
        conditions = {
            requiredIntroducedNpcIds = { NPC_ID, HAO_ID },
            requiredAvailableNpcIds = { NPC_ID, HAO_ID },
        } }),

    Event("aruo_cross_public_fridge", "《公共冰箱》", [[露斯从冰箱里拿出一支没有标签的小瓶。

露斯：“这是谁的生化项目？”

阿若：“我的营养补充。”

露斯：“营养补充为什么需要避光保存？”

阿若把瓶子收走了。

阿若：“因为它害羞。”]], {
        Choice("aruo_cross_public_fridge_clean", "支持露斯清理冰箱",
            "露斯给所有无标签物品贴上待清理标记。阿若开始替瓶子补写假名。", 0, {
                extra = {
                    { type = "ADD_RELATION", npcId = LU_SI_ID, value = 2 },
                },
            }),
        Choice("aruo_cross_public_fridge_privacy", "支持药物拥有隐私",
            "露斯：“公共冰箱没有隐私设置。”阿若认为产品需求仍可讨论。", 2, {
                extra = {
                    { type = "ADD_RELATION", npcId = LU_SI_ID, value = -1 },
                },
            }),
        Choice("aruo_cross_public_fridge_lost", "把瓶子放进失物招领",
            "瓶子在失物招领处独处了五分钟，随后被阿若低调认领。", 1, {
                stateDelta = { "stress", -2 },
                extra = {
                    { type = "ADD_RELATION", npcId = LU_SI_ID, value = 1 },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, LU_SI_ID }, locationIds = { "gym" },
        priority = 23, occupiesMajorSlot = false, handlingPriority = "normal",
        conditions = {
            requiredIntroducedNpcIds = { NPC_ID, LU_SI_ID },
            requiredAvailableNpcIds = { NPC_ID, LU_SI_ID },
        } }),

    Event("aruo_cross_precise_growth", "《精准生长》", [[唐薄压低声音。

唐薄：“有没有只长臀、不长腿的东西？”

阿若认真思考了一会儿。

阿若：“有。”

唐薄：“真的？”

阿若：“修图。”

唐薄第一次觉得他说得很有道理。]], {
        Choice("aruo_cross_precise_growth_train", "推荐正常训练",
            "唐薄：“正常训练不能选择生长位置。”阿若点头，认为她已经掌握问题核心。", 1, {
                extra = {
                    { type = "ADD_RELATION", npcId = TANG_ID, value = 1 },
                },
            }),
        Choice("aruo_cross_precise_growth_filter", "推荐更自然的滤镜",
            "唐薄保存了滤镜参数。精准生长暂时转由软件负责。", 1, {
                stateDelta = { "stress", -2 },
                extra = {
                    { type = "ADD_RELATION", npcId = TANG_ID, value = 2 },
                },
            }),
        Choice("aruo_cross_precise_growth_pharmacology", "让阿若继续解释药理",
            "阿若解释了十分钟。唐薄最后确认，修图仍然是副作用最少的方案。", 2, {
                extra = {
                    { type = "ADD_RELATION", npcId = TANG_ID, value = -1 },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, TANG_ID }, locationIds = { "gym" },
        priority = 22, occupiesMajorSlot = false, handlingPriority = "normal",
        conditions = {
            requiredIntroducedNpcIds = { NPC_ID, TANG_ID },
            requiredAvailableNpcIds = { NPC_ID, TANG_ID },
        } }),

    Event("aruo_cross_asking_for_friend", "《替朋友问》", [[莱维把阿若拉到角落。

莱维：“你那个东西，效果怎么样？”

阿若：“你要？”

莱维：“不是我，替朋友问。”

阿若：“你朋友也叫莱维？”

莱维开始强调这只是学术交流。]], {
        Choice("aruo_cross_friend_academic", "加入学术交流",
            "学术交流很快进入剂量、卧推和镜头角度三个互不承认的学科。", 2, {
                extra = {
                    { type = "ADD_RELATION", npcId = LEVI_ID, value = 1 },
                },
            }),
        Choice("aruo_cross_friend_bench", "问朋友卧推多少",
            "莱维：“保守一百四。”阿若：“那朋友先把数字停一下。”", 1, {
                stateDelta = { "stress", -2 },
                extra = {
                    { type = "ADD_RELATION", npcId = LEVI_ID, value = 2 },
                },
            }),
        Choice("aruo_cross_friend_legs", "劝莱维先把腿练完",
            "莱维宣布腿部训练与本次学术交流无关。阿若认为这句话不够纯。", 1, {
                extra = {
                    { type = "ADD_RELATION", npcId = LEVI_ID, value = -1 },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, LEVI_ID }, locationIds = { "gym" },
        priority = 21, occupiesMajorSlot = false, handlingPriority = "normal",
        conditions = {
            requiredIntroducedNpcIds = { NPC_ID, LEVI_ID },
            requiredAvailableNpcIds = { NPC_ID, LEVI_ID },
        } }),

    Event("aruo_new_vest", "《新背心》", [[你送给阿若一件新背心。他穿了一次。
第二天，又换回那件破的。
“新的太完整。我穿着有压力。”]], {
        Choice("aruo_new_keep", "允许旧背心继续服役", "散热系统重新上线。", 5),
    }, { type = "COMMON", occupiesMajorSlot = false, priority = 3,
        conditions = { requiredEvents = { "aruo_not_same_batch" } } }),

    Event("aruo_suddenly_normal", "《突然正常》", [[阿若今天说话异常清楚。
你们完成了一次完整、流畅、没有任何歧义的交流。
临走时，他回头：“有时候我也会这样。副作用。”]], {
        Choice("aruo_normal_worry", "表示有点不习惯", "抽象表达于下个月恢复供应。", 5),
    }, { type = "COMMON", occupiesMajorSlot = false, priority = 2,
        conditions = { requiredEvents = { "aruo_new_vest" } } }),

    Event("aruo_body_opinion", "《身体意见征集稿》", [[有人问阿若打药值不值得。
“值不值得是价格问题。能不能承担是身体问题。”
“不要让钱包替身体回答。”
他从贩卖机买了一瓶水，机器掉出两瓶。
“太屌利了。”]], {
        Choice("aruo_opinion_water", "把多的一瓶递给他", "机器和身体都暂时没有继续发表意见。", 5),
    }, { type = "COMMON", occupiesMajorSlot = false, priority = 1, repeatable = true,
        conditions = { requiredEvents = { "aruo_suddenly_normal" } } }),
}

return { Events = Events }
