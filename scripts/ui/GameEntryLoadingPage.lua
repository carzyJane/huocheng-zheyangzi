local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local GameEntryLoadingPage = {}

-- The entry ritual intentionally covers the expensive first AppView build.
-- 6.5s status phase + 0.9s closing line = about 7.4s minimum total.
GameEntryLoadingPage.MinimumDurationMs = 6500
GameEntryLoadingPage.FinalDurationMs = 900
GameEntryLoadingPage.StatusIntervalMs = 1400

GameEntryLoadingPage.StatusLines = {
    "骨骼连接正常",
    "心肺系统：勉强在线",
    "肌肉记忆：拒绝配合",
    "恢复能力：普通人类水平",
    "腰椎状态：正在假装没事",
    "精力储备：不建议查询",
    "疲劳感知：已被意志暂时屏蔽",
    "身体异常：稍后统一通知",
    "压力来源：数量惊人",
    "工作状态：尚未完全击穿身体",
    "本月事件：正在随机伤害你",
    "财务状况：可以买蛋白粉，也只能买蛋白粉",
    "恋爱可能性：缺少必要数据",
    "自我认知：版本冲突",
    "明天会更好：未经验证",
    "社会评价：无需加载",
    "颅内剧场：灯光已开启",
    "相关人物：正在赶来",
    "健身房八卦：同步中",
    "猫已率先进入场景",
    "本月生活噪音已导入",
}

