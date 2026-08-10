local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")

local GameOverPage = {}

local GAME_OVER_GOLD = { 166, 111, 32, 255 }
local REPLAY_DECORATION_TINT = { 194, 209, 199, 178 }

-- 游戏结束页只使用这一套尺寸，避免各模块自行决定留白。
local LAYOUT = {
    pagePaddingX = 11,
    pagePaddingBottom = 28,
    sectionGap = 18,
    sectionPadding = 14,
    cardPaddingX = 14,
    cardPaddingY = 12,
    titleGap = 10,
    contentGap = 8,
}

local TYPE = {
    mainTitle = 21,
    verdictTitle = 15,
    sectionTitle = 13.5,
    summaryValue = 14.25,
    body = 11.25,
    replay = 10.5,
    helper = 9,
}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or TYPE.body
    props.lineHeight = props.lineHeight or 1.5
    return UI.Label(props)
end

local function DestroyChildren(widget)
    local children = widget:GetChildren()
    while #children > 0 do children[#children]:Destroy() end
end

local function PixelMarker(color)
    color = color or Theme.lineStrong
    return UI.Panel {
        width = 16,
        height = 16,
        flexShrink = 0,
        justifyContent = "center",
        alignItems = "center",
        borderWidth = 1,
        borderColor = color,
        borderRadius = 0,
        children = {
            UI.Panel {
                width = 5,
                height = 5,
                backgroundColor = color,
                borderRadius = 0,
            },
        },
    }
end

