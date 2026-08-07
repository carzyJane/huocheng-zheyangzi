local NPC_ID = "zhou_xu"

local function Effects(trust, options)
    options = options or {}
    local effects = { { type = "ADD_RELATION", npcId = NPC_ID, value = trust or 0 } }
    if options.affinity then
        table.insert(effects, { type = "ADD_NPC_AFFINITY", npcId = NPC_ID,
            key = options.affinity[1], value = options.affinity[2] })
    end
    if options.stateDelta then
        table.insert(effects, { type = "STATE_DELTA",
            target = "liveState." .. options.stateDelta[1], delta = options.stateDelta[2] })
    end
    if options.abstract then
        table.insert(effects, { type = "ADD_NPC_COUNTER", npcId = NPC_ID,
            key = "abstractness", value = options.abstract })
    end
    for _, effect in ipairs(options.extra or {}) do table.insert(effects, effect) end
    return effects
end

local function Choice(id, text, feedback, trust, options)
    options = options or {}
    return {
        id = id, text = text,
        resultText = { "周序关系 " .. ((trust or 0) >= 0 and "+" or "") .. tostring(trust or 0), feedback },
        effects = Effects(trust, options),
        relationshipRoute = options.relationshipRoute,
        consequenceHint = options.consequenceHint,
        deferEventCompletion = options.deferEventCompletion,
        disallowPartnerReplacement = options.disallowPartnerReplacement,
    }
end

local function Event(id, title, body, choices, options)
    options = options or {}
    return {
        id = id, title = "《" .. title .. "》", body = body,
        category = "npc", source = "npc", eventCategory = "NPC_EVENT",
        eventNpcId = NPC_ID, eventBadge = "♟ 人物事件",
        handlingPriority = options.handlingPriority or "normal",
        type = options.type or "STORY", npcIds = options.npcIds or { NPC_ID },
        locationIds = options.locationIds or { "gym", "commercial_gym" },
        priority = options.priority or 72, occupiesMajorSlot = options.occupiesMajorSlot ~= false,
        earliestMonth = options.earliestMonth or 1,
        preferredMonth = options.preferredMonth or options.earliestMonth or 1,
        expireMonth = 2400, canDefer = true,
        storyStage = options.storyStage, conditions = options.conditions or {},
        revealedFlags = options.revealedFlags, awarenessReveals = options.awarenessReveals,
        openingCandidate = options.openingCandidate == true,
        bypassMidStageGate = options.bypassMidStageGate == true,
        relationshipNode = options.relationshipNode == true,
        relationshipNodeText = options.relationshipNodeText,
        repeatable = options.repeatable, cooldownMonths = options.cooldownMonths,
        choices = choices,
    }
end

local Events = {}
local function Add(event) table.insert(Events, event) end
local function Chain(id, title, body, previousId, choices, options)
    options = options or {}
    options.conditions = options.conditions or {}
    options.conditions.requiredEvents = options.conditions.requiredEvents or { previousId }
    options.conditions.introCompleted = options.conditions.introCompleted ~= false and true or false
    options.earliestMonth = options.earliestMonth or 2
    Add(Event(id, title, body, choices, options))
end

Add(Event("zhouxu_c01_venue_approval", "场地审批", [[健身房的猫趴在陌生男人的训练包上。旁边放着一只深绿色保温杯。

周序没有赶猫，只站着等待。

玩家：“你不把它抱走？”
周序：“它还没完成场地验收。”]], {
    Choice("zhouxu_c01_help", "我帮你抱走？", "周序：“强制干预可能影响审批。”", 4),
    Choice("zhouxu_c01_cup", "你的杯子挺旧", "周序：“猫还剩一半。”", 4, { abstract = 1 }),
    Choice("zhouxu_c01_wait", "那你继续等", "周序：“谢谢旁听。”", 0),
}, { type = "INTRO", priority = 88, occupiesMajorSlot = false,
    openingCandidate = true, bypassMidStageGate = true,
    conditions = { introCompleted = false, requiredUnintroducedNpcIds = { NPC_ID } } }))

