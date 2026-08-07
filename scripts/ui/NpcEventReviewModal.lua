local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")
local NpcPresentationData = require("data.NpcPresentationData")
local NpcEventReviewService = require("simulation.NpcEventReviewService")
local TextLayout = require("ui.TextLayout")

local NpcEventReviewModal = {}

local PAGE_SIZE = 5
local RECORD_TEXT_WIDTH = 416
local TYPE_LABELS = {
    INTRO = "初次相遇",
    STORY = "剧情事件",
    CROSS = "共同事件",
    DEEP = "深度事件",
    FINAL = "关系节点",
}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 10
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function DestroyChildren(widget)
    local children = widget:GetChildren()
    while #children > 0 do children[#children]:Destroy() end
end

local function PlainText(text)
    local result = tostring(text or "")
    result = result:gsub('<link url="[^"]+">', ""):gsub("</link>", "")
    result = result:gsub("\r\n", "\n"):gsub("\r", "\n")
    return result:gsub("^%s+", ""):gsub("%s+$", "")
end

local function MonthLabel(absoluteMonth)
    local value = math.max(1, tonumber(absoluteMonth) or 1)
    local year = math.floor((value - 1) / 12) + 1
    local month = ((value - 1) % 12) + 1
    return string.format("第 %02d 年 · %02d 月", year, month)
end

