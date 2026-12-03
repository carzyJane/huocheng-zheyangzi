-- Stable-relationship interactions live in the monthly authored-event flow.
-- They are deliberately not venue visits and do not advance trust or story stage.

local Events = {}
local COOLDOWN_MONTHS = 12

local ENDINGS = {
    kun_kun = { "kunkun_friend_emergency", "kunkun_lover_spreadsheet" },
    tang_bo = { "tang_friend_old_photo", "tang_lover_ending" },
    levi = { "levi_friend_ending", "levi_lover_ending" },
    lu_si = { "lusi_friend_ending", "lusi_lover_ending" },
    lin_wen = { "linwen_quote_where" },
    zhou_xu = { "zhouxu_f06_fixed_variable", "zhouxu_r11_long_project" },
    a_ruo = { "aruo_suddenly_normal" },
    bi_yi = { "biyi_friend_no_slimming", "biyi_lover_side_by_side" },
    hao_tiantian = { "hao_remote_live_first", "hao_lover_next_photo" },
}

local RELATIONSHIPS = {
    a_ruo = { "BEST_FRIEND" },
    lin_wen = { "BEST_FRIEND" },
}

local function Choice(id, text, feedback, stateDelta)
    local effects = {}
    if stateDelta then
        table.insert(effects, {
            type = "STATE_DELTA",
            target = "liveState." .. stateDelta[1],
            delta = stateDelta[2],
        })
    end
    return {
        id = id,
        text = text,
        resultText = { feedback },
        effects = effects,
    }
end

local function Add(npcId, suffix, title, body, choices, options)
    options = options or {}
    table.insert(Events, {
        id = "relationship_post_" .. npcId .. "_" .. suffix,
        title = "《" .. title .. "》",
        body = body,
        category = "npc",
        source = "npc",
        eventCategory = "NPC_EVENT",
        eventNpcId = npcId,
        eventBadge = "♟ 人物事件",
        handlingPriority = "normal",
        type = "COMMON",
        npcIds = { npcId },
        locationIds = { "gym" },
        priority = options.priority or 28,
        occupiesMajorSlot = false,
        earliestMonth = 1,
        preferredMonth = 1,
        expireMonth = 2400,
        canDefer = true,
        repeatable = true,
        cooldownMonths = COOLDOWN_MONTHS,
        relationshipPostRotation = true,
        rotationPoolId = "relationship_post:" .. npcId,
        ignoreLocationAvailability = options.ignoreLocationAvailability == true,
        conditions = {
            requiredAnyRelationshipResults = RELATIONSHIPS[npcId]
                or { "BEST_FRIEND", "LOVER" },
            requiredAnyEvents = ENDINGS[npcId],
        },
        choices = choices,
    })
end

-- 昆坤
Add("kun_kun", "private_take", "这条不用发", [[昆坤拍到一组状态很差的训练录像。

他看了两遍，手指停在删除键上。

昆坤：“动作没问题。状态不好。”
昆坤：“这种东西发出去没有意义。”]], {
    Choice("post_kun_keep", "留在手机里就好", "录像没有发布，也没有被删除。"),
    Choice("post_kun_today", "它只需要证明今天发生过", "昆坤把文件名改成了“普通的一天”。", { "stress", -3 }),
})

Add("kun_kun", "unweighed_meal", "一顿没有称重的饭", [[吃饭前，昆坤发现电子秤没电了。

他拿着饭盒，第一次无法确认米饭到底有多少克。

昆坤：“误差可能超过百分之十。”]], {
    Choice("post_kun_split", "凭感觉分吧", "这顿饭存在误差，也正常完成了。"),
    Choice("post_kun_blank", "今天可以不知道", "昆坤没有补录估算值。表格空了一格。", { "stress", -4 }),
})

Add("kun_kun", "comments_no_vote", "评论区没有投票权", [[有人评论昆坤：“关系稳定以后没以前自律了。”

他回复“不影响训练”，又删掉，随后继续刷新页面。]], {
    Choice("post_kun_close_comments", "关掉评论", "评论区停止参与今天的生活。", { "stress", -5 }),
    Choice("post_kun_no_explain", "不用向陌生人解释", "昆坤最后什么也没发。"),
})

Add("kun_kun", "ask_before_filming", "今天拍你，但先问你", [[昆坤架好手机，却没有立刻开始录像。

昆坤：“你会进入画面。”
昆坤：“今天愿意吗？”]], {
    Choice("post_kun_film_yes", "可以拍", "这次出镜发生在同意以后。"),
    Choice("post_kun_film_hands", "只拍手和器械", "镜头保留了边界，也保留了共同训练。"),
    Choice("post_kun_film_no", "今天不拍", "昆坤收起支架。今天没有素材。", { "stress", -3 }),
})

