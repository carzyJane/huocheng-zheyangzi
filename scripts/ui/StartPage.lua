local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local GameMeta = require("data.GameMeta")

local StartPage = {}

local START_COLORS = {
    page = { 220, 229, 220, 255 },
    panel = { 232, 238, 231, 255 },
    green900 = { 13, 49, 42, 255 },
    green800 = { 18, 61, 52, 255 },
    green700 = { 40, 83, 71, 255 },
    green500 = { 113, 139, 126, 255 },
    green300 = { 174, 191, 180, 255 },
    textPrimary = { 23, 58, 50, 255 },
    textSecondary = { 102, 125, 114, 255 },
    textDisabled = { 168, 180, 173, 255 },
    accent = { 201, 145, 49, 255 },
    accentMuted = { 170, 128, 55, 255 },
    borderStrong = { 23, 60, 51, 255 },
    borderNormal = { 120, 146, 134, 255 },
    textOnPrimary = { 240, 242, 233, 255 },
    primaryDetail = { 216, 211, 183, 255 },
    captionText = { 237, 242, 234, 255 },
    primaryHover = { 23, 72, 61, 255 },
    primaryHoverBorder = { 213, 160, 67, 255 },
    secondaryHover = { 18, 61, 52, 9 },
}

StartPage.SceneLines = {
    "身体代理正在等待下一段生活。",
    "身体代理已提前到岗。",
    "猫已经接受了今天。",
    "健身房还开着，至于你来不来，再说。",
    "身体代理已就位。你的灵魂稍后抵达。",
}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or START_COLORS.textPrimary
    props.fontSize = props.fontSize or 10
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function BuildScene(sceneLine, layout)
    return UI.Panel {
        width = "100%",
        height = "100%",
        minHeight = 0,
        justifyContent = "center",
        alignItems = "center",
        overflow = "hidden",
        backgroundColor = START_COLORS.page,
        borderWidth = 0,
        borderRadius = 0,
        children = {
            UI.Panel {
                position = "absolute",
                left = 0,
                right = 0,
                top = 0,
                bottom = 0,
                backgroundImage = "image/ui/start-page-cover.png",
                backgroundFit = "cover",
                pointerEvents = "none",
            },
            UI.Panel {
                position = "absolute",
                left = 0,
                right = 0,
                bottom = 0,
                height = layout.captionOverlayHeight,
                justifyContent = "flex-end",
                paddingHorizontal = 13,
                paddingBottom = 10,
                backgroundGradient = {
                    type = "linear",
                    direction = "to-bottom",
                    from = { 13, 49, 42, 0 },
                    to = { 13, 49, 42, 242 },
                },
                pointerEvents = "none",
                children = {
                    Label(sceneLine or StartPage.SceneLines[1], {
                        width = "100%",
                        fontSize = layout.captionFont,
                        lineHeight = 1.45,
                        fontColor = START_COLORS.captionText,
                        maxLines = 1,
                        whiteSpace = "nowrap",
                        pointerEvents = "none",
                    }),
                },
            },
        },
    }
end

local function FooterLink(text, onClick, layout)
    local textLabel = Label(text, {
        fontSize = layout.footerFont,
        fontColor = START_COLORS.textSecondary,
        textAlign = "center",
        pointerEvents = "none",
    })
    local hovered = false
    local focused = false
    local function Refresh()
        local active = hovered or focused
        textLabel:SetStyle({
            fontColor = active and START_COLORS.textPrimary or START_COLORS.textSecondary,
            textDecoration = active and "underline" or "none",
        })
    end
    ---@type Panel|nil
    local link = nil
    link = UI.Panel {
        minWidth = 44,
        height = 44,
        paddingHorizontal = 6,
        justifyContent = "center",
        alignItems = "center",
        cursor = "pointer",
        onPointerEnter = function()
            hovered = true
            Refresh()
        end,
        onPointerLeave = function()
            hovered = false
            Refresh()
        end,
        onFocus = function()
            focused = true
            Refresh()
        end,
        onBlur = function()
            focused = false
            Refresh()
        end,
        onClick = onClick,
        children = { textLabel },
    }
    link.focusable = true
    function link:OnKeyDown(key)
        if key == KEY_RETURN or key == KEY_SPACE then onClick() end
    end
    return link