local function BuildRecordRow(record)
    local resolved = NpcEventReviewService.ResolveRecord(record)
    local resultSummary = #(resolved.resultText or {}) > 0
        and table.concat(resolved.resultText, " / ") or "结果未单独记录"
    local detailPanel = UI.Panel {
        width = "100%",
        paddingTop = 8,
        borderTopWidth = 1,
        borderTopColor = Theme.line,
        children = {
            Label(PlainText(resolved.body), {
                width = "100%",
                minHeight = TextLayout.EstimateMinHeight(PlainText(resolved.body), {
                    fontSize = 10,
                    lineHeight = 1.45,
                    availableWidth = RECORD_TEXT_WIDTH,
                }),
                flexShrink = 0,
                paddingBottom = 3,
                fontSize = 10,
                fontColor = Theme.muted,
                verticalAlign = "top",
                whiteSpace = "normal",
                wordBreak = "break-word",
                lineHeight = 1.45,
            }),
        },
    }
    detailPanel:SetVisible(false)
    local expanded = false
    local toggleInProgress = false
    local toggleButton = UI.Button {
        text = "查看当时记录  ↓",
        width = "100%",
        height = 28,
        fontSize = 9,
        textAlign = "right",
        backgroundColor = Theme.surface,
        hoverBackgroundColor = Theme.surfaceRaised,
        pressedBackgroundColor = Theme.backgroundSecondary,
        textColor = Theme.info,
        borderWidth = 0,
        borderRadius = 0,
        onClick = function(self)
            if toggleInProgress then return end
            toggleInProgress = true
            expanded = not expanded
            detailPanel:SetVisible(expanded)
            -- Button:SetText() recalculates width and replaces this button's
            -- percentage width with a fixed pixel width. Inside Modal's
            -- independent Yoga tree that destabilizes the second layout pass
            -- when the detail panel collapses. Button rendering reads props.text
            -- directly, so update the copy without touching layout dimensions;
            -- SetVisible already marks the affected layout dirty.
            self.props.text = expanded and "收起记录  ↑" or "查看当时记录  ↓"
            print(string.format(
                "[NpcEventReviewModal] detail toggled event=%s expanded=%s",
                tostring(resolved.eventId), tostring(expanded)
            ))
            toggleInProgress = false
        end,
    }
    return UI.Panel {
        width = "100%",
        paddingHorizontal = 12,
        paddingVertical = 10,
        gap = 7,
        backgroundColor = Theme.surface,
        borderWidth = 1,
        borderColor = Theme.line,
        borderLeftWidth = 3,
        borderLeftColor = Theme.accentDark,
        borderRadius = 0,
        children = {
            UI.Panel {
                width = "100%",
                minHeight = 18,
                flexDirection = "row",
                alignItems = "center",
                gap = 7,
                children = {
                    PixelIcon.Build(PixelIcon.Paths.clock, 14),
                    Label(MonthLabel(resolved.absoluteMonth), {
                        flexGrow = 1,
                        minWidth = 0,
                        fontSize = 9,
                        fontColor = Theme.muted,
                    }),
                    Label(TYPE_LABELS[resolved.eventType] or "剧情事件", {
                        flexShrink = 0,
                        paddingHorizontal = 6,
                        paddingVertical = 2,
                        fontSize = 8,
                        fontColor = Theme.accentDark,
                        backgroundColor = Theme.accentSoft,
                    }),
                },
            },
            Label(resolved.title, {
                width = "100%",
                minHeight = TextLayout.EstimateMinHeight(resolved.title, {
                    fontSize = 13,
                    lineHeight = 1.4,
                    availableWidth = RECORD_TEXT_WIDTH,
                    fontWeight = "bold",
                }),
                flexShrink = 0,
                fontSize = 13,
                fontWeight = "bold",
                lineHeight = 1.4,
                verticalAlign = "top",
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
            UI.Panel {
                width = "100%",
                paddingHorizontal = 9,
                paddingVertical = 7,
                gap = 3,
                backgroundColor = Theme.backgroundSecondary,
                borderLeftWidth = 2,
                borderLeftColor = Theme.lineStrong,
                children = {
                    Label("你的选择", { fontSize = 8, fontColor = Theme.info }),
                    Label(resolved.choiceText, {
                        width = "100%",
                        minHeight = TextLayout.EstimateMinHeight(resolved.choiceText, {
                            fontSize = 10,
                            lineHeight = 1.45,
                            availableWidth = RECORD_TEXT_WIDTH - 18,
                        }),
                        flexShrink = 0,
                        paddingBottom = 2,
                        fontSize = 10,
                        lineHeight = 1.45,
                        verticalAlign = "top",
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                    }),
                },
            },
            Label("结果：" .. resultSummary, {
                width = "100%",
                minHeight = TextLayout.EstimateMinHeight("结果：" .. resultSummary, {
                    fontSize = 9,
                    lineHeight = 1.45,
                    availableWidth = RECORD_TEXT_WIDTH,
                }),
                flexShrink = 0,
                paddingBottom = 2,
                fontSize = 9,
                lineHeight = 1.45,
                fontColor = Theme.muted,
                verticalAlign = "top",
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
            detailPanel,
            toggleButton,
        },
    }
end

function NpcEventReviewModal.Build(state, npcId)
    local npc = NpcPresentationData.Get(state, npcId)
    local records = NpcEventReviewService.GetRecords(state, npcId)
    local rowsPanel = UI.Panel { width = "100%", gap = 8 }
    local pageStatus = Label("", {
        flexGrow = 1,
        minWidth = 0,
        fontSize = 9,
        fontColor = Theme.muted,
    })
    ---@type ScrollView
    local listScroll = nil
    local totalPages = math.max(1, math.ceil(#records / PAGE_SIZE))

    local function RenderPage(page)
        DestroyChildren(rowsPanel)
        if #records == 0 then
            rowsPanel:AddChild(UI.Panel {
                width = "100%",
                minHeight = 180,
                justifyContent = "center",
                alignItems = "center",
                gap = 8,
                children = {
                    PixelIcon.Build(PixelIcon.Paths.clip, 28),
                    Label("暂无重大事件记录", {
                        fontSize = 13,
                        fontWeight = "bold",
                        fontColor = Theme.muted,
                    }),
                    Label("剧情事件发生后，玩家当时的选择会归档在这里。", {
                        width = "100%",
                        fontSize = 9,
                        fontColor = Theme.disabled,
                        textAlign = "center",
                        whiteSpace = "normal",
                    }),
                },
            })
            pageStatus:SetText("0 条记录")
        else
            local firstOffset = (page - 1) * PAGE_SIZE
            local lastOffset = math.min(#records - 1, firstOffset + PAGE_SIZE - 1)
            for offset = firstOffset, lastOffset do
                rowsPanel:AddChild(BuildRecordRow(records[#records - offset]))
            end
            pageStatus:SetText(string.format(
                "显示 %d–%d / %d",
                firstOffset + 1,
                lastOffset + 1,
                #records
            ))
        end
        if listScroll then listScroll:ScrollToTop() end
        UI.MarkLayoutDirty()
    end

    listScroll = UI.ScrollView {
        width = "100%",
        flexGrow = 1,
        flexBasis = 0,
        scrollY = true,
        showScrollbar = false,
        children = { rowsPanel },
    }
    local modalContent = UI.Panel {
        width = "100%",
        height = 460,
        gap = 8,
        children = {
            Label("只展示已经发生的剧情事件，不展示尚未触发的内容。", {
                width = "100%",
                fontSize = 9,
                fontColor = Theme.muted,
                whiteSpace = "normal",
            }),
            listScroll,
        },
    }
    modalContent:AddChild(UI.Panel {
        width = "100%",
        minHeight = 30,
        flexDirection = "row",
        alignItems = "center",
        gap = 8,
        children = {
            pageStatus,
            totalPages > 1 and UI.Pagination.Compact(totalPages, 1, {
                size = "sm",
                variant = "text",
                shape = "square",
                buttonSize = 24,
                fontSize = 9,
                gap = 2,
                onChange = function(self, page) RenderPage(page) end,
            }) or nil,
        },
    })
    RenderPage(1)

    ---@type Modal
    local modal = nil
    modal = UI.Modal {
        title = (npc and npc.name or "人物") .. " / 重大事件回顾",
        size = "md",
        isOpen = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        borderRadius = 0,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        headerBgColor = Theme.backgroundSecondary,
        headerStripeColor = Theme.accent,
        headerStripeHeight = 2,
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

return NpcEventReviewModal
