local UI = require("urhox-libs/UI")
local Definitions = require("data.Definitions")
local Theme = require("ui.Theme")
local MonthlyScene = require("ui.MonthlyScene")

local AppView = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 14
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local NPC_LINKS = {
    { id = "lin_lan", name = "林岚" },
}

local function DecorateNpcLinks(text)
    local content = text or ""
    for _, npc in ipairs(NPC_LINKS) do
        content = content:gsub(npc.name, '<link url="npc:' .. npc.id .. '">' .. npc.name .. '</link>')
    end
    return content
end

local function NpcLinkedText(text, props, callbacks)
    props = props or {}
    local content = DecorateNpcLinks(text)
    props.content = content
    props.fontColor = props.fontColor or Theme.text
    props.linkColor = Theme.accent
    props.fontSize = props.fontSize or 14
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    if props.width == nil and props.flexGrow == nil then props.width = "100%" end
    props.onLinkClick = function(url)
        local npcId = url and url:match("^npc:(.+)$")
        if npcId and callbacks and callbacks.onOpenNpc then callbacks.onOpenNpc(npcId) end
    end
    return UI.RichText(props)
end

local function Divider(color)
    return UI.Divider {
        thickness = 1,
        color = color or Theme.line,
        spacing = 0,
    }
end

local function ArchiveSection(code, title, rightText, children, props)
    props = props or {}
    local titleBar = props.titleBar == true
    local sectionChildren = {
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            paddingHorizontal = titleBar and 10 or 2,
            paddingVertical = titleBar and 8 or 0,
            paddingBottom = titleBar and 8 or 8,
            backgroundColor = titleBar and Theme.headerSecondary or props.backgroundColor or Theme.surface,
            children = {
                Label(title, {
                    flexGrow = 1,
                    fontSize = titleBar and 14 or 13,
                    fontColor = titleBar and Theme.textOnDark or Theme.text,
                }),
                Label(rightText or code, {
                    fontSize = 10,
                    fontColor = titleBar and Theme.textOnDark or Theme.info,
                    textAlign = "right",
                }),
            },
        },
        Divider(props.accentColor or Theme.lineStrong),
    }
    for _, child in ipairs(children or {}) do
        table.insert(sectionChildren, child)
    end

    return UI.Panel {
        width = "100%",
        paddingTop = props.paddingTop or 14,
        paddingBottom = props.paddingBottom or 14,
        paddingHorizontal = props.paddingHorizontal or 14,
        gap = props.gap or 10,
        backgroundColor = props.backgroundColor or Theme.surface,
        borderLeftWidth = props.borderLeftWidth or 1,
        borderLeftColor = props.borderLeftColor or Theme.line,
        borderRightWidth = props.borderRightWidth or 1,
        borderRightColor = props.borderRightColor or Theme.line,
        borderBottomWidth = props.borderBottomWidth or 1,
        borderBottomColor = props.borderBottomColor or Theme.line,
        backgroundImage = props.useFrame == false and nil or "image/ui/frame-panel-64.png",
        backgroundFit = props.useFrame == false and nil or "sliced",
        backgroundSlice = props.useFrame == false and nil or { 16, 16, 16, 16 },
        children = sectionChildren,
    }
end

local function FieldRow(label, value, valueColor)
    return UI.Panel {
        width = "100%",
        minHeight = 24,
        flexDirection = "row",
        alignItems = "flex-start",
        children = {
            Label(label, {
                width = "42%",
                fontSize = 10,
                fontColor = Theme.muted,
            }),
            Label(value, {
                width = "58%",
                fontSize = 12,
                fontColor = valueColor or Theme.text,
                textAlign = "right",
            }),
        },
    }
end

local function StatusText(value, mode)
    if mode == "HIGH_GOOD" then
        if value >= 70 then return "状态良好" end
        if value >= 45 then return "尚可使用" end
        return "未达建议"
    end
    if value >= 70 then return "偏高" end
    if value >= 45 then return "已成为背景" end
    return "基本平稳"
end

local function ContextText(value)
    if value >= 67 then return "较高" end
    if value >= 40 then return "中等" end
    return "较低"
end

local function PrimaryAction(text, onClick, disabled)
    return UI.Button {
        text = text,
        width = 190,
        height = 42,
        alignSelf = "center",
        disabled = disabled or false,
        backgroundColor = disabled and Theme.surfaceMuted or Theme.header,
        hoverBackgroundColor = disabled and Theme.surfaceMuted or Theme.headerSecondary,
        pressedBackgroundColor = disabled and Theme.surfaceMuted or Theme.lineStrong,
        textColor = disabled and Theme.muted or Theme.textOnDark,
        borderWidth = 1,
        borderColor = disabled and Theme.line or Theme.accent,
        borderRadius = 2,
        fontSize = 12,
        onClick = onClick,
    }
end

local function BuildArchiveHeader(state)
    return UI.Panel {
        width = "100%",
        height = 32,
        flexDirection = "row",
        alignItems = "center",
        paddingHorizontal = 11,
        backgroundColor = Theme.surface,
        borderWidth = 2,
        borderColor = Theme.lineStrong,
        borderRadius = 0,
        children = {
            Label("LIFE_SYSTEM", { flexGrow = 1, fontSize = 11, fontColor = Theme.text }),
            Label(string.format("%02d月", state.time.month), { fontSize = 11, fontColor = Theme.text }),
            Label("　设置", { fontSize = 10, fontColor = Theme.muted }),
        },
    }
end

