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

function MainPageTutorial.Build(state, callbacks)
    callbacks = callbacks or {}
    local stepIndex = MainPageTutorial.CurrentStep(state)
    local step = STEPS[stepIndex]
    -- 底部导航三步共用同一种教学方式：说明紧贴目标按钮上方，
    -- 不使用包住页面内容的教学外框。
    local bottomNavigationGuide = stepIndex >= 3
    local unifiedTargetGuide = stepIndex == 1 or stepIndex == 2

    local targetWidget = nil
    local hotspotWidgets = {}
    local unifiedFrame = unifiedTargetGuide and UI.Panel {
        position = "absolute",
        left = 0, top = 0, width = 1, height = 1,
        pointerEvents = "none",
        backgroundColor = { 0, 0, 0, 0 },
        borderWidth = 3,
        borderColor = Theme.accent,
        borderRadius = 1,
    } or nil

    local actionRow = UI.Panel {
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
                    if callbacks.onSkip then callbacks.onSkip() end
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
                    if callbacks.onAdvance then callbacks.onAdvance(stepIndex) end
                end,
            },
        },
    }

    local guideCard = UI.Panel {
        position = "absolute",
        left = 10,
        top = 100,
        width = 330,
        paddingHorizontal = bottomNavigationGuide and 6 or 10,
        paddingTop = bottomNavigationGuide and 5 or 8,
        paddingBottom = bottomNavigationGuide and 4 or 7,
        gap = 5,
        backgroundColor = bottomNavigationGuide and Theme.background or Theme.surface,
        borderWidth = (bottomNavigationGuide or unifiedTargetGuide) and 0 or 1,
        borderColor = Theme.lineStrong,
        borderTopWidth = (bottomNavigationGuide or unifiedTargetGuide) and 0 or 2,
        borderTopColor = Theme.accent,
        borderRadius = 0,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 7,
                children = {
                    Label(string.format("%02d / %02d", stepIndex, #STEPS), {
                        flexShrink = 0,
                        fontSize = 8,
                        fontColor = Theme.muted,
                    }),
                    Label(step.title, {
                        flexGrow = 1,
                        minWidth = 0,
                        fontSize = 12,
                        fontWeight = "bold",
                        textAlign = "right",
                    }),
                },
            },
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

    local overlayChildren = {}
    if unifiedFrame then table.insert(overlayChildren, unifiedFrame) end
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
        targetWidget = target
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
        if targetWidget and not unifiedTargetGuide then
            -- 复用旧版做法：直接改变目标组件自己的边框，不在外层模拟框。
            targetWidget:SetStyle({
                borderWidth = 2,
                borderColor = Theme.accent,
                borderRadius = 1,
            })
        end

        local cardWidth = math.min(430, viewportW - 20)
        local estimatedHeight = stepIndex <= 2 and 132 or 96
        local cardTop
        if stepIndex >= 3 then
            cardTop = math.max(48, y - estimatedHeight - 8)
        elseif y + h + estimatedHeight + 8 <= viewportH - 8 then
            cardTop = y + h + 6
        else
            cardTop = math.max(48, y - estimatedHeight - 6)
        end
        guideCard:SetStyle({
            left = (viewportW - cardWidth) / 2,
            top = cardTop,
            width = cardWidth,
        })
        if unifiedFrame then
            local cardLeft = (viewportW - cardWidth) / 2
            local frameLeft = math.min(x, cardLeft)
            local frameTop = math.min(y, cardTop)
            local frameRight = math.max(x + w, cardLeft + cardWidth)
            local frameBottom = math.max(y + h, cardTop + estimatedHeight)
            unifiedFrame:SetStyle({
                left = frameLeft,
                top = frameTop,
                width = frameRight - frameLeft,
                height = frameBottom - frameTop,
            })
        end

        if stepIndex == 1 then
            hotspotWidgets = {
                appRoot:FindById("sceneHotspot-equipment"),
                appRoot:FindById("sceneHotspot-window"),
                appRoot:FindById("sceneHotspot-character"),
            }
            for _, hotspot in ipairs(hotspotWidgets) do
                if hotspot then
                    hotspot:SetStyle({
                        opacity = 0.22,
                        backgroundColor = { 219, 146, 27, 16 },
                        borderWidth = 2,
                        borderColor = Theme.accent,
                        borderRadius = 1,
                    })
                end
            end
        end
    end

    function root:PlayPulse()
        if stepIndex == 1 and #hotspotWidgets == 3 then
            local frames = {
                { [0] = { opacity = 1 }, [0.27] = { opacity = 1 }, [0.33] = { opacity = 0.22 }, [1] = { opacity = 0.22 } },
                { [0] = { opacity = 0.22 }, [0.31] = { opacity = 0.22 }, [0.37] = { opacity = 1 }, [0.60] = { opacity = 1 }, [0.66] = { opacity = 0.22 }, [1] = { opacity = 0.22 } },
                { [0] = { opacity = 0.22 }, [0.64] = { opacity = 0.22 }, [0.70] = { opacity = 1 }, [0.94] = { opacity = 1 }, [1] = { opacity = 0.22 } },
            }
            for index, hotspot in ipairs(hotspotWidgets) do
                if hotspot then hotspot:Animate({
                    keyframes = frames[index],
                    duration = 4.8,
                    easing = "easeInOut",
                    loop = true,
                }) end
            end
        end
    end

    return root
end

return MainPageTutorial
