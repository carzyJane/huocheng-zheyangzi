local FirstYearContent = {}

local function StateEffects(health, energy, stress)
    return {
        { type = "STATE_DELTA", target = "liveState.health", delta = health },
        { type = "STATE_DELTA", target = "liveState.energy", delta = energy },
        { type = "STATE_DELTA", target = "liveState.stress", delta = stress },
    }
end

FirstYearContent.CareerEvents = {
    { id = "grad_advisor_trip", month = 1, title = "导师临时出差", body = "课题组短暂进入无人监管的自然保护区。", effects = StateEffects(0, 3, -3) },
    { id = "grad_meeting_extended", month = 3, title = "组会自然延长", body = "会议没有产生结论，但成功吃掉了今晚。", effects = StateEffects(0, -3, 3) },
    { id = "grad_experiment_success", month = 5, title = "实验成功复现", body = "数据第一次承认你们认识。", effects = StateEffects(1, 5, -5) },
    { id = "grad_advisor_recall_y1", month = 7, title = "导师临时召回", body = "你刚换好训练服，课题突然病危。", effects = StateEffects(-1, -5, 5) },
    { id = "grad_minor_revision", month = 9, title = "论文收到小修", body = "今晚不用重写人生，只需要重写其中三分之一。", effects = StateEffects(1, 5, -5) },
    { id = "grad_experiment_failed_y1", month = 11, title = "实验再次失败", body = "数据拒绝复现。哑铃仍然是少数稳定存在的东西。", effects = StateEffects(-1, -5, 5) },
}

for _, event in ipairs(FirstYearContent.CareerEvents) do
    event.kind = "FIXED"
    event.category = "career"
    event.status = "已发生"
    event.conditions = {
        { type = "YEAR_EQUALS", value = 1 },
        { type = "MONTH_EQUALS", value = event.month },
        { type = "IDENTITY_CATEGORY", value = "student" },
    }
    event.facts = { "CAREER_EVENT" }
end

FirstYearContent.BodyEvents = {
    {
        id = "shoulder_repetition_warning", month = 4, title = "肩部重复使用意见",
        body = "肩部在推举后保留了一点存在感。它暂时没有要求停工。",
        effects = {
            { type = "STATE_DELTA", target = "liveState.energy", delta = -4 },
            { type = "STATE_DELTA", target = "liveState.stress", delta = 3 },
            { type = "ABNORMAL_PART", partId = "shoulder", label = "肩部", level = 1, duration = 2 },
        },
    },
    {
        id = "knee_stair_warning", month = 7, title = "膝部对楼梯提出意见",
        body = "你在实验楼和健身房之间反复移动。膝部开始要求行程说明。",
        effects = {
            { type = "STATE_DELTA", target = "liveState.health", delta = -1 },
            { type = "STATE_DELTA", target = "liveState.energy", delta = -5 },
            { type = "ABNORMAL_PART", partId = "knee", label = "膝部", level = 2, duration = 2 },
        },
    },
    {
        id = "wrist_keyboard_warning", month = 10, title = "手腕工作内容发生重叠",
        body = "键盘、手机和器械共同使用了同一只手腕。排班未经过本人批准。",
        effects = {
            { type = "STATE_DELTA", target = "liveState.energy", delta = -4 },
            { type = "STATE_DELTA", target = "liveState.stress", delta = 4 },
            { type = "ABNORMAL_PART", partId = "wrist", label = "手腕", level = 1, duration = 2 },
        },
    },
}

for _, event in ipairs(FirstYearContent.BodyEvents) do
    event.kind = "FIXED"
    event.category = "body"
    event.status = "观察中"
    event.conditions = {
        { type = "YEAR_EQUALS", value = 1 },
        { type = "MONTH_EQUALS", value = event.month },
    }
    event.facts = { "BODY_EVENT" }
end

local function LinWenChoice(id, text, trust, result, extraEffects)
    local effects = {
        { type = "ADD_RELATION", npcId = "lin_wen", key = "trust", value = trust },
        { type = "ADD_SHARED_EXPERIENCE", npcId = "lin_wen", value = result[1] },
    }
    for _, effect in ipairs(extraEffects or {}) do table.insert(effects, effect) end
    return { id = id, text = text, effects = effects, resultText = result }