local function BuildPixelScenePanel(state, callbacks)
    local scene = MonthlyScene.Resolve(state)
    local progress = state.sceneObservationProgress or {}
    local discovered = progress.discoveredHotspots or {}
    local monthlyViewed = (progress.monthlyViewedHotspots or {})[scene.monthKey] or {}
    local monthlyChanged = (progress.monthlyChangedHotspots or {})[scene.monthKey] or {}
    local tutorialCompleted = progress.tutorialCompleted == true
    local guideActive = progress.tutorialGuideCompleted ~= true and progress.tutorialSkipped ~= true
    local tutorialStepIndex = math.max(1, math.min(3, progress.tutorialStep or 1))
    local tutorialStep = MonthlyScene.TutorialSteps[tutorialStepIndex]
    local tutorialNarration = "场景中有可观察内容。<br>点击本人、器械或窗外查看。"
    local initialNarration = tutorialCompleted and scene.observations.defaultNarration or tutorialNarration
    local narration = NpcLinkedText(initialNarration, {
        width = "100%",
        height = 32,
        fontSize = 9,
        fontColor = Theme.textOnDark,
        lineHeight = 1.15,
    }, callbacks)

    local function ShowObservation(text)
        narration:SetContent(DecorateNpcLinks(text))
    end

    local function SceneLayer(path)
        return UI.Panel {
            position = "absolute",
            left = 0,
            right = 0,
            top = 0,
            bottom = 0,
            backgroundImage = path,
            backgroundFit = "fill",
        }
    end

    local markerRefs = {}
    local hotspotRefs = {}

    local function MarkerVisible(hotspot)
        if guideActive then return tutorialStep.hotspot == hotspot end
        if not tutorialCompleted then return discovered[hotspot] ~= true end
        return monthlyChanged[hotspot] == true and monthlyViewed[hotspot] ~= true
    end

    local function ObservationMarker(hotspot, left, top)
        local marker = UI.Panel {
            position = "absolute",
            left = left,
            top = top,
            width = 5,
            height = 5,
            visible = MarkerVisible(hotspot),
            backgroundColor = Theme.accentDark,
            pointerEvents = "none",
        }
        markerRefs[hotspot] = marker
        return marker
    end

    local function ActivateHotspot(hotspot)
        local observation = scene.observations[hotspot .. "Observation"]
        local completedNow = callbacks.onObserveScene(
            hotspot,
            scene.observationIds[hotspot],
            scene.monthKey
        )
        if markerRefs[hotspot] then markerRefs[hotspot]:SetVisible(false) end
        if completedNow then
            ShowObservation("观察功能已登记。<br>后续变化将以橙色标记。")
        else
            ShowObservation(observation)
        end

        local hotspotPanel = hotspotRefs[hotspot]
        if hotspotPanel then
            hotspotPanel:SetStyle({ borderWidth = 1, borderColor = Theme.accent, opacity = 1 })
            hotspotPanel:Animate({
                keyframes = {
                    [0] = { opacity = 1 },
                    [0.8] = { opacity = 1 },
                    [1] = { opacity = 0 },
                },
                duration = 0.16,
                fillMode = "forwards",
                onComplete = function()
                    hotspotPanel:SetStyle({ borderWidth = 0, opacity = 1 })
                end,
            })
        end
    end

    local function Hotspot(hotspot, label, left, top, width, height)
        local panel = UI.Panel {
            id = "sceneHotspot-" .. hotspot,
            position = "absolute",
            left = left,
            top = top,
            width = width,
            height = height,
            backgroundColor = { 0, 0, 0, 0 },
            borderWidth = 0,
            borderColor = Theme.accent,
            cursor = "pointer",
            ariaLabel = label,
            accessibilityLabel = label,
            onClick = function(self) ActivateHotspot(hotspot) end,
            onFocus = function(self)
                self:SetStyle({ borderWidth = 1, borderColor = Theme.accentDark })
            end,
            onBlur = function(self)
                self:SetStyle({ borderWidth = 0 })
            end,
        }
        panel.focusable = true
        function panel:OnKeyDown(key)
            if key == KEY_RETURN or key == KEY_SPACE then ActivateHotspot(hotspot) end
        end
        hotspotRefs[hotspot] = panel
        return panel
    end

    local windowLayer = SceneLayer(scene.assets.window)
    local baseLayer = SceneLayer(scene.assets.base)
    local equipmentLayer = SceneLayer(scene.assets.equipment)
    local characterLayer = SceneLayer(scene.assets.character)
    local layerRefs = {
        character = characterLayer,
        equipment = equipmentLayer,
        window = windowLayer,
    }

    local children = {
        windowLayer,
        baseLayer,
        equipmentLayer,
        characterLayer,
        Hotspot("window", "观察窗外", "31%", "8%", "57%", "58%"),
        Hotspot("equipment", "观察器械", "2%", "10%", "28%", "64%"),
        Hotspot("character", "观察本人", "43%", "38%", "15%", "43%"),
        ObservationMarker("equipment", "21%", "18%"),
        ObservationMarker("window", "84%", "21%"),
        ObservationMarker("character", "54%", "51%"),
    }

    if guideActive then
        table.insert(children, UI.Panel {
            position = "absolute",
            left = 8,
            right = 8,
            top = 6,
            minHeight = 44,
            paddingHorizontal = 8,
            paddingVertical = 5,
            gap = 2,
            backgroundColor = Theme.surface,
            borderWidth = 1,
            borderColor = Theme.accentDark,
            borderRadius = 0,
            children = {
                UI.Panel {
                    width = "100%",
                    flexDirection = "row",
                    children = {
                        Label(string.format("%02d / 03　%s", tutorialStepIndex, tutorialStep.title), {
                            flexGrow = 1,
                            fontSize = 9,
                            fontColor = Theme.text,
                        }),
                    },
                },
                Label(tutorialStep.body, { fontSize = 9, fontColor = Theme.muted }),
            },
        })
        table.insert(children, UI.Panel {
            position = "absolute",
            left = 8,
            right = 8,
            bottom = 6,
            height = 34,
            paddingHorizontal = 5,
            flexDirection = "row",
            alignItems = "center",
            justifyContent = "space-between",
            backgroundColor = Theme.surface,
            borderWidth = 1,
            borderColor = Theme.lineStrong,
            borderRadius = 0,
            children = {
                UI.Button {
                    text = "跳过教学",
                    width = 94,
                    height = 25,
                    fontSize = 9,
                    backgroundColor = Theme.surface,
                    hoverBackgroundColor = Theme.surfaceRaised,
                    pressedBackgroundColor = Theme.surfaceMuted,
                    textColor = Theme.muted,
                    borderWidth = 1,
                    borderColor = Theme.line,
                    borderRadius = 0,
                    onClick = function(self) callbacks.onSceneTutorialSkip() end,
                },
                UI.Button {
                    text = tutorialStepIndex == 3 and "完成教学" or "下一步",
                    width = 94,
                    height = 25,
                    fontSize = 9,
                    backgroundColor = Theme.header,
                    hoverBackgroundColor = Theme.headerSecondary,
                    pressedBackgroundColor = Theme.lineStrong,
                    textColor = Theme.textOnDark,
                    borderWidth = 1,
                    borderColor = Theme.accent,
                    borderRadius = 0,
                    onClick = function(self) callbacks.onSceneTutorialNext() end,
                },
            },
        })
    else
        table.insert(children, UI.Panel {
            position = "absolute",
            left = 0,
            right = 0,
            bottom = 0,
            minHeight = 42,
            justifyContent = "center",
            paddingHorizontal = 9,
            paddingVertical = 4,
            backgroundColor = Theme.header,
            children = { narration },
        })
    end

    local function FlashLayer(layer, remaining)
        if not layer or remaining <= 0 then return end
        layer:Animate({
            keyframes = {
                [0] = { opacity = 1 },
                [0.5] = { opacity = 0.55 },
                [1] = { opacity = 1 },
            },
            duration = 0.6,
            fillMode = "forwards",
            onComplete = function() FlashLayer(layer, remaining - 1) end,
        })
    end
    if guideActive then FlashLayer(layerRefs[tutorialStep.hotspot], 2) end

    return UI.Panel {
        width = "100%",
        aspectRatio = 780 / 300,
        minHeight = 118,
        backgroundColor = Theme.header,
        borderWidth = 2,
        borderColor = Theme.lineStrong,
        borderRadius = 2,
        overflow = "hidden",
        children = children,
    }
