local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local MainPageTutorial = {}

MainPageTutorial.Id = "main_page_first_visit_v1"

local STEPS = {
    {
        targetId = "tutorial-main-scene",
        title = "颅内小剧场",
        body = "点点器械、窗外和人物，会看到观察、内心话或藏起来的小彩蛋。\n\n画面中的人物只是你的身体代理，不代表你的真实长相。",
    },
    {
        targetId = "tutorial-response-event",
        title = "待本人处理",
        body = "每个月，这里会随机出现一件重大人生事件。\n\n你的选择可能改变健康、精力和压力，也可能影响金钱、人物关系与后续剧情。\n\n部分后果不会立刻出现。",
    },
    {
        targetId = "tutorial-nav-month",
        title = "本月",
        body = "这里是当前月份的总览。查看颅内小剧场、身体状态，以及本月需要处理的事件。",
    },
    {
        targetId = "tutorial-nav-locations",
        title = "地点",
        body = "前往城市里的不同地点。训练、消费、偶遇 NPC，以及地点限定事件都会从这里发生。",
    },
    {
        targetId = "tutorial-nav-profile",
        title = "本人",
        body = "查看你的身体代理、成长路线、人物关系，以及一路留下的记录。",
    },
}

local function TutorialState(state)
    return state and state.uiState and state.uiState.tutorials
        and state.uiState.tutorials[MainPageTutorial.Id] or nil
end

function MainPageTutorial.IsActive(state)
    local tutorial = TutorialState(state)
    return tutorial and tutorial.status == "active"
end

