local NPC_ID = "bi_yi"
local KUN_ID = "kun_kun"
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
    for _, effect in ipairs(options.extra or {}) do table.insert(effects, effect) end
    return effects
end

local function Choice(id, text, feedback, relation, options)
    options = options or {}
    return {
        id = id, text = text,
        resultText = {
            "毕仪关系 " .. ((relation or 0) >= 0 and "+" or "") .. tostring(relation or 0),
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
        locationIds = options.locationIds or { "gym" },
        priority = options.priority or 74,
        occupiesMajorSlot = options.occupiesMajorSlot ~= false,
        earliestMonth = options.earliestMonth or 1,
        preferredMonth = options.preferredMonth or options.earliestMonth or 1,
        expireMonth = options.expireMonth or 2400,
        canDefer = true,
        storyStage = options.storyStage,
        conditions = options.conditions or {},
        revealedFlags = options.revealedFlags,
        awarenessReveals = options.awarenessReveals,
        relationshipNode = options.relationshipNode == true,
        relationshipNodeText = options.relationshipNodeText,
        bypassMidStageGate = options.bypassMidStageGate == true,
        repeatable = options.repeatable,
        trigger = options.trigger,
        locationId = options.locationId,
        eventType = options.eventType,
        choices = choices,
    }
end

local Events = {
    Event("biyi_intro", "《一种不公平的自然现象》", [[昆坤站在器械区，远距离观察一个陌生女人。
昆坤：“她练多久了？”
你：“一年。”
昆坤：“严格控碳？”
你：“正常吃。”
昆坤：“每天两练？”
你：“每周四次。”

她穿着短裤和一双拉到小腿中间的袜子。腰很细，臀腿却明显比上半身更有分量。
昆坤问她为什么每次都穿这么高的袜子。
毕仪：“腿粗。”
昆坤看了一眼：“你知道这里有多少人专门花钱练成这样吗？”
毕仪：“知道。”
毕仪：“但他们不是我。”

昆坤问她到底怎么练的。
毕仪：“不知道。”
毕仪：“我好像随便练练就大了。”
昆坤转向你：“这个人不能继续留在自然组。”]], {
        Choice("biyi_intro_greet", "过去打个招呼", "解锁人物：毕仪。昆坤首次遭遇基因霸凌。", 5, { extra = {
            { type = "ADD_RELATION", npcId = KUN_ID, value = 1 },
            { type = "ADD_NPC_FLAG", npcId = KUN_ID, key = "gene_bullied_by_biyi", value = true },
        } }),
        Choice("biyi_intro_ask", "问她到底怎么练的", "毕仪：“正常练。”这个答案没有帮助任何人。", 6),
    }, { type = "INTRO", npcIds = { NPC_ID, KUN_ID }, priority = 92,
        occupiesMajorSlot = false, bypassMidStageGate = true,
        conditions = {
            introCompleted = false,
            requiredIntroducedNpcIds = { KUN_ID },
            requiredUnintroducedNpcIds = { NPC_ID },
        } }),

    Event("biyi_negative_training_days", "《负三天训练记录》", [[昆坤的训练软件显示：本月训练次数 0，深蹲最高重量 100kg，连续训练 -3 天。
毕仪看了一眼：“时区错了。磅转公斤转了两次。日期没有排序。”
昆坤：“她是后端。肌肉和代码都长得很快。”
毕仪：“代码不会自己长。”
昆坤：“你肌肉会。”]], {
        Choice("biyi_days_fact", "让事实继续伤害昆坤", "毕仪印象：事实比安慰重要。", 6),
        Choice("biyi_days_fix", "请她顺手修一下", "毕仪：“没有需求单。”但她还是指出了第四个错误。", 7),
    }, { storyStage = 1, conditions = { introCompleted = true,
        minMonthsSinceIntroduction = 1, requiredEvents = { "biyi_intro" } } }),

    Event("biyi_everyone_creatine", "《所有人都吃了肌酸》", [[昆坤翻出毕仪一年前的照片。那时她只是普通上班族。
一年后，她的肩背像已经参与过三次赛季。
昆坤：“你吃了什么？”
毕仪：“肌酸。”
昆坤：“这里所有人都吃了肌酸！”
毕仪：“那应该不是肌酸。”]], {
        Choice("biyi_creatine_comfort", "提醒昆坤少比较", "昆坤当天只偷偷多练了三组。", 6, { extra = {
            { type = "ADD_NPC_FLAG", npcId = KUN_ID, key = "comparison_heart", value = true },
        } }),
        Choice("biyi_creatine_more", "问还有没有别的秘诀", "毕仪：“睡觉。”空气再次停止流动。", 7),
    }, { storyStage = 2, conditions = { minMonthsSinceIntroduction = 2,
        requiredEvents = { "biyi_negative_training_days" } } }),

    Event("biyi_low_fat_acquitted", "《低体脂无罪释放》", [[昆坤坚信毕仪的低体脂一定会付出代价。
昆坤：“怕冷？”
毕仪：“没有。”
昆坤：“没精神？”
毕仪：“没有。”
昆坤：“睡不好？”
毕仪：“偶尔。因为凌晨发布。”
她的体脂没有影响健康。只有互联网影响了。]], {
        Choice("biyi_low_fat_backend", "确认后端才是基础病", "毕仪认为这个诊断基本准确。", 7),
        Choice("biyi_low_fat_kun", "让昆坤接受无罪判决", "昆坤保留上诉权。", 5),
    }, { storyStage = 3, revealedFlags = { low_fat_healthy_survivor = true },
        conditions = { minMonthsSinceIntroduction = 3,
            requiredEvents = { "biyi_everyone_creatine" } } }),

    Event("biyi_casual_tutorial", "《随便练练教学失败》", [[毕仪的腿围又增加了一点。
她照镜子时没有表现出高兴，只把小腿袜往上拉了拉。
昆坤：“你是不是又长了？”
毕仪：“可能。”
昆坤：“你怎么不高兴？”
毕仪看着自己的腿：“长的位置不符合个人需求。”
昆坤：“你身体还有需求评审？”
毕仪：“目前没有通过。”

毕仪认真讲了训练频率、渐进负荷、饮食和睡眠。
有人记了两页，最后问：“最关键的是什么？”
毕仪沉默很久：“可能是身体比较愿意长。”
周围空气停止流动。
毕仪试图补救：“努力也有用。”
没有人得到安慰。]], {
        Choice("biyi_tutorial_honest", "至少她很诚实", "健身房称号：努力主义破坏者。", 8),
        Choice("biyi_tutorial_translate", "替她翻译成坚持就有用", "毕仪：“不完全准确。”", 5),
    }, { storyStage = 4, conditions = { minMonthsSinceIntroduction = 4,
        requiredEvents = { "biyi_low_fat_acquitted" } } }),

    Event("biyi_gym_completed", "《健身房已经被她做完了》", [[毕仪按计划完成所有训练，然后坐在那里看空气。
毕仪：“最近的问题都比较简单。”
昆坤从旁边经过：“你说话前能不能确认附近有没有人？”
第二天，她发来一个陌生地址。
毕仪：“周末有空吗？”
毕仪：“去爬墙。”]], {
        Choice("biyi_gym_climb", "接受攀岩邀请", "一个不能靠增肌速度自动解决的问题出现了。", 9),
    }, { storyStage = 5, priority = 95, conditions = { minMonthsSinceIntroduction = 5,
        requiredEvents = { "biyi_casual_tutorial" } } }),

    Event("biyi_unlock_climbing", "《人类决定爬墙》", [[毕仪站在攀岩墙下，研究五颜六色的支点。
工作人员解释完规则。毕仪点头：“明白了。”
第一次上墙，她爬到一半就掉了下来。
她躺在保护垫上，看起来异常满意。
毕仪：“这个不错。不会因为肩膀长得快，就自动通过。”

第二次尝试时，教练让她不要只用手拉：“用腿蹬。”
毕仪踩稳支点，依靠异常充足的腿部力量站了起来。
下来以后，她低头看了一眼自己的小腿袜。
毕仪：“粗得暂时有一点用。”]], {
        Choice("biyi_climbing_unlock", "陪她重新排队", "解锁地点：攀岩馆。毕仪开始攀岩。", 10, { extra = {
            { type = "UNLOCK_TRAINING_LOCATION", value = "climbing_gym" },
            { type = "SET_NPC_LOCATIONS", npcId = NPC_ID,
                value = { "gym", "commercial_gym", "climbing_gym" } },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "climbing_started", value = true },
        } }),
    }, { locationIds = { "gym" }, storyStage = 6, priority = 110,
        conditions = { requiredEvents = { "biyi_gym_completed" },
            requiredTrainingLocationCondition = "climbing_gym" } }),

    Event("biyi_climbing_timeout", "《终于有东西不惯着她》", [[毕仪会因为重心错误掉下来，也会因为手脚顺序错误在墙上形成一个结。
昆坤：“你现在像一个被挂起的后端请求。”
毕仪：“还没有超时。”
三秒后，她掉了下来。
毕仪：“现在超时了。”她重新排队。]], {
        Choice("biyi_timeout_retry", "替她保留重试队列", "毕仪喜欢上了不会自动通过的东西。", 8),
        Choice("biyi_timeout_log", "建议先查看错误日志", "毕仪：“日志显示：人掉了。”", 7),
    }, { locationIds = { "climbing_gym" }, locationId = "climbing_gym",
        trigger = "LOCATION_VISIT", eventType = "NPC_STORY", storyStage = 7,
        conditions = { minMonthsSinceIntroduction = 7,
            requiredEvents = { "biyi_unlock_climbing" } } }),

    Event("biyi_route_not_decree", "《路线不是圣旨》", [[毕仪提前看过攻略，真正上墙时却换了支点，从另一侧登顶。
毕仪：“视频里的人比我高。照抄会卡住。”
毕仪看着墙面：“计划应该服务身体，不是让身体服从计划。”
偏离幅度只有二十厘米，但已经属于重大版本更新。]], {
        Choice("biyi_route_update", "批准这次版本更新", "毕仪的生活模式出现了一点 P 倾向。", 9, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "life_p_tendency", value = true },
        } }),
    }, { locationIds = { "climbing_gym" }, locationId = "climbing_gym",
        trigger = "LOCATION_VISIT", eventType = "NPC_STORY", storyStage = 8,
        conditions = { minMonthsSinceIntroduction = 8,
            requiredEvents = { "biyi_climbing_timeout" } } }),

    Event("biyi_spreadsheet_cannot_heal", "《表格无法治疗人体》", [[一次攀岩后，问题在第三天获得长期居留权。
毕仪建立恢复表格：疼痛等级、活动范围、预计复攀日期、复攀失败后的新预计日期。
表格结构完整，条件格式清晰。
身体拒绝接入。]], {
        Choice("biyi_sheet_rest", "让表格先停止催她", "毕仪暂停攀岩。伤病被正式写入人物记录。", 10, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "climbing_injury", value = true },
            { type = "SET_NPC_STATE", npcId = NPC_ID, value = "攀岩暂停。恢复表格正在被身体拒绝执行。" },
            { type = "SET_NPC_LOCATIONS", npcId = NPC_ID,
                value = { "gym", "commercial_gym" } },
        } }),
        Choice("biyi_sheet_more", "帮她增加一列实际感受", "这列暂时没有可用的数据类型。", 8),
    }, { type = "DEEP", locationIds = { "climbing_gym" }, locationId = "climbing_gym",
        trigger = "LOCATION_VISIT", eventType = "NPC_STORY", storyStage = 9, priority = 110,
        conditions = { minTrust = 35, minMonthsSinceIntroduction = 9,
            requiredEvents = { "biyi_route_not_decree" } } }),

    Event("biyi_talent_department", "《天赋部门拒绝受理》", [[两周后，毕仪仍然疼。一个月后，她还是不能回到墙上。
昆坤：“你天赋那么好，恢复肯定也比别人快。”
毕仪摇头：“不是同一个部门。”
身体天赋没有提供全天候售后。]], {
        Choice("biyi_talent_stay", "陪她接受部门间不互通", "毕仪第一次允许恢复没有明确期限。", 10),
        Choice("biyi_talent_kun", "让昆坤停止提交工单", "昆坤的安慰请求被关闭。", 7),
    }, { type = "DEEP", storyStage = 10, conditions = { minTrust = 40,
        minMonthsSinceIntroduction = 10, requiredEvents = { "biyi_spreadsheet_cannot_heal" } } }),

    Event("biyi_losing_wanted_body", "《正在失去别人想要的东西》", [[无法正常训练后，毕仪的肌肉量开始下降。
停训一段时间后，她的腿围真的小了一点。
有人安慰她：“至少腿变细了。”
毕仪看着镜子。那明明是她以前想要的变化。
毕仪：“但是不能带我上墙了。”

别人替她惋惜：“你好不容易练成这样的。”
毕仪看着镜子：“如果一个身体不再好用，还需要喜欢吗？”
这是她第一次提出一个没有标准答案的问题。]], {
        Choice("biyi_body_like", "身体不必先有用才值得喜欢", "这个答案无法验证，但她决定暂时保留。", 14),
        Choice("biyi_body_here", "先陪它留在现在", "毕仪没有要求身体立刻恢复旧版本。", 12),
    }, { type = "DEEP", storyStage = 11, priority = 115,
        conditions = { minTrust = 45, minMonthsSinceIntroduction = 11,
            requiredEvents = { "biyi_talent_department" } } }),

    Event("biyi_no_rollback", "《不回滚》", [[毕仪删除了表格里的“恢复到受伤前”，改成“今天能做什么”。
散步、康复训练、轻重量、正常吃饭，不偷偷证明自己已经好了。
毕仪：“身体不是代码。旧版本也未必支持现在的人生。”]], {
        Choice("biyi_rollback_today", "和她完成今天能做的事", "毕仪开始与身体缓慢共处。", 12, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "no_rollback", value = true },
            { type = "SET_NPC_LOCATIONS", npcId = NPC_ID,
                value = { "gym", "commercial_gym", "climbing_gym" } },
        } }),
    }, { type = "DEEP", storyStage = 12, conditions = { minTrust = 50,
        minMonthsSinceIntroduction = 12, requiredEvents = { "biyi_losing_wanted_body" } } }),

    Event("biyi_unlock_cycling", "《骑车暂时没有墙》", [[毕仪推来一辆准备过度充分的自行车：车灯、补给、码表、工具、备用内胎，一件不少。
她依旧穿着短裤、小腿袜和头盔，路线规划了三套。
骑上坡时，她凭借强壮的臀腿迅速超过你。
你问：“现在还嫌腿粗吗？”
毕仪没有回头：“粗。但是能骑。”

毕仪：“路线已经规划了三套。防止发生没有发生的事情。”
骑到一半，道路施工。三套路线同时失效。
毕仪站在路边，第一次看起来像一个真正的人。]], {
        Choice("biyi_cycling_unlock", "和她现场决定第四条路线", "解锁地点：骑行道。毕仪开始骑行。", 11, { extra = {
            { type = "UNLOCK_TRAINING_LOCATION", value = "cycling_route" },
            { type = "SET_NPC_LOCATIONS", npcId = NPC_ID,
                value = { "gym", "commercial_gym", "climbing_gym", "cycling_route" } },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "cycling_started", value = true },
        } }),
    }, { locationIds = { "climbing_gym" }, locationId = "climbing_gym",
        trigger = "LOCATION_VISIT", eventType = "NPC_STORY", storyStage = 13, priority = 110,
        conditions = { minMonthsSinceIntroduction = 13,
            requiredEvents = { "biyi_no_rollback" },
            requiredTrainingLocationCondition = "cycling_route" } }),

    Event("biyi_plan_no_watermelon", "《计划不知道这里有西瓜》", [[毕仪计划骑四十公里。二十三公里时，路边有人卖西瓜。
她停车吃了两块。
你：“剩下十七公里呢？”
毕仪：“今天不骑了。”
你：“计划呢？”
毕仪看着西瓜：“计划不知道这里有西瓜。”]], {
        Choice("biyi_watermelon_stop", "陪计划外的西瓜坐四十分钟", "码表仍在等待。毕仪没有。", 11),
        Choice("biyi_watermelon_record", "把西瓜录成补给点", "毕仪：“不用。它可以只发生一次。”", 9),
    }, { locationIds = { "cycling_route" }, locationId = "cycling_route",
        trigger = "LOCATION_VISIT", eventType = "NPC_STORY", storyStage = 14,
        conditions = { minMonthsSinceIntroduction = 14,
            requiredEvents = { "biyi_unlock_cycling" } } }),

    Event("biyi_zero_kilometer", "《零公里的八十公里》", [[骑行结束后，毕仪发现忘记打开记录。手机显示：距离 0，均速 0，消耗 0。
昆坤建议根据地图补录：“那这次不就白骑了？”
毕仪：“腿知道。腿不需要上传。”
昆坤的世界观发生局部故障。]], {
        Choice("biyi_zero_legs", "相信腿的本地记录", "毕仪的生活模式已部分脱离数据库。", 13, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "life_off_database", value = true },
            { type = "ADD_RELATION", npcId = KUN_ID, value = 1 },
        } }),
    }, { type = "CROSS", npcIds = { NPC_ID, KUN_ID }, locationIds = { "cycling_route" },
        locationId = "cycling_route", trigger = "LOCATION_VISIT", eventType = "NPC_STORY",
        storyStage = 15, conditions = { minTrust = 55, minMonthsSinceIntroduction = 15,
            requiredEvents = { "biyi_plan_no_watermelon" } } }),

    Event("biyi_life_no_deploy", "《生活不走上线流程》", [[露斯发现毕仪周末经常临时骑车。
露斯：“你变 P 了？”
毕仪：“仅限生活。工作必须 J。”
露斯：“为什么？”
毕仪看向远方：“因为生产环境已经够 P 了。”
露斯第一次对后端产生同情。持续约六秒。]], {
        Choice("biyi_deploy_alliance", "记录跨公司生产事故同盟", "露斯与毕仪建立了六秒以上的职业理解。", 10, { extra = {
            { type = "ADD_RELATION", npcId = LU_SI_ID, value = 3 },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "production_incident_alliance", value = true },
        } }),
    }, { type = "CROSS", npcIds = { NPC_ID, LU_SI_ID }, locationIds = { "cycling_route" },
        locationId = "cycling_route", trigger = "LOCATION_VISIT", eventType = "NPC_STORY",
        storyStage = 16, priority = 3, occupiesMajorSlot = false,
        conditions = { requiredIntroducedNpcIds = { LU_SI_ID },
            requiredEvents = { "biyi_zero_kilometer" } } }),

    Event("biyi_unmapped_road", "《地图上没有的路》", [[毕仪发现一条地图上没有标记的小路。
她查看导航、分析路况、思考风险，然后把手机锁屏。
她仍然穿着那双小腿袜。
你问她现在穿它，是不是还为了遮腿。
毕仪低头看了一眼：“有一点。也穿习惯了。”
毕仪：“工作里不建议。但现在不是工作。”
晚上毕仪发来消息：“绕路了。”
过了一分钟，毕仪又发来一条：“没有造成事故。”]], {
        Choice("biyi_road_valid", "确认这次运行结果有效", "毕仪完成成长：工作模式 J，生活模式 P。", 13, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "growth_completed", value = true },
            { type = "SET_NPC_STATE", npcId = NPC_ID, value = "工作模式保持 J，生活允许 P，并继续偏离预计路线。" },
        } }),
    }, { type = "DEEP", locationIds = { "cycling_route" }, locationId = "cycling_route",
        trigger = "LOCATION_VISIT", eventType = "NPC_STORY", storyStage = 17,
        conditions = { minTrust = 60, requiredEvents = { "biyi_zero_kilometer" } } }),

    Event("biyi_relationship_route", "《位置是真的》", [[毕仪向你共享实时位置。
毕仪：“路线可能变化。位置是真的。”
骑到岔路口，毕仪问：“左边还是右边？”
这一次，她没有分析坡度、距离和补给点。]], {
        Choice("biyi_route_friend", "以后随便骑骑", "生活允许缺少需求文档。那天没有数据，但她后来记了很久。", 12, {
            affinity = { "friend", 2 }, relationshipRoute = "friend",
            consequenceHint = "关系将锁定为挚友，并解锁自由骑行记录",
            extra = {
                { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" },
                { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "free_cycling", value = true },
                { type = "SET_NPC_STATE", npcId = NPC_ID, value = "约你随便骑骑：不知道去哪，饿了回来。" },
            },
        }),
        Choice("biyi_route_lover", "和她一起选一条可能走错的路", "左边是一条死路。毕仪说：“选错了。回去。也挺正常。”", 12, {
            affinity = { "romance", 2 }, relationshipRoute = "lover",
            consequenceHint = "关系将锁定为恋人",
            extra = {
                { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "LOVER" },
                { type = "SET_NPC_STATE", npcId = NPC_ID, value = "与你共享真实位置。路线可能变化，关系不会因此失效。" },
            },
        }),
        Choice("biyi_route_wait", "先继续偏离，不定义关系", "毕仪接受需求暂不明确。", 0, {
            deferEventCompletion = true,
            extra = { { type = "SET_NPC_TRUST", npcId = NPC_ID, value = 69 } },
        }),
    }, { type = "FINAL", locationIds = { "cycling_route" }, locationId = "cycling_route",
        trigger = "LOCATION_VISIT", eventType = "NPC_STORY", priority = 135,
        relationshipNode = true,
        relationshipNodeText = "路线可能变化，位置是真的。她允许你决定是否进入没有需求文档的生活。",
        conditions = { minTrust = 65, requiredEvents = { "biyi_unmapped_road" } } }),

    Event("biyi_kun_angle", "《昆坤忘了找角度》", [[昆坤主动替毕仪拍照。
拍完后，昆坤看着照片说：“你这个不用找角度。”
这是他第一次没有先讨论灯光。

莱维在旁边补充：“照片主要反映皮下状态，真正要看动态神经表现。”
唐薄说自己去接水。]], {
        Choice("biyi_angle_photo", "确认照片确实不用找角度", "昆坤保留照片，没有重新调整灯光。", 6, { extra = {
            { type = "ADD_RELATION", npcId = KUN_ID, value = 2 },
        } }),
        Choice("biyi_angle_dynamic", "问什么是动态神经表现", "莱维开始解释。唐薄接水的时间明显延长。", 5),
        Choice("biyi_angle_water", "也去接水", "饮水区短暂成为本场最安全的位置。", 4),
    }, { type = "CROSS", npcIds = { NPC_ID, KUN_ID }, priority = 4,
        occupiesMajorSlot = false, conditions = {
            requiredIntroducedNpcIds = { NPC_ID, KUN_ID },
            minMonthsSinceIntroduction = 1,
        } }),

    Event("biyi_post_valid", "《运行结果有效》", [[毕仪看完本月记录。
毕仪：“工作任务基本按时完成。训练计划多次修改。生活偏离预计路线。”
毕仪想了一下：“未发现严重问题。建议继续偏离。”]], {
        Choice("biyi_valid_continue", "批准继续偏离", "本次生活变更无需重新上线。", 4),
    }, { type = "COMMON", locationIds = { "cycling_route" }, locationId = "cycling_route",
        trigger = "LOCATION_VISIT", eventType = "REPEAT", priority = 1,
        occupiesMajorSlot = false, repeatable = true,
        conditions = { requiredEvents = { "biyi_relationship_route" } } }),
}

return { Events = Events }
