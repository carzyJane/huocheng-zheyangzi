local GymPartTimeData = {}

GymPartTimeData.Version = 5
GymPartTimeData.JournalSchemaVersion = 2
GymPartTimeData.MaxPerMonth = 1
GymPartTimeData.MaxRewardAdExtraShiftsPerMonth = 1
GymPartTimeData.EnergyCostPerShift = 12
GymPartTimeData.ShiftDurationSeconds = 10
GymPartTimeData.OriginalTimelineSeconds = 34
GymPartTimeData.IncomeStepSeconds = 4
GymPartTimeData.EventCount = { 5, 7 }
GymPartTimeData.InitialEventCount = 2
GymPartTimeData.MaxPendingEvents = 3
GymPartTimeData.SpawnInterval = { 7, 11 }
GymPartTimeData.BaseReward = { 18, 20 }
GymPartTimeData.MaxPerformanceBonus = 7
GymPartTimeData.NpcEncounterChance = 38

GymPartTimeData.AutoLogInterval = { 2, 3 }
GymPartTimeData.MaxVisibleLogs = 9
GymPartTimeData.DuplicateTip = 2
GymPartTimeData.NormalLogCount = { 4, 5 }
GymPartTimeData.IncidentChance = 35
GymPartTimeData.NpcMainEventChance = 40
GymPartTimeData.NpcMainEventFamiliarChance = 55
GymPartTimeData.NpcMainEventPityChance = 75
GymPartTimeData.SpecialChainChance = 15
GymPartTimeData.AutoLogs = {
    "整理了一组乱放的哑铃。", "给前台补了毛巾。",
    "有人把20kg放到了5kg的位置。", "给饮水区补了一叠纸杯。",
    "擦掉了跑步机旁边的一小片水。", "把挡路的长凳推回了墙边。",
    "登记了一把储物柜钥匙。", "帮一个会员看了最后一组卧推。",
    "把落单的杠铃片挂回了架子。", "前台又找到一只没人认领的摇摇杯。",
}

