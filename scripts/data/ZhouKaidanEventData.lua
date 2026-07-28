local NPC_ID = "zhou_kai_dan"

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
    for _, effect in ipairs(options.extra or {}) do table.insert(effects, effect) end
    return effects
end

local function Choice(id, text, feedback, relation, options)
    options = options or {}
    return {
        id = id, text = text,
        resultText = {
            "周开单关系 " .. ((relation or 0) >= 0 and "+" or "") .. tostring(relation or 0),
            feedback,
        },
        effects = Effects(relation, options),
        relationshipRoute = options.relationshipRoute,
        consequenceHint = options.consequenceHint,
        deferEventCompletion = options.deferEventCompletion,
    }
end

local function Event(id, title, body, choices, options)
    options = options or {}
    return {
        id = id, title = title, body = body,
        category = "npc", source = "npc", eventCategory = "NPC_EVENT",
        eventNpcId = NPC_ID, eventBadge = "♟ 人物事件",
        handlingPriority = options.handlingPriority or "normal",
        type = options.type or "STORY",
        npcIds = options.npcIds or { NPC_ID },
        locationIds = options.locationIds or { "gym", "commercial_gym" },
        priority = options.priority or 76,
        occupiesMajorSlot = options.occupiesMajorSlot ~= false,
        earliestMonth = options.earliestMonth or 1,
        preferredMonth = options.preferredMonth or options.earliestMonth or 1,
        expireMonth = options.expireMonth or 2400,
        canDefer = true,
        storyStage = options.storyStage,
        conditions = options.conditions or {},
        revealedFlags = options.revealedFlags,
        relationshipNode = options.relationshipNode == true,
        relationshipNodeText = options.relationshipNodeText,
        openingCandidate = options.openingCandidate == true,
        ignoreLocationAvailability = options.ignoreLocationAvailability == true,
        repeatable = options.repeatable,
        choices = choices,
    }
end