end

local function PixelMeter(label, value, stateText)
    local filled = math.max(0, math.min(5, math.floor(value / 20 + 0.5)))
    local blocks = {}
    for index = 1, 5 do
        table.insert(blocks, UI.Panel {
            width = 17,
            height = 11,
            backgroundColor = index <= filled and Theme.header or Theme.background,
            borderWidth = 1,
            borderColor = Theme.line,
        })
    end
    return UI.Panel {
        width = "100%",
        minHeight = 28,
        flexDirection = "row",
        alignItems = "center",
        children = {
            Label(label, { width = 76, fontSize = 11, fontColor = Theme.muted }),
            UI.Panel { flexDirection = "row", gap = 3, children = blocks },
            Label(stateText, { flexGrow = 1, fontSize = 12, textAlign = "right" }),
        },
    }
end

local function BuildSetup(callbacks)
    local selectedWish = nil
    local contentPanel = UI.Panel { width = "100%", gap = 10 }

    local function ShowSelectionPage(code, title, prompt, options, buttonText, onConfirm)
        contentPanel:ClearChildren()
        local selected = nil
        local selectedIndex = nil
        local refs = {}
        local statusLabel = Label("处理状态：尚未选择", { fontSize = 10, fontColor = Theme.muted })
        local submitButton = nil

        local function SelectOption(option, index)
            selected = option
            selectedIndex = index
            for rowIndex, ref in ipairs(refs) do
                local active = rowIndex == index
                ref.panel:SetStyle({
                    backgroundColor = active and Theme.headerSecondary or Theme.surface,
                    borderLeftWidth = active and 3 or 1,
                    borderLeftColor = active and Theme.accent or Theme.line,
                })
                ref.marker:SetText((active and "▣ " or "□ ") .. string.format("%02d", rowIndex))
                ref.marker:SetStyle({ fontColor = active and Theme.accent or Theme.info })
                ref.text:SetStyle({ fontColor = active and Theme.textOnDark or Theme.text })
            end
            statusLabel:SetText("处理状态：已选择 " .. string.format("%02d", selectedIndex))
            submitButton:SetDisabled(false)
            submitButton:SetStyle({ backgroundColor = Theme.header, borderColor = Theme.accent, textColor = Theme.textOnDark })
        end

        contentPanel:AddChild(Label(code, { fontSize = 10, fontColor = Theme.info }))
        contentPanel:AddChild(Label(title, { fontSize = 21 }))
        contentPanel:AddChild(Label("当前生活身份　研究生 / 博士生", { fontSize = 11, fontColor = Theme.muted }))
        contentPanel:AddChild(Divider(Theme.lineStrong))
        contentPanel:AddChild(Label(prompt, { fontSize = 15 }))
        for index, option in ipairs(options) do
            local marker = Label("□ " .. string.format("%02d", index), { width = 50, fontSize = 10, fontColor = Theme.info })
            local optionText = Label(option.label, { flexGrow = 1, fontSize = 14 })
            local row = UI.Panel {
                width = "100%", minHeight = 50, paddingHorizontal = 12, paddingVertical = 10,
                flexDirection = "row", alignItems = "center", backgroundColor = Theme.surface,
                borderWidth = 1, borderColor = Theme.line, borderRadius = 2,
                children = { marker, optionText },
                onClick = function(self) SelectOption(option, index) end,
            }
            table.insert(refs, { panel = row, marker = marker, text = optionText })
            contentPanel:AddChild(row)
        end
        submitButton = PrimaryAction(buttonText, function(self)
            if selected then onConfirm(selected) end
        end, true)
        contentPanel:AddChild(statusLabel)
        contentPanel:AddChild(submitButton)
    end

    local function ShowAnnualPlanPage()
        ShowSelectionPage(
            "ANNUAL PLAN / 01",
            "本年度安排",
            "今年，你准备把这件事放在生活的什么位置？",
            Definitions.AnnualCommitments,
            "登记本年度安排  →",
            function(commitment)
                callbacks.onCreateGame(selectedWish, commitment.id, commitment.hiddenWeeklyTargetRange)
            end
        )
    end

    ShowSelectionPage(
        "REGISTRATION / 01",
        "新建本人档案",
        "请登记最初愿望。该记录不会锁定后续路线。",
        Definitions.Wishes,
        "继续登记年度安排  →",
        function(wish)
            selectedWish = wish.id
            ShowAnnualPlanPage()
        end
    )

    return UI.Panel {
        width = "100%",
        height = "100%",
        backgroundColor = Theme.background,
        justifyContent = "center",
        alignItems = "center",
        padding = 16,
        children = {
            UI.Panel {
                width = "100%",
                maxWidth = 470,
                padding = 18,
                gap = 11,
                backgroundColor = Theme.surface,
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                borderRadius = 2,
                backgroundImage = "image/ui/frame-outer-96.png",
                backgroundFit = "sliced",
                backgroundSlice = { 18, 18, 18, 18 },
                children = { contentPanel },
            },
        },
    }
end

