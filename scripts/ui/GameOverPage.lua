local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local GameOverPage = {}
local GAME_OVER_GOLD = { 166, 111, 32, 255 }

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 12
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function SectionTitle(icon, title, rightText)
    return UI.Panel {
        width = "100%",
        minHeight = 30,
        flexDirection = "row",
        alignItems = "center",
        gap = 7,
        children = {
            Label(icon, { fontSize = 15, fontColor = Theme.lineStrong }),
            Label(title, { flexGrow = 1, fontSize = 14, fontWeight = "bold" }),
            Label(rightText or "", { fontSize = 9, fontColor = Theme.disabled, textAlign = "right" }),
        },
    }
end

local function FramedPanel(children, props)
    props = props or {}
    return UI.Panel {
        width = "100%",
        padding = props.padding or 12,
        gap = props.gap or 9,
        backgroundColor = props.backgroundColor or Theme.surface,
        borderWidth = props.borderWidth or 1,
        borderColor = props.borderColor or Theme.lineStrong,
        borderLeftWidth = props.borderLeftWidth or props.borderWidth or 1,
        borderLeftColor = props.borderLeftColor or props.borderColor or Theme.lineStrong,
        borderRadius = 0,
        children = children,
    }
end

local function BuildHeader()
    return UI.Panel {
        width = "100%",
        height = 64,
        paddingHorizontal = 14,
        flexDirection = "row",
        alignItems = "center",
        backgroundColor = Theme.header,
        borderWidth = 2,
        borderColor = Theme.lineStrong,
        borderRadius = 0,
        children = {
            Label("人生运行终止报告", {
                flexGrow = 1, fontSize = 20, fontWeight = "bold", fontColor = Theme.textOnDark,
            }),
            UI.Panel {
                alignItems = "flex-end",
                gap = 1,
                children = {
                    Label("GAME OVER", { fontSize = 10, fontColor = Theme.textOnDark }),
                    Label("☠", { fontSize = 20, fontColor = Theme.accent }),
                },
            },
        },
    }
end

local function BuildVerdict(report)
    return FramedPanel({
        UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center", gap = 12,
            children = {
                UI.Panel {
                    width = 54, height = 54, justifyContent = "center", alignItems = "center",
                    backgroundColor = Theme.header,
                    borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
                    children = { Label("☠", { fontSize = 28, fontColor = Theme.textOnDark }) },
                },
                UI.Panel {
                    flexGrow = 1, gap = 5,
                    children = {
                        Label("死亡结论：" .. report.verdictTitle, {
                            width = "100%", fontSize = 17, fontWeight = "bold",
                            fontColor = Theme.lineStrong, whiteSpace = "normal",
                        }),
                        Label("系统判断：" .. report.verdictDescription, {
                            width = "100%", fontSize = 11, fontColor = Theme.muted, whiteSpace = "normal",
                        }),
                    },
                },
            },
        },
        UI.Panel {
            position = "absolute", right = 5, top = 5, width = 8, height = 8,
            borderTopWidth = 3, borderRightWidth = 3,
            borderTopColor = GAME_OVER_GOLD, borderRightColor = GAME_OVER_GOLD,
            pointerEvents = "none",
        },
        UI.Panel {
            position = "absolute", left = 5, bottom = 5, width = 8, height = 8,
            borderLeftWidth = 3, borderBottomWidth = 3,
            borderLeftColor = GAME_OVER_GOLD, borderBottomColor = GAME_OVER_GOLD,
            pointerEvents = "none",
        },
    }, { padding = 14, borderColor = Theme.lineStrong })
end

local function SummaryCell(label, value, icon)
    return UI.Panel {
        flexGrow = 1,
        flexBasis = 0,
        minHeight = 72,
        padding = 10,
        gap = 5,
        backgroundColor = Theme.surface,
        borderWidth = 1,
        borderColor = Theme.line,
        borderRadius = 0,
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center", gap = 6,
                children = {
                    Label(icon, { fontSize = 13, fontColor = Theme.lineStrong }),
                    Label(label, { fontSize = 10, fontColor = Theme.muted }),
                },
            },
            Label(value, {
                width = "100%", fontSize = 15, fontWeight = "bold",
                fontColor = Theme.text, whiteSpace = "normal",
            }),
        },
    }
end

