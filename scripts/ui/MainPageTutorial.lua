local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local MainPageTutorial = {}

MainPageTutorial.Id = "main_page_first_visit_v1"

local STEPS = {
    {
        targetId = "tutorial-main-scene",
        title = "颅内剧场",
        body = "点点器械、窗外和人物，会看到观察、内心话或藏起来的小彩蛋。\n\n画面中的人物只是你的身体代理，不代表你的真实长相。",
    },
    {
        targetId = "tutorial-response-event",
        title = "待本人处理",
        body = "每个月，这里会随机出现一件重大人生事件。\n\n你的选择可能改变健康、精力和压力，也可能影响金钱、人物关系与后续剧情。部分后果不会立刻出现。",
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

local function Marker()
    return UI.Panel {
        position = "absolute",
        left = 0, top = 0,
        width = 40, height = 40,
        pointerEvents = "none",
        justifyContent = "center",
        alignItems = "center",
        borderWidth = 2,
        borderColor = Theme.accent,
        borderRadius = 999,
        backgroundColor = { 219, 146, 27, 22 },
        children = {
            UI.Panel {
                width = 20, height = 20,
                justifyContent = "center",
                alignItems = "center",
                borderWidth = 2,
                borderColor = Theme.accent,
                borderRadius = 999,
                children = {
                    UI.Panel {
                        width = 7, height = 7,
                        backgroundColor = Theme.accent,
                        borderRadius = 999,
                    },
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
        backgroundColor = { 219, 146, 27, 7 },
        borderWidth = 3,
        borderColor = Theme.accent,
        borderRadius = 4,
    }
    local outerGlow = UI.Panel {
        position = "absolute",
        left = 0, top = 0, width = 1, height = 1,
        pointerEvents = "none",
        borderWidth = 1,
        borderColor = Theme.accentSoft,
        borderRadius = 6,
        opacity = 0.65,
    }

    local dimColor = { 5, 20, 17, 178 }
    local dimTop = UI.Panel { position = "absolute", pointerEvents = "none", backgroundColor = dimColor }
    local dimLeft = UI.Panel { position = "absolute", pointerEvents = "none", backgroundColor = dimColor }
    local dimRight = UI.Panel { position = "absolute", pointerEvents = "none", backgroundColor = dimColor }
    local dimBottom = UI.Panel { position = "absolute", pointerEvents = "none", backgroundColor = dimColor }

    local markers = {}
    if stepIndex == 1 then
        markers = { Marker(), Marker(), Marker() }
    end

    local actionRow = UI.Panel {
        width = "100%",
        height = 44,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "space-between",
        gap = 16,
        children = {
            UI.Button {
                text = "跳过",
                flexGrow = 1,
                height = 42,
                fontSize = 12,
                backgroundColor = Theme.surface,
                hoverBackgroundColor = Theme.surfaceRaised,
                pressedBackgroundColor = Theme.surfaceMuted,
                textColor = Theme.text,
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                borderRadius = 0,
                onClick = function()
                    if callbacks.onSkip then callbacks.onSkip() end
                end,
            },
            UI.Button {
                text = stepIndex == #STEPS and "开始活着" or "下一步　 →",
                flexGrow = 1,
                height = 42,
                fontSize = 12,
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
        left = 20, top = 420,
        width = 350,
        paddingHorizontal = 22,
        paddingTop = 20,
        paddingBottom = 18,
        gap = 15,
        backgroundColor = Theme.surface,
        borderWidth = 2,
        borderColor = Theme.lineStrong,
        borderRadius = 2,
        children = {
            UI.Panel {
                width = "100%",
                paddingBottom = 11,
                flexDirection = "row",
                alignItems = "center",
                gap = 12,
                borderBottomWidth = 1,
                borderBottomColor = Theme.accent,
                children = {
                    Label(tostring(stepIndex) .. " / " .. tostring(#STEPS), {
                        fontSize = 15,
                        fontWeight = "bold",
                        fontColor = Theme.accentDark,
                    }),
                    Label(step.title, {
                        flexGrow = 1,
                        fontSize = 17,
                        fontWeight = "bold",
                        fontColor = Theme.text,
                    }),
                    Label("✦", {
                        fontSize = 18,
                        fontColor = Theme.accentDark,
                    }),
                },
            },
            Label(step.body, {
                width = "100%",
                fontSize = 11,
                lineHeight = 1.55,
                fontColor = Theme.text,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
            actionRow,
        },
    }

    local children = { dimTop, dimLeft, dimRight, dimBottom, outerGlow, targetOutline }
    for _, marker in ipairs(markers) do table.insert(children, marker) end
    table.insert(children, guideCard)
    local root = UI.Panel {
        position = "absolute",
        left = 0, right = 0, top = 0, bottom = 0,
        pointerEvents = "auto",
        backgroundColor = { 0, 0, 0, 0 },
        children = children,
    }

    function root:RefreshTarget(appRoot)
        local viewportW = UI.GetWidth() or 390
        local viewportH = UI.GetHeight() or 844
        local target = appRoot and appRoot:FindById(step.targetId) or nil
        local rect = target and target:GetAbsoluteLayoutForHitTest() or {
            x = 12, y = 180, w = viewportW - 24, h = 140,
        }
        local padding = stepIndex <= 2 and 6 or 3
        local x = math.max(0, rect.x - padding)
        local y = math.max(0, rect.y - padding)
        local w = math.min(viewportW - x, rect.w + padding * 2)
        local h = math.min(viewportH - y, rect.h + padding * 2)
        -- 长事件只聚光当前屏幕可见部分，避免框越过底部导航。
        h = math.min(h, math.max(48, viewportH - y - 68))

        targetOutline:SetStyle({ left = x, top = y, width = w, height = h })
        outerGlow:SetStyle({
            left = math.max(0, x - 3), top = math.max(0, y - 3),
            width = math.min(viewportW - math.max(0, x - 3), w + 6),
            height = math.min(viewportH - math.max(0, y - 3), h + 6),
        })
        dimTop:SetStyle({ left = 0, top = 0, width = viewportW, height = y })
        dimLeft:SetStyle({ left = 0, top = y, width = x, height = h })
        dimRight:SetStyle({ left = x + w, top = y, width = math.max(0, viewportW - x - w), height = h })
        dimBottom:SetStyle({ left = 0, top = y + h, width = viewportW, height = math.max(0, viewportH - y - h) })

        local cardWidth = math.min(360, viewportW - 30)
        local cardHeight = stepIndex <= 2 and 214 or 184
        local cardTop
        if stepIndex >= 3 then
            cardTop = math.max(28, y - cardHeight - 14)
        else
            cardTop = math.max(y + h + 18, viewportH * 0.47)
            cardTop = math.min(cardTop, viewportH - cardHeight - 72)
        end
        guideCard:SetStyle({
            left = (viewportW - cardWidth) / 2,
            top = math.max(24, cardTop),
            width = cardWidth,
        })

        if stepIndex == 1 then
            local hotspotIds = {
                "sceneHotspot-equipment",
                "sceneHotspot-window",
                "sceneHotspot-character",
            }
            for index, hotspotId in ipairs(hotspotIds) do
                local hotspot = appRoot and appRoot:FindById(hotspotId) or nil
                local hotspotRect = hotspot and hotspot:GetAbsoluteLayoutForHitTest() or nil
                if hotspotRect then
                    markers[index]:SetStyle({
                        left = hotspotRect.x + hotspotRect.w * 0.5 - 20,
                        top = hotspotRect.y + hotspotRect.h * 0.5 - 20,
                    })
                end
            end
        end
    end

    function root:PlayPulse()
        targetOutline:Animate({
            keyframes = { [0] = { opacity = 0.70 }, [1] = { opacity = 1 } },
            duration = 1.8,
            easing = "easeInOut",
            loop = true,
            direction = "alternate",
        })
        if stepIndex == 1 then
            local phases = {
                { start = 0.00, finish = 0.28 },
                { start = 0.34, finish = 0.62 },
                { start = 0.68, finish = 0.96 },
            }
            for index, marker in ipairs(markers) do
                local phase = phases[index]
                marker:Animate({
                    keyframes = {
                        [0] = { opacity = 0.25, scale = 0.90 },
                        [phase.start] = { opacity = 0.25, scale = 0.90 },
                        [math.min(1, phase.start + 0.05)] = { opacity = 1, scale = 1.08 },
                        [phase.finish] = { opacity = 1, scale = 1.08 },
                        [math.min(1, phase.finish + 0.04)] = { opacity = 0.25, scale = 0.90 },
                        [1] = { opacity = 0.25, scale = 0.90 },
                    },
                    duration = 4.8,
                    easing = "easeInOut",
                    loop = true,
                })
            end
        end
    end

    return root
end

return MainPageTutorial