local function BuildMonthSummary(state, ledger)
    return ArchiveSection("MONTH STATUS", "本月系统状态", "AUTO", {
        PixelMeter("睡眠", ledger.context.sleepQuality, ContextText(ledger.context.sleepQuality)),
        PixelMeter("压力", state.visibleState.stress, StatusText(state.visibleState.stress, "PRESSURE")),
        PixelMeter("身体余量", state.visibleState.bodyReserve, StatusText(state.visibleState.bodyReserve, "HIGH_GOOD")),
        PixelMeter("训练惯性", math.max(0, math.min(100, 50 + state.tendencies.trainingStability * 4)), "维持"),
        Divider(Theme.line),
        FieldRow("健身房预计出现", string.format("%d ～ %d 次", ledger.trainingPreview.minimum, ledger.trainingPreview.maximum), Theme.info),
    }, { backgroundColor = Theme.surface, paddingTop = 10, paddingBottom = 12, titleBar = true })
end

local function BuildLogEntry(event, index, state, callbacks)
    local dateText = string.format("%02d.%02d", state.time.month, math.min(28, 3 + index * 4))
    return UI.Panel {
        width = "100%",
        paddingVertical = 9,
        flexDirection = "row",
        alignItems = "flex-start",
        gap = 10,
        children = {
            Label(dateText, {
                width = 46,
                fontSize = 9,
                fontColor = Theme.info,
            }),
            UI.Panel {
                flexGrow = 1,
                gap = 4,
                children = {
                    UI.Panel {
                        width = "100%",
                        flexDirection = "row",
                        alignItems = "flex-start",
                        gap = 8,
                        children = {
                            Label(event.title, { flexGrow = 1, fontSize = 13 }),
                        },
                    },
                    NpcLinkedText(event.body, { fontSize = 12, fontColor = Theme.muted }, callbacks),
                },
            },
        },
    }
end

local function BuildRecordedEvents(state, ledger, callbacks)
    local entries = {
        Label("以下事项已自动发生，无需本人处理。", {
            fontSize = 10,
            fontColor = Theme.muted,
            marginBottom = 2,
        }),
    }
    local firstIndex = math.max(1, #ledger.events - 1)
    for index = firstIndex, #ledger.events do
        local event = ledger.events[index]
        table.insert(entries, BuildLogEntry(event, index, state, callbacks))
        if index < #ledger.events then
            table.insert(entries, Divider(Theme.line))
        end
    end
    return ArchiveSection("REGISTERED", "今月已发生", string.format("%02d件", #ledger.events), entries, {
        backgroundColor = Theme.background,
        gap = 4,
    })
end

local function RelevantStatusValue(key, state, ledger)
    if key == "BODY_RESERVE" then
        return "身体余量", StatusText(state.visibleState.bodyReserve, "HIGH_GOOD")
    elseif key == "SLEEP" then
        return "睡眠", ContextText(ledger.context.sleepQuality)
    elseif key == "PRESSURE" then
        return "压力", StatusText(state.visibleState.stress, "PRESSURE")
    elseif key == "TRAINING_INERTIA" then
        local inertia = 50 + state.tendencies.trainingStability * 4
        return "训练惯性", inertia >= 65 and "较稳定" or (inertia >= 40 and "维持" or "容易中断")
    elseif key == "RELATION" then
        local relation = state.npcRelations.lin_lan
        return "当前关系", relation.stage == "ACQUAINTED" and "熟悉" or "眼熟"
    elseif key == "MONTH_TRAINING" then
        local training = ledger.training
        return "本月训练", training and (tostring(training.actualVisits) .. " 次") or "尚未结算"
    elseif key == "ANNUAL_COMMITMENT" then
        local commitment = ledger.annualPlan and ledger.annualPlan.commitment
        return "年度安排", Definitions.AnnualCommitmentLabels[commitment] or "尽量保持规律"
    elseif key == "MONTH_EXECUTION" then
        local planned = ledger.plannedSessions or 0
        local possible = ledger.trainingPreview and ledger.trainingPreview.maximum or 0
        if possible >= planned then return "本月执行", "接近原安排" end
        if possible >= planned * 0.5 then return "本月执行", "低于原安排" end
        return "本月执行", "明显受限"
    end
    return nil, nil
end

local function DecisionSignalValue(key, state, ledger, event)
    if key == "MONTH_EXECUTION" then
        local _, value = RelevantStatusValue(key, state, ledger)
        return "计划", value
    elseif key == "BODY_ADVICE" then
        return "身体", event.bodySummary or "身体仍在提供意见"
    elseif key == "RECOVERY_STATUS" then
        local sleep = ContextText(ledger.context.sleepQuality)
        local pressure = StatusText(state.visibleState.stress, "PRESSURE")
        return "状态", "睡眠" .. sleep .. "，压力" .. pressure
    end
    return RelevantStatusValue(key, state, ledger)
end

local function BuildResponseSection(state, ledger, event, callbacks)
    local selectedChoiceId = nil
    local submitting = false
    local statusLabel = Label("处理状态：尚未提交", { fontSize = 10, fontColor = Theme.muted })
    local submitButton = nil
    local rows = {}
    local rowRefs = {}
    local adviceExpanded = false
    local adviceViewed = ledger.bodyAdviceDecisionRecord
        and ledger.bodyAdviceDecisionRecord.viewedBodyAdviceBeforeDecision == true
    local advicePanel = UI.Panel { width = "100%", visible = false, paddingLeft = 62, gap = 5 }
    local bodySignalValueLabel = nil

    local function UpdateBodySignalLabel()
        if not bodySignalValueLabel then return end
        local prefix = event.bodySummary or "身体仍在提供意见"
        if adviceViewed then prefix = prefix .. "　已阅" end
        bodySignalValueLabel:SetText(prefix .. "　" .. (adviceExpanded and "<" or ">"))
    end

    local function ToggleBodyAdvice()
        adviceExpanded = not adviceExpanded
        advicePanel:SetVisible(adviceExpanded)
        if adviceExpanded and not adviceViewed then
            adviceViewed = true
            callbacks.onViewBodyAdvice()
        end
        UpdateBodySignalLabel()
    end

    local function SelectChoice(choice, index)
        selectedChoiceId = choice.id
        for rowIndex, ref in ipairs(rowRefs) do
            local selected = rowIndex == index
            ref.panel:SetStyle({
                backgroundColor = selected and Theme.headerSecondary or Theme.surface,
                borderColor = selected and Theme.lineStrong or Theme.line,
                borderLeftWidth = selected and 3 or 1,
                borderLeftColor = selected and Theme.accent or Theme.line,
            })
            ref.marker:SetText((selected and "▣ " or "□ ") .. string.format("%02d", rowIndex))
            ref.marker:SetStyle({ fontColor = selected and Theme.accent or Theme.info })
            ref.text:SetStyle({ fontColor = selected and Theme.textOnDark or Theme.text })
        end
        statusLabel:SetText("处理状态：已选择 " .. string.format("%02d", index))
        submitButton:SetDisabled(false)
        submitButton:SetText("提交处理意见")
        submitButton:SetStyle({
            backgroundColor = Theme.header,
            borderColor = Theme.accent,
            textColor = Theme.textOnDark,
        })
    end

    for index, choice in ipairs(event.choices or {}) do
        local marker = Label("□ " .. string.format("%02d", index), {
            width = 50,
            fontSize = 10,
            fontColor = Theme.info,
        })
        local row = UI.Panel {
            width = "100%",
            minHeight = 50,
            paddingHorizontal = 12,
            paddingVertical = 10,
            flexDirection = "row",
            alignItems = "center",
            backgroundColor = Theme.surface,
            borderWidth = 1,
            borderColor = Theme.line,
            borderRadius = 2,
            children = { marker },
            onClick = function(self)
                SelectChoice(choice, index)
            end,
        }
        local choiceText = Label(choice.text, { flexGrow = 1, fontSize = 14 })
        row:AddChild(choiceText)
        table.insert(rows, row)
        table.insert(rowRefs, { panel = row, marker = marker, text = choiceText })
    end

    submitButton = PrimaryAction("请选择一项", function(self)
        if selectedChoiceId and not submitting then
            submitting = true
            self:SetDisabled(true)
            self:SetText("正在归档...")
            callbacks.onResolveMonth(selectedChoiceId)
        end
    end, true)

    for _, advice in ipairs(event.bodyAdvice or {}) do
        advicePanel:AddChild(Label("· " .. advice, { fontSize = 11, fontColor = Theme.muted }))
    end

    local signalRows = {}
    for index, key in ipairs(event.decisionSignalKeys or {}) do
        if index > 2 then break end
        local signalLabel, signalValue = DecisionSignalValue(key, state, ledger, event)
        local valueLabel = Label(signalValue, { flexGrow = 1, fontSize = 11, fontColor = Theme.muted })
        local row = UI.Panel {
            width = "100%", minHeight = 28, flexDirection = "row", alignItems = "center",
            children = {
                Label(signalLabel, { width = 58, fontSize = 10, fontColor = Theme.info }),
                valueLabel,
            },
            onClick = key == "BODY_ADVICE" and function(self) ToggleBodyAdvice() end or nil,
        }
        if key == "BODY_ADVICE" then
            bodySignalValueLabel = valueLabel
        end
        table.insert(signalRows, row)
    end
    UpdateBodySignalLabel()

    local content = {
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            children = {
                UI.Panel {
                    flexGrow = 1,
                    gap = 8,
                    children = {
                        Label(event.title, { fontSize = 17 }),
                        NpcLinkedText(event.body, { fontSize = 14, fontColor = Theme.text }, callbacks),
                    },
                },
            },
        },
        UI.Panel {
            width = "100%",
            paddingVertical = 6,
            gap = 2,
            borderTopWidth = 1,
            borderTopColor = Theme.line,
            borderBottomWidth = 1,
            borderBottomColor = Theme.line,
            children = signalRows,
        },
        advicePanel,
    }
    for _, row in ipairs(rows) do
        table.insert(content, row)
    end
    table.insert(content, UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        flexWrap = "wrap",
        gap = 8,
        children = {
            UI.Panel { flexGrow = 1, children = { statusLabel } },
            submitButton,
        },
    })

    return ArchiveSection("RESPONSE", ">> 待本人处理 <<", "", content, {
        backgroundColor = Theme.surface,
        borderLeftColor = Theme.accent,
        borderLeftWidth = 2,
        accentColor = Theme.accent,
        titleBar = true,
    })
