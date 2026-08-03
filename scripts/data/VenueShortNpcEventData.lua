local VenueShortNpcEventData = {}

local function Effects(npcId, relation, extras)
    local effects = { { type = "ADD_RELATION", npcId = npcId, value = relation or 0 } }
    for _, effect in ipairs(extras or {}) do table.insert(effects, effect) end
    return effects
end

local function Choice(id, text, result, npcId, relation, extras)
    return {
        id = id,
        text = text,
        resultText = { result },
        effects = Effects(npcId, relation, extras),
    }
end

local function Event(id, title, body, npcId, locationId, choices, options)
    options = options or {}
    return {
        id = id,
        title = "《" .. title .. "》",
        body = body,
        category = "npc",
        source = "npc",
        eventCategory = "NPC_EVENT",
        eventNpcId = npcId,
        eventBadge = "♟ 场馆人物",
        type = options.type or "STORY",
        npcIds = options.npcIds or { npcId },
        locationIds = { locationId },
        locationId = locationId,
        trigger = "LOCATION_VISIT",
        eventType = options.eventType or "NPC_STORY",
        priority = options.priority or 74,
        storyStage = options.storyStage,
        deferForLocationMainStory = options.deferForLocationMainStory,
        ignoreLocationAvailability = options.ignoreLocationAvailability,
        choices = choices,
        conditions = options.conditions or { introCompleted = true },
    }
end

local Events = {}
local function Add(event) table.insert(Events, event) end

local function Intro(id, title, body, npcId, locationId, choices)
    Add(Event(id, title, body, npcId, locationId, choices, {
        type = "INTRO",
        eventType = "FIRST_MEET",
        priority = 185,
        deferForLocationMainStory = true,
        conditions = {
            introCompleted = false,
            requiredUnintroducedNpcIds = { npcId },
            requiredLocationHandledVisits = { locationId = locationId, count = 1 },
        },
    }))
end

local function Story(id, title, body, npcId, locationId, previousId, stage, choices)
    Add(Event(id, title, body, npcId, locationId, choices, {
        storyStage = stage,
        conditions = { requiredEvents = { previousId } },
    }))
end

local function FeatureFlag(npcId, key)
    return { type = "ADD_NPC_FLAG", npcId = npcId, key = key, value = true }
end

-- 池舟｜游泳馆
local CHI, SWIM = "chi_zhou", "swimming_pool"
Intro("chizhou_intro_water_feel", "先建立水感", [[池舟坐在池边，盯着水面。

池舟：“我在建立水感。”

玩家：“你还没碰到水。”

池舟：“所以现在最纯。”]], CHI, SWIM, {
    Choice("chizhou_intro_wait", "陪她继续建立水感", "水感继续保持理论纯度。", CHI, 4, { FeatureFlag(CHI, "water_adjustment_unlocked") }),
    Choice("chizhou_intro_board", "把浮板递给她", "她终于让浮板先接触了水。", CHI, 5, { FeatureFlag(CHI, "water_adjustment_unlocked") }),
})
Story("chizhou_cap_direction", "泳帽方向", [[池舟戴好泳帽，看起来非常满意。

玩家：“是不是反了？”

池舟：“阻力会告诉我答案。”

她下水三秒后重新戴了一次。]], CHI, SWIM, "chizhou_intro_water_feel", 2, {
    Choice("chizhou_cap_silent", "尊重阻力的意见", "阻力完成了现场评审。", CHI, 4),
    Choice("chizhou_cap_help", "帮她把泳帽转回来", "方向恢复，理论仍然有效。", CHI, 5),
})
Story("chizhou_land_accident", "上岸事故", [[池舟游完一千米，动作稳定。

上岸后，她被自己的拖鞋绊了一下。

池舟：“陆地阻力太复杂。”]], CHI, SWIM, "chizhou_cap_direction", 3, {
    Choice("chizhou_land_hold", "扶住她", "她重新获得了陆地使用权。", CHI, 5),
    Choice("chizhou_land_analyse", "分析拖鞋受力", "你们共同确认拖鞋拒绝配合流体力学。", CHI, 4),
})
Story("chizhou_explain_again", "再讲一次", [[池舟向你讲解高肘抱水。

讲到第三遍时，闭馆广播响了。

池舟：“今天理论训练完成。”]], CHI, SWIM, "chizhou_land_accident", 4, {
    Choice("chizhou_explain_four", "申请第四遍", "保安开始参与动作分析。", CHI, 4),
    Choice("chizhou_enter_water", "提醒她下次先下水", "池舟同意把实践加入课程。", CHI, 6),
})

