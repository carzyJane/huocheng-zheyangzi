local NPC_ID = "jing_tai"
local BI_YI_ID = "bi_yi"
local LU_SI_ID = "lu_si"
local HAO_ID = "hao_tiantian"
local LEVI_ID = "levi"
local A_RUO_ID = "a_ruo"
local KUN_ID = "kun_kun"
local TANG_ID = "tang_bo"
local LIN_WEN_ID = "lin_wen"
local ZHOU_ID = "zhou_kai_dan"

local function Effects(relation, stateDelta, extra)
    local effects = {
        { type = "ADD_RELATION", npcId = NPC_ID, value = relation or 0 },
    }
    if stateDelta then
        table.insert(effects, {
            type = "STATE_DELTA",
            target = "liveState." .. stateDelta[1],
            delta = stateDelta[2],
        })
    end
    for _, effect in ipairs(extra or {}) do table.insert(effects, effect) end
    return effects
end

local function Choice(id, text, feedback, relation, stateDelta, extra, options)
    options = options or {}
    if options.foreshadowOnly == true then
        return {
            id = id,
            text = text,
            resultText = { feedback },
            effects = extra or {},
        }
    end
    return {
        id = id,
        text = text,
        resultText = {
            "静态记录 " .. ((relation or 0) >= 0 and "+" or "") .. tostring(relation or 0),
            feedback,
        },
        effects = Effects(relation, stateDelta, extra),
        deferEventCompletion = options.deferEventCompletion == true,
    }
end

local function Event(id, title, body, choices, options)
    options = options or {}
    local isSystemAnomaly = options.systemFlavour == true and options.foreshadowOnly == true
    local participants = options.npcIds or { NPC_ID }
    return {
        id = id,
        title = title,
        body = body,
        category = isSystemAnomaly and "random" or "npc",
        source = isSystemAnomaly and "random" or "npc",
        eventCategory = isSystemAnomaly and "SYSTEM_ANOMALY" or "NPC_EVENT",
        eventNpcId = isSystemAnomaly and nil or NPC_ID,
        -- System anomalies must remain outside the visible participant list,
        -- but their conditions still need to inspect Jing Tai's hidden state.
        conditionNpcId = isSystemAnomaly and NPC_ID or participants[1],
        eventBadge = isSystemAnomaly and "◈ 异常事件" or "♟ 人物事件",
        handlingPriority = options.handlingPriority or "major",
        type = options.type or "STORY",
        npcIds = isSystemAnomaly and {} or participants,
        participants = isSystemAnomaly and {} or participants,
        locationIds = options.locationIds or {},
        priority = options.priority or 68,
        occupiesMajorSlot = options.occupiesMajorSlot ~= false,
        earliestMonth = options.earliestMonth or 1,
        preferredMonth = options.preferredMonth or options.earliestMonth or 1,
        expireMonth = options.expireMonth or 2400,
        canDefer = options.canDefer ~= false,
        storyStage = options.storyStage,
        conditions = options.conditions or {},
        awarenessReveals = options.awarenessReveals,
        systemTriggered = options.systemTriggered ~= false,
        ignoreLocationAvailability = options.ignoreLocationAvailability == true,
        trigger = options.trigger,
        locationId = options.locationId,
        eventType = options.eventType,
        repeatable = options.repeatable,
        once = options.once,
        cooldownMonths = options.cooldownMonths,
        chancePercent = options.chancePercent,
        guaranteedFromMonth = options.guaranteedFromMonth,
        retainPendingWhenConditionsChange = options.retainPendingWhenConditionsChange == true,
        foreshadowOnly = options.foreshadowOnly == true,
        systemFlavour = options.systemFlavour == true,
        schedulerManagedPending = options.schedulerManagedPending,
        locationMainStory = options.locationMainStory == true,
        locationStoryKey = options.locationStoryKey,
        locationStoryStage = options.locationStoryStage,
        choices = choices,
    }
end