GymPartTimeData.JournalCategories = {
    { id = "operations", name = "馆务见闻", target = 4, icon = "clip",
      categoryImage = "image/ui/gym-part-time/categories/operations.png",
      description = "毛巾、钥匙和每天都缺的纸杯。" },
    { id = "equipment", name = "器械怪事", target = 4, icon = "gymDumbbell",
      categoryImage = "image/ui/gym-part-time/categories/equipment.png",
      description = "总有人发明新的器械摆放方式。" },
    { id = "regulars", name = "熟客记录", target = 12, icon = "relationship",
      categoryImage = "image/ui/gym-part-time/categories/regulars.png",
      description = "来得久了，有些人不用问名字。" },
    { id = "special", name = "特殊情况", target = 3, icon = "warning",
      categoryImage = "image/ui/gym-part-time/categories/special.png",
      description = "有些班，不太普通。" },
}
GymPartTimeData.JournalEntries = {
    { id="op_towel", category="operations", title="最后一条干净毛巾", icon="gymTowel", journalImage="image/ui/gym-part-time/journal/operations-towel.png", weight=10, description="它被拿走以后，前台开始认真思考什么叫库存。" },
    { id="op_key", category="operations", title="前台备用钥匙", icon="gymKey", journalImage="image/ui/gym-part-time/journal/operations-key.png", weight=9, description="名字叫备用，失踪频率却和常用的一样。" },
    { id="op_cups", category="operations", title="饮水机最后一个纸杯", icon="gymVending", journalImage="image/ui/gym-part-time/journal/operations-cups.png", weight=10, description="所有人都希望最后一个杯子由下一个人拿走。" },
    { id="op_shaker", category="operations", title="没人认领的摇摇杯", icon="gymVending", journalImage="image/ui/gym-part-time/journal/operations-shaker.png", weight=8, description="它在失物招领处待得比很多会员都久。" },
    { id="eq_20", category="equipment", title="永远不归位的20kg哑铃", icon="gymDumbbell", journalImage="image/ui/gym-part-time/journal/equipment-20kg.png", weight=10, description="它似乎认识所有位置，唯独不认识20kg的架子。" },
    { id="eq_wrong", category="equipment", title="5kg架上的20kg", icon="gymDumbbell", journalImage="image/ui/gym-part-time/journal/equipment-wrong-rack.png", weight=10, description="五公斤看起来很轻松，直到你伸手去拿。" },
    { id="eq_plate", category="equipment", title="神秘消失的2.5kg片", icon="profileStrength", journalImage="image/ui/gym-part-time/journal/equipment-missing-plate.png", weight=7, description="每个人都见过它，但没有人知道它现在在哪。" },
    { id="eq_bench", category="equipment", title="汗液覆盖率100%的长凳", icon="gymTraining", journalImage="image/ui/gym-part-time/journal/equipment-sweaty-bench.png", weight=8, description="你开始怀疑这张凳子刚从泳池里回来。" },
    { id="zhou_bottle", category="regulars", title="很眼熟的保温杯", icon="gymVending",
      journalImage="image/ui/gym-part-time/regulars/zhou-bottle.png",
      npcId="zhou_xu", weight=8, description="杯子先占了长凳，主人还在严格执行另一台器械的计划。" },
    { id="zhou_again", category="regulars", title="它今天练有氧", icon="gymVending",
      journalImage="image/ui/gym-part-time/regulars/zhou-bottle-cardio.png",
      npcId="zhou_xu", minTrust=20, requiresJournal="zhou_bottle", weight=6,
      description="保温杯从老位置失踪，最后在跑步机旁完成了自主训练。" },
    { id="levi_last", category="regulars", title="最后一组的护腕", icon="gymTraining",
      journalImage="image/ui/gym-part-time/regulars/levi-wrap-first.png",
      npcId="levi", weight=8, description="莱维说这是最后一组，护腕显然没有收到通知。" },
    { id="levi_spot", category="regulars", title="另一只护腕", icon="gymTraining",
      journalImage="image/ui/gym-part-time/regulars/levi-wrap-second.png",
      npcId="levi", minTrust=20, requiresJournal="levi_last", weight=6,
      description="他戴着另一只回来找它，并顺便把寻找解释成了热身。" },
    { id="tang_watch", category="regulars", title="屏幕朝下的手机", icon="profilePerson",
      journalImage="image/ui/gym-part-time/regulars/tang-phone-down.png",
      npcId="tang_bo", weight=8, description="手机扣在腿上，唐薄坚持自己只是在看组间休息时间。" },
    { id="tang_phone", category="regulars", title="屏幕朝上的手机", icon="profilePerson",
      journalImage="image/ui/gym-part-time/regulars/tang-phone-up.png",
      npcId="tang_bo", minTrust=20, requiresJournal="tang_watch", weight=6,
      description="昆坤经过时她没有抬头。手机替所有人洗清了嫌疑。" },
    { id="kun_plates_more", category="regulars", title="昆坤的杠铃片殖民地", icon="profileStrength",
      journalImage="image/ui/gym-part-time/regulars/kunkun-plates.png",
      npcId="kun_kun", weight=8, description="附近的20kg片逐渐迁徙到同一根杠铃旁，数据对此表示满意。" },
    { id="biyi_towel_record", category="regulars", title="毕仪补完的登记表", icon="gymTowel",
      journalImage="image/ui/gym-part-time/regulars/biyi-checklist.png",
      npcId="bi_yi", weight=7, description="毛巾已经拿走，缺失的一格却被她当成了线上事故。" },
    { id="hao_cup_tower", category="regulars", title="没有新人的纸杯婚礼", icon="gymVending",
      journalImage="image/ui/gym-part-time/regulars/hao-cup-wedding.png",
      npcId="hao_tiantian", weight=7, description="浩天天补了纸杯，也顺手为它们安排了一场没有新人的婚礼。" },
    { id="lusi_label", category="regulars", title="露斯重做的柜门标签", icon="gymKey",
      journalImage="image/ui/gym-part-time/regulars/lusi-locker-label.png",
      npcId="lu_si", weight=7, description="柜子没有变化，但歪掉的界面终于通过了她的验收。" },
    { id="linwen_folded_towel", category="regulars", title="叠得很整齐的脏毛巾", icon="gymTowel",
      journalImage="image/ui/gym-part-time/regulars/linwen-folded-towel.png",
      npcId="lin_wen", weight=7, description="林稳把它叠得像新的一样，然后承认整齐不代表干净。" },
    { id="jingtai_first_aid", category="regulars", title="失去行医资格的薄荷糖", icon="gymFirstAid",
      journalImage="image/ui/gym-part-time/regulars/jingtai-first-aid.png",
      npcId="jing_tai", weight=7, description="急救箱里有绷带和薄荷糖。后者刚被静态取消医疗器械资格。" },
    { id="sp_power", category="special", title="突然停电", icon="warning", journalImage="image/ui/gym-part-time/journal/special-power-outage.png", weight=3 },
    { id="sp_rain", category="special", title="下暴雨没人走", icon="warning", journalImage="image/ui/gym-part-time/journal/special-heavy-rain.png", weight=3 },
    { id="sp_last", category="special", title="健身房最后一个人", icon="warning", journalImage="image/ui/gym-part-time/journal/special-last-person.png", weight=3 },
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
    { id="everyone_knows_me", category="regulars", threshold=8, name="这地方都认识我了", description="NPC事件更容易带来未解锁见闻", npcUnseenWeightBonus=1.5 },
    { id="on_the_spot", category="special", threshold=2, name="临场反应", description="兼职精力消耗 -1", energyCostDiscount=1 },
    { id="gym_old_hand", totalThreshold=17, name="健身房老油条", description="兼职收入上限 +2 / 消费入口购入价格 -15%", maxRewardBonus=2, purchaseDiscount=0.15 },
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
    -- 这两张历史切图的文件名与人物内容相反；这里按实际画面绑定，避免改动 Maker 资源映射。
    { npcId = "zhou_xu", text = "加油。计划里允许你喘口气。", asset = "image/ui/gym-part-time/npc-dialogue/levi.png" },
    { npcId = "levi", text = "你这么缺钱吗？", asset = "image/ui/gym-part-time/npc-dialogue/zhou-xu.png" },
    { npcId = "tang_bo", text = "你怎么也变成 NPC 了。", asset = "image/ui/gym-part-time/npc-dialogue/tang-bo.png" },
    { npcId = "bi_yi", text = "上岗，也要标准。", asset = "image/ui/gym-part-time/npc-dialogue/bi-yi.png" },
    { npcId = "hao_tiantian", text = "诶？你在这里上班呀！", asset = "image/ui/gym-part-time/npc-dialogue/hao-tiantian.png" },
    { npcId = "kun_kun", text = "打工可以，训练别停。", asset = "image/ui/gym-part-time/npc-dialogue/kun-kun.png" },
    { npcId = "lu_si", text = "来打工？别拖效率。", asset = "image/ui/gym-part-time/npc-dialogue/lu-si.png" },
    { npcId = "lin_wen", text = "挺好，踏实干。", asset = "image/ui/gym-part-time/npc-dialogue/lin-wen.png" },
    { npcId = "jing_tai", text = "工牌戴好，别出事！", asset = "image/ui/gym-part-time/npc-dialogue/jing-tai.png" },
}

