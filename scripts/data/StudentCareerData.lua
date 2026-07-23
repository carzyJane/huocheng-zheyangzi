local StudentCareerData = {}

StudentCareerData.StageOrder = { "high_school", "undergraduate", "graduate", "phd" }

StudentCareerData.StageLabels = {
    high_school = "高中生",
    undergraduate = "大学生",
    graduate = "研究生",
    phd = "博士生",
}

StudentCareerData.SubtypeToStage = {
    high_school_student = "high_school",
    undergraduate_student = "undergraduate",
    graduate_student = "graduate",
    phd_student = "phd",
}

StudentCareerData.StageToSubtype = {
    high_school = "high_school_student",
    undergraduate = "undergraduate_student",
    graduate = "graduate_student",
    phd = "phd_student",
}

StudentCareerData.StageRemarks = {
    high_school = { "晚自习延长赛", "体育课随机消失" },
    undergraduate = { "早八偶发", "作息归宿舍管理" },
    graduate = { "组会持续追踪", "论文长期加载" },
    phd = { "坐姿已经发表", "毕业时间待定" },
}

StudentCareerData.EventPoolKeys = {
    high_school = "high_school_student",
    undergraduate = "undergraduate_student",
    graduate = "graduate_student",
    phd = "phd_student",
}

StudentCareerData.TransitionEvents = {
    high_school = {
        id = "HIGH_SCHOOL_STAGE_TRANSITION",
        title = "《校服开始失去法律效力》",
        body = "三年过去了。\n\n试卷、晚自习和塑料跑道暂时停止追杀你。班主任让所有人填写下一步去向，仿佛只要在纸上打一个勾，人生就知道接下来应该往哪里走。\n\n你的高中生阶段到期了。",
        continueStage = "undergraduate",
        continueText = "去上大学",
        continueDescription = "继续保持学生身份，进入大学生阶段。大学会改变未来的事件和职业入口，但不会直接提高未来收入。",
        risk = "学历会变化，未来收入不一定会。",
    },
    undergraduate = {
        id = "UNDERGRADUATE_STAGE_TRANSITION",
        title = "《宿舍床位即将被下一批人继承》",
        body = "三年过去了。\n\n你学会了赶早八、逃早八，以及在期末周重新认识所有课程。校园卡即将失效，招聘软件希望你完善简历，招生简章则认为你还可以继续坐几年。\n\n你的大学生阶段到期了。",
        continueStage = "graduate",
        continueText = "继续读研",
        continueDescription = "继续保持学生身份，进入研究生阶段。可能解锁新的事件和职业入口，但不会直接提高未来收入。",
        risk = "学历继续增长，工资不会自动跟着增长。",
    },
    graduate = {
        id = "GRADUATE_STAGE_TRANSITION",
        title = "《实验结果终于同意你毕业》",
        body = "三年过去了。\n\n论文改过很多版，你的坐姿却一直没有通过审稿。导师问你下一步有什么打算。招聘软件说你经验不足，博士招生简章说你还能继续证明自己。\n\n你的研究生阶段到期了。",
        continueStage = "phd",
        continueText = "继续读博",
        continueDescription = "继续保持学生身份，进入博士生阶段。可能解锁少量高门槛事件，但不保证获得更高收入。",
        risk = "读博不保证高薪，也可能只是更晚开始领更多或更少的钱。",
    },
    phd = {
        id = "PHD_STAGE_TRANSITION",
        title = "《学术系统决定暂时释放你》",
        body = "三年过去了。\n\n你曾经相信知识可以改变世界，后来发现它至少可以改变颈椎。论文已经提交，学生身份也即将失效。这次没有更高一级的学生证可以续上。",
    },
}

StudentCareerData.OccupationalDiseaseEvent = {
    id = "POST_STUDENT_OCCUPATIONAL_DISEASE_EVENT",
    title = "《身体通过了你的第三年转正》",
    body = "你已经在社会里工作了三年。\n\n工牌换过，群聊增加了，身体也完成了一次内部考核。因为一个很难写进劳动合同的原因，你获得了一项与当前职业有关的长期身体问题。",
}

StudentCareerData.AcquireReasons = {
    office_worker = "公司连续三年没有通过显示器支架采购申请，理由是大家的脖子看起来都还能继续使用。",
    public_institution = "你坐的那把椅子服役时间比你更长，单位决定优先保养椅子。",
    platform_worker = "导航连续三年把没有电梯的六楼，称作“距离目的地还有最后一百米”。",
    family_caregiver = "全家形成了一项无需讨论的共识：只要某样东西需要被抱起来，它就应该离你最近。",
    freelancer = "甲方连续三年都在凌晨表示：“这个真的只是最后一版。”",
}

StudentCareerData.AcquireAftermath = {
    office_worker = "身体已经替公司完成了硬件适配。",
    public_institution = "岗位很稳定，腰背也稳定地开始不舒服。",
    platform_worker = "订单全部送到了，膝盖没有。",
    family_caregiver = "你托住了所有人，腰负责托住后果。",
    freelancer = "时间仍然存在，只是不再对你公开营业。",
}

return StudentCareerData
