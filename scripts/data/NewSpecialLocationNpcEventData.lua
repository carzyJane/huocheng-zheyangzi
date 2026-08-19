local NewSpecialLocationNpcEventData = {}

local function Effects(npcId, relation, extras)
    local result = { { type = "ADD_RELATION", npcId = npcId, value = relation or 0 } }
    for _, effect in ipairs(extras or {}) do table.insert(result, effect) end
    return result
end

local function Choice(id, text, result, npcId, relation, extras, options)
    options = options or {}
    return {
        id = id, text = text, resultText = { result },
        effects = Effects(npcId, relation, extras),
        relationshipRoute = options.relationshipRoute,
        consequenceHint = options.consequenceHint,
    }
end

local function Event(id, title, body, npcId, locationId, choices, options)
    options = options or {}
    return {
        id = id, title = title, body = body,
        category = "npc", source = "npc", eventCategory = "NPC_EVENT",
        eventNpcId = npcId, eventBadge = "♟ 人物事件",
        type = options.type or "STORY", npcIds = options.npcIds or { npcId },
        locationIds = { locationId }, locationId = locationId,
        trigger = "LOCATION_VISIT", eventType = options.eventType or "NPC_STORY",
        priority = options.priority or 75, storyStage = options.storyStage,
        relationshipNode = options.relationshipNode,
        relationshipNodeText = options.relationshipNodeText,
        ignoreLocationAvailability = options.ignoreLocationAvailability,
        choices = choices,
        conditions = options.conditions or { introCompleted = true },
    }
end

local Events = {}
local function Add(event) table.insert(Events, event) end

-- 乔眠｜攀岩馆
local QIAO, CLIMB = "qiao_mian", "climbing_gym"
Add(Event("qiaomian_intro_brain_flash", "《脑内首攀》", [[乔眠躺在保护垫上，盯着一条蓝色路线。

乔眠：“第三个点换手，第六个点要动态。”

你：“你不上去？”

乔眠：“已经在脑子里完攀了。”]], QIAO, CLIMB, {
    Choice("qiao_intro_follow", "按她说的路线爬", "路线真的成立。乔眠仍然没有起来。", QIAO, 5, {
        { type = "ADD_NPC_FLAG", npcId = QIAO, key = "route_preview_unlocked", value = true },
    }),
    Choice("qiao_intro_lie", "在旁边一起躺下", "你们共同完成了一次没有发生的训练。", QIAO, 4, {
        { type = "STATE_DELTA", target = "liveState.stress", delta = -4 },
        { type = "ADD_NPC_FLAG", npcId = QIAO, key = "route_preview_unlocked", value = true },
    }),
    Choice("qiao_intro_count", "告诉她脑内完攀不算", "乔眠：“所以目前没有失败。”", QIAO, 2, {
        { type = "ADD_NPC_FLAG", npcId = QIAO, key = "route_preview_unlocked", value = true },
    }),
}, { type = "INTRO", eventType = "FIRST_MEET", priority = 190,
    conditions = {
        introCompleted = false, requiredUnintroducedNpcIds = { QIAO },
        requiredLocationHandledVisits = { locationId = CLIMB, count = 1 },
    } }))
