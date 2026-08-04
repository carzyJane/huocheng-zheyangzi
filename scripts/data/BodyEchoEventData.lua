local BodyEchoEventData = {}

local function Event(id, npcId, dimension, currentTitles, title, body, direction)
    return {
        id = id,
        npcId = npcId,
        dimension = dimension,
        currentTitles = currentTitles,
        title = title,
        body = body,
        direction = direction,
    }
end

BodyEchoEventData.Events = {
    Event("body_echo_tang_giant_flesh", "tang_bo", "bodyType", { "巨兽肉身" },
        "《镜子里太挤了》", [[唐薄看了你几秒。

唐薄：“你最近是不是……练得有点太大了？”

你：“有吗？”

唐薄：“有。看着很挤。”

她重新调整自拍角度，把你裁出了镜子。]]),
    Event("body_echo_tang_mountain", "tang_bo", "bodyType", { "山岳" },
        "《她不太想看》", [[唐薄看见你，又迅速移开视线。

你：“怎么了？”

唐薄：“你现在太大了。”

你：“所以呢？”

唐薄：“有点恶心。我不太想看。”

她说得像这是一项客观检测结果。]]),
    Event("body_echo_tang_smaller", "tang_bo", "bodyType", { "皮包骨", "泡芙人" },
        "《照片看不出来》", [[你：“我最近感觉没什么力气。”

唐薄看了看镜子里的你。

唐薄：“但是这样挺上镜的。”

你：“我说的是没力气。”

唐薄：“照片又看不出来。”]], "down"),
    Event("body_echo_kun_clothes", "kun_kun", "bodyType", { "巨兽肉身", "山岳" },
        "《衣服正在承重》", [[昆坤扫了你一眼。

昆坤：“围度涨了，轮廓没散。”

他停顿了一下。

昆坤：“现在不是你穿衣服。”

昆坤：“是衣服在承重。”]]),
    Event("body_echo_aruo_doorframe", "a_ruo", "bodyType", { "山岳" },
        "《门框问题》", [[阿若绕着你看了一圈。

阿若：“太屌利了。”

你：“哪里屌利？”

阿若：“再大一点，门框就得针对你。”]]),
    Event("body_echo_biyi_volume", "bi_yi", "bodyType", { "巨兽肉身", "山岳" },
        "《体积没有立场》", [[你：“我是不是变得太大了？”

毕仪思考了几秒。

毕仪：“你确实比以前占空间。”

你：“这是好还是不好？”

毕仪：“体积没有立场。”]], "up"),

    Event("body_echo_levi_strength_beast", "levi", "strength", { "巨兽" },
        "《今天练恢复》", [[莱维看着你完成一组。

莱维：“你这个动作行程是不是短了？”

你：“没有。”

莱维：“那可能是杠铃的问题。”

他低头收拾东西。

莱维：“莱维今天练恢复。”]]),
    Event("body_echo_tang_strength", "tang_bo", "strength", { "大力出奇迹", "巨兽" },
        "《会不会变粗》", [[唐薄盯着你手里的重量。

唐薄：“你拿这么重，不怕变粗吗？”

你：“已经拿起来了。”

唐薄沉默了一会儿。

唐薄：“所以才问你。”]], "up"),
    Event("body_echo_lin_strength_beast", "lin_wen", "strength", { "巨兽" },
        "《不只是能举起来》", [[林稳看完了你的一组。

林稳：“能举起来，是能力。”

她示意你把杠铃放好。

林稳：“知道什么时候不举，也是。”]]),
    Event("body_echo_zhou_strength_down", "zhou_kai_dan", "strength", { "手无缚鸡", "勉强能扛" },
        "《买课诊断》", [[周开单捏了捏你的手臂。

周开单：“力量掉了。”

你：“我最近没怎么练。”

周开单：“这不是没练的问题。”

他打开了付款码。

周开单：“这是缺少专业周期规划。”]], "down"),

    Event("body_echo_hao_battery", "hao_tiantian", "endurance", { "三分钟电量" },
        "《体验装电池》", [[你刚开始喘气，浩天天还在热身。

浩天天：“天啊仙女。”

浩天天：“你这个电池是体验装吗？”

你：“我只是需要休息。”

浩天天：“你已经休息三次了。”]]),
    Event("body_echo_lu_endurance_up", "lu_si", "endurance", { "越练越来劲", "永动机" },
        "《终于像来训练的》", [[露斯看着你继续下一组。

露斯：“可以。”

你：“什么可以？”

露斯：“你终于不像来健身房借厕所的了。”]], "up"),
    Event("body_echo_jing_endurance_down", "jing_tai", "endurance", { "弱不禁风" },
        "《灵魂提前下班》", [[你坐在器械上，一动不动。

静态走过来，确认你还有呼吸。

静态：“身体还在。”

静态：“灵魂提前下班了。”]], "down"),

    Event("body_echo_jing_fragile", "jing_tai", "recovery", { "一碰就碎" },
        "《弹窗体质》", [[静态翻了翻你最近的身体记录。

静态：“你现在的人设很完整。”

你：“什么人设？”

静态：“碰一下就弹系统提示。”]], "down"),
    Event("body_echo_biyi_recovered", "bi_yi", "recovery", { "睡醒又行了" },
        "《部署成功》", [[毕仪看见你昨天还在喊痛，今天又开始训练。

毕仪：“恢复完成了？”

你：“睡了一觉就好了。”

毕仪：“部署成功。”

她点了点头，像是通过了一次上线检查。]], "up"),
    Event("body_echo_lin_full_health", "lin_wen", "recovery", { "满血怪物" },
        "《恢复也会被花完》", [[林稳：“你恢复得很快。”

你：“算天赋吗？”

林稳：“算。”

她看着你继续加重量。

林稳：“但天赋也经不起天天提现。”]], "up"),
    Event("body_echo_zhou_recovery_down", "zhou_kai_dan", "recovery", { "回血缓慢", "一碰就碎" },
        "《恢复专项课》", [[周开单：“你这个不是累。”

你：“那是什么？”

周开单：“恢复系统紊乱。”

你：“怎么解决？”

周开单已经把续课合同翻到了最后一页。]], "down"),
}

return BodyEchoEventData