local function SectionTitle(title, rightText, color, iconPath)
    color = color or Theme.lineStrong
    return UI.Panel {
        width = "100%",
        minHeight = 24,
        flexDirection = "row",
        alignItems = "center",
        gap = LAYOUT.titleGap,
        children = {
            iconPath and UI.Panel {
                width = 22,
                height = 22,
                flexShrink = 0,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = Theme.backgroundSecondary,
                borderWidth = 1,
                borderColor = Theme.line,
                borderRadius = 0,
                children = { PixelIcon.Build(iconPath, 16) },
            } or PixelMarker(color),
            Label(title, {
                minWidth = 0,
                flexGrow = 1,
                flexShrink = 1,
                fontSize = TYPE.sectionTitle,
                lineHeight = 1.35,
                fontWeight = "bold",
                fontColor = color,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
            rightText and Label(rightText, {
                flexShrink = 0,
                fontSize = TYPE.helper,
                lineHeight = 1.2,
                fontColor = Theme.disabled,
                textAlign = "right",
            }) or nil,
        },
    }
end

local function Card(children, props)
    props = props or {}
    return UI.Panel {
        width = "100%",
        minHeight = props.minHeight,
        paddingHorizontal = props.paddingHorizontal or LAYOUT.cardPaddingX,
        paddingVertical = props.paddingVertical or LAYOUT.cardPaddingY,
        gap = props.gap or LAYOUT.contentGap,
        flexDirection = props.flexDirection,
        alignItems = props.alignItems,
        backgroundColor = props.backgroundColor or Theme.surface,
        borderWidth = props.borderWidth == nil and 1 or props.borderWidth,
        borderColor = props.borderColor or Theme.line,
        borderLeftWidth = props.borderLeftWidth,
        borderLeftColor = props.borderLeftColor,
        borderRadius = 0,
        position = props.position,
        children = children,
    }
end

local function Section(children, props)
    props = props or {}
    return UI.Panel {
        width = "100%",
        paddingLeft = LAYOUT.sectionPadding,
        gap = props.gap or LAYOUT.contentGap,
        borderLeftWidth = 1,
        borderLeftColor = props.borderColor or Theme.line,
        children = children,
    }
end

local function BuildHeader(report)
    local completed = report.isVoluntaryCompletion == true
    return UI.Panel {
        width = "100%",
        minHeight = 96,
        paddingHorizontal = 18,
        paddingVertical = 18,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "space-between",
        gap = 14,
        backgroundColor = Theme.header,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        borderRadius = 0,
        children = {
            Label(completed and "人生完成报告" or "人生运行终止报告", {
                minWidth = 0,
                flexGrow = 1,
                flexShrink = 1,
                fontSize = TYPE.mainTitle,
                lineHeight = 1.25,
                fontWeight = "bold",
                fontColor = Theme.textOnDark,
                whiteSpace = "normal",
            }),
            UI.Panel {
                flexShrink = 0,
                alignItems = "center",
                gap = 4,
                children = {
                    Label(completed and "LIFE COMPLETE" or "GAME OVER", {
                        fontSize = TYPE.helper,
                        lineHeight = 1.2,
                        fontColor = Theme.textOnDark,
                    }),
                    Label(completed and "◇" or "☠", {
                        fontSize = 18,
                        lineHeight = 1,
                        fontColor = GAME_OVER_GOLD,
                    }),
                },
            },
        },
    }
end

local function BuildVerdict(report)
    local completed = report.isVoluntaryCompletion == true
    return UI.Panel {
        width = "100%",
        minHeight = 112,
        flexDirection = "row",
        alignItems = "stretch",
        backgroundColor = Theme.surface,
        borderWidth = 1,
        borderColor = Theme.line,
        borderRadius = 0,
        position = "relative",
        children = {
            UI.Panel {
                width = 72,
                minHeight = 112,
                flexShrink = 0,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = Theme.header,
                children = {
                    Label(completed and "◇" or "☠", {
                        fontSize = 27,
                        lineHeight = 1,
                        fontColor = GAME_OVER_GOLD,
                    }),
                },
            },
            UI.Panel {
                minWidth = 0,
                flexGrow = 1,
                flexShrink = 1,
                justifyContent = "center",
                paddingHorizontal = 16,
                paddingVertical = 14,
                gap = 7,
                children = {
                    Label((completed and "人生结论：" or "死亡结论：") .. report.verdictTitle, {
                        width = "100%",
                        flexShrink = 0,
                        fontSize = TYPE.verdictTitle,
                        lineHeight = 1.35,
                        fontWeight = "bold",
                        fontColor = Theme.lineStrong,
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                    }),
                    Label("系统判断：" .. report.verdictDescription, {
                        width = "100%",
                        flexShrink = 0,
                        fontSize = TYPE.body,
                        lineHeight = 1.6,
                        fontColor = Theme.muted,
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                    }),
                },
            },
            UI.Panel {
                position = "absolute",
                right = 5,
                top = 5,
                width = 6,
                height = 6,
                borderTopWidth = 2,
                borderRightWidth = 2,
                borderTopColor = GAME_OVER_GOLD,
                borderRightColor = GAME_OVER_GOLD,
                pointerEvents = "none",
            },
            UI.Panel {
                position = "absolute",
                left = 5,
                bottom = 5,
                width = 6,
                height = 6,
                borderLeftWidth = 2,
                borderBottomWidth = 2,
                borderLeftColor = GAME_OVER_GOLD,
                borderBottomColor = GAME_OVER_GOLD,
                pointerEvents = "none",
            },
        },
    }
end

local function FormatIdentity(report)
    local identity = report.identityLabel or "未登记"
    local primary, secondary = identity:match("^(.-)%s*/%s*(.+)$")
    if primary and secondary then
        return primary .. "\n/ " .. secondary
    end
    if report.subIdentityLabel and not identity:find(report.subIdentityLabel, 1, true) then
        return identity .. "\n/ " .. report.subIdentityLabel
    end
    return identity
end

local function SummaryCell(label, value, helper)
    return UI.Panel {
        width = 0,
        flexGrow = 1,
        flexBasis = 0,
        minHeight = 102,
        paddingHorizontal = LAYOUT.cardPaddingX,
        paddingVertical = LAYOUT.cardPaddingY,
        gap = 8,
        backgroundColor = { 237, 243, 238, 120 },
        borderWidth = 1,
        borderColor = Theme.line,
        borderRadius = 0,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 7,
                children = {
                    PixelMarker(Theme.lineStrong),
                    Label(label, {
                        minWidth = 0,
                        flexGrow = 1,
                        flexShrink = 1,
                        fontSize = TYPE.helper,
                        lineHeight = 1.3,
                        fontColor = Theme.muted,
                    }),
                },
            },
            Label(value, {
                width = "100%",
                flexShrink = 0,
                fontSize = TYPE.summaryValue,
                lineHeight = 1.4,
                fontWeight = "bold",
                fontColor = Theme.text,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
            helper and Label(helper, {
                width = "100%",
                fontSize = TYPE.helper,
                lineHeight = 1.35,
                fontColor = Theme.disabled,
                whiteSpace = "normal",
            }) or nil,
        },
    }
end

local function BuildSummary(report)
    return Section({
        SectionTitle("01　基础总结", nil, nil, PixelIcon.Paths.clip),
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            gap = 8,
            children = {
                SummaryCell("姓名 / 最后身份", string.format(
                    "%s\n%s",
                    report.playerName or "本人",
                    FormatIdentity(report)
                )),
                SummaryCell(
                    "存活时间",
                    string.format("第 %02d 年 %02d 月", report.year, report.month),
                    string.format("本次人生共运行 %d 个月", report.totalMonths or 1)
                ),
            },
        },
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            gap = 8,
            children = {
                SummaryCell("有效训练", tostring(report.effectiveWorkoutCount or 0) .. " 次", "身体真正记住的训练"),
                SummaryCell("关联人物", tostring(report.relatedNpcCount or 0) .. " 人", "曾与你产生联系"),
            },
        },
    })