Add("kun_kun", "data_rest_day", "数据休息日", [[昆坤的记录表连续完整了很多年，今天却只剩一个空白单元格。

昆坤：“空着算错误吗？”]], {
    Choice("post_kun_leave_blank", "空白也是记录", "那一格被保留下来。"),
    Choice("post_kun_normal_life", "写：正常生活", "数据第一次承认，生活也是有效项目。", { "stress", -4 }),
})

-- 唐薄
Add("tang_bo", "not_slim", "你先别说显瘦", [[唐薄拿着两件衣服问你哪件好看。

你还没开口，她先补充：“不许说哪件显瘦。”]], {
    Choice("post_tang_color", "这件颜色更适合你", "唐薄第一次没有追问腰看起来宽不宽。"),
    Choice("post_tang_comfort", "选穿着舒服的", "她活动了一下肩膀，留下了更舒服的那件。", { "stress", -3 }),
})

Add("tang_bo", "archive_break", "库存照片也放假", [[唐薄今天没有训练，却已经从相册里找出一张旧照片准备更新。

唐薄：“不发的话，账号会不会以为我失踪了？”]], {
    Choice("post_tang_pause", "停更一天", "账号没有死亡。唐薄也没有。", { "stress", -4 }),
    Choice("post_tang_life_photo", "发一张普通生活照", "照片里没有镜子，也没有训练证明。"),
})

Add("tang_bo", "dm_unanswered", "私信已读，不必回复", [[又有人发来一长段关于唐薄身材的评价。

她已经打好回复，最后把手机递给你：“值得发吗？”]], {
    Choice("post_tang_delete_reply", "删掉回复", "陌生人没有获得答辩席。", { "stress", -5 }),
    Choice("post_tang_block", "直接拉黑", "本次人体评审被取消。"),
})

Add("tang_bo", "photo_edit_boundary", "合照修到谁为止", [[唐薄修合照时，顺手把你的脸和身体也改了一遍。

她停下来：“你介意吗？”]], {
    Choice("post_tang_light_only", "只调光线", "你们保留了原来的身体。"),
    Choice("post_tang_two_versions", "两个版本都留着", "修过的和没修过的都没有被宣布为错误。"),
})

Add("tang_bo", "real_training", "今天确实练了", [[唐薄完成了一个很小但真实的重量进步。

录像角度很差，头发也乱了。

唐薄：“这个怎么发？”]], {
    Choice("post_tang_keep_bad", "就发这条", "不好看的录像留下了真实的进步。"),
    Choice("post_tang_no_proof", "不发也发生过", "唐薄把重量记进训练记录，没有打开社交软件。", { "stress", -3 }),
})

-- 莱维
Add("levi", "weight_accounting", "本月重量口径统一会议", [[你列出莱维这个月说过的四个卧推数字。

莱维：“训练重量、状态重量和理论重量，本来就不是一回事。”]], {
    Choice("post_levi_one_number", "选一个真实数字", "莱维最终提交了一个带小数点的版本。"),
    Choice("post_levi_minutes", "会议再开五分钟", "五分钟后，统计口径增加到六种。", { "stress", -3 }),
})

Add("levi", "quiet_set", "不需要围观的一组", [[周围没有观众，莱维仍然认真完成了一组。

结束后，他没有找手机，只看向你：“刚才看见了吗？”]], {
    Choice("post_levi_saw", "看见了", "这一次，一个观众已经足够。", { "stress", -4 }),
    Choice("post_levi_form", "动作很好", "莱维先确认了动作，才确认你有没有夸重量。"),
})

Add("levi", "jiahao_rest", "嘉豪今天休息", [[莱维状态很差，却坚持说“莱维不能请假”。

你问：“那嘉豪呢？”

他安静了一会儿：“嘉豪可以考虑。”]], {
    Choice("post_levi_rest", "批准嘉豪休息", "莱维提交了第一张以本名签署的请假条。", { "energy", 3 }),
    Choice("post_levi_recovery", "只做恢复训练", "今天没有英雄事迹，也没有事故。"),
})

Add("levi", "cheer_for_you", "这次替你喊", [[你准备挑战重量，莱维主动站到保护位。

莱维：“需要什么级别的气氛？”]], {
    Choice("post_levi_quiet_spot", "安静保护", "莱维把全部音量用在最后一下。"),
    Choice("post_levi_broadcast_you", "允许全场播报", "这次力量区记住的是你的名字。", { "stress", -3 }),
})

