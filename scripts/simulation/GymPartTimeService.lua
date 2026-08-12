local GymPartTimeData = require("data.GymPartTimeData")
local EconomySystem = require("simulation.EconomySystem")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local UnifiedState = require("core.UnifiedState")

local GymPartTimeService = {}
local AddLog

local function CurrentMonthKey(state)
    local time = state.time or {}
    return string.format("%d-%02d", time.year or 1, time.month or 1)
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local copied = {}
    for key, item in pairs(value) do copied[key] = Copy(item) end
    return copied
end

local function EntryById(id)
    for _, entry in ipairs(GymPartTimeData.JournalEntries or {}) do
        if entry.id == id then return entry end
    end
    return nil
end

local function CategoryCount(partTime, categoryId)
    local count = 0
    for id in pairs(partTime.journalUnlocked or {}) do
        local entry = EntryById(id)
        if entry and entry.category == categoryId then count = count + 1 end
    end
    return count
end

local function TotalJournalCount(partTime)
    local count = 0
    for _ in pairs(partTime.journalUnlocked or {}) do count = count + 1 end
    return count
end

local function HasReward(partTime, id)
    return partTime.journalRewards and partTime.journalRewards[id] == true
end

local function RewardValue(partTime, key)
    local total = 0
    for _, reward in ipairs(GymPartTimeData.JournalRewards or {}) do
        if HasReward(partTime, reward.id) then total = total + (reward[key] or 0) end
    end
    return total
end

local function EligibleNpc(state, npcId, minTrust)
    local relation = NpcRelationshipService.GetState(state, npcId)
    return relation and relation.introCompleted == true and relation.isActive ~= false
        and not relation.permanentlyGone and not relation.temporarilyUnavailable
        and (relation.trust or 0) >= (minTrust or 0)
end

local function EligibleEntries(state, category)
    local result = {}
    for _, entry in ipairs(GymPartTimeData.JournalEntries or {}) do
        if (not category or entry.category == category)
            and (not entry.npcId or EligibleNpc(state, entry.npcId, entry.minTrust)) then
            table.insert(result, entry)
        end
    end
    return result
end