-- 贺组｜CrossFit Box
local HE, CROSSFIT = "he_zu", "crossfit_box"
Intro("hezu_intro_twenty_eighth", "第二十八次", [[贺组做完半个波比跳。

贺组：“二十八！”

玩家：“刚才不是二十五吗？”

贺组：“竞技状态会跳数。”]], HE, CROSSFIT, {
    Choice("hezu_intro_recount", "从二十五重新数", "贺组拒绝回滚竞技状态。", HE, 4, { FeatureFlag(HE, "leaderboard_challenge_unlocked") }),
    Choice("hezu_intro_accept", "接受动态计数", "排行榜新增了一项弹性指标。", HE, 5, { FeatureFlag(HE, "leaderboard_challenge_unlocked") }),
})
Story("hezu_valid_rep", "有效动作", [[教练提醒贺组下蹲深度不够。

贺组：“比赛现场没人拿尺量。”

教练：“但我有眼睛。”]], HE, CROSSFIT, "hezu_intro_twenty_eighth", 2, {
    Choice("hezu_valid_eye", "支持现场视觉检测", "这一次动作完整存在了。", HE, 5),
    Choice("hezu_valid_ruler", "真的找一把尺", "贺组认为设备影响发挥。", HE, 4),
})
Story("hezu_last_two", "最后两次", [[贺组宣布只剩最后两次。

五分钟后，他仍在做最后两次。

贺组：“精神上已经结束了。”]], HE, CROSSFIT, "hezu_valid_rep", 3, {
    Choice("hezu_last_count", "替他数完", "最后两次终于结束了三次。", HE, 5),
    Choice("hezu_last_spirit", "接受精神完赛", "身体决定稍后再完成。", HE, 4),
})
Story("hezu_board_maintenance", "排行榜维护", [[贺组站在白板前擦掉自己的旧成绩。

玩家：“不是刷新了吗？”

贺组：“旧版本数据不再兼容。”]], HE, CROSSFIT, "hezu_last_two", 4, {
    Choice("hezu_board_restore", "恢复旧数据", "两个版本开始互相提出申诉。", HE, 4),
    Choice("hezu_board_mark", "标注动作有效性存疑", "贺组接受了这条脚注。", HE, 6),
})

-- 常歇｜Hyrox 训练点
local CHANG, HYROX = "chang_xie", "hyrox_point"
Intro("changxie_intro_low_speed", "低速推进", [[常歇坐在器械旁喝水。

玩家：“你还练吗？”

常歇：“一直在练。”

玩家：“现在呢？”

常歇：“低速推进阶段。”]], CHANG, HYROX, {
    Choice("changxie_intro_join", "加入低速推进", "训练进度进入肉眼不可见阶段。", CHANG, 5, { FeatureFlag(CHANG, "conservative_pacing_unlocked") }),
    Choice("changxie_intro_timer", "替她看计时器", "下一次休息已准时开始。", CHANG, 4, { FeatureFlag(CHANG, "conservative_pacing_unlocked") }),
})
Story("changxie_shoelace_cycle", "鞋带周期", [[常歇重新系了第三次鞋带。

玩家：“它松了吗？”

常歇：“没有。”

常歇：“但我需要一个合法停顿。”]], CHANG, HYROX, "changxie_intro_low_speed", 2, {
    Choice("changxie_lawful", "批准合法停顿", "鞋带周期通过行政审批。", CHANG, 5),
    Choice("changxie_double", "帮她系成死结", "她开始寻找新的合法停顿。", CHANG, 4),
})
Story("changxie_professional_pace", "专业配速", [[所有人都在冲刺。

常歇缓慢经过终点。

常歇：“他们后面会累。”

一个小时后，她仍然没有明显变快。]], CHANG, HYROX, "changxie_shoelace_cycle", 3, {
    Choice("changxie_follow", "跟她保持配速", "你们稳定地没有追上任何人。", CHANG, 5),
    Choice("changxie_wait_late", "等别人后面累", "别人已经回家了。", CHANG, 4),
})
Story("changxie_do_not_lie", "不躺下", [[常歇拒绝坐到地上。

常歇：“一旦躺下，比赛就获得了心理优势。”

她改坐折叠小凳。]], CHANG, HYROX, "changxie_professional_pace", 4, {
    Choice("changxie_stool", "替她展开小凳", "比赛暂时没有取得心理优势。", CHANG, 6),
    Choice("changxie_floor", "告诉她地面没有参赛", "常歇认为不能轻敌。", CHANG, 4),
})