Add(Event("qiaomian_skin_state", "《皮肤状态》", [[乔眠捏了捏自己的指尖。

乔眠：“今天皮太嫩，不适合爬。”

你：“你昨天说皮太干。”

乔眠：“说明我的判断一直很稳定。”]], QIAO, CLIMB, {
    Choice("qiao_skin_accept", "接受她的医学判断", "乔眠继续保持稳定。", QIAO, 2),
    Choice("qiao_skin_tape", "给她一块肌贴", "她把肌贴收好，理由暂时少了一个。", QIAO, 4),
    Choice("qiao_skin_shoes", "直接把攀岩鞋递给她", "她坐起来了，但先检查鞋带。", QIAO, 5),
}, { storyStage = 2, conditions = { requiredEvents = { "qiaomian_intro_brain_flash" } } }))
Add(Event("qiaomian_only_not_start", "《只要不上》", [[玩家问乔眠为什么总是不开始。

乔眠：“只要不上去，就不会在最后一个点掉下来。”

你：“也不会爬完。”

乔眠：“所以结果还算开放。”]], QIAO, CLIMB, {
    Choice("qiao_open_end", "尊重开放式结局", "结果继续开放。", QIAO, 2),
    Choice("qiao_easy_route", "陪她尝试一条简单路线", "她终于把鞋穿上了。", QIAO, 5),
    Choice("qiao_mat", "告诉她掉下来也只是在垫子上", "乔眠看了一眼身下的保护垫。", QIAO, 4),
}, { storyStage = 3, conditions = { requiredEvents = { "qiaomian_skin_state" } } }))
Add(Event("qiaomian_that_competition", "《那次比赛》", [[乔眠曾经参加过一次攀岩比赛，在决赛最后一个点掉了下来。

乔眠：“所有人都说我差一点。听久了，就不太想知道自己还差多少。”]], QIAO, CLIMB, {
    Choice("qiao_almost_climbed", "差一点也是爬过", "她没有反驳。", QIAO, 5),
    Choice("qiao_no_ask", "不再追问", "你们安静看了一会儿墙。", QIAO, 4),
    Choice("qiao_no_rank", "邀请她爬一条没有排名的路线", "她开始系鞋带。", QIAO, 6),
}, { storyStage = 4, conditions = { requiredEvents = { "qiaomian_only_not_start" } } }))
Add(Event("qiaomian_start_before_think", "《先上再想》", [[你还没来得及问，乔眠已经上墙了。

她爬完一条很简单的路线，落到垫子上。

乔眠：“这条不算。”

你：“你下来了才开始找借口。”

她安静地笑了一下。]], QIAO, CLIMB, {
    Choice("qiao_praise", "立刻夸她", "她把镁粉袋盖在脸上。", QIAO, 5),
    Choice("qiao_ignore", "假装什么都没发生", "乔眠也假装，但没有重新躺下。", QIAO, 4),
    Choice("qiao_next", "指向下一条路线", "乔眠：“你开始得有点过量了。”", QIAO, 6),
}, { storyStage = 5, conditions = { requiredEvents = { "qiaomian_that_competition" } } }))
Add(Event("qiaomian_rest_day", "《今天真的不爬》", [[乔眠坐在保护垫上，鞋还在包里。

乔眠：“今天不是害怕。就是累。”

你没有把鞋递给她，也没有指向任何一条简单路线。

过了一会儿，她把一瓶水推到你面前。

乔眠：“你居然没有鼓励我。”]], QIAO, CLIMB, {
    Choice("qiao_rest_accept", "陪她把今天休完", "训练没有发生。见面正常完成。", QIAO, 6),
    Choice("qiao_rest_food", "去买点吃的回来", "你们第一次没有讨论下一个点怎么抓。", QIAO, 7),
}, { storyStage = 6, conditions = {
    requiredEvents = { "qiaomian_start_before_think" },
    minMonthsSinceGlobalEvent = { eventId = "qiaomian_start_before_think", months = 1 },
} }))
Add(Event("qiaomian_no_wall_meeting", "《墙外也有见面》", [[攀岩馆临时维护。

乔眠在门口看了十分钟通知，然后问你要不要去便利店坐一会儿。

没有路线，没有镁粉，也没有最后一个点。

她还是没有提前离开。]], QIAO, CLIMB, {
    Choice("qiao_outside_drink", "和她去喝点东西", "你们聊到店员开始收第二排椅子。", QIAO, 7),
    Choice("qiao_outside_walk", "沿街慢慢走一圈", "这条路线没有难度等级，也顺利走完了。", QIAO, 6),
}, { storyStage = 7, conditions = {
    requiredEvents = { "qiaomian_rest_day" },
    minMonthsSinceGlobalEvent = { eventId = "qiaomian_rest_day", months = 1 },
} }))
Add(Event("qiaomian_relationship_route", "《垫子旁边的位置》", [[乔眠给你留了身边最软的位置。

最近几次，你们有时爬墙，有时只吃东西，有时谁也不解释为什么来了。

乔眠：“所以，你以后来，是为了爬，还是为了见我？”]], QIAO, CLIMB, {
    Choice("qiao_route_friend", "两件事都可以不用解释", "你们决定继续做会互相拖起来、也允许对方休息的人。", QIAO, 8, {
        { type = "SET_RELATIONSHIP_RESULT", npcId = QIAO, value = "BEST_FRIEND" },
        { type = "SET_NPC_TRUST", npcId = QIAO, value = 60 },
    }, { relationshipRoute = "friend", consequenceHint = "进入挚友路线，之后不会自动切换" }),
    Choice("qiao_route_lover", "下个休息日，单独和我见面", "乔眠想了一会儿，把下个休息日留给了你。", QIAO, 8, {
        { type = "SET_RELATIONSHIP_RESULT", npcId = QIAO, value = "LOVER" },
        { type = "SET_NPC_TRUST", npcId = QIAO, value = 60 },
    }, { relationshipRoute = "lover", consequenceHint = "进入恋人路线，之后不会自动切换" }),
}, { storyStage = 8, relationshipNode = true,
    relationshipNodeText = "这次选择会确定乔眠之后的关系路线。",
    conditions = {
        minTrust = 35, requiredEvents = { "qiaomian_no_wall_meeting" },
        minMonthsSinceGlobalEvent = { eventId = "qiaomian_no_wall_meeting", months = 1 },
    } }))