local function WeightedPick(entries, partTime)
    if #entries == 0 then return nil end
    local total = 0
    for _, entry in ipairs(entries) do
        local weight = entry.weight or 1
        if not partTime.journalUnlocked[entry.id] then
            weight = weight * (1 + math.min(2, (partTime.shiftsWithoutNew or 0) * 0.25))
            if entry.category == "regulars" then
                weight = weight * (1 + RewardValue(partTime, "npcUnseenWeightBonus"))
            end
        end
        total = total + weight
    end
    local roll = math.random() * total
    for _, entry in ipairs(entries) do
        local weight = entry.weight or 1
        if not partTime.journalUnlocked[entry.id] then
            weight = weight * (1 + math.min(2, (partTime.shiftsWithoutNew or 0) * 0.25))
            if entry.category == "regulars" then
                weight = weight * (1 + RewardValue(partTime, "npcUnseenWeightBonus"))
            end
        end
        roll = roll - weight
        if roll <= 0 then return entry end
    end
    return entries[#entries]
end

local function PickOne(items)
    if not items or #items == 0 then return nil end
    return Copy(items[math.random(1, #items)])
end

local function PickNpcStoryEvent(state, partTime)
    local candidates, total = {}, 0
    for _, event in ipairs(GymPartTimeData.NpcStoryEvents or {}) do
        local relation = NpcRelationshipService.GetState(state, event.npcId)
        local unlocked = partTime.journalUnlocked or {}
        if EligibleNpc(state, event.npcId, event.minTrust)
            and (not event.requiresJournal or unlocked[event.requiresJournal]) then
            local weight = event.weight or 1
            if event.journalId and not unlocked[event.journalId] then
                weight = weight * (1 + RewardValue(partTime, "npcUnseenWeightBonus"))
            end
            if relation then
                total = total + weight
                table.insert(candidates, { event = event, weight = weight })
            end
        end
    end
    if total <= 0 then return nil end
    local roll = math.random() * total
    for _, item in ipairs(candidates) do
        roll = roll - item.weight
        if roll <= 0 then return Copy(item.event) end
    end
    return Copy(candidates[#candidates].event)
end

local function PickGuaranteedNpcStoryEvent(state, partTime)
    local selected = PickNpcStoryEvent(state, partTime)
    if selected then return selected end
    -- A shift result always needs one familiar face.  If this save has not
    -- formally introduced a gym NPC yet, use only a base (no trust/journal
    -- prerequisite) vignette so no relationship progress is leaked.
    local fallback = {}
    for _, event in ipairs(GymPartTimeData.NpcStoryEvents or {}) do
        if not event.minTrust and not event.requiresJournal then
            table.insert(fallback, event)
        end
    end
    return PickOne(fallback)
end

local function StickerForNpc(npcId)
    for _, sticker in ipairs(GymPartTimeData.NpcStickers or {}) do
        if sticker.npcId == npcId then return Copy(sticker) end
    end
    return { npcId = npcId, text = "今天也在这里碰见了。" }
end

local function ChainSummary(chain)
    local stages = chain and chain.stages or {}
    local last = stages[#stages]
    return last and last.text or "值班期间发生了一件很难写进交接表的事。"
end

local function NpcChainSummary(chain)
    local stages = chain and chain.stages or {}
    if #stages == 0 then return ChainSummary(chain) end
    local first = stages[1] and stages[1].text or nil
    local last = stages[#stages] and stages[#stages].text or nil
    if first and last and first ~= last then return first .. " " .. last end
    return last or first or ChainSummary(chain)
end

local function ActivateChains(state, partTime, shift)
    shift.activeChains = {}
    shift.eventJournalIds = {}
    if math.random(1, 100) <= GymPartTimeData.IncidentChance then
        local incident = PickOne(GymPartTimeData.IncidentChains)
        if incident then table.insert(shift.activeChains, incident) end
    end
    local npcChance = HasReward(partTime, "familiar_face")
        and GymPartTimeData.NpcMainEventFamiliarChance or GymPartTimeData.NpcMainEventChance
    if (partTime.shiftsWithoutNpc or 0) >= 2 then
        npcChance = GymPartTimeData.NpcMainEventPityChance
    end
    if math.random(1, 100) <= npcChance then
        local npcEvent = PickNpcStoryEvent(state, partTime)
        if npcEvent then
            npcEvent.kind = "npc"
            table.insert(shift.activeChains, npcEvent)
            shift.npcMainEventId = npcEvent.id
            shift.npcMainEventTriggered = true
            if npcEvent.journalId then shift.eventJournalIds[npcEvent.journalId] = true end
            if npcEvent.signatureItem then
                partTime.itemFamiliarity = partTime.itemFamiliarity or {}
                local key = npcEvent.npcId .. ":" .. npcEvent.signatureItem
                partTime.itemFamiliarity[key] = (partTime.itemFamiliarity[key] or 0) + 1
            end
        end
    end
    if math.random(1, 100) <= GymPartTimeData.SpecialChainChance then
        local special = PickOne(GymPartTimeData.SpecialChains)
        if special then
            special.kind = "special"
            table.insert(shift.activeChains, special)
            if special.journalId then shift.eventJournalIds[special.journalId] = true end
        end
    end
    for _, chain in ipairs(shift.activeChains) do chain.nextStage = 1 end
end

local function TickChains(shift)
    local changed = false
    for _, chain in ipairs(shift.activeChains or {}) do
        local stages = chain.stages or {}
        while chain.nextStage and stages[chain.nextStage]
            and (shift.elapsedTime or 0) >= (stages[chain.nextStage].at or 0) do
            AddLog(shift, stages[chain.nextStage].text, chain.kind or "incident")
            chain.nextStage = chain.nextStage + 1
            changed = true
        end
    end
    return changed
end

local function SelectNpcSticker(state, partTime)
    local chance = GymPartTimeData.NpcStickerChance + RewardValue(partTime, "npcJournalBonus")
    if math.random(1, 100) > chance then return nil end
    local candidates = {}
    for _, sticker in ipairs(GymPartTimeData.NpcStickers or {}) do
        if EligibleNpc(state, sticker.npcId, 0) then table.insert(candidates, sticker) end
    end
    if #candidates == 0 then return nil end
    return Copy(candidates[math.random(1, #candidates)])
end

AddLog = function(shift, text, kind)
    shift.logSequence = (shift.logSequence or 0) + 1
    local elapsed = math.floor(shift.elapsedTime or 0)
    table.insert(shift.logs, {
        id = shift.id .. "-log-" .. tostring(shift.logSequence),
        time = string.format("10:%02d", 10 + elapsed), text = text, kind = kind or "work",
    })
    while #shift.logs > GymPartTimeData.MaxVisibleLogs do table.remove(shift.logs, 1) end
end

local function RewardProgress(partTime, pendingIds, reward)
    local unlocked = {}
    for id in pairs(partTime.journalUnlocked or {}) do unlocked[id] = true end
    for _, id in ipairs(pendingIds or {}) do unlocked[id] = true end
    local total, category = 0, 0
    for id in pairs(unlocked) do
        total = total + 1
        local entry = EntryById(id)
        if entry and entry.category == reward.category then category = category + 1 end
    end
    return reward.totalThreshold and total >= reward.totalThreshold
        or reward.category and category >= (reward.threshold or 999)
end

local function PreviewRewards(partTime, shift)
    shift.unlockedRewards = shift.unlockedRewards or {}
    local pendingIds = {}
    for _, item in ipairs(shift.discoveries or {}) do
        if item.isNew then table.insert(pendingIds, item.id) end
    end
    for _, reward in ipairs(GymPartTimeData.JournalRewards or {}) do
        local reached = RewardProgress(partTime, pendingIds, reward)
        if reached and not HasReward(partTime, reward.id) then
            table.insert(shift.unlockedRewards, Copy(reward))
        end
    end
end

local function PrepareDiscoveries(state, partTime, shift)
    if shift.discoveriesPrepared then return end
    shift.discoveriesPrepared = true
    shift.discoveries = {}
    local chosen = {}
    for journalId in pairs(shift.eventJournalIds or {}) do
        if #shift.discoveries >= 2 then break end
        local entry = EntryById(journalId)
        local eligible = entry and (not entry.npcId
            or EligibleNpc(state, entry.npcId, entry.minTrust))
        if eligible then
            local isNew = not partTime.journalUnlocked[entry.id]
            local duplicateTip = isNew and 0 or (GymPartTimeData.DuplicateTip
                + RewardValue(partTime, "duplicateTipBonus"))
            table.insert(shift.discoveries, { id=entry.id, title=entry.title,
                category=entry.category, icon=entry.icon, isNew=isNew, duplicateTip=duplicateTip })
            chosen[entry.id] = true
            if not isNew then shift.duplicateTip = (shift.duplicateTip or 0) + duplicateTip end
        end
    end
    local categories = { "operations", "equipment" }
    if math.random(1, 100) <= 42 + RewardValue(partTime, "npcJournalBonus") then
        table.insert(categories, "regulars")
    end
    if math.random(1, 100) <= 18 then table.insert(categories, "special") end
    if #categories < 2 and math.random(1, 100) <= 55 then table.insert(categories, "operations") end
    local desired = math.min(2, math.max(#shift.discoveries, math.random(1, 2)))
    for _, category in ipairs(categories) do
        if #shift.discoveries >= desired then break end
        local candidates = {}
        for _, entry in ipairs(EligibleEntries(state, category)) do
            if not chosen[entry.id] then table.insert(candidates, entry) end
        end
        local entry = WeightedPick(candidates, partTime)
        if entry then
            chosen[entry.id] = true
            local isNew = not partTime.journalUnlocked[entry.id]
            local duplicateTip = isNew and 0 or (GymPartTimeData.DuplicateTip
                + RewardValue(partTime, "duplicateTipBonus"))
            table.insert(shift.discoveries, {
                id = entry.id, title = entry.title, category = entry.category,
                icon = entry.icon, isNew = isNew, duplicateTip = duplicateTip,
            })
            if not isNew then
                shift.duplicateTip = (shift.duplicateTip or 0) + duplicateTip
            end
        end
    end
    local anyNew = false
    for _, item in ipairs(shift.discoveries) do if item.isNew then anyNew = true; break end end
    shift.hasNewDiscovery = anyNew
    PreviewRewards(partTime, shift)
end

local function FinishShift(state, partTime, shift)
    if shift.completed then return false end
    shift.remainingTime = 0
    shift.elapsedTime = shift.duration
    shift.completed = true
    shift.shiftDescription = shift.npcStickerShown and "熟人不少"
        or #shift.logs >= 5 and "有点忙" or "平静的一班"
    shift.bonusReward = math.random(0,
        GymPartTimeData.MaxPerformanceBonus + RewardValue(partTime, "maxRewardBonus"))
        + RewardValue(partTime, "shiftRewardBonus")
    PrepareDiscoveries(state, partTime, shift)
    shift.pendingReward = (shift.baseReward or 0) + (shift.bonusReward or 0)
        + (shift.duplicateTip or 0)
    shift.currentIncome = shift.pendingReward
    print(string.format("[GymPartTime] auto shift finished id=%s logs=%d discoveries=%d reward=%d",
        shift.id, #shift.logs, #shift.discoveries, shift.pendingReward))
    return true
end

function GymPartTimeService.Ensure(state)
    state.gymPartTimeState = state.gymPartTimeState or {}
    local partTime = state.gymPartTimeState
    local monthKey = CurrentMonthKey(state)
    if partTime.monthKey ~= monthKey then
        partTime.monthKey = monthKey
        partTime.usedThisMonth = 0
        partTime.currentShift = nil
    end
    partTime.usedThisMonth = math.max(0, math.min(GymPartTimeData.MaxPerMonth,
        partTime.usedThisMonth or 0))
    partTime.shiftSequence = math.max(0, partTime.shiftSequence or 0)
    partTime.history = partTime.history or {}
    partTime.journalUnlocked = partTime.journalUnlocked or {}
    partTime.journalRewards = partTime.journalRewards or {}
    partTime.journalNewCategories = partTime.journalNewCategories or {}
    partTime.shiftsWithoutNew = math.max(0, partTime.shiftsWithoutNew or 0)
    partTime.shiftsWithoutNpc = math.max(0, partTime.shiftsWithoutNpc or 0)
    partTime.itemFamiliarity = partTime.itemFamiliarity or {}
    partTime.unlocked = partTime.unlocked ~= false
    if partTime.currentShift and (partTime.currentShift.version or 1) < GymPartTimeData.Version then
        partTime.currentShift = nil
        partTime.legacyShiftMigrated = true
    end
    return partTime
end

function GymPartTimeService.Status(state)
    local partTime = GymPartTimeService.Ensure(state)
    local categoryProgress = {}
    for _, category in ipairs(GymPartTimeData.JournalCategories or {}) do
        categoryProgress[category.id] = CategoryCount(partTime, category.id)
    end
    return {
        used = partTime.usedThisMonth,
        remaining = math.max(0, GymPartTimeData.MaxPerMonth - partTime.usedThisMonth),
        maximum = GymPartTimeData.MaxPerMonth,
        energyCost = 0,
        approximateSeconds = GymPartTimeData.RewardAdApproxSeconds,
        currentShift = partTime.currentShift,
        canStart = partTime.usedThisMonth < GymPartTimeData.MaxPerMonth,
        journalUnlocked = partTime.journalUnlocked,
        journalRewards = partTime.journalRewards,
        journalNewCategories = partTime.journalNewCategories,
        journalCount = TotalJournalCount(partTime),
        journalTotal = #(GymPartTimeData.JournalEntries or {}),
        categoryProgress = categoryProgress,
    }
end

function GymPartTimeService.StartShift(state)
    local partTime = GymPartTimeService.Ensure(state)
    if partTime.currentShift then return partTime.currentShift, nil end
    if partTime.usedThisMonth >= GymPartTimeData.MaxPerMonth then
        return nil, "本月已经没有可接的临时班了。"
    end
    partTime.shiftSequence = partTime.shiftSequence + 1
    local baseBonus = RewardValue(partTime, "baseRewardBonus")
    local shift = {
        version = GymPartTimeData.Version,
        id = string.format("%s-%03d", partTime.monthKey, partTime.shiftSequence),
        monthKey = partTime.monthKey, duration = GymPartTimeData.ShiftDurationSeconds,
        remainingTime = GymPartTimeData.ShiftDurationSeconds, elapsedTime = 0,
        baseReward = math.random(GymPartTimeData.BaseReward[1], GymPartTimeData.BaseReward[2]) + baseBonus,
        currentIncome = 0, logs = {}, logSequence = 0,
        nextLogIn = math.random(GymPartTimeData.AutoLogInterval[1], GymPartTimeData.AutoLogInterval[2]),
        logPool = Copy(GymPartTimeData.AutoLogs), logCursor = 1,
        npcSticker = SelectNpcSticker(state, partTime), npcStickerShown = false,
        activeSticker = nil, completed = false, settled = false,
    }
    for index = #shift.logPool, 2, -1 do
        local other = math.random(1, index)
        shift.logPool[index], shift.logPool[other] = shift.logPool[other], shift.logPool[index]
    end
    shift.currentIncome = shift.baseReward
    AddLog(shift, "开始值班了", "start")
    ActivateChains(state, partTime, shift)
    partTime.currentShift = shift
    print(string.format("[GymPartTime] auto shift started id=%s duration=%ds", shift.id, shift.duration))
    return shift, nil
end

-- Rewarded-video completion skips the old real-time floor playback while
-- preserving its settlement transaction.  Nothing is charged or unlocked
-- until SettleShift is called from the existing result page.
function GymPartTimeService.CompleteShiftFromRewardAd(state)
    local shift, failure = GymPartTimeService.StartShift(state)
    if not shift then return nil, failure end
    if shift.completed then return shift, nil end

    shift.elapsedTime = shift.duration
    shift.logs = {}
    shift.logSequence = 0
    shift.normalLogCount = 0
    local summaryTarget = math.random(4, 5)
    local npcEvent = nil
    for _, chain in ipairs(shift.activeChains or {}) do
        if chain.kind == "npc" then npcEvent = chain; break end
    end
    if not npcEvent then
        npcEvent = PickGuaranteedNpcStoryEvent(state, GymPartTimeService.Ensure(state))
        if npcEvent then
            npcEvent.kind = "npc"
            shift.activeChains = shift.activeChains or {}
            table.insert(shift.activeChains, npcEvent)
            shift.npcMainEventId = npcEvent.id
            shift.npcMainEventTriggered = true
            shift.eventJournalIds = shift.eventJournalIds or {}
            if npcEvent.journalId then shift.eventJournalIds[npcEvent.journalId] = true end
        end
    end
    if npcEvent then
        shift.npcEncounter = {
            npcId = npcEvent.npcId,
            eventId = npcEvent.id,
            text = NpcChainSummary(npcEvent),
        }
        shift.npcSticker = StickerForNpc(npcEvent.npcId)
        shift.npcStickerShown = true
    end

    local optionalSummary, optionalKind = nil, nil
    for _, chain in ipairs(shift.activeChains or {}) do
        if chain ~= npcEvent then
            optionalSummary = ChainSummary(chain)
            optionalKind = chain.kind or "incident"
            break
        end
    end
    if optionalSummary then
        AddLog(shift, optionalSummary, optionalKind)
    end
    while shift.logCursor <= #shift.logPool
        and #shift.logs < summaryTarget - 1 do
        AddLog(shift, shift.logPool[shift.logCursor])
        shift.logCursor = shift.logCursor + 1
        shift.normalLogCount = (shift.normalLogCount or 0) + 1
    end
    if shift.npcEncounter then
        AddLog(shift, shift.npcEncounter.text, "npc")
    end
    FinishShift(state, GymPartTimeService.Ensure(state), shift)
    print(string.format("[GymPartTime] rewarded video completed shift id=%s", shift.id))
    return shift, nil
end

function GymPartTimeService.Tick(state, nowMs)
    local partTime = GymPartTimeService.Ensure(state)
    local shift = partTime.currentShift
    if not shift or shift.completed or shift.settled then return false, false, false end
    nowMs = tonumber(nowMs) or 0
    if not shift.lastTickMs or nowMs < shift.lastTickMs then
        shift.lastTickMs = nowMs
        return true, false, false
    end
    local delta = math.min(1, math.max(0, (nowMs - shift.lastTickMs) / 1000))
    shift.lastTickMs = nowMs
    if delta <= 0 then return false, false, false end
    local previousSecond = math.ceil(shift.remainingTime or 0)
    shift.remainingTime = math.max(0, shift.remainingTime - delta)
    shift.elapsedTime = shift.elapsedTime + delta
    shift.currentIncome = math.min(shift.baseReward + GymPartTimeData.MaxPerformanceBonus,
        shift.baseReward + math.floor(shift.elapsedTime / 7))
    shift.nextLogIn = shift.nextLogIn - delta
    local structureChanged, needsSave = false, false
    if TickChains(shift) then structureChanged, needsSave = true, true end
    if shift.activeSticker then
        shift.activeSticker.remaining = math.max(0, shift.activeSticker.remaining - delta)
        if shift.activeSticker.remaining <= 0 then
            shift.activeSticker = nil; structureChanged = true
        end
    elseif shift.npcSticker and not shift.npcStickerShown
        and shift.elapsedTime >= shift.duration * 0.55 then
        shift.npcStickerShown = true
        shift.activeSticker = Copy(shift.npcSticker)
        shift.activeSticker.remaining = 2.7
        AddLog(shift, "熟人从前台经过。", "npc")
        structureChanged, needsSave = true, true
    end
    local normalLimit = shift.normalLogTarget or math.random(
        GymPartTimeData.NormalLogCount[1], GymPartTimeData.NormalLogCount[2])
    shift.normalLogTarget = normalLimit
    shift.normalLogCount = shift.normalLogCount or 0
    if shift.nextLogIn <= 0 and shift.logCursor <= #shift.logPool
        and shift.normalLogCount < normalLimit then
        AddLog(shift, shift.logPool[shift.logCursor])
        shift.logCursor = shift.logCursor + 1
        shift.normalLogCount = shift.normalLogCount + 1
        shift.nextLogIn = math.random(GymPartTimeData.AutoLogInterval[1], GymPartTimeData.AutoLogInterval[2])
        structureChanged, needsSave = true, true
    end
    if shift.remainingTime <= 0 then
        structureChanged = FinishShift(state, partTime, shift) or structureChanged
        needsSave = true
    end
    return previousSecond ~= math.ceil(shift.remainingTime) or structureChanged,
        needsSave, structureChanged
end

-- Compatibility: version 4 no longer exposes manually operated work orders.
function GymPartTimeService.ActivateEvent() return nil, "本班正在自动值班，无需手动处理。" end
function GymPartTimeService.ReturnToFloor(state) return GymPartTimeService.Ensure(state).currentShift end
function GymPartTimeService.SubmitInteraction() return nil, "本班正在自动值班，无需手动处理。" end
function GymPartTimeService.SubmitTask() return nil, "本班正在自动值班，无需手动处理。" end

function GymPartTimeService.CancelShift(state)
    local partTime = GymPartTimeService.Ensure(state)
    if not partTime.currentShift then return true end
    if partTime.currentShift.settled then partTime.currentShift = nil; return true end
    partTime.currentShift = nil
    return true
end

function GymPartTimeService.SettleShift(state, ledger)
    local partTime = GymPartTimeService.Ensure(state)
    local shift = partTime.currentShift
    if not shift then return nil, "当前没有可以结算的兼职。" end
    if shift.settled then return shift, nil end
    if not shift.completed then return nil, "本班还没有结束。" end
    if partTime.usedThisMonth >= GymPartTimeData.MaxPerMonth then
        return nil, "本月兼职次数已经用完。"
    end
    -- 收藏、里程碑和经济收益组成同一笔事务；完成后退出不会白拿图鉴。
    for _, item in ipairs(shift.discoveries or {}) do
        if item.isNew and not partTime.journalUnlocked[item.id] then
            partTime.journalUnlocked[item.id] = {
                monthKey = partTime.monthKey, shiftId = shift.id,
                firstYear = state.time and state.time.year or 1,
                firstMonth = state.time and state.time.month or 1,
                encounterCount = 1,
            }
            partTime.journalNewCategories[item.category] = true
        elseif not item.isNew and partTime.journalUnlocked[item.id] then
            local record = partTime.journalUnlocked[item.id]
            if type(record) ~= "table" then record = {}; partTime.journalUnlocked[item.id] = record end
            record.encounterCount = (record.encounterCount or 1) + 1
        end
    end
    for _, reward in ipairs(shift.unlockedRewards or {}) do
        partTime.journalRewards[reward.id] = true
    end
    partTime.shiftsWithoutNew = shift.hasNewDiscovery and 0
        or (partTime.shiftsWithoutNew or 0) + 1
    partTime.shiftsWithoutNpc = shift.npcMainEventTriggered and 0
        or (partTime.shiftsWithoutNpc or 0) + 1
    shift.totalReward = math.max(0, shift.pendingReward or shift.baseReward or 0)
    EconomySystem.Earn(state, ledger, shift.totalReward, "gym_part_time:" .. shift.id)
    shift.energyCost = 0
    shift.settled = true
    shift.settledMonthKey = partTime.monthKey
    partTime.usedThisMonth = partTime.usedThisMonth + 1
    table.insert(partTime.history, Copy({
        id = shift.id, monthKey = shift.monthKey, totalReward = shift.totalReward,
        energyCost = shift.energyCost, shiftDescription = shift.shiftDescription,
        discoveries = shift.discoveries, settled = true,
    }))
    print(string.format("[GymPartTime] auto shift settled id=%s reward=%d used=%d",
        shift.id, shift.totalReward, partTime.usedThisMonth))
    return shift, nil
end

function GymPartTimeService.MarkJournalCategorySeen(state, categoryId)
    local partTime = GymPartTimeService.Ensure(state)
    partTime.journalNewCategories[categoryId] = nil
    return true
end

function GymPartTimeService.LeaveSettlement(state)
    local partTime = GymPartTimeService.Ensure(state)
    if partTime.currentShift and partTime.currentShift.settled then
        partTime.currentShift = nil
        return true
    end
    return false
end

return GymPartTimeService
