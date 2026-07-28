local NPC_ID = "lin_wen"
local LEVI_ID = "levi"
local TANG_ID = "tang_bo"
local LU_SI_ID = "lu_si"
local KUN_ID = "kun_kun"
local BI_YI_ID = "bi_yi"
local A_RUO_ID = "a_ruo"
local HAO_ID = "hao_tiantian"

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
            "林稳关系 " .. ((relation or 0) >= 0 and "+" or "") .. tostring(relation or 0),
            feedback,
        },
        effects = Effects(relation, options),
        relationshipRoute = options.relationshipRoute,
        consequenceHint = options.consequenceHint,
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
        priority = options.priority or 72,
        occupiesMajorSlot = options.occupiesMajorSlot ~= false,
        earliestMonth = options.earliestMonth or 1,
        preferredMonth = options.preferredMonth or options.earliestMonth or 1,
        expireMonth = options.expireMonth or 2400,
        canDefer = true,
        storyStage = options.storyStage,
        conditions = options.conditions or {},
        revealedFlags = options.revealedFlags,
        relationshipNode = options.relationshipNode == true,
        relationshipNodeText = options.relationshipNodeText,
        bypassMidStageGate = options.bypassMidStageGate == true,
        repeatable = options.repeatable,
        choices = choices,
    }
end

local NO_ANSWER_BODY = [[你状态最差的那几天，林稳没有劝你坚持，也没有劝你放弃。

她只问：“这是你想做的，还是你害怕不做以后，自己就什么都不是？”

你回答以后，她点点头。

“人不是靠一直用力活下来的。”
“是靠知道什么时候用力，什么时候放下。”

她陪你走出健身房。那段路没有显示任何身体数值。]]