end

local function ModalCloseButton(modal)
    return UI.Button {
        text = "关闭",
        width = 88,
        height = 34,
        fontSize = 10,
        backgroundColor = Theme.surface,
        hoverBackgroundColor = Theme.surfaceRaised,
        pressedBackgroundColor = Theme.surfaceMuted,
        textColor = Theme.text,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        borderRadius = 0,
        onClick = function() modal:Close() end,
    }
end

local function BuildInfoModal(title, rows)
    local children = {}
    for _, row in ipairs(rows) do
        local rowChildren
        if row.buildContent then
            rowChildren = row.buildContent()
        else
            rowChildren = {
                Label(row.icon or "◇", {
                    width = 18,
                    flexShrink = 0,
                    fontSize = 10,
                    fontColor = Theme.accentDark,
                    textAlign = "center",
                }),
                Label(row.label, {
                    flexGrow = 1,
                    minWidth = 0,
                    fontSize = 10,
                    whiteSpace = "normal",
                    wordBreak = "break-word",
                }),
                row.value and Label(row.value, {
                    flexShrink = 0,
                    fontSize = 9,
                    fontColor = Theme.muted,
                    textAlign = "right",
                }) or nil,
            }
        end
        table.insert(children, UI.Panel {
            width = "100%",
            minHeight = 38,
            paddingHorizontal = 10,
            paddingVertical = 8,
            flexDirection = "row",
            alignItems = "center",
            gap = 8,
            backgroundColor = Theme.surface,
            borderWidth = 1,
            borderColor = Theme.line,
            borderRadius = 0,
            cursor = row.onClick and "pointer" or "default",
            onClick = row.onClick,
            children = rowChildren,
        })
    end

    local modal = UI.Modal {
        title = title,
        size = "sm",
        isOpen = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        borderRadius = 0,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        headerBgColor = Theme.backgroundSecondary,
        headerStripeColor = Theme.accent,
        headerStripeHeight = 2,
        titleTextColor = Theme.text,
        contentPadding = 14,
        contentGap = 6,
        children = children,
    }
    modal:SetFooter(UI.Panel {
        width = "100%",
        alignItems = "flex-end",
        children = { ModalCloseButton(modal) },
    })
    return modal
end