-- 顾缓｜康复训练室
local GU, REHAB = "gu_huan", "rehab_room"
Intro("guhuan_intro_yesterday", "昨天练了什么", [[顾缓看着你走进来。

顾缓：“昨天硬拉了？”

玩家：“你怎么知道？”

顾缓：“你坐下的时候先和椅子谈判了。”]], GU, REHAB, {
    Choice("guhuan_intro_truth", "承认训练记录", "她把重量安静地写低了一档。", GU, 5, { FeatureFlag(GU, "rehab_protection_unlocked") }),
    Choice("guhuan_intro_deny", "继续嘴硬", "顾缓没有记录你的回答，只记录了坐姿。", GU, 4, { FeatureFlag(GU, "rehab_protection_unlocked") }),
})
Story("guhuan_no_feeling", "没有感觉", [[顾缓让你做一个非常小的动作。

玩家：“没感觉。”

顾缓：“很好。”

玩家：“那练什么？”

顾缓：“练你不要乱发力。”]], GU, REHAB, "guhuan_intro_yesterday", 2, {
    Choice("guhuan_small_action", "继续做小动作", "身体终于停止抢答。", GU, 6),
    Choice("guhuan_add_weight", "申请加一点重量", "申请被当场驳回。", GU, 3),
})
Story("guhuan_already_better", "已经好了", [[玩家：“我感觉已经好了。”

顾缓：“所以你准备去测试？”

你没有回答。

她已经把训练重量写低了一档。]], GU, REHAB, "guhuan_no_feeling", 3, {
    Choice("guhuan_accept_lower", "接受低一档", "身体没有因此失去尊严。", GU, 6),
    Choice("guhuan_not_test", "保证今天不测试", "顾缓：“今天这个词很多余。”", GU, 5),
})
Story("guhuan_pain_scale", "疼痛等级", [[顾缓：“疼痛一到十，多少？”

玩家：“三。”

顾缓：“训练时呢？”

玩家：“七。”

顾缓把笔放下了。]], GU, REHAB, "guhuan_already_better", 4, {
    Choice("guhuan_restate", "重新诚实作答", "疼痛终于获得了正确数字。", GU, 6),
    Choice("guhuan_explain", "解释七也不算很高", "顾缓把最低阻力弹力带递了过来。", GU, 4),
})

-- 岳真｜徒步路线
local YUE, HIKE = "yue_zhen", "hiking_route"
Intro("yuezhen_intro_lost_contact", "失联准备", [[岳真检查完头灯，又检查应急毯。

玩家：“今天走多远？”

岳真：“四公里。”

玩家：“几点回来？”

岳真：“晚饭前。”]], YUE, HIKE, {
    Choice("yuezhen_intro_check", "帮他检查卫星通讯", "公交站保持清晰可见。", YUE, 5, { FeatureFlag(YUE, "trail_discovery_unlocked") }),
    Choice("yuezhen_intro_photo", "替他拍出发照", "他保存了第十四张可能回不来的照片。", YUE, 4, { FeatureFlag(YUE, "trail_discovery_unlocked") }),
})
Story("yuezhen_three_day_food", "第三天口粮", [[岳真正在分装压缩饼干。

玩家：“不是当天回来吗？”

岳真：“户外不能相信计划。”

路线中间有一家罗森。]], YUE, HIKE, "yuezhen_intro_lost_contact", 2, {
    Choice("yuezhen_food_pack", "帮他继续分装", "三天口粮成功装进四公里路线。", YUE, 5),
    Choice("yuezhen_lawson", "标出罗森位置", "岳真将它标记为二号补给站。", YUE, 4),
})
Story("yuezhen_no_mans_land", "无人区", [[岳真发了一篇长文：

《在无人区重新认识自己》

配图右下角露出了便利店招牌。]], YUE, HIKE, "yuezhen_three_day_food", 3, {
    Choice("yuezhen_crop", "提醒他裁掉招牌", "无人区扩大了二十个像素。", YUE, 4),
    Choice("yuezhen_comment", "评论补给条件完善", "岳真没有回复这条评论。", YUE, 5),
})
Story("yuezhen_lightweight", "轻量化", [[岳真决定进行轻量化。

他从背包里拿出一只备用杯子。

背包重量下降了两百克。]], YUE, HIKE, "yuezhen_no_mans_land", 4, {
    Choice("yuezhen_weigh", "记录轻量化成果", "两百克被正式写入户外史。", YUE, 5),
    Choice("yuezhen_more", "指出还有两个杯子", "岳真：“那是不同使用场景。”", YUE, 4),
})

