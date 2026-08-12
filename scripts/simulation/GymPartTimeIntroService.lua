local GymPartTimeIntroService = {}

local EVENT_ID = "gym_part_time_intro_reminder"
local EARLIEST_MONTH = 4

local function HasPartTimeHistory(partTime)
    if type(partTime) ~= "table" then return false end
    if (partTime.shiftSequence or 0) > 0 then return true end
    if partTime.currentShift then return true end
    if #(partTime.history or {}) > 0 then return true end
    if next(partTime.journalUnlocked or {}) then return true end
    if next(partTime.journalRewards or {}) then return true end
    return false
end

function GymPartTimeIntroService.SelectCandidate(state)
    state.gymPartTimeIntro = state.gymPartTimeIntro or {}
    local intro = state.gymPartTimeIntro
    if intro.reminded == true then return nil end
    if HasPartTimeHistory(state.gymPartTimeState) then
        intro.reminded = true
        intro.migratedFromExistingHistory = true
        return nil
    end
    local month = state.time and (state.time.absoluteMonth or state.time.month) or 1
    if month < EARLIEST_MONTH then return nil end
    return {
        id = EVENT_ID,
        kind = "SYSTEM_REMINDER",
        category = "life",
        source = "life",
        eventCategory = "LIFE_EVENT",
        eventBadge = "◇ 场馆消息",
        title = "《你看起来很像这里的员工》",
        body = "训练结束，你走到前台，准备拿回自己的水杯。\n\n前台的人把一摞毛巾塞进你怀里。\n\n你低头看了看毛巾。又抬头看了看他。\n\n“抱歉，认错了。”\n\n他停了一下。\n\n“不过你拿得挺稳。”\n\n旁边，一名会员正在询问为什么储物柜打不开。另一名会员坚持二十公斤哑铃应该放在五公斤的位置，因为这样更有挑战性。\n\n失物招领处的摇摇杯正在独自发酵。\n\n前台重新看向你。\n\n“我们偶尔缺人。工作不难，主要是把东西放回它们理论上应该存在的位置，并阻止会员发明新的物理规则。”\n\n“按班结钱。出了无法解释的事，就写进日志。不要试图理解。”",
        priority = 10000,
        schedulerPriorityAdjustment = 10000,
        canDefer = true,
        choices = {
            {
                id = "gym_part_time_intro_noted",
                text = "我拿都拿了",
                effects = {},
                resultText = {
                    "前台把你的备注写成：经常出现，能拿毛巾。",
                    "健身房兼职可从【地点】页的兼职卡，或健身房场景右下角进入。",
                },
            },
            {
                id = "gym_part_time_intro_training_only",
                text = "我真的只是来训练的",
                effects = {},
                resultText = {
                    "你把毛巾放回桌上。",
                    "前台点点头：“这里很多员工一开始也这么说。”",
                    "健身房兼职入口会继续保留在【地点】页和健身房场景右下角。",
                },
            },
        },
    }
end

function GymPartTimeIntroService.ResolveEvent(state, event)
    if not event or event.id ~= EVENT_ID then return end
    state.gymPartTimeIntro = state.gymPartTimeIntro or {}
    state.gymPartTimeIntro.reminded = true
    state.gymPartTimeIntro.remindedMonth = state.time
        and (state.time.absoluteMonth or state.time.month) or 1
    state.uiState = state.uiState or {}
    local uiState = state.uiState
    local guide = {
        kind = "GYM_PART_TIME",
        status = "active",
        step = 1,
    }
    if uiState.resultCoachGuide and uiState.resultCoachGuide.status == "active" then
        guide.status = "queued"
        uiState.resultCoachQueue = uiState.resultCoachQueue or {}
        table.insert(uiState.resultCoachQueue, guide)
    else
        uiState.resultCoachGuide = guide
    end
end

GymPartTimeIntroService.EventId = EVENT_ID
GymPartTimeIntroService.EarliestMonth = EARLIEST_MONTH

return GymPartTimeIntroService
