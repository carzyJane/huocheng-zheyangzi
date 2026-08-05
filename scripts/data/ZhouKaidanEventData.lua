local NPC_ID = "zhou_kai_dan"
local LEVI_ID = "levi"
local TANG_ID = "tang_bo"
local KUN_ID = "kun_kun"
local BI_YI_ID = "bi_yi"
local LIN_WEN_ID = "lin_wen"
local A_RUO_ID = "a_ruo"
local HAO_ID = "hao_tiantian"
local LU_SI_ID = "lu_si"

local function Effects(relation, options)
    options = options or {}
    local effects = { { type = "ADD_RELATION", npcId = NPC_ID, value = relation or 0 } }
    if options.affinity then
        table.insert(effects, {
            type = "ADD_NPC_AFFINITY", npcId = NPC_ID,
            key = options.affinity[1], value = options.affinity[2],
        })
    end
    if options.stateDelta then
        table.insert(effects, {
            type = "STATE_DELTA", target = "liveState." .. options.stateDelta[1],
            delta = options.stateDelta[2],
        })
    end
    if options.cost and options.cost > 0 and options.recordSpend ~= false then
        table.insert(effects, {
            type = "ZHOU_RECORD_SPEND",
            value = options.cost,
            hasAnnualPackage = options.hasAnnualPackage == true,
        })
    end
    for _, effect in ipairs(options.extra or {}) do table.insert(effects, effect) end
    return effects
end

local function Choice(id, text, feedback, relation, options)
    options = options or {}
    local resultText = {
        "周开单关系 " .. ((relation or 0) >= 0 and "+" or "") .. tostring(relation or 0),
        feedback,
    }
    for _, line in ipairs(options.resultExtra or {}) do table.insert(resultText, line) end
    return {
        id = id, text = text,
        resultText = resultText,
        effects = Effects(relation, options),
        cost = options.cost,
        relationshipRoute = options.relationshipRoute,
        consequenceHint = options.consequenceHint,
        deferEventCompletion = options.deferEventCompletion,
        requiresZhouRomanceEligibility = options.requiresZhouRomanceEligibility == true,
    }
end

local function Event(id, title, body, choices, options)
    options = options or {}
    local participants = options.npcIds or { NPC_ID }
    return {
        id = id, title = title, body = body,
        category = "npc", source = "npc", eventCategory = "NPC_EVENT",
        eventNpcId = NPC_ID, eventBadge = "♟ 人物事件",
        handlingPriority = options.handlingPriority or "normal",
        type = options.type or "STORY",
        npcIds = participants,
        participants = participants,
        locationIds = options.locationIds or { "gym", "commercial_gym" },
        priority = options.priority or 76,
        occupiesMajorSlot = options.occupiesMajorSlot ~= false,
        earliestMonth = options.earliestMonth or 1,
        preferredMonth = options.preferredMonth or options.earliestMonth or 1,
        expireMonth = options.expireMonth or 2400,
        canDefer = options.canDefer ~= false,
        storyStage = options.storyStage,
        conditions = options.conditions or {},
        revealedFlags = options.revealedFlags,
        relationshipNode = options.relationshipNode == true,
        relationshipNodeText = options.relationshipNodeText,
        openingCandidate = options.openingCandidate == true,
        ignoreLocationAvailability = options.ignoreLocationAvailability == true,
        systemTriggered = options.systemTriggered == true,
        postExitEvent = options.postExitEvent == true,
        repeatable = options.repeatable,
        choices = choices,
    }
end

