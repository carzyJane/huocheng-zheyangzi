local UI = require("urhox-libs/UI")
local Definitions = require("data.Definitions")
local Theme = require("ui.Theme")
local MonthlyScene = require("ui.MonthlyScene")
local BodyData = require("simulation.BodyData")
local UnifiedState = require("core.UnifiedState")
local RegistrationData = require("data.RegistrationData")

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
    { id = "lin_wen", name = "林稳" },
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
        fontSize = 10,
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

    local function MarkerVisible(hotspot)
        if guideActive then return tutorialStep.hotspot == hotspot end
        if not tutorialCompleted then return discovered[hotspot] ~= true end
        return monthlyChanged[hotspot] == true and monthlyViewed[hotspot] ~= true
    end

    local function ObservationMarker(hotspot, left, top)
        local icon = hotspot == "character"
            and "image/ui/observation-icons/message.png"
            or "image/ui/observation-icons/alert-circle.png"
        local marker = UI.Panel {
            position = "absolute",
            left = left,
            top = top,
            width = 14,
            height = 14,
            visible = MarkerVisible(hotspot),
            backgroundImage = icon,
            backgroundFit = "fill",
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
        }
        panel.focusable = true
        function panel:OnKeyDown(key)
            if key == KEY_RETURN or key == KEY_SPACE then ActivateHotspot(hotspot) end
        end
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
            height = 42,
            justifyContent = "flex-start",
            paddingHorizontal = 9,
            paddingTop = 5,
            paddingBottom = 5,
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