end

local function BuildResponseResultSection(state, ledger, callbacks)
    local result = ledger.directResult or { "处理意见已执行。", "月份继续运行。" }
    local archive = ledger.archiveSummary or { "月份已归档。", "系统没有追加说明。" }
    local nextLabel = state.time.month == 12 and "查看年度总结  →"
        or string.format("进入 %02d 月  →", state.time.month + 1)
    local advancing = false
    return ArchiveSection("RESPONSE", ">> 处理结果 <<", "", {
        NpcLinkedText(result[1], { fontSize = 18 }, callbacks),
        NpcLinkedText(result[2], { fontSize = 14, fontColor = Theme.muted }, callbacks),
        Divider(Theme.lineStrong),
        Label(string.format("%02d 月已归档", state.time.month), {
            fontSize = 11,
            fontColor = Theme.success,
        }),
        NpcLinkedText(archive[1], { fontSize = 14 }, callbacks),
        NpcLinkedText(archive[2], { fontSize = 14, fontColor = Theme.muted }, callbacks),
        PrimaryAction(nextLabel, function(self)
            if advancing then return end
            advancing = true
            self:SetDisabled(true)
            callbacks.onNextMonth()
        end, false),
    }, {
        backgroundColor = Theme.surface,
        borderLeftColor = Theme.accent,
        borderLeftWidth = 2,
        accentColor = Theme.accent,
        titleBar = true,
    })
end

local function BuildAftermath(event, state)
    return ArchiveSection("OBSERVATION", "最近观察", "OBS-04-009", {
        BuildLogEntry(event, 1, state),
    }, { backgroundColor = Theme.background })
end

local function BuildAnnualReportPage(state, callbacks)
    local report = state.currentYearReport
    local wish = Definitions.WishLabels[report.initialWish] or "未登记"
    local commitment = Definitions.AnnualCommitmentLabels[report.commitment] or "未登记"
    return ArchiveSection("ANNUAL REPORT", string.format("第 %02d 年身体运行报告", report.year), "ARCHIVED", {
        Label("年初愿望", { fontSize = 10, fontColor = Theme.info }),
        Label(wish, { fontSize = 15 }),
        Divider(Theme.line),
        Label("年度安排", { fontSize = 10, fontColor = Theme.info }),
        Label(commitment, { fontSize = 15 }),
        Divider(Theme.line),
        Label("实际发生", { fontSize = 10, fontColor = Theme.info }),
        Label(report.actualText, { fontSize = 14 }),
        Label("身体结果", { fontSize = 10, fontColor = Theme.info }),
        Label(report.bodyText, { fontSize = 14 }),
        Divider(Theme.lineStrong),
        Label("年度鉴定", { fontSize = 10, fontColor = Theme.info }),
        Label(report.identification, { fontSize = 17 }),
        PrimaryAction("登记下一年度安排  →", function(self) callbacks.onBeginNextYearPlan() end, false),
    }, { backgroundColor = Theme.surface, titleBar = true, borderLeftColor = Theme.success })
