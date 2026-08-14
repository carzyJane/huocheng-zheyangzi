local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local StudentCareerData = require("data.StudentCareerData")
local StudentCareerSystem = require("simulation.StudentCareerSystem")
local ForcedDecisionPage = require("ui.ForcedDecisionPage")
local PixelIcon = require("ui.PixelIcon")

local StudentCareerView = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function TextLength(text)
    text = tostring(text or "")
    return utf8.len(text) or #text
end

local function EstimatedLines(text, charactersPerLine)
    text = tostring(text or "")
    local lines = 0
    for paragraph in (text .. "\n"):gmatch("(.-)\n") do
        lines = lines + math.max(1, math.ceil(TextLength(paragraph) / charactersPerLine))
    end
    return math.max(1, lines)
end

local function ActionButton(title, subtitle, onClick, emphasized)
    local cleanSubtitle = (subtitle or ""):gsub("\n+", " ")
    local titleLines = EstimatedLines(title .. "  →", 18)
    local subtitleLines = EstimatedLines(cleanSubtitle, 27)
    local contentHeight = titleLines * 22 + subtitleLines * 17 + 24
    return UI.Panel {
        width = "100%",
        height = "auto",
        minHeight = math.max(74, contentHeight),
        flexShrink = 0,
        paddingHorizontal = 12,
        paddingVertical = 10,
        gap = 4,
        alignItems = "stretch",
        borderWidth = 1,
        borderColor = emphasized and Theme.accentDark or Theme.lineStrong,
        borderRadius = 0,
        backgroundColor = emphasized and Theme.surfaceRaised or Theme.surface,
        hoverBackgroundColor = Theme.surfaceMuted,
        pressedBackgroundColor = Theme.backgroundSecondary,
        onClick = onClick,
        children = {
            Label(title .. "  →", {
                width = "100%",
                flexShrink = 0,
                fontSize = 13,
                fontWeight = "bold",
                fontColor = emphasized and Theme.accentDark or Theme.text,
                whiteSpace = "normal",
                wordBreak = "break-word",
                minHeight = titleLines * 22,
                maxLines = titleLines + 1,
                lineHeight = 1.35,
            }),
            Label(cleanSubtitle, {
                width = "100%",
                height = "auto",
                minHeight = subtitleLines * 17,
                flexShrink = 0,
                fontSize = 10,
                fontColor = Theme.info,
                whiteSpace = "normal",
                wordBreak = "break-word",
                lineHeight = 1.5,
                maxLines = subtitleLines + 2,
            }),
        },
    }
end

local function Paragraphs(text)
    local lineCount = EstimatedLines(text, 18)
    return Label(tostring(text or ""), {
        width = "100%",
        height = "auto",
        minHeight = lineCount * 24 + 4,
        flexShrink = 0,
        fontSize = 12,
        fontColor = Theme.text,
        whiteSpace = "normal",
        wordBreak = "break-word",
        lineHeight = 1.7,
    })
end

local function EventCard(code, title, body, children)
    local titleLines = EstimatedLines(title, 17)
    local content = {
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            children = {
                Label(code, { flexGrow = 1, fontSize = 9, fontColor = Theme.info }),
                Label("强制处理", { fontSize = 9, fontColor = Theme.accentDark }),
            },
        },
        Label(title, {
            width = "100%",
            height = "auto",
            flexShrink = 0,
            fontSize = 18,
            fontWeight = "bold",
            whiteSpace = "normal",
            wordBreak = "break-word",
            lineHeight = 1.35,
            minHeight = titleLines * 32 + 2,
        }),
        Paragraphs(body),
        UI.Divider { thickness = 1, color = Theme.line, spacing = 4 },
    }
    for _, child in ipairs(children or {}) do table.insert(content, child) end
    return UI.Panel {
        width = "100%",
        height = "auto",
        minHeight = 0,
        flexShrink = 0,
        padding = 14,
        gap = 11,
        borderWidth = 1,
        borderLeftWidth = 4,
        borderColor = Theme.lineStrong,
        borderLeftColor = Theme.accentDark,
        borderRadius = 0,
        backgroundColor = Theme.surface,
        children = content,
    }
end

