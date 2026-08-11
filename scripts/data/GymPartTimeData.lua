local GymPartTimeData = {}

GymPartTimeData.MaxPerMonth = 2
GymPartTimeData.NpcEncounterChance = 38
GymPartTimeData.BaseReward = { 15, 25 }
GymPartTimeData.MaxPerformanceBonus = 5

GymPartTimeData.Tasks = {
    organize = {
        id = "organize", type = "GYM_ORGANIZE", title = "整理器械",
        intro = "一只哑铃停在了不属于它的位置。",
        prompts = {
            { item = "7.5kg 哑铃", question = "应该放回哪个架位？", correct = "rack_7_5",
                options = { { id = "rack_5", text = "5kg" }, { id = "rack_7_5", text = "7.5kg" }, { id = "rack_12_5", text = "12.5kg" } } },
            { item = "20kg 杠铃片", question = "应该放回哪个架位？", correct = "rack_20",
                options = { { id = "rack_15", text = "15kg" }, { id = "rack_20", text = "20kg" }, { id = "rack_25", text = "25kg" } } },
            { item = "12.5kg 哑铃", question = "应该放回哪个架位？", correct = "rack_12_5",
                options = { { id = "rack_10", text = "10kg" }, { id = "rack_12_5", text = "12.5kg" }, { id = "rack_15", text = "15kg" } } },
        },
    },
    patrol = {
        id = "patrol", type = "GYM_PATROL", title = "巡场",
        intro = "训练区有一处橙色警告，先把问题处理掉。",
        prompts = {
            { item = "自由重量区 ⚠", question = "长凳旁的杠铃片没有卸。", correct = "unload",
                options = { { id = "unload", text = "卸下并归位" }, { id = "ignore", text = "假装它在组间休息" }, { id = "photo", text = "拍照留档" } } },
            { item = "有氧区 ⚠", question = "跑步机旁边有一小片水。", correct = "dry_floor",
                options = { { id = "sign", text = "只放提示牌" }, { id = "dry_floor", text = "擦干并放提示牌" }, { id = "walk_away", text = "继续巡场" } } },
            { item = "拉伸区 ⚠", question = "用过的毛巾留在垫子上。", correct = "collect_towel",
                options = { { id = "collect_towel", text = "回收毛巾并整理垫子" }, { id = "fold_towel", text = "叠好留在原地" }, { id = "ignore", text = "等失主回来" } } },
        },
    },
    front_desk = {
        id = "front_desk", type = "GYM_FRONT_DESK", title = "前台值守",
        intro = "会员来到前台，需求通常比表情明确。",
        prompts = {
            { item = "会员请求：签到", question = "会员码已经显示。", correct = "check_in",
                options = { { id = "check_in", text = "完成签到" }, { id = "new_card", text = "重新办卡" }, { id = "towel", text = "先发毛巾" } } },
            { item = "会员请求：借毛巾", question = "会员状态正常。", correct = "give_towel",
                options = { { id = "sell_towel", text = "推荐购买毛巾" }, { id = "give_towel", text = "登记并发放毛巾" }, { id = "check_in", text = "重复签到" } } },
            { item = "失物招领", question = "有人来认领一只水杯。", correct = "verify_lost_item",
                options = { { id = "verify_lost_item", text = "核对特征后归还" }, { id = "give_directly", text = "直接递过去" }, { id = "keep", text = "继续放在前台" } } },
        },
    },
}

GymPartTimeData.TaskOrder = { "organize", "patrol", "front_desk" }

GymPartTimeData.NpcEvents = {
    {
        id = "zhou_xu_bottle", npcId = "zhou_xu", taskId = "patrol", bonus = 2,
        lines = {
            "玩家：“这谁的保温杯？”",
            "周序：“我的。”",
            "玩家：“差点给你放失物招领。”",
            "周序：“那我今晚就睡前台。”",
        },
        highRelationLine = "周序：“你知道它不能离开我超过一组。”",
    },
    {
        id = "kun_kun_more_plates", npcId = "kun_kun", taskId = "organize", bonus = 1,
        lines = {
            "你刚把杠铃片整理好，昆坤又拿走两片。",
            "昆坤：“还要两组。”",
            "玩家：“你最好真的只要两组。”",
        },
        highRelationLine = "昆坤：“最后两组。这个月的最后。”",
    },
    {
        id = "levi_spot", npcId = "levi", taskId = "patrol", bonus = 3, trustDelta = 1,
        lines = {
            "系统：有会员正在进行大重量卧推。",
            "莱维：“正好，来。”",
            "你过去完成了保护。",
            "莱维：“谢了。”",
        },
        highRelationLine = "莱维：“今天上班？”　玩家：“缺钱。”",
    },
    {
        id = "tang_bo_front", npcId = "tang_bo", taskId = "front_desk", bonus = 1,
        lines = {
            "唐薄：“刚进去那个叫什么？”",
            "玩家：“你问的是名字，还是会员编号？”",
            "唐薄：“算了。”",
        },
    },
    {
        id = "a_ruo_cover", npcId = "a_ruo", taskId = "front_desk", bonus = 4, trustDelta = 1,
        lines = {
            "阿若：“帮我顶一下。”",
            "玩家：“多久？”",
            "阿若：“以健身房的时间为准，很快。”",
        },
        highRelationLine = "阿若：“下次换我替你。”",
    },
}

return GymPartTimeData