end

local function BuildFinalBodyState(report)
    local body = report.finalBodyState or {}
    local rows = {}
    for _, item in ipairs({
        { "健康", body.health or 0, body.healthLabel or "未记录" },
        { "精力", body.energy or 0, body.energyLabel or "未记录" },
        { "压力", body.stress or 0, body.stressLabel or "未记录" },
    }) do
        table.insert(rows, UI.Panel {
            width = "100%",
            minHeight = 30,
            paddingHorizontal = 10,
            flexDirection = "row",
            alignItems = "center",
            borderBottomWidth = 1,
            borderBottomColor = Theme.line,
            children = {
                Label(item[1], { width = 50, fontSize = 10, fontColor = Theme.muted }),
                Label(tostring(item[2]), {
                    width = 42, fontSize = 12, fontWeight = "bold",
                }),
                Label(item[3], {
                    flexGrow = 1, minWidth = 0, fontSize = 10,
                    fontColor = Theme.text, textAlign = "right",
                }),
            },
        })
    end
    return Section({
        SectionTitle("03　身体最后状态", nil, nil, PixelIcon.Paths.bodyType),
        UI.Panel {
            width = "100%",
            backgroundColor = Theme.surface,
            borderWidth = 1,
            borderColor = Theme.line,
            children = rows,
        },
        Label(body.comment or "身体已经退出，计划表仍然保持满勤。", {
            width = "100%",
            paddingHorizontal = 10,
            paddingVertical = 8,
            fontSize = TYPE.body,
            lineHeight = 1.5,
            fontColor = Theme.text,
            whiteSpace = "normal",
        }),
    })
end