local function BuildTransition(state, callbacks)
    local event = StudentCareerSystem.TransitionEvent(state)
    if not event then return nil end
    local stage = state.studentCareer and state.studentCareer.stage or "high_school"
    local currentStageName = StudentCareerData.StageLabels[stage] or "学生"
    local descriptions = {
        high_school = "有人替你准备好了下一步去向。仿佛只要在纸上打一个勾，人生就会自动换轨。",
        undergraduate = "校园卡准备失效。招聘软件和招生简章同时认为，下一步应该由它们替你安排。",
        graduate = "论文终于同意你毕业。招聘软件说经验不足，博士招生简章说还能继续证明自己。",
        phd = "学生身份即将失效。这次没有更高一级的学生证，可以继续替你推迟社会。",
    }
    local options = {}
    if event.continueStage then
        local nextStageName = StudentCareerData.StageLabels[event.continueStage] or "下一阶段学生"
        table.insert(options, {
            id = "continue_education",
            title = event.continueText,
            description = event.continueDescription,
            resultSummary = string.format("身份变化：%s → %s", currentStageName, nextStageName),
            confirmHint = event.risk .. " 此选择将改变后续职业事件池。",
            confirmText = "确认" .. event.continueText,
            icon = PixelIcon.Paths.graduation,
            accent = "orange",
        })
    end
    local workTitle = event.continueStage and "开始工作" or "进入下一种生活"
    table.insert(options, {
        id = "start_working",
        title = workTitle,
        description = "提前进入社会，获得一份尚未证明可靠的收入。从下个月开始，每月活钱将在 50～150 之间确定。",
        resultSummary = string.format("身份变化：%s → 社会人", currentStageName),
        confirmHint = "学生身份将在确认后结束。职业和身体会继续各自留下记录。",
        confirmText = "确认" .. workTitle,
        icon = PixelIcon.Paths.hierarchy,
        accent = event.continueStage and "default" or "orange",
    })
    return ForcedDecisionPage.Build {
        event = {
            id = event.id,
            category = "FORCED_DECISION",
            title = event.title,
            description = descriptions[stage] or event.body,
            image = PixelIcon.Paths.warning,
            warningText = "此事项已进入人生流程，无法通过沉默自动结案。",
            options = options,
        },
        onConfirm = function(optionId)
            if optionId == "continue_education" then callbacks.onContinueStudentStage()
            elseif optionId == "start_working" then callbacks.onBeginStudentWorkforce() end
        end,
    }
end

local function FindOccupation(value)
    for _, occupation in ipairs(StudentCareerSystem.AvailableOccupations()) do
        if occupation.value == value then return occupation end
    end
    return nil
end

local function FindSpecialization(occupation, value)
    for _, specialization in ipairs(occupation and occupation.specializations or {}) do
        if specialization.value == value then return specialization end
    end
    return nil
end

