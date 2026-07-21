local RegistrationData = {}

RegistrationData.Genders = {
    { value = "female", label = "女性" },
    { value = "male", label = "男性" },
}

RegistrationData.Identities = {
    { value = "office_worker", label = "坐班职员", specializations = {
        { value = "programmer", label = "程序员" }, { value = "product_manager", label = "产品经理" },
        { value = "designer", label = "设计师" }, { value = "finance_admin", label = "财务 / 行政" },
    } },
    { value = "student", label = "学生", specializations = {
        { value = "undergraduate", label = "本科生" }, { value = "postgraduate", label = "研究生" },
        { value = "doctoral_student", label = "博士生" },
    } },
    { value = "medical_worker", label = "医护人员", specializations = {
        { value = "doctor", label = "医生" }, { value = "nurse", label = "护士" },
        { value = "resident", label = "规培生" },
    } },
    { value = "high_pressure_professional", label = "高压专业", specializations = {
        { value = "lawyer", label = "律师" }, { value = "consultant", label = "咨询顾问" },
        { value = "sales", label = "销售" },
    } },
    { value = "family_caregiver", label = "家庭照护者", specializations = {
        { value = "childcare", label = "育儿照护" }, { value = "elderly_care", label = "老人照护" },
        { value = "full_time_caregiver", label = "全职家庭照护" },
    } },
    { value = "freelancer", label = "自由职业者", specializations = {} },
}

RegistrationData.BaseStats = {
    office_worker = { health = 55, energy = 45, stress = 65, tags = { "长期久坐", "腰背紧张", "活动量不足" } },
    student = { health = 65, energy = 55, stress = 50, tags = { "作息混乱", "体能普通", "饮食不稳定" } },
    medical_worker = { health = 60, energy = 38, stress = 75, tags = { "倒班疲劳", "睡眠较差", "下肢酸胀" } },
    high_pressure_professional = { health = 58, energy = 42, stress = 80, tags = { "肩颈紧张", "长期高压", "恢复不足" } },
    family_caregiver = { health = 62, energy = 48, stress = 68, tags = { "腰背负担", "休息不足", "缺少个人时间" } },
    freelancer = { health = 60, energy = 55, stress = 55, tags = { "作息漂移", "活动范围过小", "状态波动" } },
}

RegistrationData.SpecializationAdjustments = {
    programmer = { energy = -3, stress = 3 }, product_manager = { stress = 5 }, designer = { energy = -2, stress = 2 },
    finance_admin = { health = -2 }, undergraduate = { energy = 3, stress = -2 }, postgraduate = { stress = 3 },
    doctoral_student = { energy = -4, stress = 6 }, doctor = { energy = -3, stress = 3 }, nurse = { energy = -5, health = -2 },
    resident = { energy = -6, stress = 5 }, lawyer = { stress = 5 }, consultant = { energy = -3, stress = 4 },
    sales = { energy = -2, stress = 3 }, childcare = { energy = -4 }, elderly_care = { health = -2 },
    full_time_caregiver = { energy = -3, stress = 3 },
}