end

local function BuildAnnualPlanPage(state, callbacks)
    local selected = nil
    local refs = {}
    local statusLabel = Label("处理状态：尚未选择", { fontSize = 10, fontColor = Theme.muted })
    local submitButton = nil
    local children = {
        Label("今年，你准备把这件事放在生活的什么位置？", { fontSize = 17 }),
        Label("系统将在普通月份尝试执行。生活暂未承诺配合。", { fontSize = 11, fontColor = Theme.muted }),
    }
    local function SelectCommitment(commitment, index)
        selected = commitment
        for rowIndex, ref in ipairs(refs) do
            local active = rowIndex == index
            ref.panel:SetStyle({ backgroundColor = active and Theme.headerSecondary or Theme.surface })
            ref.marker:SetText((active and "▣ " or "□ ") .. string.format("%02d", rowIndex))
            ref.marker:SetStyle({ fontColor = active and Theme.accent or Theme.info })
            ref.text:SetStyle({ fontColor = active and Theme.textOnDark or Theme.text })
        end
        statusLabel:SetText("年度安排已选择。精确执行区间仅供系统内部使用。")
        submitButton:SetDisabled(false)
        submitButton:SetStyle({ backgroundColor = Theme.header, borderColor = Theme.accent, textColor = Theme.textOnDark })
    end
    for index, commitment in ipairs(Definitions.AnnualCommitments) do
        local marker = Label("□ " .. string.format("%02d", index), { width = 50, fontSize = 10, fontColor = Theme.info })
        local text = Label(commitment.label, { flexGrow = 1, fontSize = 14 })
        local row = UI.Panel {
            width = "100%", minHeight = 50, padding = 10, flexDirection = "row", alignItems = "center",
            borderWidth = 1, borderColor = Theme.line, backgroundColor = Theme.surface,
            children = { marker, text }, onClick = function(self) SelectCommitment(commitment, index) end,
        }
        table.insert(refs, { panel = row, marker = marker, text = text })
        table.insert(children, row)
    end
    submitButton = PrimaryAction("登记本年度安排  →", function(self)
        if selected then callbacks.onRegisterAnnualPlan(selected.id, selected.hiddenWeeklyTargetRange) end
    end, true)
    table.insert(children, statusLabel)
    table.insert(children, submitButton)
    return ArchiveSection("ANNUAL PLAN", "本年度安排", string.format("YEAR %02d", state.time.year + 1), children, {
        backgroundColor = Theme.surface, titleBar = true,
    })
end

local function BuildMonthPage(state, callbacks)
    if state.phase == "YEAR_REPORT" and state.currentYearReport then
        return { BuildAnnualReportPage(state, callbacks) }
    elseif state.phase == "ANNUAL_PLAN" then
        return { BuildAnnualPlanPage(state, callbacks) }
    end
    local ledger = state.currentLedger
    if not ledger then
        return {
            ArchiveSection("MONTH", "本月档案", "NOT GENERATED", {
                Label("月份数据尚未生成。", { fontSize = 14 }),
                PrimaryAction("生成本月档案  →", function(self)
                    callbacks.onPrepareMonth()
                end, false),
            }),
        }
    end

    if state.phase == "MONTH_RESULT" then
        return {
            BuildPixelScenePanel(state, callbacks),
            BuildResponseResultSection(state, ledger, callbacks),
            BuildRecordedEvents(state, ledger, callbacks),
        }
    end

    local children = { BuildPixelScenePanel(state, callbacks) }
    if state.phase == "MONTH_ACTIVE" and ledger.responseEvent then
        table.insert(children, BuildResponseSection(state, ledger, ledger.responseEvent, callbacks))
    elseif state.phase == "MONTH_ACTIVE" then
        table.insert(children, ArchiveSection("MONTH", "本月处理", "NO RESPONSE REQUIRED", {
            Label("本月没有向本人征求重大意见。", { fontSize = 14 }),
            PrimaryAction("完成本月归档  →", function(self)
                callbacks.onResolveMonth(nil)
            end, false),
        }))
    end
    table.insert(children, BuildRecordedEvents(state, ledger, callbacks))
    return children
end

local function BuildLocationsPage(state)
    local entries = {
        Label("地点不是行动地图，而是本月生活的不同部门。", {
            fontSize = 12,
            fontColor = Theme.muted,
        }),
    }
    for index, location in ipairs(Definitions.Locations) do
        local detail = location.description
        if location.id == "GYM" and state.currentLedger and state.currentLedger.training then
            detail = detail .. "　本月已出现 " .. tostring(state.currentLedger.training.actualVisits) .. " 次。"
        elseif location.id == "GYM" and state.currentLedger then
            detail = detail .. string.format("　预计出现 %d ～ %d 次。", state.currentLedger.trainingPreview.minimum, state.currentLedger.trainingPreview.maximum)
        end
        table.insert(entries, UI.Panel {
            width = "100%",
            paddingVertical = 12,
            paddingLeft = 11,
            gap = 5,
            borderLeftWidth = 2,
            borderLeftColor = index == 2 and Theme.success or Theme.lineStrong,
            children = {
                UI.Panel {
                    width = "100%",
                    flexDirection = "row",
                    children = {
                        Label(string.format("%02d  %s", index, location.name), { flexGrow = 1, fontSize = 15 }),
                        Label(location.baseStatus, { fontSize = 10, fontColor = Theme.success }),
                    },
                },
                Label(detail, { fontSize = 13, fontColor = Theme.muted }),
            },
        })
        if index < #Definitions.Locations then
            table.insert(entries, Divider(Theme.line))
        end
    end
    return {
        ArchiveSection("LOCATION INDEX", "本月可用地点", string.format("%02d ENTRIES", #Definitions.Locations), entries, {
            backgroundColor = Theme.background,
        }),
    }
end

local function BodyDescription(state)
    if state.body.bodyDebt >= 6 then return "身体技术债已有明确记录。" end
    if state.visibleState.bodyReserve < 45 then return "身体已开始提交较频繁的意见。" end
    return "身体目前基本配合，但不承诺长期维持。"
end

