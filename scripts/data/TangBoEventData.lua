local NPC_ID = "tang_bo"
local LEVI_ID = "levi"
local LU_SI_ID = "lu_si"

local function Effects(relation, options)
    options = options or {}
    local effects = {
        { type = "ADD_RELATION", npcId = NPC_ID, value = relation or 0 },
    }
    if options.affinity then
        table.insert(effects, {
            type = "ADD_NPC_AFFINITY", npcId = NPC_ID,
            key = options.affinity[1], value = options.affinity[2],
        })
    end
    if options.stateDelta then
        table.insert(effects, {
            type = "STATE_DELTA",
            target = "liveState." .. options.stateDelta[1],
            delta = options.stateDelta[2],
        })
    end
    for _, effect in ipairs(options.extra or {}) do table.insert(effects, effect) end
    return effects
end

local function Choice(id, text, feedback, relation, options)
    options = options or {}
    return {
        id = id,
        text = text,
        resultText = {
            "唐薄关系 " .. ((relation or 0) >= 0 and "+" or "") .. tostring(relation or 0),
            feedback,
        },
        effects = Effects(relation, options),
        relationshipRoute = options.relationshipRoute,
        consequenceHint = options.consequenceHint,
    }
end

local function LuSiIntroChoice(id, text, feedback, tangRelation, luSiRelation, impression, extra)
    local effects = {
        { type = "ADD_RELATION", npcId = NPC_ID, value = tangRelation or 0 },
        { type = "ADD_RELATION", npcId = LU_SI_ID, value = luSiRelation or 0 },
        { type = "SET_NPC_AWARENESS", npcId = LU_SI_ID, value = "INTRODUCED" },
        { type = "SET_NPC_STATE", npcId = LU_SI_ID, value = "对你的初始印象：" .. impression },
        { type = "ADD_NPC_FLAG", npcId = LU_SI_ID, key = "first_impression", value = impression },
    }
    for _, effect in ipairs(extra or {}) do table.insert(effects, effect) end
    return {
        id = id,
        text = text,
        resultText = {
            "解锁人物：露斯",
            "露斯对你的初始印象：" .. impression .. "。" .. feedback,
        },
        effects = effects,
    }
end

local function Event(id, title, body, choices, options)
    options = options or {}
    return {
        id = id,
        title = title,
        body = body,
        category = "npc",
        source = "npc",
        eventCategory = "NPC_EVENT",
        eventNpcId = NPC_ID,
        eventBadge = "♟ 人物事件",
        handlingPriority = options.handlingPriority or "normal",
        type = options.type or "STORY",
        npcIds = options.npcIds or { NPC_ID },
        locationIds = { "gym" },
        priority = options.priority or 70,
        occupiesMajorSlot = options.occupiesMajorSlot ~= false,
        earliestMonth = options.earliestMonth or 10,
        preferredMonth = options.preferredMonth or options.earliestMonth or 10,
        expireMonth = options.expireMonth or 2400,
        canDefer = true,
        storyStage = options.storyStage,
        conditions = options.conditions or {},
        revealedFlags = options.revealedFlags,
        relationshipNode = options.relationshipNode == true,
        relationshipNodeText = options.relationshipNodeText,
        awarenessReveals = options.awarenessReveals,
        repeatable = options.repeatable,
        choices = choices,
    }
end

