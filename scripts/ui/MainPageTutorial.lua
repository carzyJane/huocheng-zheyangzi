local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local MainPageTutorial = {}

MainPageTutorial.Id = "main_page_first_visit_v1"

local STEPS = {
    {
        targetId = "tutorial-main-scene",
        title = "颅内剧场",
        body = "点击器械、窗外和人物，会看到观察、内心话或藏起来的小彩蛋。\n\n画面中的人物只是你的身体代理，不代表你的真实长相。",
    },
    {
        targetId = "tutorial-live-money",
        title = "活钱",
        body = "这是你能直接支配的钱，用来买饮料、装备、训练场地和身体维护，也会影响部分事件选项。\n\n每月结束时，会按你的身份与就业状态结算收入；打零工或特定事件也可能额外增加。职业变化和失业会改变到账数。",
    },
    {
        targetId = "tutorial-response-event",
        title = "待本人处理",
        body = "每个月，这里会随机出现一件重大人生事件。\n\n你的选择可能改变健康、精力和压力，也可能影响金钱、人物关系与后续剧情。部分后果不会立刻出现。",
    },
    {
        targetId = "tutorial-monthly-notice",
        title = "月度提示",
        body = "这里会留下本月刚刚发生的变化。它可能来自生活事件、人物关系或身体状态。\n\n提示不会替你作出选择。看完后可以关闭，本月的重要处理仍在下方。",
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

function MainPageTutorial.StepCount()
    return #STEPS
end

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function HotspotPulse()
    return UI.Panel {
        position = "absolute",
        left = 0, top = 0,
        width = 1, height = 1,
        pointerEvents = "none",
        borderWidth = 2,
        borderColor = Theme.accent,
        borderRadius = 3,
        backgroundColor = { 244, 203, 116, 18 },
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
        markers = { HotspotPulse(), HotspotPulse(), HotspotPulse() }
    end

    local actionRow = UI.Panel {
        width = "100%",
        height = 36,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "space-between",
        gap = 10,
        children = {
            UI.Button {
                text = "跳过",
                flexGrow = 1,
                height = 36,
                fontSize = 11,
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
                height = 36,
                fontSize = 11,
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
        left = 16, top = 420,
        width = 358,
        zIndex = 20,
        pointerEvents = "auto",
        paddingHorizontal = 14,
        paddingTop = 13,
        paddingBottom = 12,
        gap = 10,
        backgroundColor = Theme.surface,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        borderRadius = 2,
        children = {
            UI.Panel {
                width = "100%",
                paddingBottom = 7,
                flexDirection = "row",
                alignItems = "center",
                gap = 8,
                borderBottomWidth = 1,
                borderBottomColor = Theme.accent,
                children = {
                    Label(tostring(stepIndex) .. " / " .. tostring(#STEPS), {
                        fontSize = 13,
                        fontWeight = "bold",
                        fontColor = Theme.accentDark,
                    }),
                    Label(step.title, {
                        flexGrow = 1,
                        fontSize = 14,
                        fontWeight = "bold",
                        fontColor = Theme.text,
                    }),
                },
            },
            Label(step.body, {
                width = "100%",
                fontSize = 10,
                lineHeight = 1.45,
                fontColor = Theme.text,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
            actionRow,
        },
    }

    -- Keep input blocking separate from the coach-card container. A full-screen
    -- root with pointerEvents="auto" can win hit testing before nested buttons
    -- after the game root is mounted beneath the loading overlay.
    local interactionBlocker = UI.Panel {
        position = "absolute",
        left = 0, right = 0, top = 0, bottom = 0,
        zIndex = 0,
        pointerEvents = "auto",
        backgroundColor = { 0, 0, 0, 0 },
    }
    local children = {
        interactionBlocker,
        dimTop, dimLeft, dimRight, dimBottom, outerGlow, targetOutline,
    }
    for _, marker in ipairs(markers) do table.insert(children, marker) end
    table.insert(children, guideCard)
    local root = UI.Panel {
        position = "absolute",
        left = 0, right = 0, top = 0, bottom = 0,
        pointerEvents = "box-none",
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
        local isNavigationStep = step.targetId:find("tutorial%-nav%-") == 1
        local padding = isNavigationStep and 3 or 6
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

        local cardWidth = math.max(240, viewportW - 32)
        local cardHeight = isNavigationStep and 142 or 164
        local cardTop
        local belowTop = y + h + 12
        if belowTop + cardHeight <= viewportH - 12 then
            cardTop = belowTop
        else
            cardTop = math.max(12, y - cardHeight - 12)
        end
        guideCard:SetStyle({
            left = 16,
            top = cardTop,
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
                    local pulsePadding = 3
                    markers[index]:SetStyle({
                        left = hotspotRect.x - pulsePadding,
                        top = hotspotRect.y - pulsePadding,
                        width = hotspotRect.w + pulsePadding * 2,
                        height = hotspotRect.h + pulsePadding * 2,
                    })
                end
            end
        end
    end

    function root:PlayPulse()
        if stepIndex == 1 then
            for index, marker in ipairs(markers) do
                marker:Animate({
                    keyframes = {
                        [0.00] = { opacity = 0.20, scale = 1.00 },
                        [0.16] = { opacity = 1.00, scale = 1.03 },
                        [0.33] = { opacity = 0.20, scale = 1.00 },
                        [0.49] = { opacity = 1.00, scale = 1.03 },
                        [0.66] = { opacity = 0.20, scale = 1.00 },
                        [0.82] = { opacity = 1.00, scale = 1.03 },
                        [1.00] = { opacity = 0.35, scale = 1.00 },
                    },
                    duration = 1.65,
                    delay = (index - 1) * 0.12,
                    easing = "easeInOut",
                    loop = false,
                })
            end
        end
    end

    return root
end

return MainPageTutorial