Chain("zhouxu_c02_not_in_plan", "计划里没有", [[周序严格计时，记录重量、次数和主观疲劳。

玩家：“今天状态不错，不加点重量？”
周序：“计划里没有。”]], "zhouxu_c01_venue_approval", {
    Choice("zhouxu_c02_push", "趁状态好突破一下", "博士期间偶尔改计划，通常会延期。", 0),
    Choice("zhouxu_c02_table", "你每次都这么按表练？", "计划是为了保护状态差的一天。", 5, { affinity = { "friend", 1 } }),
    Choice("zhouxu_c02_safe", "练得太保守了", "周序提前结束器械轮换。", -4),
})
Chain("zhouxu_c03_two_sets", "还有两组", [[昆坤：“还有几组？”
周序：“两组。”
昆坤：“行。”

两分钟后，周序开始下一组。]], "zhouxu_c02_not_in_plan", {
    Choice("zhouxu_c03_know", "你们认识？", "刚完成本月最长的一次交流。", 4),
    Choice("zhouxu_c03_relation", "你们关系不好？", "没有关系。", 3, { abstract = 1 }),
    Choice("zhouxu_c03_style", "你们训练方式差很多", "但都能把杠铃片放回去。", 5, { affinity = { "friend", 1 } }),
}, { type = "COMMON", occupiesMajorSlot = false, priority = 24 })
Chain("zhouxu_c04_cup_contents", "杯中内容", "周序每做完一组，都会从保温杯里喝一口。\n\n玩家：“今天里面是什么？”", "zhouxu_c03_two_sets", {
    Choice("zhouxu_c04_coffee", "咖啡？", "错误。", 0),
    Choice("zhouxu_c04_electrolyte", "电解质水？", "错误。", 0),
    Choice("zhouxu_c04_liquid", "液体？", "回答正确。", 4, { abstract = 1 }),
    Choice("zhouxu_c04_drink", "给我喝一口", "高关系时，他倒出一点温水：“基础设施。”", 5, { affinity = { "friend", 1 } }),
}, { type = "COMMON", occupiesMajorSlot = false, priority = 22 })
Chain("zhouxu_c05_change_one", "只改一个", "周序征得一名新手同意后，只纠正了一个动作问题。\n\n玩家：“你明明还看出了其他问题。”", "zhouxu_c02_not_in_plan", {
    Choice("zhouxu_c05_why", "为什么不全说？", "一次改太多，会全部忘掉。", 5),
    Choice("zhouxu_c05_plan", "你可以直接给他安排计划", "不知道睡眠、伤病和目标，不具备立项条件。", 4),
    Choice("zhouxu_c05_like", "你很喜欢指导别人？", "没有。但不想看见他受伤。", 6, { affinity = { "friend", 1 } }),
})
Chain("zhouxu_c06_return_loading", "归国加载", "周序在休息区处理报销系统、研究文档和训练记录。保温杯已经空了。\n\n周序：“我在避免回家上班。”", "zhouxu_c05_change_one", {
    Choice("zhouxu_c06_adapt", "回来以后适应吗？", "语言已经恢复。人类社会还在加载。", 5),
    Choice("zhouxu_c06_phd", "海归博士，听起来很厉害", "听起来通常比实际情况顺利。", 4),
    Choice("zhouxu_c06_income", "收入怎么样？", "这段访谈可以结束了。", -4),
}, { revealedFlags = { returning_phd_revealed = true } })
Chain("zhouxu_c07_stop_training", "计划外停训", "周序坐在猫旁边，没有换训练鞋。他睡了四小时，肩膀不舒服，压力偏高。", "zhouxu_c06_return_loading", {
    Choice("zhouxu_c07_less", "来都来了，少练一点", "能练和应该练是两件事。", -4),
    Choice("zhouxu_c07_rest", "那就休息", "计划允许。", 5, { stateDelta = { "energy", 2 } }),
    Choice("zhouxu_c07_stay", "我陪你坐一会儿", "可以。", 7, { affinity = { "friend", 1 }, stateDelta = { "stress", -4 } }),
    Choice("zhouxu_c07_excuse", "你是不是找借口？", "是的。借口包括健康。", -7),
})
Chain("zhouxu_c08_stable", "稳定不是空白", "周序连续几周没有增长，仍按原计划训练，也没有突然换动作。", "zhouxu_c07_stop_training", {
    Choice("zhouxu_c08_change", "不换个计划吗？", "先调整睡眠和训练量。", 5),
    Choice("zhouxu_c08_force", "强行冲一次重量？", "突破平台不需要制造事故。", 0),
    Choice("zhouxu_c08_progress", "最近至少没有退步", "长期项目里，稳定不是空白数据。", 7),
})
Chain("zhouxu_c09_curator_absent", "馆长缺勤", "健身房的猫今天没有出现。周序训练时频繁看向猫窝。\n\n周序：“场地负责人今天旷工。”", "zhouxu_c08_stable", {
    Choice("zhouxu_c09_work", "没有猫就不练了？", "基层员工只能正常上班。", 4),
    Choice("zhouxu_c09_find", "它可能在储物柜后面", "你们找到正在睡觉的猫。", 5),
    Choice("zhouxu_c09_goal", "你到底是来练还是来看猫？", "项目可以有多个目标。", 4, { abstract = 1 }),
}, { type = "COMMON", occupiesMajorSlot = false, priority = 24 })
Chain("zhouxu_c10_loose_lid", "杯盖松动", "周序用手指敲着保温杯，手机屏幕短暂显示：《杯盖松动 demo 7》。", "zhouxu_c09_curator_absent", {
    Choice("zhouxu_c10_music", "你在做音乐？", "没有充分证据。", 4),
    Choice("zhouxu_c10_play", "播放一下", "拒绝未经授权的人体实验。", 4, { abstract = 1 }),
    Choice("zhouxu_c10_beat", "你敲得挺准", "杯子受过训练。", 4),
}, { type = "COMMON", occupiesMajorSlot = false, priority = 22 })
Chain("zhouxu_c11_static_reveal", "静态失控", "静态盯住周序：“序列外老师？”\n\n周序：“这里没有这个人。现在是练背时间。”\n\n你得知周序还是地下嘻哈歌手“序列外”。", "zhouxu_c08_stable", {
    Choice("zhouxu_c11_rapper", "你居然会说唱？", "我也会使用洗衣机。", 4),
    Choice("zhouxu_c11_sign", "序列外老师，签个杯子", "不签保温杯。", 4, { abstract = 1 }),
    Choice("zhouxu_c11_rhythm", "难怪你总敲节奏", "证据链已经形成。", 5),
    Choice("zhouxu_c11_tell", "我要告诉其他人", "我来这里是训练的。", -7),
}, { revealedFlags = { sequence_outside_revealed = true }, npcIds = { NPC_ID, "jing_tai" },
    conditions = { requiredEvents = { "zhouxu_c08_stable" }, requiredIntroducedNpcIds = { "jing_tai" } } })
