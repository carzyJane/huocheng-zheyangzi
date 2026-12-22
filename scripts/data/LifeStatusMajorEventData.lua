-- Generated from doc/systems/major_life_status_events_v1.md.
-- Keep IDs stable because completed events are persisted in saves.
local LifeStatusMajorEventData = {}

local STATUS_LABELS = {
    single = "单身", dating = "恋爱中", married = "已婚", divorced = "离异",
    alone = "独居", with_partner = "与伴侣同住", with_parents = "与父母同住", shared = "合租",
    none = "无", children = "有孩子", elder = "照顾长辈", has_pet = "有宠物",
}

local function AddResult(result, label, value)
    if value and value ~= 0 then
        table.insert(result, label .. " " .. (value > 0 and "+" or "") .. value)
    end
end

local function C(text, spec)
    spec = spec or {}
    local effects, result = {}, {}
    for _, item in ipairs({
        { key = "health", target = "liveState.health", label = "健康" },
        { key = "energy", target = "liveState.energy", label = "精力" },
        { key = "stress", target = "liveState.stress", label = "压力" },
    }) do
        local value = spec[item.key]
        if value and value ~= 0 then
            table.insert(effects, { type = "STATE_DELTA", target = item.target, delta = value })
            AddResult(result, item.label, value)
        end
    end
    if spec.money and spec.money > 0 then
        table.insert(effects, { type = "ADD_MONEY", value = spec.money })
    end
    AddResult(result, "活钱", spec.money)
    if spec.tag then
        table.insert(effects, { type = "ADD_LIFE_MAJOR_TAG", value = spec.tag })
        table.insert(result, "生活记录已更新")
    end
    if spec.changeDimension and spec.changeValue then
        table.insert(effects, {
            type = "CHANGE_LIFE_STATUS",
            dimension = spec.changeDimension,
            value = spec.changeValue,
            shouldExitAfterBreakup = spec.shouldExitAfterBreakup == true,
            exitReason = spec.exitReason,
            departureLabel = spec.departureLabel,
            breakupReason = spec.breakupReason,
        })
        table.insert(result, "生活状态变更：" .. (STATUS_LABELS[spec.changeValue] or spec.changeValue))
    end
    if spec.followup then
        table.insert(effects, { type = "QUEUE_LIFE_FOLLOWUP", value = spec.followup })
        table.insert(result, "一项后续生活事件已进入等待")
    end
    if spec.childPlan then
        table.insert(effects, {
            type = "START_CHILD_PLAN",
            route = spec.childPlan.route,
            months = spec.childPlan.months,
        })
        table.insert(result, "家庭计划已开始：一年后将增加孩子照护责任")
    end
    if spec.note then table.insert(result, spec.note) end
    if #result == 0 then table.insert(result, "这项选择被生活档案记住了。") end
    return {
        text = text,
        effects = effects,
        resultText = result,
        cost = spec.money and spec.money < 0 and -spec.money or nil,
    }
end

local function E(id, dimension, requiredStatus, minStatusMonths, title, body, choices, options)
    options = options or {}
    for index, choice in ipairs(choices) do
        choice.id = id:lower():gsub("%-", "_") .. "_" .. index
    end
    return {
        id = id, dimension = dimension, requiredStatus = requiredStatus,
        minStatusMonths = minStatusMonths,
        title = "《" .. title .. "》", body = body, choices = choices,
        kind = "LIFE_STATUS_MAJOR", category = "life", source = "life",
        eventCategory = "LIFE_EVENT", eventBadge = "⌂ 生活事件",
        isLifeStatusMajorEvent = true, occupiesMajorSlot = true,
        handlingPriority = "major", priority = 42,
        canDefer = true, cancelWhenIneligible = true,
        requiredCareStatus = options.requiredCareStatus,
        requiredNoChildPlan = options.requiredNoChildPlan == true,
        familyPlanningEvent = options.familyPlanningEvent == true,
        adultOnly = options.adultOnly == true,
    }
end

