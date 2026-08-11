local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")
local MoneyDisplay = require("ui.MoneyDisplay")

local Components = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 10
    props.whiteSpace = props.whiteSpace or "normal"
    props.wordBreak = props.wordBreak or "break-word"
    return UI.Label(props)
end
Components.Label = Label

local function StatusCell(icon, title, value, money)
    local valueView = money and MoneyDisplay.Amount(value, {
        fontSize = 12, iconSize = 13, fontColor = Theme.accentDark,
    }) or Label(value, { fontSize = 12, fontWeight = "bold" })
    return UI.Panel {
        flexGrow = 1, flexBasis = 0, minWidth = 0, minHeight = 50,
        paddingHorizontal = 4, paddingVertical = 5,
        alignItems = "center", justifyContent = "center", gap = 2,
        children = {
            UI.Panel { flexDirection = "row", alignItems = "center", gap = 4, children = {
                PixelIcon.Build(icon, 11),
                Label(title, { fontSize = 8, fontColor = Theme.muted, whiteSpace = "nowrap" }),
            } },
            valueView,
        },
    }
end

function Components.StatusBar(income, completed, total, used, maximum)
    return UI.Panel {
        width = "100%", minHeight = 52,
        flexDirection = "row", alignItems = "stretch",
        borderBottomWidth = 1, borderBottomColor = Theme.line,
        children = {
            StatusCell(PixelIcon.Paths.liveStatus, "本班收入", income, true),
            UI.Divider { orientation = "vertical", thickness = 1, color = Theme.line, spacing = 0 },
            StatusCell(PixelIcon.Paths.clip, "任务进度",
                string.format("%d / %d", completed, total), false),
            UI.Divider { orientation = "vertical", thickness = 1, color = Theme.line, spacing = 0 },
            StatusCell(PixelIcon.Paths.calendar, "本月兼职",
                string.format("%d / %d", used, maximum), false),
        },
    }
end

function Components.Steps(tasks)
    local currentFound = false
    local children = {}
    for index, task in ipairs(tasks or {}) do
        local current = not task.completed and not currentFound
        if current then currentFound = true end
        table.insert(children, UI.Panel {
            flexGrow = 1, flexBasis = 0, minWidth = 0, minHeight = 43,
            paddingHorizontal = 4, paddingVertical = 4, gap = 2,
            borderBottomWidth = current and 2 or 0,
            borderBottomColor = Theme.accentDark,
            opacity = (not current and not task.completed) and 0.58 or 1,
            children = {
                UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", children = {
                    Label(string.format("%02d", index), { flexGrow = 1, fontSize = 8,
                        fontWeight = "bold", fontColor = current and Theme.accentDark or Theme.muted }),
                    task.completed and Label("✓", { fontSize = 11, fontWeight = "bold",
                        fontColor = Theme.success }) or nil,
                } },
                Label(task.title, { width = "100%", fontSize = 8, fontWeight = current and "bold" or nil,
                    textAlign = "center", whiteSpace = "normal", maxLines = 2 }),
                Label(task.completed and "已完成" or (current and "当前" or "未开始"), {
                    width = "100%", fontSize = 7, textAlign = "center",
                    fontColor = current and Theme.accentDark
                        or (task.completed and Theme.success or Theme.disabled),
                }),
            },
        })
    end
    return UI.Panel {
        width = "100%", flexDirection = "row", gap = 4,
        borderBottomWidth = 1, borderBottomColor = Theme.line,
        children = children,
    }
end

local TASK_PRESENTATION = {
    GYM_ORGANIZE = { icon = PixelIcon.Paths.gym, area = "自由重量区", tag = "普通",
        intro = "几只器械被放错了位置。" },
    GYM_PATROL = { icon = PixelIcon.Paths.warning, area = "训练区", tag = "异常",
        intro = "训练区发现一处需要处理的情况。" },
    GYM_FRONT_DESK = { icon = PixelIcon.Paths.clip, area = "前台", tag = "普通",
        intro = "一名会员来到前台。" },
}

local function PromptArea(task)
    local item = task.prompt and task.prompt.item or ""
    local area = item:match("^(.-)%s*⚠")
    if area and area ~= "" then return area end
    if item:find("失物", 1, true) then return "失物招领" end
    if item:find("毛巾", 1, true) then return "会员服务" end
    if item:find("签到", 1, true) then return "入场登记" end
    return (TASK_PRESENTATION[task.type] or {}).area or "馆务区"
end

