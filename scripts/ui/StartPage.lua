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

local function StaticIcon(symbol)
    return UI.Panel {
        width = 34,
        height = 34,
        flexShrink = 0,
        justifyContent = "center",
        alignItems = "center",
        backgroundColor = Theme.background,
        borderWidth = 1,
        borderColor = Theme.line,
        borderRadius = 0,
        pointerEvents = "none",
        children = {
            Label(symbol, {
                fontSize = 15,
                fontColor = Theme.header,
                textAlign = "center",
                pointerEvents = "none",
            }),
        },
    }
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
        aspectRatio = 780 / 300,
        minHeight = 122,
        maxHeight = 200,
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

local function FooterButton(text, onClick)
    return UI.Button {
        text = text,
        width = 94,
        height = 34,
        paddingHorizontal = 10,
        paddingVertical = 0,
        fontSize = 10,
        backgroundColor = Theme.background,
        hoverBackgroundColor = Theme.surfaceRaised,
        pressedBackgroundColor = Theme.surfaceMuted,
        textColor = Theme.muted,
        borderWidth = 1,
        borderColor = Theme.line,
        hoverBorderColor = Theme.accent,
        borderRadius = 0,
        onClick = onClick,
    }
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
    local accentLine = UI.Panel {
        width = 3,
        height = "100%",
        flexShrink = 0,
        backgroundColor = Theme.accent,
        opacity = 0,
        pointerEvents = "none",
    }
    local titleLabel = Label(config.title, {
        fontSize = 13,
        fontWeight = "bold",
        pointerEvents = "none",
    })
    local detailLabel = Label(config.detail, {
        width = "100%",
        minWidth = 0,
        fontSize = 9,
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
    local icon = StaticIcon(config.icon)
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
        icon = icon,
    }

    local function Activate()
        if ref.disabled then return end
        SelectAction(config.id)
        if config.onClick then config.onClick() end
    end

    button = UI.Panel {
        width = "100%",
        minHeight = 76,
        flexShrink = 0,
        flexDirection = "row",
        alignItems = "stretch",
        gap = 0,
        backgroundColor = Theme.surface,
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
                paddingHorizontal = 11,
                paddingVertical = 9,
                flexDirection = "row",
                alignItems = "center",
                gap = 10,
                pointerEvents = "none",
                children = {
                    icon,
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
        local background = selected and Theme.header
            or (hovered and Theme.surfaceRaised or Theme.surface)
        local border = hovered and Theme.accent or Theme.lineStrong
        local primaryText = selected and Theme.textOnDark or Theme.text
        local secondaryText = selected and Theme.accentSoft or Theme.muted
        local iconBackground = selected and Theme.headerSecondary or Theme.background
        local iconBorder = (selected or hovered) and Theme.accent or Theme.line
        ref.button:SetStyle({ backgroundColor = background, borderColor = border })
        ref.accentLine:SetStyle({ opacity = (selected or hovered) and 1 or 0 })
        ref.titleLabel:SetStyle({ fontColor = primaryText })
        ref.detailLabel:SetStyle({ fontColor = secondaryText })
        ref.icon:SetStyle({ backgroundColor = iconBackground, borderColor = iconBorder })
        ref.arrow:SetStyle({
            opacity = selected and 1 or 0.78,
            translateX = hovered and 3 or (selected and 1 or 0),
        })
    end
    actionRefs[config.id] = ref
    return button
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

    local continueDetail = options.hasSaves and options.continueSummary
        or "还没有可以继续的人生。"
    local buttons = {
        BuildActionButton({
            id = "NEW_GAME",
            title = "新游戏",
            detail = "从零开始，重新活成一种样子。",
            icon = "＋",
            onClick = function()
                if options.hasSaves then
                    newGameModal:Open()
                elseif callbacks.onNewGame then
                    callbacks.onNewGame()
                end
            end,
        }, actionRefs, SelectAction),
        BuildActionButton({
            id = "CONTINUE_GAME",
            title = "继续游戏",
            detail = continueDetail,
            icon = "▶",
            disabled = not options.hasSaves,
            onClick = callbacks.onContinueGame,
        }, actionRefs, SelectAction),
        BuildActionButton({
            id = "LOAD_SAVE",
            title = "读取存档",
            detail = "从已有记录中选择一个继续。",
            icon = "▣",
            onClick = function() loadSaveModal:Open() end,
        }, actionRefs, SelectAction),
    }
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
                                paddingTop = 12,
                                paddingBottom = 8,
                                alignItems = "center",
                                justifyContent = "space-between",
                                backgroundColor = Theme.background,
                                children = {
                                    UI.Panel {
                                        width = "100%",
                                        maxWidth = 520,
                                        minHeight = 68,
                                        flexShrink = 0,
                                        flexDirection = "row",
                                        alignItems = "flex-start",
                                        gap = 8,
                                        children = {
                                            UI.Panel {
                                                flexGrow = 1,
                                                minWidth = 0,
                                                gap = 4,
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
                                    UI.Panel {
                                        width = "100%",
                                        maxWidth = 520,
                                        flexShrink = 1,
                                        gap = 10,
                                        children = {
                                            BuildScene(options.sceneLine),
                                            UI.Panel {
                                                width = "100%",
                                                gap = 8,
                                                children = buttons,
                                            },
                                        },
                                    },
                                    UI.Panel {
                                        width = "100%",
                                        maxWidth = 520,
                                        minHeight = 38,
                                        flexShrink = 0,
                                        flexDirection = "row",
                                        alignItems = "center",
                                        justifyContent = "space-between",
                                        borderTopWidth = 1,
                                        borderTopColor = Theme.line,
                                        children = {
                                            FooterButton("设置", function() settingsModal:Open() end),
                                            Label("人生进度由本人承担", {
                                                flexGrow = 1,
                                                minWidth = 0,
                                                fontSize = 7,
                                                fontColor = Theme.disabled,
                                                textAlign = "center",
                                                maxLines = 1,
                                            }),
                                            FooterButton("帮助", function() helpModal:Open() end),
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
