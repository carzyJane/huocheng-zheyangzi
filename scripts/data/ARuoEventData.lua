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
他穿着一件旧训练背心，胸口印着一只褪色的狼。
你多看了两秒。
他点点头：“太顺利了。”]], {
        Choice("aruo_head_nod", "也朝他点头", "这次交流没有主谓宾，但双方都认为已经完成。", 5),
        Choice("aruo_head_ask", "问什么太顺利了", "阿若认真想了想：“目前全部。”", 6),
    }, { storyStage = 1, conditions = { introCompleted = true,
        minMonthsSinceIntroduction = 1, requiredEvents = { "kunkun_aruo_intro" } } }),

    Event("aruo_vest_history", "《背心的历史》", [[阿若的背心侧面裂开了一条口子。
你提醒他。
“不是裂。这是散热系统。”
他继续训练。裂口又扩大了一点。
“升级了。”]], {
        Choice("aruo_vest_retro", "夸他的背心很复古", "阿若认为你具备基本审美。", 7),
        Choice("aruo_vest_new", "建议他买件新的", "“新的没有经历。”", 0),
        Choice("aruo_vest_trash", "非要问他穿了多少年", "阿若把背心的服役年限列为个人隐私。", -8),
    }, { storyStage = 2, conditions = { minMonthsSinceIntroduction = 2,
        requiredEvents = { "aruo_head_arrived" } } }),

    Event("aruo_thursday_back", "《礼拜四的背》", [[阿若突然站到你旁边。
“你今天背练得不错。”
你说谢谢。
他摇头：“不是不错，是有点像礼拜四。”
你问是什么意思。
“太顺利了。”]], {
        Choice("aruo_thursday_translate", "申请翻译", "翻译系统返回：需要更多上下文。", 5),
        Choice("aruo_thursday_accept", "接受礼拜四评价", "阿若对你的理解能力表示认可。", 7),
    }, { conditions = { minMonthsSinceIntroduction = 3,
        requiredEvents = { "aruo_vest_history" } } }),

    Event("aruo_liver_muscle", "《表格也会累》", [[你看到阿若给当天的训练填了三张表。
你问他什么时候休息。
阿若认真思考：“表格没有休息那一列。”
停顿一下：“我可以加。”]], {
        Choice("aruo_liver_check", "提醒他把休息也记进去", "阿若给休息单独留了一列。", 8),
        Choice("aruo_liver_what", "问他分别记了什么", "“颜色不一样，用途也不一样。”你第一次看懂了阿若的训练记录。", 6, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "drug_topic_unlocked", value = true },
        } }),
        Choice("aruo_liver_leave", "默默走开", "阿若低头补完了当天的记录。", 0),
    }, { storyStage = 3, conditions = { minMonthsSinceIntroduction = 4,
        requiredEvents = { "aruo_thursday_back" } } }),

    Event("aruo_androgen_weather", "《训练天气》", [[阿若今天的训练节奏有点乱。放好杠铃后，他站在原地休息。
“心情不好？”
“不是。今天训练有雨，气压也低。”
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
        Choice("aruo_joke_join", "一起笑", "这次他没有说太顺利了。", -7),
        Choice("aruo_joke_translate", "告诉对方他一直这么说话", "阿若看你一眼：“你有翻译证。”", 6, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "translator_certificate", value = true },
        } }),
    }, { conditions = { minMonthsSinceIntroduction = 6,
        requiredEvents = { "aruo_androgen_weather" } } }),

    Event("aruo_recovery_thing", "《恢复用的东西》", [[你看见昆坤在更衣室门口等阿若。
阿若递给他一本训练记录。昆坤很快收起来。
“那是什么？”
“给训练留点空档。页面本来排得太满。”
“他会照做吗？”
“他把空档也当作能填满的东西。”]], {
        Choice("aruo_recovery_ask", "问记录是怎么写的", "阿若介绍了两种不同的表格。它们最相像的地方是都很复杂。", 6),
        Choice("aruo_recovery_lock", "记住这本记录", "昆坤交叉记录已更新。", 7, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "kunkun_supply_observed", value = true },
        } }),
    }, { type = "CROSS", npcIds = { NPC_ID, KUN_ID }, storyStage = 5,
        conditions = { minMonthsSinceIntroduction = 7, requiredEvents = { "aruo_not_joking" } } }),

    Event("aruo_stopped_hesitation", "《停的是犹豫》", [[阿若说自己最近停了几天训练。
“身体不舒服？”
“没有。”
“那为什么停？”
阿若沉默片刻：“我停的是犹豫。”
他把原本写着训练的那一格，改成了休息。]], {
        Choice("aruo_stop_definition", "这个定义有问题", "“定义也是会变大的。”", 6),
        Choice("aruo_stop_record", "记下他的休息安排", "阿若对别人替他记账保持警惕。", 5),
    }, { conditions = { minMonthsSinceIntroduction = 8,
        requiredEvents = { "aruo_recovery_thing" } } }),

    Event("aruo_blood_vessel_map", "《血管地图》", [[阿若对着镜子观察手臂。
“这条昨天没有。这条今天开始上班。”
你问他为什么记得这么清楚。
“身体是公司。我没有人事，所以不能随便裁。”
这一次，他没有说太顺利了。]], {
        Choice("aruo_map_care", "你其实很在意身体变化", "阿若没有否认，只把护腕重新系紧。", 9),
        Choice("aruo_map_company", "建议身体建立工会", "“已经有。疼痛是代表。”", 7),
    }, { storyStage = 6, conditions = { minMonthsSinceIntroduction = 9,
        requiredEvents = { "aruo_stopped_hesitation" } } }),

    Event("aruo_other_effort", "《里面还有别的努力》", [[阿若看着昆坤的新视频。
“他最近这张训练表，有一半不是自己排的。”
你问什么意思。
“我之前给他一份训练表。他又从评论区补了两份。”
“里面还有别人的安排。”]], {
        Choice("aruo_other_which", "他到底安排了多少", "阿若数了数，同一天的训练在表上出现过三次。", 7),
        Choice("aruo_other_warn", "你应该提醒昆坤", "“我说过。他以为我夸他计划周密。”", 8),
    }, { type = "CROSS", npcIds = { NPC_ID, KUN_ID }, storyStage = 7, priority = 100,
        conditions = { minTrust = 35, minMonthsSinceIntroduction = 10,
            requiredEvents = { "aruo_blood_vessel_map" } } }),

    Event("aruo_impure_not_fake", "《计划太多》", [[你追问昆坤的训练为什么越排越满。
阿若翻开那本记录：“每个人都往里添了一点。只有休息没有人认领。”
“他听谁的？”
“他打算全听。”]], {
        Choice("aruo_impure_warn", "要求他提醒昆坤", "“我说过。他以为我夸他计划周密。”", 8),
        Choice("aruo_impure_tell", "立刻告诉昆坤", "昆坤收到了消息。阿若认为你的嘴没有安全锁。", -5, { extra = {
            { type = "ADD_NPC_FLAG", npcId = KUN_ID, key = "impure_drug_warning_received", value = true },
        } }),
        Choice("aruo_impure_watch", "等昆坤愿意聊时再问", "阿若同意先给昆坤一点整理计划的空间。", 7, { extra = {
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
        Choice("aruo_remember_check", "建议暂停训练并去检查", "阿若收好装备，决定先去检查。", 8),
    }, { type = "DEEP", storyStage = 9, priority = 105,
        conditions = { minTrust = 40, minMonthsSinceIntroduction = 12,
            requiredEvents = { "aruo_impure_not_fake" } } }),

    Event("aruo_not_persuading", "《不是劝你》", [[阿若问你想不想试用他设计的训练手账。
你还没回答，他先补充：“我不是劝你。我只是负责让选择存在。”
“也可以只看。第一页反正是空的。”
他想了一会儿：“第一页留白已经是进步。”]], {
        Choice("aruo_offer_refuse", "明确拒绝，但不评价他", "阿若接受了拒绝，也接受你没有把他改造成反面教材。", 12),
        Choice("aruo_offer_interest", "表现出兴趣", "隐藏商品前置条件已记录。", 7, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "mystery_drug_interest", value = true },
        } }),
        Choice("aruo_offer_accuse", "觉得记录太繁琐", "“那我删两栏，再加一栏意见。”", -8),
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
        Choice("aruo_rest_wrist", "请他先放下护腕", "阿若犹豫了一下，随后坐下休息。", 12),
        Choice("aruo_rest_less", "劝他少做两组", "训练计划失去两组，身体获得一点谈判空间。", 6),
        Choice("aruo_rest_continue", "陪他继续练", "阿若的健康隐患加重。", -8, {
            stateDelta = { "health", -3 }, extra = {
                { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "health_risk_aggravated", value = true },
            },
        }),
    }, { type = "DEEP", priority = 115,
        conditions = { minTrust = 55, minMonthsSinceIntroduction = 15,
            requiredEvents = { "aruo_old_vest" } } }),

    Event("aruo_pure_vending", "《手账也上架》", [[自动贩卖机发出奇怪的运转声。
阿若和工作人员把印好的训练手账摆进空货道。
“上新品。”
“机器也卖本子？”
“现在卖。只差它记住选哪个按钮了。”
机器掉出一瓶无糖乌龙茶。
阿若盯着茶：“太顺利了。它还在适应。”]], {
        Choice("aruo_vending_accept", "让机器继续适应", "关系升级：挚友。商品“阿若的训练手账”已上架。", 12, { extra = {
            { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" },
            { type = "UNLOCK_ARUO_VENDING" },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "hidden_vending_unlocked", value = true },
        } }),
    }, { type = "FINAL", priority = 135, storyStage = 12, relationshipNode = true,
        relationshipNodeText = "阿若把自己的训练记录给你看，包括计划取消的那几天。",
        conditions = { minTrust = 60, requiredEvents = { "aruo_rest_one_day" } } }),

    Event("aruo_you_bought", "《你买了》", [[你从自动贩卖机取走训练手账。下次见面，阿若先问第一页写了什么。
“你买了。”
“第一天忘了练。”
“那就记忘了练。手账不需要好看的月报。”
他把自己的手账递过来。第一页也有一处空白。]], {
        Choice("aruo_bought_listen", "给休息也留一栏", "阿若给新一批手账的内页加了一行休息记录。", 10),
    }, { conditions = { requiredEnhancementUnlocked = true, minEnhancementUses = 1,
        requiredEvents = { "aruo_pure_vending" } } }),

    Event("aruo_you_didnt_buy", "《你没买》", [[阿若偶尔检查自动贩卖机的货道。
“卖不出去？”
“你有自己的办法记，比我设计得方便。”
他点点头：“这样也太顺利了。”]], {
        Choice("aruo_no_buy_leave", "继续用自己的办法", "阿若仍旧和你分享他空出来的休息日。", 8),
    }, { conditions = { requiredEnhancementUnlocked = true, maxEnhancementUses = 0,
        minMonthsSinceEnhancementUnlock = 3, requiredEvents = { "aruo_pure_vending" } } }),

    Event("aruo_second_use", "《第二本》", [[阿若看到你拿着第二本手账，翻出自己第一本的末页。
“以前我每天都填满。现在有些页只写一句话。”
你读到其中一句：休息已经完成。]], {
        Choice("aruo_second_admit", "把这句记在扉页", "你们约好把取消的安排也如实记下来。", 8, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "body_accounting_witnessed", value = true },
        } }),
    }, { type = "DEEP", priority = 110,
        conditions = { requiredEnhancementUnlocked = true, minEnhancementUses = 2,
            requiredEvents = { "aruo_you_bought" } } }),

    Event("aruo_not_same_batch", "《给昆坤的不是这个》", [[你问阿若，为什么昆坤那份表总是排得那么满。
他承认，当时没先问昆坤有多少时间。
“我以为写满了就是替他考虑。后来才知道，他需要的是给自己留几页。”]], {
        Choice("aruo_batch_accept", "接受这份不推卸的解释", "阿若把模板交还给昆坤，请他自己决定留下哪些安排。", 10, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "main_story_completed", value = true },
        } }),
        Choice("aruo_batch_angry", "告诉他这仍然是他的责任", "“是。”阿若没有为自己开脱。", 8, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "main_story_completed", value = true },
        } }),
    }, { type = "DEEP", conditions = { minTrust = 65,
        requiredEvents = { "aruo_pure_vending", "aruo_other_effort" } } }),

    Event("aruo_cross_not_juice", "《不是果汁》", [[浩天天看着阿若贴了荔枝贴纸的摇摇杯。

浩天天：“什么口味？荔枝仙女？”

阿若：“里面是水。贴纸是给杯子看的。”

浩天天看着贴纸，深思熟虑了两秒。

浩天天：“那杯子觉得好喝吗？”]], {
        Choice("aruo_cross_not_juice_rinse", "请浩天天给杯子配个名字",
            "浩天天把白开水命名成了荔枝季限定。杯子未发表意见。", 1, {
                extra = {
                    { type = "ADD_RELATION", npcId = HAO_ID, value = 2 },
                },
            }),
        Choice("aruo_cross_not_juice_ask", "问阿若里面是什么",
            "阿若：“体育场的自来水。”浩天天对这个名字提出包装意见。", 2, {
                extra = {
                    { type = "ADD_RELATION", npcId = HAO_ID, value = 1 },
                },
            }),
        Choice("aruo_cross_not_juice_protein", "建议贴纸写清楚口味",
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

    Event("aruo_cross_public_fridge", "《公共冰箱》", [[露斯发现冰箱里有一份没有姓名的便当。

露斯：“这是谁的午饭？”

阿若：“我的。还没想好怎么署名。”

露斯：“你先写个名字，午饭不会查重。”

阿若把便当收走了。

阿若：“它害羞。”]], {
        Choice("aruo_cross_public_fridge_clean", "支持露斯清理冰箱",
            "露斯给便当盒贴了姓名栏。阿若开始替午饭设计签名。", 0, {
                extra = {
                    { type = "ADD_RELATION", npcId = LU_SI_ID, value = 2 },
                },
            }),
        Choice("aruo_cross_public_fridge_privacy", "给便当取个代号",
            "露斯：“公共冰箱没有隐私设置。”阿若认为产品需求仍可讨论。", 2, {
                extra = {
                    { type = "ADD_RELATION", npcId = LU_SI_ID, value = -1 },
                },
            }),
        Choice("aruo_cross_public_fridge_lost", "问阿若要不要领回便当",
            "阿若低调认领了这份午饭，并在冰箱里给它留了固定座位。", 1, {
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
        Choice("aruo_cross_precise_growth_pharmacology", "让阿若讲讲他怎么设目标",
            "阿若把其他人的目标从表格里划掉。唐薄发现自己的计划腾出了两行。", 2, {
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

莱维：“你那个训练手账，好用吗？”

阿若：“你要？”

莱维：“不是我，替朋友问。”

阿若：“你朋友也叫莱维？”

莱维开始强调这只是学术交流。]], {
        Choice("aruo_cross_friend_academic", "加入学术交流",
            "学术交流很快进入组数、卧推和镜头角度三个互不承认的学科。", 2, {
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
            "莱维宣布腿部训练与本次学术交流无关。阿若问他这句要不要记在手账上。", 1, {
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
临走时，他回头：“有时候我也会这样。记录得比较清楚。”]], {
        Choice("aruo_normal_worry", "表示有点不习惯", "抽象表达于下个月恢复供应。", 5),
    }, { type = "COMMON", occupiesMajorSlot = false, priority = 2,
        conditions = { requiredEvents = { "aruo_new_vest" } } }),

    Event("aruo_body_opinion", "《身体意见征集稿》", [[有人问阿若是不是每个月都要照着最满的安排练。
“计划可以写满，生活不一定刚好有空。”
“用铅笔写，留一点修改余地。”
他从贩卖机买了一瓶水，机器掉出两瓶。
“太顺利了。”]], {
        Choice("aruo_opinion_water", "把多的一瓶递给他", "机器和身体都暂时没有继续发表意见。", 5),
    }, { type = "COMMON", occupiesMajorSlot = false, priority = 1, repeatable = true,
        conditions = { requiredEvents = { "aruo_suddenly_normal" } } }),
}

return { Events = Events }
