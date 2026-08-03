local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local GameMeta = require("data.GameMeta")
local PixelIcon = require("ui.PixelIcon")

local StartPage = {}

StartPage.SceneLines = {
    "身体代理正在等待下一段生活。",
    "猫已经接受了今天。",
    "健身房还开着，至于你来不来，再说。",
    "身体代理已就位。你的灵魂稍后抵达。",
}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 10
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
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
        pointerEvents = "none",
    }
end

local function BuildScene(sceneLine)
    return UI.Panel {
        width = "100%",
        height = 230,
        minHeight = 200,
        maxHeight = 250,
        flexShrink = 0,
        overflow = "hidden",
        backgroundColor = Theme.header,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        borderRadius = 0,
        children = {
            SceneLayer("image/ui/scene/window-rainy.png"),
            SceneLayer("image/ui/scene/scene-base.png"),
            SceneLayer("image/ui/scene/equipment-default.png"),
            UI.Panel {
                position = "absolute",
                left = "62%",
                top = "62%",
                width = "18%",
                height = "24%",
                backgroundImage = "image/ui/scene/cat-fat-black.png",
                backgroundFit = "contain",
                pointerEvents = "none",
            },
            SceneLayer("image/ui/scene/character-neutral.png"),
            UI.Panel {
                position = "absolute",
                right = "2.05%",
                top = "22%",
                width = 3,
                height = 6,
                backgroundColor = Theme.accent,
                opacity = 0.72,
                pointerEvents = "none",
            },
            UI.Panel {
                position = "absolute",
                left = 0,
                right = 0,
                bottom = 0,
                height = 32,
                justifyContent = "center",
                paddingHorizontal = 9,
                backgroundColor = { 23, 54, 47, 242 },
                pointerEvents = "none",
                children = {
                    Label(sceneLine or StartPage.SceneLines[1], {
                        width = "100%",
                        fontSize = 9,
                        fontColor = Theme.textOnDark,
                        maxLines = 1,
                        pointerEvents = "none",
                    }),
                },
            },
        },
    }
end

