local UnifiedState = require("core.UnifiedState")

local BodyImpressions = {}

local BUFFER = 3

local DESCRIPTIONS = {
    ["皮包骨"] = "整体脂肪和肌肉都不多，身体保持了非常精简的配置。",
    ["泡芙人"] = "穿衣看着偏瘦，身体内部仍保留了一些松软内容。",
    ["藏肚小美"] = "穿衣服显瘦，腹部对此持有不同意见。",
    ["藏肚小帅"] = "穿衣服显瘦，腹部对此持有不同意见。",
    ["藏肚人类"] = "肌肉量不高，整体体型不算厚重，但腹部更容易储存脂肪。",
    ["松软人类"] = "整体体型普通，肌肉支撑暂时处于试用阶段。",
    ["肉弹"] = "身体视觉体积较大，脂肪和惯性都比较充足。",
    ["薄肌小美"] = "看起来轻盈，但已经有了一点训练痕迹。",
    ["薄肌小帅"] = "看起来轻盈，但已经有了一点训练痕迹。",
    ["薄肌人类"] = "体型偏轻，已经有少量训练痕迹，但肌肉围度仍然有限。",
    ["练过一点"] = "训练痕迹已经出现，但暂时没有申请成为主角。",
    ["厚实选手"] = "体格和训练痕迹正在共同占用画面。",
    ["钢筋身板"] = "身体不算宽，内部结构已经明显加固。",
    ["坦克"] = "力量与体格达成了稳定合作。",
    ["重装坦克"] = "身体宽厚，移动时自带重量说明。",
    ["人体雕像"] = "肌肉轮廓清晰得像是已经完成了展览审批。",
    ["巨兽肉身"] = "高肌肉与一定储备共同构成了大型存在。",
    ["山岳"] = "身体已经不再参与普通体型分类。",
    ["手无缚鸡"] = "日常重量仍有机会获得心理优势。",
    ["勉强能扛"] = "能搬，但搬完以后会记住这件事。",
    ["有点东西"] = "日常搬搬抬抬不成问题。",
    ["大力出奇迹"] = "多数重量已经需要重新评估对你的态度。",
    ["三分钟电量"] = "能动，但续航还没有跟上。",
    ["普通续航"] = "可以完成普通活动，不保证额外加班。",
    ["越练越来劲"] = "活动开始以后，身体通常愿意继续。",
    ["永动机"] = "体力似乎没有认真阅读下班时间。",
    ["正常恢复"] = "累了需要休息，疾病抵抗力处于普通水平。",
    ["一碰就碎"] = "身体当前不适合承担连续消耗，感染更容易发生和持续。",
    ["回血缓慢"] = "休息有效，只是审批过程较长，感染也更容易拖延。",
    ["睡醒又行了"] = "多数消耗可以通过一次像样的休息处理，疾病抵抗力较强。",
    ["满血怪物"] = "恢复速度让昨日疲劳缺乏证据，感冒概率更低且通常恢复更快。",
    ["巨兽"] = "重量在你面前逐渐失去了尊严。",
    ["弱不禁风"] = "稍微活动一下，身体就开始申请下班。",
}

local function Clamp(value)
    return math.max(0, math.min(100, value))
end

local function Gender(state)
    return state.gender or "female"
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

local function RecordReaction(state, previous, current, scores)
    if not previous then return end
    local candidates = {}
    local function Add(dimension, previousTitle, currentTitle, previousIndex, currentIndex)
        if not previousTitle or previousTitle == currentTitle then return end
        local magnitude = math.abs((currentIndex or 0) - (previousIndex or 0))
        table.insert(candidates, {
            dimension = dimension,
            previousTitle = previousTitle,
            currentTitle = currentTitle,
            direction = (currentIndex or 0) >= (previousIndex or 0) and "up" or "down",
            magnitude = math.max(1, magnitude),
        })
    end
    local previousScores = previous.scores or previous.labelScores or scores
    if previous.bodyType ~= current.bodyType then
        local oldVolume = (previousScores.muscleScore or 0) + (previousScores.fatScore or 0)
            + (previousScores.bodySizeScore or 0)
        local newVolume = (scores.muscleScore or 0) + (scores.fatScore or 0)
            + (scores.bodySizeScore or 0)
        local scoreDelta = newVolume - oldVolume
        table.insert(candidates, {
            dimension = "bodyType",
            previousTitle = previous.bodyType,
            currentTitle = current.bodyType,
            direction = scoreDelta >= 0 and "up" or "down",
            magnitude = math.max(1, math.floor(math.abs(scoreDelta) / 20 + 0.5)),
        })
    end
    Add("strength", previous.strength, current.strength,
        previous.strengthIndex, current.strengthIndex)
    Add("endurance", previous.endurance, current.endurance,
        previous.enduranceIndex, current.enduranceIndex)
    Add("recovery", previous.recovery, current.recovery,
        previous.recoveryIndex, current.recoveryIndex)
    if #candidates == 0 then return end
    local priority = { bodyType = 4, strength = 3, endurance = 2, recovery = 1 }
    table.sort(candidates, function(a, b)
        if a.magnitude ~= b.magnitude then return a.magnitude > b.magnitude end
        return priority[a.dimension] > priority[b.dimension]
    end)
    local selected = candidates[1]
    local changedMonth = state.time and (state.time.absoluteMonth or state.time.month) or 1
    local existing = state.pendingBodyReaction
    if existing and existing.changedMonth == changedMonth
        and (existing.magnitude or 0) > selected.magnitude then return end
    state.pendingBodyReaction = {
        dimension = selected.dimension,
        previousTitle = selected.previousTitle,
        currentTitle = selected.currentTitle,
        direction = selected.direction,
        changedMonth = changedMonth,
        eligibleMonth = changedMonth + 1,
        magnitude = selected.magnitude,
    }