function MainPageTutorial.CurrentStep(state)
    local tutorial = TutorialState(state)
    return math.max(1, math.min(tonumber(tutorial and tutorial.step) or 1, #STEPS))
end

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function ActionRow(stepIndex, callbacks)
    return UI.Panel {
        width = "100%",
        height = 30,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "space-between",
        gap = 8,
        children = {
            UI.Button {
                text = "跳过引导",
                width = 94,
                height = 27,
                fontSize = 9,
                backgroundColor = Theme.surface,
                hoverBackgroundColor = Theme.surfaceRaised,
                pressedBackgroundColor = Theme.surfaceMuted,
                textColor = Theme.muted,
                borderWidth = 1,
                borderColor = Theme.line,
                borderRadius = 0,
                onClick = function()
                    local handler = callbacks.onSkip or callbacks.onSkipMainPageTutorial
                    if handler then handler() end
                end,
            },
            UI.Button {
                text = stepIndex == #STEPS and "开始活着" or "下一步　→",
                width = 112,
                height = 27,
                fontSize = 9,
                backgroundColor = Theme.header,
                hoverBackgroundColor = Theme.headerSecondary,
                pressedBackgroundColor = Theme.lineStrong,
                textColor = Theme.textOnDark,
                borderWidth = 1,
                borderColor = Theme.accent,
                borderRadius = 0,
                onClick = function()
                    local handler = callbacks.onAdvance or callbacks.onAdvanceMainPageTutorial
                    if handler then handler(stepIndex) end
                end,
            },
        },
    }
end

-- 场景和事件区属于页面正常内容，直接包住真实组件，避免跨层坐标换算。
function MainPageTutorial.WrapTarget(state, stepIndex, targetWidget, callbacks)
    if not MainPageTutorial.IsActive(state)
        or MainPageTutorial.CurrentStep(state) ~= stepIndex then return targetWidget end
    local step = STEPS[stepIndex]
    return UI.Panel {
        width = "100%",
        position = "relative",
        gap = 0,
        backgroundColor = Theme.surface,
        borderWidth = 3,
        borderColor = Theme.accent,
        borderRadius = 1,
        children = {
            UI.Panel {
                width = "100%",
                paddingHorizontal = 10,
                paddingTop = 36,
                paddingBottom = 8,
                gap = 7,
                backgroundColor = Theme.surface,
                borderBottomWidth = 2,
                borderBottomColor = Theme.accent,
                children = {
                    Label(step.body, {
                        width = "100%",
                        fontSize = 9,
                        lineHeight = 1.45,
                        fontColor = Theme.muted,
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                    }),
                    ActionRow(stepIndex, callbacks or {}),
                },
            },
            targetWidget,
            UI.Panel {
                position = "absolute",
                right = 0,
                top = 0,
                minWidth = 112,
                height = 28,
                paddingHorizontal = 9,
                justifyContent = "center",
                alignItems = "center",
                pointerEvents = "none",
                backgroundColor = Theme.header,
                borderLeftWidth = 2,
                borderBottomWidth = 2,
                borderLeftColor = Theme.accent,
                borderBottomColor = Theme.accent,
                borderRadius = 0,
                children = {
                    Label(step.title, {
                        fontSize = 11,
                        fontWeight = "bold",
                        fontColor = Theme.textOnDark,
                        textAlign = "center",
                    }),
                },
            },
        },
    }
end

function MainPageTutorial.Build(state, callbacks)
    callbacks = callbacks or {}
    local stepIndex = MainPageTutorial.CurrentStep(state)
    local step = STEPS[stepIndex]

    local targetOutline = UI.Panel {
        position = "absolute",
        left = 0, top = 0, width = 1, height = 1,
        pointerEvents = "none",
        backgroundColor = { 219, 146, 27, 8 },
        borderWidth = 3,
        borderColor = Theme.accent,
        borderRadius = 1,
    }

    local dimTop = UI.Panel { position = "absolute", pointerEvents = "none", backgroundColor = { 8, 27, 23, 92 } }
    local dimLeft = UI.Panel { position = "absolute", pointerEvents = "none", backgroundColor = { 8, 27, 23, 92 } }
    local dimRight = UI.Panel { position = "absolute", pointerEvents = "none", backgroundColor = { 8, 27, 23, 92 } }
    local dimBottom = UI.Panel { position = "absolute", pointerEvents = "none", backgroundColor = { 8, 27, 23, 92 } }

    local titleBadge = UI.Panel {
        position = "absolute",
        left = 0, top = 0,
        minWidth = 92,
        height = 28,
        paddingHorizontal = 9,
        justifyContent = "center",
        alignItems = "center",
        pointerEvents = "none",
        backgroundColor = Theme.header,
        borderWidth = 2,
        borderColor = Theme.accent,
        borderRadius = 0,
        children = {
            Label(step.title, {
                fontSize = 11,
                fontWeight = "bold",
                fontColor = Theme.textOnDark,
                textAlign = "center",
            }),
        },
    }

    local actionRow = ActionRow(stepIndex, callbacks)

    local guideCard = UI.Panel {
        position = "absolute",
        left = 10,
        top = 100,
        width = 330,
        paddingHorizontal = 10,
        paddingTop = 9,
        paddingBottom = 8,
        gap = 5,
        backgroundColor = Theme.surface,
        borderWidth = 2,
        borderColor = Theme.accent,
        borderTopWidth = 2,
        borderTopColor = Theme.accent,
        borderRadius = 0,
        children = {
            Label(step.body, {
                width = "100%",
                fontSize = 9,
                lineHeight = 1.45,
                fontColor = Theme.muted,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
            actionRow,
        },
    }

    local overlayChildren = { dimTop, dimLeft, dimRight, dimBottom, targetOutline, titleBadge }
    table.insert(overlayChildren, guideCard)
    local root = UI.Panel {
        position = "absolute",
        left = 0, right = 0, top = 0, bottom = 0,
        pointerEvents = "auto",
        backgroundColor = { 0, 0, 0, 0 },
        children = overlayChildren,
    }

    function root:RefreshTarget(appRoot)
        local target = appRoot and appRoot:FindById(step.targetId) or nil
        local viewportW = UI.GetWidth() or 390
        local viewportH = UI.GetHeight() or 844
        local rect = target and target:GetAbsoluteLayoutForHitTest() or {
            x = 10, y = viewportH * 0.30, w = viewportW - 20, h = 120,
        }
        local padding = stepIndex <= 2 and 3 or 2
        local x = math.max(0, rect.x - padding)
        local y = math.max(0, rect.y - padding)
        local w = math.min(viewportW - x, rect.w + padding * 2)
        local h = math.min(viewportH - y, rect.h + padding * 2)
        targetOutline:SetStyle({ left = x, top = y, width = w, height = h })
        local titleWidth = math.min(142, math.max(92, w * 0.34))
        titleBadge:SetStyle({
            left = math.max(x, x + w - titleWidth),
            top = y,
            width = titleWidth,
        })

        dimTop:SetStyle({ left = 0, top = 0, width = viewportW, height = y })
        dimLeft:SetStyle({ left = 0, top = y, width = x, height = h })
        dimRight:SetStyle({ left = x + w, top = y, width = math.max(0, viewportW - x - w), height = h })
        dimBottom:SetStyle({ left = 0, top = y + h, width = viewportW, height = math.max(0, viewportH - y - h) })

        local cardWidth = math.min(430, viewportW - 20)
        local estimatedHeight = 116
        local cardTop = math.max(48, y - estimatedHeight - 8)
        guideCard:SetStyle({
            left = (viewportW - cardWidth) / 2,
            top = cardTop,
            width = cardWidth,
        })
    end

    function root:PlayPulse()
        targetOutline:Animate({
            keyframes = { [0] = { opacity = 0.72 }, [1] = { opacity = 1 } },
            duration = 1.6,
            easing = "easeInOut",
            loop = true,
            direction = "alternate",
        })
    end

    return root
end

return MainPageTutorial
