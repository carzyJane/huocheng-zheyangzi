local UnifiedState = require("core.UnifiedState")
local CarAccidentService = require("simulation.CarAccidentService")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local NpcEncounterService = require("simulation.NpcEncounterService")

local Service = {}

Service.Projects = {
    { id = "pullup", title = "第一个标准引体", goal = "完成一个无辅助引体",
        practice = "安排辅助引体练习", attempts = { { id = "standard", title = "尝试标准引体" } } },
    { id = "run5k", title = "第一次连续跑完 5 公里", goal = "中途不步行，连续跑完全程",
        practice = "练习稳定配速", attempts = {
            { id = "steady", title = "按自己的节奏试跑" },
            { id = "fast", title = "提高配速，尝试刷新成绩" },
        } },
    { id = "circuit", title = "三段体能挑战", goal = "完成跑步、负重和最后一段跑步",
        practice = "练习跑步与负重切换", attempts = {
            { id = "reserve", title = "负重段留力，争取完赛" },
            { id = "push", title = "负重段提速，争取用时" },
        } },
}

local byId = {}
for _, project in ipairs(Service.Projects) do byId[project.id] = project end

local function Record(state, id)
    return state.trainingChallengeRecords and state.trainingChallengeRecords[id] or nil
end

local function PartBlocked(state, part)
    local anomaly = (state.activeAnomalies or {})[part]
    return anomaly and (anomaly.level or 1) >= 3
end

function Service.Restriction(state, id)
    local live = UnifiedState.Ensure(state)
    if live.health <= 0 or live.energy <= 0 then return "当前身体状态无法安排专项。" end
    if id == "pullup" and (PartBlocked(state, "shoulder") or PartBlocked(state, "wrist")) then
        return "肩或手腕目前无法安排引体。"
    end
    if id ~= "pullup" and (PartBlocked(state, "knee") or PartBlocked(state, "waist")
        or CarAccidentService.IsRunningLocked(state)
        or (id == "circuit" and CarAccidentService.IsHighIntensityLegTrainingLocked(state))) then
        return "当前伤情限制了这个项目。"
    end
end

function Service.Choose(state, id, action)
    local ledger = state.currentLedger
    local project = byId[id]
    local preview = ledger and ledger.trainingPreview
    if state.phase ~= "MONTH_ACTIVE" or not ledger or ledger.settlement or not project
        or ledger.trainingBlocked or not preview or (preview.maximum or 0) <= 0
        or Service.Restriction(state, id) then return false end
    if action ~= "practice" then
        local allowed = false
        for _, option in ipairs(project.attempts) do
            if option.id == action then allowed = true break end
        end
        if not allowed then return false end
    end
    ledger.trainingChallengeChoice = { id = id, action = action }
    return true
end

function Service.Status(state, id)
    local record = Record(state, id) or {}
    local lines = { string.format("专项经验 %d", record.practice or 0) }
    local stats = state.playerStats or {}
    if id == "pullup" then
        table.insert(lines, string.format("力量 %d / 14，动作经验 %d / 4", math.floor(stats.strength or 0), record.practice or 0))
    end
    if record.bestSeconds then
        table.insert(lines, string.format("个人最佳 %d:%02d", math.floor(record.bestSeconds / 60), record.bestSeconds % 60))
    end
    if record.lastResult then table.insert(lines, record.lastResult) end
    return table.concat(lines, " · ")
end

local function TryPullup(stats, record, energy)
    if (stats.strength or 0) < 14 then return "没拉过横杆。下一次可以先练相关力量。" end
    if record.practice < 4 then return "拉到一半失去控制。再安排辅助引体练习会更有把握。" end
    if energy < 25 then return "今天没余力完成最后一段。动作经验保留。" end
    return record.firstMonth and "再次完成了一个标准引体。" or "完成了第一个标准引体。", true
end

local function TryRun(stats, record, energy, action)
    local speedUp = action == "fast"
    local capacity = (stats.endurance or 0) + record.practice * 2 + (energy - 30) * 0.25
    local km = math.min(5, math.max(1, math.floor(capacity / (speedUp and 12 or 9))))
    if km < 5 then return string.format("连续跑了 %d 公里，之后转为步行。下次可以练配速或调整起跑节奏。", km) end
    local seconds = math.max(1200, math.floor(2400 - capacity * 6 - (speedUp and 120 or 0)))
    return "连续跑完了 5 公里。", true, seconds
end

local function TryCircuit(stats, record, energy, action)
    local push = action == "push"
    local running = (stats.endurance or 0) * 0.65
    local lifting = (stats.strength or 0) + record.practice
    if running + energy * 0.25 < 27 then return "第一段跑步后节奏散了。基础耐力仍是短板。" end
    if lifting < (push and 24 or 16) then return "卡在负重段。可以先练负重与跑步之间的切换。" end
    local remaining = energy + record.practice - (push and 42 or 27)
    if remaining + running < 34 then return "完成了负重，最后一段跑步没接上。下次可在负重段留力。" end
    return "三段全部完成。", true, math.max(300, math.floor(920 - running * 4 - lifting * 2 - (push and 75 or 0)))
end

local calculate = { pullup = TryPullup, run5k = TryRun, circuit = TryCircuit }

function Service.Settle(state, ledger)
    if ledger.trainingChallengeResult then return ledger.trainingChallengeResult end
    local choice = ledger.trainingChallengeChoice
    local project = choice and byId[choice.id]
    if not project then return nil end
    local sessions = ledger.training and ledger.training.effectiveSessions or 0
    local result = { id = project.id, title = project.title }
    if sessions <= 0 or ledger.training.blocked or state.phase == "GAME_OVER"
        or Service.Restriction(state, project.id) then
        result.text = "本月未能安排专项。此前的进展保留。"
    else
        state.trainingChallengeRecords = state.trainingChallengeRecords or {}
        local record = Record(state, project.id) or { practice = 0 }
        state.trainingChallengeRecords[project.id] = record
        if choice.action == "practice" then
            local gain = math.min(2, sessions, math.max(0, 12 - record.practice))
            record.practice = record.practice + gain
            result.text = gain > 0 and string.format("已用本月 %d 次有效训练练习专项。", gain)
                or "专项练习已熟悉，可以安排一次正式尝试。"
        else
            local text, completed, seconds = calculate[project.id](state.playerStats or {}, record,
                UnifiedState.Ensure(state).energy, choice.action)
            result.text, result.completed, result.seconds = text, completed, seconds
            if completed then
                result.first = record.firstMonth == nil
                record.firstMonth = record.firstMonth or state.time.absoluteMonth
                if result.first and project.id == "pullup"
                    and NpcRelationshipService.IsIntroduced(state, "lin_wen")
                    and NpcEncounterService.CanAppear(state, "lin_wen", "gym") then
                    NpcRelationshipService.AddSharedExperience(state, "lin_wen", {
                        id = "first_standard_pullup", type = "STORY",
                        text = "林稳在器械区看到你第一次完成标准引体。她把原本要说的动作提示收了回去。",
                    })
                    result.text = result.text .. "林稳在旁边看见了，对你点了点头。"
                end
                if seconds then
                    if not record.bestSeconds or seconds < record.bestSeconds then
                        record.bestSeconds = seconds
                        result.personalBest = true
                    end
                    result.text = result.text .. string.format(" 用时 %d:%02d%s。",
                        math.floor(seconds / 60), seconds % 60, result.personalBest and "，个人最佳" or "")
                end
            end
        end
        record.lastResult = result.text
    end
    ledger.trainingChallengeResult = result
    return result
end

return Service