local Events = {
    E("SIN-M01", "relationship", "single", 6, "一场节日安排发现你没有伴侣行程",
        "节日前夕，一群熟人正在分配聚会采购、接送、收尾和临时跑腿。\n\n有伴侣的人陆续表示已经有共同安排。\n\n你诚实地说自己没有。\n\n讨论结束后，剩余任务旁边只写着你的名字。\n\n有人解释：“主要是你时间比较自由。”\n\n一场节日安排成功把单身识别成了公共资源。", {
        C("接下全部临时安排", { energy = -12, stress = 10, money = 30, tag = "single_assigned_extra_arrangements" }),
        C("要求所有人轮流", { stress = 10, tag = "refused_single_person_tax" }),
        C("临时宣布自己已经有安排", { energy = 4, stress = 5, tag = "invented_holiday_commitment" }),
        C("把健身计划写进正式日程", { health = 4, stress = 7, tag = "training_declared_family_business" }),
    }),
    E("SIN-M02", "relationship", "single", 12, "亲戚建立了一个没有你的相亲群",
        "家庭聚会结束后，你发现亲戚们建立了一个群。\n\n群名叫“关心一下”。\n\n群里没有你。\n\n他们正在交换你的照片、学历、工作和一个经过集体修订的身高。\n\n有人说：“本人要求不要太高，差不多就行。”\n\n本人并未参与要求制定。", {
        C("加入群聊并自行修改资料", { energy = -5, stress = 8, tag = "took_over_family_matchmaking_profile" }),
        C("接受一次见面，换取半年安静", { stress = 6, money = -20, tag = "one_date_for_six_month_ceasefire" }),
        C("明确拒绝亲戚继续传播信息", { stress = 12, tag = "family_matchmaking_boundary" }),
        C("撤下照片，只保留自己同意公开的信息", { stress = -6, tag = "limited_matchmaking_profile" }),
    }),
    E("SIN-M03", "relationship", "single", 18, "婚礼座位表把你安排进机动区",
        "朋友结婚。\n\n婚礼策划反复调整座位表，最后把所有单身宾客放在同一桌。\n\n这一桌靠近音响、儿童区和备用出口。\n\n主持人说稍后会有“年轻人的互动环节”。\n\n你开始理解备用出口存在的意义。", {
        C("配合所有互动", { energy = -8, stress = 8, tag = "wedding_interaction_survivor" }),
        C("提前离席去训练", { health = 5, stress = -4, money = -20, tag = "escaped_wedding_to_train" }),
        C("要求和熟人坐在一起", { stress = 6, tag = "rejected_single_table" }),
        C("主动担任摄影，获得全场移动权", { energy = -5, stress = -3, tag = "wedding_mobility_by_camera" }),
    }),
    E("SIN-M04", "relationship", "single", 24, "医院要求填写一个“肯定会来的人”",
        "一次检查前，工作人员让你填写紧急联系人。\n\n你写下一个名字。\n\n对方看了一眼关系栏，又问：“这个人肯定会来吗？”\n\n表格没有提供“理论上能联系到”这个选项。", {
        C("填写家人", { stress = 5, tag = "family_emergency_contact" }),
        C("填写最可靠的朋友", { stress = -4, tag = "friend_emergency_contact" }),
        C("填写同事或熟人", { stress = 7, tag = "practical_emergency_contact" }),
        C("坚持留空", { energy = -3, stress = 10, tag = "no_emergency_contact" }),
    }),
    E("SIN-M05", "relationship", "single", 36, "一个非常适合你的机会要求携伴参加",
        "你获得一次重要活动邀请。\n\n邀请函注明“建议携伴”，主办方解释这是为了让现场氛围更完整。\n\n你的能力已经通过审核。\n\n你的单人形态还需要补充材料。", {
        C("独自参加", { energy = 4, stress = 8, tag = "attended_formal_event_alone" }),
        C("请朋友临时扮演伴侣", { stress = -3, money = -20, tag = "borrowed_event_partner" }),
        C("直接询问携伴与活动内容的关系", { stress = 10, tag = "questioned_plus_one_requirement" }),
        C("放弃参加", { energy = 5, stress = -4, tag = "declined_plus_one_event", note = "失去一次机会" }),
    }),
    E("DAT-M01", "relationship", "dating", 6, "恋爱纪念日由平台自动生成",
        "购物软件提醒你：“今天可能是重要纪念日。”\n\n它根据第一次共同下单的日期，推测你们已经相爱 365 天。\n\n你们自己记得的日期并不是今天。\n\n但平台已经准备好了鲜花券、餐厅券和一张写着“爱要及时”的倒计时页面。", {
        C("按平台日期庆祝一次", { energy = 4, stress = -5, money = -40, tag = "algorithmic_anniversary" }),
        C("坚持只过真正的纪念日", { stress = 4, tag = "rejected_platform_anniversary" }),
        C("两个日期都过", { stress = -8, money = -70, tag = "double_anniversary_obligation" }),
        C("把优惠券用于购买训练装备", { health = 4, stress = 6, money = -30, tag = "anniversary_budget_reallocated" }),
    }),
    E("DAT-M02", "relationship", "dating", 9, "情侣课程要求两个人拥有同一副身体",
        "健身房推出情侣训练套餐。\n\n课程要求两人同步深蹲、同步跑步、同步完成动作。\n\n教练认为同步代表默契。\n\n你们的身高、力量、活动度和膝盖显然没有加入这段关系。", {
        C("购买课程并努力同步", { health = -3, stress = 5, money = -50, tag = "forced_couple_synchronization" }),
        C("各练各的，结束后一起吃饭", { health = 5, stress = -5, tag = "parallel_training_relationship" }),
        C("让教练先示范如何同步两种身体", { stress = -4, tag = "questioned_couple_fitness_logic" }),
        C("彻底取消情侣套餐", { stress = 4, money = 0, tag = "rejected_couple_package" }),
    }),
    E("DAT-M03", "relationship", "dating", 18, "你的对象获得了一个在另一座城市的好机会",
        "对象获得一份不错的工作、学习或长期发展机会。\n\n地点在另一座城市。\n\n提供机会的一方称安排长期稳定，具体地点、周期和后续计划仍在调整。\n\n唯一确定的是距离。", {
        C("开始异地关系", { energy = -4, stress = 8, tag = "long_distance_relationship" }),
        C("要求对象放弃机会", { stress = 15, tag = "asked_partner_to_stay" }),
        C("和平结束关系", { energy = -10, stress = 18,
            tag = "relationship_ended_by_distance",
            changeDimension = "relationship", changeValue = "single",
            shouldExitAfterBreakup = true, exitReason = "MOVED_AWAY",
            departureLabel = "已搬去外地", breakupReason = "对方前往另一座城市长期发展" }),
    }),
    E("DAT-M04", "relationship", "dating", 24, "双方家庭准备召开一次非正式正式会议",
        "双方家庭提出一起吃顿便饭。\n\n饭店包间已经预订，座位按照发言顺序排好。\n\n有人准备询问收入，有人准备询问房子，还有人负责说“我们就是随便聊聊”。\n\n这是一次没有会议纪要的尽职调查。", {
        C("参加家庭会面", { energy = -8, stress = 10, money = -50, tag = "relationship_family_due_diligence" }),
        C("要求双方只聊生活，不谈资产", { stress = 12, tag = "set_family_meeting_boundary" }),
        C("暂时推迟见面", { energy = 4, stress = 8, tag = "postponed_family_meeting" }),
        C("两个人先统一答案版本", { energy = -5, stress = -3, tag = "relationship_answer_alignment" }),
    }),
    E("DAT-M05", "relationship", "dating", 36, "恋爱开始申请下一阶段",
        "你们谈到未来。\n\n对方说不是催你，只是想知道大概什么时候可以得到一个明确答复。\n\n这句话随后被双方朋友、家庭和某位并不熟悉的人同步获知。\n\n一段私人关系突然拥有了项目排期。", {
        C("决定结婚", { energy = 5, stress = 8, money = -80, tag = "relationship_entered_marriage", changeDimension = "relationship", changeValue = "married" }),
        C("保持恋爱状态", { stress = 10, tag = "chose_long_term_dating" }),
        C("提出先共同生活一段时间", { stress = 6, tag = "trial_shared_life_before_marriage" }),
        C("发现目标不同，结束关系", { energy = -8, stress = 18, tag = "relationship_ended_over_future_plan", changeDimension = "relationship", changeValue = "single" }),
    }, { adultOnly = true }),
    E("MAR-M01", "relationship", "married", 6, "家庭预算里出现了“你那个爱好”",
        "你们整理家庭开支。\n\n房租、水电、吃饭都拥有正式名称。\n\n轮到训练、比赛、摄影或其他个人兴趣时，表格里只写了四个字：你那个爱好。\n\n家庭财务系统认为人格可以归入杂项。", {
        C("接受压缩个人预算", { stress = 8, money = 30, tag = "personal_interest_budget_cut" }),
        C("为双方建立同额个人账户", { stress = 6, tag = "equal_personal_budget_system" }),
        C("停止共同记账", { energy = 4, stress = 10, tag = "separate_daily_finances" }),
        C("把健身房年卡写入医疗保健", { health = 4, stress = -3, money = -40, tag = "gym_classified_as_healthcare" }),
    }),
    E("MAR-M02", "relationship", "married", 12, "结婚纪念日与一个无法移动的安排撞期",
        "结婚纪念日当天，你或伴侣临时出现一项无法推迟的安排。\n\n它可能来自工作、学习、家庭手续或一个等了很久的机会。\n\n日历没有判断重要性的功能，只负责让两件重要的事占用同一个格子。", {
        C("取消纪念日安排", { energy = -5, stress = 10, tag = "anniversary_cancelled_by_schedule" }),
        C("改成深夜庆祝", { energy = -10, stress = -2, money = -30, tag = "midnight_anniversary" }),
        C("拒绝临时安排", { energy = 4, stress = 12, tag = "protected_marriage_date" }),
        C("把纪念日改为每年浮动日期", { stress = -5, tag = "floating_anniversary_system" }),
    }),
    E("MAR-CHILD-01", "relationship", "married", 12, "伴侣想和你认真讨论要不要孩子",
        "伴侣把你叫到一边，说想认真谈谈你们的家庭以后要不要增加一个人。\n\n"
            .. "生育、辅助生殖和领养都被摆上桌面。每条路都需要时间、金钱和长期照护。\n\n"
            .. "伴侣没有替你作决定，只是在等一个明确答复。", {
        C("同意，开始一项生育计划", {
            energy = -5, stress = 8, money = -40,
            tag = "agreed_to_childbirth_plan",
            childPlan = { route = "birth", months = 12 },
        }),
        C("同意领养，让孩子加入家庭", {
            energy = -8, stress = 6, money = -80,
            tag = "child_joined_by_adoption",
            changeDimension = "care", changeValue = "children",
        }),
        C("拒绝：现在没有长期照护余量", {
            energy = 3, stress = 8, tag = "declined_children_for_current_capacity",
        }),
        C("明确拒绝：不打算成为父母", {
            energy = 4, stress = 12, tag = "chose_childfree_marriage",
        }),
    }, {
        requiredCareStatus = "none",
        requiredNoChildPlan = true,
        familyPlanningEvent = true,
    }),
    E("MAR-M03", "relationship", "married", 18, "双方家庭对你们的空余房间产生了计划",
        "家人发现你们家有一间暂时没有明确用途的房间。\n\n一方建议改成客房，另一方建议储物，还有人已经安排亲戚短住。\n\n你原本打算把那里变成训练区。\n\n房间尚未装修，产权已经进入多方讨论。", {
        C("改成家庭客房", { stress = 6, money = -40, tag = "spare_room_became_family_room" }),
        C("坚持保留个人训练空间", { health = 5, stress = 10, tag = "defended_home_training_space" }),
        C("一半储物，一半训练", { stress = 4, money = -20, tag = "compromise_spare_room" }),
        C("暂不处理，继续堆纸箱", { stress = 3, tag = "spare_room_in_permanent_transition" }),
    }),
    E("MAR-M04", "relationship", "married", 24, "一个家庭决定需要两个人同时有空",
        "你们需要办理一项重要手续。\n\n机构要求双方同时到场，工作时间为周一至周五 9:00 至 16:30，午间休息两小时。\n\n预约页面只剩下明天上午。\n\n婚姻被法律承认，但不被排班系统识别。", {
        C("两个人都请假办理", { stress = 5, money = -30, tag = "joint_leave_for_household_admin" }),
        C("推迟手续", { stress = 6, tag = "household_admin_delayed" }),
        C("轮流致电争取其他方式", { energy = -8, stress = 8, tag = "negotiated_with_public_process" }),
        C("委托第三方代办", { stress = -5, money = -60, tag = "outsourced_household_procedure" }),
    }),
    E("MAR-M05", "relationship", "married", 36, "婚姻进入“大家都觉得你们应该下一步”的阶段",
        "亲友开始询问你们下一步有什么计划。\n\n没人明确说下一步是什么，但每个人都确信当前阶段停留得有点久。\n\n你们的人生像一个停在加载页的应用，旁观者不断点击刷新。", {
        C("按自己的节奏继续生活", { energy = 4, stress = 8, tag = "marriage_without_external_timeline" }),
        C("制定一个可以对外公布的模糊计划", { energy = -3, stress = -4, tag = "public_five_year_family_plan" }),
        C("彻底拒绝回答相关问题", { stress = 10, tag = "closed_marriage_question_window" }),
        C("因为长期目标不同而重新评估关系", { energy = -8, stress = 18, tag = "marriage_future_conflict", followup = "MAR-M05_followup" }),
    }),
    E("DIV-M01", "relationship", "divorced", 6, "婚庆公司还记得你们",
        "婚庆公司发来周年祝福。\n\n系统提醒你上传近照，参与“幸福延续计划”。\n\n你回复关系已经结束。\n\n客服表示可以帮你取消祝福，但需要双方共同确认。", {
        C("联系前伴侣共同取消", { energy = -4, stress = 8, tag = "jointly_cancelled_wedding_service" }),
        C("继续联系客服申诉", { energy = -8, stress = 10, tag = "argued_with_wedding_database" }),
        C("直接屏蔽所有消息", { stress = -5, tag = "blocked_marriage_marketing" }),
        C("领取优惠券后转送别人", { stress = -3, money = 10, tag = "recycled_anniversary_coupon" }),
    }),
    E("DIV-M02", "relationship", "divorced", 12, "旧的共同账户突然产生了三块钱收益",
        "一个早已不用的共同账户发来通知。\n\n账户里还有一点余额，最近产生了三块钱收益。\n\n银行要求双方同时到场关闭账户。\n\n三块钱成功召回了两段已经结束的人生。", {
        C("联系前伴侣一起处理", { stress = 8, money = 3, tag = "closed_old_joint_account" }),
        C("放弃账户余额", { stress = -4, tag = "abandoned_joint_account_balance" }),
        C("尝试单方面办理", { energy = -8, stress = 10, tag = "fought_joint_account_process" }),
        C("继续放着，让三块钱自行成长", { stress = 2, tag = "joint_account_became_time_capsule" }),
    }),
    E("DIV-M03", "relationship", "divorced", 18, "系统仍然把前伴侣列为你的默认联系人",
        "你在医院、银行或某个政务系统更新资料。\n\n页面自动带出前伴侣的姓名和电话。\n\n你点击删除。\n\n系统弹窗提醒：“删除重要联系人可能影响服务体验。”", {
        C("删除并填写新联系人", { stress = 5, tag = "updated_post_divorce_contact" }),
        C("暂时保留", { stress = 8, tag = "ex_remained_default_contact" }),
        C("所有联系人全部留空", { stress = 10, tag = "post_divorce_no_contact" }),
        C("要求系统彻底清除旧信息", { energy = -6, stress = 7, tag = "requested_data_separation" }),
    }),
    E("DIV-M04", "relationship", "divorced", 24, "一件共同购买的东西终于坏了",
        "你们曾经一起买过的一件昂贵物品坏了。\n\n保修单写着前伴侣的名字，购买记录在共同账号里，维修人员要求原付款人确认。\n\n物品的使用寿命比婚姻更长，售后流程对此毫无准备。", {
        C("联系前伴侣处理保修", { stress = 8, money = -20, tag = "contacted_ex_for_warranty" }),
        C("自费维修", { stress = -3, money = -60, tag = "paid_to_avoid_old_contact" }),
        C("直接丢掉重买", { stress = -6, money = -100, tag = "replaced_shared_object" }),
        C("继续凑合使用", { energy = -5, stress = 5, tag = "kept_broken_shared_object" }),
    }),
    E("DIV-M05", "relationship", "divorced", 36, "前伴侣突然需要你签一份文件",
        "前伴侣联系你。\n\n一项旧手续没有彻底结束，现在需要你的签字。\n\n对方说只占十分钟。\n\n你知道任何以“只占十分钟”开头的事情，都可能携带一整个下午。", {
        C("尽快配合完成", { energy = -5, stress = 6, tag = "completed_old_divorce_admin" }),
        C("要求通过邮寄或线上处理", { stress = 8, tag = "remote_post_divorce_boundary" }),
        C("暂不回应", { energy = 3, stress = 10, tag = "ignored_old_admin_request" }),
        C("借机把所有遗留事项一次清完", { energy = -12, stress = 12, tag = "final_divorce_cleanup" }),
    }),
    E("ALN-M01", "residence", "alone", 6, "智能水表认为你家正在经营游泳馆",
        "你收到一条异常用水提醒。\n\n物业怀疑你家存在持续漏水，或者正在从事“高耗水经营活动”。\n\n你打开门，发现卫生间水管已经安静地漏了两天。\n\n独居的好处是没人制造麻烦。\n\n坏处是麻烦也没人发现。", {
        C("立刻请人维修", { stress = -4, money = -60, tag = "solo_home_emergency_repaired" }),
        C("自己研究维修教程", { energy = -8, stress = 8, money = -20, tag = "self_repaired_home_pipe" }),
        C("先关总阀，凑合生活", { energy = -5, stress = 6, tag = "living_with_main_valve_closed" }),
        C("要求物业或维修责任方承担", { stress = 12, tag = "fought_home_maintenance_responsibility" }),
    }),
    E("ALN-M02", "residence", "alone", 12, "你生病了，外卖放在门外也需要本人领取",
        "你发烧，几乎起不来。\n\n外卖员把药和饭送到门口。\n\n门禁要求本人下楼刷脸，电梯正在维护，物业说不能替住户接收私人物品。\n\n整栋楼拥有完整的服务流程。\n\n只有你暂时没有行动能力。", {
        C("强撑着下楼", { health = -8, energy = -10, stress = 5, tag = "sick_but_self_served" }),
        C("联系朋友或邻居帮忙", { health = 5, stress = 5, tag = "asked_for_sick_day_help" }),
        C("加钱请跑腿解决", { stress = -4, money = -30, tag = "paid_for_basic_support" }),
        C("取消订单继续睡", { health = -4, energy = 4, stress = 3, tag = "skipped_food_and_medicine" }),
    }),
    E("ALN-M03", "residence", "alone", 18, "一次入户检查准备参观你的生活",
        "住处需要进行一次检修、抄表或安全检查。\n\n对方表示时间原则上会提前沟通。\n\n实际沟通方式是到楼下后发一句：“在家吗？”\n\n你的卧室、晾衣架和没洗的杯子即将成为一份检查记录的背景资料。", {
        C("配合所有入户安排", { energy = -8, stress = 10, tag = "home_became_inspection_site" }),
        C("规定固定入户时段", { stress = 8, tag = "set_home_inspection_hours" }),
        C("花钱预约单独时段", { stress = -5, money = -30, tag = "paid_for_private_inspection_time" }),
        C("要求只检查公共设施", { energy = -5, stress = 10, tag = "limited_home_inspection_scope" }),
    }),
    E("ALN-M04", "residence", "alone", 24, "楼里要求每户派一名家庭代表",
        "社区准备召开居民协调会。\n\n通知要求每户派一名家庭代表参加。\n\n你家只有你。\n\n于是你同时成为户主、家属、青年代表、意见征集对象和现场唯一能操作投影的人。", {
        C("参加全部会议", { energy = -8, stress = 7, tag = "one_person_household_representative" }),
        C("只提交书面意见", { energy = -3, stress = 4, tag = "remote_household_participation" }),
        C("拒绝参加", { stress = 6, tag = "declined_community_representation" }),
        C("参加后要求给独居户单独计票", { stress = 10, tag = "advocated_for_single_household" }),
    }),
    E("ALN-M05", "residence", "alone", 36, "一个更便宜的住处没有电梯",
        "你获得一个搬去成本更低住处的机会。\n\n采光不错，位置尚可，周围也相对安静。\n\n唯一问题是它在六楼，没有电梯。\n\n介绍人说：“年轻人每天爬一爬挺健康的。”\n\n他站在一楼说这句话。", {
        C("搬过去节省开支", { health = 2, energy = -6, money = 50, tag = "sixth_floor_solo_living" }),
        C("继续住在原处", { stress = -3, money = -30, tag = "paid_for_accessibility" }),
        C("拿身体异常与对方议价", { stress = 7, money = 20, tag = "negotiated_housing_cost_with_reality" }),
        C("寻找第三个选项", { energy = -8, stress = 6, tag = "extended_solo_housing_search" }),
    }),
    E("PAR-M01", "residence", "with_parents", 6, "你回家晚了，家庭系统自动升级为失联",
        "你训练、学习、工作或外出结束得晚了一些。\n\n手机里有十几个未接来电。\n\n你进门后发现家人已经讨论过报警、联系朋友和查看附近医院。\n\n你只是比平时晚了四十分钟。\n\n在这个家里，成年人拥有自己的行程，但没有脱离定位服务。", {
        C("以后随时报备行程", { energy = -4, stress = 6, tag = "family_location_reporting" }),
        C("明确要求保留个人空间", { stress = 12, tag = "negotiated_adult_home_boundary" }),
        C("共享实时位置", { energy = -3, stress = -3, tag = "shared_location_with_parents" }),
        C("继续按原方式生活", { energy = 3, stress = 8, tag = "ignored_family_tracking_expectation" }),
    }),
    E("PAR-M02", "residence", "with_parents", 12, "你的房间被认定为家庭公共储藏空间",
        "家里开始整理换季物品。\n\n你的房间里陆续出现纸箱、被子、亲戚寄存的电器和一把没人承认买过的椅子。\n\n家人说只是暂时放一下。\n\n每件物品都说了同一句话。", {
        C("接受房间继续被占用", { energy = -4, stress = 8, tag = "bedroom_became_family_storage" }),
        C("清出一块固定个人区域", { energy = -5, stress = 6, tag = "defended_personal_home_space" }),
        C("花钱购买家庭储物柜", { stress = -4, money = -50, tag = "bought_household_storage_peace" }),
        C("把所有东西移到客厅集中处理", { stress = 12, tag = "returned_storage_to_household" }),
    }),
    E("PAR-M03", "residence", "with_parents", 18, "父母认为你吃得不够，也认为你吃得太多",
        "家人担心你训练辛苦，给你准备了更多饭菜。\n\n当你全部吃完，他们又开始担心你最近是不是胖了。\n\n当你减少主食，他们又怀疑你在节食伤身体。\n\n家庭营养委员会同时反对你的每一种选择。", {
        C("完全按家里的饭量吃", { health = 2, stress = 6, tag = "family_controlled_portions" }),
        C("自己准备部分餐食", { energy = -5, stress = -3, money = -30, tag = "self_managed_meals_at_parents_home" }),
        C("认真解释训练和饮食计划", { energy = -6, stress = 5, tag = "delivered_family_nutrition_seminar" }),
        C("每次被问都给出不同答案", { stress = -5, tag = "nutritional_disinformation_at_home" }),
    }),
    E("PAR-M04", "residence", "with_parents", 24, "一位亲戚需要“暂住几天”",
        "家人通知你，一位亲戚要来暂住几天。\n\n几天的具体长度没有确定。\n\n由于客房另有用途，对方可能需要住进你的房间。\n\n家庭会议认为你白天反正不在家。\n\n床在夜里是否需要使用，没有进入讨论。", {
        C("让出房间", { energy = -10, stress = 10, tag = "gave_room_to_relative" }),
        C("坚持亲戚使用公共区域", { stress = 12, tag = "refused_to_surrender_room" }),
        C("自己短期住酒店", { stress = -3, money = -80, tag = "temporarily_displaced_from_family_home" }),
        C("推动家庭重新整理客房", { energy = -8, stress = 7, tag = "reclaimed_guest_room_function" }),
    }),
    E("PAR-M05", "residence", "with_parents", 36, "家里决定换房，并默认你会一起搬",
        "父母准备换房。\n\n新房可能更远，也可能更大。\n\n他们已经按全家人口计算房间数量，并默认你会继续同住。\n\n你第一次发现，自己的未来已经被画进户型图。", {
        C("继续与父母搬家同住", { stress = 5, money = 30, tag = "moved_with_parents" }),
        C("借机开始独居", { energy = 5, stress = 8, money = -80, tag = "left_parents_home_during_move", changeDimension = "residence", changeValue = "alone" }),
        C("提出共同出资换更合适的房子", { stress = 6, money = -100, tag = "cofinanced_family_home" }),
        C("暂时不做决定", { stress = 10, tag = "housing_future_left_unresolved" }),
    }),
    E("COH-M01", "residence", "with_partner", 6, "家务分工采用“谁看见谁负责”",
        "你们第一次认真讨论家务分工。\n\n讨论结果是：谁看见了，谁顺手做一下。\n\n一周后，垃圾袋、晾衣架和水槽同时学会了隐身。\n\n两个人都没有看见。\n\n这套制度运行得非常公平，也完全没有运行。", {
        C("接下大部分家务", { energy = -10, stress = 8, tag = "absorbed_shared_home_chores" }),
        C("建立明确轮值表", { energy = -4, stress = 6, tag = "cohabitation_chore_roster" }),
        C("花钱购买定期清洁服务", { stress = -5, money = -40, tag = "outsourced_shared_home_chores" }),
        C("继续等待对方先看见", { health = -2, stress = 10, tag = "mutual_chore_blindness" }),
    }),
    E("COH-M02", "residence", "with_partner", 12, "两个人的作息在同一间屋里申请并行",
        "一个人准备睡觉时，另一个人刚开始拥有精神。\n\n一个人需要安静时，另一个人正在洗澡、找东西、看视频或者突然决定整理抽屉。\n\n你们的关系没有问题。\n\n墙、灯光和门把手正在承受全部问题。", {
        C("调整自己的作息配合对方", { energy = -8, stress = 5, tag = "adjusted_sleep_for_partner" }),
        C("划定固定安静时段", { energy = -3, stress = 6, tag = "shared_home_quiet_hours" }),
        C("购买耳塞、遮光和小夜灯", { stress = -4, money = -30, tag = "cohabitation_sleep_equipment" }),
        C("两个人继续按原方式生活", { energy = -8, stress = 8, tag = "parallel_schedules_under_one_roof" }),
    }),
    E("COH-M03", "residence", "with_partner", 18, "亲友认为备用钥匙是一种关系进度",
        "亲友开始询问你们家有没有备用钥匙。\n\n有人认为自己应该留一把，以便紧急情况进入。\n\n另一边的人听说以后，也认为紧急情况应该保持对称。\n\n门锁还没有坏。\n\n钥匙分配已经进入关系平衡阶段。", {
        C("给双方各留一把钥匙", { stress = 8, money = -20, tag = "distributed_partner_home_keys" }),
        C("只指定一位紧急联系人保管", { stress = 5, tag = "single_emergency_key_holder" }),
        C("拒绝向任何人提供钥匙", { stress = 10, tag = "protected_cohabitation_access" }),
        C("更换可以临时授权的门锁", { stress = -4, money = -60, tag = "temporary_access_home_lock" }),
    }),
    E("COH-M04", "residence", "with_partner", 24, "共同购买的东西开始只听一个人的",
        "你们共同购买的一件家电、服务或设备需要升级设置。\n\n主账号属于其中一个人。\n\n付款来自另一个人的账户。\n\n售后要求主账号本人操作，家庭共用关系暂不属于可验证身份。\n\n一件共同财产成功选出了唯一主人。", {
        C("继续由主账号统一管理", { energy = -3, stress = 6, tag = "single_owner_shared_device" }),
        C("重新建立双方都能管理的账户", { energy = -6, stress = 5, tag = "rebuilt_shared_home_account" }),
        C("各自购买独立版本", { stress = -5, money = -60, tag = "duplicated_shared_home_service" }),
        C("停止使用这项服务", { energy = 3, stress = 4, tag = "abandoned_unshareable_service" }),
    }),
    E("COH-M05", "residence", "with_partner", 36, "下一份居住安排询问你们算一个人还是两个人",
        "现在的居住安排即将进入下一阶段。\n\n继续住、换更大的地方、减少成本，或者暂时分开住，都需要一个明确答案。\n\n表格询问主要居住人是谁。\n\n你们共同生活了很久，系统仍然只准备了一个姓名输入框。", {
        C("继续维持当前共同生活", { stress = -3, money = -40, tag = "continued_long_term_cohabitation" }),
        C("花钱换取更合适的共同空间", { energy = 4, stress = 5, money = -100, tag = "upgraded_shared_partner_home" }),
        C("关系继续，但暂时分开居住", { energy = 5, stress = 10, money = -60, tag = "relationship_continued_living_apart", changeDimension = "residence", changeValue = "alone" }),
        C("暂时不决定下一步", { stress = 8, tag = "cohabitation_future_deferred" }),
    }),
    E("SHR-M01", "residence", "shared", 6, "室友的伴侣完成了无手续入住",
        "室友的伴侣最近经常出现。\n\n一开始只是偶尔过夜，后来拥有了拖鞋、牙刷、快递地址和对冰箱第二层的稳定使用权。\n\n房租仍然由原来的几个人承担。\n\n新住户没有签合同，但已经签收了三个包裹。", {
        C("要求重新分摊房租水电", { stress = 10, money = 20, tag = "renegotiated_unofficial_roommate_costs" }),
        C("要求限制留宿频率", { stress = 12, tag = "set_guest_frequency_rule" }),
        C("暂时接受现状", { energy = -4, stress = 8, tag = "accepted_unregistered_roommate" }),
        C("开始寻找新合租房", { energy = -8, stress = 6, money = -30, tag = "planned_exit_from_crowded_share" }),
    }),
    E("SHR-M02", "residence", "shared", 12, "客厅被房东发现还有商业价值",
        "房东来检查房屋后，提出一个优化方案。\n\n客厅面积很大，可以加一道隔断，再出租给一个人。\n\n你们指出那是公共区域。\n\n房东说：“公共也可以提高利用率。”\n\n空间终于理解了平台经济。", {
        C("接受降租换隔断房", { stress = 8, money = 30, tag = "living_room_monetized" }),
        C("集体拒绝改造", { stress = 12, tag = "roommates_resisted_partition" }),
        C("要求重新签合同并明确公共面积", { energy = -8, stress = 8, tag = "formalized_shared_space_rights" }),
        C("提前搬走", { energy = -6, stress = 8, money = -70, tag = "left_after_living_room_plan" }),
    }),
    E("SHR-M03", "residence", "shared", 18, "冰箱开始执行区域主权",
        "冰箱里的食物多次消失。\n\n没人承认拿错。\n\n室友提议按层划分，每个人在自己的区域贴名字，并对无主食物设置七十二小时认领期。\n\n一台家电正式进入领土治理阶段。", {
        C("接受严格分区", { energy = -3, stress = -3, tag = "refrigerator_border_system" }),
        C("购买独立小冰箱", { stress = -6, money = -50, tag = "private_fridge_in_shared_home" }),
        C("继续共享，相信人性", { stress = 8, money = -20, tag = "continued_collective_fridge" }),
        C("建立公共食品基金", { stress = 4, money = -20, tag = "shared_food_budget" }),
    }),
    E("SHR-M04", "residence", "shared", 24, "房东只退给一位“租客代表”",
        "租约即将到期。\n\n房东表示押金只能退到一个账户，让你们自行选出租客代表。\n\n所有人突然回忆起彼此拖欠水电、损坏家具和忘记倒垃圾的历史。\n\n一笔押金让民主制度在客厅里临时成立。", {
        C("担任租客代表", { energy = -8, stress = 10, tag = "shared_deposit_treasurer" }),
        C("让最早入住的人负责", { stress = 6, tag = "delegated_deposit_handling" }),
        C("要求房东分别退款", { stress = 12, tag = "challenged_single_refund_rule" }),
        C("接受扣除部分费用快速结束", { stress = -5, money = -30, tag = "paid_to_end_shared_lease" }),
    }),
    E("SHR-M05", "residence", "shared", 36, "最安静的室友突然决定搬走",
        "最安静、最守规则的室友宣布下个月搬走。\n\n剩下的人开始讨论找谁补位。\n\n有人推荐朋友，有人想把房间做成工作室，房东则建议趁机整体涨租。\n\n真正稳定的不是关系，是合同到期日。", {
        C("寻找新室友", { energy = -8, stress = 6, tag = "recruited_new_roommate" }),
        C("共同承担空房租金", { stress = -3, money = -60, tag = "paid_for_less_crowded_share" }),
        C("自己租下整套房", { stress = -5, money = -100, tag = "converted_shared_home_to_solo_home", changeDimension = "residence", changeValue = "alone" }),
        C("跟着一起搬走", { energy = -8, stress = 8, money = -60, tag = "shared_household_dissolved" }),
    }),
    E("NCR-M01", "care", "none", 6, "因为你没有要照顾的人，所以大家决定你最方便",
        "一次家庭或朋友间的临时安排需要有人处理。\n\n大家迅速完成了排除法。\n\n有人要接孩子，有人要陪老人，有人说自己晚上必须回家做饭。\n\n最后所有人看向你。\n\n你没有照护责任，因此自动拥有了公共照护责任。", {
        C("接下这次安排", { energy = -10, stress = 8, tag = "default_available_helper" }),
        C("明确拒绝", { stress = 10, tag = "refused_assumed_availability" }),
        C("只承担一部分", { energy = -5, stress = 5, tag = "limited_unpaid_care_help" }),
        C("要求所有人按时间轮流", { stress = 12, tag = "organized_shared_care_rotation" }),
    }),
    E("NCR-M02", "care", "none", 12, "一张时间调查把你识别成最方便的人",
        "一个你长期参与的组织正在统计每个人的时间负担。\n\n问卷询问你是否需要照顾孩子、老人或其他家庭成员。\n\n你全部选择否。\n\n一周后，你被安排承担更多临时事务。\n\n负责人解释：“我们充分考虑了每个人的实际困难。”\n\n你的困难因为没有亲属证明，未被系统识别。", {
        C("接受额外的有偿事务", { energy = -12, stress = 10, money = 20, tag = "carefree_on_availability_sheet" }),
        C("要求事务分配与家庭状态脱钩", { stress = 12, tag = "challenged_family_based_assignment" }),
        C("在问卷备注中写明自己也需要休息", { stress = 6, tag = "declared_self_care_responsibility" }),
        C("下次调查拒绝填写私人信息", { stress = 8, tag = "withheld_family_status_from_organizer" }),
    }),
    E("NCR-M03", "care", "none", 18, "家里提前把未来的照护工作排给了你",
        "家庭聚会聊到多年后的养老安排。\n\n有人说你没有孩子，时间比较灵活。\n\n有人说你办事能力强，处理医院和手续肯定没问题。\n\n讨论结束时，你已经成为一项未来长期工程的默认负责人。\n\n项目尚未开始，负责人已经到岗。", {
        C("接受未来主要责任", { stress = 12, tag = "future_family_caregiver_assigned" }),
        C("要求现在就明确所有人的分工", { energy = -4, stress = 15, tag = "negotiated_future_care_plan" }),
        C("只承诺承担行政事务", { stress = 7, tag = "limited_future_care_role" }),
        C("拒绝提前承诺", { energy = 3, stress = 10, tag = "rejected_preassigned_caregiving" }),
    }),
    E("NCR-M04", "care", "none", 24, "一个遥远机会默认你没有牵挂",
        "你获得一个需要长期离开当前城市的机会。\n\n对方认为你没有照护责任，应该可以立刻出发。\n\n搬家、住房、社交关系和你的身体状态都被归类为“个人协调”。\n\n没有需要你照顾的人，不等于没有生活需要搬运。", {
        C("接受机会并迅速离开", { energy = 6, stress = 10, money = -60, tag = "relocated_without_care_dependents" }),
        C("要求延后出发", { stress = 8, tag = "negotiated_relocation_timeline" }),
        C("拒绝机会", { energy = 4, stress = 6, tag = "declined_mobility_expectation" }),
        C("接受短期试行，不立即搬家", { energy = -8, stress = 6, money = -40, tag = "trial_relocation_period" }),
    }),
    E("NCR-M05", "care", "none", 36, "你终于有一段完全可以自己支配的时间",
        "生活突然出现一段空白。\n\n没有人需要你接送、陪诊、照看或代办。\n\n所有人都建议你趁机做点有意义的事。\n\n他们给出的意义包括考证、加班、旅行、相亲、买房和学习一门以后可能有用的技能。\n\n空白时间刚出现，就被社会预售完了。", {
        C("用来系统训练和恢复", { health = 10, energy = 8, stress = -8, tag = "used_free_period_for_body" }),
        C("投入职业发展", { energy = -10, stress = 8, money = 30, tag = "converted_free_time_to_productivity" }),
        C("出去旅行", { energy = 8, stress = -10, money = -80, tag = "used_free_period_to_travel" }),
        C("什么都不规划", { energy = 10, stress = -6, tag = "protected_unproductive_time" }),
    }),
    E("CHD-M01", "care", "children", 6, "家长群选出了一位从未参选的负责人",
        "家长群需要一位负责人统计资料、收集照片、通知活动并整理表格。\n\n大家连续发送“辛苦了”“我不太会”“最近有点忙”。\n\n你因为回复了一句“收到”，被一致认为沟通能力很强。\n\n群公告随后写道：“感谢某某家长主动承担。”", {
        C("接下负责人工作", { energy = -12, stress = 10, tag = "parent_group_unpaid_admin" }),
        C("立即说明自己没有报名", { stress = 10, tag = "refused_parent_group_role" }),
        C("建立表格后把权限开放给所有人", { energy = -6, stress = 5, tag = "distributed_parent_group_admin" }),
        C("退出群聊，改看学校正式通知", { stress = -5, tag = "left_parent_chat_group" }),
    }),
    E("CHD-M02", "care", "children", 12, "孩子需要参加一项“自愿但最好都参加”的活动",
        "学校或机构组织周末活动。\n\n通知强调自愿参加。\n\n下一行写着活动照片将用于综合表现记录。\n\n地点很远，需要家长全程陪同，并自备午餐、交通工具和一件统一颜色的上衣。\n\n自愿活动拥有完整的强制配套。", {
        C("全程陪同参加", { energy = -10, stress = 6, money = -40, tag = "attended_optional_mandatory_child_event" }),
        C("只送到场，不全程陪同", { stress = 8, money = -20, tag = "partial_parent_event_attendance" }),
        C("拒绝参加", { stress = 10, tag = "declined_child_group_activity" }),
        C("询问不参加是否真的没有影响", { energy = -5, stress = 12, tag = "tested_voluntary_event_definition" }),
    }),
    E("CHD-M03", "care", "children", 18, "一项计划之外的费用在今晚到期",
        "孩子带回一张缴费通知。\n\n费用不算天价，但也绝不在本月计划里。\n\n通知说今晚十二点前付款可以享受早鸟价。\n\n这件事显然已经筹备了三个月，只在截止前六小时通知家长。", {
        C("立即付款", { stress = 5, money = -70, tag = "paid_unplanned_child_cost" }),
        C("暂缓付款，先问清用途", { stress = 10, tag = "questioned_child_expense" }),
        C("减少自己的本月开支", { energy = -5, stress = 6, money = -40, tag = "cut_personal_spending_for_child" }),
        C("放弃这项活动或服务", { stress = 8, tag = "declined_unplanned_child_expense" }),
    }),
    E("CHD-M04", "care", "children", 24, "孩子的重要日子与你的重要日子撞在一起",
        "孩子有一场演出、比赛、家长会或第一次公开展示。\n\n同一天，你也有一项无法轻易放弃的工作、训练、考试或个人机会。\n\n双方都提前准备了很久。\n\n日历没有家庭伦理功能，只负责把它们排在同一个格子里。", {
        C("选择孩子的重要日子", { energy = -5, stress = 6, tag = "chose_child_milestone", note = "失去一次个人机会" }),
        C("选择自己的重要日子", { energy = 4, stress = 12, tag = "chose_personal_milestone" }),
        C("两边赶场", { health = -5, energy = -12, stress = 10, money = -30, tag = "attempted_two_milestones_one_day" }),
        C("找人代为陪同孩子", { stress = 8, money = -40, tag = "delegated_child_milestone_support" }),
    }),
    E("CHD-M05", "care", "children", 36, "孩子开始评价你的生活方式",
        "孩子忽然问你，为什么总在工作、训练、减肥、看手机，或者说自己很累。\n\n你准备解释成年人的生活。\n\n孩子补充说，老师让大家画“我长大后的样子”。\n\n画里的你躺在沙发上，旁边写着：“今天真的不行。”", {
        C("认真和孩子谈自己的生活", { energy = -4, stress = -6, tag = "explained_adult_life_to_child" }),
        C("调整一部分工作或训练安排", { health = 5, stress = -5, money = -20, tag = "changed_schedule_after_child_feedback" }),
        C("告诉孩子成年人都这样", { stress = 6, tag = "normalized_adult_exhaustion" }),
        C("把这幅画保存下来", { energy = 3, stress = 4, tag = "kept_childs_exhausted_portrait" }),
    }),
    E("ELD-M01", "care", "elder", 6, "医院的所有窗口都认为你应该去另一个窗口",
        "你陪长辈去医院办理检查。\n\n挂号处让你去门诊，门诊让你去住院部，住院部说需要先回挂号处盖章。\n\n长辈已经走不动了。\n\n流程仍然精力充沛。", {
        C("推着长辈完成全部流程", { health = -4, energy = -12, stress = 10, tag = "completed_hospital_window_marathon" }),
        C("要求工作人员提供一次性说明", { stress = 12, tag = "demanded_clear_care_process" }),
        C("花钱使用陪诊或代办服务", { stress = -6, money = -60, tag = "paid_for_eldercare_navigation" }),
        C("改天再来", { energy = 3, stress = 8, tag = "postponed_elder_medical_process" }),
    }),
    E("ELD-M02", "care", "elder", 12, "长辈拒绝使用任何能证明自己需要帮助的东西",
        "医生建议使用手杖、护具、助听器或其他辅助设备。\n\n长辈拒绝。\n\n理由是用了以后别人会觉得自己老了。\n\n身体已经提交申请，尊严部门暂不批准。", {
        C("尊重长辈拒绝使用", { stress = 8, tag = "respected_elder_device_refusal" }),
        C("直接买回来放在家里", { stress = 6, money = -50, tag = "assistive_device_waiting_at_home" }),
        C("让医生再次解释风险", { energy = -5, stress = 5, tag = "recruited_doctor_for_device_talk" }),
        C("用自己的运动装备类比说明", { stress = -3, tag = "reframed_assistive_device_as_equipment" }),
    }),
    E("ELD-M03", "care", "elder", 18, "家庭群开始分配照护，但只分配给在线的人",
        "长辈近期需要更多陪伴。\n\n家庭群讨论分工。\n\n有人一直没有回复，有人发了一个抱拳表情，有人说可以负责精神支持。\n\n你因为在线，被分配了挂号、接送、买药和紧急联系。", {
        C("继续承担主要事务", { energy = -15, stress = 12, tag = "primary_eldercare_coordinator" }),
        C("制定明确轮班表", { energy = -6, stress = 10, tag = "formalized_family_care_roster" }),
        C("要求其他人承担固定费用", { stress = 12, money = 30, tag = "family_financed_eldercare" }),
        C("退出家庭群的即时指挥", { energy = 5, stress = 10, tag = "left_eldercare_group_command" }),
    }),
    E("ELD-M04", "care", "elder", 24, "护理机构展示的是样板间",
        "你开始考察护理机构。\n\n参观路线经过明亮的活动室、整洁的房间和一位正在拼图的老人。\n\n当你询问夜间照护和人员比例时，工作人员说这些数据不方便简单理解。\n\n样板间非常会生活。\n\n实际生活暂未开放参观。", {
        C("选择条件较好的护理机构", { stress = -5, money = -100, tag = "paid_for_eldercare_facility" }),
        C("继续居家照护", { energy = -12, stress = 8, tag = "continued_home_eldercare" }),
        C("选择白天托养服务", { energy = 5, stress = -3, money = -60, tag = "daytime_eldercare_service" }),
        C("继续考察更多机构", { energy = -8, stress = 8, tag = "extended_care_facility_search" }),
    }),
    E("ELD-M05", "care", "elder", 36, "长辈把你从照顾者重新任命为小孩",
        "你安排复诊、饮食和日常活动。\n\n长辈一边接受你的照顾，一边说你不懂生活，让你早点睡、少花钱、不要练得太累。\n\n家庭角色没有完成交接。\n\n它们只是叠在了一起。", {
        C("继续听完所有叮嘱", { energy = -5, stress = 5, tag = "caregiver_still_treated_as_child" }),
        C("明确区分照护和控制", { stress = 12, tag = "set_eldercare_boundary" }),
        C("把部分决定交还给长辈", { energy = 3, stress = -3, tag = "returned_elder_autonomy" }),
        C("请第三方参与家庭沟通", { stress = -5, money = -40, tag = "mediated_eldercare_relationship" }),
    }),
    E("NOP-M01", "pet", "none", 6, "纸箱里有一个不属于你的生命",
        "你回家时发现楼下有一个纸箱。\n\n纸箱上写着“有人要吗”。\n\n里面的动物抬头看了你一眼，像是在确认你是否拥有稳定收入、固定住所和至少十年的长期规划。\n\n你目前只确定今晚有空。", {
        C("带回家正式收养", { energy = 4, stress = 5, money = -60, tag = "adopted_animal_from_box", changeDimension = "pet", changeValue = "has_pet" }),
        C("联系救助机构", { energy = -8, stress = 4, tag = "contacted_animal_rescue" }),
        C("临时代养并寻找主人", { energy = -6, stress = 6, money = -30, tag = "temporary_animal_foster", followup = "临时已经住了三个月" }),
        C("确认有人接手后离开", { stress = 3, tag = "ensured_animal_was_taken" }),
    }),
    E("NOP-M02", "pet", "none", 12, "朋友出差七天，宠物带了一个月的行李",
        "朋友请你帮忙照看宠物七天。\n\n宠物抵达时带着粮食、玩具、药、摄像头、自动喂食器和一张两页纸的作息说明。\n\n朋友补充说，行程可能会根据工作稍微延长。\n\n宠物已经入住。\n\n归还日期仍在审批中。", {
        C("接受临时代养", { energy = -6, stress = 5, money = -20, tag = "temporary_pet_sitter" }),
        C("要求明确返还日期", { stress = 8, tag = "set_pet_sitting_deadline" }),
        C("拒绝代养", { stress = 6, tag = "declined_pet_sitting" }),
        C("代养后决定正式养宠物", { energy = 5, stress = 4, money = -60, tag = "adopted_after_pet_sitting", changeDimension = "pet", changeValue = "has_pet" }),
    }),
    E("NOP-M03", "pet", "none", 18, "养宠物之前，费用已经先入住了",
        "你认真了解了一次养宠物需要做的准备。\n\n领养本身可能免费。\n\n体检、绝育、用品、运输、登记和第一批消耗品已经排好队。\n\n你甚至还没有宠物，养宠成本已经提前学会了叫。", {
        C("暂时保持无宠物", { stress = -2, tag = "remained_pet_free_after_cost_review" }),
        C("支付前期费用并开始准备", { stress = 4, money = -70, tag = "paid_future_pet_preparation_cost" }),
        C("只购买真正必要的用品", { stress = 8, tag = "reduced_preemptive_pet_spending" }),
        C("因为费用放弃养宠计划", { stress = 5, tag = "pet_plan_blocked_by_living_cost" }),
    }),
    E("NOP-M04", "pet", "none", 24, "一个固定群体决定共同养一只动物",
        "一个你长期参与的固定群体提出共同养一只动物，改善大家的氛围。\n\n投票时所有人都支持。\n\n分配喂食、清洁和临时照护时，讨论突然失去参与度。\n\n最后有人说：“你看起来比较有责任心。”\n\n一只尚未出现的动物已经认领了你。", {
        C("承担主要照护", { energy = -8, stress = 6, tag = "group_pet_primary_carer" }),
        C("要求建立轮值表", { stress = 8, tag = "group_pet_roster" }),
        C("反对集体养宠物", { stress = 10, tag = "opposed_group_pet_plan" }),
        C("只负责购买用品", { stress = 3, money = -20, tag = "group_pet_supply_role" }),
    }),
    E("NOP-M05", "pet", "none", 36, "你获得一次养宠物的正式机会",
        "一位熟人因生活变化，需要为宠物寻找长期的新家。\n\n宠物健康、性格稳定、用品齐全。\n\n对方说你是最合适的人。\n\n这份认可附带每天喂食、清理、看病和多年承诺。", {
        C("正式接手宠物", { energy = 6, stress = 5, money = -50, tag = "accepted_rehomed_pet", changeDimension = "pet", changeValue = "has_pet" }),
        C("帮助寻找其他领养者", { energy = -6, stress = 4, tag = "helped_rehome_pet" }),
        C("明确拒绝长期责任", { stress = 6, tag = "declined_long_term_pet_commitment" }),
        C("先试养一个月", { energy = -5, stress = 5, money = -30, tag = "trial_pet_adoption", followup = "试养期结束" }),
    }),
    E("PET-M01", "pet", "has_pet", 6, "宠物在凌晨决定展示医学新症状",
        "凌晨两点，宠物突然出现一个你无法判断严重程度的症状。\n\n搜索结果同时告诉你：可能没事，也可能必须立刻去医院。\n\n附近的夜间医院收费表很清醒。\n\n你没有。", {
        C("立刻去夜间医院", { energy = -12, stress = -8, money = -100, tag = "emergency_pet_hospital_visit" }),
        C("联系线上兽医咨询", { energy = -6, stress = 4, money = -30, tag = "online_pet_medical_consult" }),
        C("按夜间医院建议观察并记录变化", { energy = -10, stress = 10, tag = "overnight_pet_observation" }),
        C("联系值班医院，请朋友协助接送", { stress = 12, money = -10, tag = "arranged_pet_hospital_transport" }),
    }),
    E("PET-M02", "pet", "has_pet", 12, "出门计划需要先获得宠物安置许可",
        "你获得一次旅行、比赛、出差或长期离家的机会。\n\n行程本身已经确定。\n\n真正复杂的是宠物由谁照顾。\n\n寄养机构需要提前预约，朋友的热情只覆盖三天，宠物对陌生环境持有明确意见。", {
        C("选择正规寄养", { stress = -4, money = -80, tag = "paid_pet_boarding" }),
        C("请朋友上门照顾", { stress = 5, money = -30, tag = "friend_pet_care_arrangement" }),
        C("带宠物一起出行", { energy = -8, stress = 6, money = -70, tag = "traveled_with_pet" }),
        C("放弃这次出门", { energy = 4, stress = 8, tag = "cancelled_trip_for_pet" }),
    }),
    E("PET-M03", "pet", "has_pet", 18, "宠物损坏了一件具有市场价格的东西",
        "宠物损坏了一件昂贵物品。\n\n它可能属于你、朋友、邻居、房东或一位坚持说“没关系”的客人。\n\n“没关系”通常意味着稍后会出现一张购买记录截图。\n\n宠物已经离开现场，并没有参与赔偿讨论。", {
        C("全额赔偿", { stress = -3, money = -80, tag = "fully_paid_pet_damage" }),
        C("协商折旧价格", { stress = 8, money = -40, tag = "negotiated_pet_damage_cost" }),
        C("购买替代品", { energy = -4, stress = 4, money = -60, tag = "replaced_pet_damaged_item" }),
        C("认为对方也有保管责任", { stress = 12, tag = "disputed_pet_damage_liability" }),
    }),
    E("PET-M04", "pet", "has_pet", 24, "宠物体检报告建议你管理它的生活方式",
        "宠物体检后，医生建议控制体重、增加活动或调整饮食。\n\n你拿着报告回家。\n\n宠物拒绝新粮、拒绝运动，并在你训练时躺在唯一一块空地上。\n\n家庭里第二个需要执行健康计划的成员，配合度更低。", {
        C("严格执行饮食和活动计划", { energy = -8, stress = 5, money = -40, tag = "pet_health_management_plan" }),
        C("逐步调整，不追求完美", { energy = -4, stress = -2, money = -20, tag = "gradual_pet_health_change" }),
        C("购买更多自动化设备", { stress = -4, money = -70, tag = "automated_pet_healthcare" }),
        C("暂时维持原生活方式", { stress = 8, tag = "delayed_pet_health_change" }),
    }),
    E("PET-M05", "pet", "has_pet", 36, "宠物开始进入需要更多照顾的阶段",
        "宠物不再像以前一样轻松活动。\n\n它需要更频繁的检查、更多时间和一些生活调整。\n\n医生提供了几种方案，每一种都很合理，每一种都需要钱、精力或接受某种现实。\n\n宠物没有阅读方案，只是继续靠着你睡觉。", {
        C("积极治疗并调整生活", { energy = -10, stress = 4, money = -100, tag = "intensive_senior_pet_care" }),
        C("以舒适和稳定为主", { stress = -3, money = -50, tag = "comfort_focused_pet_care" }),
        C("寻求第二家医院意见", { energy = -8, stress = 6, money = -60, tag = "pet_second_medical_opinion" }),
        C("暂时不改变现有生活", { stress = 10, tag = "delayed_senior_pet_decision" }),
    }),
}

local BY_ID, BY_STATUS = {}, {}
for _, event in ipairs(Events) do
    BY_ID[event.id] = event
    BY_STATUS[event.dimension] = BY_STATUS[event.dimension] or {}
    BY_STATUS[event.dimension][event.requiredStatus] =
        BY_STATUS[event.dimension][event.requiredStatus] or {}
    table.insert(BY_STATUS[event.dimension][event.requiredStatus], event)
end

function LifeStatusMajorEventData.Get(eventId) return BY_ID[eventId] end
function LifeStatusMajorEventData.ForStatus(dimension, status)
    return BY_STATUS[dimension] and BY_STATUS[dimension][status] or {}
end
LifeStatusMajorEventData.Events = Events

return LifeStatusMajorEventData
