local GymPartTimeData = {}

GymPartTimeData.Version = 2
GymPartTimeData.MaxPerMonth = 2
GymPartTimeData.EnergyCostPerShift = 5
GymPartTimeData.ShiftDurationSeconds = 65
GymPartTimeData.EventCount = { 5, 7 }
GymPartTimeData.InitialEventCount = 2
GymPartTimeData.MaxPendingEvents = 3
GymPartTimeData.SpawnInterval = { 7, 11 }
GymPartTimeData.BaseReward = { 15, 20 }
GymPartTimeData.MaxPerformanceBonus = 5
GymPartTimeData.NpcEncounterChance = 38

GymPartTimeData.Areas = {
    { id = "front_desk", name = "前台", icon = "clip" },
    { id = "free_weights", name = "自由重量区", icon = "gym" },
    { id = "machine_area", name = "器械区", icon = "strength" },
    { id = "cardio", name = "有氧区", icon = "warning" },
    { id = "stretch", name = "拉伸区", icon = "health" },
}

local FRONT_ITEMS = {
    { id = "towel", text = "毛巾" },
    { id = "locker_key", text = "储物柜钥匙" },
    { id = "water", text = "水" },
    { id = "bandage", text = "创可贴" },
}

GymPartTimeData.Events = {
    front_towel = {
        id = "front_towel", type = "FRONT_DESK", area = "front_desk",
        title = "借毛巾", summary = "有人在等毛巾", priority = 2,
        interactionType = "SELECT_ITEM", expireTime = 24, spawnWeight = 10,
        prompt = "会员：“借条毛巾。”", items = FRONT_ITEMS, correct = "towel",
        resolvedText = "毛巾登记后递了出去。",
    },
    front_key = {
        id = "front_key", type = "FRONT_DESK", area = "front_desk",
        title = "储物柜钥匙", summary = "会员在等钥匙", priority = 2,
        interactionType = "SELECT_ITEM", expireTime = 25, spawnWeight = 9,
        prompt = "会员：“储物柜钥匙。”", items = FRONT_ITEMS, correct = "locker_key",
        resolvedText = "钥匙和号码终于对应上了。",
    },
    front_checkin = {
        id = "front_checkin", type = "FRONT_DESK", area = "front_desk",
        title = "简单签到", summary = "前台有人等待签到", priority = 2,
        interactionType = "SELECT_ITEM", expireTime = 23, spawnWeight = 8,
        prompt = "会员码已经亮起。", items = {
            { id = "scanner", text = "扫码签到" }, { id = "towel", text = "毛巾" },
            { id = "new_card", text = "新会员卡" }, { id = "locker_key", text = "钥匙" },
        }, correct = "scanner", resolvedText = "闸机响了一声，会员进场了。",
    },
    organize_dumbbells = {
        id = "organize_dumbbells", type = "ORGANIZE", area = "free_weights",
        title = "哑铃归位", summary = "哑铃放错了位置", priority = 1,
        interactionType = "MATCH", expireTime = 38, spawnWeight = 10,
        equipmentKind = "哑铃", weights = { "5", "7.5", "10", "12.5", "15", "20" },
        itemCount = { 2, 4 }, resolvedText = "哑铃重新回到了对应数字下面。",
    },
    organize_plates = {
        id = "organize_plates", type = "ORGANIZE", area = "free_weights",
        title = "杠铃片归位", summary = "杠铃片需要归位", priority = 1,
        interactionType = "MATCH", expireTime = 40, spawnWeight = 9,
        equipmentKind = "杠铃片", weights = { "5", "10", "15", "20", "25" },
        itemCount = { 2, 5 }, resolvedText = "杠铃片按重量挂回了架上。",
    },
    patrol_water = {
        id = "patrol_water", type = "SAFETY", area = "cardio",
        title = "地面积水", summary = "地面有一处反光", priority = 3,
        interactionType = "FIND_OBJECT", expireTime = 17, spawnWeight = 10,
        sceneHint = "跑步机、饮水台、长凳和地面都在视线里。",
        targets = {
            { id = "treadmill", text = "跑步机" }, { id = "bench", text = "长凳" },
            { id = "water_patch", text = "闪动的水渍", abnormal = true },
            { id = "water_station", text = "饮水台" },
        }, correct = "water_patch", resolvedText = "水渍被擦干，提示牌也放好了。",
    },
    patrol_towel = {
        id = "patrol_towel", type = "PATROL", area = "stretch",
        title = "遗落毛巾", summary = "拉伸区有遗落物", priority = 1,
        interactionType = "FIND_OBJECT", expireTime = 36, spawnWeight = 7,
        sceneHint = "垫子、泡沫轴、长凳和地面上有一样东西不属于这里。",
        targets = {
            { id = "mat", text = "瑜伽垫" }, { id = "roller", text = "泡沫轴" },
            { id = "lost_towel", text = "橙色毛巾", abnormal = true },
            { id = "bench", text = "长凳" },
        }, correct = "lost_towel", resolvedText = "毛巾被送回回收处，垫子也重新铺平。",
    },
    patrol_bench = {
        id = "patrol_bench", type = "PATROL", area = "machine_area",
        title = "整理长凳", summary = "长凳挡住了通道", priority = 2,
        interactionType = "FIND_OBJECT", expireTime = 27, spawnWeight = 7,
        sceneHint = "器械区的通道应该保持完整。",
        targets = {
            { id = "machine", text = "固定器械" }, { id = "crooked_bench", text = "歪斜的长凳", abnormal = true },
            { id = "mirror", text = "镜子" }, { id = "rack", text = "器械架" },
        }, correct = "crooked_bench", resolvedText = "长凳回到墙边，通道重新出现。",
    },
    refill_cups = {
        id = "refill_cups", type = "PATROL", area = "cardio",
        title = "补充水杯", summary = "饮水区缺杯", priority = 2,
        interactionType = "SELECT_ITEM", expireTime = 28, spawnWeight = 8,
        prompt = "饮水区的纸杯槽空了。", items = {
            { id = "cups", text = "纸杯" }, { id = "towels", text = "毛巾" },
            { id = "disinfectant", text = "消毒液" }, { id = "keys", text = "备用钥匙" },
        }, correct = "cups", resolvedText = "纸杯补进了饮水台。",
    },
    bench_spot = {
        id = "bench_spot", type = "SAFETY", area = "free_weights",
        title = "卧推保护", summary = "有人需要卧推保护", priority = 3,
        interactionType = "TIMING", expireTime = 18, spawnWeight = 8,
        timingWindow = { 0.42, 0.68 }, resolvedText = "杠铃平稳回架。",
    },
}