local function ReplayRow(text, darkBackground)
    return UI.Panel {
        width = "100%",
        minWidth = 0,
        flexDirection = "row",
        alignItems = "flex-start",
        gap = 10,
        children = {
            UI.Panel {
                width = 7,
                height = 7,
                marginTop = 5,
                flexShrink = 0,
                backgroundColor = Theme.surfaceMuted,
                borderRadius = 0,
            },
            Label(text, {
                minWidth = 0,
                flexGrow = 1,
                flexShrink = 0,
                fontSize = TYPE.replay,
                lineHeight = 1.55,
                fontColor = darkBackground == false and Theme.text or Theme.textOnDark,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
        },
    }
end

local function BuildReplay(report)
    local rows = {}
    for _, item in ipairs(report.replayItems or {}) do
        table.insert(rows, ReplayRow(item.text, true))
    end
    if #rows == 0 then
        table.insert(rows, ReplayRow(string.format(
            "事故发生得很干净，系统只来得及记录%s停止响应。",
            report.playerName or "本人"
        )))
    end
    local replayChildren = {}
    for _, row in ipairs(rows) do table.insert(replayChildren, row) end
    table.insert(replayChildren, UI.Panel {
        position = "absolute",
        right = 18,
        bottom = 10,
        width = 45,
        height = 65,
        backgroundImage = "image/ui/scene/character-exhausted.png",
        backgroundFit = "contain",
        imageTint = REPLAY_DECORATION_TINT,
        pointerEvents = "none",
    })
    return Section({
        SectionTitle("02　事故回放", "REC ●", nil, PixelIcon.Paths.clock),
        UI.Panel {
            width = "100%",
            minHeight = 100,
            paddingLeft = 18,
            paddingRight = 72,
            paddingVertical = 14,
            gap = 9,
            position = "relative",
            backgroundColor = Theme.header,
            borderWidth = 1,
            borderColor = Theme.lineStrong,
            borderRadius = 0,
            children = replayChildren,
        },
    })
end

local function BuildNpcComment(comment)
    -- reportVersion=2 的早期存档曾把 portrait 路径写进 avatar；继续兼容，
    -- 但绝不能再把资源路径交给 Label，否则会逐字符换行并溢出整页。
    local portrait = comment.portrait
    if not portrait and type(comment.avatar) == "string"
        and comment.avatar:find("/", 1, true) then
        portrait = comment.avatar
    end
    local avatarText = comment.avatarText
        or (not portrait and comment.avatar)
        or (comment.npcName and comment.npcName:sub(1, 3))
        or "?"
    local avatarChildren = {}
    if not portrait then
        table.insert(avatarChildren, Label(avatarText, {
            fontSize = 16,
            lineHeight = 1,
            fontWeight = "bold",
        }))
    end
    return Card({
        UI.Panel {
            width = 42,
            height = 42,
            flexShrink = 0,
            justifyContent = "center",
            alignItems = "center",
            backgroundColor = Theme.surfaceRaised,
            backgroundImage = portrait,
            backgroundFit = portrait and "cover" or nil,
            borderWidth = 1,
            borderColor = Theme.lineStrong,
            borderRadius = 0,
            overflow = "hidden",
            children = avatarChildren,
        },
        UI.Panel {
            minWidth = 0,
            flexGrow = 1,
            flexShrink = 1,
            gap = 5,
            children = {
                UI.Panel {
                    width = "100%",
                    flexDirection = "row",
                    alignItems = "center",
                    gap = 7,
                    children = {
                        Label(comment.npcName, {
                            flexShrink = 1,
                            fontSize = 12,
                            lineHeight = 1.3,
                            fontWeight = "bold",
                        }),
                        Label(comment.npcRoleLabel .. " · "
                            .. (comment.relationshipLabel or "普通关系"), {
                            flexShrink = 1,
                            fontSize = TYPE.helper,
                            lineHeight = 1.3,
                            fontColor = Theme.muted,
                        }),
                    },
                },
                Label("「" .. comment.comment .. "」", {
                    width = "100%",
                    flexShrink = 0,
                    fontSize = TYPE.body,
                    lineHeight = 1.6,
                    fontColor = Theme.text,
                    whiteSpace = "normal",
                    wordBreak = "break-word",
                }),
            },
        },
    }, { gap = 10, flexDirection = "row", alignItems = "flex-start" })
end

local function BuildNpcComments(report)
    local content = { SectionTitle("04　关联人士评价", nil, nil, PixelIcon.Paths.relationship) }
    if #(report.npcComments or {}) == 0 then
        table.insert(content, UI.Panel {
            width = "100%",
            minHeight = 94,
            padding = 16,
            justifyContent = "center",
            gap = 10,
            backgroundColor = Theme.surface,
            borderLeftWidth = 2,
            borderLeftColor = Theme.line,
            children = {
                Label(report.isVoluntaryCompletion and "这一刻没有收到人物评价。"
                    or "本次终止没有收到人物评价。", {
                    fontSize = TYPE.body,
                    lineHeight = 1.5,
                    fontWeight = "bold",
                }),
                Label("没有人及时知道这件事。", {
                    width = "100%",
                    flexShrink = 0,
                    fontSize = TYPE.helper,
                    lineHeight = 1.5,
                    fontColor = Theme.disabled,
                    whiteSpace = "normal",
                }),
            },
        })
    else
        for _, comment in ipairs(report.npcComments) do
            table.insert(content, BuildNpcComment(comment))
        end
    end
    table.insert(content, Label("部分评价来自曾与你产生联系的人。", {
        width = "100%",
        fontSize = TYPE.helper,
        lineHeight = 1.5,
        fontColor = Theme.disabled,
        textAlign = "right",
        whiteSpace = "normal",
    }))
    return Section(content, { gap = 8 })
end

local function BuildLegacyRecords(report)
    local rows = {}
    for _, text in ipairs(report.legacyRecords or {}) do
        table.insert(rows, ReplayRow(text, false))
    end
    return Section({
        SectionTitle("05　遗留记录", nil, nil, PixelIcon.Paths.clip),
        Card(#rows > 0 and rows or {
            Label("没有留下足够稳定的生活痕迹。", { fontSize = TYPE.body }),
        }, { gap = 8 }),
    })
end

local function GoldDivider()
    return UI.Panel {
        width = 0,
        minWidth = 18,
        flexGrow = 1,
        height = 1,
        backgroundColor = GAME_OVER_GOLD,
    }
end

local function BuildFinalResult(report)
    return Card({
        SectionTitle("06　人生结果", nil, GAME_OVER_GOLD),
        Label(string.format(
            "%s完成了 %d 次有效训练。",
            report.playerName or "本人", report.effectiveWorkoutCount or 0
        ), {
            width = "100%",
            flexShrink = 0,
            fontSize = 15,
            fontWeight = "bold",
            lineHeight = 1.5,
            whiteSpace = "normal",
            wordBreak = "break-word",
        }),
        Label(report.lifeResultComment or "身体停止运行，人生进度保留至此。", {
            width = "100%", fontSize = TYPE.body, lineHeight = 1.6,
            fontColor = Theme.muted, whiteSpace = "normal",
        }),
    }, {
        paddingHorizontal = 16,
        paddingVertical = 18,
        gap = 8,
        borderColor = { 73, 106, 98, 90 },
    })
end

local function BuildSystemNote(report)
    return UI.Panel {
        width = "100%",
        paddingHorizontal = 14,
        paddingVertical = 12,
        flexDirection = "row",
        alignItems = "flex-start",
        gap = 10,
        backgroundColor = Theme.surfaceRaised,
        borderWidth = 1,
        borderColor = Theme.line,
        borderLeftWidth = 3,
        borderLeftColor = GAME_OVER_GOLD,
        borderRadius = 0,
        children = {
            UI.Panel {
                width = 20,
                height = 20,
                flexShrink = 0,
                justifyContent = "center",
                alignItems = "center",
                borderWidth = 1,
                borderColor = GAME_OVER_GOLD,
                children = {
                    Label("!", {
                        fontSize = 11,
                        lineHeight = 1,
                        fontWeight = "bold",
                        fontColor = GAME_OVER_GOLD,
                    }),
                },
            },
            UI.Panel {
                minWidth = 0,
                flexGrow = 1,
                flexShrink = 1,
                gap = 4,
                children = {
                    Label("07　最终评语", {
                        fontSize = TYPE.helper,
                        lineHeight = 1.3,
                        fontWeight = "bold",
                        fontColor = GAME_OVER_GOLD,
                    }),
                    Label(report.finalRemark or report.systemNote, {
                        width = "100%",
                        flexShrink = 0,
                        fontSize = TYPE.body,
                        lineHeight = 1.55,
                        fontColor = Theme.text,
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                    }),
                },
            },
        },
    }
end

local function BuildHistoryModal(report)
    local history = report.historyRecords or {}
    local rowsPanel = UI.Panel { width = "100%", gap = 2 }
    local pageSize = 6
    local totalPages = math.max(1, math.ceil(#history / pageSize))
    local pageStatus = totalPages > 1 and Label("", {
        flexGrow = 1,
        fontSize = 9,
        fontColor = Theme.muted,
    }) or nil

    local function RenderPage(page)
        DestroyChildren(rowsPanel)
        if #history == 0 then
            rowsPanel:AddChild(Label("本局没有留下可读取的月份记录。", {
                fontSize = 12,
            }))
            if pageStatus then pageStatus:SetText("0 条记录") end
            return
        end
        local firstOffset = (page - 1) * pageSize
        local lastOffset = math.min(#history - 1, firstOffset + pageSize - 1)
        for offset = firstOffset, lastOffset do
            local month = history[#history - offset]
            rowsPanel:AddChild(UI.Panel {
                width = "100%",
                paddingVertical = 8,
                gap = 3,
                borderBottomWidth = 1,
                borderBottomColor = Theme.line,
                children = {
                    Label(string.format(
                        "第 %02d 年 %02d 月",
                        month.year or 1,
                        month.month or 1
                    ), {
                        fontSize = 11,
                        fontWeight = "bold",
                    }),
                    Label(string.format(
                        "到店 %d 次 / 有效训练 %d 次",
                        month.visits or 0,
                        month.effective or 0
                    ), {
                        fontSize = 10,
                        fontColor = Theme.muted,
                    }),
                    Label(month.eventTitle or "无重要事件", {
                        fontSize = 10,
                        fontColor = month.gameOver and GAME_OVER_GOLD or Theme.text,
                    }),
                },
            })
        end
        if pageStatus then
            pageStatus:SetText(string.format(
                "显示 %d–%d / %d",
                firstOffset + 1,
                lastOffset + 1,
                #history
            ))
        end
        UI.MarkLayoutDirty()
    end

    local modalContent = UI.Panel {
        width = "100%",
        height = 420,
        gap = 6,
        children = {
            Label(string.format(
                "人物 %d · 特殊场地 %d · 装备 %d · 身体异常 %d",
                report.relatedNpcCount or 0,
                report.unlockedLocationCount or 0,
                report.ownedItemCount or 0,
                report.injuryCount or 0
            ), {
                width = "100%", paddingVertical = 8,
                fontSize = 10, fontColor = Theme.muted,
                whiteSpace = "normal",
            }),
            UI.ScrollView {
                width = "100%",
                flexGrow = 1,
                flexBasis = 0,
                scrollY = true,
                showScrollbar = false,
                children = { rowsPanel },
            },
        },
    }
    if totalPages > 1 then
        modalContent:AddChild(UI.Panel {
            width = "100%",
            minHeight = 30,
            flexDirection = "row",
            alignItems = "center",
            gap = 8,
            children = {
                pageStatus,
                UI.Pagination.Compact(totalPages, 1, {
                    size = "sm",
                    variant = "text",
                    shape = "square",
                    buttonSize = 24,
                    fontSize = 9,
                    gap = 2,
                    onChange = function(self, page) RenderPage(page) end,
                }),
            },
        })
    end
    RenderPage(1)
    local modal = UI.Modal {
        title = report.isVoluntaryCompletion and "这一生的记录" or "本局记录",
        size = "md",
        isOpen = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        borderRadius = 0,
        children = { modalContent },
    }
    modal:SetFooter(UI.Panel {
        width = "100%",
        alignItems = "flex-end",
        children = {
            UI.Button {
                text = "关闭",
                width = 88,
                height = 34,
                fontSize = 10,
                backgroundColor = Theme.surface,
                textColor = Theme.text,
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                borderRadius = 0,
                onClick = function() modal:Close() end,
            },
        },
    })
    return modal
end

local function BuildActions(callbacks, historyModal)
    return UI.Panel {
        width = "100%",
        gap = 8,
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 8,
                children = {
                    UI.Button {
                        text = "读取存档",
                        width = 0, minHeight = 48, flexGrow = 1, flexBasis = 0,
                        fontSize = 11, backgroundColor = Theme.header,
                        textColor = Theme.textOnDark, borderWidth = 1,
                        borderColor = Theme.header, borderRadius = 0,
                        onClick = function()
                            if callbacks.onLoadGame then callbacks.onLoadGame() end
                        end,
                    },
                    UI.Button {
                        text = "查看完整记录",
                        width = 0, minHeight = 48, flexGrow = 1, flexBasis = 0,
                        fontSize = 11, backgroundColor = Theme.background,
                        textColor = Theme.text, borderWidth = 1,
                        borderColor = Theme.line, borderRadius = 0,
                        onClick = function() historyModal:Open() end,
                    },
                },
            },
            UI.Button {
                text = "返回标题",
                width = "100%", minHeight = 44, fontSize = 11,
                backgroundColor = Theme.surface, textColor = Theme.text,
                borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
                onClick = function()
                    if callbacks.onReturnToTitle then callbacks.onReturnToTitle() end
                end,
            },
        },
    }
end

function GameOverPage.Build(report, callbacks)
    local historyModal = BuildHistoryModal(report)
    local root = UI.Panel {
        width = "100%",
        paddingHorizontal = LAYOUT.pagePaddingX,
        paddingTop = 8,
        paddingBottom = LAYOUT.pagePaddingBottom,
        gap = LAYOUT.sectionGap,
        backgroundColor = Theme.background,
        children = {
            BuildHeader(report),
            BuildVerdict(report),
            BuildSummary(report),
            BuildReplay(report),
            BuildFinalBodyState(report),
            BuildNpcComments(report),
            BuildLegacyRecords(report),
            BuildFinalResult(report),
            BuildSystemNote(report),
            BuildActions(callbacks, historyModal),
            Label(report.isVoluntaryCompletion
                and "这份人生已完整保存，你仍可以回到标题查看存档。"
                or "终止报告不会修改当前存档。", {
                width = "100%",
                flexShrink = 0,
                fontSize = TYPE.helper,
                lineHeight = 1.5,
                fontColor = Theme.disabled,
                textAlign = "center",
                whiteSpace = "normal",
            }),
        },
    }
    return { root }, historyModal
end

return GameOverPage
