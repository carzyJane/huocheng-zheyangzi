local SmallBodyAccidentData = {}

local function Choice(id, text, options)
    options = options or {}
    return {
        id = id,
        text = text,
        cost = options.cost,
        effects = options.effects or {},
        resultText = options.resultText,
        anomalyAdjustment = options.anomalyAdjustment,
        lowEnergyAnomalyAdjustment = options.lowEnergyAnomalyAdjustment,
        lowEnergyThreshold = options.lowEnergyThreshold,
        requiresItemCharge = options.requiresItemCharge,
        consumesItemCharge = options.consumesItemCharge,
        restrictsTargetHighConsumption = options.restrictsTargetHighConsumption,
        trainingGrowthModifier = options.trainingGrowthModifier,
        consequenceHint = options.consequenceHint,
        createsDentalDiscomfort = options.createsDentalDiscomfort,
        treatsDentalImmediately = options.treatsDentalImmediately,
    }
end

local function Event(id, title, body, conditions, choices, weight)
    return {
        id = id,
        kind = "BODY_SMALL_ACCIDENT",
        category = "body",
        source = "body",
        handlingPriority = "normal",
        bodyEventType = "SMALL_ACCIDENT",
        title = title,
        body = body,
        choices = choices,
        smallAccidentConditions = conditions,
        cooldownMonths = 4,
        accidentPoolCooldownMonths = 2,
        baseWeight = weight or 8,
    }
end

local KeepLevel = { target = "highest", levelDelta = 1, resetMonths = 2 }

