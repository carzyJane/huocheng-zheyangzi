local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local MainPageTutorial = {}

MainPageTutorial.Id = "main_page_first_visit_v1"

local STEPS = {
    {
        targetId = "tutorial-main-scene",
        title = "颅内小剧场",
        body = "点点器械、窗外和人物，\n会看到观察、内心话或藏起来的小彩蛋。\n\n画面中的人物只是你的身体代理，\n不代表你的真实长相。",
    },
    {
        targetId = "tutorial-response-event",
        title = "待本人处理",
        body = "每个月，这里会随机出现一件重大人生事件。\n\n你的选择可能改变健康、精力和压力，\n也可能影响金钱、人物关系与后续剧情。\n\n部分后果不会立刻出现。",
    },
    {
        targetId = "tutorial-nav-month",
        title = "本月",
        body = "这里是当前月份的总览。\n\n查看颅内小剧场、身体状态，\n以及本月需要处理的事件。",
    },
    {
        targetId = "tutorial-nav-locations",
        title = "地点",
        body = "前往城市里的不同地点。\n\n训练、消费、偶遇 NPC，\n以及地点限定事件都会从这里发生。",
    },
    {
        targetId = "tutorial-nav-profile",
        title = "本人",
        body = "查看你的身体代理、成长路线、人物关系，\n以及一路留下的记录。",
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

function MainPageTutorial.Build(state, callbacks)
    callbacks = callbacks or {}
    local stepIndex = MainPageTutorial.CurrentStep(state)
    local step = STEPS[stepIndex]
    local maskColor = { 8, 22, 19, 198 }
    local masks = {}
    for index = 1, 4 do
        masks[index] = UI.Panel {
            position = "absolute",
            left = 0, top = 0, width = "100%", height = "100%",
            backgroundColor = maskColor,
        }
    end

    local outline = UI.Panel {
        position = "absolute",
        left = 0, top = 0, width = 1, height = 1,
        borderWidth = 2,
        borderColor = Theme.accent,
        borderRadius = 2,
        backgroundColor = { 0, 0, 0, 0 },
    }
    local hotspotOutlines = {}
    if stepIndex == 1 then
        for index = 1, 3 do
            hotspotOutlines[index] = UI.Panel {
                position = "absolute",
                left = 0, top = 0, width = 1, height = 1,
                opacity = 0.3,
                borderWidth = 2,
                borderColor = Theme.accent,
                borderRadius = 2,
                backgroundColor = { 222, 151, 37, 16 },
            }
        end
    end

    local card = UI.Panel {
        position = "absolute",
        left = 18,
        right = 18,
        top = 120,
        maxWidth = 430,
        minHeight = 188,
        paddingHorizontal = 16,
        paddingTop = 15,
        paddingBottom = 13,
        gap = 10,
        backgroundColor = Theme.surface,
        borderWidth = 1,
        borderLeftWidth = 3,
        borderColor = Theme.lineStrong,
        borderLeftColor = Theme.accent,
        borderRadius = 0,
        children = {
            UI.Label {
                text = string.format("%02d / %02d", stepIndex, #STEPS),
                fontSize = 8,
                fontColor = Theme.muted,
            },
            UI.Label {
                text = step.title,
                width = "100%",
                fontSize = 18,
                fontWeight = "bold",
                fontColor = Theme.text,
            },
            UI.Label {
                text = step.body,
                width = "100%",
                fontSize = 11,
                lineHeight = 1.5,
                fontColor = Theme.text,
                whiteSpace = "normal",
                wordBreak = "break-word",
            },
            UI.Button {
                text = stepIndex == #STEPS and "开始活着" or "下一步  →",
                width = "100%",
                height = 38,
                marginTop = 2,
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

    local overlayChildren = { masks[1], masks[2], masks[3], masks[4], outline }
    for _, hotspot in ipairs(hotspotOutlines) do table.insert(overlayChildren, hotspot) end
    table.insert(overlayChildren, card)
    table.insert(overlayChildren, UI.Button {
        text = "跳过引导",
        position = "absolute",
        right = 16,
        top = 14,
        width = 78,
        height = 30,
        fontSize = 9,
        backgroundColor = { 13, 42, 35, 235 },
        hoverBackgroundColor = Theme.headerSecondary,
        pressedBackgroundColor = Theme.lineStrong,
        textColor = Theme.textOnDark,
        borderWidth = 1,
        borderColor = Theme.accent,
        borderRadius = 0,
        onClick = function()
            if callbacks.onSkip then callbacks.onSkip() end
        end,
    })

    local root = UI.Panel {
        position = "absolute",
        left = 0, right = 0, top = 0, bottom = 0,
        pointerEvents = "auto",
        children = overlayChildren,
    }

    function root:RefreshTarget(appRoot)
        local target = appRoot and appRoot:FindById(step.targetId) or nil
        local viewportW = UI.GetWidth() or 390
        local viewportH = UI.GetHeight() or 844
        local targetRect = target and target:GetAbsoluteLayoutForHitTest() or {
            x = 12, y = viewportH * 0.28, w = viewportW - 24, h = 120,
        }
        local padding = stepIndex <= 2 and 5 or 3
        local x = math.max(0, targetRect.x - padding)
        local y = math.max(0, targetRect.y - padding)
        local w = math.min(viewportW - x, targetRect.w + padding * 2)
        local h = math.min(viewportH - y, targetRect.h + padding * 2)
        masks[1]:SetStyle({ left = 0, top = 0, width = viewportW, height = y })
        masks[2]:SetStyle({ left = 0, top = y, width = x, height = h })
        masks[3]:SetStyle({ left = x + w, top = y, width = math.max(0, viewportW - x - w), height = h })
        masks[4]:SetStyle({ left = 0, top = y + h, width = viewportW, height = math.max(0, viewportH - y - h) })
        outline:SetStyle({ left = x, top = y, width = w, height = h })

        local estimatedCardH = stepIndex == 1 and 246 or (stepIndex == 2 and 250 or 194)
        local cardTop
        if stepIndex >= 3 then
            cardTop = math.max(60, y - estimatedCardH - 12)
        elseif y + h + estimatedCardH + 12 <= viewportH - 10 then
            cardTop = y + h + 10
        else
            cardTop = math.max(54, y - estimatedCardH - 10)
        end
        card:SetStyle({ top = cardTop })

        if stepIndex == 1 and #hotspotOutlines == 3 then
            local hotspotRects = {
                { left = 0.02, top = 0.10, width = 0.28, height = 0.64 },
                { left = 0.31, top = 0.08, width = 0.57, height = 0.58 },
                { left = 0.43, top = 0.38, width = 0.15, height = 0.43 },
            }
            for index, rect in ipairs(hotspotRects) do
                hotspotOutlines[index]:SetStyle({
                    left = targetRect.x + targetRect.w * rect.left,
                    top = targetRect.y + targetRect.h * rect.top,
                    width = targetRect.w * rect.width,
                    height = targetRect.h * rect.height,
                })
            end
        end
    end

    function root:PlayPulse()
        outline:Animate({
            keyframes = { [0] = { opacity = 0.62 }, [1] = { opacity = 1 } },
            duration = 1.35, easing = "easeInOut", loop = true, direction = "alternate",
        })
        if stepIndex == 1 and #hotspotOutlines == 3 then
            local frames = {
                { [0] = { opacity = 1 }, [0.27] = { opacity = 1 }, [0.33] = { opacity = 0.24 }, [1] = { opacity = 0.24 } },
                { [0] = { opacity = 0.24 }, [0.31] = { opacity = 0.24 }, [0.37] = { opacity = 1 }, [0.60] = { opacity = 1 }, [0.66] = { opacity = 0.24 }, [1] = { opacity = 0.24 } },
                { [0] = { opacity = 0.24 }, [0.64] = { opacity = 0.24 }, [0.70] = { opacity = 1 }, [0.94] = { opacity = 1 }, [1] = { opacity = 0.24 } },
            }
            for index, hotspot in ipairs(hotspotOutlines) do
                hotspot:Animate({ keyframes = frames[index], duration = 4.8,
                    easing = "easeInOut", loop = true })
            end
        end
    end

    return root
end

return MainPageTutorial
