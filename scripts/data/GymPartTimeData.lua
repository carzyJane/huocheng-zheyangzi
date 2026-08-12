local GymPartTimeData = {}

GymPartTimeData.Version = 4
GymPartTimeData.MaxPerMonth = 2
GymPartTimeData.EnergyCostPerShift = 5
GymPartTimeData.ShiftDurationSeconds = 34
GymPartTimeData.EventCount = { 5, 7 }
GymPartTimeData.InitialEventCount = 2
GymPartTimeData.MaxPendingEvents = 3
GymPartTimeData.SpawnInterval = { 7, 11 }
GymPartTimeData.BaseReward = { 18, 20 }
GymPartTimeData.MaxPerformanceBonus = 7
GymPartTimeData.NpcEncounterChance = 38
GymPartTimeData.NpcStickerChance = 45

GymPartTimeData.AutoLogInterval = { 4, 6 }
GymPartTimeData.MaxVisibleLogs = 5
GymPartTimeData.DuplicateTip = 2
GymPartTimeData.AutoLogs = {
    "整理了一组乱放的哑铃。", "给前台补了毛巾。",
    "有人把20kg放到了5kg的位置。", "给饮水区补了一叠纸杯。",
    "擦掉了跑步机旁边的一小片水。", "把挡路的长凳推回了墙边。",
    "登记了一把储物柜钥匙。", "帮一个会员看了最后一组卧推。",
    "把落单的杠铃片挂回了架子。", "前台又找到一只没人认领的摇摇杯。",
}

GymPartTimeData.JournalCategories = {
    { id = "operations", name = "馆务见闻", target = 4, icon = "clip", description = "毛巾、钥匙和每天都缺的纸杯。" },
    { id = "equipment", name = "器械怪事", target = 4, icon = "gymDumbbell", description = "总有人发明新的器械摆放方式。" },
    { id = "regulars", name = "熟客记录", target = 6, icon = "relationship", description = "来得久了，有些人不用问名字。" },
    { id = "special", name = "特殊情况", target = 3, icon = "warning", description = "有些班，不太普通。" },
}
GymPartTimeData.JournalEntries = {
    { id="op_towel", category="operations", title="最后一条干净毛巾", icon="gymTowel", weight=10, description="它被拿走以后，前台开始认真思考什么叫库存。" },
    { id="op_key", category="operations", title="前台备用钥匙", icon="gymKey", weight=9, description="名字叫备用，失踪频率却和常用的一样。" },
    { id="op_cups", category="operations", title="饮水机最后一个纸杯", icon="gymVending", weight=10, description="所有人都希望最后一个杯子由下一个人拿走。" },
    { id="op_shaker", category="operations", title="没人认领的摇摇杯", icon="gymVending", weight=8, description="它在失物招领处待得比很多会员都久。" },
    { id="eq_20", category="equipment", title="永远不归位的20kg哑铃", icon="gymDumbbell", weight=10, description="它似乎认识所有位置，唯独不认识20kg的架子。" },
    { id="eq_wrong", category="equipment", title="5kg架上的20kg", icon="gymDumbbell", weight=10, description="五公斤看起来很轻松，直到你伸手去拿。" },
    { id="eq_plate", category="equipment", title="神秘消失的2.5kg片", icon="profileStrength", weight=7, description="每个人都见过它，但没有人知道它现在在哪。" },
    { id="eq_bench", category="equipment", title="汗液覆盖率100%的长凳", icon="gymTraining", weight=8, description="你开始怀疑这张凳子刚从泳池里回来。" },
    { id="zhou_bottle", category="regulars", title="很眼熟的保温杯", icon="gymVending", npcId="zhou_xu", weight=8 },
    { id="zhou_again", category="regulars", title="今天也带着保温杯", icon="gymVending", npcId="zhou_xu", minTrust=20, weight=6 },
    { id="levi_last", category="regulars", title="最后一组", icon="gymTraining", npcId="levi", weight=8 },
    { id="levi_spot", category="regulars", title="“帮我看一下”", icon="gymTraining", npcId="levi", minTrust=20, weight=6 },
    { id="tang_watch", category="regulars", title="她在看谁", icon="profilePerson", npcId="tang_bo", weight=8 },
    { id="tang_phone", category="regulars", title="手机比训练重要", icon="profilePerson", npcId="tang_bo", minTrust=20, weight=6 },
    { id="sp_power", category="special", title="突然停电", icon="warning", weight=3 },
    { id="sp_rain", category="special", title="下暴雨没人走", icon="warning", weight=3 },
    { id="sp_last", category="special", title="健身房最后一个人", icon="warning", weight=3 },
}

for _, entry in ipairs(GymPartTimeData.JournalEntries) do
    entry.description = entry.description or "这条记录没什么大事，所以才值得记下来。"
end

function GymPartTimeData.Category(id)
    for _, category in ipairs(GymPartTimeData.JournalCategories) do
        if category.id == id then return category end
    end
end

