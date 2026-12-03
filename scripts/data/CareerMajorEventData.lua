local CareerMajorEventData = {}

local CAREER_LABELS = {
    office_technical = "办公室职员 / 技术岗位",
    office_admin = "办公室职员 / 行政岗位",
    public_education = "公共机构从业者 / 教育岗位",
    freelancer = "自由职业者",
}

local function StateEffects(health, energy, stress)
    local effects = {}
    if health and health ~= 0 then table.insert(effects, { type = "STATE_DELTA", target = "liveState.health", delta = health }) end
    if energy and energy ~= 0 then table.insert(effects, { type = "STATE_DELTA", target = "liveState.energy", delta = energy }) end
    if stress and stress ~= 0 then table.insert(effects, { type = "STATE_DELTA", target = "liveState.stress", delta = stress }) end
    return effects
end

local function Choice(label, health, energy, stress, money, tag, extra)
    local effects = StateEffects(health, energy, stress)
    if money and money > 0 then table.insert(effects, { type = "ADD_MONEY", value = money }) end
    if tag then table.insert(effects, { type = "ADD_CAREER_TAG", value = tag }) end
    for _, effect in ipairs(extra or {}) do table.insert(effects, effect) end
    local result = {}
    if health and health ~= 0 then table.insert(result, "健康 " .. (health > 0 and "+" or "") .. health) end
    if energy and energy ~= 0 then table.insert(result, "精力 " .. (energy > 0 and "+" or "") .. energy) end
    if stress and stress ~= 0 then table.insert(result, "压力 " .. (stress > 0 and "+" or "") .. stress) end
    if money and money ~= 0 then table.insert(result, "活钱 " .. (money > 0 and "+" or "") .. money) end
    if tag then table.insert(result, "职业记录已更新") end
    for _, effect in ipairs(extra or {}) do
        if effect.type == "ADJUST_MONTHLY_INCOME" then
            local delta = effect.value or 0
            table.insert(result, "每月活钱 " .. (delta >= 0 and "+" or "") .. delta)
        elseif effect.type == "CHANGE_CAREER" then
            table.insert(result, "职业变更：" .. (CAREER_LABELS[effect.value] or effect.value))
        elseif effect.type == "ENTER_UNEMPLOYMENT" then
            table.insert(result, "进入失业状态")
        elseif effect.type == "ROLL_UNEMPLOYMENT" then
            table.insert(result, "工作去留将在本次选择后结算")
        elseif effect.type == "ADD_CAREER_MODIFIER" and effect.value then
            local months = math.max(1, effect.value.remainingMonths or 1)
            table.insert(result, string.format("职业影响持续 %d 个月", months))
        end
    end
    if #result == 0 then table.insert(result, "这项选择被职业档案记住了。") end
    return { label = label, effects = effects, resultText = result, cost = money and money < 0 and -money or nil }
end

local function Modifier(id, months, values)
    values = values or {}
    values.id = id
    values.remainingMonths = months
    return { type = "ADD_CAREER_MODIFIER", value = values }
end

local function Income(delta)
    return { type = "ADJUST_MONTHLY_INCOME", value = delta }
end

local function Career(target)
    return { type = "CHANGE_CAREER", value = target }
end

local function E(id, jobKey, minMonths, title, body, choices, options)
    options = options or {}
    for index, choice in ipairs(choices) do
        choice.id = id:lower():gsub("%-", "_") .. "_" .. index
        choice.text = choice.label
        choice.label = nil
    end
    return {
        id = id, jobKey = jobKey, minCareerMonths = minMonths,
        title = "《" .. title .. "》", body = body,
        kind = "CAREER_MAJOR", category = "career", source = "career",
        eventCategory = "CAREER_EVENT", eventBadge = "▣ 职业事件",
        isCareerMajorEvent = true, occupiesMajorSlot = true,
        handlingPriority = "major", priority = options.priority or 42,
        canDefer = true, cancelWhenIneligible = options.extraTrigger ~= nil,
        extraTrigger = options.extraTrigger,
        earlyExtraTrigger = options.earlyExtraTrigger,
        choices = choices,
    }
end

