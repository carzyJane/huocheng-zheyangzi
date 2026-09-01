local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local TrainingProjectService = require("simulation.TrainingProjectService")

local TrainingProjectPanel = {}

local function Text(value, fallback)
    if value == nil then return fallback or "" end
    return tostring(value)
end

local function Label(text, props)
    props = props or {}
    props.text = Text(text)
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function FirstText(...)
    for index = 1, select("#", ...) do
        local value = select(index, ...)
        if value ~= nil and tostring(value) ~= "" then return tostring(value) end
    end
    return ""
end

local function Clamp(value, minimum, maximum)
    local number = tonumber(value) or minimum
    return math.max(minimum, math.min(maximum, number))
end

local function CountText(value)
    local number = tonumber(value)
    if not number then return Text(value, "0") end
    if number == math.floor(number) then return string.format("%d", number) end
    return string.format("%.1f", number)
end

local function StatusChip(text, color, background)
    return UI.Panel {
        flexShrink = 0,
        paddingHorizontal = 5,
        paddingVertical = 2,
        borderWidth = 1,
        borderColor = color,
        borderRadius = 2,
        backgroundColor = background,
        children = {
            Label(text, {
                fontSize = 7,
                fontWeight = "bold",
                fontColor = color,
                maxLines = 1,
                whiteSpace = "nowrap",
                wordBreak = "normal",
            }),
        },
    }
end

local function BuildHeader(title, subtitle, statusText, statusColor, statusBackground)
    local children = {
        UI.Panel {
            width = 27,
            height = 27,
            flexShrink = 0,
            justifyContent = "center",
            alignItems = "center",
            backgroundColor = Theme.header,
            borderRadius = 2,
            children = {
                Label("训", {
                    fontSize = 11,
                    fontWeight = "bold",
                    fontColor = Theme.textOnDark,
                    maxLines = 1,
                }),
            },
        },
        UI.Panel {
            flexGrow = 1,
            minWidth = 0,
            gap = 2,
            children = {
                Label(title, {
                    width = "100%",
                    fontSize = 13,
                    fontWeight = "bold",
                    whiteSpace = "normal",
                    wordBreak = "break-word",
                    maxLines = 2,
                }),
                subtitle and subtitle ~= "" and Label(subtitle, {
                    width = "100%",
                    fontSize = 8,
                    fontColor = Theme.muted,
                    whiteSpace = "normal",
                    wordBreak = "break-word",
                    maxLines = 2,
                }) or nil,
            },
        },
    }
    if statusText and statusText ~= "" then
        table.insert(children, StatusChip(statusText, statusColor, statusBackground))
    end
    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        gap = 7,
        children = children,
    }
end

local function BuildProgress(value)
    local progress = Clamp(value, 0, 1)
    return UI.Panel {
        width = "100%",
        gap = 4,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 6,
                children = {
                    Label("课题进度", {
                        flexGrow = 1,
                        minWidth = 0,
                        fontSize = 8,
                        fontColor = Theme.muted,
                    }),
                    Label(string.format("%d%%", math.floor(progress * 100 + 0.5)), {
                        flexShrink = 0,
                        fontSize = 8,
                        fontWeight = "bold",
                        fontColor = Theme.accentDark,
                        whiteSpace = "nowrap",
                        wordBreak = "normal",
                    }),
                },
            },
            UI.ProgressBar {
                width = "100%",
                height = 8,
                value = progress,
                max = 1,
                showLabel = false,
                fillColor = Theme.accent,
                backgroundColor = Theme.surfaceMuted,
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                borderRadius = 2,
            },
        },
    }
end

local function BuildPrimaryButton(text, onClick, disabled, description)
    local children = {
        Label(text, {
            width = "100%",
            fontSize = 10,
            fontWeight = "bold",
            textAlign = "center",
            fontColor = disabled and Theme.disabled or Theme.textOnDark,
            whiteSpace = "normal",
            wordBreak = "break-word",
            maxLines = 2,
        }),
    }
    if description and description ~= "" then
        table.insert(children, Label(description, {
            width = "100%",
            fontSize = 8,
            textAlign = "center",
            fontColor = disabled and Theme.disabled or Theme.accentSoft,
            whiteSpace = "normal",
            wordBreak = "break-word",
            maxLines = 2,
        }))
    end
    return UI.Button {
        width = "100%",
        minHeight = description and description ~= "" and 52 or 40,
        paddingHorizontal = 9,
        paddingVertical = 7,
        gap = 2,
        disabled = disabled == true,
        backgroundColor = disabled and Theme.surfaceMuted or Theme.header,
        disabledBackgroundColor = Theme.surfaceMuted,
        hoverBackgroundColor = Theme.headerSecondary,
        pressedBackgroundColor = Theme.lineStrong,
        borderWidth = 1,
        borderColor = disabled and Theme.line or Theme.accent,
        borderRadius = 2,
        onClick = onClick,
        children = children,
    }