local function BuildSummary(report)
    return FramedPanel({
        SectionTitle("◯", "基础总结"),
        UI.Panel {
            width = "100%", flexDirection = "row", gap = 6,
            children = {
                SummaryCell("最后身份", report.identityLabel or "未登记", "●"),
                SummaryCell("存活时间", string.format("第 %02d 年 %02d 月", report.year, report.month), "▣"),
            },
        },
        UI.Panel {
            width = "100%", flexDirection = "row", gap = 6,
            children = {
                SummaryCell("有效训练", tostring(report.effectiveWorkoutCount or 0) .. " 次", "▰"),
                SummaryCell("关联 NPC", tostring(report.relatedNpcCount or 0) .. " 人", "◆"),
            },
        },
    }, { backgroundColor = Theme.background, padding = 10, gap = 6 })
end

local function BuildReplay(report)
    local rows = {}
    for _, item in ipairs(report.replayItems or {}) do
        table.insert(rows, Label("■  " .. item.text, {
            width = "100%", fontSize = 11, fontColor = Theme.textOnDark, whiteSpace = "normal",
        }))
    end
    if #rows == 0 then
        table.insert(rows, Label("■  事故发生得很干净，系统只来得及记录本人停止响应。", {
            fontSize = 11, fontColor = Theme.textOnDark, whiteSpace = "normal",
        }))
    end
    return FramedPanel({
        SectionTitle("▣", "事故回放", "REC ●"),
        UI.Panel {
            width = "100%",
            minHeight = 100,
            padding = 12,
            flexDirection = "row",
            gap = 8,
            backgroundColor = Theme.header,
            borderWidth = 1,
            borderColor = Theme.lineStrong,
            borderRadius = 0,
            children = {
                UI.Panel { flexGrow = 1, gap = 8, children = rows },
                UI.Panel {
                    width = 58, justifyContent = "center", alignItems = "center",
                    children = {
                        Label("x_x", { fontSize = 18, fontWeight = "bold", fontColor = Theme.surfaceMuted }),
                        Label("▂▆▂", { fontSize = 14, fontColor = Theme.surfaceMuted }),
                    },
                },
            },
        },
    }, { backgroundColor = Theme.background, padding = 10 })
end

local function BuildNpcComment(comment)
    return UI.Panel {
        width = "100%",
        padding = 10,
        flexDirection = "row",
        alignItems = "flex-start",
        gap = 10,
        backgroundColor = Theme.surface,
        borderWidth = 1,
        borderColor = Theme.line,
        borderRadius = 0,
        children = {
            UI.Panel {
                width = 48, height = 48, justifyContent = "center", alignItems = "center",
                backgroundColor = Theme.surfaceRaised,
                borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
                children = { Label(comment.avatar or "?", { fontSize = 19, fontWeight = "bold" }) },
            },
            UI.Panel {
                flexGrow = 1, gap = 4,
                children = {
                    UI.Panel {
                        width = "100%", flexDirection = "row", alignItems = "center", gap = 7,
                        children = {
                            Label(comment.npcName, { fontSize = 14, fontWeight = "bold" }),
                            Label(comment.npcRoleLabel, { fontSize = 9, fontColor = Theme.muted }),
                        },
                    },
                    Label("「" .. comment.comment .. "」", {
                        width = "100%", fontSize = 11, fontColor = Theme.text, whiteSpace = "normal",
                    }),
                },
            },
        },
    }
end

local function BuildNpcComments(report)
    local content = { SectionTitle("▰", "相关人士评价（自动收录）") }
    if #(report.npcComments or {}) == 0 then
        table.insert(content, FramedPanel({
            Label("没有人留下评价。", { fontSize = 13, fontWeight = "bold" }),
            Label("系统推测：可能没人发现你已经不来了。", {
                fontSize = 11, fontColor = Theme.muted, whiteSpace = "normal",
            }),
        }, { borderColor = Theme.line }))
    else
        for _, comment in ipairs(report.npcComments) do
            table.insert(content, BuildNpcComment(comment))
        end
    end
    table.insert(content, Label("部分评价来自与你产生过联系的 NPC。", {
        fontSize = 9, fontColor = Theme.disabled, textAlign = "right",
    }))
    return FramedPanel(content, { backgroundColor = Theme.background, padding = 10, gap = 7 })
end