local function BuildOccupationSelection(state, callbacks)
    local draft = state.studentOccupationSelectionDraft or {}
    local selectedOccupation = FindOccupation(draft.occupationId)
    local selectedSpecialization = FindSpecialization(selectedOccupation, draft.specializationId)
    local specializationPanel = nil
    local specializationDropdown = nil
    local confirmButton = nil

    local function IsComplete()
        if not selectedOccupation then return false end
        if #(selectedOccupation.specializations or {}) == 0 then return true end
        return selectedSpecialization ~= nil
    end

    local function RefreshValidation()
        local complete = IsComplete() == true
        confirmButton:SetDisabled(not complete)
        confirmButton:SetOpacity(complete and 1 or 0.5)
    end

    local occupationDropdown = UI.Dropdown {
        width = "100%",
        height = 36,
        options = StudentCareerSystem.AvailableOccupations(),
        value = draft.occupationId,
        placeholder = "请选择下一份职业",
        borderRadius = 0,
        triggerBgColor = Theme.surface,
        borderColor = Theme.lineStrong,
        onChange = function(_, value)
            selectedOccupation = FindOccupation(value)
            selectedSpecialization = nil
            specializationDropdown:SetOptions(selectedOccupation.specializations or {})
            specializationDropdown:SetValue(nil)
            specializationPanel:SetVisible(#(selectedOccupation.specializations or {}) > 0)
            callbacks.onUpdateStudentOccupationDraft(value, nil)
            RefreshValidation()
        end,
    }
    specializationDropdown = UI.Dropdown {
        width = "100%",
        height = 36,
        options = selectedOccupation and selectedOccupation.specializations or {},
        value = draft.specializationId,
        placeholder = "请选择职业细分",
        borderRadius = 0,
        triggerBgColor = Theme.surface,
        borderColor = Theme.lineStrong,
        onChange = function(_, value, option)
            selectedSpecialization = option
            callbacks.onUpdateStudentOccupationDraft(selectedOccupation.value, value)
            RefreshValidation()
        end,
    }
    specializationPanel = UI.Panel {
        width = "100%",
        gap = 5,
        visible = selectedOccupation and #(selectedOccupation.specializations or {}) > 0 or false,
        children = {
            Label("职业细分", { fontSize = 9, fontColor = Theme.info }),
            specializationDropdown,
        },
    }
    confirmButton = UI.Button {
        text = "确认进入社会  →",
        width = "100%",
        height = 40,
        fontSize = 11,
        borderRadius = 0,
        backgroundColor = Theme.header,
        hoverBackgroundColor = Theme.headerSecondary,
        pressedBackgroundColor = Theme.headerSecondary,
        borderColor = Theme.accentDark,
        textColor = Theme.textOnDark,
        onClick = function()
            if IsComplete() then
                callbacks.onSelectStudentOccupation(
                    selectedOccupation.value,
                    selectedSpecialization and selectedSpecialization.value or nil
                )
            end
        end,
    }
    RefreshValidation()

    return EventCard("STUDENT_OCCUPATION_SELECT", "《请选择一种能继续消耗身体的方式》",
        "学生证已经停止提供保护。现在请选择一种非学生职业。学历会进入历史，但不会替你把每个月的活钱谈高。",
        {
            UI.Panel { width = "100%", gap = 5, children = {
                Label("当前职业", { fontSize = 9, fontColor = Theme.info }),
                occupationDropdown,
            } },
            specializationPanel,
            Label("确认职业时不会立刻发钱。从下个月开始，每月随机获得 50～150 活钱。", {
                width = "100%", fontSize = 9, fontColor = Theme.muted,
                whiteSpace = "normal", wordBreak = "break-word",
            }),
            confirmButton,
        })
end

local function BuildDiseaseEvent(state, callbacks)
    local reason = StudentCareerData.AcquireReasons[state.occupation]
        or "工作完成了三年，身体决定留下签收记录。"
    return ForcedDecisionPage.Build {
        event = {
            id = StudentCareerData.OccupationalDiseaseEvent.id,
            category = "FORCED_DECISION",
            title = StudentCareerData.OccupationalDiseaseEvent.title,
            description = StudentCareerData.OccupationalDiseaseEvent.body .. "\n\n" .. reason,
            image = PixelIcon.Paths.health,
            warningText = "这项身体记录必须确认后才能继续。",
            options = {{
                id = "confirm_occupational_disease",
                title = "查看身体留下了什么",
                description = "确认后写入当前职业对应的职业基础病。",
                resultSummary = "旧病不会搬走，新的职业身体记录将长期保留。",
                confirmHint = "确认后继续本次人生流程。",
                confirmText = "确认身体记录",
                icon = PixelIcon.Paths.health,
                accent = "orange",
            }},
        },
        onConfirm = function() callbacks.onResolvePostStudentDisease() end,
    }
end

local function BuildJobLoss(state, callbacks)
    local occupation = state.occupation
    local reason = StudentCareerData.JobLossReasons[occupation]
        or "岗位仍在运行，只是不再需要本人参与。"
    return ForcedDecisionPage.Build {
        event = {
            id = StudentCareerData.JobLossEvent.id,
            category = "FORCED_DECISION",
            title = StudentCareerData.JobLossEvent.title,
            description = StudentCareerData.JobLossEvent.description .. "\n\n" .. reason,
            image = PixelIcon.Paths.brokenLink,
            warningText = "此事项已进入人生流程，无法通过沉默自动结案。",
            options = {{
                id = "accept_job_loss",
                title = "领取离职祝福",
                description = "当前工作结束。之后每月工资为 0。因为失业的原因你很闲，所以每月可以安排 3 次地点行动。",
                resultSummary = "就业状态：在职 → 失业中",
                confirmHint = "已有职业记录和身体问题会保留。",
                confirmText = "确认领取离职祝福",
                icon = PixelIcon.Paths.brokenLink,
                accent = "orange",
            }},
        },
        onConfirm = function() callbacks.onConfirmJobLoss() end,
    }
end

local function BuildFreelancerTransition(state, callbacks)
    local fromCaregiver = state.caregiverFreelanceState
        and state.caregiverFreelanceState.pending == true
    local description = fromCaregiver
        and "照护没有消失，只是关系状态变了。你在一个早已忘记为什么加入的群里接到了一些很难写进简历的零活。家庭仍会提供 60 活钱，而这份新工作愿意先从 20 活钱开始。"
        or StudentCareerData.FreelancerTransitionEvent.description
    return ForcedDecisionPage.Build {
        event = {
            id = StudentCareerData.FreelancerTransitionEvent.id,
            category = "FORCED_DECISION",
            title = StudentCareerData.FreelancerTransitionEvent.title,
            description = description,
            image = PixelIcon.Paths.liveStatus,
            warningText = fromCaregiver
                and "照护仍是生活的一部分，但谋生方式决定再长出一部分。"
                or "失业期已结算完毕，生活决定给这件事换一个比较体面的名称。",
            options = {
                {
                    id = "accept_freelance_work",
                    title = "先接下来再说",
                    description = fromCaregiver
                        and "成为全职照护者 · 自由职业者。保留 60 家用，自由职业起薪 20，并进入自由职业规划。"
                        or "转为自由职业者。从下个月起，每月固定获得 50 活钱。",
                    resultSummary = fromCaregiver
                        and "职业状态：全职照护者 → 全职照护者 · 自由职业者"
                        or "就业状态：失业中 → 自由职业者",
                    confirmHint = fromCaregiver
                        and "本月现场将改为自由职业者的临时工位。"
                        or "工作内容无法归类，收入至少开始重新出现。",
                    confirmText = "确认先活下来",
                    icon = PixelIcon.Paths.liveStatus,
                    accent = "orange",
                },
                {
                    id = "reject_freelance_work",
                    title = "让群消息继续沉底",
                    description = fromCaregiver
                        and "照护已经很像几份工作了。你决定不再给其中一份补上客户、截止日期和已读不回。"
                        or "你把群聊重新设为免打扰。银行卡没有提出反对，因为它暂时也没什么可说的。",
                    resultSummary = fromCaregiver
                        and "职业状态不变：全职照护者"
                        or "就业状态不变：继续失业",
                    confirmHint = "这份工作会在第 1、3、5 年最多出现三次；拒绝三次后永久消失。",
                    confirmText = "确认不接这份活",
                    icon = PixelIcon.Paths.brokenLink,
                },
            },
        },
        onConfirm = function(choiceId) callbacks.onConfirmFreelancerTransition(choiceId) end,
    }
end

local function BuildResult(state, callbacks)
    local result = state.studentCareerResult or {}
    local lines = result.text or { "状态已经更新。" }
    local children = {}
    for _, line in ipairs(lines) do
        local lineCount = EstimatedLines(line, 20)
        table.insert(children, Label(line, {
            width = "100%",
            height = "auto",
            minHeight = lineCount * 20 + 2,
            flexShrink = 0,
            fontSize = 11,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            wordBreak = "break-word",
            lineHeight = 1.55,
        }))
    end
    table.insert(children, ActionButton(
        state.currentYearReport and "登记下一年度安排" or "进入下一个月",
        "这一步已经写入存档，重复点击不会让学历、工资或职业病再长一遍。",
        function() callbacks.onFinishStudentCareerResult() end,
        true
    ))
    return EventCard("CAREER CHANGE SAVED", result.title or "《系统已经记住这件事》",
        result.body or "身份和身体各自完成了一次更新。", children)
end

function StudentCareerView.Build(state, callbacks)
    if state.phase == "STUDENT_TRANSITION" then return BuildTransition(state, callbacks) end
    if state.phase == "STUDENT_OCCUPATION_SELECT" then return BuildOccupationSelection(state, callbacks) end
    if state.phase == "OCCUPATIONAL_DISEASE_EVENT" then return BuildDiseaseEvent(state, callbacks) end
    if state.phase == "SOCIAL_JOB_LOSS_EVENT" then return BuildJobLoss(state, callbacks) end
    if state.phase == "UNEMPLOYMENT_TO_FREELANCER_EVENT" then
        return BuildFreelancerTransition(state, callbacks)
    end
    if state.phase == "STUDENT_CAREER_RESULT" then return BuildResult(state, callbacks) end
    return nil
end

return StudentCareerView