end

FirstYearContent.NpcEvents = {
    {
        id = "lin_wen_small_plate", month = 2, title = "最小的杠铃片",
        body = "一位退休阿姨请你递一下最小的杠铃片。她训练结束后，又把它单独擦了一遍。",
        choices = {
            LinWenChoice("lin_wen_help", "帮她把片放好", 15, { "你帮她放好了杠铃片。", "她说，人最后都是输在嫌小。" }),
            LinWenChoice("lin_wen_ignore", "继续自己的训练", 2, { "你继续完成自己的训练。", "她独自把最小的片擦干净。" }),
        },
    },
    {
        id = "lin_wen_commands", month = 4, title = "比赛口令",
        body = "她纠正了旁边人的装片顺序，又准确说出了比赛口令。普通退休阿姨的知识范围出现了可疑扩张。",
        choices = {
            LinWenChoice("lin_wen_ask", "问她以前是否比赛", 15, { "你问了她以前的训练。", "她只回答：以前也举过一点。" }),
            LinWenChoice("lin_wen_no_probe", "不继续追问", 12, { "你没有追问。", "她对此表现出明显的放松。" }),
        },
    },
    {
        id = "lin_wen_heavy_set", month = 6, title = "别拍我",
        body = "林稳做完一组很重的深蹲。重量太夸张，你下意识拿起手机，她看了一眼镜头：别拍我，帮我卸片。",
        choices = {
            LinWenChoice("lin_wen_no_photo", "收起手机，帮她卸片", 18, { "你收起手机，帮她卸下杠铃片。", "她第一次主动问起你的训练。" }),
            LinWenChoice("lin_wen_photo", "还是拍下她下一组", -12, { "你还是拍了她下一组深蹲。", "她看见后没有再说什么，提前收拾东西离开了。" }, {
                { type = "STATE_DELTA", target = "liveState.stress", delta = 3 },
            }),
        },
    },
    {
        id = "lin_wen_record", month = 8, title = "旧成绩册",
        body = "你在旧比赛成绩中看见了林稳的名字。深蹲、卧推和硬拉后面都有全国纪录标记。",
        choices = {
            LinWenChoice("lin_wen_keep_private", "不把成绩发给别人", 18, { "你保留了这项发现。", "她说：知道就行，别把训练变成表演。" }),
            LinWenChoice("lin_wen_share", "发给健身房群聊", -18, { "纪录很快传遍了群聊。", "此后几周，她避开了人多的时间。" }),
        },
    },
    {
        id = "lin_wen_last_meet", month = 10, title = "更保守的开把",
        body = "林稳准备再参加一次比赛。她在两个开把重量之间犹豫，其中一个更像证明，另一个更像计划。",
        choices = {
            LinWenChoice("lin_wen_conservative", "选能稳定完成的重量", 18, { "你支持了更保守的开把。", "她拍了三下杠铃，说这次先把比赛做完。" }),
            LinWenChoice("lin_wen_prove", "纪录保持者不该保守", -8, { "你建议她证明自己仍然可以。", "她没有反驳，只把重量写回了原处。" }),
        },
    },
    {
        id = "lin_wen_key", month = 12, title = "备用钥匙",
        body = "比赛结束后，林稳把装备柜的备用钥匙放在你面前。她没有介绍这个动作的关系含义。",
        choices = {
            LinWenChoice("lin_wen_accept_key", "收下钥匙", 16, { "你收下了备用钥匙。", "你们成为了挚友。杠铃仍然不会提前下班。" }),
            LinWenChoice("lin_wen_return_key", "让她自己留着", 8, { "你把钥匙推了回去。", "她说也行，下次记得帮忙搬片。" }),
        },
    },
}

for _, event in ipairs(FirstYearContent.NpcEvents) do
    event.kind = "RESPONSE"
    event.category = "npc"
    event.priority = 100
    event.conditions = {
        { type = "YEAR_EQUALS", value = 1 },
        { type = "MONTH_EQUALS", value = event.month },
    }
end

return FirstYearContent