Add("levi", "failure_no_rename", "失败以后禁止改名", [[挑战失败后，莱维宣布刚才的动作“不属于正式卧推”。

他准备为它建立一个新项目。]], {
    Choice("post_levi_keep_record", "保留真实记录", "失败没有被重新分类，但也没有继续扩大。"),
    Choice("post_levi_eat_first", "先吃饭再定义", "吃完以后，项目失去了立项必要性。", { "stress", -4 }),
})

-- 露斯
Add("lu_si", "rant_first", "不解决，先骂完", [[露斯带着一整天的工作消息来找你。

露斯：“提前说好。我不需要解决方案。”]], {
    Choice("post_lusi_listen", "你先骂完", "问题没有解决，但终于离开了她的身体一会儿。", { "stress", -6 }),
    Choice("post_lusi_hug", "提供一个不解决问题的拥抱", "露斯：“这个方案勉强没有多余功能。”", { "stress", -5 }),
})

Add("lu_si", "friday_offline", "周五消息免打扰", [[周五晚上，工作群再次亮起。

露斯把手机扣在桌上：“本周断网仪式谁执行？”]], {
    Choice("post_lusi_power_off", "替她关机", "领导暂时失去远程召唤能力。", { "stress", -6 }),
    Choice("post_lusi_hide_phone", "把手机藏起来", "十分钟后，露斯停止寻找。"),
})

Add("lu_si", "lose_then_eat", "输了也去吃饭", [[露斯连续输球，已经准备对球拍做一次故障排查。

她忍了几秒，先问：“晚饭吃什么？”]], {
    Choice("post_lusi_food", "先吃饭", "失败没有获得整晚使用权。", { "stress", -5 }),
    Choice("post_lusi_review_later", "吃完再复盘", "饭后，她只记得其中两个失误。"),
})

Add("lu_si", "no_side", "今天不需要站队", [[你和露斯对一件小事意见不同。

露斯：“可以不一致。但别装作没发生。”]], {
    Choice("post_lusi_disagree", "把不同意见说完", "分歧被保留，关系没有因此报错。"),
    Choice("post_lusi_pause", "今天先停在这里", "话题延期，不等于被删除。", { "stress", -3 }),
})

Add("lu_si", "awkward_praise", "一句不难听的好话", [[露斯想夸你最近状态不错，连续说出三句像测试报告的话。

她自己也沉默了。]], {
    Choice("post_lusi_again", "重说一次", "露斯：“你最近挺好的。行了吧。”"),
    Choice("post_lusi_accept", "我听懂了", "夸奖通过了她自己的语言兼容层。", { "stress", -3 }),
})

-- 林稳
Add("lin_wen", "second_breakfast", "第二份早餐", [[林稳已经吃过早餐，却还是在你对面坐下。

林稳：“我不饿。陪你吃一点也不是训练计划。”]], {
    Choice("post_lin_share", "分她一小份", "第二份早餐只负责陪伴。", { "stress", -4 }),
    Choice("post_lin_talk", "聊聊最近的事", "早餐店没有记录任何训练数据。"),
})

Add("lin_wen", "ten_minutes", "今天只走十分钟", [[林稳状态一般，决定今天只活动十分钟。

她看了一眼钟：“十分钟到了也可以停。”]], {
    Choice("post_lin_walk", "陪她走完", "十分钟没有被补成一小时。"),
    Choice("post_lin_stop_early", "不舒服就提前停", "提前结束也被登记为正确决定。", { "energy", 3 }),
})

Add("lin_wen", "old_wrap", "旧护腕继续服役", [[林稳正在修补用了很多年的护腕。

你问为什么不换新的。

林稳：“还能用，不等于不能换。只是今天不想换。”]], {
    Choice("post_lin_help_repair", "帮她修好", "旧护腕获得了一次普通维护。"),
    Choice("post_lin_new_spare", "准备一副备用的", "新旧两副都没有被要求立即退休。"),
})

Add("lin_wen", "your_silence", "轮到你不说", [[你明显有心事。林稳没有询问原因，只把旁边的位置空出来。

林稳：“今天可以不回答。”]], {
    Choice("post_lin_sit", "坐一会儿", "沉默没有被当作需要纠正的问题。", { "stress", -6 }),
    Choice("post_lin_small_talk", "说一点无关紧要的事", "无关紧要的事陪你度过了这一段。"),
})

Add("lin_wen", "small_memory", "纪录以外的小事", [[林稳记得你很久以前随口提过的早餐口味。

你问她为什么还记得。

林稳：“又不占地方。”]], {
    Choice("post_lin_thanks", "谢谢她记得", "林稳点头，没有把这件事说成特殊照顾。"),
    Choice("post_lin_remember_back", "也记住她的一件小事", "关系不需要纪录，也留下了记录。", { "stress", -3 }),
})

