local TrainingProjectData = {}

TrainingProjectData.Version = 2
TrainingProjectData.DefaultProjectId = "restart_training"

TrainingProjectData.Projects = {
    restart_training = {
        id = "restart_training",
        title = "重新开始",
        durationMonths = 3,
        phaseTitles = {
            "先让一次发生",
            "根据结果调整",
            "决定怎样继续",
        },
        events = {
            [1] = {
                id = "training_goal_restart_1",
                title = "小目标 1/3 · 先让一次发生",
                body = "最近的训练计划总被生活挤掉。这个月不补旧账，只决定从哪里重新开始。",
                choices = {
                    {
                        id = "restart_1_small",
                        text = "只留一次最小训练",
                        consequenceHint = "本阶段目标：有效训练 1 次；压力 -2",
                        resultText = { "先把门槛降到一次。月底会按实际训练结果继续这条目标。" },
                        effects = {
                            { type = "ADD_FACT", value = "KEPT_SMALL_WINDOW" },
                            { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
                        },
                        trainingGrowthModifier = 1.05,
                        trainingProjectChoice = {
                            route = "SMALL",
                            progressBonus = 1,
                            targetEffectiveSessions = 1,
                        },
                    },
                    {
                        id = "restart_1_full",
                        text = "照原计划直接开始",
                        consequenceHint = "本月计划训练 +1；精力 -3",
                        resultText = { "你决定不缩小计划。月底会检验这次直接重启是否站得住。" },
                        effects = {
                            { type = "STATE_DELTA", target = "liveState.energy", delta = -3 },
                        },
                        trainingSessionDelta = 1,
                        trainingGrowthModifier = 1.08,
                        trainingProjectChoice = { route = "FULL", progressBonus = 0 },
                    },
                },
            },
            [2] = {
                variants = {
                    SMALL_MET = {
                        title = "小目标 2/3 · 一次真的发生了",
                        choices = {
                            {
                                id = "restart_2_stabilize",
                                text = "继续守住一次",
                                consequenceHint = "本阶段目标：有效训练 1 次；压力 -2",
                                resultText = { "你保留了上个月有效的低门槛。" },
                                effects = {
                                    { type = "ADD_FACT", value = "KEPT_SMALL_WINDOW" },
                                    { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
                                },
                                trainingGrowthModifier = 1.04,
                                trainingProjectChoice = {
                                    route = "STABLE", progressBonus = 2,
                                    targetEffectiveSessions = 1,
                                },
                            },
                            {
                                id = "restart_2_raise",
                                text = "在这一次上加一点量",
                                consequenceHint = "本月计划训练 +1；精力 -3",
                                resultText = { "因为上个月做到了，你把本月训练量向上推了一格。" },
                                effects = {
                                    { type = "STATE_DELTA", target = "liveState.energy", delta = -3 },
                                },
                                trainingSessionDelta = 1,
                                trainingGrowthModifier = 1.08,
                                trainingProjectChoice = { route = "RAISE", progressBonus = 1 },
                            },
                        },
                    },
                    SMALL_MISSED = {
                        title = "小目标 2/3 · 一次也被挤掉了",
                        choices = {
                            {
                                id = "restart_2_reduce",
                                text = "本月只安排一次",
                                consequenceHint = "本月到店计划固定为 1 次；压力 -2",
                                resultText = { "上个月没有发生，所以这次把计划压到唯一的一次。" },
                                effects = {
                                    { type = "ADD_FACT", value = "REDUCED_RESTART_TARGET" },
                                    { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
                                },
                                trainingDecision = { finalVisits = 1 },
                                trainingProjectChoice = {
                                    route = "REDUCE", progressBonus = 1,
                                    targetEffectiveSessions = 1,
                                },
                            },
                            {
                                id = "restart_2_retry",
                                text = "再按原计划试一次",
                                consequenceHint = "本月计划训练 +1；精力 -4",
                                resultText = { "你没有降低目标，决定再承受一次原计划的压力。" },
                                effects = {
                                    { type = "STATE_DELTA", target = "liveState.energy", delta = -4 },
                                },
                                trainingSessionDelta = 1,
                                trainingGrowthModifier = 1.08,
                                trainingProjectChoice = { route = "RETRY", progressBonus = 0 },
                            },
                        },
                    },
                    FULL_MET = {
                        title = "小目标 2/3 · 原计划撑住了",
                        choices = {
                            {
                                id = "restart_2_keep_full",
                                text = "保持这个强度",
                                consequenceHint = "本月计划训练 +1；精力 -4",
                                resultText = { "上个月撑住了，你决定继续维持原来的强度。" },
                                effects = {
                                    { type = "STATE_DELTA", target = "liveState.energy", delta = -4 },
                                },
                                trainingSessionDelta = 1,
                                trainingGrowthModifier = 1.08,
                                trainingProjectChoice = { route = "KEEP_FULL", progressBonus = 2 },
                            },
                            {
                                id = "restart_2_scale_down",
                                text = "趁成功把节奏放稳",
                                consequenceHint = "本阶段目标：有效训练 1 次；压力 -2",
                                resultText = { "你没有乘胜加码，而是把成功改成更容易重复的版本。" },
                                effects = {
                                    { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
                                },
                                trainingGrowthModifier = 1.05,
                                trainingProjectChoice = {
                                    route = "SCALE_DOWN", progressBonus = 2,
                                    targetEffectiveSessions = 1,
                                },
                            },
                        },
                    },
                    FULL_MISSED = {
                        title = "小目标 2/3 · 原计划又压垮了开始",
                        choices = {
                            {
                                id = "restart_2_accept_small",
                                text = "承认目标过大，只留一次",
                                consequenceHint = "本月到店计划固定为 1 次；压力 -3",
                                resultText = { "因为上个月没能启动，你把计划缩成一次。" },
                                effects = {
                                    { type = "ADD_FACT", value = "ACCEPTED_SMALL_RESTART" },
                                    { type = "STATE_DELTA", target = "liveState.stress", delta = -3 },
                                },
                                trainingDecision = { finalVisits = 1 },
                                trainingProjectChoice = {
                                    route = "ACCEPT_SMALL", progressBonus = 1,
                                    targetEffectiveSessions = 1,
                                },
                            },
                            {
                                id = "restart_2_force_again",
                                text = "不改计划，再逼自己一次",
                                consequenceHint = "本月计划训练 +1；精力 -5",
                                resultText = { "虽然上个月失败了，你仍决定用更高消耗再试一次。" },
                                effects = {
                                    { type = "STATE_DELTA", target = "liveState.energy", delta = -5 },
                                },
                                trainingSessionDelta = 1,
                                trainingGrowthModifier = 1.10,
                                trainingProjectChoice = { route = "FORCE", progressBonus = 0 },
                            },
                        },
                    },
                },
            },
            [3] = {
                variants = {
                    READY = {
                        title = "小目标 3/3 · 要不要把它留下",
                        choices = {
                            {
                                id = "restart_3_keep",
                                text = "给下个月也留一个位置",
                                consequenceHint = "本阶段目标：有效训练 1 次；压力 -2",
                                resultText = { "你决定把已经发生的训练继续留在生活里。" },
                                effects = {
                                    { type = "ADD_FACT", value = "KEPT_SMALL_WINDOW" },
                                    { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
                                },
                                trainingGrowthModifier = 1.05,
                                trainingProjectChoice = {
                                    route = "KEEP", finalIntent = "KEEP", progressBonus = 2,
                                    targetEffectiveSessions = 1,
                                },
                            },
                            {
                                id = "restart_3_adapt",
                                text = "保留训练，但接受慢一点",
                                consequenceHint = "本阶段目标：有效训练 1 次；精力 +2",
                                resultText = { "你保留训练，也承认它不必恢复成过去的尺寸。" },
                                effects = {
                                    { type = "ADD_FACT", value = "CHOSE_REST" },
                                    { type = "STATE_DELTA", target = "liveState.energy", delta = 2 },
                                },
                                trainingGrowthModifier = 1.04,
                                trainingProjectChoice = {
                                    route = "ADAPT", finalIntent = "ADAPT", progressBonus = 1,
                                    targetEffectiveSessions = 1,
                                },
                            },
                        },
                    },
                    RECOVERING = {
                        title = "小目标 3/3 · 还差最后一次",
                        choices = {
                            {
                                id = "restart_3_finish_small",
                                text = "只完成最后一次",
                                consequenceHint = "本月到店计划固定为 1 次；压力 -2",
                                resultText = { "前两个月还不稳定，你只争取把最后一次做完。" },
                                effects = {
                                    { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
                                },
                                trainingDecision = { finalVisits = 1 },
                                trainingProjectChoice = {
                                    route = "FINISH_SMALL", finalIntent = "ADAPT", progressBonus = 1,
                                    targetEffectiveSessions = 1,
                                },
                            },
                            {
                                id = "restart_3_pause",
                                text = "这轮到这里，先暂停",
                                consequenceHint = "本月训练暂停；压力 -3",
                                resultText = { "你停止追赶，把这轮没有形成的节奏如实归档。" },
                                effects = {
                                    { type = "ADD_FACT", value = "POSTPONED_RESTART" },
                                    { type = "STATE_DELTA", target = "liveState.stress", delta = -3 },
                                },
                                trainingDecision = {
                                    finalVisits = 0,
                                    absenceReason = "training_goal_paused",
                                },
                                trainingProjectChoice = {
                                    route = "PAUSE", finalIntent = "PAUSE", progressBonus = 0,
                                    targetEffectiveSessions = 1,
                                },
                            },
                        },
                    },
                },
            },
        },
        endings = {
            SUSTAINED = {
                title = "重新有了节奏",
                text = "三次选择接成了可以重复的训练节奏。",
            },
            ADAPTED = {
                title = "换一种方式继续",
                text = "训练留下了，但不再照搬过去的尺寸。",
            },
            DEFERRED = {
                title = "这轮先停在这里",
                text = "目标没有完成；没有追加惩罚，也不再占用事件。",
            },
        },
    },
}

function TrainingProjectData.Get(projectId)
    return TrainingProjectData.Projects[projectId]
end

return TrainingProjectData