local function PickLines(count)
    local pool = {}
    for _, line in ipairs(GameEntryLoadingPage.StatusLines) do
        table.insert(pool, line)
    end
    local result = {}
    for _ = 1, math.min(count or 5, #pool) do
        local index = math.random(1, #pool)
        table.insert(result, table.remove(pool, index))
    end
    return result
end

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or { 205, 220, 211, 255 }
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function GameEntryLoadingPage.Build(options)
    options = options or {}
    local viewportWidth = UI.GetWidth() or 600
    if viewportWidth <= 0 then viewportWidth = 600 end
    local isSmall = viewportWidth < 430
    local sceneWidth = math.min(viewportWidth - (isSmall and 18 or 48), 548)
    local sceneHeight = sceneWidth / (780 / 300)
    local selectedLines = options.statusLines or PickLines(5)
    if #selectedLines == 0 then selectedLines = PickLines(5) end
    local visibleLines = {}
    local mainLabel = Label("正在接管这具身体……", {
        width = "100%",
        fontSize = isSmall and 14 or 15,
        fontColor = { 226, 235, 228, 255 },
        textAlign = "center",
        opacity = 0,
    })
    local statusLabel = Label("", {
        width = "100%",
        minHeight = isSmall and 48 or 54,
        fontSize = isSmall and 9 or 10,
        lineHeight = 1.55,
        fontColor = { 120, 148, 135, 255 },
        textAlign = "center",
        whiteSpace = "normal",
        opacity = 0,
    })
    local characterLayer = UI.Panel {
        position = "absolute",
        left = 0,
        right = 0,
        top = 0,
        bottom = 0,
        backgroundImage = options.characterAsset
            or "image/ui/scene/character-neutral.png",
        backgroundFit = "fill",
        opacity = 0,
        pointerEvents = "none",
    }
    local glow = UI.Panel {
        position = "absolute",
        left = "43%",
        top = "38%",
        width = "15%",
        height = "43%",
        borderWidth = 1,
        borderColor = Theme.accent,
        backgroundColor = { 214, 154, 69, 8 },
        opacity = 0,
        pointerEvents = "none",
    }

    local root = UI.Panel {
        width = "100%",
        height = "100%",
        backgroundColor = { 4, 10, 9, 255 },
        justifyContent = "flex-start",
        alignItems = "center",
        paddingTop = isSmall and "18%" or "15%",
        pointerEvents = "auto",
        children = {
            UI.Panel {
                width = sceneWidth,
                height = sceneHeight,
                flexShrink = 0,
                overflow = "hidden",
                backgroundColor = { 4, 10, 9, 255 },
                children = { characterLayer, glow },
            },
            UI.Panel {
                width = sceneWidth,
                minHeight = 118,
                paddingTop = 14,
                paddingHorizontal = 12,
                gap = 12,
                alignItems = "center",
                children = { mainLabel, statusLabel },
            },
            UI.Panel {
                width = 34,
                height = 2,
                marginTop = 10,
                backgroundColor = Theme.accent,
                opacity = 0.55,
                pointerEvents = "none",
            },
        },
    }

    root._lastStatusIndex = 0
    root._finalShown = false

    function root:UpdateLoading(elapsedMs)
        local fade = math.max(0, math.min(1, (elapsedMs - 180) / 360))
        local breath = 0.72 + math.sin(elapsedMs / 340) * 0.12
        characterLayer:SetStyle({ opacity = fade * breath })
        glow:SetStyle({ opacity = fade * (0.22 + math.sin(elapsedMs / 340) * 0.08) })
        mainLabel:SetStyle({ opacity = fade })
        if self._finalShown then return end
        local step = math.floor(
            math.max(0, elapsedMs - 650) / GameEntryLoadingPage.StatusIntervalMs
        ) + 1
        local index = ((step - 1) % #selectedLines) + 1
        if step > self._lastStatusIndex then
            self._lastStatusIndex = step
            table.insert(visibleLines, "· " .. selectedLines[index])
            while #visibleLines > 3 do table.remove(visibleLines, 1) end
            statusLabel:SetText(table.concat(visibleLines, "\n"))
            statusLabel:SetStyle({ opacity = 1, translateY = 0 })
        end
    end

    function root:ShowFinal()
        if self._finalShown then return end
        self._finalShown = true
        mainLabel:SetText("身体已连接。人生请自行处理。")
        mainLabel:SetStyle({ opacity = 1 })
        statusLabel:SetText("颅内剧场：灯光已开启")
        statusLabel:SetStyle({ opacity = 0.78 })
        glow:SetStyle({ opacity = 0.42 })
    end

    return root
end

function GameEntryLoadingPage.BuildFailure(options)
    options = options or {}
    local retryButton = options.onRetry and UI.Button {
        text = "重试读取",
        width = "100%",
        height = 38,
        fontSize = 11,
        backgroundColor = Theme.header,
        hoverBackgroundColor = Theme.headerSecondary,
        pressedBackgroundColor = Theme.lineStrong,
        textColor = Theme.textOnDark,
        borderWidth = 1,
        borderColor = Theme.accent,
        borderRadius = 0,
        onClick = options.onRetry,
    } or nil
    local returnButton = UI.Button {
        text = "返回标题",
        width = "100%",
        height = 36,
        fontSize = 10,
        backgroundColor = Theme.surface,
        hoverBackgroundColor = Theme.surfaceRaised,
        pressedBackgroundColor = Theme.surfaceMuted,
        textColor = Theme.text,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        borderRadius = 0,
        onClick = options.onReturnToTitle,
    }
    local actions = {}
    if retryButton then table.insert(actions, retryButton) end
    table.insert(actions, returnButton)

    return UI.Panel {
        width = "100%",
        height = "100%",
        justifyContent = "center",
        alignItems = "center",
        paddingHorizontal = 20,
        backgroundColor = { 4, 10, 9, 255 },
        children = {
            UI.Panel {
                width = "100%",
                maxWidth = 420,
                paddingHorizontal = 20,
                paddingVertical = 22,
                gap = 10,
                backgroundColor = Theme.surface,
                borderWidth = 1,
                borderColor = Theme.accent,
                borderRadius = 0,
                children = {
                    Label("这次读取没有完成", {
                        width = "100%",
                        fontSize = 15,
                        fontColor = Theme.text,
                    }),
                    Label(options.message or "存档仍保留在上一次可用状态，没有写入本次异常数据。", {
                        width = "100%",
                        fontSize = 10,
                        lineHeight = 1.5,
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                        fontColor = Theme.muted,
                    }),
                    UI.Panel { width = "100%", height = 2, backgroundColor = Theme.accent },
                    UI.Panel { width = "100%", gap = 8, children = actions },
                },
            },
        },
    }
end

return GameEntryLoadingPage
