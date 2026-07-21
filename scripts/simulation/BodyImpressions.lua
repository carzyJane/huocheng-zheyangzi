local UnifiedState = require("core.UnifiedState")

local BodyImpressions = {}

local BUFFER = 3

local DESCRIPTIONS = {
    ["肌肉战神"] = "训练痕迹已经不再试图保持低调。",
    ["厚实猛女"] = "体格很有分量，力量感也没有缺席。",
    ["厚实猛男"] = "体格很有分量，力量感也没有缺席。",
    ["结实小美"] = "身体轮廓已经开始认真对待训练。",
    ["结实小帅"] = "身体轮廓已经开始认真对待训练。",
    ["圆润小美"] = "身体保留了较充足的生活储备。",
    ["圆润小帅"] = "身体保留了较充足的生活储备。",
    ["薄肌小美"] = "看起来轻盈，但已经有了一点训练痕迹。",
    ["薄肌小帅"] = "看起来轻盈，但已经有了一点训练痕迹。",
    ["清瘦小美"] = "身体保持轻量，训练痕迹仍在办理入住。",
    ["清瘦小帅"] = "身体保持轻量，训练痕迹仍在办理入住。",
    ["手无缚鸡"] = "日常重量仍有机会获得心理优势。",
    ["勉强能扛"] = "能搬，但搬完以后会记住这件事。",
    ["有点东西"] = "日常搬搬抬抬不成问题。",
    ["大力出奇迹"] = "多数重量已经需要重新评估对你的态度。",
    ["三分钟电量"] = "能动，但续航还没有跟上。",
    ["普通续航"] = "可以完成普通活动，不保证额外加班。",
    ["越练越来劲"] = "活动开始以后，身体通常愿意继续。",
    ["永动机"] = "体力似乎没有认真阅读下班时间。",
    ["正常恢复"] = "累了需要休息，但通常不会趴太久。",
    ["一碰就碎"] = "身体当前不适合承担连续消耗。",
    ["回血缓慢"] = "休息有效，只是审批过程比较长。",
    ["睡醒又行了"] = "多数消耗可以通过一次像样的休息处理。",
    ["满血怪物"] = "恢复速度让昨日疲劳显得缺乏证据。",
    ["巨兽"] = "重量在你面前逐渐失去了尊严。",
    ["弱不禁风"] = "稍微活动一下，身体就开始申请下班。",
}

local function Clamp(value)
    return math.max(0, math.min(100, value))
end

local function Gender(state)
    return state.gender or state.playerGender or (state.identity and state.identity.gender) or "female"
end

local function StrengthIndex(score)
    if score < 20 then return 1 end
    if score < 40 then return 2 end
    if score < 60 then return 3 end
    if score < 80 then return 4 end
    return 5
end

local STRENGTH_LABELS = { "手无缚鸡", "勉强能扛", "有点东西", "大力出奇迹", "巨兽" }
local ENDURANCE_LABELS = { "弱不禁风", "三分钟电量", "普通续航", "越练越来劲", "永动机" }
local RECOVERY_LABELS = { "一碰就碎", "回血缓慢", "正常恢复", "睡醒又行了", "满血怪物" }

local function BufferedIndex(score, previousIndex)
    local target = StrengthIndex(score)
    if not previousIndex or target == previousIndex then return target end
    if target > previousIndex then
        local boundary = previousIndex * 20
        return score >= boundary + BUFFER and target or previousIndex
    end
    local boundary = (previousIndex - 1) * 20
    return score < boundary - BUFFER and target or previousIndex
end

local function BodyTypeLabel(muscleScore, fatScore, gender)
    if muscleScore >= 85 and fatScore < 65 then return "肌肉战神" end
    if muscleScore >= 60 and fatScore >= 60 then return gender == "female" and "厚实猛女" or "厚实猛男" end
    if muscleScore >= 60 then return gender == "female" and "结实小美" or "结实小帅" end
    if fatScore >= 55 then return gender == "female" and "圆润小美" or "圆润小帅" end
    if muscleScore >= 30 then return gender == "female" and "薄肌小美" or "薄肌小帅" end
    return gender == "female" and "清瘦小美" or "清瘦小帅"
end

function BodyImpressions.CalculateScores(state)
    local live, stats = UnifiedState.Ensure(state)
    return {
        muscleScore = Clamp(stats.muscleMass * 2),
        fatScore = Clamp(stats.bodyFat * 2),
        strengthScore = Clamp(stats.strength * 4),
        enduranceScore = Clamp(stats.endurance),
        recoveryScore = math.floor(Clamp(
            live.health * 0.45 + live.energy * 0.4 + (100 - live.stress) * 0.15
        ) + 0.5),
    }
end

function BodyImpressions.Refresh(state, force)
    local scores = BodyImpressions.CalculateScores(state)
    local previous = state.bodyImpressions
    local monthKey = string.format("year%02d-month%02d", state.time.year, state.time.month)
    if previous and previous.monthKey == monthKey and not force then return previous end

    local strengthIndex = BufferedIndex(scores.strengthScore, previous and previous.strengthIndex)
    local enduranceIndex = BufferedIndex(scores.enduranceScore, previous and previous.enduranceIndex)
    local recoveryIndex = BufferedIndex(scores.recoveryScore, previous and previous.recoveryIndex)
    local bodyType = BodyTypeLabel(scores.muscleScore, scores.fatScore, Gender(state))
    local previousLabelScores = previous and (previous.labelScores or previous.scores)
    if previous and bodyType ~= previous.bodyType
        and math.abs(scores.muscleScore - previousLabelScores.muscleScore) < BUFFER
        and math.abs(scores.fatScore - previousLabelScores.fatScore) < BUFFER then
        bodyType = previous.bodyType
    end
    local labelScores = bodyType == (previous and previous.bodyType)
        and (previousLabelScores or scores)
        or scores

    state.bodyImpressions = {
        monthKey = monthKey,
        scores = scores,
        labelScores = labelScores,
        strengthIndex = strengthIndex,
        enduranceIndex = enduranceIndex,
        recoveryIndex = recoveryIndex,
        bodyType = bodyType,
        strength = STRENGTH_LABELS[strengthIndex],
        endurance = ENDURANCE_LABELS[enduranceIndex],
        recovery = RECOVERY_LABELS[recoveryIndex],
    }
    return state.bodyImpressions
end

function BodyImpressions.Get(state)
    return state.bodyImpressions or BodyImpressions.Refresh(state, true)
end

function BodyImpressions.Description(label)
    return DESCRIPTIONS[label] or "身体已完成本月描述，暂不提供进一步解释。"
end

return BodyImpressions