local function FooterLink(text, onClick)
    local textLabel = Label(text, {
        fontSize = 9,
        fontColor = Theme.muted,
        textAlign = "center",
        pointerEvents = "none",
    })
    ---@type Panel|nil
    local link = nil
    link = UI.Panel {
        minWidth = 44,
        height = 32,
        paddingHorizontal = 7,
        justifyContent = "center",
        alignItems = "center",
        cursor = "pointer",
        onPointerEnter = function()
            textLabel:SetStyle({ fontColor = Theme.accentDark })
        end,
        onPointerLeave = function()
            textLabel:SetStyle({ fontColor = Theme.muted })
        end,
        onFocus = function()
            textLabel:SetStyle({ fontColor = Theme.accentDark })
        end,
        onBlur = function()
            textLabel:SetStyle({ fontColor = Theme.muted })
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
            children = {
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
            },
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

local function BuildNewGameModal(callbacks)
    local statusLabel = Label(
        "多存档位置将在下一阶段接入；当前存档没有变化。",
        {
            width = "100%",
            visible = false,
            fontSize = 9,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            wordBreak = "break-word",
        }
    )
    ---@type Modal|nil
    local modal = nil
    ---@type Button|nil
    local confirmButton = nil
    modal = UI.Modal {
        title = "开始另一段生活？",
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
        contentPadding = 16,
        contentGap = 10,
        children = {
            Label("新游戏不会自动删除现有存档，但会创建一个新的存档位置。", {
                width = "100%",
                fontSize = 11,
                lineHeight = 1.55,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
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
            if callbacks.onNewGame then
                modal:Close()
                callbacks.onNewGame()
                return
            end
            statusLabel:SetVisible(true)
            confirmButton:SetDisabled(true)
            confirmButton:SetOpacity(0.5)
            UI.MarkLayoutDirty()
        end,
    }
    modal:SetFooter(UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "flex-end",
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
    return modal
end

local function BuildLoadSaveModal(options, callbacks)
    local summary = options.saveSummary
    local cardChildren
    if options.hasSaves and summary then
        cardChildren = {
            UI.Panel {
                flexGrow = 1,
                minWidth = 0,
                gap = 4,
                pointerEvents = "none",
                children = {
                    Label(summary.name or "存档 01", {
                        fontSize = 12,
                        fontWeight = "bold",
                        pointerEvents = "none",
                    }),
                    Label(string.format(
                        "%s / %d 岁 · 第 %d 年 %02d 月",
                        summary.playerName or "本人",
                        summary.age or 29,
                        summary.year or 1,
                        summary.month or 1
                    ), {
                        fontSize = 9,
                        fontColor = Theme.muted,
                        pointerEvents = "none",
                    }),
                    Label(summary.locationName
                        and ("最近页面：" .. summary.locationName)
                        or "最近页面：本月", {
                        fontSize = 9,
                        fontColor = Theme.muted,
                        pointerEvents = "none",
                    }),
                    Label(summary.updatedText or "保存时间：当前设备存档", {
                        fontSize = 8,
                        fontColor = Theme.disabled,
                        pointerEvents = "none",
                    }),
                },
            },
            Label("→", {
                width = 18,
                flexShrink = 0,
                fontSize = 13,
                fontColor = Theme.accentDark,
                textAlign = "center",
                pointerEvents = "none",
            }),
        }
    else
        cardChildren = {
            Label("还没有可以读取的人生。", {
                width = "100%",
                fontSize = 10,
                fontColor = Theme.muted,
                textAlign = "center",
                pointerEvents = "none",
            }),
        }
    end

    ---@type Modal|nil
    local modal = nil
    ---@type Panel|nil
    local saveCard = nil
    saveCard = UI.Panel {
        width = "100%",
        minHeight = 92,
        padding = 12,
        flexDirection = "row",
        alignItems = "center",
        gap = 8,
        backgroundColor = Theme.surface,
        borderWidth = 1,
        borderColor = options.hasSaves and Theme.lineStrong or Theme.line,
        borderRadius = 0,
        opacity = options.hasSaves and 1 or 0.62,
        cursor = options.hasSaves and "pointer" or "not-allowed",
        onPointerEnter = options.hasSaves and function()
            saveCard:SetStyle({
                backgroundColor = Theme.surfaceRaised,
                borderColor = Theme.accent,
            })
        end or nil,
        onPointerLeave = options.hasSaves and function()
            saveCard:SetStyle({
                backgroundColor = Theme.surface,
                borderColor = Theme.lineStrong,
            })
        end or nil,
        onClick = options.hasSaves and function()
            modal:Close()
            if callbacks.onContinueGame then callbacks.onContinueGame() end
        end or nil,
        children = cardChildren,
    }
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
        children = {
            saveCard,
            Label("多存档列表、重命名、复制与删除将在接入真实存档逻辑时启用。", {
                width = "100%",
                fontSize = 8,
                fontColor = Theme.disabled,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
        },
    }
    modal:SetFooter(UI.Panel {
        width = "100%",
        alignItems = "flex-end",
        children = { ModalCloseButton(modal) },
    })
    return modal
end

local function BuildActionButton(config, actionRefs, SelectAction)
    local isPrimary = config.variant == "primary"
    local accentLine = UI.Panel {
        width = isPrimary and 4 or 2,
        height = "100%",
        flexShrink = 0,
        backgroundColor = Theme.accent,
        opacity = 0,
        pointerEvents = "none",
    }
    local titleLabel = Label(config.title, {
        fontSize = isPrimary and 14 or 11,
        fontWeight = "bold",
        pointerEvents = "none",
    })
    local detailLabel = Label(config.detail, {
        width = "100%",
        minWidth = 0,
        fontSize = isPrimary and 9 or 8,
        fontColor = Theme.muted,
        maxLines = 2,
        lineHeight = 1.35,
        whiteSpace = "normal",
        wordBreak = "break-word",
        pointerEvents = "none",
    })
    local arrow = PixelIcon.Chevron("right", 14, {
        color = Theme.muted,
        pointerEvents = "none",
    })
    local iconLabel = Label(config.icon, {
        width = 18,
        flexShrink = 0,
        fontSize = isPrimary and 13 or 10,
        fontColor = isPrimary and Theme.accentSoft or Theme.muted,
        textAlign = "center",
        pointerEvents = "none",
    })
    ---@type Panel|nil
    local button = nil
    local ref = {
        id = config.id,
        disabled = config.disabled == true,
        hovered = false,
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
        minHeight = isPrimary and 84 or 54,
        flexShrink = 0,
        flexDirection = "row",
        alignItems = "stretch",
        gap = 0,
        backgroundColor = isPrimary and Theme.header or Theme.background,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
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
                paddingHorizontal = isPrimary and 13 or 10,
                paddingVertical = isPrimary and 11 or 8,
                flexDirection = "row",
                alignItems = "center",
                gap = 10,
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
        local background = ref.isPrimary and Theme.header
            or ((selected or hovered) and Theme.surfaceRaised or Theme.background)
        local border = (selected or hovered) and Theme.accent
            or (ref.isPrimary and Theme.lineStrong or Theme.line)
        local primaryText = ref.isPrimary and Theme.textOnDark or Theme.text
        local secondaryText = ref.isPrimary and Theme.accentSoft or Theme.muted
        local iconColor = ref.isPrimary and Theme.accentSoft
            or ((selected or hovered) and Theme.accentDark or Theme.muted)
        ref.button:SetStyle({ backgroundColor = background, borderColor = border })
        ref.accentLine:SetStyle({
            opacity = (ref.isPrimary or selected or hovered) and 1 or 0,
        })
        ref.titleLabel:SetStyle({ fontColor = primaryText })
        ref.detailLabel:SetStyle({ fontColor = secondaryText })
        ref.iconLabel:SetStyle({ fontColor = iconColor })
        ref.arrow:SetStyle({
            opacity = ref.isPrimary and 1 or 0.65,
            translateX = hovered and 3 or (selected and 1 or 0),
        })
    end
    actionRefs[config.id] = ref
    return button
end

local function BuildDisabledContinue()
    return UI.Panel {
        width = "100%",
        minHeight = 40,
        paddingHorizontal = 8,
        paddingVertical = 4,
        justifyContent = "center",
        gap = 2,
        opacity = 0.62,
        pointerEvents = "none",
        children = {
            Label("继续游戏", {
                fontSize = 10,
                fontWeight = "bold",
                fontColor = Theme.disabled,
            }),
            Label("还没有可以继续的人生", {
                fontSize = 8,
                fontColor = Theme.disabled,
            }),
        },
    }
end

function StartPage.PickSceneLine()
    return StartPage.SceneLines[math.random(1, #StartPage.SceneLines)]
end

function StartPage.Build(options, callbacks)
    options = options or {}
    callbacks = callbacks or {}
    local actionRefs = {}
    local selectedActionId = options.selectedActionId or "NEW_GAME"
    local newGameModal = BuildNewGameModal(callbacks)
    local loadSaveModal = BuildLoadSaveModal(options, callbacks)
    local settingsModal = BuildInfoModal("设置", {
        { icon = "♪", label = "音效", value = "开" },
        { icon = "♫", label = "背景音乐音量", value = "80%" },
        { icon = "字", label = "字体大小", value = "标准" },
        { icon = "◇", label = "动画", value = "开" },
        { icon = "↓", label = "存档导入", value = "待接入" },
        { icon = "↑", label = "存档导出", value = "待接入" },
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
        }, actionRefs, SelectAction))
        table.insert(buttons, BuildActionButton({
            id = "NEW_GAME",
            title = "新游戏",
            detail = "从零开始，重新活成一种样子。",
            icon = "＋",
            variant = "secondary",
            onClick = NewGameAction,
        }, actionRefs, SelectAction))
        table.insert(buttons, BuildActionButton({
            id = "LOAD_SAVE",
            title = "读取存档",
            detail = "从已有记录中选择一个继续。",
            icon = "▣",
            variant = "secondary",
            onClick = function() loadSaveModal:Open() end,
        }, actionRefs, SelectAction))
    else
        table.insert(buttons, BuildActionButton({
            id = "NEW_GAME",
            title = "新游戏",
            detail = "从零开始，重新活成一种样子。",
            icon = "＋",
            variant = "primary",
            onClick = NewGameAction,
        }, actionRefs, SelectAction))
        table.insert(buttons, BuildDisabledContinue())
        table.insert(buttons, BuildActionButton({
            id = "LOAD_SAVE",
            title = "读取存档",
            detail = "从已有记录中选择一个继续。",
            icon = "▣",
            variant = "secondary",
            onClick = function() loadSaveModal:Open() end,
        }, actionRefs, SelectAction))
    end
    SelectAction(selectedActionId)

    return UI.Panel {
        width = "100%",
        height = "100%",
        pointerEvents = "box-none",
        backgroundColor = Theme.header,
        justifyContent = "center",
        alignItems = "center",
        children = {
            UI.SafeAreaView {
                width = "100%",
                height = "100%",
                edges = "none",
                nativeMenuInset = false,
                justifyContent = "center",
                alignItems = "center",
                padding = 6,
                children = {
                    UI.Panel {
                        width = "100%",
                        height = "100%",
                        padding = 7,
                        backgroundColor = Theme.header,
                        backgroundImage = "image/ui/frame-outer-96.png",
                        backgroundFit = "sliced",
                        backgroundSlice = { 18, 18, 18, 18 },
                        borderRadius = 0,
                        children = {
                            UI.Panel {
                                width = "100%",
                                height = "100%",
                                paddingHorizontal = 12,
                                paddingTop = 10,
                                paddingBottom = 4,
                                alignItems = "center",
                                backgroundColor = Theme.background,
                                children = {
                                    UI.Panel {
                                        width = "100%",
                                        maxWidth = 520,
                                        flexShrink = 0,
                                        gap = 6,
                                        children = {
                                            UI.Panel {
                                                width = "100%",
                                                flexDirection = "row",
                                                alignItems = "flex-start",
                                                gap = 8,
                                                children = {
                                                    UI.Panel {
                                                        flexGrow = 1,
                                                        minWidth = 0,
                                                        gap = 3,
                                                        children = {
                                                            Label(options.gameName or GameMeta.Name, {
                                                                fontSize = 22,
                                                                fontWeight = "bold",
                                                                fontColor = Theme.header,
                                                                maxLines = 1,
                                                            }),
                                                            Label(options.subtitle or GameMeta.Subtitle, {
                                                                width = "100%",
                                                                fontSize = 8,
                                                                fontColor = Theme.muted,
                                                                maxLines = 1,
                                                            }),
                                                        },
                                                    },
                                                    Label(options.version or GameMeta.Version, {
                                                        flexShrink = 0,
                                                        paddingTop = 4,
                                                        fontSize = 7,
                                                        fontColor = Theme.disabled,
                                                        textAlign = "right",
                                                    }),
                                                },
                                            },
                                            BuildScene(options.sceneLine),
                                        },
                                    },
                                    UI.Panel {
                                        width = "100%",
                                        maxWidth = 520,
                                        flexGrow = 1,
                                        minHeight = 0,
                                        paddingTop = 14,
                                        gap = 8,
                                        children = buttons,
                                    },
                                    UI.Panel {
                                        width = "100%",
                                        maxWidth = 520,
                                        height = 32,
                                        flexShrink = 0,
                                        flexDirection = "row",
                                        alignItems = "center",
                                        justifyContent = "center",
                                        gap = 1,
                                        children = {
                                            FooterLink("设置", function() settingsModal:Open() end),
                                            Label("·", {
                                                width = 8,
                                                flexShrink = 0,
                                                fontSize = 9,
                                                fontColor = Theme.disabled,
                                                textAlign = "center",
                                                pointerEvents = "none",
                                            }),
                                            FooterLink("帮助", function() helpModal:Open() end),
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