Add(Event("qiaomian_friend_rest_permission", "《不用劝的那天》", [[乔眠发来消息：今天不爬。

过了两分钟，她又补了一句：但你可以来。

你带着两份吃的坐到保护垫上。她没有解释状态，你也没有替她制定恢复计划。

乔眠：“原来挚友不是负责把人劝上墙的。”]], QIAO, CLIMB, {
    Choice("qiao_friend_stay_rest", "负责把吃的递过去", "今天没有训练成果，但有人好好休息了。", QIAO, 5),
}, { storyStage = 9, conditions = {
    requiredRelationshipResult = "BEST_FRIEND",
    requiredEvents = { "qiaomian_relationship_route" },
    minMonthsSinceGlobalEvent = { eventId = "qiaomian_relationship_route", months = 1 },
} }))
Add(Event("qiaomian_friend_final", "《还剩一把》", [[乔眠躺了十分钟，自己坐了起来。

乔眠：“再爬一把就回去。”

你：“你终于会主动开始了。”

乔眠：“不是主动。是你还没走。”]], QIAO, CLIMB, {
    Choice("qiao_friend_one_more", "陪她再爬一把", "强化版路线预读已经解锁。", QIAO, 6, {
        { type = "ADD_NPC_FLAG", npcId = QIAO, key = "brain_flash_rest_unlocked", value = true },
    }),
}, { type = "FINAL", storyStage = 10, priority = 100,
    conditions = {
        requiredRelationshipResult = "BEST_FRIEND",
        requiredEvents = { "qiaomian_friend_rest_permission" },
        minMonthsSinceGlobalEvent = { eventId = "qiaomian_friend_rest_permission", months = 1 },
    } }))