end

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

local function BodyTypeLabel(scores, gender)
    local muscle = Clamp(scores.muscleScore)
    local fat = Clamp(scores.fatScore)
    local size = Clamp(scores.bodySizeScore)
    local belly = Clamp(scores.bellyFatScore)
    if muscle < 30 then
        if size < 35 and fat < 30 then return "皮包骨" end
        if size < 65 and fat >= 35 and belly >= 60 then
            if gender == "female" then return "藏肚小美" end
            if gender == "male" then return "藏肚小帅" end
            return "藏肚人类"
        end
        if size < 35 and fat >= 30 then return "泡芙人" end
        if size < 65 then return "松软人类" end
        return "肉弹"
    end
    if muscle < 50 then
        if size < 35 and fat < 45 then
            if gender == "female" then return "薄肌小美" end
            if gender == "male" then return "薄肌小帅" end
            return "薄肌人类"
        end
        if size < 65 then return "练过一点" end
        return "厚实选手"
    end
    if muscle < 75 then
        if size < 35 then return "钢筋身板" end
        if size < 70 then return "坦克" end
        return "重装坦克"
    end
    if fat < 30 then return "人体雕像" end
    if size < 70 then return "巨兽肉身" end
    return "山岳"
end

function BodyImpressions.ClampScore(value)
    return Clamp(value)
end

function BodyImpressions.GetBodyTypeLabel(scores, gender)
    return BodyTypeLabel(scores, gender or "female")
end

function BodyImpressions.CalculateScores(state)
    local live, stats = UnifiedState.Ensure(state)
    local previous = state.bodyShapeScores or {}
    local muscleScore = Clamp((stats.muscleMass - 18) * 3)
    local fatScore = Clamp(stats.bodyFat * 2)
    local bodySizeScore = Clamp((stats.weight - 45) * 2)
    local bellyFatScore = previous.bellyFatScore or Clamp(fatScore + 6)
    local ledger = state.currentLedger
    if ledger and ledger.bodyAttributeSnapshot then
        local previousFat = previous.fatScore or fatScore
        bellyFatScore = bellyFatScore + (fatScore - previousFat) * 0.7
        if ledger.facts and ledger.facts.LONG_SITTING then bellyFatScore = bellyFatScore + 2 end
        if ledger.facts and ledger.facts.IRREGULAR_MEALS then bellyFatScore = bellyFatScore + 2 end
        if ledger.facts and ledger.facts.CHOSE_REST then bellyFatScore = bellyFatScore - 1 end
    end
    state.bodyShapeScores = {
        muscleScore = muscleScore,
        fatScore = fatScore,
        bodySizeScore = bodySizeScore,
        bellyFatScore = Clamp(bellyFatScore),
    }
    return {
        muscleScore = muscleScore,
        fatScore = fatScore,
        bodySizeScore = bodySizeScore,
        bellyFatScore = Clamp(bellyFatScore),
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
    local bodyType = BodyTypeLabel(scores, Gender(state))
    local previousLabelScores = previous and (previous.labelScores or previous.scores)
    if previous and previousLabelScores and bodyType ~= previous.bodyType
        and math.abs(scores.muscleScore - previousLabelScores.muscleScore) < BUFFER
        and math.abs(scores.fatScore - previousLabelScores.fatScore) < BUFFER
        and math.abs(scores.bodySizeScore - (previousLabelScores.bodySizeScore or scores.bodySizeScore)) < BUFFER
        and math.abs(scores.bellyFatScore - (previousLabelScores.bellyFatScore or scores.bellyFatScore)) < BUFFER then
        bodyType = previous.bodyType
    end
    local labelScores = bodyType == (previous and previous.bodyType)
        and (previousLabelScores or scores)
        or scores

    local refreshed = {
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
    RecordReaction(state, previous, refreshed, scores)
    state.bodyImpressions = refreshed
    return state.bodyImpressions
end

function BodyImpressions.Get(state)
    return state.bodyImpressions or BodyImpressions.Refresh(state, true)
end

function BodyImpressions.Description(label)
    return DESCRIPTIONS[label] or "身体已完成本月描述，暂不提供进一步解释。"
end

return BodyImpressions
