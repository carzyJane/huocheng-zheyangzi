local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local AnnualPlanModal = require("ui.AnnualPlanModal")
local GenderSelector = require("ui.GenderSelector")
local EntryReasonPanel = require("ui.EntryReasonPanel")
local InitialBodyCard = require("ui.InitialBodyCard")
local PlanActionButton = require("ui.PlanActionButton")
local LifeBackgroundEditor = require("ui.LifeBackgroundEditor")
local RegistrationData = require("data.RegistrationData")
local GameMeta = require("data.GameMeta")

local SetupView = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 14
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function RandomButton(onClick)
    return UI.Panel {
        minHeight = 34,
        paddingHorizontal = 9,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "center",
        gap = 6,
        backgroundColor = Theme.surface,
        hoverBackgroundColor = Theme.surfaceRaised,
        pressedBackgroundColor = Theme.surfaceMuted,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        borderRadius = 0,
        onClick = onClick,
        children = {
            UI.Panel {
                width = 18,
                height = 18,
                alignItems = "center",
                justifyContent = "center",
                backgroundColor = Theme.accentSoft,
                borderWidth = 1,
                borderColor = Theme.accentDark,
                children = { Label("🎲", { fontSize = 10, textAlign = "center" }) },
            },
            Label("好麻烦，完全随机", { fontSize = 10 }),
        },
    }
end