-- 周序
Add("zhou_xu", "extra_fifteen", "计划外十五分钟", [[训练结束后，周序没有立刻回去工作。

周序：“还有十五分钟。要不要坐一会儿？”

十五分钟到了，两个人都没有马上起身。]], {
    Choice("post_zhouxu_stay", "再坐五分钟", "计划外时间获得了一次小幅延期。", { "stress", -5 }),
    Choice("post_zhouxu_leave", "一起走", "这次离开也属于共同项目。"),
})

Add("zhou_xu", "cat_coauthor", "猫拒绝共同作者", [[猫趴在你和周序中间。合照里只剩猫、半个保温杯和两截袖子。

周序：“主要参与者已经完整入镜。”]], {
    Choice("post_zhouxu_keep_photo", "就留这张", "照片通过馆长验收。", { "stress", -3 }),
    Choice("post_zhouxu_cat_credit", "给猫署名", "共同作者拒绝签字，但接受了零食。"),
})

Add("zhou_xu", "no_review", "本月不做复盘", [[周序打开例行关系复盘文档，又把它关掉。

周序：“这个月可以只继续，不总结。”]], {
    Choice("post_zhouxu_continue", "那就继续", "本月没有摘要，关系照常运行。", { "stress", -5 }),
    Choice("post_zhouxu_one_line", "只写一句", "周序写下：没有结题计划。"),
})

Add("zhou_xu", "unfinished_track", "新歌不需要反馈", [[周序发来一段未完成的音乐。

下一条消息是：“不需要评价。只是想让你听见。”]], {
    Choice("post_zhouxu_listen", "只听完", "未完成作品没有被迫进入评审。"),
    Choice("post_zhouxu_voice", "回一段无意义语音", "周序回复：已收到同等完成度的作品。", { "stress", -3 }),
})

Add("zhou_xu", "maintenance_window", "维护窗口", [[你和周序最近都很忙。

周序：“关系没有故障，但维护频率下降。”
周序：“你现在需要什么？”]], {
    Choice("post_zhouxu_company", "需要陪伴", "周序把下一次见面写进近期计划。", { "stress", -4 }),
    Choice("post_zhouxu_space", "需要一点空间", "空间被明确表达，因此没有被误判为离开。"),
})

-- 阿若
Add("a_ruo", "water_only", "今天只喝水", [[阿若把写着追加训练的便签从白板上揭了下来。

阿若：“今天补水就好。身体没有提交新需求。”]], {
    Choice("post_aruo_water", "去接一杯水", "计划简单得有一点不习惯。"),
    Choice("post_aruo_two_water", "请他也喝一杯", "两个人只补充了水分。太顺利了。", { "stress", -3 }),
})

Add("a_ruo", "refuse_sale", "今天不加练", [[你状态很差时，阿若把新的训练计划合上了。

阿若：“能写进计划，不代表今天就做得完。”]], {
    Choice("post_aruo_accept_no", "把加练留到下次", "计划少了一行，身体的意见留了下来。", { "health", 2 }),
    Choice("post_aruo_rest", "那就回去休息", "阿若：“这个也顺利。今天尤其顺利。”", { "energy", 3 }),
})

Add("a_ruo", "low_tide", "不太顺利的日子", [[阿若难得承认最近状态不好。

阿若：“今天不太顺利。”]], {
    Choice("post_aruo_sit", "陪他坐一会儿", "低潮没有被包装成训练机会。", { "stress", -5 }),
    Choice("post_aruo_recovery", "一起做恢复训练", "今天的目标只是让身体继续参与。"),
})

Add("a_ruo", "body_read", "身体今天已读", [[阿若训练到一半主动停止。

阿若：“身体发消息了。以前我只看通知，不点进去。”]], {
    Choice("post_aruo_leave", "陪他回去", "身体的消息第一次获得正式回复。", { "health", 2 }),
    Choice("post_aruo_food", "先去吃点东西", "训练没有完成，补给完成了。"),
})

Add("a_ruo", "normal_manual", "普通说明书", [[阿若试图给训练记录表写说明，最后写成一篇无法理解的抽象文学。

最后一行是：“不舒服就不要继续舒服。”]], {
    Choice("post_aruo_translate", "改成简短的填写提示", "说明书终于不用再配一本说明书。"),
    Choice("post_aruo_last_line", "保留最后一句", "安全说明仍然混入了少量阿若。", { "stress", -3 }),
})