Add(Event("qiaomian_lover_first_rest_day", "《休息日见面》", [[乔眠真的在休息日出现了。

她没有带攀岩鞋，只带了一个空得很轻的包。

乔眠：“我差点把鞋塞进去。后来觉得今天应该给别的事留位置。”

你们吃完饭，又绕了很远才回去。]], QIAO, CLIMB, {
    Choice("qiao_lover_keep_day", "不替今天安排训练", "这个休息日没有被偷偷改成恢复训练。", QIAO, 5),
}, { storyStage = 9, conditions = {
    requiredRelationshipResult = "LOVER",
    requiredEvents = { "qiaomian_relationship_route" },
    minMonthsSinceGlobalEvent = { eventId = "qiaomian_relationship_route", months = 1 },
} }))
Add(Event("qiaomian_lover_final", "《不要躺着告白》", [[乔眠躺在垫子上看着你。

乔眠：“这件事我本来准备再想一段时间。”

你：“这次已经想了很久。”

乔眠：“可以。但今天先不用证明任何结果。”]], QIAO, CLIMB, {
    Choice("qiao_lover_lie_down", "在她身边坐下来", "你们没有急着把关系变成下一项任务。", QIAO, 6),
}, { type = "FINAL", storyStage = 10, priority = 100,
    conditions = {
        requiredRelationshipResult = "LOVER",
        requiredEvents = { "qiaomian_lover_first_rest_day" },
        minMonthsSinceGlobalEvent = { eventId = "qiaomian_lover_first_rest_day", months = 1 },
    } }))

-- 戴全｜网球场
local DAI, TENNIS = "dai_quan", "tennis_court"
Add(Event("daiquan_intro_third_racket", "《第三支拍》", [[戴全打丢一球，立刻走向球包。

戴全：“这支拍今天反馈不对。”

他换上第三支球拍。比分仍然没有变化。]], DAI, TENNIS, {
    Choice("dai_intro_difference", "询问三支拍的区别", "戴全讲到了球场关灯。", DAI, 5),
    Choice("dai_intro_skill", "提醒他可能不是球拍的问题", "他开始检查你的判断参数。", DAI, 2),
    Choice("dai_intro_bag", "夸他的球包很大", "戴全：“这是最低配置。”", DAI, 4),
}, { type = "INTRO", eventType = "FIRST_MEET", priority = 190,
    conditions = {
        introCompleted = false, requiredUnintroducedNpcIds = { DAI },
        requiredLocationHandledVisits = { locationId = TENNIS, count = 1 },
    } }))