GymPartTimeData.EventOrder = {
    "front_towel", "front_key", "front_checkin", "organize_dumbbells",
    "organize_plates", "patrol_water", "patrol_towel", "patrol_bench",
    "refill_cups", "bench_spot",
}

GymPartTimeData.NpcEvents = {
    {
        id = "zhou_xu_bottle", npcId = "zhou_xu", eventId = "patrol_towel",
        title = "周序的保温杯", area = "stretch", interactionType = "FIND_OBJECT",
        summary = "长凳旁有一只保温杯", priority = 1, expireTime = 38, bonus = 2,
        prompt = "周序的保温杯停在长凳旁。",
        targets = {
            { id = "bench", text = "长凳" }, { id = "bottle", text = "保温杯", abnormal = true },
            { id = "mat", text = "垫子" }, { id = "roller", text = "泡沫轴" },
        }, correct = "bottle", resolvedText = "周序：“我的。”",
        highRelationLine = "周序：“你知道它不能离开我超过一组。”",
    },
    {
        id = "kun_kun_plates", npcId = "kun_kun", eventId = "organize_plates",
        title = "使用中的杠铃片", area = "free_weights", interactionType = "MATCH",
        summary = "昆坤训练后留下几片器械", priority = 1, expireTime = 40, bonus = 1,
        equipmentKind = "杠铃片", weights = { "10", "15", "20", "25" }, itemCount = { 2, 3 },
        resolvedText = "昆坤仍在使用的两片被留在杠上，其余已经归位。",
        highRelationLine = "昆坤：“最后两组。这个月的最后。”",
    },
    {
        id = "levi_spot", npcId = "levi", eventId = "bench_spot",
        title = "给莱维保护", area = "free_weights", interactionType = "TIMING",
        summary = "莱维准备做一组卧推", priority = 3, expireTime = 20,
        timingWindow = { 0.36, 0.72 }, bonus = 3, trustDelta = 1,
        resolvedText = "莱维：“谢了。”", highRelationLine = "莱维：“正好，来。”",
    },
}

return GymPartTimeData