function Components.TaskPanel(task, encounter)
    local presentation = TASK_PRESENTATION[task.type] or TASK_PRESENTATION.GYM_FRONT_DESK
    local hasNpc = encounter and encounter.taskId == task.id
    local promptItem = task.prompt and task.prompt.item or "馆务任务"
    local tag = hasNpc and "NPC"
        or (promptItem:find("失物", 1, true) and "失物" or presentation.tag)
    local body = {
        UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
            children = {
                UI.Panel { width = 42, height = 42, flexShrink = 0,
                    justifyContent = "center", alignItems = "center",
                    children = { PixelIcon.Build(presentation.icon, 25) } },
                UI.Panel { flexGrow = 1, minWidth = 0, gap = 3, children = {
                    UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", gap = 7,
                        children = {
                            Label(task.title .. " · " .. PromptArea(task), {
                                flexGrow = 1, minWidth = 0, fontSize = 13, fontWeight = "bold",
                                whiteSpace = "normal", maxLines = 2,
                            }),
                            Label(tag, { fontSize = 8,
                                fontColor = tag == "异常" and Theme.accentDark
                                    or (tag == "NPC" and Theme.accentDark or Theme.muted) }),
                        } },
                    Label(presentation.intro or task.intro, { width = "100%", fontSize = 9, fontColor = Theme.muted,
                        whiteSpace = "normal", maxLines = 2 }),
                } },
            } },
        Label("当前对象：" .. promptItem:gsub("%s*⚠", ""), {
            width = "100%", fontSize = 9, fontWeight = "bold", fontColor = Theme.info,
            whiteSpace = "normal", wordBreak = "break-word",
        }),
        Label(task.prompt and task.prompt.question or "处理当前馆务任务。", {
            width = "100%", fontSize = 11, whiteSpace = "normal", wordBreak = "break-word",
        }),
    }
    if hasNpc then
        table.insert(body, UI.Panel { width = "100%", paddingLeft = 8, paddingVertical = 4, gap = 3,
            borderLeftWidth = 3, borderLeftColor = Theme.accent,
            children = {
                Label("兼职时遇见了一位熟人", { fontSize = 8, fontColor = Theme.accentDark,
                    fontWeight = "bold" }),
                Label(table.concat(encounter.lines or {}, "\n"), {
                    width = "100%", fontSize = 9, lineHeight = 1.25,
                    whiteSpace = "normal", wordBreak = "break-word", maxLines = 6,
                }),
            } })
    end
    return UI.Panel {
        width = "100%", paddingHorizontal = 10, paddingVertical = 9, gap = 8,
        borderWidth = 1, borderColor = Theme.line,
        backgroundColor = Theme.surface,
        children = {
            Label("当前任务", { fontSize = 10, fontWeight = "bold",
                fontColor = Theme.muted }),
            table.unpack(body),
        },
    }
end

local ACTION_STYLES = {
    primary = { bg = Theme.header, hover = Theme.headerSecondary, text = Theme.textOnDark,
        border = Theme.accent, hint = "★ 更稳妥" },
    secondary = { bg = Theme.surface, hover = Theme.surfaceRaised, text = Theme.text,
        border = Theme.lineStrong, hint = "处理更省事" },
    light = { bg = Theme.backgroundSecondary, hover = Theme.surfaceRaised, text = Theme.text,
        border = Theme.line, hint = "暂不处理" },
}

function Components.ActionButton(text, role, onClick)
    local style = ACTION_STYLES[role] or ACTION_STYLES.light
    return UI.Button {
        width = "100%", minHeight = role == "primary" and 48 or 44,
        paddingHorizontal = 10, paddingVertical = 5,
        borderWidth = 1, borderColor = style.border, borderRadius = 0,
        backgroundColor = style.bg, hoverBackgroundColor = style.hover,
        pressedBackgroundColor = Theme.surfaceMuted,
        textColor = style.text,
        children = {
            Label(text, { width = "100%", fontSize = 11, fontWeight = "bold",
                fontColor = style.text, textAlign = "center", whiteSpace = "normal", maxLines = 1 }),
            Label(style.hint, { width = "100%", fontSize = 8,
                fontColor = role == "primary" and Theme.accent or Theme.accentDark,
                textAlign = "center", whiteSpace = "nowrap" }),
        },
        onClick = onClick,
    }
end

function Components.ExitButton(onClick)
    return UI.Button {
        width = "100%", minHeight = 32, paddingHorizontal = 8, paddingVertical = 4,
        borderWidth = 0, borderRadius = 0,
        backgroundColor = { 0, 0, 0, 0 },
        hoverBackgroundColor = Theme.backgroundSecondary,
        children = {
            UI.Panel { width = "100%", flexDirection = "row", justifyContent = "center",
                alignItems = "center", children = {
                    Label("退出本班", { fontSize = 9, fontColor = Theme.muted }),
                } },
            Label("不计入本月兼职，不获得本班工资", {
                width = "100%", fontSize = 7, fontColor = Theme.disabled, textAlign = "center",
            }),
        },
        onClick = onClick,
    }
end

return Components
