local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local LifeBackgroundData = require("data.LifeBackgroundData")

local LifeBackgroundEditor = {}

local function Label(text, props)
    props = props or {}; props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function SmallButton(text, onClick, showRerollIcon)
    if showRerollIcon then
        return UI.Panel {
            height = 32,
            paddingHorizontal = 10,
            flexDirection = "row",
            alignItems = "center",
            justifyContent = "center",
            gap = 6,
            backgroundColor = Theme.surface,
            borderWidth = 1,
            borderColor = Theme.lineStrong,
            borderRadius = 0,
            onClick = onClick,
            children = {
                Label(text, { fontSize = 10 }),
                UI.Panel {
                    width = 14,
                    height = 14,
                    alignItems = "center",
                    justifyContent = "center",
                    borderWidth = 1,
                    borderColor = Theme.accentDark,
                    backgroundColor = Theme.accentSoft,
                    children = {
                        Label("R", { fontSize = 8, fontColor = Theme.accentDark, textAlign = "center" }),
                    },
                },
            },
        }
    end
    return UI.Button {
        text = text, height = 32, paddingHorizontal = 10, fontSize = 10,
        backgroundColor = Theme.surface, hoverBackgroundColor = Theme.surfaceRaised,
        pressedBackgroundColor = Theme.surfaceMuted, textColor = Theme.text,
        borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0, onClick = onClick,
    }
end

function LifeBackgroundEditor.Build(onChange)
    local current, draft = nil, nil
    local identityId = nil
    local summaryLabel = Label("尚未生成", { width = "100%", fontSize = 11, whiteSpace = "normal" })
    local generatedArea = nil
    local randomButton = nil
    local modal = nil
    local relationshipDropdown, residenceDropdown, careDropdown, petDropdown

    local function Commit(background)
        current = LifeBackgroundData.Normalize(background, identityId)
        summaryLabel:SetText(LifeBackgroundData.Summary(current))
        generatedArea:SetVisible(true)
        randomButton:SetVisible(false)
        onChange(LifeBackgroundData.Copy(current))
        return current
    end

    local function Generate()
        return Commit(LifeBackgroundData.Random(identityId))
    end

    local function OpenEditor()
        draft = LifeBackgroundData.Copy(current or Generate())
        careDropdown:SetOptions(LifeBackgroundData.CareOptions(identityId))
        residenceDropdown:SetOptions(LifeBackgroundData.ResidenceOptions(draft.relationship))
        relationshipDropdown:SetValue(draft.relationship)
        residenceDropdown:SetValue(draft.residence)
        careDropdown:SetValue(draft.care)
        petDropdown:SetValue(draft.pet)
        modal:Open()
    end

    relationshipDropdown = UI.Dropdown { width = "100%", options = LifeBackgroundData.Relationships,
        onChange = function(_, value)
            draft.relationship = value
            draft = LifeBackgroundData.Normalize(draft, identityId)
            residenceDropdown:SetOptions(LifeBackgroundData.ResidenceOptions(value))
            residenceDropdown:SetValue(draft.residence)
        end }
    residenceDropdown = UI.Dropdown { width = "100%", options = LifeBackgroundData.Residences,
        onChange = function(_, value) draft.residence = value end }
    careDropdown = UI.Dropdown { width = "100%", options = LifeBackgroundData.CareResponsibilities,
        onChange = function(_, value) draft.care = value end }
    petDropdown = UI.Dropdown { width = "100%", options = LifeBackgroundData.Pets,
        onChange = function(_, value) draft.pet = value end }

    local function Field(labelText, control)
        return UI.Panel { width = "100%", gap = 4, children = {
            Label(labelText, { fontSize = 9, fontColor = Theme.info }), control,
        } }
    end

    modal = UI.Modal {
        title = "生活背景调整", size = "md", isOpen = false, borderRadius = 0,
        contentPadding = { 18, 20, 16, 20 }, contentGap = 10,
        children = {
            Field("关系状态", relationshipDropdown), Field("居住状态", residenceDropdown),
            Field("照护责任", careDropdown), Field("宠物状态", petDropdown),
        },
    }
    modal:SetFooter(UI.Panel { width = "100%", flexDirection = "row", gap = 8, children = {
        SmallButton("取消", function() modal:Close() end),
        UI.Button { text = "保存调整", flexGrow = 1, height = 36, fontSize = 11,
            backgroundColor = Theme.header, textColor = Theme.textOnDark,
            borderWidth = 1, borderColor = Theme.accent, borderRadius = 0,
            onClick = function() Commit(draft); modal:Close() end },
    } })

    generatedArea = UI.Panel { width = "100%", gap = 7, visible = false, children = {
        summaryLabel,
        UI.Panel { width = "100%", flexDirection = "row", gap = 8, children = {
            SmallButton("换一组", Generate, true), SmallButton("自行调整", OpenEditor),
        } },
    } }
    randomButton = SmallButton("随机生成", Generate)
    local section = UI.Panel { width = "100%", paddingTop = 10, gap = 7,
        borderTopWidth = 1, borderTopColor = Theme.line, children = {
            Label("生活背景（可选）", { fontSize = 10, fontColor = Theme.info }),
            Label("系统将据此生成家庭与日常事件。", { fontSize = 10, fontColor = Theme.muted }),
            randomButton, generatedArea,
        } }

    local function EnsureGenerated()
        return LifeBackgroundData.Copy(current or Generate())
    end
    local function SetIdentity(value)
        identityId = value
        careDropdown:SetOptions(LifeBackgroundData.CareOptions(identityId))
        if current then
            local normalized = LifeBackgroundData.Normalize(current, identityId)
            if normalized.care ~= current.care then Commit(normalized) end
        end
    end
    return section, modal, EnsureGenerated, SetIdentity
end

return LifeBackgroundEditor