function SetupView.Build(callbacks)
    local selectedName = ""
    local selectedGender, selectedIdentity, selectedSpecialization, selectedLifeBackground = nil, nil, nil, nil
    local selectedRareTalent, rareTalentDrawsRemaining = nil, 10
    local entryReasonIndex = 1
    local generatedProfile = nil
    local statusLabel = Label("处理状态：尚未填写姓名", { fontSize = 10, fontColor = Theme.muted })
    local submitButton = nil
    local specializationPanel = nil
    local specializationDropdown = nil
    local setupScrollView = nil
    ---@type fun(value: string, subtype: string|nil)|nil
    local setLifeBackgroundIdentity = nil
    local bodyCard, updateBodyCard, rareTalentModal, drawRareTalent = InitialBodyCard.Build(function(talent, remaining)
        selectedRareTalent = talent
        rareTalentDrawsRemaining = remaining
    end)
    local reasonPanel, setReasonContent = EntryReasonPanel.Build()

    local function UpdateValidation()
        local message
        local normalizedName = selectedName:match("^%s*(.-)%s*$")
        if normalizedName == "" then message = "处理状态：尚未填写姓名"
        elseif not selectedGender then message = "处理状态：尚未选择性别"
        elseif not selectedIdentity then message = "处理状态：尚未选择当前身份"
        elseif #(selectedIdentity.specializations or {}) > 0 and not selectedSpecialization then
            message = "处理状态：尚未选择职业细分"
        else message = "处理状态：本人档案已生成，可以制定年度计划" end
        statusLabel:SetText(message)
        local complete = normalizedName ~= "" and selectedGender and selectedIdentity
            and (#(selectedIdentity.specializations or {}) == 0 or selectedSpecialization)
        submitButton:SetDisabled(not complete)
        submitButton:SetOpacity(complete and 1 or 0.55)
    end

    local function RefreshProfile()
        if not selectedIdentity then return end
        local specializationId = selectedSpecialization and selectedSpecialization.value or nil
        generatedProfile = RegistrationData.BuildProfile(
            selectedIdentity.value, specializationId, entryReasonIndex, selectedGender, selectedLifeBackground
        )
        updateBodyCard(generatedProfile)
        setReasonContent(generatedProfile.entryReason)
    end

    local function FieldBlock(labelText, control)
        return UI.Panel { width = "100%", gap = 5, children = {
            Label(labelText, { fontSize = 9, fontColor = Theme.info }), control,
        } }
    end

    local nameField = UI.TextField {
        width = "100%",
        height = 36,
        value = "",
        placeholder = "请输入姓名",
        maxLength = 12,
        fontSize = 10,
        borderRadius = 0,
        borderColor = Theme.lineStrong,
        focusedBorderColor = Theme.accentDark,
        backgroundColor = Theme.surface,
        onChange = function(_, value)
            selectedName = value or ""
            UpdateValidation()
        end,
    }

    local genderControl, setGender = GenderSelector.Build(function(value)
        selectedGender = value
        if selectedIdentity then RefreshProfile() end
        UpdateValidation()
    end)
    local identityDropdown = UI.Dropdown {
        width = "100%", height = 36, options = RegistrationData.Identities, placeholder = "请选择当前身份",
        borderRadius = 0, triggerBgColor = Theme.surface, borderColor = Theme.lineStrong,
        onChange = function(_, value)
            selectedIdentity = RegistrationData.FindIdentity(value)
            if setLifeBackgroundIdentity then setLifeBackgroundIdentity(value, nil) end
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
        width = "100%", height = 36, options = {}, placeholder = "请选择职业细分", borderRadius = 0,
        triggerBgColor = Theme.surface, borderColor = Theme.lineStrong,
        onChange = function(_, value, option)
            selectedSpecialization = option
            if setLifeBackgroundIdentity and selectedIdentity then
                setLifeBackgroundIdentity(selectedIdentity.value, value)
            end
            RefreshProfile(); UpdateValidation()
        end,
    }
    specializationPanel = FieldBlock("职业细分", specializationDropdown)
    specializationPanel:SetVisible(false)

    local lifeBackgroundSection, lifeBackgroundModal, ensureLifeBackground, generateLifeBackground
    lifeBackgroundSection, lifeBackgroundModal, ensureLifeBackground,
        setLifeBackgroundIdentity, generateLifeBackground = LifeBackgroundEditor.Build(function(background)
            selectedLifeBackground = background
            if selectedIdentity then RefreshProfile() end
        end)

    local randomizeAll
    local identityCard = UI.Panel {
        width = "100%", padding = 14, gap = 12,
        borderWidth = 1, borderColor = Theme.lineStrong, backgroundColor = Theme.surface,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 10,
                children = {
                    Label("01 身份登记", { flexGrow = 1, fontSize = 12, fontColor = Theme.info }),
                    RandomButton(function() randomizeAll() end),
                },
            },
            FieldBlock("姓名", nameField),
            FieldBlock("性别", genderControl),
            FieldBlock("当前身份", identityDropdown),
            specializationPanel,
            lifeBackgroundSection,
        },
    }

    local annualPlanModal = AnnualPlanModal.Build(function(commitment)
        if not generatedProfile then return end
        local lifeBackground = selectedLifeBackground or ensureLifeBackground()
        callbacks.onCreateGame("JUST_TRY", commitment.id, commitment.hiddenWeeklyTargetRange, {
            playerName = selectedName:match("^%s*(.-)%s*$"),
            gender = selectedGender,
            identityId = selectedIdentity.value,
            identityLabel = selectedIdentity.label,
            specializationId = selectedSpecialization and selectedSpecialization.value or nil,
            specializationLabel = selectedSpecialization and selectedSpecialization.label or nil,
            bodyProfile = generatedProfile,
            entryReason = generatedProfile.entryReason,
            lifeBackground = lifeBackground,
            rareTalent = selectedRareTalent,
            rareTalentDrawsRemaining = rareTalentDrawsRemaining,
        })
    end)

    submitButton = PlanActionButton.Build("开始制定今年健身计划  →", function()
        if generatedProfile then
            selectedLifeBackground = selectedLifeBackground or ensureLifeBackground()
            RefreshProfile()
            annualPlanModal:Open()
        end
    end, true)

    local actionPanel = UI.Panel {
        width = "100%",
        paddingTop = 4,
        gap = 9,
        children = { statusLabel, submitButton },
    }

    local content = UI.Panel { width = "100%", paddingHorizontal = 16, paddingVertical = 16, gap = 26,
        backgroundColor = Theme.surface, borderRadius = 0,
        children = {
            UI.Panel {
                width = "100%", gap = 7,
                children = {
                    Label(GameMeta.Name, { fontSize = 24, fontWeight = "bold" }),
                    Label(GameMeta.Description, {
                        width = "100%", fontSize = 11, fontColor = Theme.muted, whiteSpace = "normal",
                    }),
                },
            },
            identityCard,
            bodyCard,
            reasonPanel,
            actionPanel,
        } }

    randomizeAll = function()
        nameField:SetValue(RegistrationData.RandomName())
        local gender = RegistrationData.Genders[math.random(1, #RegistrationData.Genders)]
        local identity = RegistrationData.Identities[math.random(1, #RegistrationData.Identities)]
        setGender(gender.value)
        identityDropdown:SetValue(identity.value)

        local specializations = identity.specializations or {}
        if #specializations > 0 then
            local specialization = specializations[math.random(1, #specializations)]
            specializationDropdown:SetValue(specialization.value)
        end

        entryReasonIndex = math.random(1, 2)
        generateLifeBackground()
        drawRareTalent()
        RefreshProfile()
        UpdateValidation()
        UI.Layout()
        setupScrollView:UpdateContentSize()
        setupScrollView:ScrollToBottom()
    end

    setupScrollView = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0,
        scrollY = true,
        showScrollbar = false,
        backgroundColor = Theme.surface,
        children = { content },
    }

    return UI.Panel {
        width = "100%", height = "100%",
        backgroundColor = Theme.backgroundSecondary,
        children = {
            UI.SafeAreaView {
                width = "100%", height = "100%",
                nativeMenuInset = true,
                padding = 6,
                children = {
                    UI.Panel {
                        width = "100%", height = "100%",
                        padding = 7,
                        flexDirection = "column",
                        backgroundColor = Theme.header,
                        backgroundImage = "image/ui/frame-outer-96.png",
                        backgroundFit = "sliced",
                        backgroundSlice = { 18, 18, 18, 18 },
                        borderRadius = 0,
                        children = { setupScrollView },
                    },
                },
            },
            annualPlanModal,
            lifeBackgroundModal,
            rareTalentModal,
        },
    }
end

return SetupView