Chain("zhouxu_c12_no_degree_gate", "不是中专也可以", "有人惊讶博士也做嘻哈。\n\n周序：“不是中专也可以做嘻哈啊。问题是偏见，不是学历。”", "zhouxu_c11_static_reveal", {
    Choice("zhouxu_c12_no_gate", "学历和音乐没有准入关系", "周序认可了这个结论。", 7),
    Choice("zhouxu_c12_rare", "博士 rapper 确实很稀有", "谢谢展品介绍。", -4),
    Choice("zhouxu_c12_bias", "别拿中专当笑话", "问题是偏见，不是学历。", 7),
    Choice("zhouxu_c12_market", "你可以用博士身份宣传", "学位证可以单独演出。", -4),
})
Chain("zhouxu_c13_only_training", "这里只训练", "周序仍照常训练，从不主动谈论音乐。\n\n周序：“音乐是音乐。这里只训练。”", "zhouxu_c12_no_degree_gate", {
    Choice("zhouxu_c13_separate", "所以音乐是音乐，健身是健身", "目前没有合并部门的计划。", 5),
    Choice("zhouxu_c13_rapper", "我还以为你会更像个 rapper", "你对 rapper 的体型有统一标准？", 4),
    Choice("zhouxu_c13_gym", "我更喜欢健身房里的你", "这是出现频率最高的版本。", 5, { affinity = { "romance", 2 } }),
})