Add(Event("daiquan_string_feedback", "《线床反馈》", [[戴全按了按你的球拍线。

戴全：“你这个磅数太随缘了。”

你：“能打就行。”

戴全：“网球不能只有能打就行。”]], DAI, TENNIS, {
    Choice("dai_tune_racket", "让他帮忙调拍", "网球场前台开放了器材租赁。", DAI, 6, {
        { type = "ADD_NPC_FLAG", npcId = DAI, key = "racket_rental_unlocked", value = true },
    }),
    Choice("dai_random", "坚持随缘", "戴全受到了一点伤害。器材租赁仍然开放。", DAI, 2, {
        { type = "ADD_NPC_FLAG", npcId = DAI, key = "racket_rental_unlocked", value = true },
    }),
    Choice("dai_serve", "问他能不能先发个球", "他终于想起球场还有球。", DAI, 4, {
        { type = "ADD_NPC_FLAG", npcId = DAI, key = "racket_rental_unlocked", value = true },
    }),
}, { storyStage = 2, conditions = { requiredEvents = { "daiquan_intro_third_racket" } } }))
Add(Event("daiquan_new_shoes", "《新鞋适应期》", [[戴全今天状态很差。

戴全：“新鞋还没适应场地。”

你：“上周不是刚买了一双？”

戴全：“那双已经不适合我现在的打法。”]], DAI, TENNIS, {
    Choice("dai_fourth_shoes", "推荐第四双鞋", "戴全认真记下型号。", DAI, 3),
    Choice("dai_old_shoes", "劝他把旧鞋穿回来", "旧鞋没有解决正手，但至少停止了测试。", DAI, 5),
    Choice("dai_style_change", "假装看出了打法变化", "戴全第一次觉得你理解参数。", DAI, 4),
}, { storyStage = 3, conditions = { requiredEvents = { "daiquan_string_feedback" } } }))
Add(Event("daiquan_cheapest_racket", "《最便宜的一支》", [[戴全把一支旧球拍借给你。

戴全：“这支比较普通，你先凑合。”

你用它赢了比赛。]], DAI, TENNIS, {
    Choice("dai_return", "把球拍还给他", "他把拍线检查了两遍。", DAI, 4),
    Choice("dai_keep_borrowing", "问能不能继续借", "戴全附上了完整使用说明。", DAI, 5),
    Choice("dai_try_normal", "让他也试试普通装备", "比分第一次没有得到装备解释。", DAI, 6),
}, { storyStage = 4, conditions = { requiredEvents = { "daiquan_new_shoes" } } }))
Add(Event("daiquan_first_racket", "《第一支拍》", [[戴全小时候一直借学校的公共球拍。

戴全：“当时我一直觉得，等我有自己的拍就会打得很好。”

你：“后来呢？”

戴全：“后来我有了很多支。”]], DAI, TENNIS, {
    Choice("dai_already_good", "这已经很不错了", "戴全看着自己的球包。", DAI, 4),
    Choice("dai_skill_update", "球技还可以继续更新", "这次他没有先更新装备。", DAI, 6),
    Choice("dai_old_match", "陪他使用旧球拍打一场", "旧球拍没有提供借口，也没有妨碍比赛。", DAI, 7),
}, { storyStage = 5, conditions = { requiredEvents = { "daiquan_cheapest_racket" } } }))
Add(Event("daiquan_relationship_route", "《球包只留一个位置》", [[戴全把一只护腕递给你。

戴全：“这一项配置需要确认用途。”]], DAI, TENNIS, {
    Choice("dai_route_friend", "以后只带一支拍来打球", "戴全同意暂停产品测试。", DAI, 8, {
        { type = "SET_RELATIONSHIP_RESULT", npcId = DAI, value = "BEST_FRIEND" },
        { type = "SET_NPC_TRUST", npcId = DAI, value = 60 },
    }, { relationshipRoute = "friend", consequenceHint = "进入挚友路线" }),
    Choice("dai_route_lover", "戴上同款护腕", "戴全：“只是双打识别系统。”", DAI, 8, {
        { type = "SET_RELATIONSHIP_RESULT", npcId = DAI, value = "LOVER" },
        { type = "SET_NPC_TRUST", npcId = DAI, value = 60 },
    }, { relationshipRoute = "lover", consequenceHint = "进入恋人路线" }),
}, { storyStage = 6, relationshipNode = true,
    relationshipNodeText = "这次选择会确定戴全之后的关系路线。",
    conditions = { minTrust = 25, requiredEvents = { "daiquan_first_racket" } } }))
Add(Event("daiquan_friend_final", "《只带一支》", [[戴全今天只背了一个很小的球包。

你：“其他装备呢？”

戴全：“今天打球。不做产品测试。”]], DAI, TENNIS, {
    Choice("dai_friend_play", "开始打球", "高级器材免费试用已经解锁。", DAI, 6, {
        { type = "ADD_NPC_FLAG", npcId = DAI, key = "free_racket_trial_unlocked", value = true },
    }),
}, { type = "FINAL", storyStage = 7, priority = 100,
    conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "daiquan_relationship_route" } } }))
Add(Event("daiquan_lover_final", "《双打配置》", [[戴全递给你一只和他同款的护腕。

戴全：“不是情侣款。”

你：“那是什么？”

戴全：“避免双打时认错队友。”]], DAI, TENNIS, {
    Choice("dai_lover_wristband", "接受双打配置", "他今天穿了另一只同款护腕。", DAI, 6),
}, { type = "FINAL", storyStage = 7, priority = 100,
    conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "daiquan_relationship_route" } } }))

