local NpcEventData = {}

local function LinWenChoice(id, text, trust, result, experienceId, experienceType, extraEffects)
    local effects = {
        { type = "ADD_RELATION", npcId = "lin_wen", key = "trust", value = trust },
        {
            type = "ADD_SHARED_EXPERIENCE", npcId = "lin_wen",
            value = { id = experienceId, type = experienceType or "STORY", text = result[1] },
        },
    }
    for _, effect in ipairs(extraEffects or {}) do table.insert(effects, effect) end
    return { id = id, text = text, effects = effects, resultText = result }
end

NpcEventData.Events = {
    {
        id = "linwen_intro_small_plate",
        kind = "RESPONSE",
        category = "npc",
        source = "npc",
        handlingPriority = "normal",
        type = "INTRO",
        occupiesMajorSlot = false,
        priority = 100,
        title = "少了半公斤",
        body = "你刚准备开始训练，附近一位年长女性正在逐个翻找杠铃片。她看起来不像在找器材，倒像在排查一桩已经拖了三年的旧案。\n\n她抬头问你：\n“你刚才看见半公斤的小片了吗？”",
        npcIds = { "lin_wen" },
        locationIds = { "gym", "commercial_gym" },
        earliestMonth = 1,
        preferredMonth = 1,
        expireMonth = 120,
        canDefer = true,
        storyStage = 0,
        conditions = { introCompleted = false },
        choices = {
            LinWenChoice("linwen_intro_help", "帮她一起找", 10, {
                "你陪她把附近的杠铃片翻了一遍。半公斤的小片最后躺在长凳下面。",
                "她说：‘林稳。’你愣了一下。‘名字。免得下次还叫我阿姨。’",
            }, "met_lin_wen_while_searching", "RELATIONSHIP"),
            LinWenChoice("linwen_intro_point", "指向压在手机支架下面的小片", 14, {
                "你指了指手机支架。失踪的半公斤正承担着稳定拍摄画面的重要工作。",
                "她把小片抽出来：‘林稳。名字。下次别再用阿姨代称。’",
            }, "found_half_kilo_plate", "RELATIONSHIP"),
            LinWenChoice("linwen_intro_dismiss", "说半公斤应该不影响训练", -4, {
                "她看了看你，又看了看杠铃。‘数字不大，不代表可以不算。’",
                "走开前她补了一句：‘林稳。名字。’",
            }, "dismissed_half_kilo_plate", "RELATIONSHIP"),
            LinWenChoice("linwen_intro_ignore", "假装没有听见", -8, {
                "你研究起一台并不需要研究的器械。她最终自己找到了那片半公斤。",
                "经过你身边时她说：‘林稳。下次装没听见以前，至少先记住名字。’",
            }, "ignored_first_greeting", "RELATIONSHIP"),
        },
    },
    {
        id = "lin_wen_small_plate", month = 2, title = "最小的杠铃片",
        body = "林稳请你递一下最小的杠铃片。她训练结束后，又把它单独擦了一遍。",
        choices = {
            LinWenChoice("lin_wen_help", "帮她把片放好", 15, { "你帮她放好了杠铃片。", "她说，人最后都是输在嫌小。" }, "helped_find_small_plate"),
            LinWenChoice("lin_wen_ignore", "继续自己的训练", 2, { "你继续完成自己的训练。", "她独自把最小的片擦干净。" }, "watched_small_plate"),
        },
    },
    {
        id = "lin_wen_commands", month = 4, title = "比赛口令",
        body = "她纠正了旁边人的装片顺序，又准确说出了比赛口令。普通健身房常客的知识范围出现了可疑扩张。",
        choices = {
            LinWenChoice("lin_wen_ask", "问她以前是否比赛", 15, { "你问了她以前的训练。", "她只回答：以前也举过一点。" }, "asked_about_competing"),
            LinWenChoice("lin_wen_no_probe", "不继续追问", 12, { "你没有追问。", "她对此表现出明显的放松。" }, "respected_commands_silence"),
        },
    },
    {
        id = "lin_wen_heavy_set", month = 6, title = "别拍我",
        body = "林稳做完一组很重的深蹲。重量太夸张，你下意识拿起手机，她看了一眼镜头：别拍我，帮我卸片。",
        choices = {
            LinWenChoice("lin_wen_no_photo", "收起手机，帮她卸片", 18, { "你收起手机，帮她卸下杠铃片。", "她第一次主动问起你的训练。" }, "respected_privacy"),
            LinWenChoice("lin_wen_photo", "还是拍下她下一组", -12, { "你还是拍了她下一组深蹲。", "她看见后没有再说什么，提前收拾东西离开了。" }, "ignored_privacy", "STORY", {
                { type = "STATE_DELTA", target = "liveState.stress", delta = 3 },
            }),
        },
    },
    {
        id = "lin_wen_record", month = 8, title = "旧成绩册",
        body = "你在旧比赛成绩中看见了林稳的名字。深蹲、卧推和硬拉后面都有全国纪录标记。",
        choices = {
            LinWenChoice("lin_wen_keep_private", "不把成绩发给别人", 18, { "你保留了这项发现。", "她说：知道就行，别把训练变成表演。" }, "protected_old_record"),
            LinWenChoice("lin_wen_share", "发给健身房群聊", -18, { "纪录很快传遍了群聊。", "此后几周，她避开了人多的时间。" }, "shared_old_record"),
        },
    },
    {
        id = "lin_wen_last_meet", month = 10, title = "更保守的开把",
        body = "林稳准备再参加一次比赛。她在两个开把重量之间犹豫，其中一个更像证明，另一个更像计划。",
        choices = {
            LinWenChoice("lin_wen_conservative", "选能稳定完成的重量", 18, { "你支持了更保守的开把。", "她拍了三下杠铃，说这次先把比赛做完。" }, "supported_conservative_opener"),
            LinWenChoice("lin_wen_prove", "纪录保持者不该保守", -8, { "你建议她证明自己仍然可以。", "她没有反驳，只把重量写回了原处。" }, "pushed_proving_opener"),
        },
    },
    {
        id = "lin_wen_key", month = 12, title = "备用钥匙",
        body = "比赛结束后，林稳把装备柜的备用钥匙放在你面前。她没有介绍这个动作的关系含义。",
        choices = {
            LinWenChoice("lin_wen_accept_key", "收下钥匙", 16, { "你收下了备用钥匙。", "你们成为了挚友。杠铃仍然不会提前下班。" }, "received_spare_key", "RELATIONSHIP", {
                { type = "SET_RELATIONSHIP_RESULT", npcId = "lin_wen", value = "挚友" },
            }),
            LinWenChoice("lin_wen_return_key", "让她自己留着", 8, { "你把钥匙推了回去。", "她说也行，下次记得帮忙搬片。" }, "returned_spare_key", "RELATIONSHIP"),
        },
    },
}

for index = 2, #NpcEventData.Events do
    local event = NpcEventData.Events[index]
    event.kind = "RESPONSE"
    event.category = "npc"
    event.source = "npc"
    event.handlingPriority = "normal"
    event.type = "STORY"
    event.npcIds = { "lin_wen" }
    event.locationIds = { "gym", "commercial_gym" }
    event.earliestMonth = event.month
    event.preferredMonth = event.month
    event.expireMonth = event.month + 3
    event.priority = 40
    event.canDefer = true
    event.storyStage = index - 1
    event.conditions = {
        introCompleted = true,
        requiredEvents = index == 2 and { "linwen_intro_small_plate" }
            or { NpcEventData.Events[index - 1].id },
        excludedEvents = {},
    }
    if event.id == "lin_wen_record" then event.revealedFlags = { revealedRecord = true } end
end

return NpcEventData