function GymPartTimeData.NextReward(categoryId, current)
    for _, reward in ipairs(GymPartTimeData.JournalRewards) do
        if reward.category == categoryId and current < (reward.threshold or 0) then return reward end
    end
    return nil
end
GymPartTimeData.JournalRewards = {
    { id="quick_hands", category="operations", threshold=2, name="手脚麻利", description="健身房兼职基础工资 +1", baseRewardBonus=1 },
    { id="equipment_familiar", category="equipment", threshold=2, name="器械熟悉", description="兼职本班额外收入 +1", shiftRewardBonus=1 },
    { id="familiar_face", category="regulars", threshold=3, name="熟面孔", description="熟客值班见闻出现概率小幅提高", npcJournalBonus=10 },
    { id="on_the_spot", category="special", threshold=2, name="临场反应", description="兼职精力消耗 -1", energyCostDiscount=1 },
    { id="gym_old_hand", totalThreshold=17, name="健身房老油条", description="兼职收入上限小幅提高", maxRewardBonus=2 },
}

-- One decorative sticker is selected per shift and reused on both the floor
-- and settlement pages. Cycling by shift keeps all supplied artwork visible
-- over time without crowding three characters into one mobile screen.
GymPartTimeData.DecorativeStickers = {
    {
        id = "staff_cheer",
        asset = "image/ui/gym-part-time/staff-cheer-sticker.png",
    },
    {
        id = "tangbo_npc",
        asset = "image/ui/gym-part-time/tangbo-sticker.png",
    },
    {
        id = "staff_money",
        asset = "image/ui/gym-part-time/staff-money-sticker.png",
    },
}