local Events = {
    Event("linwen_intro", "《还没发生》", [[你第一次见到林稳时，她正在热身。
她的热身重量，是莱维上个月吹过的极限。

莱维：“这个我巅峰期随便做。”
林稳：“哪一年？”
莱维：“状态好的时候。”

林稳点头：“那就是还没发生。”]], {
        Choice("linwen_intro_quiet", "帮莱维把声音调低一点", "解锁人物：林稳。莱维的巅峰期仍未登记。", 6),
        Choice("linwen_intro_year", "继续追问是哪一年", "莱维开始讨论统计口径。林稳继续热身。", 5),
        Choice("linwen_intro_watch", "安静看她热身", "她注意到你没有把热身当成表演。", 7),
    }, { type = "INTRO", npcIds = { NPC_ID, LEVI_ID }, priority = 42,
        earliestMonth = 60, preferredMonth = 60, occupiesMajorSlot = false,
        conditions = {
            introCompleted = false,
            requiredIntroducedNpcIds = { LEVI_ID },
            requiredUnintroducedNpcIds = { NPC_ID },
        } }),

    Event("linwen_no_unsolicited_advice", "《她不指导任何人》", [[林稳看得出所有人的问题，但从不主动纠正。

“人只能听见，自己已经准备好听见的话。”

有人问女生多少斤最好看。
林稳：“到我这个年纪，别人爱不爱你，和体重秤一样，都是家里可以不买的东西。”

提问的人那天照了很久镜子，最后什么也没发。]], {
        Choice("linwen_advice_ready", "记住准备好听见这件事", "她没有指导你，只确认你听见了。", 8),
        Choice("linwen_advice_scale", "问她真的不买体重秤吗", "“买过。后来发现它意见太多。”", 7),
    }, { storyStage = 1,
        conditions = { introCompleted = true, minMonthsSinceIntroduction = 1,
            requiredEvents = { "linwen_intro" } } }),

    Event("linwen_regression", "《退就退了》", [[林稳消失了三个星期。
回来时，她从空杆重新开始。

你问她不怕退步吗。

“退就退了。”
“肌肉不是养到十八岁，就必须送去高考的孩子。”

她的稳定，不是永远不会退步，是退步以后，也知道怎么回来。]], {
        Choice("linwen_regression_return", "陪她从空杆开始", "退步没有被登记成失败。", 10),
        Choice("linwen_regression_exam", "取消肌肉的高考报名", "林稳认为这项手续没有必要，但方向正确。", 9),
    }, { storyStage = 2, conditions = { minMonthsSinceIntroduction = 2,
        requiredEvents = { "linwen_no_unsolicited_advice" } } }),

    Event("linwen_record_happened", "《纪录已经发生了》", [[有人翻出一段旧比赛视频。
视频里的林稳刷新了全国纪录。所有人都看向她，她正在擦跑步机。

有人问：“你为什么从来不说？”
林稳：“纪录已经发生了。我总不能每天早上起床，再破一次给你们看。”

莱维第二天开始到处说自己早就看出来了。没有人理他。]], {
        Choice("linwen_record_keep", "不要求她重新证明", "解锁档案：前全国纪录保持者。", 11, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "national_record_revealed", value = true },
            { type = "SET_NPC_STATE", npcId = NPC_ID, value = "纪录已经发生。今天仍按今天的重量训练。" },
        } }),
        Choice("linwen_record_video", "再看一遍旧视频", "她没有阻止，也没有坐过来一起看。", 9),
    }, { type = "DEEP", storyStage = 3, priority = 105, conditions = {
            minTrust = 20, minMonthsSinceIntroduction = 3,
            requiredEvents = { "linwen_regression" },
        } }),

    Event("linwen_everyone_trains_other", "《所有人都在练别的东西》", [[深夜，林稳看了一圈健身房。

“你们都以为自己在练身体，其实都在练别的东西。”

有人练被看见，有人练被喜欢，有人练让身体替自己说话，也有人只想确认下班以后还有没有力气继续当自己。

她最后看向你。

“你认识了这么多人，看他们变瘦、变壮、受伤、离开、回来。”
“你以为自己在观察他们。”
“其实你只是在等一个答案。”
“你想知道，自己最后会活成谁。”]], {
        Choice("linwen_other_answer", "承认自己在等答案", "林稳没有替你回答。", 12),
        Choice("linwen_other_training", "我只是来训练的", "“很多人一开始都这么说。”", 10),
    }, { type = "DEEP", storyStage = 4, priority = 112,
        conditions = { minTrust = 30, minMonthsSinceIntroduction = 4,
            requiredEvents = { "linwen_record_happened" } } }),

    Event("linwen_breakfast", "《训练结束以后》", [[林稳约你去早餐店。
桌上放着一个旧铁盒，里面有奖牌、病历、购物小票和朋友寄来的明信片。

你问练了这么多年，最后得到了什么。

“没有什么最后。”
“今天能走过来吃面，下午还能去见朋友，就够了。”

“年轻的时候，我以为训练是为了改变身体。”
“后来发现，是为了身体改变以后，我还敢继续生活。”
“训练不是为了永远年轻，是为了老的时候，还能决定今天去哪。”]], {
        Choice("linwen_breakfast_friend", "吃完面，陪她去见朋友", "她没有给你答案，但把你带进了答案之外的生活。", 14, {
            affinity = { "friend", 3 }, relationshipRoute = "friend",
            consequenceHint = "关系将锁定为挚友",
            extra = {
                { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 75 },
                { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" },
                { type = "SET_NPC_STATE", npcId = NPC_ID, value = "会约你吃早饭，也会在训练结束后去见朋友。" },
            },
        }),
    }, { type = "FINAL", storyStage = 5, priority = 135,
        relationshipNode = true,
        relationshipNodeText = "训练不是为了永远年轻，是为了老的时候，还能决定今天去哪。",
        conditions = { minTrust = 40, minMonthsSinceIntroduction = 5,
            requiredEvents = { "linwen_everyone_trains_other" } } }),

    Event("linwen_levi_insight", "《重量加在嗓门上》", [[林稳看着莱维。
“他不是想举得重。他只是希望自己一开口，所有人都看过来。”
“有些人把重量加在杠铃上，有些人把重量加在嗓门上。”

莱维安静了几分钟。]], {
        Choice("linwen_levi_quiet", "珍惜这几分钟", "健身房获得了短暂的低噪声时段。", 4),
    }, { type = "CROSS", npcIds = { NPC_ID, LEVI_ID }, priority = 7,
        occupiesMajorSlot = false, conditions = {
            requiredEvents = { "linwen_everyone_trains_other" },
            requiredIntroducedNpcIds = { LEVI_ID },
        } }),

    Event("linwen_tang_insight", "《那双手本来就没什么力气》", [[林稳说唐薄不是怕胖。
“她怕自己不好看以后，就没有人留下来。”
“可一个人若只能靠变轻，才能被别人抱住，那双手本来就没什么力气。”

唐薄第一次没有收紧小腹。]], {
        Choice("linwen_tang_breathe", "让她先正常呼吸", "唐薄维持了十七秒没有调整体态。", 4),
    }, { type = "CROSS", npcIds = { NPC_ID, TANG_ID }, priority = 6,
        occupiesMajorSlot = false, conditions = {
            requiredEvents = { "linwen_everyone_trains_other" },
            requiredIntroducedNpcIds = { TANG_ID },
        } }),

    Event("linwen_lusi_insight", "《火终于有地方烧》", [[林稳看着露斯。
“她练的不是力量，是下班以后还有没有力气继续当自己。”
“运动没有让她不生气，只是让她的火终于有地方烧。”

露斯：“别说得这么文艺。”
然后订了明天的网球场。]], {
        Choice("linwen_lusi_court", "确认网球场没有产品经理", "露斯表示这正是核心卖点。", 4),
    }, { type = "CROSS", npcIds = { NPC_ID, LU_SI_ID }, priority = 5,
        occupiesMajorSlot = false, conditions = {
            requiredEvents = { "linwen_everyone_trains_other" },
            requiredIntroducedNpcIds = { LU_SI_ID },
        } }),

    Event("linwen_kun_insight", "《身体说得太响》", [[林稳说昆坤以前想让身体替自己说话。
“后来身体说得太响，他反而不知道自己想说什么了。”

昆坤关掉摄像头。那天只练了一组。]], {
        Choice("linwen_kun_camera", "不提醒他打开摄像头", "这一组没有被上传，但确实发生了。", 4),
    }, { type = "CROSS", npcIds = { NPC_ID, KUN_ID }, priority = 4,
        occupiesMajorSlot = false, conditions = {
            requiredEvents = { "linwen_everyone_trains_other" },
            requiredIntroducedNpcIds = { KUN_ID },
        } }),

    Event("linwen_biyi_insight", "《生活偶尔没有表格》", [[林稳说毕仪把工作和训练都安排得很好。
“后来攀岩让她受伤，骑车让她迷路。”
“她终于发现，工作已经够讲秩序了，生活偶尔可以没有表格。”

毕仪第二天骑了一条没规划过的路，只带了充电宝。]], {
        Choice("linwen_biyi_power", "确认充电宝属于最低限度秩序", "毕仪同意。本次偏离仍保留电量。", 4),
    }, { type = "CROSS", npcIds = { NPC_ID, BI_YI_ID }, priority = 3,
        occupiesMajorSlot = false, conditions = {
            requiredEvents = { "linwen_everyone_trains_other" },
            requiredIntroducedNpcIds = { BI_YI_ID },
        } }),

    Event("linwen_aruo_insight", "《身体记账比人诚实》", [[林稳看着阿若。
“他的身体像一本账。药物把收入写得很漂亮，可身体记账比人诚实。”
“欠下的东西，最后都会带利息回来。”

阿若沉默了一会儿：“太屌利了。”
不知道他听懂没有。]], {
        Choice("linwen_aruo_ledger", "让账本暂时保持打开", "阿若决定今天不增加新的收入项目。", 4),
    }, { type = "CROSS", npcIds = { NPC_ID, A_RUO_ID }, priority = 2,
        occupiesMajorSlot = false, conditions = {
            requiredEvents = { "linwen_everyone_trains_other" },
            requiredIntroducedNpcIds = { A_RUO_ID },
        } }),

    Event("linwen_hao_insight", "《所以他最轻》", [[林稳看着浩天天的视频。
“他是这里最早想明白的人。”
“运动可以没有意义。玩得开心，本身就是很贵的能力。”

视频里的浩天天大叫：“天啊仙女，你好哲学！”
然后信号断了。]], {
        Choice("linwen_hao_signal", "等待信号恢复", "信号没有恢复，快乐已经传达完毕。", 4),
    }, { type = "CROSS", npcIds = { NPC_ID, HAO_ID }, priority = 1,
        occupiesMajorSlot = false, conditions = {
            requiredEvents = { "linwen_everyone_trains_other" },
            requiredIntroducedNpcIds = { HAO_ID },
        } }),

    Event("linwen_no_answer_health", "《她没有给你答案》", NO_ANSWER_BODY, {
        Choice("linwen_no_answer_walk", "和她一起走出去", "你没有获得答案，只暂时停止把用力当作唯一答案。", 8),
    }, { type = "DEEP", storyStage = 6, priority = 145, conditions = {
        requiredRelationshipResult = "BEST_FRIEND",
        requiredEvents = { "linwen_breakfast" }, excludedEvents = { "linwen_no_answer_injury" },
        healthAtMost = 45,
    } }),

    Event("linwen_no_answer_injury", "《她没有给你答案》", NO_ANSWER_BODY, {
        Choice("linwen_no_answer_rest", "先把今天放下", "放下没有被登记成放弃。", 8),
    }, { type = "DEEP", storyStage = 6, priority = 145, conditions = {
        requiredRelationshipResult = "BEST_FRIEND",
        requiredEvents = { "linwen_breakfast" }, excludedEvents = { "linwen_no_answer_health" },
        anomalyLevelAtLeast = 3,
    } }),

    Event("linwen_quote_scene", "《留下来的现场》", [[林稳说：“身体不是人生的作品，是人生经过以后，留下来的现场。”

她说完继续收拾杠铃片，没有等待任何人记录。]], {
        Choice("linwen_quote_scene_keep", "把这句话记下来", "她不反对，但认为身体已经记过一份。", 3),
    }, { type = "COMMON", priority = 4, occupiesMajorSlot = false,
        conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "linwen_breakfast" } } }),

    Event("linwen_quote_acceptance", "《渐进接受》", [[林稳说：“渐进超负荷很好。”
“可人生大部分时候，是渐进接受。”]], {
        Choice("linwen_quote_accept", "接受今天的版本", "今天没有刷新纪录，也没有因此失效。", 3),
    }, { type = "COMMON", priority = 3, occupiesMajorSlot = false,
        conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "linwen_quote_scene" } } }),

    Event("linwen_quote_witness", "《身体开始拒绝撒谎》", [[林稳说：“年轻人把身体当简历，老年人把身体当证人。”
“衰老不是身体坏了，是身体开始拒绝替你撒谎。”]], {
        Choice("linwen_quote_witness_keep", "允许证人保留意见", "身体没有撤回证词。", 3),
    }, { type = "COMMON", priority = 2, occupiesMajorSlot = false,
        conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "linwen_quote_acceptance" } } }),

    Event("linwen_quote_where", "《练完以后去哪里》", [[林稳说：“你们总问练成什么样。”
“很少有人问，练完以后要去哪里。”]], {
        Choice("linwen_quote_where_breakfast", "去吃早饭", "训练结束以后，生活重新获得进入权限。", 3),
    }, { type = "COMMON", priority = 1, occupiesMajorSlot = false,
        conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "linwen_quote_witness" } } }),
}

return { Events = Events }