local Events = {
    E("HS-M01", "high_school_student", 6, "体育老师看见你搬饮水机",
        "你独自把饮水机搬上三楼。第二天，名字已经出现在校运动队报名表上。老师说这叫集体荣誉感。", {
        Choice("加入校队", 6, -8, 4, 0, "school_team_member"),
        Choice("说自己只是渴了", 0, 0, 6),
        Choice("请老师协调训练和晚自习", 4, 4, -8, 0, "coordinated_school_training"),
        Choice("让家长出面拒绝", 0, 0, 8, 0, "family_intervenes_at_school"),
    }),
    E("HS-M02", "high_school_student", 9, "训练计划进入家长会",
        "家长在书包里发现一张训练计划。家庭会议连夜召开，大家围着同一张课表，试图找到一格既不耽误上课也不耽误睡觉的时间。", {
        Choice("暂停课外训练，先调整作息", -3, 5, 8, 0, "training_suspended_by_family", { Modifier("family_training_suspension", 3, { trainingGainMultiplier = 0.7 }) }),
        Choice("把课表和训练计划逐项核对", 0, -4, 5, 0, "family_health_lecture"),
        Choice("让体育老师解释", 0, 0, -5, 0, "teacher_backed_training"),
        Choice("和家长约好在周末轻量活动", 2, 0, -3, 0, "agreed_weekend_activity"),
    }),
    E("HS-M03", "high_school_student", 18, "百日冲刺没收了夜晚",
        "体育课改成自习，放学向后延迟两小时。宣传片里所有人都在奔跑，现实里不允许跑。", {
        Choice("完全配合冲刺安排", 0, -12, 12, 0, "exam_sprint_mode", { Modifier("exam_sprint", 3, { trainingVisitDelta = -4 }) }),
        Choice("每天清晨提前训练", 3, -10, -3, 0, "dawn_training_student"),
        Choice("向班主任申请保留体育课", 4, 0, 8, 0, "negotiated_for_movement"),
        Choice("学习和训练一起停止", -4, 8, -10, 0, "temporary_shutdown"),
    }),
    E("HS-M04", "high_school_student", 6, "学校需要一名看起来很健康的学生",
        "学校要拍一段社团招新短片，邀请你展示一项平时真的会做的运动。拍摄时段却和原定的训练时间重叠了。", {
        Choice("配合拍摄", 0, 0, 5, 10, "school_publicity_face"),
        Choice("商量在原训练时段之外拍摄", 5, 0, 6, 0, "publicity_for_sports", { Modifier("school_event_immunity", 2) }),
        Choice("用自己的话讲讲平时怎么练", 0, 0, -4, 0, "shared_actual_school_training"),
        Choice("拒绝出演", 0, 0, 8, 0, "refused_school_publicity"),
    }, { extraTrigger = "body_growth" }),
    E("HS-M05", "high_school_student", 0, "体测和旧伤需要两个不同的日程",
        "旧伤在体测前发作。校医建议暂停，老师打开排期表，给你留出申请免测或延期的时间。", {
        Choice("暂停体测，和老师约定补测日期", 0, 0, 5, 0, "rescheduled_physical_test"),
        Choice("申请免测", 5, 0, 10, 0, "physical_test_exemption"),
        Choice("去医院开正式证明", 7, 0, -5, -20),
        Choice("让家长和学校处理", 0, 0, 6, 0, "family_school_conflict"),
    }, { extraTrigger = "lower_or_waist_anomaly", priority = 46 }),

    E("GR-M01", "graduate_academic", 6, "导师在群里说我们已经报名了",
        "导师宣布“我们已经报名了”。你第一次知道项目存在，截止日期是后天，而“我们”目前只有你在线。", {
        Choice("接下项目", 0, -12, 10, 10, "invisible_project_lead"),
        Choice("询问具体分工", 0, 0, 8, 0, "asked_for_academic_boundaries"),
        Choice("把工作拆给整个课题组", 0, -4, 5, 0, "distributed_group_labor"),
        Choice("假装没看见群消息", 0, 5, 12, 0, "academic_selective_blindness"),
    }),
    E("GR-M02", "graduate_academic", 12, "论文署名开始参考座位距离",
        "你完成大部分实验和写作，署名却按谁最近和导师沟通得多重新排列。有人已经把工位搬到办公室门口。", {
        Choice("接受署名调整", 0, -5, 12, 0, "swallowed_authorship_dispute"),
        Choice("拿工作记录据理力争", 0, 0, 15, 0, "fought_for_authorship"),
        Choice("要求共同一作", 0, -3, 10, 0, "co_first_author_negotiation"),
        Choice("退出这篇论文", 0, 5, -6, 0, "withdrew_from_paper"),
    }),
    E("GR-M03", "graduate_academic", 24, "毕业条件在你毕业前完成了升级",
        "你已经满足旧毕业条件。学院根据最新精神增加论文、会议和一个找不到入口的实践证明。", {
        Choice("补齐全部条件", -6, -15, 15, 0, "graduation_requirements_expanded"),
        Choice("申请按旧规定执行", 0, 0, 12, 0, "appealed_graduation_rules"),
        Choice("接受延毕", 0, 6, -5, 0, "delayed_graduation"),
        Choice("决定离开学术路线", 0, 8, 8, 0, "ready_to_leave_academia"),
    }),
    E("GR-M04", "graduate_academic", 18, "学术会议需要你免费工作以证明热爱学术",
        "学院让你接站、签到、搬桌子、调投影和陪专家吃饭，并把这一切称为学术交流机会。", {
        Choice("全程参与志愿工作", 0, -12, 8, 0, "academic_event_labor"),
        Choice("只完成明确工作", 0, -5, 6, 0, "minimum_academic_service"),
        Choice("借机认识外部单位", 0, -8, -3, 0, "academic_networking"),
        Choice("以实验故障为由缺席", 0, 5, 10, 0, "strategic_lab_emergency"),
    }),
    E("GR-M05", "graduate_academic", 30, "毕业前出现了两个都不像未来的未来",
        "一个机会承诺学术空间，一个岗位强调没有加班文化，只是项目比较紧。空间和项目都没有边界。", {
        Choice("留在学术体系", 0, 0, 5, 0, "stayed_in_academia", { Career("public_education"), Income(10) }),
        Choice("进入企业", 0, 0, 8, 0, "left_for_industry", { Career("office_technical"), Income(20) }),
        Choice("先休息半年", 10, 12, -8, 0, "post_graduation_pause", { Modifier("post_graduation_pause", 6, { incomeMultiplier = 0 }) }),
        Choice("成为自由职业者", 0, 0, 6, 0, "academic_to_freelancer", { Career("freelancer") }),
    }),

    E("TEC-M01", "technical_role", 6, "老板用 AI 做了一张图，工期缩短三个月",
        "效果图没有交互、数据和能点击的按钮。老板认为既然图已经出来，开发一周应该差不多。", {
        Choice("接受一周工期", -8, -15, 15, 0, "ai_estimated_deadline"),
        Choice("拆解工作量重新报价", 0, -5, 10, 0, "explained_reality_to_management"),
        Choice("只做能演示的壳", 0, -8, 5, 0, "demo_driven_development"),
        Choice("建议老板让 AI 直接开发", 0, 0, 12, 0, "sarcasm_entered_performance_record"),
    }),
    E("TEC-M02", "technical_role", 12, "上线时间经过了吉时计算",
        "版本被改到周五 23:58 上线，因为数字比较顺。周末无人值班，于是领导决定大家一起陪。", {
        Choice("全程陪同上线", -5, -12, 10, 0, "auspicious_release_survivor"),
        Choice("要求改回工作时间", 0, 0, 12, 0, "challenged_release_ritual"),
        Choice("提前部署，只在吉时确认", 0, -5, 4, 0, "ceremonial_release"),
        Choice("关闭消息去睡觉", 0, 8, 10, 0, "offline_during_auspicious_release"),
    }),
    E("TEC-M03", "technical_role", 18, "你升职了，工资还在走流程",
        "公司让你负责排期、协调、评审和救火。薪资暂时不变，因为头衔本身也是一种成长。", {
        Choice("接受头衔", 0, -8, 12, 0, "unpaid_tech_lead"),
        Choice("要求同步加薪", 0, 0, 10, 0, "negotiated_promotion_pay", { Income(15) }),
        Choice("拒绝管理责任", 0, 5, 8, 0, "stayed_individual_contributor"),
        Choice("接受三个月后再评估", 0, 0, 7, 0, "promotion_review_pending", { Modifier("promotion_review", 3) }),
    }),
    E("TEC-M04", "technical_role", 24, "组织调整以工位盆栽为分界线",
        "同一项目组被拆成三个部门，绿色盆栽刚好成为业务边界。组织图似乎直接照着工位画的。", {
        Choice("留在原产品方向", 0, 0, 5, 0, "survived_reorg_without_moving"),
        Choice("跟熟悉同事转组", 0, -5, 6, 0, "followed_team_through_reorg"),
        Choice("申请更轻松的组", 0, 0, -5, 0, "chose_lower_intensity_team"),
        Choice("借机离职", 0, 8, -8, 0, "left_during_reorg", { { type = "ENTER_UNEMPLOYMENT" } }),
    }),
    E("TEC-M05", "technical_role", 36, "裁员名单由组织活力生成",
        "HR 将综合组织活力、协作气氛和未来潜力。没人知道这些词怎么算，茶水间开始有人主动浇盆栽。", {
        Choice("主动争取留下", 0, -8, 15, 0, "fought_to_stay"),
        Choice("等待公司决定", 0, 0, 12, 0, "waited_for_layoff", { { type = "ROLL_UNEMPLOYMENT", chancePercent = 50 } }),
        Choice("谈补偿后离开", 0, 0, -5, 80, "left_with_severance", { { type = "ENTER_UNEMPLOYMENT" } }),
        Choice("提前找到下一份工作", 0, -10, 8, 0, "job_hopped_before_layoff", { Career("office_technical") }),
    }),

    E("ADM-M01", "administrative_role", 6, "最终版需要更有最终感",
        "最终版18内容没有问题，但领导认为字体还不够稳重，整体缺少最终感。", {
        Choice("修改到最终版25", 0, -10, 10, 0, "final_version_25"),
        Choice("只替换字体提交", 0, -3, 4, 0, "symbolic_revision"),
        Choice("要求标注修改点", 0, 0, 8, 0, "requested_actionable_feedback"),
        Choice("改名为正式版", 0, 2, -3, 0, "solved_by_filename"),
    }),
    E("ADM-M02", "administrative_role", 12, "因为你会连接打印机，所以你负责年会",
        "领导根据你修好打印机的经历判断你协调能力强。现在场地、节目、抽奖和充气龙都归你。", {
        Choice("完整接手年会", 0, -15, 14, 10, "annual_party_commander"),
        Choice("要求成立筹备小组", 0, -7, 7, 0, "distributed_event_work"),
        Choice("只负责设备和流程", 0, -5, 6, 0, "limited_admin_scope"),
        Choice("建议取消年会直接发钱", 0, 0, 12, 0, "proposed_cash_instead_of_party"),
    }),
    E("ADM-M03", "administrative_role", 18, "公司搬家，但新办公室还没有门",
        "旧办公室月底退租，新办公室装修整体可控。门还没装，工位已经在系统里分配完成。", {
        Choice("按原计划搬迁", -5, -15, 15, 0, "moved_into_unfinished_office"),
        Choice("申请延迟搬迁", 0, 0, 12, -20, "delayed_office_move"),
        Choice("安排临时远程办公", 0, -5, 8, 0, "temporary_remote_admin"),
        Choice("让领导先现场办公一天", 0, 0, 10, 0, "reality_demonstration_to_management"),
    }),
    E("ADM-M04", "administrative_role", 24, "你被调去综合协调岗",
        "岗位说明只有负责跨部门综合事项。所有无法归类的工作已经提前在新岗位等你。", {
        Choice("接受调岗", 0, -8, 12, 0, "general_coordination_role", { Income(10) }),
        Choice("要求明确职责边界", 0, 0, 10, 0, "asked_for_admin_scope"),
        Choice("留在原岗位", 0, 0, 6, 0, "refused_coordination_role"),
        Choice("开始寻找新工作", 0, -8, 5, 0, "admin_job_search"),
    }),
    E("ADM-M05", "administrative_role", 36, "公司要求你证明自己没有被流程替代",
        "新系统能自动催流程和生成表格。领导询问你的价值，系统同时报错并要求联系管理员——管理员也是你。", {
        Choice("接管系统并学习维护", 0, -10, 8, 0, "became_system_admin_by_accident"),
        Choice("证明工作无法自动化", 0, 0, 10, 0, "defended_human_admin_work"),
        Choice("申请转到技术岗位", 0, -6, 6, 0, "admin_to_technical", { Career("office_technical") }),
        Choice("接受补偿离开", 0, 0, -6, 60, "admin_left_with_compensation", { { type = "ENTER_UNEMPLOYMENT" } }),
    }),

    E("MED-M01", "medical_care", 6, "夜班表开始服从所有人的个人原因",
        "所有人的个人原因都被排班表尊重，最后剩下的夜班完整落在你身上。", {
        Choice("接下额外夜班", -8, -15, 10, 20, "absorbed_extra_night_shifts"),
        Choice("要求重新平均排班", 0, 0, 12, 0, "challenged_shift_schedule"),
        Choice("与同事私下换班", 0, -6, 5, 0, "informal_shift_network"),
        Choice("申请减少夜班", 6, 0, 8, 0, "reduced_night_shift_load", { Income(-10) }),
    }),
    E("MED-M02", "medical_care", 12, "满意度认为你的眼神不够温暖",
        "你戴着口罩和护目镜连续工作十一小时，满意度反馈认为业务没问题，但眼神有点冷。", {
        Choice("参加培训并写心得", 0, -8, 8, 0, "warm_gaze_training"),
        Choice("接受反馈不解释", 0, 0, 10, 0, "swallowed_satisfaction_feedback"),
        Choice("说明工作强度", 0, 0, 12, 0, "raised_staffing_issue"),
        Choice("在护目镜上画笑脸", 0, 0, -4, 0, "smiling_goggles"),
    }),
    E("MED-M03", "medical_care", 18, "职业暴露后，会议先讨论了表格",
        "职业暴露后你先处理伤口，随后补三张表。复盘会议第一项议题是以后表格放在哪里。", {
        Choice("按流程完成全部处理", -5, -10, 12, 0, "occupational_exposure_recorded"),
        Choice("要求正式休息和随访", 8, 0, 10, 0, "requested_recovery_after_exposure", { Income(-10) }),
        Choice("只完成必要医疗处理", 4, 0, 8, 0, "minimal_incident_compliance"),
        Choice("申请调离高风险岗位", 0, 0, 8, 0, "requested_lower_risk_post"),
    }),
    E("MED-M04", "medical_care", 24, "科室竞赛要求你在休息日展示无私奉献",
        "竞赛自愿参加，科室群已经发出你的名字。比赛在休息日，主题是守护健康、热爱生活。", {
        Choice("参加竞赛", 0, -12, 8, 0, "healthcare_skills_competition"),
        Choice("以身体不适退出", 4, 0, 10, 0, "withdrew_from_mandatory_volunteering"),
        Choice("参加但拒绝额外排练", 0, -6, 7, 0, "minimum_competition_participation"),
        Choice("提出改在工作时间", 0, 0, 12, 0, "suggested_work_during_work_hours"),
    }),
    E("MED-M05", "medical_care", 36, "你得到一个不用一直站着的岗位",
        "新岗位夜班少、体力负担低，但收入和发展都会下降。你的腰正在解释稳定的具体含义。", {
        Choice("接受转岗", 10, 8, 0, 0, "moved_to_lower_intensity_healthcare_role", { Income(-15) }),
        Choice("继续留在原岗位", -8, 0, 6, 10, "stayed_in_clinical_frontline"),
        Choice("申请进修后再决定", 0, -8, 5, -30, "healthcare_retraining"),
        Choice("离开医疗护理行业", 6, 0, 8, 0, "left_healthcare", { Career("freelancer") }),
    }, { earlyExtraTrigger = "lower_or_waist_anomaly" }),

    E("EDU-M01", "education_role", 6, "因为你最后回复了收到，所以你成了班主任",
        "群里让有意愿担任班主任的人回复收到。你以为是确认已读，十分钟后班级群已经建好。", {
        Choice("接受班主任工作", 0, -12, 12, 0, "became_homeroom_teacher_by_replying", { Income(10) }),
        Choice("立即解释误会", 0, 0, 10, 0, "clarified_received_message"),
        Choice("要求与其他老师轮值", 0, -6, 8, 0, "shared_homeroom_duty"),
        Choice("接受一年后退出", 0, 0, 8, 0, "homeroom_one_year_promise"),
    }),
    E("EDU-M02", "education_role", 12, "家长投诉了你的句号",
        "家长认为你回复“好的。”态度冷漠，问题出在句号。你需要为标点符号写情况说明。", {
        Choice("道歉并调整沟通风格", 0, -5, 8, 0, "emoji_based_parent_communication"),
        Choice("坚持正常书面表达", 0, 0, 10, 0, "defended_period_mark"),
        Choice("以后只回复语音", 0, -6, 4, 0, "voice_message_teacher"),
        Choice("要求统一回复模板", 0, 0, 8, 0, "standardized_parent_replies"),
    }),
    E("EDU-M03", "education_role", 18, "公开课因为窗帘颜色重录了第七遍",
        "前六次分别因回答不整齐、板书偏浅、窗帘反光和镜头出现水杯作废。课程内容已经无人关心。", {
        Choice("继续重录直到通过", 0, -15, 12, 0, "public_class_take_seven"),
        Choice("只剪视频不再重录", 0, -8, 6, 0, "edited_reality_for_open_class"),
        Choice("要求明确验收标准", 0, 0, 10, 0, "requested_open_class_criteria"),
        Choice("提交第一次版本", 0, 5, 12, 0, "submitted_imperfect_class"),
    }),
    E("EDU-M04", "education_role", 24, "学校决定用晨跑改善教学质量",
        "教师每天必须上传运动截图，步数不足要说明情况。体育老师被安排统计 Excel。", {
        Choice("每天参加晨跑", 5, -8, 4, 0, "mandatory_teacher_morning_run"),
        Choice("建议将实际通勤步数纳入统计", 0, 0, -3, 0, "commute_steps_reclassified"),
        Choice("反对运动绑定考核", 0, 0, 12, 0, "challenged_wellness_metric"),
        Choice("说明情况，申请改做轻量活动", 0, 0, -5, 0, "requested_lower_intensity_activity"),
    }),
    E("EDU-M05", "education_role", 36, "一个更轻松的岗位需要你放弃课堂",
        "行政岗不用带班和处理家长群，但负责材料、检查、活动和所有临时通知。领导说主要就是协调。", {
        Choice("转为行政岗位", 0, 4, 5, 0, "teacher_to_administration", { Career("office_admin") }),
        Choice("继续留在教学一线", 0, -5, 6, 0, "stayed_in_classroom"),
        Choice("申请减少课时", 5, 6, 0, 0, "reduced_teaching_load", { Income(-10) }),
        Choice("离开教育行业", 0, 0, 8, 0, "left_education", { Career("freelancer") }),
    }),

    E("RID-M01", "delivery_rider", 6, "平台要求电动车突然不再符合昨天的标准",
        "昨天还能接单的车今天被标记为车型不合规。客服附上新车购买链接并感谢你重视安全。", {
        Choice("购买平台推荐新车", 0, 0, -4, -80, "platform_approved_vehicle"),
        Choice("提交车辆资料，等待复核后再接单", 0, 0, 8, 0, "requested_vehicle_review"),
        Choice("租用符合要求的车辆接单", 0, 0, 0, 0, "rented_delivery_vehicle", { Income(-15) }),
        Choice("暂停接单攒钱", 5, 0, 10, 0, "paused_for_vehicle_cost", { Modifier("vehicle_pause", 1, { incomeMultiplier = 0 }) }),
    }),
    E("RID-M02", "delivery_rider", 12, "人脸识别认为你不像你",
        "摘下头盔、口罩和雨衣后验证仍然失败。客服要求确保由本人操作。", {
        Choice("反复验证直到通过", 0, -8, 10, 0, "proved_identity_to_algorithm"),
        Choice("联系客服申诉", 0, 0, 12, 0, "account_under_manual_review", { Income(-10) }),
        Choice("用本人资料申请其他平台账号", 0, 0, 8, 0, "multi_platform_rider"),
        Choice("暂停一天不证明自己", 0, 6, -5, 0, "took_identity_day_off", { Income(-5) }),
    }),
    E("RID-M03", "delivery_rider", 18, "导航把一堵墙当成了道路",
        "导航要求直行，前方是一堵完整的墙。系统不断提醒偏航，顾客问地图不是很清楚吗。", {
        Choice("绕路完成订单", 0, -8, 8, 0, "delivered_around_the_wall"),
        Choice("拍照申诉路线异常", 0, 0, 10, 0, "documented_impossible_route"),
        Choice("取消订单", 0, 0, -5, -10, "cancelled_impossible_route"),
        Choice("把墙拍给顾客看", 0, 0, 4, 0, "shared_physical_reality_with_customer"),
    }),
    E("RID-M04", "delivery_rider", 0, "医生建议休息，平台建议继续保持活跃",
        "医生建议暂停高强度工作一个月，平台同时提醒长时间不接单会影响活跃度。", {
        Choice("暂停重体力配送，咨询线下服务岗位", 0, -4, -3, 0, "sought_temporary_lighter_work"),
        Choice("休息一个月", 12, 10, 8, 0, "medical_rest_month", { Modifier("medical_rest", 1, { incomeMultiplier = 0 }) }),
        Choice("复诊确认可以工作后减少接单", 5, 4, 0, 0, "reduced_delivery_load", { Modifier("reduced_delivery", 1, { incomeMultiplier = 0.5 }) }),
        Choice("安排复诊，按医生建议调整工作", 8, 0, -5, -50, "treated_while_working"),
    }, { extraTrigger = "any_anomaly", priority = 46 }),
    E("RID-M05", "delivery_rider", 30, "你得到一份固定工作，因为你每天都来",
        "一家常送餐的单位认为你每天都来、路线熟悉，问你要不要直接来上班。", {
        Choice("接受固定工作", 0, 4, 3, 0, "rider_to_fixed_job", { Career("office_admin") }),
        Choice("继续送外卖", 0, 0, -3, 0, "chose_platform_freedom"),
        Choice("白天工作晚上接单", -10, -15, 8, 0, "double_shift_worker", { Income(30) }),
        Choice("先试一个月", 0, -5, 5, 0, "fixed_job_trial", { Modifier("double_job_trial", 1) }),
    }),

    E("CAR-M01", "caregiver_child", 6, "家庭会议一致决定你最适合继续承担",
        "家庭会议讨论照护分工，所有人都认为你更细心、更熟练、更适合继续承担。", {
        Choice("继续承担主要照护", 0, -10, 8, 0, "confirmed_primary_caregiver"),
        Choice("要求固定轮班", 0, 0, 12, 0, "family_care_roster"),
        Choice("要求其他人承担周末", 0, 6, 8, 0, "weekend_care_shared"),
        Choice("拒绝默认承担", 0, 0, 15, 0, "caregiving_boundary_conflict"),
    }),
    E("CAR-M02", "caregiver_child", 12, "托班录取了孩子，也录取了你",
        "孩子获得托班名额，你同时获得值日、活动、材料和家长志愿者任务。", {
        Choice("接受全部家长任务", 0, -10, 8, -20, "enrolled_parent_and_child"),
        Choice("只完成必要任务", 0, -5, 6, -20, "minimum_parent_participation"),
        Choice("花钱购买部分服务", 0, 5, -5, -50, "paid_for_care_time"),
        Choice("放弃名额", 0, -8, 6, 0, "gave_up_childcare_slot"),
    }),
    E("CAR-M03", "caregiver_child", 18, "家人建议你利用午睡时间发展副业",
        "家人转来副业视频，认为孩子午睡的两小时完全可以用于创造额外价值。", {
        Choice("开始副业", 0, -12, 10, 20, "caregiver_side_hustle"),
        Choice("明确拒绝", 0, 4, 8, 0, "rejected_productivity_pressure"),
        Choice("只接极少量工作", 0, -6, 5, 10, "limited_side_hustle"),
        Choice("把视频转发回去", 0, 0, -5, 0, "returned_side_hustle_advice"),
    }),
    E("CAR-M04", "caregiver_child", 24, "孩子上学以后，所有人认为你终于有空了",
        "孩子开始上学，新增家务、老人事务和家庭行政工作立即填满了所谓空闲时间。", {
        Choice("接下新增家庭事务", 0, -12, 10, 0, "care_work_expanded"),
        Choice("只保留孩子责任", 0, 5, 12, 0, "limited_care_scope"),
        Choice("利用白天恢复生活", 8, 6, -6, 0, "reclaimed_daytime"),
        Choice("准备重新工作", 0, -8, 6, 0, "prepared_workforce_return"),
    }),
    E("CAR-M05", "caregiver_child", 30, "一份非常适合照护者的工作出现了",
        "岗位声称时间灵活、理解家庭，面试后发现灵活指随时加班，理解指允许你解释迟到原因。", {
        Choice("接受工作", 0, -15, 12, 0, "flexible_job_with_fixed_exhaustion", { Career("office_admin") }),
        Choice("拒绝工作继续照护", 0, 4, 5, 0, "continued_full_time_care"),
        Choice("要求缩短工时", 0, 0, 10, 0, "negotiated_reentry_hours", { Income(10) }),
        Choice("转为自由职业", 0, 0, 6, 0, "caregiver_to_freelancer", { Career("freelancer") }),
    }),

    E("FRE-M01", "freelancer", 6, "客户说预算不是问题",
        "项目结束后客户说预算确实不是问题，付款流程才是问题。流程已经走了两个月。", {
        Choice("继续催款", 0, -8, 10, 50, "chased_mysterious_budget"),
        Choice("接受打折结算", 0, 0, -4, 30, "discounted_own_labor"),
        Choice("暂停交付剩余文件", 0, 0, 8, 0, "held_final_files_for_payment"),
        Choice("公开结束合作", 0, 5, 6, 0, "fired_the_client"),
    }),
    E("FRE-M02", "freelancer", 12, "稳定合作要求你随时在线",
        "客户愿意长期合作，前提是消息最好十分钟内回复。自由职业获得了考勤，但没有工位。", {
        Choice("接受长期合作", 0, -8, 10, 0, "freelance_without_freedom", { Income(20) }),
        Choice("明确响应时间", 0, 0, 8, 0, "defined_client_hours", { Income(15) }),
        Choice("只接受半量合作", 0, 0, 4, 0, "partial_retainer", { Income(8) }),
        Choice("拒绝合作", 0, 0, -5, 0, "protected_freelance_boundary"),
    }),
    E("FRE-M03", "freelancer", 18, "三个客户在同一天想起了你",
        "空窗两个月后，三个客户在同一天表示项目很急，仿佛共同订阅了你的收入焦虑。", {
        Choice("三个项目全部接下", -8, -15, 15, 70, "accepted_everything_at_once"),
        Choice("只接报价最高的一个", 0, -8, 5, 40, "prioritized_highest_bid"),
        Choice("按顺序排期", 0, 0, 8, 50, "queued_client_work"),
        Choice("全部拒绝继续空窗", 0, 8, 10, 0, "refused_sudden_demand"),
    }),
    E("FRE-M04", "freelancer", 24, "客户需要公司抬头来证明你不是一个人",
        "客户认可能力，但财务只和公司合作。你需要先证明自己不是一个人，才能以一个人完成项目。", {
        Choice("注册工作室", 0, 0, 10, -60, "registered_studio", { Income(20) }),
        Choice("委托合规服务机构协助办理合同", 0, 0, 5, -20, "used_third_party_billing"),
        Choice("要求个人合作", 0, 0, 8, 0, "requested_direct_contract"),
        Choice("放弃客户", 0, 4, -5, 0, "lost_client_to_entity_requirement"),
    }),
    E("FRE-M05", "freelancer", 30, "坐班工作重新向你招手",
        "一家合作公司提供固定岗位。它有工资、工位、考勤，以及你当初离开的所有东西。", {
        Choice("回到固定工作", 0, 0, 6, 0, "returned_to_office", { Career("office_technical") }),
        Choice("继续自由职业", 0, 0, -3, 0, "remained_freelance"),
        Choice("接受兼职合作", 0, -8, 6, 0, "half_office_half_freelance", { Income(12) }),
        Choice("先上班攒钱再离开", 0, 0, 10, 0, "temporary_return_to_office", { Career("office_technical"), Modifier("planned_office_exit", 12) }),
    }),
}

local BY_ID, BY_JOB = {}, {}
for _, event in ipairs(Events) do
    BY_ID[event.id] = event
    BY_JOB[event.jobKey] = BY_JOB[event.jobKey] or {}
    table.insert(BY_JOB[event.jobKey], event)
end

function CareerMajorEventData.Get(eventId) return BY_ID[eventId] end
function CareerMajorEventData.ForJob(jobKey) return BY_JOB[jobKey] or {} end
CareerMajorEventData.Events = Events

return CareerMajorEventData