local c14Wait = Choice("zhouxu_c14_wait", "只是经常碰见", "关系暂时不锁定。", 0, { deferEventCompletion = true })
Chain("zhouxu_c14_after_close", "闭馆后十分钟", "猫钻进器械下面不肯出来。你和周序坐在地垫上等待。\n\n周序：“你每次和我说话，是因为猫吗？”", "zhouxu_c13_only_training", {
    Choice("zhouxu_c14_lover", "一开始是，后来不是", "这个答案存在歧义。你可以继续研究。", 8, {
        affinity = { "romance", 3 }, relationshipRoute = "lover", consequenceHint = "进入恋人候选线",
        extra = { { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "lover_candidate", value = true } },
    }),
    Choice("zhouxu_c14_friend", "因为你很适合当朋友", "评价听起来不高，但有效期很长。", 8, {
        affinity = { "friend", 3 }, relationshipRoute = "friend", consequenceHint = "关系将锁定为挚友",
        extra = { { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" } },
    }),
    c14Wait,
}, { type = "DEEP", priority = 105, storyStage = 5, relationshipNode = true,
    relationshipNodeText = "最初因为猫停下来，后来停留的理由已经改变。",
    conditions = { requiredEvents = { "zhouxu_c13_only_training" }, minTrust = 45 } })

local function Branch(id, title, body, previous, relationship, choices, options)
    options = options or {}
    options.conditions = options.conditions or {}
    options.conditions.requiredEvents = { previous }
    if relationship then options.conditions.requiredRelationshipResult = relationship end
    Chain(id, title, body, previous, choices, options)
end

Branch("zhouxu_f01_protocol", "共同训练协议", "周序：“不互相改计划，不临时比赛，不拍失败视频。”\n玩家：“那一起练什么？”\n周序：“各练各的。”", "zhouxu_c14_after_close", "BEST_FRIEND", {
    Choice("zhouxu_f01_deal", "成交", "共同训练协议生效。", 7),
    Choice("zhouxu_f01_invite", "你很不会邀请人", "但邀请成功了。", 4),
    Choice("zhouxu_f01_push", "搭子就该互相刺激", "那取消合作。", -4),
})
Branch("zhouxu_f02_failed_data", "失败数据", "你的训练最近没有增长。周序：“也没有受伤和退步。”", "zhouxu_f01_protocol", "BEST_FRIEND", {
    Choice("zhouxu_f02_continue", "所以继续练？", "调整，不推翻。", 5, { stateDelta = { "stress", -10 } }),
    Choice("zhouxu_f02_comfort", "你在安慰我？", "是。同时有数据支持。", 4),
    Choice("zhouxu_f02_push", "我要直接冲重量", "我可以保护，但不会赞成。", 0),
})
Branch("zhouxu_f03_stop_collecting", "停止采集", "周序状态很差：“我知道你是关心，但我现在不想提交说明。”", "zhouxu_f02_failed_data", "BEST_FRIEND", {
    Choice("zhouxu_f03_ok", "好，需要的时候找我", "好。", 7),
    Choice("zhouxu_f03_hide", "朋友之间不该隐瞒", "朋友不是访问权限。", -7),
    Choice("zhouxu_f03_stay", "那我陪你坐一会儿", "你平时也没多精彩。", 7),
})
Branch("zhouxu_f04_empty_cup", "空杯", "周序忙着回复工作消息，忘了接水。保温杯又是空的。", "zhouxu_f03_stop_collecting", "BEST_FRIEND", {
    Choice("zhouxu_f04_water", "我帮你接水", "谢谢。", 7),
    Choice("zhouxu_f04_forget", "你连喝水都忘？", "系统资源不足。", 4),
    Choice("zhouxu_f04_drink", "喝完再工作", "收到合理干预。", 5),
    Choice("zhouxu_f04_plan", "你应该重新安排时间", "今天已经开过一次组会。", -4),
})
Branch("zhouxu_f05_no_explanation", "不需要解释", "静态想问新作品，但周序状态疲惫，也不想在训练时切换身份。", "zhouxu_f04_empty_cup", "BEST_FRIEND", {
    Choice("zhouxu_f05_wait", "让静态等他练完", "边界得到尊重。", 5, { extra = { { type = "ADD_RELATION", npcId = "jing_tai", value = 4 } } }),
    Choice("zhouxu_f05_answer", "你就回答一下吧", "现在不想切换身份。", -4),
    Choice("zhouxu_f05_refuse", "替周序拒绝", "我可以自己说。", 0),
})
Branch("zhouxu_f06_fixed_variable", "固定变量", "闭馆前，周序把一个贴着白猫的新保温杯递给你。\n\n周序：“训练纪念品。你经常忘记接水。”", "zhouxu_f05_no_explanation", "BEST_FRIEND", {
    Choice("zhouxu_f06_pair", "这是情侣款吗？", "不是。回答太快了。", 4),
    Choice("zhouxu_f06_together", "以后一起用", "杯子不建议混用。一起训练可以。", 8, { extra = { { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "peer_review", value = true } } }),
    Choice("zhouxu_f06_keep", "我会好好保存", "建议使用。", 8, { extra = { { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "peer_review", value = true } } }),
}, { type = "FINAL", priority = 120 })

local romance = {
    { "r01_observation", "观察对象", "周序训练间隙频繁看向你，却说只是在观察你会不会擦器械。" },
    { "r02_spotting", "保护动作", "周序为你卧推保护，距离很近。他忘了计数：“本组数据作废。”" },
    { "r03_not_date", "非约会训练", "周序确认你明天是否来训练。停顿后，他承认也可以理解为约。" },
    { "r04_two_versions", "两个版本", "静态在听“序列外”的歌。周序在旁边做腿弯举。舞台和台下都是他。" },
    { "r05_outlier", "异常值", "周序承认自己有些嫉妒：“这是我的异常值，不需要你负责。”" },
}
local previousRomance = "zhouxu_c14_after_close"
for index, item in ipairs(romance) do
    local id = "zhouxu_" .. item[1]
    Branch(id, item[2], item[3], previousRomance, nil, {
        Choice(id .. "_close", index == 1 and "你可以直接看" or "直接回应他", "关系样本继续增加。", 6, { affinity = { "romance", 2 } }),
        Choice(id .. "_steady", "保持诚实", "周序记录了一次正向反馈。", 5, { affinity = { "romance", 1 } }),
        Choice(id .. "_avoid", "回避这个话题", "样本暂时无效。", index >= 4 and -4 or 0),
    }, { conditions = { requiredFlags = { lover_candidate = true } } })
    previousRomance = id
end

local r06Wait = Choice("zhouxu_r06_wait", "让我考虑", "保留恋人候选状态。", 0, { deferEventCompletion = true })
Branch("zhouxu_r06_no_abstract", "不写摘要", "闭馆前，周序试图分析关系风险。\n\n玩家：“别写摘要，直接说。”\n周序：“我喜欢你。”", previousRomance, nil, {
    Choice("zhouxu_r06_yes", "我也喜欢你", "【解锁关系：恋人】", 10, { relationshipRoute = "lover", disallowPartnerReplacement = true,
        extra = { { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "LOVER" } } }),
    Choice("zhouxu_r06_sample", "目前结论就这些？", "样本量有限，可以继续采集。", 10, { relationshipRoute = "lover", disallowPartnerReplacement = true,
        extra = { { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "LOVER" } } }),
    r06Wait,
}, { type = "DEEP", priority = 118, relationshipNode = true,
    relationshipNodeText = "不写摘要以后，他只剩下一句直接的结论。" })

local loverStages = {
    { "r07_trial", "恋爱试运行", "第一次以恋人身份共同训练，周序提前擦干净了你常用的器械。", 5 },
    { "r08_missing", "消失的训练日", "项目压力增加后，周序连续十多天没有出现，回复也越来越慢。", 7 },
    { "r09_apology_cup", "杯子里的道歉", "周序把保温杯递给你，里面装着你喜欢的饮料：“这是开始，不是结案。”", 7 },
    { "r10_ask_help", "请求帮助", "你收到消息：今天状态不好。不需要解决方案。可以来陪我坐一会儿吗？", 7 },
    { "r11_long_project", "长期项目", "猫再次趴在训练包上。\n\n周序：“我以前以为关系稳定以后可以减少维护。后来发现不是。我想继续学。”", 10 },
}
local loverPrevious = "zhouxu_r06_no_abstract"
for index, item in ipairs(loverStages) do
    local id = "zhouxu_" .. item[1]
    local extra = nil
    if index == #loverStages then
        extra = { { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "stable_variable", value = true } }
    end
    Branch(id, item[2], item[3], loverPrevious, "LOVER", {
        Choice(id .. "_honest", index == #loverStages and "那就继续" or "认真回应", "你们继续维护这段关系。", item[4], { extra = extra }),
        Choice(id .. "_learn", index == #loverStages and "你还有很多要学" or "说清楚彼此需要什么", "已纳入长期计划。", item[4], { extra = extra }),
    }, { type = index == #loverStages and "FINAL" or "STORY", priority = index == #loverStages and 125 or 82 })
    loverPrevious = id
end

-- 关系稳定后的健身房重复互动。
Add(Event("zhouxu_relationship_repeat", "基础设施", "周序用深绿色保温杯敲了两下节奏。猫占据训练包，你占据旁边的位置。", {
    Choice("zhouxu_repeat_friend", "各练各的", "共同训练协议继续有效。", 1, { stateDelta = { "stress", -5 } }),
    Choice("zhouxu_repeat_lover", "共享组间休息", "周序为你装了喜欢的饮料。", 1, { stateDelta = { "stress", -6 } }),
}, { type = "COMMON", occupiesMajorSlot = false,
    repeatable = true, cooldownMonths = 4, priority = 0,
    conditions = { requiredAnyRelationshipResults = { "BEST_FRIEND", "LOVER" } } }))

local function Cross(id, title, body, npcIds, prerequisite)
    Add(Event(id, title, body, {
        Choice(id .. "_observe", "观察并记录这个场面", "这次交流被健身房记录下来。", 2),
    }, { type = "CROSS", npcIds = npcIds, occupiesMajorSlot = false, priority = 18,
        conditions = { requiredEvents = { prerequisite }, requiredIntroducedNpcIds = npcIds } }))
end

Cross("zhouxu_s01_real_person", "真人比封面厚", "静态：“我以为你本人会更瘦一点。”\n周序：“封面没有腿。”\n两人同时看向路过的昆坤。", { NPC_ID, "jing_tai" }, "zhouxu_c11_static_reveal")
Cross("zhouxu_s02_fan_rules", "粉丝守则", "静态想让周序签名，但周序正在做组。训练结束后，他在训练记录本背面签了名。", { NPC_ID, "jing_tai" }, "zhouxu_s01_real_person")
Cross("zhouxu_s03_filter_loss", "偶像滤镜损耗", "静态：“你在想新歌词吗？”\n周序：“我在判断还能不能站起来。”\n周序：“偶像滤镜出现损耗？”", { NPC_ID, "jing_tai" }, "zhouxu_s02_fan_rules")
Cross("zhouxu_s04_forgot_lyrics", "忘词的人", "静态比周序更熟悉他自己的歌词。\n周序：“已经发表的数据不需要长期背诵。”", { NPC_ID, "jing_tai" }, "zhouxu_s03_filter_loss")
Cross("zhouxu_s05_not_material", "不是宣传素材", "静态：“我只是听歌。他来这里是训练的。”\n周序：“粉丝行为通过审核。”", { NPC_ID, "jing_tai" }, "zhouxu_s04_forgot_lyrics")

Cross("zhouxu_k01_two_systems", "双系统运行", "昆坤：“还有几组？”\n周序：“两组。”\n玩家：“交流一下训练方法？”\n昆坤：“不用。”\n周序：“同意。”", { NPC_ID, "kun_kun" }, "zhouxu_c03_two_sets")
Cross("zhouxu_k02_no_push", "今天不冲", "周序正在减载。昆坤确认下一次训练恢复原重量后，只问：“回来了？”\n周序：“回来了。”", { NPC_ID, "kun_kun" }, "zhouxu_k01_two_systems")
Cross("zhouxu_k03_spot", "保护", "周序需要深蹲保护，昆坤主动站到身后。\n周序：“谢谢。”\n昆坤：“嗯。”\n周序：“器械安全合作。”", { NPC_ID, "kun_kun" }, "zhouxu_k02_no_push")
Cross("zhouxu_k04_highest_review", "最高评价", "昆坤：“腿练得可以。”\n周序：“谢谢昆老师。”\n昆坤：“别这么叫。”\n周序：“好的，昆老师。”", { NPC_ID, "kun_kun" }, "zhouxu_k03_spot")
Cross("zhouxu_k05_sing", "能唱就唱", "有人质疑博士为什么做嘻哈。昆坤：“能唱就唱。”\n周序：“请代我感谢昆老师。我们没有设置该交流模块。”", { NPC_ID, "kun_kun" }, "zhouxu_k04_highest_review")

Cross("zhouxu_t01_conditional_handsome", "条件性小帅", "唐薄：“安静的时候有一点帅，说话以后需要重新判断。”\n周序：“感谢评审。”", { NPC_ID, "tang_bo" }, "zhouxu_c06_return_loading")
Cross("zhouxu_t02_limited_skin", "限时皮肤", "唐薄：“你在台上居然有点帅，但一下台就没了。”\n周序：“系统自动恢复默认设置。”", { NPC_ID, "tang_bo" }, "zhouxu_c11_static_reveal")
Cross("zhouxu_t03_degree_bias", "学历误区", "唐薄提起地下说唱学历刻板印象。\n周序：“不是中专也可以做嘻哈啊。学历和唱歌没有关系。”", { NPC_ID, "tang_bo" }, "zhouxu_t02_limited_skin")
Cross("zhouxu_t04_attraction_zero", "性缩力完成", "周序抱着猫汇报训练完成度。唐薄：“我之前为什么会觉得他有点帅？”\n玩家：“光线问题。”", { NPC_ID, "tang_bo" }, "zhouxu_t03_degree_bias")

Cross("zhouxu_l01_legs", "腿练得可以", "莱维：“腿练得不错。”\n周序：“谢谢。上肢项目经费不足。”\n莱维：“我只是在夸腿。”", { NPC_ID, "levi" }, "zhouxu_c05_change_one")
Cross("zhouxu_l02_form_review", "动作修正", "莱维提醒周序右脚靠前。周序调整后问：“现在呢？”\n莱维：“可以。”\n周序：“谢谢外部审查。”", { NPC_ID, "levi" }, "zhouxu_l01_legs")
Cross("zhouxu_l03_recovery_day", "恢复日", "莱维：“以前我会硬练。”\n周序：“现在呢？”\n莱维：“看情况。”\n周序：“医学取得了阶段性胜利。”", { NPC_ID, "levi" }, "zhouxu_l02_form_review")
Cross("zhouxu_l04_whose_cup", "谁的杯子", "莱维误喝周序的保温杯。\n周序：“现在存在伦理问题。”\n随后仔细清洗杯盖：“执行标准流程。”", { NPC_ID, "levi" }, "zhouxu_l03_recovery_day")
Cross("zhouxu_l05_reliable_spot", "可靠保护", "器械故障让玩家动作失衡，莱维和周序同时扶住重量。没人争抢功劳。", { NPC_ID, "levi" }, "zhouxu_l04_whose_cup")

Cross("zhouxu_a01_marketing_claim", "宣传结论", "阿若推荐新品。周序看完标签：“宣传结论比我的论文大胆。”\n阿若：“买不买？”\n周序：“买。味道不错。”", { NPC_ID, "a_ruo" }, "zhouxu_c06_return_loading")
Cross("zhouxu_a02_cup_update", "杯子拒绝更新", "阿若用猫咪限定贴纸推销新水杯。周序沉默三秒：“贴纸单卖吗？”", { NPC_ID, "a_ruo" }, "zhouxu_a01_marketing_claim")
Cross("zhouxu_a03_not_in_plan", "计划里没有", "阿若推荐快速突破平台期的商品。周序：“平台期不是紧急故障。计划里没有。”", { NPC_ID, "a_ruo" }, "zhouxu_a02_cup_update")
Cross("zhouxu_a04_cat_purchase", "猫咪采购", "阿若拿出更安全的猫玩具。周序买下两个：“一个现场使用，一个作为冗余。”", { NPC_ID, "a_ruo" }, "zhouxu_a03_not_in_plan")
Cross("zhouxu_a05_buff", "恢复数据发生变化", "周序注意到你的恢复、情绪和训练量都变了。\n周序：“担心和评价不是一件事。我希望你知道自己承担了什么。”", { NPC_ID, "a_ruo" }, "zhouxu_a04_cat_purchase")

Cross("zhouxu_g01_cat_meeting", "猫咪年度会议", "所有人讨论猫是否妨碍训练。昆坤问：“序列外是谁？”全场安静。\n周序抱起保温杯：“会议结束。”", { NPC_ID, "a_ruo", "levi", "tang_bo", "jing_tai", "kun_kun" }, "zhouxu_c11_static_reveal")
Cross("zhouxu_g02_handsome_vote", "周序到底帅不帅", "最终评价：部分角度是小帅哥，动态表现存在严重性缩力。\n周序：“建议扩大样本量。”", { NPC_ID, "a_ruo", "levi", "tang_bo", "jing_tai", "kun_kun" }, "zhouxu_g01_cat_meeting")
Cross("zhouxu_g03_training_debate", "训练体系辩论", "昆坤要练狠，莱维要动作，周序要持续，唐薄要好看。猫撞倒保温杯，所有人停止辩论去扶杯子。", { NPC_ID, "a_ruo", "levi", "tang_bo", "jing_tai", "kun_kun" }, "zhouxu_g02_handsome_vote")
Cross("zhouxu_g04_closing", "闭馆", "广播提醒闭馆。周序蹲在角落找杯盖。猫从跑步机下把它推出来。\n周序：“馆长完成资产清点。”", { NPC_ID, "a_ruo", "levi", "tang_bo", "jing_tai", "kun_kun" }, "zhouxu_g03_training_debate")

local ZhouXuEventData = { Events = Events }
return ZhouXuEventData