local function BuildProfilePage(state, callbacks)
    local relation = state.npcRelations.lin_lan
    local wish = Definitions.WishLabels[state.initialWish] or "未登记"
    local contentPanel = UI.Panel { width = "100%", gap = 10 }
    local tabRefs = {}
    local BuildRelationsTab = nil

    local function BuildOverviewTab()
        local sleep = state.currentLedger and state.currentLedger.context.sleepQuality or 50
        local inertia = math.max(0, math.min(100, 50 + state.tendencies.trainingStability * 4))
        local opinions = {}
        if state.body.bodyDebt > 0 then
            table.insert(opinions, "腰部偶尔出现轻微不适")
        else
            table.insert(opinions, "腰部目前没有提交正式异议")
        end
        if state.body.movementExperience > 0 then
            table.insert(opinions, "肩部近期存在感有所提升")
        else
            table.insert(opinions, "肩部成果仍在等待肉眼评审")
        end
        local recovery = state.currentLedger and state.currentLedger.context.recoveryCondition or 50
        table.insert(opinions, recovery >= 50 and "本月恢复条件基本合格" or "本月恢复条件未达到建议")

        local children = {
            Label("当前身体意见", { fontSize = 10, fontColor = Theme.info }),
            Label(BodyDescription(state), { fontSize = 17 }),
            Divider(Theme.lineStrong),
            Label("当前状态", { fontSize = 10, fontColor = Theme.info }),
            PixelMeter("睡眠", sleep, ContextText(sleep)),
            PixelMeter("压力", state.visibleState.stress, StatusText(state.visibleState.stress, "PRESSURE")),
            PixelMeter("身体余量", state.visibleState.bodyReserve, StatusText(state.visibleState.bodyReserve, "HIGH_GOOD")),
            PixelMeter("训练惯性", inertia, "维持"),
            Divider(Theme.line),
            Label("身体意见", { fontSize = 10, fontColor = Theme.info }),
        }
        for _, opinion in ipairs(opinions) do
            table.insert(children, Label("· " .. opinion, { fontSize = 13, fontColor = Theme.muted }))
        end
        return UI.Panel { width = "100%", paddingTop = 4, gap = 9, children = children }
    end

    local function BuildNpcDetail()
        local children = {
            UI.Panel {
                width = "100%",
                minHeight = 40,
                flexDirection = "row",
                alignItems = "center",
                borderBottomWidth = 1,
                borderBottomColor = Theme.line,
                children = {
                    Label("< 返回关系列表", { flexGrow = 1, fontSize = 11, fontColor = Theme.info }),
                    Label("NPC-001", { fontSize = 10, fontColor = Theme.muted }),
                },
                onClick = function(self) callbacks.onCloseNpc() end,
            },
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                children = {
                    Label("▣ ", { fontSize = 17 }),
                    NpcLinkedText("林岚", { fontSize = 17 }, callbacks),
                },
            },
            Label("本馆低频发言账户", { fontSize = 11, fontColor = Theme.muted }),
            FieldRow("通常出现", "周三、周六"),
            FieldRow("当前关系", relation.stage == "ACQUAINTED" and "熟悉" or "眼熟"),
            Label("最近观察", { fontSize = 10, fontColor = Theme.info }),
            Label(relation.currentState, { fontSize = 13 }),
            Label("共同记录", { fontSize = 10, fontColor = Theme.info }),
        }
        local hasExperience = false
        for text, present in pairs(relation.sharedExperiences) do
            if present then
                hasExperience = true
                table.insert(children, Label("· " .. text, { fontSize = 12, fontColor = Theme.muted }))
            end
        end
        if not hasExperience then
            table.insert(children, Label("暂无需要单独归档的共同经历。", { fontSize = 12, fontColor = Theme.disabled }))
        end
        return UI.Panel { width = "100%", gap = 9, children = children }
    end

    BuildRelationsTab = function()
        local relationText = relation.stage == "ACQUAINTED" and "熟悉" or "眼熟"
        local recentText = relation.monthsSinceLastSeen == 0 and "本月有记录" or (tostring(relation.monthsSinceLastSeen) .. " 个月未见")
        return UI.Panel {
            width = "100%",
            gap = 8,
            children = {
                Label("人物关系", { fontSize = 10, fontColor = Theme.info }),
                UI.Panel {
                    width = "100%",
                    minHeight = 66,
                    padding = 10,
                    flexDirection = "row",
                    alignItems = "center",
                    borderWidth = 1,
                    borderColor = Theme.line,
                    backgroundColor = Theme.surface,
                    children = {
                        UI.Panel {
                            width = 40,
                            height = 40,
                            justifyContent = "center",
                            alignItems = "center",
                            backgroundColor = Theme.header,
                            children = { Label("▣", { fontSize = 17, fontColor = Theme.textOnDark }) },
                        },
                        UI.Panel {
                            flexGrow = 1,
                            paddingLeft = 10,
                            gap = 3,
                            children = {
                                UI.Panel {
                                    width = "100%",
                                    flexDirection = "row",
                                    children = {
                                        NpcLinkedText("林岚", { flexGrow = 1, fontSize = 15 }, callbacks),
                                        Label(relationText, { fontSize = 11, fontColor = Theme.success }),
                                    },
                                },
                                Label("本馆低频发言账户", { fontSize = 10, fontColor = Theme.muted }),
                                Label(recentText, { fontSize = 10, fontColor = Theme.disabled }),
                            },
                        },
                        Label(">", { width = 20, fontSize = 17, textAlign = "right" }),
                    },
                    onClick = function(self) callbacks.onOpenNpc("lin_lan") end,
                },
            },
        }
    end

    local function BuildRecordsTab()
        if #state.history == 0 then
            return UI.Panel {
                width = "100%",
                paddingVertical = 28,
                alignItems = "center",
                gap = 8,
                children = {
                    Label("尚未形成可归档事件。", { fontSize = 15 }),
                    Label("系统将继续观察。", { fontSize = 12, fontColor = Theme.muted }),
                },
            }
        end
        local children = { Label("人生记录", { fontSize = 10, fontColor = Theme.info }) }
        for index = #state.history, 1, -1 do
            local ledger = state.history[index]
            local archive = ledger.archiveSummary or {
                ledger.settlement and ledger.settlement.headline or "月份已完成归档。",
                ledger.settlement and ledger.settlement.detail or "系统没有追加说明。",
            }
            table.insert(children, UI.Panel {
                width = "100%",
                paddingLeft = 12,
                paddingVertical = 9,
                gap = 5,
                borderLeftWidth = 2,
                borderLeftColor = Theme.success,
                children = {
                    Label(string.format("第 %d 年 %02d 月", ledger.year, ledger.month), { fontSize = 10, fontColor = Theme.info }),
                    NpcLinkedText(archive[1], { fontSize = 14 }, callbacks),
                    NpcLinkedText(archive[2], { fontSize = 11, fontColor = Theme.muted }, callbacks),
                },
            })
            if index > 1 then table.insert(children, Divider(Theme.line)) end
        end
        return UI.Panel { width = "100%", gap = 7, children = children }
    end

    local tabBuilders = {
        OVERVIEW = BuildOverviewTab,
        RELATIONS = BuildRelationsTab,
        RECORDS = BuildRecordsTab,
    }

    local function SetActiveTab(tabId)
        for id, ref in pairs(tabRefs) do
            local active = id == tabId
            ref:SetStyle({
                backgroundColor = active and Theme.header or Theme.surface,
                borderBottomColor = active and Theme.accent or Theme.line,
            })
            local label = ref:FindById("profileTabLabel")
            if label then label:SetStyle({ fontColor = active and Theme.textOnDark or Theme.muted }) end
        end
        contentPanel:ClearChildren()
        contentPanel:AddChild(tabBuilders[tabId]())
    end

    local tabRow = UI.Panel { width = "100%", height = 44, flexDirection = "row" }
    local tabs = {
        { id = "OVERVIEW", text = "[概况]" },
        { id = "RELATIONS", text = "[关系]" },
        { id = "RECORDS", text = "[记录]" },
    }
    for _, tab in ipairs(tabs) do
        local tabPanel = UI.Panel {
            flexGrow = 1,
            height = 44,
            justifyContent = "center",
            alignItems = "center",
            borderBottomWidth = 2,
            borderBottomColor = Theme.line,
            children = { Label(tab.text, { id = "profileTabLabel", fontSize = 12, fontColor = Theme.muted }) },
            onClick = function(self)
                callbacks.onProfileTabChange(tab.id)
                SetActiveTab(tab.id)
            end,
        }
        tabRefs[tab.id] = tabPanel
        tabRow:AddChild(tabPanel)
    end

    local profileContent = {
        UI.Panel {
            width = "100%",
            minHeight = 34,
            paddingHorizontal = 2,
            paddingVertical = 5,
            flexDirection = "row",
            alignItems = "center",
            flexWrap = "wrap",
            gap = 10,
            children = {
                Label("身份　" .. state.identity.displayName, { flexGrow = 1, fontSize = 11, fontColor = Theme.muted }),
                Label("最初愿望　" .. wish, { fontSize = 11, fontColor = Theme.muted }),
            },
        },
        tabRow,
        contentPanel,
    }
    local root = ArchiveSection("PERSONAL FILE", "本人", "VERSION 1.0", profileContent, {
        backgroundColor = Theme.surface,
        titleBar = true,
    })
    if state.profileNpcId == "lin_lan" then
        SetActiveTab("RELATIONS")
        contentPanel:ClearChildren()
        contentPanel:AddChild(BuildNpcDetail())
    elseif state.profileTabId == "RELATIONS" then
        SetActiveTab("RELATIONS")
    elseif state.profileTabId == "RECORDS" then
        SetActiveTab("RECORDS")
    else
        SetActiveTab("OVERVIEW")
    end
    return { root }