GymPartTimeData.IncidentChains = {
    { id="missing_spare_key", area="frontDesk", tone="funny", stages={
        { at=7, text="前台突然找不到备用钥匙。" },
        { at=12, text="原来被上一班挂在毛巾架后面了。" },
    } },
    { id="mismatched_pair", area="freeWeight", tone="funny", stages={
        { at=9, text="有会员把两只不同重量的哑铃放成了一对。" },
        { at=14, text="它们很快被拆散，各自回到了正确的位置。" },
    } },
}

GymPartTimeData.SpecialChains = {
    { id="power_outage", journalId="sp_power", area="general", tone="special", stages={
        { at=8, text="健身房突然黑了一下。" }, { at=11, text="跑步机全部停了。" },
        { at=15, text="应急灯亮起来。" }, { at=22, text="电又回来了。" },
    } },
    { id="heavy_rain", journalId="sp_rain", area="general", tone="special", stages={
        { at=10, text="窗外的雨突然很大。" }, { at=15, text="原本准备离开的几个人又坐了回来。" },
        { at=21, text="前台附近的人越来越多。" },
    } },
    { id="last_person", journalId="sp_last", area="general", tone="special", stages={
        { at=18, text="广播已经提醒闭馆。" }, { at=23, text="自由重量区还剩一个人。" },
        { at=28, text="你看了看时间。" },
    } },
}