end

local function RecordParts(record, index)
    if type(record) ~= "table" then
        return Text(record, string.format("训练记录 %d", index)), ""
    end
    local title = FirstText(record.title, record.label, record.name, record.phaseTitle)
    local detail = FirstText(record.text, record.description, record.detail, record.statusText, record.status)
    if title == "" then title = string.format("训练记录 %d", index) end
    return title, detail
end

local function BuildRecords(records)
    if type(records) ~= "table" or #records == 0 then return nil end
    local children = {
        Label("课题记录", {
            width = "100%",
            fontSize = 9,
            fontWeight = "bold",
            fontColor = Theme.muted,
        }),
    }
    local startIndex = math.max(1, #records - 2)
    for index = startIndex, #records do
        local title, detail = RecordParts(records[index], index)
        local recordChildren = {
            Label(title, {
                width = "100%",
                fontSize = 9,
                fontWeight = "bold",
                whiteSpace = "normal",
                wordBreak = "break-word",
                maxLines = 2,
            }),
        }
        if detail ~= "" then
            table.insert(recordChildren, Label(detail, {
                width = "100%",
                fontSize = 8,
                fontColor = Theme.muted,
                whiteSpace = "normal",
                wordBreak = "break-word",
                maxLines = 2,
            }))
        end
        table.insert(children, UI.Panel {
            width = "100%",
            paddingHorizontal = 7,
            paddingVertical = 5,
            gap = 2,
            backgroundColor = Theme.backgroundSecondary,
            borderLeftWidth = 2,
            borderLeftColor = Theme.lineStrong,
            children = recordChildren,
        })
    end
    return UI.Panel { width = "100%", gap = 4, children = children }
end

local function BuildMetric(label, value, suffix)
    return UI.Panel {
        flexGrow = 1,
        flexBasis = 0,
        minWidth = 0,
        paddingHorizontal = 7,
        paddingVertical = 5,
        gap = 2,
        backgroundColor = Theme.backgroundSecondary,
        children = {
            Label(label, {
                width = "100%",
                fontSize = 7,
                fontColor = Theme.muted,
                whiteSpace = "normal",
                wordBreak = "break-word",
                maxLines = 2,
            }),
            Label(CountText(value) .. suffix, {
                width = "100%",
                fontSize = 11,
                fontWeight = "bold",
                fontColor = Theme.accentDark,
                whiteSpace = "normal",
                wordBreak = "break-word",
                maxLines = 2,
            }),
        },
    }
end

local function BuildActions(actions, onChoose)
    if type(actions) ~= "table" or #actions == 0 then return nil end
    local children = {
        Label("本阶段选择", {
            width = "100%",
            fontSize = 9,
            fontWeight = "bold",
            fontColor = Theme.muted,
        }),
    }
    for _, action in ipairs(actions) do
        if type(action) == "table" then
            local actionId = action.id
            local label = FirstText(action.label, action.title, action.text, "继续训练")
            local description = FirstText(action.description, action.detail, action.hint)
            local disabled = action.disabled == true or actionId == nil or onChoose == nil
            local onClick = nil
            if not disabled then
                onClick = function() onChoose(actionId) end
            end
            table.insert(children, BuildPrimaryButton(label, onClick, disabled, description))
        end
    end
    if #children == 1 then return nil end
    return UI.Panel { width = "100%", gap = 5, children = children }
end

local function BuildAvailable(viewModel, callbacks)
    local canStart = viewModel.canStart == true
    local onStart = callbacks.onStartTrainingProject
    local children = {
        BuildHeader(viewModel.title, viewModel.subtitle, "可开始", Theme.accentDark, Theme.accentSoft),
        Label(viewModel.intro, {
            width = "100%",
            fontSize = 9,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            wordBreak = "break-word",
            maxLines = 4,
            lineHeight = 1.4,
        }),
        BuildPrimaryButton(viewModel.startLabel or "开始重新开始课题",
            canStart and onStart and function() onStart("restart_training") end or nil,
            not canStart or onStart == nil),
    }
    return children
end

local function BuildActive(viewModel, callbacks)
    local phaseText = string.format("第 %s / %s 阶段", CountText(viewModel.phase), CountText(viewModel.phaseCount))
    local children = {
        BuildHeader(viewModel.title, viewModel.subtitle, "进行中", Theme.accentDark, Theme.accentSoft),
        Label(phaseText, {
            width = "100%",
            fontSize = 8,
            fontWeight = "bold",
            fontColor = Theme.accentDark,
        }),
        Label(viewModel.phaseTitle, {
            width = "100%",
            fontSize = 12,
            fontWeight = "bold",
            whiteSpace = "normal",
            wordBreak = "break-word",
            maxLines = 2,
        }),
        Label(viewModel.phaseDescription, {
            width = "100%",
            fontSize = 9,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            wordBreak = "break-word",
            maxLines = 3,
            lineHeight = 1.4,
        }),
        BuildProgress(viewModel.progressValue),
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            gap = 6,
            children = {
                BuildMetric("有效训练", viewModel.targetEffectiveSessions, " 次"),
                BuildMetric("专项场地", viewModel.locationActions, " 次"),
            },
        },
    }
    if viewModel.statusText and viewModel.statusText ~= "" then
        table.insert(children, UI.Panel {
            width = "100%",
            paddingHorizontal = 7,
            paddingVertical = 5,
            backgroundColor = Theme.surfaceRaised,
            borderLeftWidth = 2,
            borderLeftColor = Theme.accent,
            children = {
                Label(viewModel.statusText, {
                    width = "100%",
                    fontSize = 8,
                    fontColor = Theme.text,
                    whiteSpace = "normal",
                    wordBreak = "break-word",
                    maxLines = 3,
                }),
            },
        })
    end
    if viewModel.chosenActionText and viewModel.chosenActionText ~= "" then
        table.insert(children, UI.Panel {
            width = "100%",
            paddingHorizontal = 7,
            paddingVertical = 5,
            backgroundColor = Theme.accentSoft,
            borderWidth = 1,
            borderColor = Theme.accentDark,
            children = {
                Label("已选择：" .. Text(viewModel.chosenActionText), {
                    width = "100%",
                    fontSize = 9,
                    fontWeight = "bold",
                    fontColor = Theme.accentDark,
                    whiteSpace = "normal",
                    wordBreak = "break-word",
                    maxLines = 2,
                }),
            },
        })
    else
        local actionPanel = BuildActions(viewModel.actions, callbacks.onChooseTrainingProjectAction)
        if actionPanel then table.insert(children, actionPanel) end
    end
    local recordPanel = BuildRecords(viewModel.records)
    if recordPanel then table.insert(children, recordPanel) end
    if viewModel.hint and viewModel.hint ~= "" then
        table.insert(children, Label(viewModel.hint, {
            width = "100%",
            fontSize = 8,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            wordBreak = "break-word",
            maxLines = 3,
            lineHeight = 1.35,
        }))
    end
    return children