function GymPartTimeData.DecorativeStickerAt(sequence)
    local stickers = GymPartTimeData.DecorativeStickers
    if #stickers == 0 then return nil end
    local index = ((math.max(1, tonumber(sequence) or 1) - 1) % #stickers) + 1
    return stickers[index]
end

function GymPartTimeData.GetDecorativeSticker(id)
    for _, sticker in ipairs(GymPartTimeData.DecorativeStickers) do
        if sticker.id == id then return sticker end
    end
    return GymPartTimeData.DecorativeStickers[1]
end

GymPartTimeData.Areas = {
    { id = "front_desk", name = "前台", icon = "clip" },
    { id = "free_weights", name = "自由重量区", icon = "gym" },
    { id = "machine_area", name = "器械区", icon = "strength" },
    { id = "cardio", name = "有氧区", icon = "warning" },
    { id = "stretch", name = "拉伸区", icon = "health" },
}

local FRONT_ITEMS = {
    { id = "towel", text = "毛巾", icon = "gymTowel" },
    { id = "locker_key", text = "钥匙", icon = "gymKey" },
    { id = "water", text = "水", icon = "gymVending" },
    { id = "ice_bag", text = "冰袋", icon = "gymFirstAid" },
}

GymPartTimeData.Events = {
    front_towel = {
        id = "front_towel", type = "FRONT_DESK", area = "front_desk",
        title = "会员在前台等毛巾", summary = "已经等了一会儿", priority = 2,
        icon = "gymTowel", areaLabel = "前台",
        interactionType = "SELECT_ITEM", expireTime = 24, spawnWeight = 10,
        prompt = "会员：“借条毛巾。”", items = FRONT_ITEMS, correct = "towel",
        resolvedText = "毛巾登记后递了出去。",
    },
    front_key = {
        id = "front_key", type = "FRONT_DESK", area = "front_desk",
        title = "会员来借储物柜钥匙", summary = "号码已经登记好了", priority = 2,
        icon = "gymKey", areaLabel = "前台",
        interactionType = "SELECT_ITEM", expireTime = 25, spawnWeight = 9,
        prompt = "会员：“储物柜钥匙。”", items = FRONT_ITEMS, correct = "locker_key",
        resolvedText = "钥匙和号码终于对应上了。",
    },
    front_ice = {
        id = "front_ice", type = "FRONT_DESK", area = "front_desk",
        title = "会员想拿个冰袋", summary = "手腕刚才碰了一下", priority = 2,
        icon = "gymFirstAid", areaLabel = "前台",
        interactionType = "SELECT_ITEM", expireTime = 25, spawnWeight = 8,
        prompt = "会员：“有冰袋吗？”", items = FRONT_ITEMS, correct = "ice_bag",
        resolvedText = "冰袋递出去了。",
    },
    organize_dumbbells = {
        id = "organize_dumbbells", type = "ORGANIZE", area = "free_weights",
        title = "哑铃归位", summary = "哑铃放错了位置", priority = 1,
        icon = "gymDumbbell", areaLabel = "自由重量区",
        interactionType = "MATCH", expireTime = 38, spawnWeight = 10,
        equipmentKind = "哑铃", weights = { "5", "7.5", "10", "12.5", "15", "20" },
        itemCount = { 2, 4 }, resolvedText = "哑铃重新回到了对应数字下面。",
    },
    organize_plates = {
        id = "organize_plates", type = "ORGANIZE", area = "free_weights",
        title = "杠铃片归位", summary = "杠铃片需要归位", priority = 1,
        icon = "profileStrength", areaLabel = "自由重量区",
        interactionType = "MATCH", expireTime = 40, spawnWeight = 9,
        equipmentKind = "杠铃片", weights = { "5", "10", "15", "20", "25" },
        itemCount = { 2, 5 }, resolvedText = "杠铃片按重量挂回了架上。",
    },
    patrol_water = {
        id = "patrol_water", type = "SAFETY", area = "cardio",
        title = "跑步机旁边有水", summary = "地面有一处明显反光", priority = 3,
        icon = "gymFloorHazard", areaLabel = "有氧区",
        interactionType = "DRAG_CLEAN", expireTime = 20, spawnWeight = 10,
        requiredStrokes = 5, sceneHint = "拖动抹布，把水渍擦干。",
        resolvedText = "地面擦干了。",
    },
    patrol_towel = {
        id = "patrol_towel", type = "PATROL", area = "stretch",
        title = "遗落毛巾", summary = "拉伸区有遗落物", priority = 1,
        icon = "gymTowel", areaLabel = "拉伸区",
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
        icon = "gymTraining", areaLabel = "器械区",
        interactionType = "FIND_OBJECT", expireTime = 27, spawnWeight = 7,
        sceneHint = "器械区的通道应该保持完整。",
        targets = {
            { id = "machine", text = "固定器械" }, { id = "crooked_bench", text = "歪斜的长凳", abnormal = true },
            { id = "mirror", text = "镜子" }, { id = "rack", text = "器械架" },
        }, correct = "crooked_bench", resolvedText = "长凳回到墙边，通道重新出现。",
    },
    refill_cups = {
        id = "refill_cups", type = "PATROL", area = "cardio",
        title = "饮水机没杯子了", summary = "补一叠纸杯", priority = 2,
        icon = "gymVending", areaLabel = "有氧区 · 饮水区",
        interactionType = "HOLD", expireTime = 28, spawnWeight = 8,
        holdDuration = 1.1, prompt = "按住补充纸杯。",
        resolvedText = "纸杯补好了。",
    },
    bench_spot = {
        id = "bench_spot", type = "SAFETY", area = "free_weights",
        title = "卧推保护", summary = "有人需要卧推保护", priority = 3,
        icon = "gymTraining", areaLabel = "自由重量区",
        interactionType = "TIMING", expireTime = 18, spawnWeight = 8,
        timingWindow = { 0.42, 0.68 }, resolvedText = "杠铃平稳回架。",
    },
}

GymPartTimeData.EventOrder = {
    "front_towel", "front_key", "front_ice", "organize_dumbbells",
    "organize_plates", "patrol_water", "patrol_towel", "patrol_bench",
    "refill_cups", "bench_spot",
}

GymPartTimeData.NpcEvents = {
    {
        id = "zhou_xu_bottle", npcId = "zhou_xu", eventId = "patrol_towel",
        title = "周序的保温杯", area = "stretch", interactionType = "FIND_OBJECT",
        summary = "长凳旁有一只保温杯", priority = 1, expireTime = 38, bonus = 2,
        icon = "gymVending", areaLabel = "自由重量区",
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
        icon = "profileStrength", areaLabel = "自由重量区",
        equipmentKind = "杠铃片", weights = { "10", "15", "20", "25" }, itemCount = { 2, 3 },
        resolvedText = "昆坤仍在使用的两片被留在杠上，其余已经归位。",
        highRelationLine = "昆坤：“最后两组。这个月的最后。”",
    },
    {
        id = "levi_spot", npcId = "levi", eventId = "bench_spot",
        title = "给莱维保护", area = "free_weights", interactionType = "TIMING",
        summary = "莱维准备做一组卧推", priority = 3, expireTime = 20,
        icon = "gymTraining", areaLabel = "自由重量区",
        timingWindow = { 0.36, 0.72 }, bonus = 3, trustDelta = 1,
        resolvedText = "莱维：“谢了。”", highRelationLine = "莱维：“正好，来。”",
    },
    {
        id = "tang_bo_water", npcId = "tang_bo", eventId = "front_towel",
        title = "唐薄站在前台", area = "front_desk", interactionType = "SELECT_ITEM",
        summary = "她说今天只拿一瓶水", priority = 2, expireTime = 27, bonus = 1,
        icon = "gymVending", areaLabel = "前台", prompt = "唐薄：“水就行。今天不拍。”",
        items = FRONT_ITEMS, correct = "water", resolvedText = "唐薄：“谢谢，今天算有氧。”",
        highRelationLine = "唐薄：“老样子。不是毛巾，是水。”",
    },
}

GymPartTimeData.NpcStickers = {
    { npcId = "zhou_xu", text = "加油。计划里允许你喘口气。" },
    { npcId = "levi", text = "你这么缺钱吗？" },
    { npcId = "tang_bo", text = "你怎么也变成 NPC 了。" },
}

return GymPartTimeData