local function BuildNewGameModal(options, callbacks)
    local summaries = options.saveSummaries or {}
    local slotCount = options.saveSlotCount or 3
    local selectedSlot = nil
    for _, summary in ipairs(summaries) do
        if not summary.occupied then selectedSlot = summary.id break end
    end
    selectedSlot = selectedSlot or options.activeSaveSlot or 1
    local statusLabel = Label("", {
        width = "100%", fontSize = 9, fontColor = Theme.muted,
        whiteSpace = "normal", wordBreak = "break-word",
    })
    ---@type Modal|nil
    local modal = nil
    ---@type Button|nil
    local confirmButton = nil
    local slotButtons = {}
    local function SummaryText(summary)
        if not summary or not summary.occupied then return "空档位" end
        return string.format("%s · 第 %d 年 %02d 月",
            summary.playerName or "本人", summary.year or 1, summary.month or 1)
    end
    local function RefreshSelection()
        local selectedSummary = summaries[selectedSlot] or { id = selectedSlot, occupied = false }
        for slotId, button in pairs(slotButtons) do
            local selected = slotId == selectedSlot
            button:SetStyle({
                backgroundColor = selected and Theme.surfaceRaised or Theme.surface,
                borderColor = selected and Theme.accent or Theme.line,
            })
        end
        if selectedSummary.occupied then
            statusLabel:SetText("该档位已有记录。继续会覆盖此档位，其他档位不受影响。")
            statusLabel:SetStyle({ fontColor = Theme.accentDark })
            if confirmButton then confirmButton:SetText("覆盖并开始") end
        else
            statusLabel:SetText("将创建到空档位，现有存档不会被修改。")
            statusLabel:SetStyle({ fontColor = Theme.muted })
            if confirmButton then confirmButton:SetText("开始新游戏") end
        end
    end
    local slotChildren = {}
    for slotId = 1, slotCount do
        local currentSlotId = slotId
        local summary = summaries[currentSlotId] or { id = currentSlotId, occupied = false }
        local button = UI.Button {
            text = string.format("存档 %02d　%s", currentSlotId, SummaryText(summary)),
            width = "100%", height = 42, fontSize = 10,
            textAlign = "left", paddingHorizontal = 10,
            backgroundColor = Theme.surface,
            hoverBackgroundColor = Theme.surfaceRaised,
            pressedBackgroundColor = Theme.surfaceMuted,
            textColor = Theme.text,
            borderWidth = 1, borderColor = Theme.line, borderRadius = 0,
            onClick = function()
                selectedSlot = currentSlotId
                RefreshSelection()
            end,
        }
        slotButtons[currentSlotId] = button
        table.insert(slotChildren, button)
    end
    modal = UI.Modal {
        title = "开始另一段生活？",
        size = "sm",
        isOpen = false,
        -- On some mobile aspect ratios the Modal footer's visual position and
        -- hit-test subtree diverge. A tap on the action button can otherwise be
        -- treated as an overlay tap and only dismiss the dialog.
        closeOnOverlay = false,
        closeOnEscape = true,
        showCloseButton = true,
        borderRadius = 0,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        headerBgColor = Theme.backgroundSecondary,
        headerStripeColor = Theme.accent,
        headerStripeHeight = 2,
        titleTextColor = Theme.text,
        contentPadding = 16,
        contentGap = 10,
        children = {
            Label("选择新人生要写入的档位。默认优先使用空档位。", {
                width = "100%",
                fontSize = 11,
                lineHeight = 1.55,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
            UI.Panel { width = "100%", gap = 6, children = slotChildren },
            statusLabel,
        },
    }
    confirmButton = UI.Button {
        text = "开始新游戏",
        width = 112,
        height = 36,
        fontSize = 10,
        backgroundColor = Theme.header,
        hoverBackgroundColor = Theme.headerSecondary,
        pressedBackgroundColor = Theme.lineStrong,
        textColor = Theme.textOnDark,
        borderWidth = 1,
        borderColor = Theme.accent,
        borderRadius = 0,
        onClick = function()
            if not callbacks.onNewGame then
                statusLabel:SetText("无法开始新游戏，请关闭弹窗后重试。")
                return
            end

            -- Close the overlay before the callback replaces the title-page root.
            -- Destroying this button/modal from inside its own pointer callback leaves
            -- mobile pointer-up dispatch working on an already-destroyed widget tree.
            local requestedSlot = selectedSlot
            print(string.format("[StartPage] new game confirmed for slot %02d", requestedSlot))
            modal:Close()
            if callbacks.onNewGame(requestedSlot) == false then
                print(string.format("[StartPage] new game rejected for slot %02d", requestedSlot))
                statusLabel:SetText("无法使用该档位，请重试或选择其他档位。")
                modal:Open()
            end
        end,
    }
    -- Keep destructive actions in the normal content subtree. Modal's special
    -- footer hit-test path is unreliable on some high-DPI mobile layouts.
    modal:AddContent(UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "flex-end",
        paddingTop = 8,
        gap = 8,
        children = {
            UI.Button {
                text = "取消",
                width = 78,
                height = 36,
                fontSize = 10,
                backgroundColor = Theme.surface,
                hoverBackgroundColor = Theme.surfaceRaised,
                pressedBackgroundColor = Theme.surfaceMuted,
                textColor = Theme.text,
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                borderRadius = 0,
                onClick = function() modal:Close() end,
            },
            confirmButton,
        },
    })
    RefreshSelection()
    return modal
end

local function BuildLoadSaveModal(options, callbacks)
    local summaries = options.saveSummaries or {}
    local slotCount = options.saveSlotCount or 3
    ---@type Modal|nil
    local modal = nil
    local cards = {}
    for slotId = 1, slotCount do
        local currentSlotId = slotId
        local summary = summaries[currentSlotId] or { id = currentSlotId, occupied = false }
        local occupied = summary.occupied == true
        table.insert(cards, UI.Button {
            width = "100%", height = "auto", minHeight = occupied and 78 or 48,
            padding = 10, alignItems = "stretch", gap = 3,
            backgroundColor = Theme.surface,
            hoverBackgroundColor = occupied and Theme.surfaceRaised or Theme.surface,
            pressedBackgroundColor = Theme.surfaceMuted,
            borderWidth = 1,
            borderColor = occupied and Theme.lineStrong or Theme.line,
            borderRadius = 0,
            disabled = not occupied,
            opacity = occupied and 1 or 0.62,
            onClick = occupied and function()
                if callbacks.onLoadSave and callbacks.onLoadSave(currentSlotId) ~= false then
                    modal:Close()
                end
            end or nil,
            children = occupied and {
                Label(summary.name or string.format("存档 %02d", currentSlotId), {
                    width = "100%", fontSize = 11, fontWeight = "bold",
                }),
                Label(string.format("%s / 已生活 %s · 第 %d 年 %02d 月",
                    summary.playerName or "本人", summary.survivalText or "1月",
                    summary.year or 1, summary.month or 1), {
                    width = "100%", fontSize = 9, fontColor = Theme.muted,
                }),
                Label(summary.updatedText or "保存时间：未记录", {
                    width = "100%", fontSize = 8, fontColor = Theme.disabled,
                }),
            } or {
                Label(string.format("存档 %02d　空档位", currentSlotId), {
                    width = "100%", fontSize = 10, fontColor = Theme.muted,
                }),
            },
        })
    end
    modal = UI.Modal {
        title = "读取存档",
        size = "sm",
        isOpen = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        borderRadius = 0,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        headerBgColor = Theme.backgroundSecondary,
        headerStripeColor = Theme.accent,
        headerStripeHeight = 2,
        titleTextColor = Theme.text,
        contentPadding = 14,
        contentGap = 8,
        children = cards,
    }
    modal:SetFooter(UI.Panel {
        width = "100%",
        alignItems = "flex-end",
        children = { ModalCloseButton(modal) },
    })
    return modal
end

local function BuildActionButton(config, actionRefs, SelectAction, layout)
    local isPrimary = config.variant == "primary"
    local accentLine = UI.Panel {
        width = isPrimary and 4 or 0,
        height = "100%",
        flexShrink = 0,
        backgroundColor = START_COLORS.accent,
        opacity = 0,
        pointerEvents = "none",
    }
    local titleLabel = Label(config.title, {
        fontSize = isPrimary and layout.primaryTitleFont or layout.secondaryTitleFont,
        fontWeight = "normal",
        lineHeight = 1.25,
        pointerEvents = "none",
    })
    local detailLabel = Label(config.detail, {
        width = "100%",
        minWidth = 0,
        fontSize = isPrimary and layout.primaryBodyFont or layout.secondaryBodyFont,
        fontColor = START_COLORS.textSecondary,
        maxLines = 1,
        lineHeight = 1.45,
        whiteSpace = "nowrap",
        pointerEvents = "none",
    })
    local arrow = Label("→", {
        width = isPrimary and 22 or 20,
        flexShrink = 0,
        fontSize = isPrimary and layout.primaryArrowFont or layout.secondaryArrowFont,
        fontColor = START_COLORS.green500,
        textAlign = "center",
        pointerEvents = "none",
    })
    local iconLabel = Label(config.icon, {
        width = isPrimary and layout.primaryIconWidth or 28,
        flexShrink = 0,
        fontSize = isPrimary and layout.primaryIconFont or layout.secondaryIconFont,
        fontColor = isPrimary and { 240, 213, 148, 255 } or START_COLORS.textSecondary,
        textAlign = "center",
        pointerEvents = "none",
    })
    ---@type Panel|nil
    local button = nil
    local ref = {
        id = config.id,
        disabled = config.disabled == true,
        hovered = false,
        pressed = false,
        selected = false,
        accentLine = accentLine,
        titleLabel = titleLabel,
        detailLabel = detailLabel,
        arrow = arrow,
        iconLabel = iconLabel,
        isPrimary = isPrimary,
    }

    local function Activate()
        if ref.disabled then return end
        SelectAction(config.id)
        if config.onClick then config.onClick() end
    end

    button = UI.Panel {
        width = "100%",
        minHeight = isPrimary and layout.primaryHeight
            or (config.compact and layout.compactSecondaryHeight or layout.secondaryHeight),
        flexShrink = 0,
        flexDirection = "row",
        alignItems = "stretch",
        gap = 0,
        backgroundColor = isPrimary and START_COLORS.green800 or { 0, 0, 0, 0 },
        borderWidth = 0,
        borderRadius = 0,
        opacity = ref.disabled and 0.5 or 1,
        cursor = ref.disabled and "not-allowed" or "pointer",
        transition = "all 0.12s easeOut",
        onPointerEnter = ref.disabled and nil or function()
            ref.hovered = true
            ref.Refresh()
        end,
        onPointerLeave = ref.disabled and nil or function()
            ref.hovered = false
            ref.pressed = false
            ref.Refresh()
        end,
        onPointerDown = ref.disabled and nil or function()
            ref.pressed = true
            ref.Refresh()
        end,
        onPointerUp = ref.disabled and nil or function()
            ref.pressed = false
            ref.Refresh()
        end,
        onPointerCancel = ref.disabled and nil or function()
            ref.pressed = false
            ref.Refresh()
        end,
        onFocus = ref.disabled and nil or function()
            SelectAction(config.id)
        end,
        onClick = ref.disabled and nil or Activate,
        children = {
            accentLine,
            UI.Panel {
                flexGrow = 1,
                minWidth = 0,
                paddingHorizontal = isPrimary and layout.primaryPaddingX or 14,
                paddingVertical = isPrimary and 16 or 10,
                flexDirection = "row",
                alignItems = "center",
                gap = isPrimary and 14 or 10,
                pointerEvents = "none",
                children = {
                    iconLabel,
                    UI.Panel {
                        flexGrow = 1,
                        minWidth = 0,
                        justifyContent = "center",
                        gap = 4,
                        pointerEvents = "none",
                        children = { titleLabel, detailLabel },
                    },
                    arrow,
                },
            },
        },
    }
    button.focusable = not ref.disabled
    function button:OnKeyDown(key)
        if not ref.disabled and (key == KEY_RETURN or key == KEY_SPACE) then Activate() end
    end
    ref.button = button
    function ref.Refresh()
        local selected = ref.selected and not ref.disabled
        local hovered = ref.hovered and not ref.disabled
        local active = selected or hovered
        local background = ref.isPrimary
            and (hovered and START_COLORS.primaryHover or START_COLORS.green800)
            or (active and START_COLORS.secondaryHover or { 0, 0, 0, 0 })
        local primaryText = ref.isPrimary and START_COLORS.textOnPrimary
            or START_COLORS.textPrimary
        local secondaryText = ref.isPrimary and START_COLORS.primaryDetail
            or START_COLORS.textSecondary
        local iconColor = ref.isPrimary and { 240, 213, 148, 255 }
            or (active and START_COLORS.accentMuted or START_COLORS.textSecondary)
        ref.button:SetStyle({
            backgroundColor = background,
            translateY = ref.pressed and 1 or 0,
        })
        ref.accentLine:SetStyle({
            opacity = ref.isPrimary and 1 or 0,
        })
        ref.titleLabel:SetStyle({ fontColor = primaryText })
        ref.detailLabel:SetStyle({ fontColor = secondaryText })
        ref.iconLabel:SetStyle({ fontColor = iconColor })
        ref.arrow:SetStyle({
            fontColor = active and START_COLORS.accent or START_COLORS.green500,
            translateX = active and 3 or 0,
        })
    end
    actionRefs[config.id] = ref
    return button
end

local function BuildDisabledContinue(layout)
    return UI.Panel {
        width = "100%",
        height = layout.disabledHeight,
        flexShrink = 0,
        flexDirection = "row",
        alignItems = "stretch",
        opacity = 0.45,
        pointerEvents = "none",
        children = {
            UI.Panel {
                flexGrow = 1,
                minWidth = 0,
                paddingHorizontal = 10,
                paddingVertical = 8,
                flexDirection = "row",
                alignItems = "center",
                gap = 10,
                children = {
                    Label("▶", {
                        width = 28,
                        flexShrink = 0,
                        fontSize = layout.disabledIconFont,
                        fontColor = START_COLORS.textDisabled,
                        textAlign = "center",
                    }),
                    UI.Panel {
                        flexGrow = 1,
                        minWidth = 0,
                        justifyContent = "center",
                        gap = 3,
                        children = {
                            Label("继续游戏", {
                                fontSize = layout.disabledTitleFont,
                                lineHeight = 1.2,
                                fontColor = START_COLORS.textDisabled,
                            }),
                            Label("还没有可以继续的人生", {
                                fontSize = layout.disabledBodyFont,
                                fontColor = START_COLORS.textDisabled,
                            }),
                        },
                    },
                },
            },
        },
    }
end

local function MenuDivider()
    return UI.Panel {
        width = "100%",
        height = 1,
        flexShrink = 0,
        backgroundColor = START_COLORS.green300,
        opacity = 0.78,
        pointerEvents = "none",
    }
end

function StartPage.PickSceneLine()
    return StartPage.SceneLines[math.random(1, #StartPage.SceneLines)]
end

function StartPage.Build(options, callbacks)
    options = options or {}
    callbacks = callbacks or {}
    local viewportWidth = UI.GetWidth() or 600
    if viewportWidth <= 0 then viewportWidth = 600 end
    local isSmall = viewportWidth < 430
    local layout = {
        pagePaddingX = isSmall and 3 or 13,
        pagePaddingTop = isSmall and 14 or 15,
        pagePaddingBottom = isSmall and 12 or 15,
        contentMaxWidth = 548,
        headerHeight = isSmall and 72 or 82,
        titleFont = isSmall and 26.25 or 31.5,
        subtitleFont = isSmall and 9.75 or 10.5,
        versionFont = 7.5,
        captionOverlayHeight = isSmall and 48 or 52,
        captionFont = isSmall and 9 or 9.75,
        primaryHeight = 86,
        secondaryHeight = isSmall and 68 or 70,
        compactSecondaryHeight = isSmall and 68 or 70,
        disabledHeight = isSmall and 68 or 70,
        primaryTitleFont = isSmall and 16 or 17.25,
        primaryBodyFont = isSmall and 9.75 or 10.5,
        secondaryTitleFont = isSmall and 12.75 or 13.5,
        secondaryBodyFont = isSmall and 8.5 or 9,
        disabledTitleFont = isSmall and 11.5 or 12.75,
        disabledBodyFont = isSmall and 8.5 or 9,
        disabledIconFont = isSmall and 9.5 or 10.5,
        primaryIconWidth = isSmall and 34 or 42,
        primaryIconFont = isSmall and 17 or 18.75,
        secondaryIconFont = isSmall and 11.5 or 13.5,
        primaryArrowFont = isSmall and 20 or 22.5,
        secondaryArrowFont = isSmall and 18 or 18.75,
        primaryPaddingX = isSmall and 14 or 18,
        footerFont = isSmall and 9 or 9.75,
    }
    local actionRefs = {}
    local selectedActionId = options.selectedActionId
        or (options.hasSaves and "CONTINUE_GAME" or "NEW_GAME")
    local newGameModal = BuildNewGameModal(options, callbacks)
    local loadSaveModal = BuildLoadSaveModal(options, callbacks)
    local musicPercent = math.floor(math.max(0, math.min(100, options.musicVolume or 65)) + 0.5)
    local soundEnabled = options.soundEnabled ~= false
    local soundValueLabel = Label(soundEnabled and "开" or "关", {
        flexShrink = 0, fontSize = 9, fontColor = Theme.muted, textAlign = "right",
    })
    local settingsModal = BuildInfoModal("设置", {
        {
            icon = "♪", label = "音效",
            buildContent = function()
                return {
                    Label("♪", {
                        width = 18, flexShrink = 0, fontSize = 10,
                        fontColor = Theme.accentDark, textAlign = "center",
                    }),
                    Label("音效", { flexGrow = 1, minWidth = 0, fontSize = 10 }),
                    soundValueLabel,
                }
            end,
            onClick = function()
                soundEnabled = not soundEnabled
                soundValueLabel:SetText(soundEnabled and "开" or "关")
                if callbacks.onSoundEnabledChange then
                    callbacks.onSoundEnabledChange(soundEnabled)
                end
            end,
        },
        {
            buildContent = function()
                local valueLabel = Label(tostring(musicPercent) .. "%", {
                    width = 34,
                    flexShrink = 0,
                    fontSize = 9,
                    fontColor = Theme.muted,
                    textAlign = "right",
                })
                return {
                    Label("♫", {
                        width = 18, flexShrink = 0, fontSize = 10,
                        fontColor = Theme.accentDark, textAlign = "center",
                    }),
                    UI.Panel {
                        flexGrow = 1,
                        minWidth = 0,
                        gap = 7,
                        children = {
                            Label("背景音乐音量", { width = "100%", fontSize = 10 }),
                            UI.Slider {
                                width = "100%",
                                value = musicPercent,
                                min = 0,
                                max = 100,
                                step = 1,
                                onChange = function(_, value)
                                    musicPercent = math.floor(value + 0.5)
                                    valueLabel:SetText(tostring(musicPercent) .. "%")
                                    if callbacks.onMusicVolumeChange then
                                        callbacks.onMusicVolumeChange(musicPercent)
                                    end
                                end,
                            },
                        },
                    },
                    valueLabel,
                }
            end,
        },
        options.hasSaves and {
            icon = "↺", label = "重新查看新手引导", value = "从第一步开始",
            onClick = callbacks.onReplayMainPageTutorial,
        } or nil,
    })
    local helpModal = BuildInfoModal("帮助", {
        { icon = "01", label = "基础操作" },
        { icon = "02", label = "身体代理说明" },
        { icon = "03", label = "健康、精力、压力说明" },
        { icon = "04", label = "存档说明" },
    })

    local function SelectAction(actionId)
        selectedActionId = actionId
        for id, ref in pairs(actionRefs) do
            ref.selected = id == selectedActionId
            ref.Refresh()
        end
        if callbacks.onSelectAction then callbacks.onSelectAction(actionId) end
    end

    local function NewGameAction()
        if options.hasSaves then
            newGameModal:Open()
        elseif callbacks.onNewGame then
            callbacks.onNewGame()
        end
    end

    local buttons = {}
    if options.hasSaves then
        table.insert(buttons, BuildActionButton({
            id = "CONTINUE_GAME",
            title = "继续游戏",
            detail = options.continueSummary or "回到最近一次离开的生活。",
            icon = "▶",
            variant = "primary",
            onClick = callbacks.onContinueGame,
        }, actionRefs, SelectAction, layout))
        table.insert(buttons, BuildActionButton({
            id = "NEW_GAME",
            title = "新游戏",
            detail = "开始另一段生活。",
            icon = "＋",
            variant = "secondary",
            compact = true,
            onClick = NewGameAction,
        }, actionRefs, SelectAction, layout))
        table.insert(buttons, BuildActionButton({
            id = "LOAD_SAVE",
            title = "读取存档",
            detail = "从已有记录中选择一个继续。",
            icon = "▣",
            variant = "secondary",
            onClick = function() loadSaveModal:Open() end,
        }, actionRefs, SelectAction, layout))
    else
        table.insert(buttons, BuildActionButton({
            id = "NEW_GAME",
            title = "新游戏",
            detail = "从零开始，重新活成一种样子。",
            icon = "＋",
            variant = "primary",
            onClick = NewGameAction,
        }, actionRefs, SelectAction, layout))
        table.insert(buttons, BuildDisabledContinue(layout))
        table.insert(buttons, BuildActionButton({
            id = "LOAD_SAVE",
            title = "读取存档",
            detail = "从已有记录中选择一个继续。",
            icon = "▣",
            variant = "secondary",
            onClick = function() loadSaveModal:Open() end,
        }, actionRefs, SelectAction, layout))
    end
    SelectAction(selectedActionId)
    if options.openLoadSave then loadSaveModal:Open() end

    local menuChildren = {}
    for index, button in ipairs(buttons) do
        if index > 1 then table.insert(menuChildren, MenuDivider()) end
        table.insert(menuChildren, button)
    end

    return UI.Panel {
        width = "100%",
        height = "100%",
        pointerEvents = "box-none",
        backgroundColor = START_COLORS.green900,
        justifyContent = "center",
        alignItems = "center",
        children = {
            UI.SafeAreaView {
                width = "100%",
                height = "100%",
                edges = { "top" },
                nativeMenuInset = true,
                justifyContent = "center",
                alignItems = "center",
                padding = 6,
                children = {
                    UI.Panel {
                        width = "100%",
                        height = "100%",
                        padding = 7,
                        backgroundColor = START_COLORS.green900,
                        backgroundImage = "image/ui/frame-outer-96.png",
                        backgroundFit = "sliced",
                        backgroundSlice = { 18, 18, 18, 18 },
                        borderRadius = 0,
                        children = {
                            UI.Panel {
                                width = "100%",
                                height = "100%",
                                paddingHorizontal = layout.pagePaddingX,
                                paddingTop = layout.pagePaddingTop,
                                paddingBottom = layout.pagePaddingBottom,
                                alignItems = "center",
                                backgroundColor = START_COLORS.page,
                                children = {
                                    UI.Panel {
                                        width = "100%",
                                        maxWidth = layout.contentMaxWidth,
                                        flexShrink = 0,
                                        children = {
                                            UI.Panel {
                                                width = "100%",
                                                minHeight = layout.headerHeight,
                                                flexShrink = 0,
                                                position = "relative",
                                                paddingTop = 2,
                                                children = {
                                                    UI.Panel {
                                                        width = "100%",
                                                        paddingRight = 82,
                                                        gap = 7,
                                                        children = {
                                                            Label(options.gameName or GameMeta.Name, {
                                                                width = "100%",
                                                                fontSize = layout.titleFont,
                                                                fontWeight = "normal",
                                                                lineHeight = 1.1,
                                                                letterSpacing = -0.75,
                                                                fontColor = START_COLORS.textPrimary,
                                                                maxLines = 1,
                                                            }),
                                                            Label(options.subtitle or GameMeta.Subtitle, {
                                                                width = "100%",
                                                                fontSize = layout.subtitleFont,
                                                                fontColor = START_COLORS.textSecondary,
                                                                maxLines = 1,
                                                            }),
                                                        },
                                                    },
                                                    Label(options.version or GameMeta.Version, {
                                                        position = "absolute",
                                                        right = 0,
                                                        top = 6,
                                                        flexShrink = 0,
                                                        fontSize = layout.versionFont,
                                                        letterSpacing = 0.5,
                                                        fontColor = START_COLORS.textSecondary,
                                                        textAlign = "right",
                                                    }),
                                                },
                                            },
                                        },
                                    },
                                    UI.Panel {
                                        width = "100%",
                                        maxWidth = layout.contentMaxWidth,
                                        flexGrow = 1,
                                        flexBasis = 0,
                                        minHeight = 0,
                                        paddingVertical = 8,
                                        children = { BuildScene(options.sceneLine, layout) },
                                    },
                                    UI.Panel {
                                        width = "100%",
                                        maxWidth = layout.contentMaxWidth,
                                        flexShrink = 0,
                                        children = {
                                            UI.Panel {
                                                width = "100%",
                                                flexShrink = 0,
                                                overflow = "hidden",
                                                backgroundColor = START_COLORS.panel,
                                                borderWidth = 1,
                                                borderColor = START_COLORS.borderStrong,
                                                children = menuChildren,
                                            },
                                        },
                                    },
                                    UI.Panel {
                                        width = "100%",
                                        maxWidth = layout.contentMaxWidth,
                                        height = 42,
                                        flexShrink = 0,
                                        flexDirection = "row",
                                        alignItems = "center",
                                        justifyContent = "center",
                                        gap = 12,
                                        children = {
                                            FooterLink("设置", function() settingsModal:Open() end, layout),
                                            Label("·", {
                                                width = 8,
                                                flexShrink = 0,
                                                fontSize = layout.footerFont,
                                                fontColor = START_COLORS.green300,
                                                textAlign = "center",
                                                pointerEvents = "none",
                                            }),
                                            FooterLink("帮助", function() helpModal:Open() end, layout),
                                        },
                                    },
                                },
                            },
                        },
                    },
                },
            },
            newGameModal,
            loadSaveModal,
            settingsModal,
            helpModal,
        },
    }
end

return StartPage