GymPartTimeData.NpcStoryEvents = {
    { id="biyi_towel_protocol", npcId="bi_yi", weight=7, journalId="biyi_towel_record", signatureItem="毛巾", stages={
        { at=7, text="毕仪拿走一条毛巾。" }, { at=14, text="她发现登记表少了一格。" },
        { at=22, text="毕仪补上那一格。毛巾终于合法了。" },
      } },
    { id="biyi_dumbbell_validation", npcId="bi_yi", minTrust=20, weight=5, signatureItem="哑铃", stages={
        { at=8, text="毕仪看着放错位置的哑铃。" }, { at=16, text="她说：‘重量正确，地址错误。’" },
        { at=24, text="哑铃通过了第二次部署。" },
      } },
    { id="hao_first_shift_photo", npcId="hao_tiantian", weight=7, signatureItem="手机", stages={
        { at=6, text="浩天天发现你戴着工牌。" }, { at=13, text="他绕到前台外面拍了一张。" },
        { at=21, text="浩天天：‘打工仙女，完全职业照。’" },
      } },
    { id="hao_cup_tower", npcId="hao_tiantian", weight=5, journalId="hao_cup_tower", signatureItem="纸杯", stages={
        { at=7, text="浩天天帮你补纸杯。" }, { at=15, text="纸杯被摆成了一座婚礼蛋糕。" },
        { at=23, text="你拆掉了这场没有新人的婚礼。" },
      } },
    { id="kun_shift_is_cardio", npcId="kun_kun", weight=7, signatureItem="杠铃片", stages={
        { at=5, text="昆坤看见你搬杠铃片。" }, { at=13, text="昆坤：‘算低强度有氧。’" },
        { at=21, text="他没有帮忙，但替这项劳动完成了分类。" },
      } },
    { id="kun_camera_tripod", npcId="kun_kun", minTrust=20, weight=5, signatureItem="手机支架", stages={
        { at=8, text="昆坤的手机支架挡住了通道。" }, { at=15, text="你把它挪开二十厘米。" },
        { at=23, text="画面安全了，构图受了轻伤。" },
      } },
    { id="lusi_efficiency_review", npcId="lu_si", weight=7, signatureItem="纸杯", stages={
        { at=6, text="露斯看了看空纸杯架。" }, { at=12, text="她又看了看你。" },
        { at=20, text="露斯：‘用户已经在缺水，需求还在排期。’" },
      } },
    { id="lusi_label_revision", npcId="lu_si", weight=5, journalId="lusi_label", signatureItem="标签", stages={
        { at=7, text="露斯把歪掉的储物柜标签撕下来。" }, { at=15, text="她重新贴了一张。" },
        { at=23, text="柜子没变，界面终于能用了。" },
      } },
    { id="linwen_quiet_help", npcId="lin_wen", weight=7, signatureItem="杠铃片", stages={
        { at=7, text="林稳路过一地杠铃片。" }, { at=14, text="她顺手挂回去两片。" },
        { at=22, text="林稳：‘看见了，就做一点。’" },
      } },
    { id="linwen_towel_fold", npcId="lin_wen", weight=5, journalId="linwen_folded_towel", signatureItem="毛巾", stages={
        { at=6, text="林稳把用过的毛巾叠得很整齐。" }, { at=15, text="你提醒那仍然是用过的。" },
        { at=23, text="林稳：‘整齐不代表干净。人也一样。’" },
      } },
    { id="jingtai_badge_check", npcId="jing_tai", weight=7, signatureItem="工牌", stages={
        { at=5, text="静态盯着你的工牌看了三秒。" }, { at=12, text="静态：‘名字对。人也还在。’" },
        { at=20, text="本次身份校验通过。" },
      } },
    { id="jingtai_first_aid_audit", npcId="jing_tai", weight=5, journalId="jingtai_first_aid", signatureItem="急救箱", stages={
        { at=6, text="静态打开前台急救箱。" }, { at=14, text="里面有三卷绷带和一包薄荷糖。" },
        { at=22, text="薄荷糖被取消了医疗器械资格。" },
      } },
    { id="zhou_cup_first", npcId="zhou_xu", weight=10, journalId="zhou_bottle",
      signatureItem="保温杯", stages={
        { at=8, text="长凳旁边多了一个熟悉的保温杯。" }, { at=14, text="周序还没出现。" },
        { at=22, text="周序终于从器械区走过来。" }, { at=27, text="周序：“我的。”" },
      } },
    { id="zhou_cup_cardio", npcId="zhou_xu", minTrust=20, requiresJournal="zhou_bottle",
      weight=7, journalId="zhou_again",
      signatureItem="保温杯", stages={
        { at=7, text="周序回来找保温杯。" }, { at=14, text="长凳、器械架和前台都没有。" },
        { at=23, text="最后在跑步机旁边找到了。" }, { at=27, text="周序：“它今天练有氧。”" },
      } },
    { id="levi_last_set", npcId="levi", weight=10, journalId="levi_last",
      signatureItem="护腕", stages={
        { at=8, text="莱维走到卧推凳旁边。" }, { at=13, text="杠铃片又加了一点。" },
        { at=19, text="他朝前台看了一眼。" }, { at=23, text="莱维：“最后一组。”" },
      } },
    { id="levi_spot_story", npcId="levi", minTrust=20, requiresJournal="levi_last",
      weight=7, journalId="levi_spot",
      signatureItem="护腕", stages={
        { at=6, text="莱维把护腕重新缠紧。" }, { at=11, text="他朝你招了招手。" },
        { at=15, text="莱维：“帮我看一下。”" }, { at=23, text="你过去帮他看完了最后一下。" },
      } },
    { id="kun_more_plates", npcId="kun_kun", weight=10, journalId="kun_plates_more",
      signatureItem="杠铃片", stages={
        { at=5, text="昆坤开始深蹲。" }, { at=13, text="附近的20kg片明显少了一截。" },
      } },
    { id="tang_watching", npcId="tang_bo", weight=10, journalId="tang_watch",
      signatureItem="手机", stages={
        { at=9, text="唐薄在拉伸区坐了一会儿。" }, { at=13, text="手机没看几眼。" },
        { at=18, text="昆坤从自由重量区经过。" },
      } },
    { id="tang_not_watching", npcId="tang_bo", minTrust=20, requiresJournal="tang_watch",
      weight=8, journalId="tang_phone",
      signatureItem="手机", stages={
        { at=11, text="昆坤从旁边经过。" }, { at=13, text="唐薄继续刷手机。" },
      } },
}

return GymPartTimeData
