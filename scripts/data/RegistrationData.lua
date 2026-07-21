local LifeBackgroundData = require("data.LifeBackgroundData")

local RegistrationData = {}

RegistrationData.Genders = {
    { value = "male", label = "男性" },
    { value = "female", label = "女性" },
    { value = "nonbinary", label = "非二元" },
}

RegistrationData.Identities = {
    { value = "student", label = "学生", specializations = {
        { value = "high_school_student", label = "高中生" },
        { value = "graduate_student", label = "研究生 / 博士生" },
    } },
    { value = "office_worker", label = "办公室职员", specializations = {
        { value = "technical_role", label = "技术岗位" },
        { value = "administrative_role", label = "行政岗位" },
    } },
    { value = "public_institution", label = "公共机构从业者", specializations = {
        { value = "medical_care", label = "医疗护理" },
        { value = "education_role", label = "教育岗位" },
    } },
    { value = "platform_worker", label = "平台劳动者", specializations = {
        { value = "delivery_rider", label = "外卖骑手" },
    } },
    { value = "family_caregiver", label = "全职照护者", specializations = {
        { value = "young_child_caregiver", label = "照护年幼子女" },
    } },
    { value = "freelancer", label = "自由职业者", specializations = {} },
}

RegistrationData.BaseStats = {
    office_worker = { health = 55, energy = 45, stress = 65, tags = { "长期久坐", "腰背紧张", "活动量不足" } },
    student = { health = 65, energy = 55, stress = 50, tags = { "作息混乱", "体能普通", "饮食不稳定" } },
    public_institution = { health = 60, energy = 44, stress = 68, tags = { "安排密集", "休息不稳定", "恢复不足" } },
    platform_worker = { health = 58, energy = 42, stress = 72, tags = { "长时间在途", "饮食不规律", "下肢疲劳" } },
    family_caregiver = { health = 62, energy = 48, stress = 68, tags = { "腰背负担", "休息不足", "缺少个人时间" } },
    freelancer = { health = 60, energy = 55, stress = 55, tags = { "作息漂移", "活动范围过小", "状态波动" } },
}

RegistrationData.SpecializationAdjustments = {
    high_school_student = { energy = -2, stress = 3 },
    graduate_student = { energy = -4, stress = 6 },
    technical_role = { energy = -3, stress = 3 },
    administrative_role = { health = -2, stress = 2 },
    medical_care = { health = -1, energy = -5, stress = 5 },
    education_role = { energy = -3, stress = 3 },
    delivery_rider = { health = -2, energy = -4, stress = 4 },
    young_child_caregiver = { energy = -4, stress = 2 },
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
    public_institution = {
        "临时安排准确占用了原本的休息时间。你的日历对此没有提出异议，身体有。<br><br>你觉得自己确实需要锻炼。<br>先从单位附近的健身房开始吧。<br><br>销售说错峰时段通常很安静。<br>你一口气办了年卡。",
        "你完成了一整天的工作，直到起身时才发现肩背也参加了值班。<br><br>你觉得自己确实需要锻炼。<br>先从下班路上的健身房开始吧。<br><br>销售说年卡不受排班表影响。<br>你一口气办了年卡。",
    },
    platform_worker = {
        "平台提醒你注意休息。下一条消息提醒附近订单正在增加。<br><br>你觉得自己确实需要锻炼。<br>先从常跑区域附近的健身房开始吧。<br><br>销售说规律训练能让体力更稳定。<br>你一口气办了年卡。",
        "你爬完十八楼，把外卖交到顾客手里。对方说辛苦了，然后建议你多锻炼。<br><br>你觉得这项建议虽然多余，但并非完全错误。<br>先从家附近的健身房开始吧。<br><br>销售说骑手办卡也能错峰来。<br>你一口气办了年卡。",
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

function RegistrationData.BuildProfile(identityId, specializationId, reasonIndex, gender, lifeBackground)
    local base = RegistrationData.BaseStats[identityId]
    if not base then return nil end
    local adjustment = RegistrationData.SpecializationAdjustments[specializationId] or {}
    local function clamp(value) return math.max(0, math.min(100, value)) end
    local health = clamp(base.health + (adjustment.health or 0))
    local energy = clamp(base.energy + (adjustment.energy or 0))
    local stress = clamp(base.stress + (adjustment.stress or 0))
    local reasons = RegistrationData.EntryReasons[identityId]
    local specializationLabel = nil
    local identity = RegistrationData.FindIdentity(identityId)
    for _, specialization in ipairs(identity and identity.specializations or {}) do
        if specialization.value == specializationId then specializationLabel = specialization.label end
    end
    local entryReason = reasons[((reasonIndex or 1) - 1) % #reasons + 1]
    local lifeReasonLine = LifeBackgroundData.ReasonLine(specializationLabel, lifeBackground)
    if lifeReasonLine then
        entryReason = entryReason:gsub("<br><br>", "<br>" .. lifeReasonLine .. "<br><br>", 1)
    end
    local slimTrainedLabel = gender == "female" and "薄肌小美"
        or (gender == "male" and "薄肌小帅" or "薄肌人类")
    local bodyTypes = {
        office_worker = "泡芙人", student = slimTrainedLabel,
        public_institution = "松软人类", platform_worker = slimTrainedLabel,
        family_caregiver = "松软人类", freelancer = "泡芙人",
    }
    return {
        health = health, energy = energy, stress = stress,
        bodyTags = base.tags,
        bodyType = bodyTypes[identityId] or "松软人类",
        strength = health < 60 and "拎水需要换手" or "勉强能扛",
        endurance = energy < 45 and "两层楼后开始谈判" or "三分钟电量",
        entryReason = entryReason,
    }
end

return RegistrationData