end

local function BuildCompleted(viewModel)
    local children = {
        BuildHeader(viewModel.title, nil, "已完成", Theme.success, Theme.surfaceRaised),
        Label(viewModel.endingTitle, {
            width = "100%",
            fontSize = 12,
            fontWeight = "bold",
            fontColor = Theme.success,
            whiteSpace = "normal",
            wordBreak = "break-word",
            maxLines = 2,
        }),
        Label(viewModel.endingText, {
            width = "100%",
            fontSize = 9,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            wordBreak = "break-word",
            maxLines = 4,
            lineHeight = 1.4,
        }),
        BuildProgress(viewModel.progressValue == nil and 1 or viewModel.progressValue),
    }
    local recordPanel = BuildRecords(viewModel.records)
    if recordPanel then table.insert(children, recordPanel) end
    return children
end

function TrainingProjectPanel.Build(state, ledger, callbacks)
    callbacks = callbacks or {}
    local viewModel = TrainingProjectService.GetViewModel(state, ledger)
    if not viewModel then return nil end

    local children
    if viewModel.status == "AVAILABLE" then
        children = BuildAvailable(viewModel, callbacks)
    elseif viewModel.status == "ACTIVE" then
        children = BuildActive(viewModel, callbacks)
    elseif viewModel.status == "COMPLETED" then
        children = BuildCompleted(viewModel)
    else
        return nil
    end

    return UI.Panel {
        id = "training-project-panel",
        width = "100%",
        paddingHorizontal = 10,
        paddingVertical = 10,
        gap = 8,
        backgroundColor = Theme.surface,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        borderLeftWidth = 3,
        borderLeftColor = Theme.accent,
        borderRadius = 3,
        children = children,
    }
end

return TrainingProjectPanel