local Events = {
    Event("zhou_intro", "《你先别乱练》", [[你第一次走进自由力量区。
手刚碰到哑铃，一个穿紧身教练服的男人便出现在身后。

“你是想减脂还是塑形？”

你说只是想随便练练。他摇头：“健身最怕随便练。”
他让你站直、收腹、转身，随后围着你走了一圈。

“你整体条件很好。就是体脂稍微高一点，臀线没出来，肩膀也有点内扣。”

他还不知道你的名字，但已经知道你哪里需要购买课程。]], {
        Choice("zhou_intro_decline", "我只是想自己练", "“当然。先做个免费体态评估。”免费两个字没有让他后退。", 5),
        Choice("zhou_intro_name", "你先告诉我你叫什么", "“周开单。开单的开，开单的单。”这名字很难被误解。", 7),
        Choice("zhou_intro_assess", "那你说说我该怎么练", "他熟练地打开体验课预约表。", 6, { affinity = { "friend", 1 } }),
    }, { type = "INTRO", priority = 205, occupiesMajorSlot = false,
        openingCandidate = true, conditions = { introCompleted = false } }),

    Event("zhou_old_abs", "《三年前的腹肌》", [[前台后面挂着一张教练介绍。
照片里的周开单赤裸上身，腹肌清晰得像某种已经停止发行的货币。

你转头看向本人。他正坐在前台吃盖饭。

“那是以前比赛状态。”

你问他参加过什么比赛。

“没上台。但是状态已经到了。”

他说完，把最后一块红烧肉夹进嘴里。]], {
        Choice("zhou_abs_stage", "所以那是备赛照？", "“准比赛状态。行业里都懂。”", 5),
        Choice("zhou_abs_rice", "盖饭看起来不错", "他把菜单推给你，又提醒少吃半碗米饭。", 6),
    }, { storyStage = 1, conditions = { introCompleted = true,
        minMonthsSinceIntroduction = 1, requiredEvents = { "zhou_intro" } } }),

    Event("zhou_not_too_heavy", "《女生不要练太重》", [[你准备给深蹲加重量。
周开单从另一位客户身边走过来。

“女生不用追求那么重。你要的是线条，不是块头。”

他拿掉两片杠铃片，换成一根弹力带，让你做二十次侧向行走。

你的臀中肌开始燃烧。他满意地点头：“感觉到了吧？塑形就是要精准。”

不远处，他自己的深蹲鞋已经在储物柜里放了八个月。]], {
        Choice("zhou_heavy_keep", "把杠铃片装回去", "他不太赞成，但开始认真看你的动作。", 7, { affinity = { "friend", 1 } }),
        Choice("zhou_heavy_band", "先把弹力带做完", "周开单获得了一次精准塑形的职业确认。", 5),
        Choice("zhou_heavy_shoes", "问他的深蹲鞋还用不用", "“最近主要在做功能性恢复。”", 6),
    }, { storyStage = 2, conditions = { minMonthsSinceIntroduction = 2,
        requiredEvents = { "zhou_old_abs" } } }),

    Event("zhou_class_is_training", "《带课就是训练》", [[你问周开单今天练什么。

“已经练过了。上午两节臀腿，中午陪会员走坡度，下午拉伸，晚上三节体验课。”

“我们教练一天走两万步，根本不需要额外有氧。”

说这句话时，他靠在史密斯架上揉腰。

他的运动手表显示：今日训练时间，零分钟。]], {
        Choice("zhou_class_watch", "把手表界面指给他看", "“手表不懂带课的强度。”", 6),
        Choice("zhou_class_rest", "腰不舒服就坐一会儿", "他坐了三分钟，又去接待一名路过的人。", 8, { affinity = { "friend", 1 } }),
    }, { storyStage = 3, conditions = { minMonthsSinceIntroduction = 3,
        requiredEvents = { "zhou_not_too_heavy" } } }),

    Event("zhou_best_angle", "《最佳角度》", [[训练结束，你随手拍了一张镜子照片。
周开单看了一眼：“这个角度把自己拍胖了。”

他接过手机，让你侧身、收腹、肩膀往后，又把顶灯调暗一排。

照片里的你腰细了，肩宽了，臀部也突然拥有了职业规划。

“你看，你条件真的很好。再减三公斤，完全不一样。”

你第一次觉得自己或许真能变好看，也第一次觉得三公斤成了必须解决的问题。]], {
        Choice("zhou_angle_save", "保存这张照片", "照片很好看。你开始重新检查镜子里的自己。", 6, { affinity = { "romance", 1 } }),
        Choice("zhou_angle_normal", "再拍一张不收腹的", "周开单停了一下，还是替你按下快门。", 9, { affinity = { "friend", 2 } }),
    }, { storyStage = 4, conditions = { minMonthsSinceIntroduction = 4,
        requiredEvents = { "zhou_class_is_training" } } }),

    Event("zhou_just_persist", "《你只是没有坚持》", [[你告诉周开单，最近工作很累、睡眠不足、晚上总是很饿。

他认真听完：“我懂。但减脂就是要坚持。”

他取消一部分主食，增加二十分钟有氧，在计划表底部写下：不要为自己找借口。

当晚十一点半，他仍在给二十三个潜在客户发送同一句话：

“最近练得怎么样？”]], {
        Choice("zhou_persist_follow", "照新计划执行", "你获得了更严格的计划，没有获得更多睡眠。", 5, { stateDelta = { "energy", -2 } }),
        Choice("zhou_persist_sleep", "先把睡眠补回来", "“也行。”他第一次没有把暂停解释成放弃。", 9, { stateDelta = { "energy", 3 }, affinity = { "friend", 1 } }),
    }, { storyStage = 5, conditions = { minMonthsSinceIntroduction = 5,
        requiredEvents = { "zhou_best_angle" } } }),

    Event("zhou_success_case", "《成功案例》", [[周开单问你能不能拍一组对比照。
他说只是记录变化，不会乱发。

第二天，你在健身房宣传账号上看见了自己。脸被裁掉，腰被拉长了一点。

配文是：普通上班族，两个月重获新生。

你不记得自己什么时候失去过生命。]], {
        Choice("zhou_case_remove", "让他立刻删除", "他删了，并第一次认真道歉。", 8, { affinity = { "friend", 2 } }),
        Choice("zhou_case_credit", "至少把同意流程补上", "他补了一份授权表，仿佛问题主要出在文件缺失。", 5),
        Choice("zhou_case_keep", "算了，照片确实好看", "成功案例继续存在，你开始怀疑原图是否不够成功。", 3, { affinity = { "romance", 1 } }),
    }, { type = "DEEP", storyStage = 6, priority = 92,
        conditions = { minTrust = 25, minMonthsSinceIntroduction = 6,
            requiredEvents = { "zhou_just_persist" } } }),

    Event("zhou_stopped_training", "《教练，你怎么不练了》", [[快闭店时，周开单一个人坐在器械区。
今天没有客户，也没有人需要拍照。

你问他为什么不趁现在训练。

“有点累。上次认真练……上个月吧。”

前台同事提醒：“你上个月也这么说。”

他低头整理客户照片。照片里每个人都比上个月更瘦，只有他的身体停在三年前。]], {
        Choice("zhou_stopped_together", "陪他随便练一点", "他练了四组，没有录像，也没有计算能不能发朋友圈。", 10, { affinity = { "friend", 2 } }),
        Choice("zhou_stopped_rest", "今天累就别证明什么", "他看了你一会儿，第一次把没练记成休息。", 9, { affinity = { "romance", 1 } }),
    }, { storyStage = 7, priority = 94, conditions = { minTrust = 35,
        minMonthsSinceIntroduction = 7, requiredEvents = { "zhou_success_case" } } }),

    Event("zhou_old_weight", "《旧重量》", [[你在储物柜底部发现一条写着周开单名字的旧腰带。

他说自己以前深蹲过一百六十公斤。你问现在还能蹲多少。

热身到八十时，他已经开始喘。一百公斤下去以后，他在底部停了很久，最后把杠铃放回保护杆。

“今天状态不好。”

过了一会儿，他坐在地上笑了。

“其实不是没时间练。是退步以后，就不太想练了。”]], {
        Choice("zhou_weight_no_proof", "退步也不用向谁证明", "他把腰带留在外面，没有重新塞回柜底。", 11, { affinity = { "friend", 2 } }),
        Choice("zhou_weight_restart", "下次从八十重新练", "“八十是不是太轻？”他说完又笑了，“行。”", 10, { affinity = { "romance", 1 } }),
    }, { type = "DEEP", storyStage = 8, priority = 102, conditions = {
        minTrust = 45, minMonthsSinceIntroduction = 8,
        requiredEvents = { "zhou_stopped_training" },
    } }),

    Event("zhou_relationship_route", "《今天不开单》", [[周开单约你吃饭。地点不是轻食店。
他点了炒饭、烤串和甜饮料。

吃到一半，他习惯性地问你最近体重多少。你看着他。

“算了。”他改口，“你最近开心吗？”

这个问题说得很生疏，像一个长期教别人收腹的人，第一次尝试让别人正常呼吸。]], {
        Choice("zhou_route_friend", "以后见面都不用开单", "你们聊了很久。他没有推荐课程，也没有拍照。", 12, {
            affinity = { "friend", 3 }, relationshipRoute = "friend",
            consequenceHint = "关系将锁定为挚友",
            extra = {
                { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 70 },
                { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" },
                { type = "SET_NPC_STATE", npcId = NPC_ID, value = "和你吃饭时会努力不问体重，也不推荐课程。" },
            },
        }),
        Choice("zhou_route_lover", "我想认识那个不开单的你", "他看了你很久，第一次没有立刻给出标准答案。", 12, {
            affinity = { "romance", 3 }, relationshipRoute = "lover",
            consequenceHint = "关系将锁定为恋人",
            extra = {
                { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 70 },
                { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "LOVER" },
                { type = "SET_NPC_STATE", npcId = NPC_ID, value = "很会照顾你的身体，却还在学习怎样表达自己的愿望。" },
            },
        }),
        Choice("zhou_route_wait", "先吃完这顿饭", "今天不开单，也暂时不定义关系。", 0, {
            deferEventCompletion = true,
            extra = { { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 69 } },
        }),
    }, { type = "FINAL", storyStage = 9, priority = 130,
        relationshipNode = true,
        relationshipNodeText = "一个长期教别人收腹的人，第一次尝试让你正常呼吸。",
        conditions = { minTrust = 55, minMonthsSinceIntroduction = 9,
            requiredEvents = { "zhou_old_weight" } } }),

    Event("zhou_friend_no_value", "《没有价值的人》", [[周开单说，他最怕健身房淡季。

没有新客，就没有体验课；没有体验课，就没有业绩。没有业绩，所有人会突然发现，他只是一个普通人。

你说普通人也可以被喜欢。

“那得先认识很久吧。成年人哪有那么多时间认识一个没价值的人。”

你不知道他是在谈客户，还是在谈自己。]], {
        Choice("zhou_friend_stay", "我们已经认识很久了", "周开单沉默很久：“这个不算业绩，是吧？”", 12, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "route_followup_complete", value = true },
        } }),
    }, { type = "DEEP", storyStage = 10, priority = 108,
        conditions = { requiredRelationshipResult = "BEST_FRIEND",
            requiredEvents = { "zhou_relationship_route" } } }),

    Event("zhou_lover_exclusive", "《专属服务》", [[恋爱后，你几乎不需要自己拿手机。
周开单会记录训练、整理衣服、调整头发，并找到最合适的角度证明你很好看。

他从不忘你的体重、围度和训练计划，却会忘记自己连续三天没有吃正餐。

你问他想要什么。

“你开心就行。”

你继续问。他回答不出来。他擅长满足别人，却无法描述一个不用于成交的愿望。]], {
        Choice("zhou_lover_ask_again", "等他想出自己的愿望", "他第一次把这个问题带回家，而不是替你制定计划。", 11, { affinity = { "romance", 2 } }),
    }, { type = "DEEP", storyStage = 10, priority = 110,
        conditions = { requiredRelationshipResult = "LOVER",
            requiredEvents = { "zhou_relationship_route" } } }),

    Event("zhou_lover_weight", "《你最近是不是胖了》", [[你的体重上升两公斤，训练状态却更好，深蹲也突破了新重量。

周开单先夸你，然后捏了捏你的腰。

“最近是不是吃得有点多？”

你问他现在是男朋友，还是教练。

他愣了一下：“有区别吗？”

房间安静下来。他终于意识到，自己从来没有真正学会停止工作。]], {
        Choice("zhou_lover_boundary", "有区别。现在先做男朋友", "他收回手：“好。新重量很厉害。”这次没有附加修改意见。", 12, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "route_followup_complete", value = true },
        } }),
        Choice("zhou_lover_honest", "告诉他这句话让我不舒服", "他没有解释专业判断，只说：“对不起。”", 11, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "route_followup_complete", value = true },
        } }),
    }, { type = "DEEP", storyStage = 11, priority = 112,
        conditions = { requiredRelationshipResult = "LOVER",
            requiredEvents = { "zhou_lover_exclusive" } } }),

    Event("zhou_everyone_cuts", "《减脂塑形》", [[健身房推出新活动。传单写着：减脂、塑形、体态改善。

很瘦的人来咨询，周开单说再减一点线条会更好。
体重正常的上班族来咨询，他说先减脂再塑形。
力量训练多年的女生来咨询，他说肌肉有点厚，可以先减脂。

无论谁来到这里，答案似乎都是减脂。

因为减脂最容易被看见，也最容易被拍成两张照片。]], {
        Choice("zhou_cuts_question", "有没有人不需要减脂？", "周开单张了张嘴，第一次没有马上生成销售方案。", 10),
        Choice("zhou_cuts_leave", "把传单放回桌上", "减脂塑形仍在营业，但这个答案开始显得不够万能。", 8),
    }, { storyStage = 12, priority = 98, conditions = {
        requiredFlags = { route_followup_complete = true },
        requiredEvents = { "zhou_relationship_route" },
    } }),

    Event("zhou_coach_body", "《教练的身体》", [[周开单的新制服有些紧。
一名新会员随口问：“教练，你也是增肌期吗？”

“对。”

会员离开后，他没有立刻放松腹部。

你突然发现，他教别人减脂塑形并不只为开单。
他也相信，只要身体不够好，就必须继续修改。

他把这种信念卖给所有人，包括自己。]], {
        Choice("zhou_body_breathe", "让他先正常呼吸", "他慢慢松开腹部。镜子没有因此报警。", 12, { affinity = { "friend", 1 } }),
        Choice("zhou_body_uniform", "制服不合适就换一件", "这个解决方案简单得不符合他的职业习惯。", 9),
    }, { type = "DEEP", storyStage = 13, priority = 105,
        conditions = { minTrust = 65, requiredEvents = { "zhou_everyone_cuts" } } }),

    Event("zhou_no_longer_needed", "《已经不需要我了》", [[你开始自己安排训练，不再每天汇报体重，照片也不再发给周开单检查。

你吃得更多，力量上涨，身体不再一直保持拍照状态。

“你现在已经不需要我了。”

他说教练最大的成功就是会员独立。这句话很专业，专业得没有留下一点私人情绪。

当天晚上，他替你拍了最后一张照片。没有让你收腹，也没有调整灯光。]], {
        Choice("zhou_needed_person", "我不需要教练，但还需要你", "他看了照片很久，没有指出任何需要修改的地方。", 13, { affinity = { "romance", 1 } }),
        Choice("zhou_needed_thanks", "谢谢你让我学会自己练", "他点头。这次没有顺便推荐进阶课程。", 11, { affinity = { "friend", 1 } }),
    }, { type = "DEEP", storyStage = 14, priority = 112,
        conditions = { minTrust = 70, requiredEvents = { "zhou_coach_body" } } }),

    Event("zhou_career_upgrade", "《周教练职业升级通知》", [[某天，周开单的储物柜空了。
前台说他去了一家新工作室，待遇更高、提成更多，老板承诺让他做店长。

下午，你收到一条格式完整得像群发的消息：

“最近因为个人发展原因离开原门店。感谢一直以来的支持和信任。”

最后还有一句：

“你现在这样就很好，别再减了。”

你不知道这一句是不是只有你收到。]], {
        Choice("zhou_upgrade_reply", "祝周教练职业升级", "他回复一个握手表情，又单独发来：“有事找我，不用买课。”", 10, { extra = {
            { type = "SET_NPC_LOCATIONS", npcId = NPC_ID, value = {} },
            { type = "SET_NPC_AVAILABILITY", npcId = NPC_ID, temporarilyUnavailable = true },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "left_old_gym", value = true },
            { type = "SET_NPC_STATE", npcId = NPC_ID, value = "已离开原门店，在新工作室继续寻找最佳角度。" },
        } }),
    }, { type = "FINAL", storyStage = 15, priority = 138,
        conditions = { minTrust = 70, requiredEvents = { "zhou_no_longer_needed" } } }),

    Event("zhou_new_feed", "《新的朋友圈》", [[周开单发布了新工作室宣传照。
他穿着宽松黑色上衣，双手抱胸。

文案：专注女性减脂塑形七年。

有人问：“周教练最近自己练得怎么样？”

他回复：“教练的价值不在自己练得多好。”

五分钟后，这条评论消失了。]], {
        Choice("zhou_feed_like", "不点赞，也不追问", "他的朋友圈继续提供专业服务，没有提供正面照。", 4),
    }, { type = "COMMON", locationIds = { "gym" }, occupiesMajorSlot = false,
        ignoreLocationAvailability = true, conditions = { requiredFlags = { left_old_gym = true },
            requiredEvents = { "zhou_career_upgrade" } } }),

    Event("zhou_old_member", "《旧会员》", [[有人在健身房提起周开单。

“他人其实挺好的，就是特别会让你续课。”

另一个人说：“我最瘦的时候就是他带的。”

她停了一下。

“也是我最怕吃饭的时候。”]], {
        Choice("zhou_member_remember", "记住这两句话可以同时成立", "真实效果与真实伤害被记在同一张旧会员档案里。", 4),
    }, { type = "COMMON", locationIds = { "gym" }, occupiesMajorSlot = false,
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
        ignoreLocationAvailability = true, conditions = {
            requiredEvents = { "zhou_old_member" },
        } }),
}

return { Events = Events }
