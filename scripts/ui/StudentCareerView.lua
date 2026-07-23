local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local StudentCareerData = require("data.StudentCareerData")
local StudentCareerSystem = require("simulation.StudentCareerSystem")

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
    local lineCount = EstimatedLines(text, 24)
    return Label(tostring(text or ""), {
        width = "100%",
        height = "auto",
        minHeight = lineCount * 20,
        flexShrink = 0,
        fontSize = 12,
        fontColor = Theme.text,
        whiteSpace = "normal",
        wordBreak = "break-word",
        lineHeight = 1.55,
        maxLines = lineCount + 2,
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
            minHeight = titleLines * 27,
            maxLines = titleLines + 1,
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
    local actions = {}
    if event.continueStage then
        table.insert(actions, ActionButton(
            event.continueText,
            event.continueDescription .. "\n" .. event.risk .. " 学生月收入仍为 20。",
            function() callbacks.onContinueStudentStage() end,
            true
        ))
    end
    local workTitle = event.continueStage and "开始工作" or "进入下一种生活"
    table.insert(actions, ActionButton(
        workTitle,
        "结束学生身份，选择一种非学生职业。从下一个完整月份开始，每月活钱将在 50～150 之间重新随机。",
        function() callbacks.onBeginStudentWorkforce() end,
        not event.continueStage
    ))
    return EventCard(event.id, event.title, event.body, actions)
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
        return selectedOccupation
            and (#(selectedOccupation.specializations or {}) == 0 or selectedSpecialization)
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
            Label("确认职业时不会立刻发钱。下一完整月份才开始随机结算 50～150 活钱。", {
                width = "100%", fontSize = 9, fontColor = Theme.muted,
                whiteSpace = "normal", wordBreak = "break-word",
            }),
            confirmButton,
        })
end

local function BuildDiseaseEvent(state, callbacks)
    local reason = StudentCareerData.AcquireReasons[state.occupation]
        or "工作完成了三年，身体决定留下签收记录。"
    return EventCard(
        StudentCareerData.OccupationalDiseaseEvent.id,
        StudentCareerData.OccupationalDiseaseEvent.title,
        StudentCareerData.OccupationalDiseaseEvent.body .. "\n\n" .. reason,
        {
            ActionButton("查看身体留下了什么", "确认后写入当前职业对应的职业基础病。旧病不会搬走。",
                function() callbacks.onResolvePostStudentDisease() end, true),
        }
    )
end

local function BuildResult(state, callbacks)
    local result = state.studentCareerResult or {}
    local lines = result.text or { "状态已经更新。" }
    local children = {}
    for _, line in ipairs(lines) do
        table.insert(children, Label(line, {
            width = "100%",
            fontSize = 11,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            wordBreak = "break-word",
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
    if state.phase == "STUDENT_CAREER_RESULT" then return BuildResult(state, callbacks) end
    return nil
end

return StudentCareerView