local Events = {
    Event("jing_tai_lost_first_aid_card", "《谁把证落这了》", [[地上有一本红十字封皮的小证。
旁边还放着一颗土豆。

你弯腰看了一眼。

证件上写着：

“救护员证”

名字那一栏，被压住了一半。
只看得见两个字：

……静态

远处有人“叭叭叭”地说了句什么。
你没听清。]], {
        Choice("jing_tai_card_turn_over", "翻起来看看", [[你把证翻过来。
后面夹着一张工牌，和一根头发。

你还没细看，东西就被人抽走了。

？？？：“不好意思，这个不能乱拿。”
？？？：“但你最好记住我。说不定以后用得上。”

她穿着人字拖，另一只手里还提着头盔。]], 0, nil, {
            -- Deliberately no NPC effect: this is only an anomalous ordinary event.
        }, { foreshadowOnly = true }),
        Choice("jing_tai_card_ignore", "不关我事", [[你决定不碰。

过了一会儿，证和土豆都不见了。

像没出现过一样。]], 0, nil, nil, { foreshadowOnly = true }),
    }, {
        type = "COMMON",
        -- Once the early roll passes (or the month-three guarantee begins),
        -- this should beat ordinary schedulable events instead of expiring unseen.
        priority = 164,
        handlingPriority = "normal",
        occupiesMajorSlot = true,
        earliestMonth = 1,
        preferredMonth = 1,
        expireMonth = 12,
        chancePercent = 24,
        guaranteedFromMonth = 3,
        canDefer = false,
        schedulerManagedPending = false,
        systemFlavour = true,
        foreshadowOnly = true,
        conditions = { introCompleted = false },
    }),

    Event("jing_tai_intro_missing_button", "《一个不存在的按钮》", [[浩天天离开后的第二个月。

健身房更衣室外多了一张椅子。一个女人坐在那里，膝盖上放着电脑，反复点击空气。

“这里有个按钮。你看不见，因为前端没渲染出来。”

她又点了一下。你的健康值增加了 1。

“好了。我不是新来的，只是之前没有被渲染。”]], {
        Choice("jing_tai_intro_ask", "问她到底是谁", "“静态。动态的静，静态的态。”", 5, { "health", 1 }),
        Choice("jing_tai_intro_button", "继续研究那个按钮", "你仍然什么都没看见。她认为这很正常。", 6, { "health", 1 }),
    }, {
        type = "INTRO",
        priority = 220,
        occupiesMajorSlot = false,
        storyStage = 1,
        awarenessReveals = { jing_tai = "INTRODUCED" },
        conditions = {
            introCompleted = false,
            requiredAnyGlobalEvents = { "hao_jing_tai_reveal", "hao_lover_jing_tai_reveal" },
            minMonthsSinceAnyGlobalEvent = {
                eventIds = { "hao_departure", "hao_lover_departure" }, months = 2,
            },
        },
    }),

    Event("jing_tai_not_competing", "《她说自己不竞技》", [[静态说自己不在乎输赢，也不太喜欢比赛。

然后她开始给杠铃上片。

十分钟后，附近所有能找到的杠铃片都在她脚边。

“人不能被数字定义。”

她低头记录了重量、次数、RPE、腰部感受和昨晚睡眠。]], {
        Choice("jing_tai_compete_record", "帮她确认最后一组数据", "“松弛和精确并不冲突。”", 7),
        Choice("jing_tai_compete_question", "你真的不在乎数字吗", "“不被定义，不等于不许我建表。”", 6),
    }, { storyStage = 2, conditions = {
        introCompleted = true,
        minMonthsSinceIntroduction = 1,
        requiredEvents = { "jing_tai_intro_missing_button" },
    } }),

    Event("jing_tai_body_agent_meeting", "《你脑子里这个怎么这么矮》", [[静态盯着你身旁的身体代理看了很久。

静态：“你脑子里这个怎么这么矮？”

你低头。那里什么都没有。

你：“什么？”

静态：“豆豆人啊。”

身体代理面无表情地站着。静态伸手比了比它的头顶。

静态：“长得像一份没保存的 Excel。”

你忽然意识到，她不只看得见身体代理。她还看见它头顶不断冒出的东西：

今天不想上班。
训练少一次应该不会怎样。
他刚才是不是在看我？
晚上吃土豆。
好累。
但是不能输。

静态看完了。

静态：“天啊。”

静态：“你内心怎么一直在开会？”

她对着身体代理做了一个“叭叭叭”的手势。

身体代理沉默地黑脸了。]], {
        Choice("jing_tai_body_agent_stop", "你能不能别看了？",
            "静态：“可以。”她停顿两秒。“但它还在叭叭叭。”", 2,
            { "stress", 2 }, {
                { type = "ADD_JING_TAI_RECORD", value = {
                    id = "inner_meeting_room",
                    text = "静态评价：内心常驻会议室。",
                } },
                { type = "UNLOCK_BODY_AGENT_READER", npcId = NPC_ID },
            }),
        Choice("jing_tai_body_agent_more", "它还说什么了？",
            "静态：“它说你其实很想被夸。”你：“闭嘴。”静态：“这句也是它说的。”", 3,
            { "stress", -3 }, {
                { type = "ADD_JING_TAI_RECORD", value = {
                    id = "fully_read",
                    text = "被完整阅读：静态看见了身体代理头顶全年无休的内部群聊。",
                } },
                { type = "UNLOCK_BODY_AGENT_READER", npcId = NPC_ID },
            }),
        Choice("jing_tai_body_agent_mock", "和她一起嘲笑豆豆人",
            "你：“确实有点像办公用品。”静态：“不要侮辱办公用品。”身体代理缓慢地转过身。", 4,
            { "stress", -5 }, {
                { type = "STATE_DELTA", target = "liveState.energy", delta = 2,
                    ignoreStressRecoveryPenalty = true },
                { type = "SET_BODY_AGENT_EXPRESSION", value = "BLACK_FACE" },
                { type = "UNLOCK_BODY_AGENT_READER", npcId = NPC_ID },
            }),
    }, { storyStage = 2, priority = 54, chancePercent = 15, conditions = {
        introCompleted = true,
        minTrust = 15,
        minInteractions = 3,
        requiredBodyAgentGuideCompleted = true,
    } }),

    Event("jing_tai_body_agent_echo", "《豆豆人又说了》", [[你心想：

今天最好别训练。

静态：“可以不练。”

你：“我没说话。”

静态：“但豆豆人说了。”]], {
        Choice("jing_tai_body_agent_echo_accept", "假装这很正常",
            "静态：“豆豆人今天发言比较短。”", 1, { "stress", -2 }),
    }, { type = "COMMON", handlingPriority = "normal", occupiesMajorSlot = false,
        priority = 18, repeatable = true, cooldownMonths = 6, chancePercent = 10,
        schedulerManagedPending = false, conditions = {
            introCompleted = true,
            minTrust = 15,
            minInteractions = 4,
            requiredGlobalEvents = { "jing_tai_body_agent_meeting" },
            minMonthsSinceGlobalEvent = {
                eventId = "jing_tai_body_agent_meeting",
                months = 1,
            },
            requiredBodyAgentReader = NPC_ID,
        } }),

    Event("jing_tai_unlock_hyrox", "《做运动累了就休息》", [[静态在健身房把毕仪和露斯叫到一起，又把浩天天接进视频。

静态：“要不要参加一个神秘项目？”

露斯：“什么项目？”

静态：“做运动。”

毕仪：“然后呢？”

静态：“累了就休息。”

浩天天：“这是什么史诗级赛事。”

露斯看完项目介绍。

露斯：“这不就是连续受苦？”

静态：“中间可以推雪橇。”]], {
        Choice("jing_tai_hyrox_group_signup", "集体报名",
            "Hyrox 训练点已解锁。项目说明仍然坚持累了可以休息。", 6, nil, {
                { type = "UNLOCK_TRAINING_LOCATION", value = "hyrox_point" },
                { type = "SET_NPC_LOCATIONS", npcId = NPC_ID, value = { "hyrox_point" } },
                { type = "ADD_RELATION", npcId = BI_YI_ID, value = 1 },
                { type = "ADD_RELATION", npcId = LU_SI_ID, value = 1 },
                { type = "ADD_RELATION", npcId = HAO_ID, value = 1 },
            }),
        Choice("jing_tai_hyrox_medal", "问有没有奖牌",
            "浩天天立刻报名。Hyrox 训练点已解锁。", 3, nil, {
                { type = "UNLOCK_TRAINING_LOCATION", value = "hyrox_point" },
                { type = "SET_NPC_LOCATIONS", npcId = NPC_ID, value = { "hyrox_point" } },
                { type = "ADD_RELATION", npcId = HAO_ID, value = 2 },
            }),
        Choice("jing_tai_hyrox_rest_only", "问能不能只休息",
            "静态：“可以在观众席完成。”邀请链接仍然保留。", 1, nil, {
                { type = "DEFER_TRAINING_LOCATION_UNLOCK", value = "hyrox_point", months = 2 },
            }, { deferEventCompletion = true }),
    }, { type = "CROSS", npcIds = { NPC_ID, BI_YI_ID, LU_SI_ID, HAO_ID },
        locationIds = { "gym" }, storyStage = 2, priority = 94,
        systemTriggered = false, ignoreLocationAvailability = true, conditions = {
        introCompleted = true,
        requiredEvents = { "jing_tai_not_competing" },
        requiredAvailableNpcIds = { NPC_ID, BI_YI_ID, LU_SI_ID },
        requiredTrainingLocationCondition = "hyrox_point",
    } }),

    Event("jing_cross_ed_fairy", "《ED 小美罢了》", [[浩天天从国外接进视频时，正坐在当地健身房的地板上。

浩天天：“没食欲。”

静态：“ED 小美罢了。”

露斯立刻转头看向屏幕。

露斯：“你别教他这些。”

浩天天：“姐姐，她在夸我。”

露斯：“她没有。”]], {
        Choice("jing_cross_ed_banana", "给浩天天点一根香蕉",
            "香蕉出现在视频另一端。浩天天：“刚大口吃蕉。”", 1,
            { "energy", 3 }, {
                { type = "ADD_RELATION", npcId = HAO_ID, value = 1 },
            }),
        Choice("jing_cross_ed_explain", "让静态解释 ED",
            "静态：“互联网工伤。”露斯的脸色证明解释没有改善任何事。", 1, nil, {
                { type = "ADD_RELATION", npcId = LU_SI_ID, value = -1 },
                { type = "ADD_NPC_FLAG", npcId = NPC_ID,
                    key = "explained_ed_as_internet_injury", value = true },
            }),
        Choice("jing_cross_ed_join", "加入胡说八道",
            "露斯同时降低了对你和静态的评价。浩天天认为群聊气氛很好。", 1, nil, {
                { type = "ADD_RELATION", npcId = LU_SI_ID, value = -1 },
                { type = "ADD_RELATION", npcId = HAO_ID, value = 1 },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, HAO_ID, LU_SI_ID },
        locationIds = { "gym" }, priority = 32, occupiesMajorSlot = false,
        handlingPriority = "normal", systemTriggered = false,
        ignoreLocationAvailability = true, conditions = {
            requiredIntroducedNpcIds = { NPC_ID, HAO_ID, LU_SI_ID },
            requiredAvailableNpcIds = { NPC_ID, LU_SI_ID },
            requiredGlobalEvents = { "hao_free_photographer" },
        } }),

    Event("jing_cross_cycling_judgment", "《骑行搭子审判大会》", [[莱维穿着健身背心出现在骑行道。

莱维：“我主要练爆发，骑车只是恢复。”

毕仪看着他没有锁进脚踏的鞋。

静态看着他反着戴的头盔。

静态：“很全面。”

莱维：“看得出来？”

毕仪：“看得出来你第一次来。”]], {
        Choice("jing_cross_cycling_gears", "教莱维调档",
            "莱维把档位调到最重，五分钟后掉队，并宣布这是爆发训练。", 1, nil, {
                { type = "ADD_RELATION", npcId = LEVI_ID, value = 1 },
                { type = "ADD_NPC_FLAG", npcId = LEVI_ID,
                    key = "cycling_wrong_gear", value = true },
            }),
        Choice("jing_cross_cycling_lead", "让他领骑",
            "莱维冲出去三十秒，随后声称自己在等大家。", 0, nil, {
                { type = "ADD_RELATION", npcId = LEVI_ID, value = 1 },
            }),
        Choice("jing_cross_cycling_leave", "和静态、毕仪先走",
            "莱维在后面大喊：“我今天本来就是恢复！”", 1, nil, {
                { type = "ADD_RELATION", npcId = BI_YI_ID, value = 1 },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, BI_YI_ID, LEVI_ID },
        locationIds = { "cycling_route" }, locationId = "cycling_route",
        trigger = "LOCATION_VISIT", eventType = "REPEAT", priority = 30,
        repeatable = true, cooldownMonths = 12, chancePercent = 25,
        occupiesMajorSlot = false, handlingPriority = "normal",
        systemTriggered = false, ignoreLocationAvailability = true, conditions = {
            requiredIntroducedNpcIds = { NPC_ID, BI_YI_ID, LEVI_ID },
            requiredAvailableNpcIds = { NPC_ID, BI_YI_ID, LEVI_ID },
        } }),

    Event("jing_cross_drug_joke_real", "《药梗落地以后》", [[静态和毕仪正在自动贩卖机附近说药梗。

阿若从机器后面探出头。

阿若：“你们要高纯度的吗？”

空气突然安静。

静态：“我们说的是蛋白粉。”

阿若：“蛋白粉有什么好笑的？”

毕仪看着他。

毕仪：“确实不好笑。”]], {
        Choice("jing_cross_drug_leave", "迅速离开",
            "阿若：“怎么都不懂欣赏。”药梗重新退回不能购买的状态。", 0,
            { "stress", -3 }, {
                { type = "ADD_NPC_FLAG", npcId = A_RUO_ID,
                    key = "drug_joke_audience_left", value = true },
            }),
        Choice("jing_cross_drug_purity", "询问纯度",
            "毕仪轻微嫌弃。阿若认为你终于问到了产品重点。", 0, nil, {
                { type = "ADD_RELATION", npcId = BI_YI_ID, value = -1 },
                { type = "ADD_RELATION", npcId = A_RUO_ID, value = 1 },
            }),
        Choice("jing_cross_drug_continue", "让静态继续讲",
            "静态：“梗一旦能购买，就不好笑了。”阿若没有接受这份用户反馈。", 1, nil, {
                { type = "ADD_NPC_FLAG", npcId = NPC_ID,
                    key = "drug_joke_stopped_being_funny", value = true },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, BI_YI_ID, A_RUO_ID },
        locationIds = { "gym" }, priority = 31, occupiesMajorSlot = false,
        handlingPriority = "normal", systemTriggered = false,
        ignoreLocationAvailability = true, conditions = {
            requiredIntroducedNpcIds = { NPC_ID, BI_YI_ID, A_RUO_ID },
            requiredAvailableNpcIds = { NPC_ID, BI_YI_ID, A_RUO_ID },
            requiredGlobalEvents = { "aruo_recovery_thing" },
        } }),

    Event("jing_cross_cold_handsome_invalid", "《冷面帅哥无效》", [[唐薄正在偷看昆坤。

静态正在镜子区找自己的水杯。

唐薄压低声音。

唐薄：“你不觉得他很帅吗？”

静态看了一眼昆坤。

静态：“互联网流行小帅。”

昆坤正好听见。

昆坤：“什么意思？”

静态：“有效期比较短。”

唐薄立刻反驳。

唐薄：“他现在还是很好看的。”

昆坤的脸更黑了。]], {
        Choice("jing_cross_cold_explain", "让静态解释有效期",
            "静态：“练太大以后，受众会流失。”昆坤对药物路线的焦虑增加。", 1, nil, {
                { type = "ADD_NPC_COUNTER", npcId = KUN_ID,
                    key = "drug_route_pressure", value = 1 },
                { type = "ADD_NPC_FLAG", npcId = KUN_ID,
                    key = "audience_loss_warning", value = true },
                { type = "SET_NPC_STATE", npcId = KUN_ID,
                    value = "开始担心继续增大会失去原本的受众。" },
            }),
        Choice("jing_cross_cold_now", "夸昆坤现在更好",
            "唐薄轻微不赞同。昆坤假装没有听见完整句子。", 0, nil, {
                { type = "ADD_RELATION", npcId = KUN_ID, value = 1 },
                { type = "ADD_RELATION", npcId = TANG_ID, value = -1 },
            }),
        Choice("jing_cross_cold_ignore", "假装没听见",
            "昆坤接下来整场训练都在照镜子。", 0, nil, {
                { type = "ADD_NPC_FLAG", npcId = KUN_ID,
                    key = "mirror_checked_after_expiry_comment", value = true },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, KUN_ID, TANG_ID },
        locationIds = { "gym" }, priority = 30, occupiesMajorSlot = false,
        handlingPriority = "normal", systemTriggered = false,
        ignoreLocationAvailability = true, conditions = {
            requiredIntroducedNpcIds = { NPC_ID, KUN_ID, TANG_ID },
            requiredAvailableNpcIds = { NPC_ID, KUN_ID, TANG_ID },
            requiredGlobalEvents = { "kunkun_progress" },
        } }),

    Event("jing_cross_same_beginner_coach", "《同一个入门教练》", [[林稳正在纠正静态的动作。

静态忽然认出她。

静态：“你以前是不是也跟那个教练练过？”

林稳想了一会儿。

林稳：“教人深蹲时，总说屁股往后坐？”

静态：“对。”

两个人同时做出一个过度后坐的动作，然后同时沉默。

林稳：“我们能练到今天，也不容易。”]], {
        Choice("jing_cross_coach_where", "询问那个教练去哪了",
            "静态：“去教更多人屁股往后坐了。”这条职业路径没有得到纠正。", 1, nil, {
                { type = "ADD_NPC_FLAG", npcId = LIN_WEN_ID,
                    key = "old_beginner_coach_remembered", value = true },
            }),
        Choice("jing_cross_coach_reteach", "让林稳重新教一次",
            "林稳重新示范了动作。下一次身体事件判定的伤病概率降低。", 1, nil, {
                { type = "ADD_RELATION", npcId = LIN_WEN_ID, value = 1 },
                { type = "ADD_INJURY_RISK_REDUCTION_CHARGE", value = 1 },
            }),
        Choice("jing_cross_coach_copy", "模仿错误动作",
            "静态和林稳同时制止你。错误动作没有进入生产环境。", 1, nil, {
                { type = "ADD_RELATION", npcId = LIN_WEN_ID, value = 1 },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, LIN_WEN_ID },
        locationIds = { "gym" }, priority = 29, occupiesMajorSlot = false,
        handlingPriority = "normal", systemTriggered = false,
        ignoreLocationAvailability = true, conditions = {
            requiredIntroducedNpcIds = { NPC_ID, LIN_WEN_ID },
            requiredAvailableNpcIds = { NPC_ID, LIN_WEN_ID },
        } }),

    Event("jing_cross_first_aid_holder", "《急救证持有人》", [[莱维卧推时把杠铃压在胸口。

周开单第一时间冲过来。

周开单：“不要慌，我是教练。”

静态从另一边把杠铃抬起。

静态：“我是有证的。”

莱维坐起来。

莱维：“其实我自己能起来。”

周开单和静态同时看着他。]], {
        Choice("jing_cross_first_aid_check", "检查莱维状态",
            "莱维坚持先确认视频有没有拍到。检查完成后，他仍然声称刚才能自己起来。", 1, nil, {
                { type = "ADD_RELATION", npcId = LEVI_ID, value = 1 },
                { type = "ADD_NPC_FLAG", npcId = LEVI_ID,
                    key = "first_aid_checked_after_bench", value = true },
            }),
        Choice("jing_cross_first_aid_zhou_certificate", "询问周开单有什么证",
            "周开单：“销售冠军证书算吗？”静态没有把它登记为急救资质。", 1, nil, {
                { type = "ADD_RELATION", npcId = ZHOU_ID, value = 1 },
            }),
        Choice("jing_cross_first_aid_lower", "让莱维降低重量",
            "莱维：“刚才只是没收紧。”他下次仍然使用原重量。", 0, nil, {
                { type = "ADD_NPC_FLAG", npcId = LEVI_ID,
                    key = "refused_lower_weight_after_rescue", value = true },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, ZHOU_ID, LEVI_ID },
        locationIds = { "gym" }, priority = 28, occupiesMajorSlot = false,
        handlingPriority = "normal", systemTriggered = false,
        ignoreLocationAvailability = true, conditions = {
            requiredIntroducedNpcIds = { NPC_ID, ZHOU_ID, LEVI_ID },
            requiredAvailableNpcIds = { NPC_ID, ZHOU_ID, LEVI_ID },
            requiredEvents = { "jing_tai_human_plugins" },
            requiredFlags = { first_aid_registered = true },
        } }),

    Event("jing_cross_buys_card", "《静态也办卡》", [[周开单终于找到机会向静态推课。

周开单：“你的训练目标是什么？”

静态：“活着。”

周开单：“可以具体一点吗？”

静态：“活得久一点。”

周开单翻了很久的课程表。

周开单：“那我建议你办年卡。”]], {
        Choice("jing_cross_card_zhou", "支持周开单",
            "静态：“健身房不倒闭的话，可以。”周开单把这句话记录为高意向。", 0, nil, {
                { type = "ADD_RELATION", npcId = ZHOU_ID, value = 1 },
                { type = "ADD_NPC_FLAG", npcId = ZHOU_ID,
                    key = "jing_tai_high_intent_lead", value = true },
            }),
        Choice("jing_cross_card_jing", "支持静态",
            "周开单：“活着也需要周期规划。”静态拒绝为存活提交年度 KPI。", 1, nil, {
                { type = "ADD_NPC_FLAG", npcId = NPC_ID,
                    key = "rejected_survival_kpi", value = true },
            }),
        Choice("jing_cross_card_first_aid", "问急救课能不能反卖给周开单",
            "静态开始介绍急救培训。周开单第一次成为潜在客户。", 1, nil, {
                { type = "ADD_RELATION", npcId = ZHOU_ID, value = 1 },
                { type = "ADD_NPC_FLAG", npcId = ZHOU_ID,
                    key = "first_aid_training_lead", value = true },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, ZHOU_ID },
        locationIds = { "gym" }, priority = 27, occupiesMajorSlot = false,
        handlingPriority = "normal", systemTriggered = false,
        ignoreLocationAvailability = true, conditions = {
            requiredIntroducedNpcIds = { NPC_ID, ZHOU_ID },
            requiredAvailableNpcIds = { NPC_ID, ZHOU_ID },
        } }),

    Event("jing_cross_designer_after_work", "《设计师下班以后》", [[唐薄请露斯帮她修照片。

唐薄：“只要腰细一点，腿长一点。”

露斯：“我下班了。”

唐薄：“很快的。”

静态路过看了一眼。

静态：“直接把人换掉比较快。”

唐薄沉默。

露斯第一次笑了。]], {
        Choice("jing_cross_designer_lusi", "让露斯帮忙",
            "露斯打开软件后开始骂工作。照片还没修完，需求已经迭代了三次。", 0,
            { "stress", 3 }, {
                { type = "ADD_RELATION", npcId = LU_SI_ID, value = 1 },
            }),
        Choice("jing_cross_designer_jing", "让静态帮忙",
            "静态把背景里的莱维裁掉了。唐薄认为这次修改准确命中需求。", 1, nil, {
                { type = "ADD_RELATION", npcId = TANG_ID, value = 1 },
                { type = "ADD_NPC_FLAG", npcId = TANG_ID,
                    key = "levi_cropped_from_photo", value = true },
            }),
        Choice("jing_cross_designer_original", "劝唐薄发原图",
            "唐薄：“那我拍照的意义是什么？”原图没有获得发布权限。", 0, nil, {
                { type = "ADD_NPC_FLAG", npcId = TANG_ID,
                    key = "refused_original_photo", value = true },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, LU_SI_ID, TANG_ID },
        locationIds = { "gym" }, priority = 26, occupiesMajorSlot = false,
        handlingPriority = "normal", systemTriggered = false,
        ignoreLocationAvailability = true, conditions = {
            requiredIntroducedNpcIds = { NPC_ID, LU_SI_ID, TANG_ID },
            requiredAvailableNpcIds = { NPC_ID, LU_SI_ID, TANG_ID },
        } }),

    Event("jing_tai_human_plugins", "《工作以外的人体插件》", [[你在公司附近看见静态。

她挂着工牌，包里却塞着急救呼吸膜、护腕、相机和一副泳镜。

“公司只允许我当程序员。”

“下班以后，我的插件比较多。”]], {
        Choice("jing_tai_plugins_certificate", "问起急救证", "“证只能证明某一天答对过大部分题。真出事还是得先判断呼吸。”", 9, nil, {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "first_aid_registered", value = true },
        }),
        Choice("jing_tai_plugins_bag", "问她为什么每天带这么多东西", "“因为不知道今天会切到哪个人生线程。”", 8, nil, {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "first_aid_registered", value = true },
        }),
    }, { storyStage = 3, conditions = {
        minMonthsSinceIntroduction = 3,
        requiredEvents = { "jing_tai_not_competing" },
    } }),

    Event("jing_tai_passing_green", "《经过潮湿的绿色》", [[静态给你看了一张旅行照片。

没有景点，只有潮湿的路、褪色的墙和一小块过曝的天空。

“不记得是哪里了。”

“但那天我经过了。人不一定非要抵达什么，经过也算。”]], {
        Choice("jing_tai_green_keep", "请她把照片留下", "它没有用途，也没有被删除。", 10, { "stress", -3 }),
        Choice("jing_tai_green_route", "下次也去一条没有目的的路", "“可以。不要给经过写 KPI。”", 9, { "stress", -3 }),
    }, { storyStage = 4, conditions = {
        minMonthsSinceIntroduction = 5,
        requiredEvents = { "jing_tai_human_plugins" },
    } }),

    Event("jing_tai_body_not_spec", "《身体不是需求文档》", [[你身上仍有一处异常，却准备继续按原计划训练。

静态站在选项旁边。

“这个选项谁写的？”

你说是自己。

“那更严重了。需求方、开发、测试和事故责任人是同一个人。”]], {
        Choice("jing_tai_spec_rest", "本月主动休息", "“能停下来的人，通常比硬撑的人厉害。”", 5, nil, {
            { type = "ADD_FACT", value = "CHOSE_REST" },
        }),
        Choice("jing_tai_spec_reduce", "降低训练强度", "“可以，灰度发布。”", 3),
        Choice("jing_tai_spec_push", "仍然准备冲击极限", "“行，你准备直接上生产环境。”", -2),
    }, { storyStage = 5, priority = 76, conditions = {
        minMonthsSinceIntroduction = 7,
        anomalyLevelAtLeast = 1,
        requiredEvents = { "jing_tai_passing_green" },
    }, retainPendingWhenConditionsChange = true }),

    Event("jing_tai_cat_hair", "《猫毛证明她存在》", [[静态有一段时间没有出现。

但卧推凳、医院缴费窗口和骑行道长椅上，都出现了颜色可疑的猫毛。

系统无法确认来源。

人物状态仍然显示：不在场，但存在。]], {
        Choice("jing_tai_hair_record", "把猫毛作为存在证明归档", "系统接受了这份证据，但拒绝解释证据为什么粘在你衣服上。", 10, nil, {
            { type = "SET_NPC_STATE", npcId = NPC_ID, value = "不在场，但存在。" },
        }),
    }, { storyStage = 6, conditions = {
        minMonthsSinceIntroduction = 9,
        requiredEvents = { "jing_tai_body_not_spec" },
    } }),

    Event("jing_tai_alive_photo", "《她不是来教你正确生活的》", [[你问静态，怎样才能把人生过好。

“我不知道。”

“证只能证明我某天答对过题。举起过的重量，也不能证明以后不会受伤。”

她把相机递给你。

“但你现在还在。先拍一张。”]], {
        Choice("jing_tai_photo_take", "拍下一张没有用途的照片", "照片进入永久存档。不能出售，也没有属性加成。", 12, nil, {
            { type = "ADD_JING_TAI_RECORD", value = {
                id = "alive_photo",
                text = "一张你还活着时拍的照片。",
            } },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "outside_relationship_system", value = true },
            { type = "ADD_SHARED_EXPERIENCE", npcId = NPC_ID, value = {
                id = "jing_tai_alive_photo",
                type = "RELATIONSHIP",
                text = "你们拍下一张没有用途、也不能删除的照片。",
            } },
        }),
    }, { type = "DEEP", storyStage = 7, priority = 90, conditions = {
        minTrust = 38,
        minMonthsSinceIntroduction = 10,
        requiredEvents = { "jing_tai_cat_hair" },
    } }),

    Event("jing_tai_knows_hao_lover", "《静态知道那是谁了》", [[静态：“视频里那个就是浩天天？”

玩家：“嗯。”

静态：“你男朋友？”

玩家：“嗯。”

静态：“四肢确实很多。”]], {
        Choice("jing_tai_knows_hao_confirm", "确认她理解正确", "静态知道了浩天天是谁，也知道了你们是什么关系。", 3, nil, {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "knows_hao_tiantian", value = true },
        }),
    }, { type = "CROSS", npcIds = { NPC_ID, "hao_tiantian" },
        ignoreLocationAvailability = true, priority = 45, occupiesMajorSlot = false,
        conditions = { introCompleted = true,
            requiredGlobalEvents = { "hao_lover_jing_tai_reveal" },
            requiredNpcRelationshipResults = { hao_tiantian = "LOVER" } } }),
}

return { Events = Events }