local Events = {
    Event("zhou_intro", "《你先别乱练》", [[你第一次走进自由力量区。
手刚碰到哑铃，一个穿紧身教练服的男人便出现在身后。

周开单：“你是想减脂还是塑形？”

玩家：“只是想随便练练。”
周开单：“健身最怕随便练。”
他让你站直、收腹、转身，随后围着你走了一圈。

周开单：“你整体条件很好。就是体脂稍微高一点，臀线没出来，肩膀也有点内扣。”

他还不知道你的名字，但已经知道你哪里需要购买课程。]], {
        Choice("zhou_intro_free_assess", "接受免费体测", "周开单：“免费先看基础。看完再决定要不要认真解决。”", 5),
        Choice("zhou_intro_paid_analysis", "购买完整体态分析", "周开单：“我不是一定要你买。我只是觉得你真的很有潜力。”", 10, {
            cost = 10, affinity = { "romance", 1 },
        }),
        Choice("zhou_intro_name", "你先告诉我你叫什么", "周开单：“周开单。开单的开，开单的单。”这名字很难被误解。", 7),
        Choice("zhou_intro_decline", "拒绝，让我自己练", "周开单：“当然。你需要的时候，我还在这边。”", 3),
    }, { type = "INTRO", priority = 205, occupiesMajorSlot = false,
        openingCandidate = true, conditions = { introCompleted = false } }),

    Event("zhou_trial_coupon_sales", "《体验部分只有第一节》", [[周开单把体验券对着灯看了一遍。

周开单：“十二节是完整方案。”
周开单：“第一节免费，后面十一节负责证明第一节没有白上。”

玩家：“这也叫十二节体验券？”
周开单：“你可以完整体验一次购买决定。”]], {
        Choice("zhou_coupon_take_first_class", "上完免费的第一节", "周开单：“我不是一定要你买。我只是觉得你真的很有潜力。”", 4, {
            affinity = { "romance", 1 },
        }),
        Choice("zhou_coupon_keep_paper", "只把券收起来", "周开单：“也行。你准备认真解决的时候，记得先找我。”", 2),
    }, { priority = 420, handlingPriority = "major", systemTriggered = true,
        canDefer = false, conditions = { introCompleted = true,
            requiredEvents = { "zhou_intro" },
            requiredFlags = { trial_coupon_claimed = true } } }),

    Event("zhou_old_abs", "《三年前的腹肌》", [[前台后面挂着一张教练介绍。
照片里的周开单赤裸上身，腹肌清晰得像某种已经停止发行的货币。

你转头看向本人。他正坐在前台吃盖饭。

周开单：“那是以前比赛状态。”

玩家：“你参加过什么比赛？”

周开单：“没上台。但是状态已经到了。”

他说完，把最后一块红烧肉夹进嘴里。]], {
        Choice("zhou_abs_stage", "所以那是备赛照？", "周开单：“准比赛状态。行业里都懂。”", 5),
        Choice("zhou_abs_rice", "盖饭看起来不错", "周开单把菜单推给你，又提醒你少吃半碗米饭。", 6),
    }, { storyStage = 1, conditions = { introCompleted = true,
        minMonthsSinceIntroduction = 1, requiredEvents = { "zhou_intro" } } }),

    Event("zhou_not_too_heavy", "《没必要练那么重》", [[你准备给深蹲加重量。
周开单从另一位客户身边走过来。

周开单：“没必要追求那么重。塑形看的是控制，不是杠铃片。”

他拿掉两片杠铃片，换成一根弹力带，让你做二十次侧向行走。

你的臀中肌开始燃烧。
周开单：“感觉到了吧？塑形就是要精准。”

不远处，他自己的深蹲鞋已经在储物柜里放了八个月。]], {
        Choice("zhou_heavy_correction", "购买一次动作纠正课", "周开单：“我不是怕你练重。我是想让你以后能一直练。”", 11, {
            cost = 15, affinity = { "romance", 1 },
        }),
        Choice("zhou_heavy_listen", "听他简单讲两句", "周开单讲了十二分钟。免费部分拥有完整课时感。", 6),
        Choice("zhou_heavy_keep", "坚持按自己的计划训练", "周开单不太赞成，但开始认真看你的动作。", 8, { affinity = { "friend", 1 } }),
    }, { storyStage = 2, conditions = { minMonthsSinceIntroduction = 2,
        requiredEvents = { "zhou_old_abs" } } }),

    Event("zhou_class_is_training", "《带课就是训练》", [[玩家：“你今天练什么？”

周开单：“已经练过了。上午两节臀腿，中午陪会员走坡度，下午拉伸，晚上三节体验课。”

周开单：“我们教练一天走两万步，根本不需要额外有氧。”

说这句话时，他靠在史密斯架上揉腰。

他的运动手表显示：今日训练时间，零分钟。]], {
        Choice("zhou_class_plan_review", "购买一次训练计划复核", "周开单：“我主要是怕你一个人练久了，方向走偏。”", 10, {
            cost = 15, affinity = { "romance", 1 },
        }),
        Choice("zhou_class_watch", "把手表界面指给他看", "周开单：“手表不懂带课的强度。”", 6),
        Choice("zhou_class_rest", "腰不舒服就坐一会儿", "周开单坐了三分钟，又去接待一名路过的人。", 8, { affinity = { "friend", 1 } }),
    }, { storyStage = 3, conditions = { minMonthsSinceIntroduction = 3,
        requiredEvents = { "zhou_not_too_heavy" } } }),

    Event("zhou_best_angle", "《最佳角度》", [[训练结束，你随手拍了一张镜子照片。
周开单：“这个角度把自己拍胖了。”

他接过手机，让你侧身、收腹、肩膀往后，又把顶灯调暗一排。

照片里的你腰细了，肩宽了，臀部也突然拥有了职业规划。

周开单：“你看，你条件真的很好。再减三公斤，完全不一样。”

你第一次觉得自己或许真能变好看，也第一次觉得三公斤成了必须解决的问题。]], {
        Choice("zhou_angle_portrait", "购买训练写真", "周开单：“不是每个人都适合拍。你是真的条件好。”", 12, {
            cost = 25, affinity = { "romance", 2 },
        }),
        Choice("zhou_angle_case", "免费成为宣传案例", "周开单：“我会替你选最好看的。你放心。”", 6, { affinity = { "romance", 1 } }),
        Choice("zhou_angle_refuse", "不拍", "玩家：“今天不拍。”周开单把手机还给你，没有继续调整角度。", 7, { affinity = { "friend", 1 } }),
    }, { storyStage = 4, conditions = { minMonthsSinceIntroduction = 4,
        requiredEvents = { "zhou_class_is_training" } } }),

    Event("zhou_just_persist", "《你只是没有坚持》", [[你告诉周开单，最近工作很累、睡眠不足、晚上总是很饿。

周开单认真听完。
周开单：“我懂。但减脂就是要坚持。”

他取消一部分主食，增加二十分钟有氧，在计划表底部写下：不要为自己找借口。

当晚十一点半，他仍在给二十三个潜在客户发送同一句话：

周开单群发：“最近练得怎么样？”]], {
        Choice("zhou_persist_diet", "购买饮食计划", "周开单：“我只是想让你少走一点弯路。你真的值得认真做一次。”", 10, {
            cost = 20, affinity = { "romance", 1 }, stateDelta = { "energy", -1 },
        }),
        Choice("zhou_persist_coaching", "购买减脂陪跑", "周开单：“这不是催你。我会每天确认你有没有照顾好自己。”", 14, {
            cost = 50, affinity = { "romance", 2 }, stateDelta = { "energy", -2 },
        }),
        Choice("zhou_persist_self", "自己调整饮食", "玩家：“我先把睡眠补回来。”周开单：“也行。”他第一次没有把暂停解释成放弃。", 9, {
            stateDelta = { "energy", 3 }, affinity = { "friend", 1 },
        }),
    }, { storyStage = 5, conditions = { minMonthsSinceIntroduction = 5,
        requiredEvents = { "zhou_best_angle" } } }),

    Event("zhou_success_case", "《成功案例》", [[周开单问你能不能拍一组对比照。
他说只是记录变化，不会乱发。

第二天，你在健身房宣传账号上看见了自己。脸被裁掉，腰被拉长了一点。

配文是：普通上班族，两个月重获新生。

你不记得自己什么时候失去过生命。]], {
        Choice("zhou_case_four_classes", "购买四节课", "周开单：“我不是因为照片才劝你买。你是真的能练出来。”", 13, {
            cost = 30, affinity = { "romance", 2 },
        }),
        Choice("zhou_case_twelve_classes", "购买十二节课", "周开单：“我会亲自盯你的进度。你和普通会员不一样。”", 18, {
            cost = 70, affinity = { "romance", 3 },
        }),
        Choice("zhou_case_photo_only", "只同意拍照，不买课", "周开单：“可以。买不买不影响我觉得你有潜力。”", 7, { affinity = { "friend", 1 } }),
        Choice("zhou_case_remove", "拒绝，并让他删除", "周开单删掉照片。周开单：“对不起。这次确实是我越界了。”", 8, { affinity = { "friend", 2 } }),
    }, { type = "DEEP", storyStage = 6, priority = 92,
        conditions = { minTrust = 25, minMonthsSinceIntroduction = 6,
            requiredEvents = { "zhou_just_persist" } } }),

    Event("zhou_stopped_training", "《教练，你怎么不练了》", [[快闭店时，周开单一个人坐在器械区。
今天没有客户，也没有人需要拍照。

玩家：“你为什么不趁现在训练？”

周开单：“有点累。上次认真练……上个月吧。”

前台同事：“你上个月也这么说。”

他低头整理客户照片。照片里每个人都比上个月更瘦，只有他的身体停在三年前。]], {
        Choice("zhou_stopped_together", "陪他随便练一点", "周开单练了四组，没有录像，也没有计算能不能发朋友圈。", 10, { affinity = { "friend", 2 } }),
        Choice("zhou_stopped_small_package", "续费小课包", "周开单：“不是一定要续。我只是担心你最近一个人练得太随便。”", 15, {
            cost = 50, affinity = { "romance", 2 },
        }),
        Choice("zhou_stopped_annual", "购买年度课程", "周开单：“以后你的训练我都记得。不是只为了课时。”", 22, {
            cost = 120, hasAnnualPackage = true, affinity = { "romance", 4 },
        }),
        Choice("zhou_stopped_rest", "暂时不续，今天先休息", "玩家：“今天累就别证明什么。”周开单第一次把没练记成休息。", 9, { affinity = { "friend", 1 } }),
    }, { storyStage = 7, priority = 94, conditions = { minTrust = 35,
        minMonthsSinceIntroduction = 7, requiredEvents = { "zhou_success_case" } } }),

    Event("zhou_old_weight", "《旧重量》", [[你在储物柜底部发现一条写着周开单名字的旧腰带。

周开单说自己以前深蹲过一百六十公斤。
玩家：“现在还能蹲多少？”

热身到八十时，他已经开始喘。一百公斤下去以后，他在底部停了很久，最后把杠铃放回保护杆。

周开单：“今天状态不好。”

过了一会儿，他坐在地上笑了。

周开单：“其实不是没时间练。是退步以后，就不太想练了。”]], {
        Choice("zhou_weight_no_proof", "退步也不用向谁证明", "他把腰带留在外面，没有重新塞回柜底。", 11, { affinity = { "friend", 2 } }),
        Choice("zhou_weight_restart", "下次从八十重新练", "周开单：“八十是不是太轻？”他说完又笑了。周开单：“行。”", 10, { affinity = { "romance", 1 } }),
    }, { type = "DEEP", storyStage = 8, priority = 102, conditions = {
        minTrust = 45, minMonthsSinceIntroduction = 8,
        requiredEvents = { "zhou_stopped_training" },
    } }),

    Event("zhou_relationship_route", "《不是因为业绩》", [[闭店后，周开单把最后一张体验课表收进抽屉。

周开单：“我一开始确实只是想让你续课。”

玩家：“然后呢？”

周开单：“但现在不一样。”

玩家：“哪里不一样？”

周开单：“我想和你在一起。”

他说得很认真。认真得像一份已经反复修改过的成交方案。]], {
        Choice("zhou_route_lover", "接受告白", "周开单：“这次不是续费。”", 12, {
            affinity = { "romance", 3 }, relationshipRoute = "lover",
            consequenceHint = "接受后将立即排入强制终局",
            requiresZhouRomanceEligibility = true,
            resultExtra = { "【解锁关系：恋人】" },
            extra = {
                { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 70 },
                { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "LOVER" },
                { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "romance_confession_accepted", value = true },
                { type = "QUEUE_NPC_EVENT", npcId = NPC_ID, eventId = "zhou_last_sale" },
                { type = "SET_NPC_STATE", npcId = NPC_ID, value = "刚刚成为恋人。下一张合同正在等待被看见。" },
            },
        }),
        Choice("zhou_route_friend", "拒绝，但愿意继续做朋友", "玩家：“不谈恋爱。但可以继续认识你。”周开单：“这个不算业绩，是吧？”", 12, {
            affinity = { "friend", 3 }, relationshipRoute = "friend",
            consequenceHint = "将进入挚友关系确认事件",
            resultExtra = { "【挚友确认事件已加入】" },
            extra = {
                { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "friend_route_seeded", value = true },
                { type = "SET_NPC_STATE", npcId = NPC_ID,
                    value = "告白被拒绝以后，他仍在判断一段不成交的关系该怎么继续。" },
            },
        }),
        Choice("zhou_route_question", "质问他是不是又在销售", "玩家：“这是不是另一种成交话术？”周开单没有立刻回答。", 2, {
            deferEventCompletion = true,
            extra = { { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 57 } },
        }),
    }, { type = "FINAL", storyStage = 9, priority = 130,
        relationshipNode = true,
        relationshipNodeText = "告白与成交被写在同一张尚未公开的表里。",
        conditions = { minTrust = 55, minMonthsSinceIntroduction = 9,
            requiredEvents = { "zhou_old_weight" } } }),

    Event("zhou_friend_permanent_no_convert", "《永久不转化》", [[周开单再次向你展示私教套餐。

你再次拒绝。

他沉默了一会儿。

周开单：“你最近一节课都不买。”

周开单：“怎么还天天跟我说话？”]], {
        Choice("zhou_permanent_chat_free", "因为聊天不用办卡", "周开单打开客户表格，在你的名字后面写下：【永久不转化】。", 12, {
            affinity = { "friend", 3 }, relationshipRoute = "friend",
            consequenceHint = "关系将锁定为挚友",
            resultExtra = { "【解锁关系：挚友】", "客户标签：永久不转化" },
            extra = {
                { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 70 },
                { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" },
                { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "permanent_no_conversion", value = true },
                { type = "SET_NPC_STATE", npcId = NPC_ID,
                    value = "你的客户标签是永久不转化。他开始学习把聊天留在套餐之外。" },
            },
        }),
        Choice("zhou_permanent_no_sales", "你也可以不卖东西", "周开单：“那我说什么？”非销售对话正式开放。", 12, {
            affinity = { "friend", 3 }, relationshipRoute = "friend",
            consequenceHint = "关系将锁定为挚友，并开启非销售对话",
            resultExtra = { "【解锁关系：挚友】", "开启：非销售对话" },
            extra = {
                { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 70 },
                { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" },
                { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "permanent_no_conversion", value = true },
                { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "non_sales_dialogue", value = true },
                { type = "SET_NPC_STATE", npcId = NPC_ID,
                    value = "正在尝试一段不需要转化率的对话。" },
            },
        }),
    }, { type = "DEEP", storyStage = 10, priority = 132,
        relationshipNode = true,
        relationshipNodeText = "客户表格需要转化结果，朋友不需要。",
        conditions = { requiredEvents = { "zhou_relationship_route" },
            excludedFlags = { romance_confession_accepted = true } } }),

    Event("zhou_friend_no_value", "《没有价值的人》", [[周开单说，他最怕健身房淡季。

没有新客，就没有体验课；没有体验课，就没有业绩。没有业绩，所有人会突然发现，他只是一个普通人。

玩家：“普通人也可以被喜欢。”

周开单：“那得先认识很久吧。成年人哪有那么多时间认识一个没价值的人。”

你不知道他是在谈客户，还是在谈自己。]], {
        Choice("zhou_friend_stay", "我们已经认识很久了", "周开单沉默很久。周开单：“这个不算业绩，是吧？”", 12, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "route_followup_complete", value = true },
        } }),
    }, { type = "DEEP", storyStage = 11, priority = 118,
        conditions = { requiredRelationshipResult = "BEST_FRIEND",
            requiredEvents = { "zhou_friend_permanent_no_convert" } } }),

    Event("zhou_friend_sales_review", "《业绩复盘》", [[周开单把本月销售表发给你。

每一个名字后面都有备注。

【怕贵】
【再考虑】
【已读不回】
【朋友圈看起来有钱】

周开单：“你觉得我哪里出了问题？”]], {
        Choice("zhou_review_people", "你把人当备注了", "周开单盯着表格看了一会儿，第一次没有立刻反驳。", 2),
        Choice("zhou_review_script", "帮他优化话术", "新的话术更像关心，也更容易成交。周开单本月业绩增加。", 1, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "friend_helped_sales_script", value = true },
        } }),
        Choice("zhou_review_legs", "建议他先练腿", "周开单关闭表格。周开单：“复盘结束。”", 0),
    }, { type = "DEEP", storyStage = 12, priority = 116,
        conditions = { requiredRelationshipResult = "BEST_FRIEND",
            requiredEvents = { "zhou_friend_no_value" } } }),

    Event("zhou_friend_no_training", "《教练不想训练》", [[最后一位会员离开后，周开单坐在器械上。

他没有训练。

只是盯着镜子。

周开单：“我每天都在教别人减脂塑形。”

周开单：“现在看到哑铃就像看到同事。”]], {
        Choice("zhou_friend_two_sets", "陪他随便练两组", "两组没有拍照，也没有转化任何人。", 2, {
            stateDelta = { "energy", -3 },
        }),
        Choice("zhou_friend_rest", "让他休息", "周开单本月暂时停止向你推销。休息没有被登记成业绩。", 1, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "friend_rest_witnessed", value = true },
        } }),
        Choice("zhou_friend_buy_trial", "购买体验课", "二十活钱到账后，周开单立刻恢复精神。周开单：“我主要是想陪你把动作做完整。”", 2, {
            cost = 20, affinity = { "friend", 1 },
        }),
    }, { type = "DEEP", storyStage = 13, priority = 114,
        conditions = { requiredRelationshipResult = "BEST_FRIEND",
            requiredEvents = { "zhou_friend_sales_review" } } }),

    Event("zhou_friend_price", "《朋友体验价》", [[周开单神秘地把你拉到一边。

周开单：“我给你申请了内部价格。”

你看着他。

他停顿了三秒。

周开单：“职业习惯。”

他把套餐页面关掉。

周开单：“吃饭吗？”]], {
        Choice("zhou_friend_eat", "去吃饭", "套餐没有成交。晚饭成功成交。", 2, {
            cost = 10, recordSpend = false, stateDelta = { "stress", -8 },
        }),
        Choice("zhou_friend_treat", "让他请客", "周开单：“我这个月业绩不好。”最后还是由他结账。", 1),
        Choice("zhou_friend_installments", "问吃饭能不能分期", "周开单沉默了。职业系统短暂离线。", 0, {
            stateDelta = { "stress", -5 },
        }),
    }, { type = "DEEP", storyStage = 14, priority = 112,
        conditions = { requiredRelationshipResult = "BEST_FRIEND",
            requiredEvents = { "zhou_friend_no_training" } } }),

    Event("zhou_friend_final_no_sale", "《本月不开你》", [[月底，周开单完成了最后一单。

他在客户名单里不断上下滑动。

最后停在你的名字上。

【永久不转化】

周开单：“这个标签我一直没删。”

玩家：“因为我没钱？”

周开单：“因为你不是客户。”

他锁上手机。

周开单：“下班了。”]], {
        Choice("zhou_friend_clock_out", "和他一起下班", "周开单保留在健身房，不再向你强制推销课程。偶尔仍会条件反射般打开套餐页面。", 4, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "friend_sales_closed", value = true },
            { type = "ADD_SHARED_EXPERIENCE", npcId = NPC_ID, value = {
                id = "zhou_not_a_customer", type = "RELATIONSHIP",
                text = "周开单确认你不是客户，并在本月停止向你开单。",
            } },
            { type = "SET_NPC_STATE", npcId = NPC_ID,
                value = "仍在健身房工作，但你的名字被留在永久不转化名单里。" },
        } }),
    }, { type = "FINAL", storyStage = 15, priority = 122,
        conditions = { requiredRelationshipResult = "BEST_FRIEND",
            requiredEvents = { "zhou_friend_price" } } }),

    Event("zhou_cross_aruo_success_case", "《成功案例》", [[周开单绕着阿若看了一圈。

周开单：“你的变化很适合做学员案例。”

阿若：“太屌利了，给我多少？”

周开单：“可以送你两节体验课。”

阿若沉默了。

阿若：“你比我卖的东西还不纯。”]], {
        Choice("zhou_cross_aruo_share", "帮他们谈分成",
            "谈判最终停在体验课不能折现。阿若认为合同纯度仍然不足。", 1, {
                extra = {
                    { type = "ADD_RELATION", npcId = A_RUO_ID, value = 2 },
                },
            }),
        Choice("zhou_cross_aruo_buy_success", "购买同款成功",
            "周开单立刻打开套餐页。阿若提醒你，成功案例里没有写他从未上过这套课。", 2, {
                extra = {
                    { type = "ADD_RELATION", npcId = A_RUO_ID, value = 1 },
                },
            }),
        Choice("zhou_cross_aruo_no_class", "提醒阿若没有上过他的课",
            "阿若：“所以他卖的是因果关系。”周开单暂时关闭了案例征集页面。", 0, {
                stateDelta = { "stress", -2 },
                extra = {
                    { type = "ADD_RELATION", npcId = A_RUO_ID, value = 2 },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, A_RUO_ID }, locationIds = { "gym" },
        priority = 25, occupiesMajorSlot = false, handlingPriority = "normal",
        conditions = {
            requiredIntroducedNpcIds = { NPC_ID, A_RUO_ID },
            requiredAvailableNpcIds = { NPC_ID, A_RUO_ID },
            excludedFlags = { romance_route_closed = true },
        } }),

    Event("zhou_cross_hao_leaving_abroad", "《即将出国》", [[周开单拦住浩天天。

周开单：“你体态基础不错，可以系统练一下。”

浩天天：“但我马上要出国了。”

周开单：“我们有短期课包。”

浩天天：“我明天走。”

周开单停顿了一秒。

周开单：“那今天还能上一节。”]], {
        Choice("zhou_cross_hao_admire", "佩服周开单",
            "周开单：“客户时间有限，更需要提高沟通效率。”浩天天开始寻找最近的出口。", 2, {
                extra = {
                    { type = "ADD_RELATION", npcId = HAO_ID, value = -1 },
                },
            }),
        Choice("zhou_cross_hao_escape", "帮浩天天逃跑",
            "浩天天成功离开自由力量区。周开单把这次接触登记为待跟进。", 0, {
                stateDelta = { "stress", -2 },
                extra = {
                    { type = "ADD_RELATION", npcId = HAO_ID, value = 2 },
                },
            }),
        Choice("zhou_cross_hao_airport", "问有没有机场体验课",
            "周开单认真搜索了三秒。浩天天尖叫着取消了这个产品需求。", 1, {
                stateDelta = { "stress", -4 },
                extra = {
                    { type = "ADD_RELATION", npcId = HAO_ID, value = 1 },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, HAO_ID }, locationIds = { "gym" },
        priority = 24, occupiesMajorSlot = false, handlingPriority = "normal",
        conditions = {
            requiredIntroducedNpcIds = { NPC_ID, HAO_ID },
            requiredAvailableNpcIds = { NPC_ID, HAO_ID },
            requiredGlobalEvents = { "hao_luggage_limit" },
            excludedFlags = { romance_route_closed = true },
        } }),

    Event("zhou_cross_lusi_emotion_course", "《情绪管理课程》", [[周开单拦住刚下班的露斯。

周开单：“你压力很大，运动可以改善情绪。”

露斯：“我正在运动。”

周开单：“系统训练效果更好。”

露斯：“系统闭嘴效果最好。”

周开单仍然递出了体验课二维码。]], {
        Choice("zhou_cross_lusi_block_qr", "替露斯挡住二维码",
            "周开单把二维码移向另一侧。露斯直接替整个体验流程点击了关闭。", 0, {
                stateDelta = { "stress", -2 },
                extra = {
                    { type = "ADD_RELATION", npcId = LU_SI_ID, value = 2 },
                },
            }),
        Choice("zhou_cross_lusi_scan", "扫码看看",
            "周开单：“先了解，不一定要买。”露斯看你的眼神已经完成一次需求驳回。", 2, {
                extra = {
                    { type = "ADD_RELATION", npcId = LU_SI_ID, value = -1 },
                },
            }),
        Choice("zhou_cross_lusi_stress_package", "问周开单有没有抗压套餐",
            "周开单开始介绍课程。露斯：“原来压力可以按十二节续费。”", 1, {
                stateDelta = { "stress", -3 },
                extra = {
                    { type = "ADD_RELATION", npcId = LU_SI_ID, value = 1 },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, LU_SI_ID }, locationIds = { "gym" },
        priority = 23, occupiesMajorSlot = false, handlingPriority = "normal",
        conditions = {
            requiredIntroducedNpcIds = { NPC_ID, LU_SI_ID },
            requiredAvailableNpcIds = { NPC_ID, LU_SI_ID },
            excludedFlags = { romance_route_closed = true },
        } }),

    Event("zhou_cross_free_assessment_end", "《免费体测的尽头》", [[周开单拦住莱维。

周开单：“免费体测一下？”

莱维挺起胸。

莱维：“我体脂目测百分之八。”

周开单捏了捏他的手臂。

周开单：“你这个情况，最适合买四十八节增肌课。”

莱维：“我自己就是半个教练。”

周开单：“那你买二十四节，同行价。”]], {
        Choice("zhou_cross_assessment_sell", "帮周开单推销",
            "莱维开始向你推销他自己的训练计划。两套销售话术同时工作。", 1, {
                stateDelta = { "stress", 5 },
                extra = {
                    { type = "ADD_NPC_FLAG", npcId = LEVI_ID,
                        key = "tried_selling_own_plan", value = true },
                },
            }),
        Choice("zhou_cross_assessment_show", "让莱维展示实力",
            "莱维临时把卧推重量加大。下一次身体事件判定的伤病概率小幅上升。", 0, {
                extra = {
                    { type = "ADD_RELATION", npcId = LEVI_ID, value = 1 },
                    { type = "ADD_INJURY_RISK_INCREASE_CHARGE", value = 1 },
                    { type = "ADD_NPC_FLAG", npcId = LEVI_ID,
                        key = "sales_dare_overload", value = true },
                },
            }),
        Choice("zhou_cross_assessment_passing", "告诉他们你只是路过",
            "周开单：“那你测一下？”莱维：“你要不要看我推？”你失去了路过资格。", 1, {
                extra = {
                    { type = "ADD_RELATION", npcId = LEVI_ID, value = 1 },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, LEVI_ID }, locationIds = { "gym" },
        priority = 30, occupiesMajorSlot = false, conditions = {
            requiredIntroducedNpcIds = { NPC_ID, LEVI_ID },
        } }),

    Event("zhou_cross_thin_lead", "《薄肌精准获客》", [[唐薄正在拍照。

周开单从镜子里出现。

周开单：“你已经很瘦了。”

唐薄满意地放下手机。

周开单：“所以接下来需要塑形。”

唐薄重新举起手机。

唐薄：“你是不是对所有女生都这么说？”

周开单：“不是。”

周开单：“体脂高的我先说减脂。”]], {
        Choice("zhou_cross_thin_warn", "提醒唐薄别买课",
            "唐薄：“我本来就只是想听他说我瘦。”", 0, {
                extra = {
                    { type = "ADD_RELATION", npcId = TANG_ID, value = 1 },
                },
            }),
        Choice("zhou_cross_thin_shape", "询问塑形是什么形状",
            "周开单打开套餐页。你被迫看完一套没有具体形状的销售话术。", 1, {
                stateDelta = { "stress", 3 },
            }),
        Choice("zhou_cross_thin_photo", "帮他们合影",
            "周开单把照片发进朋友圈，配文【优秀会员蜕变记录】。唐薄当场要求删除。", 1, {
                extra = {
                    { type = "ADD_NPC_FLAG", npcId = TANG_ID,
                        key = "zhou_publicity_photo_deleted", value = true },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, TANG_ID }, locationIds = { "gym" },
        priority = 29, occupiesMajorSlot = false, conditions = {
            requiredIntroducedNpcIds = { NPC_ID, TANG_ID },
        } }),

    Event("zhou_cross_influencer_rate", "《网红合作价》", [[周开单提出免费给昆坤上课。

周开单：“你发一条视频就行。”

昆坤：“我为什么需要你上课？”

周开单：“不需要也可以拍。”

昆坤看了他三秒。

昆坤：“那你为什么需要我？”

周开单第一次没有立刻回答。]], {
        Choice("zhou_cross_influencer_mutual", "建议他们商业互吹",
            "合拍视频标题是【专业教练带你认识专业网红】。评论区都在问谁教谁。", 1, {
                extra = {
                    { type = "ADD_RELATION", npcId = KUN_ID, value = 1 },
                    { type = "ADD_NPC_FLAG", npcId = NPC_ID,
                        key = "filmed_with_kunkun", value = true },
                    { type = "ADD_NPC_FLAG", npcId = KUN_ID,
                        key = "filmed_with_zhou", value = true },
                },
            }),
        Choice("zhou_cross_influencer_train", "让昆坤帮周开单训练",
            "周开单第二天请假。下一个完整月份里，他不会主动出现。", 0, {
                extra = {
                    { type = "ADD_RELATION", npcId = KUN_ID, value = 1 },
                    { type = "SET_NPC_AVAILABILITY", npcId = NPC_ID,
                        temporarilyUnavailable = true, unavailableMonths = 2 },
                    { type = "SET_NPC_STATE", npcId = NPC_ID,
                        value = "被昆坤训练到请假，开始重新评估合作训练强度。" },
                },
            }),
        Choice("zhou_cross_influencer_image", "指出两个人都在卖形象",
            "两人同时沉默。销售和内容创作短暂失去包装。", 0, {
                stateDelta = { "stress", -3 },
                extra = {
                    { type = "ADD_NPC_FLAG", npcId = KUN_ID,
                        key = "image_business_called_out", value = true },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, KUN_ID }, locationIds = { "gym" },
        priority = 28, occupiesMajorSlot = false, conditions = {
            requiredIntroducedNpcIds = { NPC_ID, KUN_ID },
            requiredGlobalEvents = { "kunkun_unpublished_set" },
        } }),

    Event("zhou_cross_package_not_fracture", "《套餐不能解决骨折》", [[唐薄经历了一次平地骨折，康复后拄着拐回到健身房。

周开单立刻走来。

周开单：“康复期更需要专业指导。”

毕仪抬头。

毕仪：“她走平地骨折。”

周开单：“所以更要强化基础。”

唐薄：“早知道在健身房骨折了。”

唐薄：“至少还能谈赔偿。”

毕仪看了她一眼。

毕仪：“你先谈补钙。”]], {
        Choice("zhou_cross_fracture_calcium", "支持补钙",
            "唐薄获得状态【开始晒太阳】。她把这件事描述成户外补光。", 0, {
                extra = {
                    { type = "ADD_RELATION", npcId = TANG_ID, value = 1 },
                    { type = "ADD_NPC_FLAG", npcId = TANG_ID,
                        key = "started_sun_exposure", value = true },
                    { type = "SET_NPC_STATE", npcId = TANG_ID,
                        value = "骨折康复后开始晒太阳，暂时把补钙列入计划。" },
                },
            }),
        Choice("zhou_cross_fracture_price", "询问康复课价格",
            "周开单瞬间恢复工作状态，套餐页完整弹出。", 2, {
                extra = {
                    { type = "ADD_NPC_FLAG", npcId = NPC_ID,
                        key = "pitched_fracture_rehab_package", value = true },
                },
            }),
        Choice("zhou_cross_fracture_leave", "扶唐薄离开",
            "周开单跟到门口递名片。毕仪替唐薄把名片收进了废纸袋。", -1, {
                extra = {
                    { type = "ADD_RELATION", npcId = TANG_ID, value = 1 },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, TANG_ID, BI_YI_ID },
        locationIds = { "gym" }, priority = 27, occupiesMajorSlot = false, conditions = {
            requiredIntroducedNpcIds = { NPC_ID, TANG_ID, BI_YI_ID },
            requiredGlobalEvents = { "tang_bulk_alarm" },
        } }),

    Event("zhou_cross_unconvertible", "《销售遇到不可转化人群》", [[周开单向林稳介绍私教课。

周开单：“年龄越大，越需要专业训练。”

林稳点头。

林稳：“有道理。”

周开单刚打开合同。

林稳完成了一组他从没见过的重量。

周开单：“您以前练过？”

林稳：“一点。”

周开单：“那您考虑教练培训吗？”]], {
        Choice("zhou_cross_unconvertible_record", "告诉周开单林稳的纪录",
            "周开单迅速把套餐页面切成招聘页面。销售路径完成了实时转化。", 1, {
                extra = {
                    { type = "ADD_RELATION", npcId = LIN_WEN_ID, value = 1 },
                    { type = "ADD_NPC_FLAG", npcId = NPC_ID,
                        key = "tried_recruiting_linwen", value = true },
                },
            }),
        Choice("zhou_cross_unconvertible_silent", "保持沉默",
            "林稳认真听完全部销售话术，最后说：“表达能力不错。”", 1, {
                extra = {
                    { type = "ADD_RELATION", npcId = LIN_WEN_ID, value = 1 },
                },
            }),
        Choice("zhou_cross_unconvertible_reverse", "让林稳反向指导他",
            "林稳重新示范动作。周开单本月不再评价别人的训练。", 0, {
                extra = {
                    { type = "ADD_RELATION", npcId = LIN_WEN_ID, value = 1 },
                    { type = "ADD_NPC_FLAG", npcId = NPC_ID,
                        key = "stopped_unsolicited_corrections", value = true },
                    { type = "SET_NPC_STATE", npcId = NPC_ID,
                        value = "曾被林稳反向指导，评价别人动作时会先停一下。" },
                },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, LIN_WEN_ID }, locationIds = { "gym" },
        priority = 26, occupiesMajorSlot = false, conditions = {
            requiredIntroducedNpcIds = { NPC_ID, LIN_WEN_ID },
        } }),

    Event("zhou_last_sale", "《最后一单》", [[前台公布本月销售冠军。

周开单的名字排在第一。

你在桌上看见自己的课程合同。订单备注写着：高信任客户，情感维护成功。

其他教练：“这笔单他跟了很久。”

玩家：“你是不是为了业绩骗我？”

周开单：“一开始是。”

玩家：“那后来呢？”

周开单：“我不知道。”

最开始的接近是为了开单。告白也参与了成交。哪一部分后来变成真的，已经无法确认。]], {
        Choice("zhou_last_sale_expel", "让他滚", "玩家：“滚。”周开单没有替自己解释。", 0, {
            stateDelta = { "stress", 8 },
            resultExtra = { "关系：已解除", "状态：永久离场" },
            extra = { { type = "ZHOU_CLOSE_ROMANCE", mode = "expel" } },
        }),
        Choice("zhou_last_sale_refund", "要求退款", "玩家：“把最近那笔大额课程退给我。”周开单：“好。”", 0, {
            stateDelta = { "stress", 4 },
            resultExtra = { "关系：已解除", "状态：永久离场" },
            extra = { { type = "ZHOU_CLOSE_ROMANCE", mode = "refund" } },
        }),
        Choice("zhou_last_sale_ask", "问他有没有真的喜欢过", "周开单：“我只能确定，最开始不是。”", 0, {
            stateDelta = { "stress", 6 },
            resultExtra = { "关系：已解除", "状态：永久离场" },
            extra = { { type = "ZHOU_CLOSE_ROMANCE", mode = "ask" } },
        }),
    }, { type = "FINAL", storyStage = 10, priority = 1000,
        handlingPriority = "forced", systemTriggered = true,
        canDefer = false, ignoreLocationAvailability = true, locationIds = {},
        conditions = { requiredRelationshipResult = "LOVER",
            requiredEvents = { "zhou_relationship_route" },
            excludedFlags = { romance_route_closed = true } } }),

    Event("zhou_everyone_cuts", "《减脂塑形》", [[健身房推出新活动。传单写着：减脂、塑形、体态改善。

很瘦的人来咨询，周开单说再减一点线条会更好。
体重正常的上班族来咨询，他说先减脂再塑形。
力量训练多年的女生来咨询，他说肌肉有点厚，可以先减脂。

无论谁来到这里，答案似乎都是减脂。

因为减脂最容易被看见，也最容易被拍成两张照片。]], {
        Choice("zhou_cuts_question", "有没有人不需要减脂？", "玩家：“有没有人不需要减脂？”周开单第一次没有马上生成销售方案。", 10),
        Choice("zhou_cuts_leave", "把传单放回桌上", "减脂塑形仍在营业，但这个答案开始显得不够万能。", 8),
    }, { storyStage = 16, priority = 98, conditions = {
        requiredRelationshipResult = "BEST_FRIEND",
        requiredFlags = { route_followup_complete = true },
        requiredEvents = { "zhou_friend_final_no_sale" },
    } }),

    Event("zhou_coach_body", "《教练的身体》", [[周开单的新制服有些紧。
新会员：“教练，你也是增肌期吗？”

周开单：“对。”

会员离开后，他没有立刻放松腹部。

你突然发现，他教别人减脂塑形并不只为开单。
他也相信，只要身体不够好，就必须继续修改。

他把这种信念卖给所有人，包括自己。]], {
        Choice("zhou_body_breathe", "让他先正常呼吸", "玩家：“先正常呼吸。”周开单慢慢松开腹部。镜子没有因此报警。", 12, { affinity = { "friend", 1 } }),
        Choice("zhou_body_uniform", "制服不合适就换一件", "这个解决方案简单得不符合他的职业习惯。", 9),
    }, { type = "DEEP", storyStage = 17, priority = 105,
        conditions = { minTrust = 65, requiredEvents = { "zhou_everyone_cuts" } } }),

    Event("zhou_no_longer_needed", "《已经不需要我了》", [[你开始自己安排训练，不再每天汇报体重，照片也不再发给周开单检查。

你吃得更多，力量上涨，身体不再一直保持拍照状态。

周开单：“你现在已经不需要我了。”

他说教练最大的成功就是会员独立。这句话很专业，专业得没有留下一点私人情绪。

当天晚上，他替你拍了最后一张照片。没有让你收腹，也没有调整灯光。]], {
        Choice("zhou_needed_person", "我不需要教练，但还需要你", "他看了照片很久，没有指出任何需要修改的地方。", 13, { affinity = { "romance", 1 } }),
        Choice("zhou_needed_thanks", "谢谢你让我学会自己练", "他点头。这次没有顺便推荐进阶课程。", 11, { affinity = { "friend", 1 } }),
    }, { type = "DEEP", storyStage = 18, priority = 112,
        conditions = { minTrust = 70, requiredEvents = { "zhou_coach_body" } } }),

    Event("zhou_career_upgrade", "《周教练离职通知》", [[周开单消失后，前台贴出一张通知。

因个人职业规划调整，周教练已正式离职。

通知没有写销售冠军，也没有写那张大额课程合同。

真正的原因只存在于你已经看过的订单备注里。]], {
        Choice("zhou_upgrade_notice", "看完通知", "门店完成了离职流程，没有处理任何关系善后。", 0, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "left_old_gym", value = true },
        } }),
    }, { type = "COMMON", locationIds = { "gym" }, occupiesMajorSlot = false,
        postExitEvent = true,
        ignoreLocationAvailability = true, conditions = {
            requiredFlags = { romance_fraud_revealed = true },
            requiredEvents = { "zhou_last_sale" },
        } }),

    Event("zhou_new_feed", "《新的朋友圈》", [[周开单发布了新工作室宣传照。
他穿着宽松黑色上衣，双手抱胸。

文案：真正的改变，从信任开始。

朋友圈评论：“周教练最近自己练得怎么样？”

周开单回复：“教练的价值不在自己练得多好。”

五分钟后，这条评论消失了。]], {
        Choice("zhou_feed_like", "不点赞，也不追问", "他的朋友圈继续提供专业服务，没有提供正面照。", 4),
    }, { type = "COMMON", locationIds = { "gym" }, occupiesMajorSlot = false,
        postExitEvent = true,
        ignoreLocationAvailability = true, conditions = { requiredFlags = { left_old_gym = true },
            requiredEvents = { "zhou_career_upgrade" } } }),

    Event("zhou_old_member", "《旧会员》", [[有人在健身房提起周开单。

旧会员甲：“他人其实挺好的，就是特别会让你续课。”

旧会员乙：“我最瘦的时候就是他带的。”

她停了一下。

旧会员乙：“也是我最怕吃饭的时候。”]], {
        Choice("zhou_member_remember", "记住这两句话可以同时成立", "真实效果与真实伤害被记在同一张旧会员档案里。", 4),
    }, { type = "COMMON", locationIds = { "gym" }, occupiesMajorSlot = false,
        postExitEvent = true,
        ignoreLocationAvailability = true, conditions = {
            requiredEvents = { "zhou_new_feed" },
        } }),

    Event("zhou_last_photo", "《最后一张照片》", [[你偶然翻到周开单最后替你拍的照片。

没有灯光，没有角度，没有收腹。

照片里的你不像一个成功案例，只是一个训练结束、有些疲惫，但身体属于自己的人。

照片下面没有评价。

周开单第一次没有告诉你，还需要改变哪里。]], {
        Choice("zhou_photo_keep", "保留原图", "这一次，原图就是最终版本。", 6, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "last_photo_kept", value = true },
        } }),
    }, { type = "DEEP", locationIds = { "gym" }, priority = 96,
        postExitEvent = true,
        ignoreLocationAvailability = true, conditions = {
            requiredEvents = { "zhou_old_member" },
        } }),
}

return { Events = Events }