local function BuildFinalResult(report)
    return FramedPanel({
        SectionTitle("†", "人生结果"),
        Label("—  ☠  " .. report.finalResultTitle .. "  ☠  —", {
            width = "100%", fontSize = 25, fontWeight = "bold",
            fontColor = GAME_OVER_GOLD, textAlign = "center", whiteSpace = "normal",
        }),
        Label(report.finalResultDescription, {
            width = "100%", fontSize = 12, textAlign = "center", whiteSpace = "normal",
        }),
    }, { padding = 14, borderColor = Theme.lineStrong })
end

local function BuildSystemNote(report)
    return UI.Panel {
        width = "100%", padding = 10,
        flexDirection = "row", alignItems = "flex-start", gap = 8,
        backgroundColor = Theme.accentSoft,
        borderWidth = 1, borderColor = GAME_OVER_GOLD, borderRadius = 0,
        children = {
            Label("⚠", { fontSize = 16, fontColor = GAME_OVER_GOLD }),
            UI.Panel {
                flexGrow = 1, gap = 3,
                children = {
                    Label("系统备注", { fontSize = 10, fontWeight = "bold", fontColor = GAME_OVER_GOLD }),
                    Label(report.systemNote, { fontSize = 11, fontColor = Theme.text, whiteSpace = "normal" }),
                },
            },
        },
    }
end

local function BuildHistoryModal(report)
    local rows = {}
    for _, month in ipairs(report.historyRecords or {}) do
        table.insert(rows, UI.Panel {
            width = "100%", paddingVertical = 8, gap = 3,
            borderBottomWidth = 1, borderBottomColor = Theme.line,
            children = {
                Label(string.format("第 %02d 年 %02d 月", month.year or 1, month.month or 1), {
                    fontSize = 11, fontWeight = "bold",
                }),
                Label(string.format("到店 %d 次 / 有效训练 %d 次", month.visits, month.effective), {
                    fontSize = 10, fontColor = Theme.muted,
                }),
                Label(month.eventTitle, {
                    fontSize = 10, fontColor = month.gameOver and GAME_OVER_GOLD or Theme.text,
                }),
            },
        })
    end
    if #rows == 0 then table.insert(rows, Label("本局没有留下可读取的月份记录。", { fontSize = 12 })) end
    local modal = UI.Modal {
        title = "本局记录", size = "md", isOpen = false,
        closeOnOverlay = true, closeOnEscape = true, showCloseButton = true,
        borderRadius = 0,
        children = {
            UI.ScrollView {
                width = "100%", height = 420, scrollY = true, showScrollbar = false,
                children = { UI.Panel { width = "100%", gap = 2, children = rows } },
            },
        },
    }
    modal:SetFooter(UI.Panel {
        width = "100%", alignItems = "flex-end",
        children = {
            UI.Button {
                text = "关闭", width = 88, height = 34, fontSize = 10,
                backgroundColor = Theme.surface, textColor = Theme.text,
                borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
                onClick = function() modal:Close() end,
            },
        },
    })
    return modal
end

function GameOverPage.Build(report, callbacks)
    local historyModal = BuildHistoryModal(report)
    local root = UI.Panel {
        width = "100%",
        gap = 12,
        paddingBottom = 24,
        backgroundColor = Theme.background,
        children = {
            BuildHeader(),
            BuildVerdict(report),
            BuildSummary(report),
            BuildReplay(report),
            BuildNpcComments(report),
            BuildFinalResult(report),
            BuildSystemNote(report),
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 8,
                children = {
                    UI.Button {
                        text = "重新开始", flexGrow = 1, height = 42, fontSize = 12,
                        backgroundColor = Theme.header, textColor = Theme.textOnDark,
                        borderWidth = 1, borderColor = Theme.accent, borderRadius = 0,
                        onClick = function() callbacks.onRestartGame() end,
                    },
                    UI.Button {
                        text = "查看本局记录", flexGrow = 1, height = 42, fontSize = 11,
                        backgroundColor = Theme.surface, textColor = Theme.text,
                        borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
                        onClick = function() historyModal:Open() end,
                    },
                },
            },
            Label("本页面由系统自动生成。部分评价来自与你产生联系的 NPC。", {
                fontSize = 9, fontColor = Theme.disabled, textAlign = "center", marginTop = 4,
            }),
        },
    }
    return { root }, historyModal
end

return GameOverPage