-- 甄自然｜骑行道
local ZHEN, CYCLE = "zhen_ziran", "cycling_route"
Add(Event("zhenziran_intro_close_computer", "《关闭码表》", [[甄自然按掉了手机屏幕。

甄自然：“骑车应该听身体，不该听数据。”

停顿了一会儿。

甄自然：“今天均速大概二十七点四。”]], ZHEN, CYCLE, {
    Choice("zhen_how_know", "问 ta 怎么知道", "甄自然：“身体知道。”", ZHEN, 5, {
        { type = "ADD_NPC_FLAG", npcId = ZHEN, key = "no_data_mode_unlocked", value = true },
    }),
    Choice("zhen_agree", "赞同无数据骑行", "ta 又确认了一次手机已经关掉。", ZHEN, 4, {
        { type = "ADD_NPC_FLAG", npcId = ZHEN, key = "no_data_mode_unlocked", value = true },
    }),
    Choice("zhen_open_meter", "打开自己的码表", "甄自然准确地没有看。", ZHEN, 2, {
        { type = "ADD_NPC_FLAG", npcId = ZHEN, key = "no_data_mode_unlocked", value = true },
    }),
}, { type = "INTRO", eventType = "FIRST_MEET", priority = 190,
    conditions = {
        introCompleted = false, requiredUnintroducedNpcIds = { ZHEN },
        requiredLocationHandledVisits = { locationId = CYCLE, count = 1 },
    } }))
Add(Event("zhenziran_casual_ride", "《随便骑》", [[甄自然邀请你轻松骑一圈。十分钟后，速度越来越快。

你：“不是随便骑吗？”

甄自然：“这是身体自然选择的速度。”]], ZHEN, CYCLE, {
    Choice("zhen_follow", "继续跟", "你的身体没有参与选择。", ZHEN, 4),
    Choice("zhen_slow", "主动降速", "甄自然在前面等了一会儿。", ZHEN, 5),
    Choice("zhen_segment", "问 ta 是不是在冲段", "甄自然：“没有公开承认。”", ZHEN, 6),
}, { storyStage = 2, conditions = { requiredEvents = { "zhenziran_intro_close_computer" } } }))
Add(Event("zhenziran_segment_end", "《路段末端》", [[前方出现一块不起眼的路牌。甄自然突然站起来加速。

通过路牌后，ta 又恢复平静。

甄自然：“刚才风比较顺。”]], ZHEN, CYCLE, {
    Choice("zhen_expose", "拆穿 ta", "风明明是逆的。", ZHEN, 5),
    Choice("zhen_nod", "配合点头", "你们共同尊重了逆风的隐私。", ZHEN, 3),
    Choice("zhen_sprint_first", "下次提前冲刺", "甄自然开始认真看你。", ZHEN, 6),
}, { storyStage = 3, conditions = { requiredEvents = { "zhenziran_casual_ride" } } }))
Add(Event("zhenziran_screenshot_evidence", "《截图证据》", [[甄自然的手机掉了出来。相册里全是路段排名截图。

甄自然：“这是研究城市道路结构。”

你：“为什么每张都有你的名次？”

甄自然：“方便定位。”]], ZHEN, CYCLE, {
    Choice("zhen_academic", "接受学术解释", "研究材料得到保留。", ZHEN, 4),
    Choice("zhen_full_rank", "要求查看完整排名", "ta 最终还是把屏幕递给你。", ZHEN, 6),
    Choice("zhen_delete", "帮 ta 删除截图", "甄自然立刻从最近删除里恢复。", ZHEN, 3),
}, { storyStage = 4, conditions = { requiredEvents = { "zhenziran_segment_end" } } }))
Add(Event("zhenziran_not_uploaded", "《不上传的一次》", [[甄自然今天骑得很慢。到终点后，ta 没有打开手机。

甄自然：“工作已经每天在衡量所有东西。有时候我不想连出来玩，也要证明自己没退步。”]], ZHEN, CYCLE, {
    Choice("zhen_no_record", "今天不记录", "这次骑行没有进入任何排名。", ZHEN, 7),
    Choice("zhen_slow_home", "陪 ta 慢慢骑回去", "终点之后还有一段不需要计时的路。", ZHEN, 6),
    Choice("zhen_data_record", "告诉 ta 数据也可以只是记录", "ta 保存了记录，没有打开排名。", ZHEN, 5),
}, { storyStage = 5, conditions = { requiredEvents = { "zhenziran_screenshot_evidence" } } }))
Add(Event("zhenziran_relationship_route", "《不公开的路线》", [[甄自然准备骑进一条没有排名的岔路。

甄自然：“这次不需要向任何人证明路线成立。”]], ZHEN, CYCLE, {
    Choice("zhen_route_friend", "一起骑一趟完全不上传的路线", "你们决定保留一条没有记录的共同路线。", ZHEN, 8, {
        { type = "SET_RELATIONSHIP_RESULT", npcId = ZHEN, value = "BEST_FRIEND" },
        { type = "SET_NPC_TRUST", npcId = ZHEN, value = 60 },
    }, { relationshipRoute = "friend", consequenceHint = "进入挚友路线" }),
    Choice("zhen_route_lover", "不问终点，继续跟着 ta", "甄自然确认你还在身后。", ZHEN, 8, {
        { type = "SET_RELATIONSHIP_RESULT", npcId = ZHEN, value = "LOVER" },
        { type = "SET_NPC_TRUST", npcId = ZHEN, value = 60 },
    }, { relationshipRoute = "lover", consequenceHint = "进入恋人路线" }),
}, { storyStage = 6, relationshipNode = true,
    relationshipNodeText = "这次选择会确定甄自然之后的关系路线。",
    conditions = { minTrust = 25, requiredEvents = { "zhenziran_not_uploaded" } } }))