local function Cross(id, title, body, primaryNpcId, locationId, npcIds, choiceTexts)
    local choices = {}
    for index, text in ipairs(choiceTexts) do
        table.insert(choices, Choice(id .. "_" .. tostring(index), text,
            "场馆记录了一次无法标准化的共同训练。", primaryNpcId,
            index == 1 and 2 or 1))
    end
    Add(Event(id, title, body, primaryNpcId, locationId, choices, {
        type = "CROSS",
        npcIds = npcIds,
        priority = 52,
        ignoreLocationAvailability = true,
        conditions = {
            minTrust = -100,
            requiredIntroducedNpcIds = npcIds,
            requiredAvailableNpcIds = npcIds,
        },
    }))
end

Cross("chizhou_cross_hao", "水中仙女", [[浩天天在浅水区突然尖叫。

浩天天：“天啊，我刚才是不是溺水了？”

池舟：“你站起来就行。”

浩天天站了起来。]], CHI, SWIM, { CHI, "hao_tiantian" }, { "让浩天天先站稳", "询问池舟的水感结论", "替仙女保密" })
Cross("chizhou_cross_jing", "岸上救援", [[池舟在岸边被拖鞋绊倒。

静态立刻掏出救护员证。

池舟：“不用救。”

静态：“证已经拿出来了。”]], CHI, SWIM, { CHI, "jing_tai" }, { "配合完成救援流程", "收起拖鞋", "检查救护员证" })

Cross("hezu_cross_lusi", "完整动作", [[露斯看完贺组的一组挺举。

露斯：“你动作只做了一半。”

贺组：“但重量是完整的。”

露斯：“受伤也会很完整。”]], HE, CROSSFIT, { HE, "lu_si" }, { "支持完整动作", "检查完整重量", "离开完整争论" })
Cross("hezu_cross_levi", "双重计数", "莱维和贺组同时开始报自己的成绩。一个往上报重量，一个往上报次数。整个场馆迅速发生了数据膨胀。", HE, CROSSFIT, { HE, "levi" }, { "负责数据审计", "加入成绩播报", "关闭排行榜" })

Cross("changxie_cross_jing", "休息协议", [[静态：“累了就休息。”

常歇：“需要先明确休息时长。”

两人开始制定一份比训练更复杂的休息计划。]], CHANG, HYROX, { CHANG, "jing_tai" }, { "签署休息协议", "直接开始休息", "负责记录时长" })
Cross("changxie_cross_dai", "准备阶段", "戴全整理装备。常歇调整鞋带。四十分钟后，两人仍未开始。但准备质量达到了历史最高水平。", CHANG, HYROX, { CHANG, "dai_quan" }, { "宣布准备完成", "继续优化装备", "替他们按下计时器" })

Cross("guhuan_cross_levi", "替朋友问", [[莱维指着自己的肩。

莱维：“我替朋友问一下。”

顾缓：“你朋友也用你的肩膀疼？”]], GU, REHAB, { GU, "levi" }, { "替朋友挂号", "让莱维诚实一点", "检查朋友的肩膀" })
Cross("guhuan_cross_zhou", "体态评估", "周开单正在给陌生人做免费体态评估。顾缓站在旁边听了一会儿。\n\n顾缓：“你评估完准备卖多少节？”\n\n周开单决定先评估别的区域。", GU, REHAB, { GU, "zhou_kai_dan" }, { "支持顾缓继续旁听", "询问课程价格", "结束这次评估" })

Cross("yuezhen_cross_zhen", "不记录路线", [[甄自然拒绝上传轨迹。

岳真脸色凝重。

岳真：“没有轨迹，发生意外怎么办？”

甄自然：“这里有公交站。”]], YUE, HIKE, { YUE, "zhen_ziran" }, { "指出公交站位置", "支持保存轨迹", "关闭两人的手机" })
Cross("yuezhen_cross_tang", "荒野抓拍", [[唐薄要求岳真拍一张自然徒步照。

岳真让她回到起点重新走一遍。

岳真：“真正的自然不能摆拍。”

他自己刚拍完第十三张出发照。]], YUE, HIKE, { YUE, "tang_bo" }, { "替唐薄重新抓拍", "检查十三张出发照", "尊重自然摆拍" })

VenueShortNpcEventData.Events = Events
return VenueShortNpcEventData