end

local function BuildArchiveNavigation(state, callbacks)
    local pages = {
        { id = "MONTH", label = "[本月]" },
        { id = "LOCATIONS", label = "[地点]" },
        { id = "PROFILE", label = "[本人]" },
    }
    local children = {}
    for _, page in ipairs(pages) do
        local active = state.currentPage == page.id
        table.insert(children, UI.Panel {
            flexGrow = 1,
            height = 48,
            justifyContent = "center",
            alignItems = "center",
            borderTopWidth = active and 2 or 1,
            borderTopColor = active and Theme.accent or Theme.line,
            backgroundColor = active and Theme.header or Theme.background,
            children = {
                Label(page.label, {
                    fontSize = 13,
                    fontColor = active and Theme.textOnDark or Theme.muted,
                }),
            },
            onClick = function(self)
                callbacks.onNavigate(page.id)
            end,
        })
    end
    return UI.Panel {
        width = "100%",
        height = 62,
        paddingHorizontal = 6,
        paddingVertical = 6,
        flexDirection = "row",
        backgroundColor = Theme.background,
        borderTopWidth = 1,
        borderTopColor = Theme.lineStrong,
        children = children,
    }
end

function AppView.Build(state, callbacks)
    if not state or not state.initialized then
        return BuildSetup(callbacks)
    end

    local pageChildren = nil
    if state.currentPage == "LOCATIONS" then
        pageChildren = BuildLocationsPage(state)
    elseif state.currentPage == "PROFILE" then
        pageChildren = BuildProfilePage(state, callbacks)
    else
        pageChildren = BuildMonthPage(state, callbacks)
    end
    table.insert(pageChildren, Label("本页面由系统自动生成。部分事实未经本人批准。", {
        fontSize = 9,
        fontColor = Theme.disabled,
        textAlign = "right",
        marginTop = 6,
        marginBottom = 10,
    }))

    return UI.Panel {
        width = "100%",
        height = "100%",
        backgroundColor = Theme.backgroundSecondary,
        justifyContent = "center",
        alignItems = "center",
        children = {
            UI.SafeAreaView {
                width = "100%",
                height = "100%",
                nativeMenuInset = true,
                justifyContent = "center",
                alignItems = "center",
                padding = 6,
                children = {
                    UI.Panel {
                        width = "100%",
                        height = "100%",
                        padding = 7,
                        flexDirection = "column",
                        backgroundColor = Theme.header,
                        backgroundImage = "image/ui/frame-outer-96.png",
                        backgroundFit = "sliced",
                        backgroundSlice = { 18, 18, 18, 18 },
                        borderRadius = 0,
                        children = {
                            BuildArchiveHeader(state),
                            UI.ScrollView {
                                width = "100%",
                                flexGrow = 1,
                                flexBasis = 0,
                                scrollY = true,
                                showScrollbar = false,
                                backgroundColor = Theme.background,
                                children = {
                                    UI.Panel {
                                        width = "100%",
                                        paddingHorizontal = 5,
                                        paddingTop = 5,
                                        gap = 5,
                                        children = pageChildren,
                                    },
                                },
                            },
                            BuildArchiveNavigation(state, callbacks),
                        },
                    },
                },
            },
        },
    }
end

return AppView