Add(Event("zhenziran_friend_final", "《没有记录》", [[你们骑了一条从没走过的岔路。没有均速，没有排名，也没有路线截图。

甄自然：“今天什么都没留下。”

你：“留下了这条路。”]], ZHEN, CYCLE, {
    Choice("zhen_friend_keep_route", "继续沿陌生路线骑", "风景路线与临时改道已经解锁。", ZHEN, 6, {
        { type = "ADD_NPC_FLAG", npcId = ZHEN, key = "scenic_detour_unlocked", value = true },
    }),
}, { type = "FINAL", storyStage = 7, priority = 100,
    conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "zhenziran_relationship_route" } } }))
Add(Event("zhenziran_lover_final", "《不报终点》", [[甄自然没有告诉你今天骑去哪里。

你：“到底还有多远？”

甄自然：“知道。但你还跟着，所以不重要。”]], ZHEN, CYCLE, {
    Choice("zhen_lover_follow", "继续跟着", "ta 不再报终点，但总会确认你还在身后。", ZHEN, 6),
}, { type = "FINAL", storyStage = 7, priority = 100,
    conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "zhenziran_relationship_route" } } }))

-- 场地交叉事件。参与者只需已解锁且仍在场，偶发来访不改写长期地点配置。
local function Cross(id, title, body, primary, locationId, npcIds, choiceTexts)
    local choices = {}
    for index, text in ipairs(choiceTexts) do
        table.insert(choices, Choice(id .. "_" .. tostring(index), text,
            "这次跨场馆交流被记录为一项无法复现的现场结果。", primary,
            index == 1 and 2 or 1))
    end
    Add(Event(id, title, body, primary, locationId, choices, {
        type = "CROSS", npcIds = npcIds, priority = 50,
        ignoreLocationAvailability = true,
        conditions = { minTrust = 35, requiredIntroducedNpcIds = npcIds },
    }))
end

