local OccupationalConditionData = {}

OccupationalConditionData.ReliefThresholds = {
    [1] = 4,
    [2] = 5,
    [3] = 6,
    [4] = 7,
}

OccupationalConditionData.AggravationThreshold = 3

OccupationalConditionData.Configs = {
    student = {
        occupation = "student",
        conditionId = "student_neck_stiffness",
        conditionName = "低头型颈肩僵硬",
        remarks = { "熬夜高发", "久坐读写" },
        summary = "低头、伏案和刷手机留下的颈肩问题",
        description = "长期低头、伏案和刷手机留下的颈肩问题。",
        helpfulSummary = "背部训练、肩胛稳定、颈肩活动、规律睡眠。",
        harmfulSummary = "熬夜、考试周、连续久坐、疲劳时训练上肢。",
        helpfulTags = { "UPPER_BACK", "SCAPULAR_STABILITY", "NECK_MOBILITY", "SLEEP_REGULARITY", "BREAK_LONG_SITTING" },
        harmfulTags = { "SLEEP_DISRUPTION", "EXAM_WEEK", "LONG_SITTING", "TRAIN_WHILE_EXHAUSTED", "UPPER_BODY_OVERLOAD" },
        relatedBodyParts = { "shoulder" },
    },
    office_worker = {
        occupation = "office_worker",
        conditionId = "office_cervical_curve",
        conditionName = "颈部曲度变直",
        remarks = { "久坐工作", "下班仍在线" },
        summary = "伏案和固定姿势留下的颈部问题",
        description = "长时间伏案、使用电脑和固定姿势留下的颈部问题。",
        helpfulSummary = "划船类训练、后束训练、肩胛稳定、颈肩活动。",
        harmfulSummary = "连续加班、长时间伏案、高压力、疲劳时推举。",
        helpfulTags = { "UPPER_BACK", "SCAPULAR_STABILITY", "NECK_MOBILITY", "BREAK_LONG_SITTING" },
        harmfulTags = { "OVERTIME", "LONG_SITTING", "HIGH_STRESS_WORK", "TRAIN_WHILE_EXHAUSTED", "UPPER_BODY_OVERLOAD" },
        relatedBodyParts = { "shoulder", "wrist" },
    },
    public_institution = {
        occupation = "public_institution",
        conditionId = "public_lower_back_strain",
        conditionName = "固定姿势腰背劳损",
        remarks = { "岗位稳定", "身体先僵" },
        summary = "固定坐姿或站姿留下的腰背问题",
        description = "长期保持固定坐姿或站姿形成的腰背慢性不适。",
        helpfulSummary = "步行、核心稳定、臀腿训练、髋部活动。",
        harmfulSummary = "久坐、久站、连续开会、疲劳时大重量训练。",
        helpfulTags = { "WALKING", "CORE_STABILITY", "GLUTE_STRENGTH", "HIP_MOBILITY", "BREAK_LONG_SITTING" },
        harmfulTags = { "LONG_SITTING", "LONG_STANDING", "OVERTIME", "TRAIN_WHILE_EXHAUSTED", "HEAVY_LOAD" },
        relatedBodyParts = { "waist" },
    },
    platform_worker = {
        occupation = "platform_worker",
        conditionId = "platform_knee_ankle_strain",
        conditionName = "膝踝慢性劳损",
        remarks = { "工作即有氧", "下肢持续在线" },
        summary = "骑行、步行和爬楼留下的膝踝问题",
        description = "长期骑行、步行、爬楼和奔波造成的膝踝重复性劳损。",
        helpfulSummary = "低冲击有氧、游泳、膝关节稳定、臀腿力量。",
        harmfulSummary = "长时间奔波、跳跃训练、腿部过量、恢复不足。",
        helpfulTags = { "LOW_IMPACT_CARDIO", "SWIMMING", "KNEE_STABILITY", "GLUTE_STRENGTH", "LOW_INTENSITY_RECOVERY" },
        harmfulTags = { "LONG_TRAVEL", "HIGH_IMPACT", "LEG_OVERLOAD", "RECOVERY_SHORTAGE", "TRAIN_WHILE_EXHAUSTED" },
        relatedBodyParts = { "knee" },
    },
    family_caregiver = {
        occupation = "family_caregiver",
        conditionId = "caregiver_lumbosacral_strain",
        conditionName = "抱举型腰背劳损",
        remarks = { "全天待命", "睡眠易碎" },
        summary = "抱举、弯腰和睡眠不足留下的腰骶问题",
        description = "频繁抱举、弯腰、搬运和睡眠不足导致的腰骶部劳损。",
        helpfulSummary = "核心稳定、臀腿训练、正确搬举、步行、完整睡眠。",
        harmfulSummary = "反复弯腰抱举、单侧抱持、睡眠不足、突然加重。",
        helpfulTags = { "CORE_STABILITY", "GLUTE_STRENGTH", "WALKING", "LOW_INTENSITY_RECOVERY", "SLEEP_REGULARITY" },
        harmfulTags = { "REPEATED_LIFTING", "ASYMMETRIC_CARRY", "SLEEP_DISRUPTION", "TRAIN_WHILE_EXHAUSTED", "HEAVY_LOAD" },
        relatedBodyParts = { "waist" },
    },
    freelancer = {
        occupation = "freelancer",
        conditionId = "freelancer_circadian_drift",
        conditionName = "生物钟漂移",
        remarks = { "工位随机生成", "作息自由失控" },
        summary = "昼夜颠倒和生活边界模糊留下的作息问题",
        description = "工作时间不固定、昼夜颠倒和生活边界模糊造成的作息问题。",
        helpfulSummary = "固定训练时间、规律睡眠、白天活动、户外活动。",
        harmfulSummary = "熬夜赶工、昼夜颠倒、深夜训练、长期不出门。",
        helpfulTags = { "FIXED_TRAINING_TIME", "SLEEP_REGULARITY", "DAYTIME_ACTIVITY", "OUTDOOR_ACTIVITY", "WALKING" },
        harmfulTags = { "OVERTIME", "SLEEP_DISRUPTION", "LATE_HIGH_INTENSITY", "LONG_SITTING", "STAY_INDOORS" },
        relatedBodyParts = {},
    },
}

function OccupationalConditionData.Get(occupation)
    local aliases = {
        public_sector_worker = "public_institution",
        full_time_caregiver = "family_caregiver",
    }
    return OccupationalConditionData.Configs[aliases[occupation] or occupation]
        or OccupationalConditionData.Configs.student
end

return OccupationalConditionData
