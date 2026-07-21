local RareTalentData = {}

RareTalentData.MaxFreeDraws = 10

RareTalentData.Items = {
    {
        id = "muscle_local_cache", name = "肌肉有本地缓存", rarity = "普通稀有", weight = 9,
        description = "荒废不会让肌肉失忆，它只是暂时把你移进了回收站。",
        effect = "连续至少一个月未训练后，回归训练的前两次成长提高 40%，每次少消耗 3 精力。",
    },
    {
        id = "ancestral_durability", name = "祖传耐造", rarity = "普通稀有", weight = 9,
        description = "身体偶尔发出异响，但售后年限明显长于说明书。",
        effect = "身体异常触发概率降低 25%；已有异常持续时间减少 1 个月，最低仍持续 1 个月。",
    },
    {
        id = "sleep_fast_charge", name = "睡眠支持快充", rarity = "普通稀有", weight = 9,
        description = "只要真的去睡，身体愿意暂时停止追究你的历史责任。",
        effect = "每月第一次选择休息、早睡或放空时，额外恢复 6 精力并降低 3 压力。",
    },
    {
        id = "lowest_stat_patch", name = "最差项自动补丁", rarity = "普通稀有", weight = 9,
        description = "身体发现短板以后，会在无人批准的情况下自行施工。",
        effect = "每次有效训练后，当前最低的身体能力额外获得 1 点成长。",
    },
    {
        id = "cortisol_firewall", name = "皮质醇防火墙", rarity = "普通稀有", weight = 9,
        description = "压力仍然可以访问你，但需要先通过一道很不耐烦的验证。",
        effect = "每月第一次增加压力时，压力增量减少 5；不足 5 点时直接抵消。",
    },
    {
        id = "corporate_soundproofing", name = "社畜隔音棉", rarity = "普通稀有", weight = 9,
        description = "工作还在叫你，声音听起来已经像隔壁装修。",
        effect = "工作或学业事件的压力增加降低 30%；正面职业事件额外恢复 3 精力。",
    },
    {
        id = "social_autopilot", name = "人情世故自动驾驶", rarity = "普通稀有", weight = 9,
        description = "你不一定擅长社交，但系统愿意替你完成一次基本寒暄。",
        effect = "每月第一次主动与 NPC 互动不消耗精力，关系增长提高 20%。",
    },
    {
        id = "hot_meal_at_home", name = "家里总有口热饭", rarity = "普通稀有", weight = 9,
        description = "生活未必理解你，但偶尔会记得给你留一口。",
        effect = "存在家庭陪伴时，家庭事件负面数值降低 25%；否则首次独处选择额外恢复 5 精力。",
    },
    {
        id = "misfortune_aftercare", name = "厄运售后服务", rarity = "高级稀有", weight = 8,
        description = "坏事照常发生，只是这次附赠了一张勉强有效的保修单。",
        effect = "每年第一次纯负面随机事件的负面数值减半，并且不会新增身体异常。",
    },
    {
        id = "two_secret_hours", name = "一天偷偷多出两小时", rarity = "高级稀有", weight = 8,
        description = "时间管理没有改善，时间本人决定偷偷加班。",
        effect = "每 3 个月可额外处理一次训练、生活或社交小事，精力消耗最多为 3。",
    },
    {
        id = "life_allows_undo", name = "人生允许撤回", rarity = "传奇稀有", weight = 6,
        description = "宇宙极不情愿地承认，有些按钮确实应该允许再按一次。",
        effect = "每年可在看到一次选项结果后返回重选；第二次结果必须接受。",
    },
    {
        id = "emergency_body_battery", name = "身体自带紧急电源", rarity = "传奇稀有", weight = 6,
        description = "身体在最深处藏了一块电池，并拒绝说明生产日期。",
        effect = "每局首次健康低于 15 时恢复至 30，并清除一个等级最低的身体异常。",
    },
}

function RareTalentData.Draw(randomValue)
    local roll = randomValue or math.random(1, 100)
    local cursor = 0
    for _, talent in ipairs(RareTalentData.Items) do
        cursor = cursor + talent.weight
        if roll <= cursor then return talent end
    end
    return RareTalentData.Items[#RareTalentData.Items]
end

function RareTalentData.Copy(talent)
    if not talent then return nil end
    return {
        id = talent.id,
        name = talent.name,
        rarity = talent.rarity,
        description = talent.description,
        effect = talent.effect,
    }
end

return RareTalentData