SmallBodyAccidentData.Events = {
    Event("small_accident_bite", "咬到了", [[你一边吃东西，一边想着别的事情。

“咔。”

你停下来。

食物好像没有这么硬。]], {
        stressAtLeast = 65, activeIllness = true, minAnomalyLevel = 1,
        anyCondition = true, doesNotRequireAnomalyTarget = true, requiresNoDental = true,
    }, {
        Choice("bite_treat_now", "去医院看看", {
            cost = 300,
            treatsDentalImmediately = true,
            consequenceHint = "活钱 -300｜处理牙齿问题",
            resultText = { "医生处理了那颗牙。", "问题停在了还比较便宜的时候。" },
        }),
        Choice("bite_other_side", "先用另一边嚼", {
            createsDentalDiscomfort = true,
            consequenceHint = "获得【牙齿不适】｜不会自然恢复",
            resultText = { "你换到另一边继续吃。", "获得【牙齿不适】。它不会自然恢复。" },
        }),
    }, 6),

    Event("small_accident_last_plate", "最后一片", [[训练结束，你弯腰去收最后一片杠铃片。

身体突然有个地方没跟上。

手一松。

杠铃片砸在脚边。]], { minAnomalyLevel = 1, maxAnomalyLevel = 3, requiresGymOpportunity = true }, {
        Choice("last_plate_treat", "停下来处理", {
            cost = 150,
            consequenceHint = "活钱 -150｜当前最高异常不升级",
            resultText = { "你停下来处理了那处不适。", "活钱 -150。当前异常没有继续升级。" },
        }),
        Choice("last_plate_ice_pack", "有冰敷袋", {
            requiresItemCharge = "ice_pack", consumesItemCharge = "ice_pack",
            consequenceHint = "消耗冰敷袋 ×1｜免费处理",
            resultText = { "冰敷袋被用在了刚出事的位置。", "本次异常没有升级。" },
        }),
        Choice("last_plate_ignore", "问题不大", {
            anomalyAdjustment = KeepLevel,
            consequenceHint = "当前最高异常 +1级",
            resultText = { "杠铃片停了下来。原来的不适没有。" },
        }),
    }, 8),

    Event("small_accident_five_kg", "五公斤也是公斤", [[你单手拿着一片五公斤杠铃片往架子上放。

手上突然一软。

五公斤落在脚背上。

五公斤重新获得了重量。]], { requiresAnomaly = true, minAnomalyLevel = 1, maxAnomalyLevel = 3, energyBelow = 40,
        anyCondition = true, requiresGymOpportunity = true }, {
        Choice("five_kg_treat", "去处理", {
            cost = 120,
            consequenceHint = "活钱 -120｜当前最高异常不升级",
            resultText = { "你停止训练，处理了这次意外。", "活钱 -120。当前异常没有继续升级。" },
        }),
        Choice("five_kg_ice_pack", "有冰敷袋", {
            requiresItemCharge = "ice_pack", consumesItemCharge = "ice_pack",
            consequenceHint = "消耗冰敷袋 ×1｜免费处理",
            resultText = { "冰敷袋及时接管了现场。", "本次异常没有升级。" },
        }),
        Choice("five_kg_continue", "继续练", {
            anomalyAdjustment = KeepLevel,
            lowEnergyThreshold = 20,
            lowEnergyAnomalyAdjustment = { target = "highest", levelDelta = 2, resetMonths = 2 },
            consequenceHint = "当前最高异常 +1级｜精力低于20时 +2级",
            resultText = { "五公斤被放回架上。身体把这件事留了下来。" },
        }),
    }, 7),

    Event("small_accident_looking_down", "低头的时候", [[东西掉到地上。

你弯腰去捡。

身体某个位置突然一痛，你本能地缩了一下。

然后额头撞上了桌角。牙齿也跟着磕了一下。]],
        { minAnomalyLevel = 2, maxAnomalyLevel = 3 }, {
        Choice("looking_down_check", "去检查", {
            cost = 250,
            consequenceHint = "活钱 -250｜当前最高异常不升级",
            resultText = { "检查结果没有增加新的项目。", "活钱 -250。原来的异常没有升级。" },
        }),
        Choice("looking_down_rest", "休息一下", {
            restrictsTargetHighConsumption = true,
            trainingGrowthModifier = 0.7,
            consequenceHint = "本月相关高消耗行为受限",
            resultText = { "你停止继续折腾那个部位。", "本月相关高消耗行为受到限制。" },
        }),
        Choice("looking_down_ignore", "没那么严重", {
            anomalyAdjustment = KeepLevel,
            consequenceHint = "当前最高异常 +1级",
            resultText = { "为了避开桌角，你又牵动了原来不舒服的位置。" },
        }),
    }, 7),

    Event("small_accident_hold_steady", "拿稳了", [[你准备把一个有点重的东西挪开。

刚抬起来，身体突然发不上力。

东西掉了。

你为了躲它，动作又扭了一下。]],
        { requiresAnomaly = true, minAnomalyLevel = 1, maxAnomalyLevel = 3, energyBelow = 30, anyCondition = true }, {
        Choice("hold_steady_treat", "停下来处理", {
            cost = 180,
            consequenceHint = "活钱 -180｜当前最高异常不升级",
            resultText = { "你停下来处理了这次扭伤。", "活钱 -180。当前异常没有继续升级。" },
        }),
        Choice("hold_steady_stop", "今天别搬了", {
            effects = { { type = "STATE_DELTA", target = "liveState.energy", delta = 5 } },
            consequenceHint = "精力 +5",
            resultText = { "剩下的东西留在了原地。", "精力 +5。" },
        }),
        Choice("hold_steady_continue", "继续做自己的事", {
            anomalyAdjustment = KeepLevel,
            consequenceHint = "当前最高异常 +1级｜Lv.3将升至Lv.4",
            resultText = { "动作完成了。身体把代价记在了原来的位置。" },
        }),
    }, 7),

    Event("small_accident_almost", "差一点", [[下楼的时候，你踩空了一级。

人没摔。

但为了站稳，你整个人猛地拧了一下。

站稳以后，原来那个疼的地方更疼了。]],
        { minAnomalyLevel = 2, maxAnomalyLevel = 3 }, {
        Choice("almost_reduce_activity", "今天减少活动", {
            anomalyAdjustment = { target = "highest", monthsDelta = -1 },
            consequenceHint = "当前异常阶段恢复时间 -1个月",
            resultText = { "你减少了活动，让那个部位提前结束了一点值班。" },
        }),
        Choice("almost_treat", "去处理", {
            cost = 150,
            consequenceHint = "活钱 -150｜当前最高异常不升级",
            resultText = { "你去处理了那处突然加重的不适。", "活钱 -150。当前异常没有升级。" },
        }),
        Choice("almost_continue", "照常进行", {
            anomalyAdjustment = KeepLevel,
            consequenceHint = "当前最高异常 +1级｜Lv.3将升至Lv.4",
            resultText = { "你照常走完了后面的路。原来的位置没有照常。" },
        }),
    }, 8),
}

return SmallBodyAccidentData