RegistrationData.EntryReasons = {
    office_worker = {
        "你在电脑前坐了十个小时。<br>下班起身时，腰没有一起起来。<br><br>你觉得自己确实需要锻炼。<br>先从公司附近的健身房开始吧。<br><br>销售说年卡平均下来每天不到三块钱。<br>你一口气办了年卡。",
        "办公楼电梯临时检修。<br>爬到六楼时，你开始重新评估这份工作。<br><br>你觉得自己确实需要锻炼。<br>先从公司附近的健身房开始吧。<br><br>销售说坚持一年肯定能看到变化。<br>你一口气办了年卡。",
    },
    student = {
        "学校突然通知更换宿舍。<br>你抱着一箱书走了半层楼，手臂便开始发抖。<br><br>你觉得自己确实需要锻炼。<br>先从学校附近的健身房开始吧。<br><br>销售承诺三个月后搬宿舍不求人。<br>你一口气办了年卡。",
        "宿舍到食堂只有五百米，但你已经连续七天点外卖。<br><br>你觉得自己确实需要锻炼。<br>先从校门口的健身房开始吧。<br><br>销售说办卡还送一次体测。<br>你一口气办了年卡。",
    },
    medical_worker = {
        "你每天提醒患者规律作息、适度运动。<br>轮到自己时，午饭在下午四点，睡眠被切成三段。<br><br>你觉得自己确实需要锻炼。<br>先从医院附近的健身房开始吧。<br><br>销售说医护人员办卡有专属优惠。<br>你一口气办了年卡。",
        "凌晨三点，你经过值班室的镜子。里面的人看起来很需要一次全面检查。<br><br>你觉得自己确实需要锻炼。<br>先从下班路上的健身房开始吧。<br><br>销售说这里二十四小时营业。<br>你一口气办了年卡。",
    },
    high_pressure_professional = {
        "你不能对客户、领导或同事发火。没能发出去的情绪最终全部存进了肩颈。<br><br>你觉得自己确实需要锻炼。<br>先从办公楼附近的健身房开始吧。<br><br>销售说运动是最健康的压力出口。<br>你一口气办了年卡。",
        "出差时，你两次没能把行李箱放上行李架，最后由一位六十多岁的乘客完成。<br><br>你觉得自己确实需要锻炼。<br>先从家附近的健身房开始吧。<br><br>销售说力量训练能快速改善生活质量。<br>你一口气办了年卡。",
    },
    family_caregiver = {
        "你抱起孩子时，腰里响了一声。孩子很开心，以为这是新的游戏音效。<br><br>你觉得自己确实需要锻炼。<br>先从小区附近的健身房开始吧。<br><br>销售说练好力量以后抱孩子会轻松很多。<br>你一口气办了年卡。",
        "家里终于同意每周给你留出一小时。只要房门没有反锁，就会有人问你现在有没有空。<br><br>你觉得自己确实需要锻炼。<br>先从附近的健身房开始吧。<br><br>销售说年卡会员每天都可以来。<br>你一口气办了年卡。",
    },
    freelancer = {
        "外卖员第四次问还是放门口吗。你点头以后才意识到自己已经三天没有真正走出房间。<br><br>你觉得自己确实需要锻炼。<br>先从楼下的健身房开始吧。<br><br>销售说自由职业时间灵活，最容易坚持。<br>你一口气办了年卡。",
        "你从书桌转移到沙发，最后在床上完成所有工作。人生半径不到两米。<br><br>你觉得自己确实需要锻炼。<br>先从步行五分钟的健身房开始吧。<br><br>销售说办年卡能逼自己多出门。<br>你一口气办了年卡。",
    },
}

function RegistrationData.FindIdentity(value)
    for _, identity in ipairs(RegistrationData.Identities) do if identity.value == value then return identity end end
end

function RegistrationData.BuildProfile(identityId, specializationId, reasonIndex, gender)
    local base = RegistrationData.BaseStats[identityId]
    if not base then return nil end
    local adjustment = RegistrationData.SpecializationAdjustments[specializationId] or {}
    local function clamp(value) return math.max(0, math.min(100, value)) end
    local health = clamp(base.health + (adjustment.health or 0))
    local energy = clamp(base.energy + (adjustment.energy or 0))
    local stress = clamp(base.stress + (adjustment.stress or 0))
    local reasons = RegistrationData.EntryReasons[identityId]
    local bodyTypes = {
        office_worker = "泡芙人", student = gender == "male" and "薄肌小帅" or "薄肌小美",
        medical_worker = "松软人类", high_pressure_professional = gender == "male" and "藏肚小帅" or "藏肚小美",
        family_caregiver = "松软人类", freelancer = "泡芙人",
    }
    return {
        health = health, energy = energy, stress = stress,
        bodyTags = base.tags,
        bodyType = bodyTypes[identityId] or "松软人类",
        strength = health < 60 and "拎水需要换手" or "勉强能扛",
        endurance = energy < 45 and "两层楼后开始谈判" or "三分钟电量",
        entryReason = reasons[((reasonIndex or 1) - 1) % #reasons + 1],
    }
end

return RegistrationData