local function BuildLiveStatus(state)
    local live = UnifiedState.Ensure(state)
    local latest = state.stateHistory and state.stateHistory[#state.stateHistory]
    local showChanges = state.phase == "MONTH_RESULT" and latest and latest.month == state.time.month
    local rows = {
        { key = "health", label = "健康", value = live.health, text = UnifiedState.HealthLabel(live.health), color = Theme.success },
        { key = "energy", label = "精力", value = live.energy, text = UnifiedState.EnergyLabel(live.energy), color = Theme.lineStrong },
        { key = "stress", label = "压力", value = live.stress, text = UnifiedState.StressLabel(live.stress), color = Theme.accentDark },
    }
    local children = {}
    for _, row in ipairs(rows) do
        local rowChanged = showChanges and latest.before[row.key] ~= row.value
        table.insert(children, UI.Panel {
            width = "100%",
            minHeight = 27,
            flexDirection = "row",
            alignItems = "center",
            gap = 7,
            children = {
                Label(row.label, { width = 30, fontSize = 10, fontColor = Theme.muted }),
                UI.ProgressBar {
                    value = row.value,
                    max = 100,
                    height = 8,
                    flexGrow = 1,
                    borderRadius = 0,
                    fillColor = row.color,
                },
                Label(rowChanged and string.format(
                    "%.0f→%.0f %+.0f",
                    latest.before[row.key],
                    row.value,
                    row.value - latest.before[row.key]
                ) or tostring(math.floor(row.value + 0.5)), {
                    width = rowChanged and 64 or 25,
                    fontSize = rowChanged and 8 or 10,
                    textAlign = "right",
                }),
                Label(row.text, { width = 34, fontSize = 9, fontColor = Theme.muted, textAlign = "right" }),
            },
        })
    end
    return UI.Panel {
        width = "100%",
        paddingHorizontal = 12,
        paddingVertical = 7,
        gap = 1,
        backgroundColor = Theme.surface,
        borderLeftWidth = 1,
        borderRightWidth = 1,
        borderBottomWidth = 1,
        borderColor = Theme.line,
        children = children,
    }
end

local function BuildSetup(callbacks)
    local selectedGender, selectedIdentity, selectedSpecialization, selectedCommitment = nil, nil, nil, nil
    local entryReasonIndex = 1
    local generatedProfile = nil
    local statusLabel = Label("处理状态：尚未选择性别", { fontSize = 10, fontColor = Theme.muted })
    local submitButton = nil
    local specializationPanel = nil
    local specializationDropdown = nil
    local healthValue = Label("--", { width = 28, fontSize = 10, textAlign = "right" })
    local energyValue = Label("--", { width = 28, fontSize = 10, textAlign = "right" })
    local stressValue = Label("--", { width = 28, fontSize = 10, textAlign = "right" })
    local healthBar = UI.ProgressBar { value = 0, max = 100, flexGrow = 1, height = 8, borderRadius = 0, fillColor = Theme.success }
    local energyBar = UI.ProgressBar { value = 0, max = 100, flexGrow = 1, height = 8, borderRadius = 0, fillColor = Theme.lineStrong }
    local stressBar = UI.ProgressBar { value = 0, max = 100, flexGrow = 1, height = 8, borderRadius = 0, fillColor = Theme.accentDark }
    local bodyTypeLabel = Label("尚未生成", { fontSize = 11, textAlign = "right" })
    local strengthLabel = Label("尚未生成", { fontSize = 11, textAlign = "right" })
    local enduranceLabel = Label("尚未生成", { fontSize = 11, textAlign = "right" })
    local bodyNoteLabel = Label("请选择当前身份。", { fontSize = 10, fontColor = Theme.muted })
    local reasonText = NpcLinkedText("选择身份后，系统将在此生成入场原因。", {
        fontSize = 11, fontColor = Theme.muted, lineHeight = 1.25,
    }, callbacks)

    local function UpdateValidation()
        local message
        if not selectedGender then message = "处理状态：尚未选择性别"
        elseif not selectedIdentity then message = "处理状态：尚未选择当前身份"
        elseif #(selectedIdentity.specializations or {}) > 0 and not selectedSpecialization then
            message = "处理状态：尚未选择职业细分"
        elseif not selectedCommitment then message = "处理状态：尚未登记年度计划"
        else message = "处理状态：档案已生成" end
        statusLabel:SetText(message)
        local complete = selectedGender and selectedIdentity and selectedCommitment
            and (#(selectedIdentity.specializations or {}) == 0 or selectedSpecialization)
        submitButton:SetDisabled(not complete)
    end

    local function RefreshProfile()
        if not selectedIdentity then return end
        local specializationId = selectedSpecialization and selectedSpecialization.value or nil
        generatedProfile = RegistrationData.BuildProfile(selectedIdentity.value, specializationId, entryReasonIndex, selectedGender)
        healthBar:SetValue(generatedProfile.health); healthValue:SetText(tostring(generatedProfile.health))
        energyBar:SetValue(generatedProfile.energy); energyValue:SetText(tostring(generatedProfile.energy))
        stressBar:SetValue(generatedProfile.stress); stressValue:SetText(tostring(generatedProfile.stress))
        bodyTypeLabel:SetText(generatedProfile.bodyType)
        strengthLabel:SetText(generatedProfile.strength)
        enduranceLabel:SetText(generatedProfile.endurance)
        bodyNoteLabel:SetText(table.concat(generatedProfile.bodyTags, "、"))
        reasonText:SetContent(generatedProfile.entryReason)
    end

    local function FormRow(labelText, control)
        return UI.Panel { width = "100%", minHeight = 42, flexDirection = "row", alignItems = "center", gap = 10,
            children = { Label(labelText, { width = 74, fontSize = 11, fontColor = Theme.muted }), control } }
    end
    local function StatRow(labelText, bar, value)
        return UI.Panel { width = "100%", minHeight = 28, flexDirection = "row", alignItems = "center", gap = 8,
            children = { Label(labelText, { width = 42, fontSize = 11 }), bar, value } }
    end
    local function TextRow(labelText, valueLabel)
        return UI.Panel { width = "100%", minHeight = 27, flexDirection = "row", alignItems = "center", gap = 12, children = {
            Label(labelText, { flexGrow = 1, fontSize = 11, fontColor = Theme.muted }), valueLabel,
        } }
    end

    local genderDropdown = UI.Dropdown {
        flexGrow = 1, height = 36, options = RegistrationData.Genders, placeholder = "请选择性别",
        borderRadius = 0, triggerBgColor = Theme.surface, borderColor = Theme.lineStrong,
        onChange = function(_, value, option)
            selectedGender = value
            if selectedIdentity then RefreshProfile() end
            UpdateValidation()
        end,
    }
    local identityDropdown = UI.Dropdown {
        flexGrow = 1, height = 36, options = RegistrationData.Identities, placeholder = "请选择当前身份",
        borderRadius = 0, triggerBgColor = Theme.surface, borderColor = Theme.lineStrong,
        onChange = function(_, value, option)
            selectedIdentity = RegistrationData.FindIdentity(value)
            selectedSpecialization = nil
            entryReasonIndex = math.random(1, 2)
            local specializations = selectedIdentity.specializations or {}
            specializationPanel:SetVisible(#specializations > 0)
            specializationDropdown:SetOptions(specializations)
            specializationDropdown:SetValue(nil)
            RefreshProfile(); UpdateValidation()
        end,
    }
    specializationDropdown = UI.Dropdown {
        flexGrow = 1, height = 36, options = {}, placeholder = "请选择职业细分", borderRadius = 0,
        triggerBgColor = Theme.surface, borderColor = Theme.lineStrong,
        onChange = function(_, value, option)
            selectedSpecialization = option
            RefreshProfile(); UpdateValidation()
        end,
    }
    specializationPanel = FormRow("职业细分", specializationDropdown)
    specializationPanel:SetVisible(false)

    local commitmentRefs = {}
    local annualChildren = {
        Label("04 年度计划", { fontSize = 12, fontColor = Theme.info }),
        Label("今年，你准备把这件事放在生活的什么位置？", { fontSize = 14 }),
    }
    for index, commitment in ipairs(Definitions.AnnualCommitments) do
        local marker = Label("□ " .. string.format("%02d", index), { width = 50, fontSize = 10, fontColor = Theme.info })
        local textLabel = Label(commitment.label, { flexGrow = 1, fontSize = 13 })
        local row = UI.Panel {
            width = "100%", minHeight = 46, padding = 9, flexDirection = "row", alignItems = "center",
            borderWidth = 1, borderColor = Theme.line, borderRadius = 0, backgroundColor = Theme.surface,
            children = { marker, textLabel },
            onClick = function(self)
                selectedCommitment = commitment
                for rowIndex, ref in ipairs(commitmentRefs) do
                    local active = rowIndex == index
                    ref.panel:SetStyle({
                        backgroundColor = active and Theme.headerSecondary or Theme.surface,
                        borderLeftWidth = active and 3 or 1,
                        borderLeftColor = active and Theme.accent or Theme.line,
                    })
                    ref.marker:SetText((active and "▣ " or "□ ") .. string.format("%02d", rowIndex))
                    ref.text:SetStyle({ fontColor = active and Theme.textOnDark or Theme.text })
                end
                UpdateValidation()
            end,
        }
        table.insert(commitmentRefs, { panel = row, marker = marker, text = textLabel })
        table.insert(annualChildren, row)
    end

    submitButton = PrimaryAction("登记本年度安排  →", function(self)
        if not generatedProfile or not selectedCommitment then return end
        callbacks.onCreateGame("JUST_TRY", selectedCommitment.id, selectedCommitment.hiddenWeeklyTargetRange, {
            gender = selectedGender,
            identityId = selectedIdentity.value,
            identityLabel = selectedIdentity.label,
            specializationId = selectedSpecialization and selectedSpecialization.value or nil,
            specializationLabel = selectedSpecialization and selectedSpecialization.label or nil,
            bodyProfile = generatedProfile,
            entryReason = generatedProfile.entryReason,
        })
    end, true)

    local content = UI.Panel { width = "88%", maxWidth = 480, paddingHorizontal = 24, paddingVertical = 22, gap = 12,
        backgroundColor = Theme.surface, borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
        backgroundImage = "image/ui/frame-outer-96.png", backgroundFit = "sliced", backgroundSlice = { 18, 18, 18, 18 },
        children = {
            Label("REGISTRATION / YEAR 01", { fontSize = 10, fontColor = Theme.info }),
            Label("新建本人档案", { fontSize = 20 }), Divider(Theme.lineStrong),
            Label("01 身份登记", { fontSize = 12, fontColor = Theme.info }),
            FormRow("性别", genderDropdown), FormRow("当前身份", identityDropdown), specializationPanel,
            Divider(Theme.line), Label("02 初始身体档案", { fontSize = 12, fontColor = Theme.info }),
            StatRow("健康", healthBar, healthValue), StatRow("精力", energyBar, energyValue), StatRow("压力", stressBar, stressValue),
            TextRow("体型", bodyTypeLabel), TextRow("力量", strengthLabel), TextRow("耐力", enduranceLabel),
            Label("身体备注", { fontSize = 9, fontColor = Theme.info }), bodyNoteLabel,
            Divider(Theme.line), Label("03 ENTRY REASON / 入场原因", { fontSize = 12, fontColor = Theme.info }), reasonText,
            Divider(Theme.line), UI.Panel { width = "100%", gap = 8, children = annualChildren },
            statusLabel, submitButton,
        } }

    return UI.Panel { width = "100%", height = "100%", backgroundColor = Theme.background,
        justifyContent = "center", alignItems = "center", paddingHorizontal = 14, paddingVertical = 18,
        children = { UI.ScrollView { width = "100%", height = "100%", scrollY = true, showScrollbar = false,
            children = { UI.Panel { width = "100%", minHeight = "100%", justifyContent = "center",
                alignItems = "center", paddingHorizontal = 12, paddingVertical = 28, children = { content } } } } } }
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

local function BuildResponseSection(state, ledger, event, callbacks)
    local selectedChoiceId = nil
    local submitting = false
    local submitButton = nil
    local rows = {}
    local rowRefs = {}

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
    }
    for _, row in ipairs(rows) do
        table.insert(content, row)
    end
    table.insert(content, submitButton)

    return ArchiveSection("RESPONSE", ">> 待本人处理 <<", "", content, {
        backgroundColor = Theme.surface,
        borderLeftColor = Theme.accent,
        borderLeftWidth = 2,
        accentColor = Theme.accent,
        titleBar = true,
    })
end

local function BuildResponseResultSection(state, ledger, callbacks)
    local snapshot = ledger.eventResultSnapshot or {}
    local result = snapshot.resultText or ledger.directResult or { "本月没有需要本人回应的事项。" }
    local choiceChanges = snapshot.choiceChanges or {}
    local monthlyChanges = snapshot.monthlyChanges or snapshot.visibleChanges or {}
    local archive = ledger.archiveSummary or { "月份已归档。" }
    local nextLabel = state.time.month == 12 and "查看年度总结  →"
        or string.format("进入 %02d 月  →", state.time.month + 1)
    local advancing = false
    local categoryLabels = {
        TRAINING = "训练",
        BODY = "身体",
        STATE = "状态",
        RELATIONSHIP = "关系",
        OTHER = "其他",
    }
    local function ChangeValue(change)
        if change.changeType == "TRANSITION" then
            return tostring(change.before) .. " → " .. tostring(change.after)
        elseif change.changeType == "TOTAL" then
            return tostring(change.after) .. "次"
        elseif change.changeType == "COUNT" then
            return change.delta > 0 and ("+" .. tostring(change.delta)) or tostring(change.delta)
        end
        if change.delta > 0 then return "↑" .. tostring(change.delta) end
        return "↓" .. tostring(math.abs(change.delta))
    end

    local content = {}
    for _, line in ipairs(result) do
        table.insert(content, NpcLinkedText(line, {
            fontSize = #content == 0 and 18 or 14,
            fontColor = #content == 0 and Theme.text or Theme.muted,
        }, callbacks))
    end

    local function AppendChangeSection(title, changes)
        if #changes == 0 then return end
        table.insert(content, Divider(Theme.lineStrong))
        table.insert(content, Label(title, { fontSize = 11, fontColor = Theme.info }))
        for _, category in ipairs({ "TRAINING", "BODY", "STATE", "RELATIONSHIP", "OTHER" }) do
            local categoryShown = false
            for _, change in ipairs(changes) do
                if change.category == category then
                    if not categoryShown then
                        categoryShown = true
                        table.insert(content, Label(categoryLabels[category] or "其他", {
                            fontSize = 9,
                            fontColor = Theme.muted,
                            marginTop = 3,
                        }))
                    end
                    table.insert(content, UI.Panel {
                        width = "100%",
                        minHeight = 20,
                        flexDirection = "row",
                        alignItems = "center",
                        children = {
                            Label(change.label, { flexGrow = 1, fontSize = 11 }),
                            Label(ChangeValue(change), {
                                fontSize = 11,
                                fontColor = Theme.text,
                                textAlign = "right",
                            }),
                        },
                    })
                end
            end
        end
    end
    AppendChangeSection("这次行动", choiceChanges)
    AppendChangeSection("本月其余情况", monthlyChanges)
    local bodyDelta = ledger.bodyAttributeSnapshot and ledger.bodyAttributeSnapshot.delta or {}
    local bodyDataChanged = (bodyDelta.weightKg or 0) ~= 0
        or (bodyDelta.bodyFatPercent or 0) ~= 0
        or (bodyDelta.muscleMassKg or 0) ~= 0
        or (bodyDelta.strength or 0) ~= 0
        or (bodyDelta.endurance or 0) ~= 0
    if bodyDataChanged then
        table.insert(content, UI.Panel {
            width = "100%",
            minHeight = 32,
            paddingHorizontal = 7,
            justifyContent = "center",
            borderLeftWidth = 2,
            borderLeftColor = Theme.accentDark,
            backgroundColor = Theme.surfaceRaised,
            children = {
                Label("身体印象已更新。前往【本人】查看  →", {
                    fontSize = 10,
                    fontColor = Theme.text,
                }),
            },
            cursor = "pointer",
            onClick = function(self)
                callbacks.onProfileTabChange("OVERVIEW")
                callbacks.onNavigate("PROFILE")
            end,
        })
    end
    table.insert(content, Divider(Theme.lineStrong))
    table.insert(content, Label(string.format("%02d 月已归档", state.time.month), {
        fontSize = 11,
        fontColor = Theme.success,
    }))
    for index, line in ipairs(archive) do
        table.insert(content, NpcLinkedText(line, {
            fontSize = 14,
            fontColor = index == 1 and Theme.text or Theme.muted,
        }, callbacks))
    end
    table.insert(content, PrimaryAction(nextLabel, function(self)
        if advancing then return end
        advancing = true
        self:SetDisabled(true)
        callbacks.onNextMonth()
    end, false))

    return ArchiveSection("RESPONSE", ">> 处理结果 <<", "", content, {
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
        Label("生活状态", { fontSize = 10, fontColor = Theme.info }),
        Label(report.lifeState or "仍在运行", { fontSize = 14 }),
        Label("最重要的人", { fontSize = 10, fontColor = Theme.info }),
        Label(report.importantPerson or "暂无", { fontSize = 15 }),
        Label(report.importantPersonText or "本年度没有形成稳定的人物关系。", {
            fontSize = 12,
            fontColor = Theme.muted,
        }),
        Divider(Theme.lineStrong),
        Label("年度结果", { fontSize = 10, fontColor = Theme.info }),
        Label(report.endingTitle or "年度已结束", { fontSize = 17 }),
        Label(report.endingText or report.identification, { fontSize = 13, fontColor = Theme.muted }),
        Label("已解锁", { fontSize = 10, fontColor = Theme.info }),
        Label(table.concat(report.unlocks or {}, "　/　"), { fontSize = 12 }),
        UI.Button {
            text = "身体印象已完成年度更新　前往【本人】查看  →",
            width = "100%",
            height = 34,
            fontSize = 10,
            backgroundColor = Theme.surfaceRaised,
            hoverBackgroundColor = Theme.surfaceMuted,
            pressedBackgroundColor = Theme.surfaceMuted,
            textColor = Theme.text,
            borderWidth = 1,
            borderColor = Theme.accentDark,
            borderRadius = 0,
            onClick = function(self)
                callbacks.onProfileTabChange("OVERVIEW")
                callbacks.onNavigate("PROFILE")
            end,
        },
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
            BuildLiveStatus(state),
            BuildResponseResultSection(state, ledger, callbacks),
            BuildRecordedEvents(state, ledger, callbacks),
        }
    end

    local children = { BuildPixelScenePanel(state, callbacks), BuildLiveStatus(state) }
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

local function BuildProfilePage(state, callbacks)
    local npcConfigs = {
        lin_wen = { name = "林稳", code = "NPC-001", subtitle = "退休物理老师 / 长期训练者", schedule = "周二、周五" },
    }
    local wish = Definitions.WishLabels[state.initialWish] or "未登记"
    local contentPanel = UI.Panel { width = "100%", gap = 10 }
    local tabRefs = {}
    local BuildRelationsTab = nil

    local function BuildOverviewTab()
        local impressions = BodyData.Impressions(state)
        local impressionHint = Label("点击称号查看身体对此的简短说明。", {
            fontSize = 10,
            fontColor = Theme.muted,
        })
        local function ImpressionRow(label, value)
            return UI.Panel {
                width = "100%",
                minHeight = 31,
                flexDirection = "row",
                alignItems = "center",
                children = {
                    Label(label, { width = "38%", fontSize = 11, fontColor = Theme.muted }),
                    Label(value, {
                        width = "62%",
                        fontSize = 13,
                        fontColor = Theme.text,
                        textAlign = "right",
                    }),
                },
                cursor = "pointer",
                onClick = function(self)
                    impressionHint:SetText(BodyData.ImpressionDescription(value))
                end,
            }
        end
        local children = {
            UI.Panel {
                width = "100%",
                minHeight = 38,
                paddingHorizontal = 9,
                paddingVertical = 6,
                justifyContent = "center",
                borderLeftWidth = 2,
                borderLeftColor = Theme.accentDark,
                borderRadius = 16,
                backgroundColor = Theme.surfaceRaised,
                children = {
                    Label("当前状态由场景人物保管。点击返回本月查看　→", {
                        fontSize = 10,
                        fontColor = Theme.text,
                    }),
                },
                cursor = "pointer",
                onClick = function(self) callbacks.onNavigate("MONTH") end,
            },
            Divider(Theme.lineStrong),
            Label("身体印象", { fontSize = 10, fontColor = Theme.info }),
            ImpressionRow("体型", impressions.bodyType),
            ImpressionRow("力量", impressions.strength),
            ImpressionRow("耐力", impressions.endurance),
            ImpressionRow("恢复", impressions.recovery),
            Divider(Theme.line),
            impressionHint,
        }
        return UI.Panel { width = "100%", paddingTop = 4, gap = 9, children = children }
    end

    local function BuildNpcDetail()
        local npcId = state.profileNpcId or "lin_wen"
        local config = npcConfigs[npcId] or npcConfigs.lin_wen
        local npcRelation = state.npcRelations[npcId] or state.npcRelations.lin_wen
        local relationLabels = {
            FAMILIAR_FACE = "眼熟", ACQUAINTED = "熟悉", TRUSTED = "信任", BEST_FRIEND = "挚友",
        }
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
                    Label(config.code, { fontSize = 10, fontColor = Theme.muted }),
                },
                onClick = function(self) callbacks.onCloseNpc() end,
            },
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                children = {
                    Label("▣ ", { fontSize = 17 }),
                    Label(config.name, { fontSize = 17, fontColor = Theme.text }),
                },
            },
            Label(config.subtitle, { fontSize = 11, fontColor = Theme.muted }),
            FieldRow("通常出现", config.schedule),
            FieldRow("当前关系", relationLabels[npcRelation.stage] or "眼熟"),
            Label("最近观察", { fontSize = 10, fontColor = Theme.info }),
            Label(npcRelation.currentState, { fontSize = 13 }),
            Label("共同记录", { fontSize = 10, fontColor = Theme.info }),
        }
        local hasExperience = false
        for text, present in pairs(npcRelation.sharedExperiences) do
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
        local relationLabels = {
            FAMILIAR_FACE = "眼熟", ACQUAINTED = "熟悉", TRUSTED = "信任", BEST_FRIEND = "挚友",
        }
        local children = { Label("人物关系", { fontSize = 10, fontColor = Theme.info }) }
        for _, npcId in ipairs({ "lin_wen" }) do
            local config = npcConfigs[npcId]
            local npcRelation = state.npcRelations[npcId]
            local relationText = relationLabels[npcRelation.stage] or "眼熟"
            local recentText = npcRelation.monthsSinceLastSeen == 0 and "本月有记录"
                or (tostring(npcRelation.monthsSinceLastSeen) .. " 个月未见")
            table.insert(children, UI.Panel {
                width = "100%", minHeight = 66, padding = 10, flexDirection = "row", alignItems = "center",
                borderWidth = 1, borderColor = Theme.line, backgroundColor = Theme.surface,
                children = {
                    UI.Panel {
                        width = 40, height = 40, justifyContent = "center", alignItems = "center",
                        backgroundColor = Theme.header,
                        children = { Label("▣", { fontSize = 17, fontColor = Theme.textOnDark }) },
                    },
                    UI.Panel {
                        flexGrow = 1, paddingLeft = 10, gap = 3,
                        children = {
                            UI.Panel { width = "100%", flexDirection = "row", children = {
                                Label(config.name, { flexGrow = 1, fontSize = 15, fontColor = Theme.text }),
                                Label(relationText, { fontSize = 11, fontColor = Theme.success }),
                            } },
                            Label(config.subtitle, { fontSize = 10, fontColor = Theme.muted }),
                            Label(recentText, { fontSize = 10, fontColor = Theme.disabled }),
                        },
                    },
                    Label(">", { width = 20, fontSize = 17, textAlign = "right" }),
                },
                onClick = function(self) callbacks.onOpenNpc(npcId) end,
            })
        end
        return UI.Panel {
            width = "100%",
            gap = 8,
            children = children,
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
            local archiveChildren = {
                Label(string.format("第 %d 年 %02d 月", ledger.year, ledger.month), { fontSize = 10, fontColor = Theme.info }),
                NpcLinkedText(archive[1], { fontSize = 14 }, callbacks),
            }
            if archive[2] then
                table.insert(archiveChildren, NpcLinkedText(archive[2], {
                    fontSize = 11,
                    fontColor = Theme.muted,
                }, callbacks))
            end
            table.insert(children, UI.Panel {
                width = "100%",
                paddingLeft = 12,
                paddingVertical = 9,
                gap = 5,
                borderLeftWidth = 2,
                borderLeftColor = Theme.success,
                children = archiveChildren,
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
    if state.profileNpcId and npcConfigs[state.profileNpcId] then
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
        borderRadius = 0,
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