local Events = {
    Event("tang_today_trained", "《今天又练了》", [[唐薄在镜子前调整了十四次站姿。
训练时间：四十分钟。拍照时间：二十二分钟。
离开健身房三分钟后，她发布动态：“今天又练了。”]], {
        Choice("tang_today_like", "给她点赞", "她几乎立刻看见了这个赞。", 3),
        Choice("tang_today_ask", "问她今天练了什么", "她想了想：“臀吧。应该。”", 5),
        Choice("tang_today_evidence", "研究照片里有没有器械", "没有。但镜子得到了充分使用。", 3),
    }, { earliestMonth = 10, storyStage = 1,
        conditions = { introCompleted = true, requiredEvents = { "tang_bo_intro" } } }),

    Event("tang_water_tank", "《大型饮水设备》", [[唐薄的大水壶占据了长凳中央。
她本人坐在旁边，只占了一小块。
“多喝水代谢才快。”她说完，拍了一张没喝水的照片。]], {
        Choice("tang_water_watch", "帮她看水壶", "你临时成为了饮水设备保安。", 4),
        Choice("tang_water_move", "提醒她挡住别人了", "她立刻拿走：“不好意思，我刚才没看到。”", 5),
        Choice("tang_water_lift", "问水壶练不练三大项", "唐薄：“它卧推可能比我强。”", 4),
    }, { earliestMonth = 11, conditions = { requiredEvents = { "tang_today_trained" } } }),

    Event("tang_ninety_eight", "《百分之九十八》", [[唐薄看着后台数据：“我账号其实挺普通的。”
她把屏幕递给你。男性粉丝占比：98%。
“也不知道为什么。”]], {
        Choice("tang_98_pretty", "可能因为你好看", "她满意地点头，然后又刷新了一次数据。", 4),
        Choice("tang_98_algorithm", "可能平台只推给男的", "她开始研究平台算法，终于看向了身体以外的问题。", 5),
        Choice("tang_98_two", "剩下的 2% 是谁？", "唐薄：“我妈和我小号。”", 4),
    }, { earliestMonth = 12, storyStage = 2, conditions = { requiredEvents = { "tang_water_tank" } } }),

    Event("tang_dm_daily", "《互联网搭讪日报》", [[唐薄训练间隙凑过来：“昨天又有人私信我。”
“一个问有没有男朋友，一个问练多久了，还有一个直接发了自己的腹肌。”
她划到下一条：“这个没有腹肌，还敢发。”]], {
        Choice("tang_dm_review", "陪她逐条点评", "你获得了互联网人体简历审核权。", 4, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "dm_review_unlocked", value = true },
        } }),
        Choice("tang_dm_bother", "问她会不会觉得烦", "她愣了一下：“有一点。但没人发也会怪怪的。”", 6),
        Choice("tang_dm_levi", "建议发给莱维学习", "唐薄：“不要制造新的社会问题。”", 4),
    }, { earliestMonth = 13, conditions = { requiredEvents = { "tang_ninety_eight" } } }),

    Event("tang_second_job", "《事业编下班后的第二份工作》", [[唐薄五点半准时下班，五点四十五到达健身房，五点五十补口红，六点开始寻找光线。
“我工作比较稳定。”她说，“所以我可以稳定地练不出东西。”]], {
        Choice("tang_job_regular", "夸她生活规律", "唐薄对这份稳定的夸奖很满意。", 5),
        Choice("tang_job_why", "问她为什么还坚持来", "“因为不来会胖。”她说得像在念一条已经执行很久的规章。", 7, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "fear_of_weight_revealed", value = true },
        } }),
        Choice("tang_job_clock", "你主要是来上班打卡的吧？", "她：“这个岗位没有编制。”", 4),
    }, { earliestMonth = 14, conditions = { requiredEvents = { "tang_dm_daily" } } }),

    Event("tang_total_sixty", "《总和六十》", [[唐薄突然想计算自己的三大项总和。
她认真加了一遍。刚好六十公斤。
她又加了一遍。还是六十。两年前也是这个数字。]], {
        Choice("tang_sixty_stable", "稳定也是一种实力", "她听出了你在对数字进行人道主义救援。", 3),
        Choice("tang_sixty_add", "你想不想加重量？", "“不要，我不想练壮。”", 6),
        Choice("tang_sixty_levi", "莱维热身都不止", "唐薄：“所以他现在像一只装满米饭的塑料袋。”", 5),
    }, { earliestMonth = 15, storyStage = 3, conditions = { requiredEvents = { "tang_second_job" } } }),

    Event("tang_lusi_medicine_ball", "《药球不是这么用的》", [[唐薄坐在药球上前后摩擦。
周围的人默契地移开视线。

不远处，一个短发女生对旁边戴眼镜的男生说：
“天啊，塑形小美又在练盆底肌了。”
“你小声点。”
“她听不见，她在看自己。”

你回头，正好和短发女生对上视线。
这是你第一次见到露斯。
她没和唐薄说过话，但显然观察她很久了。]], {
        LuSiIntroChoice("tang_lusi_ignore", "装作没听到",
            "你开始研究墙上的消防疏散图。", 0, 0, "没立场的人"),
        LuSiIntroChoice("tang_lusi_warn_tang", "小声提醒唐薄：“药球不是这么用的。”",
            "唐薄问你该怎么用。你也不知道。她默默把药球滚回去了。",
            3, 0, "爱管闲事的人", {
                { type = "ADD_SHARED_EXPERIENCE", npcId = NPC_ID, value = {
                    id = "medicine_ball_intervention", type = "CROSS",
                    text = "你提醒她药球不是这么用的，虽然你也不知道正确用法。",
                } },
            }),
        LuSiIntroChoice("tang_lusi_defend", "回头说：“她可能只是不知道。”",
            "露斯挑眉：“我也没说她知道。”唐薄只从镜子里听见了最后一句。",
            3, -1, "会替别人说话，但不一定说得过别人", {
                { type = "ADD_SHARED_EXPERIENCE", npcId = NPC_ID, value = {
                    id = "first_defended_tang_bo", type = "RELATIONSHIP",
                    text = "你第一次替唐薄说话。",
                } },
            }),
        LuSiIntroChoice("tang_lusi_join_gossip", "加入蛐蛐：“她等会儿肯定发练臀。”",
            "十分钟后，唐薄发布“今天臀腿狠狠练到了”，配图里没有药球。",
            -1, 1, "懂她，也愿意一起蛐蛐的人", {
                { type = "ADD_SHARED_EXPERIENCE", npcId = LU_SI_ID, value = {
                    id = "medicine_ball_gossip", type = "CROSS",
                    text = "你们第一次说上话，是一起预测唐薄会把药球写成臀腿训练。",
                } },
            }),
    }, { type = "CROSS", npcIds = { NPC_ID, LU_SI_ID }, earliestMonth = 16,
        priority = 100, awarenessReveals = { lu_si = "SEEN" },
        conditions = { requiredEvents = { "tang_total_sixty" },
            excludedIdentityCategories = { "office_worker" } } }),

    Event("tang_levi_show", "《莱维公开展示力量》", [[莱维发现唐薄在场，突然把杠铃加重，并大声解释：
“我今天状态不好，不然这组能再加二十。”
唐薄正在自拍。镜头甚至没有转向他。]], {
        Choice("tang_show_form", "提醒莱维动作变形了", "莱维开始对动作幅度进行口径管理。唐薄对你点了点头。", 6),
        Choice("tang_show_likes", "告诉唐薄莱维可能喜欢她", "她沉默三秒：“这是他自己的困难。”", 4),
        Choice("tang_show_join", "加入莱维，共同报大重量", "唐薄将你们一起静音。", -2),
    }, { type = "CROSS", npcIds = { NPC_ID, LEVI_ID }, earliestMonth = 16,
        conditions = { requiredEvents = { "tang_total_sixty" } } }),

    Event("tang_levi_embarrassing", "《他真的很尴尬》", [[唐薄主动问你：“莱维平时也这样吗？”
莱维正在远处向陌生人解释自己的卧推纪录。
“我不是看不上他练得差。我只是受不了他练得差，还要让整间健身房共同承担。”]], {
        Choice("tang_embarrass_agree", "表示理解", "她终于确认你也能听见健身房的公共噪音。", 6),
        Choice("tang_embarrass_explain", "替莱维解释他只是爱表现", "“我知道，所以才尴尬。”", 4),
        Choice("tang_embarrass_honest", "说莱维其实很真诚", "“真诚和安静不冲突。”", 4),
    }, { earliestMonth = 17, conditions = { requiredEvents = { "tang_levi_show" } } }),

    Event("tang_choose_photo", "《你帮我选一张》", [[唐薄发给你十二张照片。姿势、角度、表情完全相同。
“哪张最好看？”
你认真观察了三分钟。第七张的水壶盖歪了一点。这是唯一的区别。]], {
        Choice("tang_photo_thin", "选最显瘦的一张", "她放大了三次，确认你的判断符合她的判断。", 4),
        Choice("tang_photo_smile", "选她笑得最自然的一张", "她：“可是这张腰粗。”", 7),
        Choice("tang_photo_grid", "让她发十二宫格", "她第一次觉得你对互联网有实质性威胁。", 4),
    }, { earliestMonth = 18, storyStage = 4, conditions = { requiredEvents = { "tang_levi_embarrassing" } } }),

    Event("tang_waist_too_wide", "《这张腰太粗》", [[唐薄删掉一张照片：“这张不行，腰太粗。”
照片里的她已经很瘦。你看不出哪里粗。她却立刻指出了三个位置。]], {
        Choice("tang_waist_thin", "说她已经很瘦了", "她暂时开心。这份开心需要下一张照片续费。", 4),
        Choice("tang_waist_who", "问是谁让她觉得这叫粗", "她没有回答，但也没有立刻把照片关掉。", 7),
        Choice("tang_waist_edit", "帮她继续修图", "照片变得像一张锋利的纸。", 3),
    }, { earliestMonth = 19, conditions = { requiredEvents = { "tang_choose_photo" } } }),

    Event("tang_old_photo", "《旧照片》", [[唐薄翻相册时划过一张旧照。照片里的她稍微圆润一点。
没有胖，只是普通。她迅速划走：“以前不好看。”]], {
        Choice("tang_old_pretty", "说以前也很好看", "她：“你不用安慰我。”", 4),
        Choice("tang_old_why", "问她为什么这么讨厌那张照片", "她沉默很久。手指停在屏幕上，没有继续划。", 8),
        Choice("tang_old_camera", "说现在确实更上镜", "她收下了这句评价，也把旧照片藏得更深。", 3),
    }, { earliestMonth = 20, conditions = { requiredEvents = { "tang_waist_too_wide" } } }),

    Event("tang_never_fat", "《以前也没有胖》", [[唐薄终于重新打开那张照片：“我以前真的胖吗？”
前男友说她腿粗、肩宽。家里人说女孩子还是瘦一点精致。
她没有胖。只是从那以后，每次照镜子都能看见别人留下的批注。]], {
        Choice("tang_never_reassure", "你一点也不胖", "她相信了几分钟。", 5),
        Choice("tang_never_define", "他们没有资格替你定义身体", "她没有立刻回答。这句话没有很快过期。", 10),
        Choice("tang_never_now", "现在这样也挺好", "她笑了一下。但你们之间关上了一扇门。", -2),
    }, { type = "DEEP", earliestMonth = 21, priority = 105,
        revealedFlags = { old_photo_truth = true },
        conditions = { minTrust = 45, requiredEvents = { "tang_old_photo" } } }),

    Event("tang_bulk_alarm", "《练壮警报》", [[唐薄完成了一次稍有强度的训练。
第二天，她盯着自己的肩膀：“是不是变壮了？”
实际上什么都没发生。她已经准备停练一周。]], {
        Choice("tang_bulk_never", "保证她绝对不会壮", "她继续训练，恐惧没有被处理，只是被延期。", 4),
        Choice("tang_bulk_wait", "不替她判断，让她先休息一天再看", "她第二天发现肩膀并没有在夜里私自扩建。", 8),
        Choice("tang_bulk_levi", "告诉她莱维愿意交换身材", "“他需要先征求自己身材的同意。”", 5),
    }, { earliestMonth = 22, conditions = { requiredEvents = { "tang_never_fat" } } }),

    Event("tang_route", "《你看见的是什么》", [[唐薄把手机递给你。是一张没有修过的训练照。
没有凹造型，表情疲惫，运动背心下的腹部自然放松。
“你第一眼看见什么？”]], {
        Choice("tang_route_mutual", "腰没有平时细", "她收回手机：“我也觉得。”你们继续成为很熟练的互赞之交。", 4, {
            relationshipRoute = "mutual",
            consequenceHint = "关系将停在互赞之交，无法进入挚友或恋人路线",
            extra = { { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "MUTUAL_LIKES" } },
        }),
        Choice("tang_route_friend", "你今天看起来很累", "她看了你一会儿：“你第一眼看的是这个？”", 9, {
            affinity = { "friend", 2 }, relationshipRoute = "friend",
            consequenceHint = "关系将进入挚友路线，之后无法改为恋人",
            extra = { { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "BEST_FRIEND" } },
        }),
        Choice("tang_route_lover", "是你。不需要先挑一个部位", "她沉默了很久，然后把那张没修的照片留了下来。", 10, {
            affinity = { "romance", 2 }, relationshipRoute = "lover",
            consequenceHint = "关系将进入恋人路线，之后无法改为挚友",
            extra = { { type = "SET_RELATIONSHIP_RESULT", npcId = NPC_ID, value = "LOVER" } },
        }),
    }, { type = "FINAL", earliestMonth = 23, priority = 125, storyStage = 5,
        relationshipNode = true,
        relationshipNodeText = "这次选择决定你看到的是唐薄，还是一张需要评分的照片。",
        conditions = { minTrust = 55, requiredEvents = { "tang_bulk_alarm" } } }),

    Event("tang_mutual_ending", "《永远在线的小美》", [[唐薄依然每天发：“今天又练了。”
你依然点赞。她越来越会找角度，越来越知道什么样的身体能获得回复。
你们很熟。但她从来没有让你见过照片之外的自己。]], {
        Choice("tang_mutual_keep_liking", "继续点赞", "唐薄：“人挺好的，很会选照片。”", 3, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "mutual_ending_completed", value = true },
        } }),
    }, { type = "DEEP", earliestMonth = 24, priority = 110,
        conditions = { requiredRelationshipResult = "MUTUAL_LIKES", requiredEvents = { "tang_route" } } }),

    Event("tang_friend_no_post", "《今天没发》", [[唐薄训练结束后没有拍照。她坐在长凳上喝水。
十分钟后，她小声问：“我今天不发，是不是等于没练？”]], {
        Choice("tang_no_post_data", "数据已经记住了", "她查看训练记录。这次没有查看赞。", 7, { affinity = { "friend", 1 } }),
        Choice("tang_no_post_body", "身体也记住了", "她慢慢点头。", 8, { affinity = { "friend", 1 } }),
        Choice("tang_no_post_bottle", "水壶记住了", "她拍了水壶，没拍自己。", 6, { affinity = { "friend", 1 } }),
    }, { earliestMonth = 24, conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "tang_route" } } }),

    Event("tang_friend_delete_dm", "《帮我删一下》", [[唐薄把私信列表递给你。过去她喜欢展示这些消息。
这次她说：“你帮我把恶心的删掉吧。”
不是鉴赏。是真的不想看了。]], {
        Choice("tang_delete_block", "陪她逐个拉黑", "她的私信箱和压力一起空了一点。", 7, { affinity = { "friend", 1 }, stateDelta = { "stress", -4 } }),
        Choice("tang_delete_close", "教她关闭陌生人私信", "账号状态已更新：停止接收人体简历。", 8, { affinity = { "friend", 1 }, extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "dm_closed", value = true },
        } }),
        Choice("tang_delete_levi", "转发给莱维处理", "莱维回复：“这些男的一看就不练腿。”", 5),
    }, { earliestMonth = 25, conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "tang_friend_no_post" } } }),

    Event("tang_friend_normal_meal", "《一顿正常的饭》", [[训练结束后，唐薄说饿了。她又立刻补充：“但是晚上吃东西会肿。”
她盯着菜单很久，最后点了一顿正常的饭。没有拍照。]], {
        Choice("tang_meal_no_calorie", "陪她吃完，不讨论热量", "这顿饭终于只需要负责被吃掉。", 10, { affinity = { "friend", 2 } }),
        Choice("tang_meal_indulge", "夸她偶尔放纵没关系", "她开始计算“偶尔”是多少天一次。", 4),
        Choice("tang_meal_last", "抢她最后一口", "她恢复了正常的愤怒。", 7, { affinity = { "friend", 1 }, stateDelta = { "stress", -2 } }),
    }, { earliestMonth = 26, conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "tang_friend_delete_dm" } } }),

    Event("tang_friend_old_photo", "《那张旧照片》", [[唐薄重新发出了过去那张照片。没有长文，没有控诉。
只写了一句：“以前也没有胖。”
点赞不多。她看了两眼，把手机扣在桌上。]], {
        Choice("tang_friend_photo_stay", "陪她坐一会儿", "她没有继续刷新点赞数。", 9, { affinity = { "friend", 1 }, extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "friend_ending_completed", value = true },
        } }),
    }, { type = "DEEP", earliestMonth = 27, priority = 110,
        conditions = { requiredRelationshipResult = "BEST_FRIEND", requiredEvents = { "tang_friend_normal_meal" } } }),

    Event("tang_lover_like_thin", "《你也喜欢瘦的吗》", [[确认关系后，唐薄第一次问你：“你是不是也更喜欢我瘦一点？”
她看起来像在随口询问。其实已经准备好接受判决。]], {
        Choice("tang_lover_pretty", "你现在就很好看", "她暂时安心。", 6, { affinity = { "romance", 1 } }),
        Choice("tang_lover_no_limit", "我不负责给你设体重上限", "她第一次听见一个没有数字的答案。", 10, { affinity = { "romance", 2 } }),
        Choice("tang_lover_thinner", "再瘦一点也可以", "她点了点头。这条恋人路线停在了一个体重上限上。", -15, { extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "lover_route_broken", value = true },
        } }),
    }, { earliestMonth = 24, conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "tang_route" } } }),

    Event("tang_lover_no_pose", "《第一次没有摆姿势》", [[唐薄站在镜子前。她本能地收腹、侧身、夹肩。
然后看见你。她慢慢把身体放松下来：“这样是不是很丑？”]], {
        Choice("tang_pose_hug", "抱住她", "她嘴上说热，没有躲开。", 8, { affinity = { "romance", 1 } }),
        Choice("tang_pose_real", "说这才是她真正的样子", "她：“之前那些也是真的，只是比较累。”", 9, { affinity = { "romance", 1 } }),
        Choice("tang_pose_camera", "拿出手机拍照", "她立刻恢复标准营业姿势。", 2),
    }, { earliestMonth = 25, conditions = { requiredRelationshipResult = "LOVER",
        requiredEvents = { "tang_lover_like_thin" }, excludedFlags = { lover_route_broken = true } } }),

    Event("tang_lover_ex_like", "《前男友点赞了》", [[唐薄发了一张普通照片。前男友突然点赞。
她盯着那个头像：“他以前说我腿粗。现在又点赞，是什么意思？”]], {
        Choice("tang_ex_regret", "说明他后悔了", "她开始分析前男友心理，分析长度超过了当年的关系。", 5),
        Choice("tang_ex_cheap", "说明点赞不值钱", "她把手机放下。", 8, { affinity = { "romance", 1 } }),
        Choice("tang_ex_levi", "让莱维发私信警告他", "莱维已经写了八百字力量训练宣言。", 6),
    }, { earliestMonth = 26, conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "tang_lover_no_pose" } } }),

    Event("tang_lover_no_training", "《今天没有练》", [[唐薄某天没有去健身房。没有补偿有氧，没有少吃晚饭，也没有发布库存照片。
她躺在你旁边问：“那我今天算什么？”]], {
        Choice("tang_rest_day", "算休息日", "她：“这么简单？”", 8, { affinity = { "romance", 1 } }),
        Choice("tang_girlfriend", "算我的女朋友", "她：“这个身份不消耗热量吧？”", 10, { affinity = { "romance", 2 }, stateDelta = { "stress", -3 } }),
        Choice("tang_absent", "算旷工", "她拿水壶砸了你一下。", 5, { affinity = { "romance", 1 } }),
    }, { earliestMonth = 27, conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "tang_lover_ex_like" } } }),

    Event("tang_lover_ending", "《照片之外》", [[唐薄仍然会自拍。拍到好看的照片，依然会高兴一整天。
她没有彻底摆脱那些声音。只是照镜子时，镜子里终于不再只有家人、前男友和陌生男人的眼睛。
偶尔，也有她自己的。]], {
        Choice("tang_lover_ending_stay", "留在照片之外", "唐薄：“你没有把我治好。但我不好看的时候，你也没有消失。”", 10, { affinity = { "romance", 1 }, extra = {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "lover_ending_completed", value = true },
        } }),
    }, { type = "DEEP", earliestMonth = 28, priority = 110,
        conditions = { requiredRelationshipResult = "LOVER", requiredEvents = { "tang_lover_no_training" } } }),

    Event("tang_levi_sixty", "《六十公斤与莱维》", [[莱维再次问：“你到底喜欢什么样的男生？”
唐薄正在用空杆以下重量卧推。她艰难推起最后一下：“安静的。”
莱维沉默了三秒。这是他在整条人物线里最接近唐薄理想型的时刻。]], {
        Choice("tang_levi_sixty_silence", "珍惜这三秒", "第四秒，莱维开始解释自己其实平时很安静。", 6, { stateDelta = { "stress", -3 } }),
        Choice("tang_levi_sixty_form", "帮唐薄看杠", "六十公斤继续稳定，莱维的音量也继续稳定。", 7),
    }, { type = "CROSS", npcIds = { NPC_ID, LEVI_ID }, earliestMonth = 29,
        priority = 80, conditions = { minTrust = 60, requiredEvents = { "tang_route" } } }),

    Event("tang_gym_echo", "《今天又发了》", [[唐薄又在镜子前调整角度。她问你：“这张看起来像练了吗？”
这个问题和训练本身已经没有直接关系。]], {
        Choice("tang_echo_yes", "像", "她收下了这份当日训练凭证。", 2),
        Choice("tang_echo_train", "先练完再选", "她居然真的回去做完了剩下两组。", 3),
        Choice("tang_echo_bottle", "水壶比较像", "她把水壶往镜头外挪了一点。", 2),
    }, { type = "COMMON", earliestMonth = 12, priority = 1, occupiesMajorSlot = false,
        repeatable = true, conditions = { introCompleted = true, maxTrust = 54 } }),
}

return { Events = Events }