Cross("qiao_cross_biyi", "《预读结束之前》", "乔眠还在解释第四个点，毕仪已经爬完并落回地面。", QIAO, CLIMB, { QIAO, "bi_yi" }, { "安慰乔眠", "祝贺毕仪", "要求重新讲一遍" })
Cross("qiao_cross_jingtai", "《提前休息》", "静态和乔眠并排躺在保护垫上，迅速同意提前休息。", QIAO, CLIMB, { QIAO, "jing_tai" }, { "加入她们", "赶她们起来", "负责计时" })
Cross("qiao_cross_linwen", "《结果发生》", "林稳说乔眠不是不会，只是不肯让结果发生。", QIAO, CLIMB, { QIAO, "lin_wen" }, { "让乔眠试试", "转移话题", "让林稳先示范" })
Cross("qiao_cross_hao", "《地面项目》", "浩天天躺到乔眠旁边，宣布攀岩馆还有地面项目。", QIAO, CLIMB, { QIAO, "hao_tiantian" }, { "加入脑内运动", "把浩天天拉起来", "拍摄双人训练照" })
Cross("qiao_cross_dai", "《鞋底测试》", "戴全带来三双攀岩鞋。乔眠说他选鞋的时间够她脑内爬五条。", QIAO, CLIMB, { QIAO, DAI }, { "支持戴全", "支持乔眠", "让他们都上墙" })

Cross("dai_cross_lusi", "《失败原因更新》", "戴全说今天线床偏软。露斯建议他先复盘正手。", DAI, TENNIS, { DAI, "lu_si" }, { "支持复盘", "支持正手", "检查线床" })
Cross("dai_cross_hao", "《名媛配色》", "浩天天选中粉色球拍。戴全第一次无法用参数反驳配色。", DAI, TENNIS, { DAI, "hao_tiantian" }, { "支持配色", "支持参数", "全部试一遍" })
Cross("dai_cross_zhou", "《装备解决方案》", "周开单说系统训练更重要。戴全问他用什么拍。", DAI, TENNIS, { DAI, "zhou_kai_dan" }, { "帮周开单回答", "让戴全推荐装备", "离开销售现场" })
Cross("dai_cross_levi", "《参数交流》", "莱维介绍卧推重量，戴全介绍球拍挥重。两人都没有听对方说话。", DAI, TENNIS, { DAI, "levi" }, { "加入参数会议", "分别提问", "悄悄离开" })
Cross("dai_cross_zhen", "《不用装备》", "甄自然说自己从不追求装备。戴全看了一眼 ta 异常昂贵的轮组。", DAI, TENNIS, { DAI, ZHEN }, { "询问价格", "讨论自然主义", "提醒项目不同" })

Cross("zhen_cross_biyi", "《不关心均速》", "毕仪报出均速。甄自然说不关心数字，然后立刻追问逆风段。", ZHEN, CYCLE, { ZHEN, "bi_yi" }, { "把手机递给 ta", "隐藏数据", "表扬毕仪" })
Cross("zhen_cross_jingtai", "《累了就停》", "静态突然停车休息。甄自然缓慢捏住了刹车。", ZHEN, CYCLE, { ZHEN, "jing_tai" }, { "陪静态休息", "陪甄自然骑完", "宣布路段作废" })
Cross("zhen_cross_kun", "《自然状态》", "甄自然说不关注身体数据，接着问昆坤现在体脂多少。", ZHEN, CYCLE, { ZHEN, "kun_kun" }, { "等待回答", "转移话题", "询问双方数据" })
Cross("zhen_cross_hao", "《休闲骑》", "有人超车后甄自然立刻加速。浩天天宣布仙女突然有了胜负欲。", ZHEN, CYCLE, { ZHEN, "hao_tiantian" }, { "跟上", "叫停", "给浩天天加油" })
Cross("zhen_cross_tang", "《自然照片》", "唐薄要求随手拍。甄自然连续调整了八次角度。", ZHEN, CYCLE, { ZHEN, "tang_bo" }, { "继续调整", "直接抓拍", "查看成片数据" })

NewSpecialLocationNpcEventData.Events = Events
return NewSpecialLocationNpcEventData
