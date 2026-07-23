local RegistrationData = {}
local OccupationalConditionSystem = require("simulation.OccupationalConditionSystem")

RegistrationData.Genders = {
    { value = "male", label = "男性" },
    { value = "female", label = "女性" },
    { value = "nonbinary", label = "非二元" },
}

RegistrationData.RandomNames = {
    "小满", "阿遥", "林野", "陈默", "周周", "一凡",
    "麦麦", "南星", "可乐", "陆仁", "何必", "小迟",
}

function RegistrationData.RandomName()
    return RegistrationData.RandomNames[math.random(1, #RegistrationData.RandomNames)]
end

RegistrationData.Identities = {
    { value = "student", label = "学生", specializations = {
        { value = "high_school_student", label = "高中生" },
        { value = "undergraduate_student", label = "大学生" },
        { value = "graduate_student", label = "研究生" },
        { value = "phd_student", label = "博士生" },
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
    { value = "family_caregiver", label = "全职照护者", specializations = {} },
    { value = "freelancer", label = "自由职业者", specializations = {} },
}

RegistrationData.BaseStats = {
    office_worker = { health = 56, energy = 48, stress = 68 },
    student = { health = 75, energy = 89, stress = 32 },
    public_institution = { health = 61, energy = 48, stress = 64 },
    platform_worker = { health = 62, energy = 42, stress = 68 },
    family_caregiver = { health = 58, energy = 60, stress = 84 },
    freelancer = { health = 62, energy = 66, stress = 54 },
}

RegistrationData.SpecializationAdjustments = {
    high_school_student = { health = 3, energy = 5, stress = 8 },
    undergraduate_student = { health = 0, energy = 0, stress = 8 },
    graduate_student = { health = -2, energy = -7, stress = 16 },
    phd_student = { health = -4, energy = -10, stress = 20 },
    technical_role = { energy = -5, stress = 6 },
    administrative_role = { health = -2, energy = 1, stress = 3 },
    medical_care = { health = -3, energy = -9, stress = 12 },
    education_role = { energy = -5, stress = 7 },
    delivery_rider = { health = 4, energy = -6, stress = 6 },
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

RegistrationData.SpecializationEntryReasons = {
    high_school_student = {
        "体育课跑完八百米以后，你开始怀疑操场是否偷偷变长了。<br><br>你觉得自己确实需要锻炼。<br>先从学校附近的健身房开始吧。<br><br>销售说学生恢复快，完全没有提到早八和晚自习。<br>你一口气办了年卡。",
    },
    graduate_student = {
        "实验再次失败。你搬仪器时发现，数据和手臂都不愿意配合。<br><br>你觉得自己确实需要锻炼。<br>先从实验室附近的健身房开始吧。<br><br>销售说训练至少会稳定复现。<br>你一口气办了年卡。",
    },
    technical_role = {
        "线上故障结束以后，你起身时腰也弹出了错误提示。<br><br>你觉得自己确实需要锻炼。<br>先从公司附近的健身房开始吧。<br><br>销售说身体不需要发版窗口。<br>你一口气办了年卡。",
    },
    administrative_role = {
        "办公楼电梯临时检修。爬到六楼时，你开始重新评估这份工作。<br><br>你觉得自己确实需要锻炼。<br>先从公司附近的健身房开始吧。<br><br>销售说年卡不需要盖章。<br>你一口气办了年卡。",
    },
    medical_care = {
        "一整天的交班、久站和值班结束后，你发现腿还在工作，灵魂已经下班。<br><br>你觉得自己确实需要锻炼。<br>先从医院附近的健身房开始吧。<br><br>销售说会员时间比排班表稳定。<br>你一口气办了年卡。",
    },
    education_role = {
        "你批完最后一摞作业，桌面看起来比刚才更多。肩背对此发表了负面评价。<br><br>你觉得自己确实需要锻炼。<br>先从学校附近的健身房开始吧。<br><br>销售保证这里没有家长群。<br>你一口气办了年卡。",
    },
    delivery_rider = {
        "你爬完十八楼，把外卖交到顾客手里。对方说辛苦了，然后建议你多锻炼。<br><br>这项建议虽然多余，但并非完全错误。<br>先从常跑区域附近的健身房开始吧。<br><br>销售说器械不会催你超时。<br>你一口气办了年卡。",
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
    local reasons = RegistrationData.SpecializationEntryReasons[specializationId]
        or RegistrationData.EntryReasons[identityId]
    local entryReason = reasons[((reasonIndex or 1) - 1) % #reasons + 1]
    local slimTrainedLabel = gender == "female" and "薄肌小美"
        or (gender == "male" and "薄肌小帅" or "薄肌人类")
    local bodyTypes = {
        office_worker = "泡芙人", student = slimTrainedLabel,
        public_institution = "松软人类", platform_worker = slimTrainedLabel,
        family_caregiver = "松软人类", freelancer = "泡芙人",
    }
    local condition = OccupationalConditionSystem.Create(identityId)
    local conditionConfig = OccupationalConditionSystem.Config({
        identity = { category = identityId }, occupationalCondition = condition,
    })
    return {
        health = health, energy = energy, stress = stress,
        occupationalCondition = condition,
        occupationalConditionSummary = conditionConfig.summary,
        occupationRemarks = { conditionConfig.remarks[1], conditionConfig.remarks[2] },
        bodyTags = {
            OccupationalConditionSystem.Label(condition),
            conditionConfig.remarks[1],
            conditionConfig.remarks[2],
        },
        bodyType = bodyTypes[identityId] or "松软人类",
        strength = health < 60 and "拎水需要换手" or "勉强能扛",
        endurance = energy < 45 and "两层楼后开始谈判" or "三分钟电量",
        entryReason = entryReason,
    }
end

return RegistrationData
