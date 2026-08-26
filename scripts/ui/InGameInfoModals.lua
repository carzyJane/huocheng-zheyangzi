local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local InGameInfoModals = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function BuildModal(title, rows)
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
            cursor = row.onClick and "pointer" or "default",
            onClick = row.onClick,
            children = row.children or {
                Label(row.icon or "◇", {
                    width = 18, flexShrink = 0, fontSize = 10,
                    fontColor = Theme.accentDark, textAlign = "center",
                }),
                Label(row.label, {
                    flexGrow = 1, minWidth = 0, fontSize = 10,
                    whiteSpace = "normal", wordBreak = "break-word",
                }),
                row.value and Label(row.value, {
                    flexShrink = 0, fontSize = 9,
                    fontColor = Theme.muted, textAlign = "right",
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
    -- A Modal registers itself in UI's global overlay input stack on Open().
    -- Root replacement destroys normal children, but does not implicitly call
    -- Modal:Close(); make this project-owned modal remove itself first.
    local inheritedDestroy = modal.Destroy
    function modal:Destroy()
        self:Close()
        return inheritedDestroy(self)
    end
    return modal
end

function InGameInfoModals.BuildSettings(options)
    options = options or {}
    local soundEnabled = options.soundEnabled ~= false
    local soundValueLabel = Label(soundEnabled and "开" or "关", {
        flexShrink = 0, fontSize = 9, fontColor = Theme.muted, textAlign = "right",
    })
    local musicPercent = math.floor(math.max(0, math.min(100, options.musicVolume or 65)) + 0.5)
    local valueLabel = Label(tostring(musicPercent) .. "%", {
        width = 34, flexShrink = 0, fontSize = 9,
        fontColor = Theme.muted, textAlign = "right",
    })
    return BuildModal("设置", {
        {
            icon = "♪", label = "音效",
            children = {
                Label("♪", {
                    width = 18, flexShrink = 0, fontSize = 10,
                    fontColor = Theme.accentDark, textAlign = "center",
                }),
                Label("音效", { flexGrow = 1, minWidth = 0, fontSize = 10 }),
                soundValueLabel,
            },
            onClick = function()
                soundEnabled = not soundEnabled
                soundValueLabel:SetText(soundEnabled and "开" or "关")
                if options.onSoundEnabledChange then
                    options.onSoundEnabledChange(soundEnabled)
                end
            end,
        },
        {
            children = {
                Label("♫", {
                    width = 18, flexShrink = 0, fontSize = 10,
                    fontColor = Theme.accentDark, textAlign = "center",
                }),
                UI.Panel {
                    flexGrow = 1, minWidth = 0, gap = 7,
                    children = {
                        Label("背景音乐音量", { width = "100%", fontSize = 10 }),
                        UI.Slider {
                            width = "100%", value = musicPercent,
                            min = 0, max = 100, step = 1,
                            onChange = function(_, value)
                                musicPercent = math.floor(value + 0.5)
                                valueLabel:SetText(tostring(musicPercent) .. "%")
                                if options.onMusicVolumeChange then
                                    options.onMusicVolumeChange(musicPercent)
                                end
                            end,
                        },
                    },
                },
                valueLabel,
            },
        },
        {
            icon = "←", label = "返回主界面", value = "保留当前存档",
            onClick = options.onReturnToTitle,
        },
    })
end

function InGameInfoModals.BuildHelp()
    local sections = {
        {
            number = "01",
            title = "每个月要做什么？",
            body = "每个月，你会遇到一件“待本人处理”的主要事件。\n\n选择一个选项后，事件会改变健康、精力、压力、金钱、关系或身体状态。部分选择还会解锁人物、地点和后续故事。\n\n处理完本月内容后，进入下个月。某些结果不会立刻出现，而会在之后的月份继续发酵。\n\n补充提示：\n事件选项不会提前展示所有后果。没有标准答案，只有你愿意承担的结果。",
        },
        {
            number = "02",
            title = "三项状态与危险结果",
            body = "健康：代表身体承受损耗的能力。受伤、生病和危险选择会降低健康。\n\n精力：代表当前可支配的体力。精力不足时，部分训练和事件选项会受到限制。\n\n压力：代表生活与心理负担。压力过高会触发负面状态，并影响后续事件。\n\n危险状态说明：\n当健康归零、精力耗尽或压力严重超载时，可能触发紧急事件。\n\n继续无视身体信号，可能导致严重伤病、长期离场，甚至结束本次人生。",
        },
        {
            number = "03",
            title = "颅内剧场与身体代理",
            body = "颅内剧场会根据你的近况发生变化。\n\n点击器械、窗外、人物、猫或其他特殊贴图，可以看到观察、内心话和隐藏内容。\n\n部分贴图还是功能入口。例如贩售机解锁后，可以直接点击进入。\n\n身体代理说明：\n画面中央的人物是你的“身体代理”。\n\n它会表现你的疲惫、伤病和身体变化，但不代表你的真实长相，也不是完整的人物捏脸。",
        },
        {
            number = "04",
            title = "人物与关系",
            body = "第一次遇见人物后，对方会被收录在【本人 → 关系】页面。\n\n继续参与人物事件，可以改变你们的关系，并解锁新的对话、地点、商品或特殊剧情。\n\n关系说明：\n陌生人、熟人、好友、挚友和恋人可能拥有不同事件。\n\n部分关系和选择不可逆。人物也可能离开、失联或结束与你的往来。\n\n补充：\n不是所有人物都能恋爱，也不是关系越高，结果就一定越好。",
        },
        {
            number = "05",
            title = "地点与特殊场地",
            body = "【地点】页面会展示本月可以前往或处理的区域。\n\n常驻服务包括医院、按摩店、路边摊等；它们主要用于恢复身体、处理异常或调整状态。\n\n特殊场地说明：\n攀岩馆、网球场、骑行道等特殊场地，需要通过人物或事件解锁。\n\n不同场地拥有独立的人物、训练和事件。解锁后也不代表每个月都会发生新剧情。",
        },
        {
            number = "06",
            title = "商店、道具与增益",
            body = "自动贩卖机出售便宜、即时、本次生效的商品，通常每个月只能购买一次。\n\n身体自救商店出售装备、恢复用品和长期增益，也可能出现人物解锁的特殊商品。\n\n重要规则：\n购买前请留意价格、持续时间和副作用。\n\n部分药物或特殊增益互相冲突，不能叠加，也不能刷新持续时间。\n\n彩蛋提示：\n解锁人物后，商店里偶尔会混入和对方有关的商品或彩蛋。",
        },
        {
            number = "07",
            title = "存档与不可逆结果",
            body = "游戏会在关键节点自动保存，也可以通过存档页面保留不同进度。\n\n读取较早的存档，会覆盖此后发生的人生进度。\n\n不可逆内容：\n部分人物离场、关系破裂、长期伤病和人生结局属于重要结果。\n\n系统不会替你撤销已经确认的选择。进行关键决定前，建议保留一个单独存档。",
        },
    }

    local expandedIndex = nil
    local bodyPanels = {}
    local arrowLabels = {}
    local rows = {}
    local function SetExpanded(index)
        expandedIndex = expandedIndex == index and nil or index
        for i, bodyPanel in ipairs(bodyPanels) do
            local expanded = i == expandedIndex
            bodyPanel:SetVisible(expanded)
            arrowLabels[i]:SetText(expanded and "－" or "＋")
        end
        UI.MarkLayoutDirty()
    end

    for index, section in ipairs(sections) do
        local itemIndex = index
        local bodyPanel = UI.Panel {
            width = "100%",
            visible = false,
            paddingHorizontal = 12,
            paddingTop = 10,
            paddingBottom = 13,
            backgroundColor = Theme.backgroundSecondary,
            borderLeftWidth = 1,
            borderRightWidth = 1,
            borderBottomWidth = 1,
            borderColor = Theme.line,
            borderRadius = 0,
            children = {
                Label(section.body, {
                    width = "100%",
                    fontSize = 10,
                    lineHeight = 1.55,
                    fontColor = Theme.text,
                    whiteSpace = "normal",
                    wordBreak = "break-word",
                }),
            },
        }
        local arrow = Label("＋", {
            width = 18, flexShrink = 0, fontSize = 12,
            fontColor = Theme.muted, textAlign = "center",
        })
        bodyPanels[index] = bodyPanel
        arrowLabels[index] = arrow
        table.insert(rows, UI.Panel {
            width = "100%",
            children = {
                UI.Panel {
                    width = "100%",
                    minHeight = 42,
                    paddingHorizontal = 10,
                    paddingVertical = 8,
                    flexDirection = "row",
                    alignItems = "center",
                    gap = 8,
                    backgroundColor = Theme.surface,
                    hoverBackgroundColor = Theme.surfaceRaised,
                    pressedBackgroundColor = Theme.surfaceMuted,
                    borderWidth = 1,
                    borderColor = Theme.lineStrong,
                    borderRadius = 0,
                    cursor = "pointer",
                    onClick = function() SetExpanded(itemIndex) end,
                    children = {
                        Label(section.number, {
                            width = 22, flexShrink = 0, fontSize = 9,
                            fontColor = Theme.accentDark,
                        }),
                        Label(section.title, {
                            flexGrow = 1, minWidth = 0, fontSize = 10,
                            fontWeight = "bold", whiteSpace = "normal",
                            wordBreak = "break-word",
                        }),
                        arrow,
                    },
                },
                bodyPanel,
            },
        })
    end

    return UI.Modal {
        title = "帮助",
        size = "md",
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
        contentPadding = { 8, 12, 12, 12 },
        children = {
            UI.ScrollView {
                width = "100%",
                height = 510,
                minHeight = 280,
                flexShrink = 1,
                scrollY = true,
                showScrollbar = true,
                children = {
                    UI.Panel { width = "100%", gap = 6, children = rows },
                },
            },
        },
    }
end

return InGameInfoModals
