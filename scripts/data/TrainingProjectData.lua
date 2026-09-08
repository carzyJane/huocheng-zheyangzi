local TrainingProjectData = {}

TrainingProjectData.Version = 1
TrainingProjectData.DefaultProjectId = "restart_training"

TrainingProjectData.Projects = {
    restart_training = {
        id = "restart_training",
        title = "重新开始课题",
        subtitle = "把训练重新放回生活，而不是恢复一张完美计划。",
        intro = "连续三个月，只处理三件事：出现、调整、把节奏留住。训练次数仍由每月生活自动结算。",
        durationMonths = 3,
        phaseTitles = {
            "留下一个可以发生的月",
            "调整回来的方式",
            "把节奏留住",
        },
        phaseDescriptions = {
            "不追旧计划。本月完成最低有效训练目标，就算给训练留下一条记录。",
            "选择一个这个月真正能成立的版本。它不会额外增加训练次数。",
            "最后一次不是冲刺：决定训练以后以什么方式继续待在生活里。",
        },
        actions = {
            [2] = {
                {
                    id = "restart_small_window",
                    text = "留一个小窗口，只做最小版本",
                    description = "不补旧课。只让一次训练在这个月真实发生。",
                    resultText = "你把目标缩到可以执行的尺寸。训练没有突然变多，但不再只停在想法里。",
                    progressBonus = 2,
                    trainingGrowthModifier = 1.04,
                    effects = {
                        { type = "ADD_FACT", value = "KEPT_SMALL_WINDOW" },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
                    },
                    npcHook = {
                        id = "zhou_xu",
                        name = "周序",
                        text = "周序没有要求你补上旧计划，只问这周能不能留出一小段时间。",
                        relation = 1,
                        experienceId = "restart_training_small_window",
                        experienceText = "周序没有要求补课，只帮你把训练缩成一个能发生的小窗口。",
                    },
                },
                {
                    id = "restart_adapt",
                    text = "把标准改成身体今天能完成的样子",
                    description = "保留训练的位置，但不把恢复当成失败。",
                    resultText = "你没有把今天交给旧标准。身体得到的是一个可以继续使用的版本。",
                    progressBonus = 1,
                    trainingGrowthModifier = 1.06,
                    effects = {
                        { type = "ADD_FACT", value = "CHOSE_REST" },
                        { type = "STATE_DELTA", target = "liveState.energy", delta = 2 },
                    },
                    npcHook = {
                        id = "jing_tai",
                        name = "静态",
                        text = "静态把“退一步”登记为风险控制，不登记为缺席。",
                        relation = 1,
                        recordId = "restart_training_adapted",
                        recordText = "你把重新开始的标准调到身体能够完成的尺寸。",
                    },
                },
                {
                    id = "restart_defer",
                    text = "本月先不开始，也不补课",
                    description = "把这页留着。没有完成，不等于需要用更大的量偿还。",
                    resultText = "你没有强行启动。系统把这页保留，没有替你写成失败。",
                    progressBonus = 0,
                    effects = {
                        { type = "ADD_FACT", value = "POSTPONED_RESTART" },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -3 },
                    },
                },
            },
            [3] = {
                {
                    id = "restart_keep_rhythm",
                    text = "把下一次也留在日历里",
                    description = "不需要证明回到了以前；只给下一次训练留一个位置。",
                    resultText = "你没有补交过去。你只是把下一次也算进了生活。",
                    progressBonus = 2,
                    trainingGrowthModifier = 1.03,
                    effects = {
                        { type = "ADD_FACT", value = "KEPT_SMALL_WINDOW" },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
                    },
                    npcHook = {
                        id = "zhou_xu",
                        name = "周序",
                        text = "周序把“下次”写在空白页上，没有把它变成补考。",
                        relation = 1,
                        experienceId = "restart_training_keep_rhythm",
                        experienceText = "你们没有补旧课，只给下一次训练留了一个位置。",
                    },
                },
                {
                    id = "restart_keep_adapted",
                    text = "接受慢一点，把它留在生活里",
                    description = "继续，但允许它不是旧版本的自己。",
                    resultText = "你没有恢复以前的速度，但把训练从一次性冲动改成了可继续的安排。",
                    progressBonus = 1,
                    trainingGrowthModifier = 1.05,
                    effects = {
                        { type = "ADD_FACT", value = "CHOSE_REST" },
                        { type = "STATE_DELTA", target = "liveState.energy", delta = 2 },
                    },
                    npcHook = {
                        id = "jing_tai",
                        name = "静态",
                        text = "静态确认：低负荷不是空白记录，恢复本身也占用人生。",
                        relation = 1,
                        recordId = "restart_training_kept_adapted",
                        recordText = "你没有用旧版本的训练量证明自己仍然存在。",
                    },
                },
                {
                    id = "restart_pause",
                    text = "把这页留着，下次再写",
                    description = "不把暂停写成删档。这个课题会如实留下现在的结果。",
                    resultText = "这一轮没有变成新的规律。空白被保留了下来，没有被拿去惩罚你。",
                    progressBonus = 0,
                    effects = {
                        { type = "ADD_FACT", value = "POSTPONED_RESTART" },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -1 },
                    },
                },
            },
        },
        endings = {
            SUSTAINED = {
                title = "重新有了节奏",
                text = "你没有回到旧计划，但已经给训练留出了后续。",
            },
            ADAPTED = {
                title = "换一种方式继续",
                text = "没有哪一天适合重启。你改的是规则，不是目标。",
            },
            DEFERRED = {
                title = "把空白留在这里",
                text = "这次没有完成。它没有被删掉，也不需要补交。",
            },
        },
    },
}

function TrainingProjectData.Get(projectId)
    return TrainingProjectData.Projects[projectId]
end

function TrainingProjectData.Action(projectId, phase, actionId)
    local project = TrainingProjectData.Get(projectId)
    for _, action in ipairs(project and project.actions[phase] or {}) do
        if action.id == actionId then return action end
    end
    return nil
end

return TrainingProjectData