-- 毕仪
Add("bi_yi", "no_dashboard", "关系没有仪表盘", [[毕仪发现自己无法量化你们最近的相处状态。

毕仪：“需要建立记录吗？”]], {
    Choice("post_biyi_no_sheet", "不需要表格", "关系继续运行，没有新增监控面板。", { "stress", -4 }),
    Choice("post_biyi_useful_only", "只记录真正有用的事", "纪念日和边界被保留，体重与见面次数被删除。"),
})

Add("bi_yi", "no_reproduce", "错误无需复现", [[一次小摩擦后，毕仪想从头复盘每一句话。

毕仪：“需要定位最早出现问题的位置。”]], {
    Choice("post_biyi_enough", "知道哪里不舒服就够了", "冲突没有被重新演示一遍。", { "stress", -5 }),
    Choice("post_biyi_review_once", "一起复盘一次", "问题被说明，但没有建立永久事故报告。"),
})

Add("bi_yi", "offline_weekend", "没有同步的周末", [[毕仪关闭定位和运动记录，过了一个没有上传任何数据的周末。

回来后她只说：“发生过。没有同步。”]], {
    Choice("post_biyi_valid", "仍然有效", "本地生活记录通过验收。", { "stress", -4 }),
    Choice("post_biyi_no_upload", "不用补录", "缺失数据被保留为缺失。"),
})

Add("bi_yi", "volume_no_vote", "体积不参与投票", [[毕仪试穿衣服时，又开始评价自己的腿。

毕仪：“看起来占空间。”]], {
    Choice("post_biyi_movement", "但活动很方便", "衣服回到衣服的职责。"),
    Choice("post_biyi_space", "空间不需要道歉", "毕仪没有继续缩小自己的站姿。", { "stress", -4 }),
})

Add("bi_yi", "unclear_requirement", "需求不明确也能出门", [[毕仪问你去哪。

你回答不知道。

她沉默几秒，拿上外套：“可以。先出门，需求以后补。”]], {
    Choice("post_biyi_go", "先出门", "路线没有定义，位置是真的。", { "stress", -5 }),
    Choice("post_biyi_first_turn", "到路口再决定", "第一个岔路口成为临时需求会议。"),
})

-- 浩天天：关系稳定后仍通过远程消息进入每月事件。
Add("hao_tiantian", "meaningless_video", "凌晨三点的无意义视频", [[浩天天发来一段自动门开关的视频。

没有主题，没有解释。十分钟后又补了一句：“就是想让你看到。”]], {
    Choice("post_hao_watch", "完整看完", "自动门完成了跨国关系维护。", { "stress", -4 }),
    Choice("post_hao_reply", "回一段同样无意义的视频", "两段无意义视频成功建立上下文。"),
}, { ignoreLocationAvailability = true })

Add("hao_tiantian", "ordinary_day", "今天没有史诗", [[浩天天的训练、拍照和社交全部失败。

浩天天：“普通的一天也可以发给你吗？”]], {
    Choice("post_hao_ordinary", "普通的也发", "这一天没有成为史诗，也没有被删除。", { "stress", -5 }),
    Choice("post_hao_no_report", "不用交成果", "浩天天第一次只汇报自己还活着。"),
}, { ignoreLocationAvailability = true })

Add("hao_tiantian", "same_moon", "同一轮月亮", [[时差让你们很难同时在线。

浩天天发来月亮：“虽然不是同时看的，但应该是同一个服务器。”]], {
    Choice("post_hao_moon", "拍回去", "两张月亮在不同时区完成配对。", { "stress", -4 }),
    Choice("post_hao_server", "服务器运行正常", "浩天天：“仙女总部收到就行。”"),
}, { ignoreLocationAvailability = true })

Add("hao_tiantian", "blurred_photo", "照片拍糊了也发", [[浩天天第一次没有从十二张照片里挑最好的一张。

他直接发来一张模糊照片：“今天本人加载不完整。”]], {
    Choice("post_hao_save_blur", "保存这张", "模糊照片获得永久存储权限。"),
    Choice("post_hao_blur_back", "回一张同样糊的", "双方画质下降，关系没有。", { "stress", -3 }),
}, { ignoreLocationAvailability = true })

Add("hao_tiantian", "no_countdown", "回国倒计时不计", [[浩天天暂时不能确定什么时候回来。

浩天天：“我怕你一直等。”]], {
    Choice("post_hao_live", "我们都先继续生活", "等待没有暂停任何一边的人生。", { "stress", -5 }),
    Choice("post_hao_next_call", "先约下一次通话", "很远的归期被换成了很近的下次联系。"),
}, { ignoreLocationAvailability = true })

return { Events = Events }
