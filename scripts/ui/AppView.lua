local UI = require("urhox-libs/UI")
local Definitions = require("data.Definitions")
local Theme = require("ui.Theme")
local MonthlyScene = require("ui.MonthlyScene")
local AnnualPlanModal = require("ui.AnnualPlanModal")
local SetupView = require("ui.SetupView")
local UnifiedState = require("core.UnifiedState")
local LocationPage = require("ui.LocationPage")
local BodyAnomalyPanel = require("ui.BodyAnomalyPanel")
local GameOverPage = require("ui.GameOverPage")
local StudentCareerView = require("ui.StudentCareerView")
local StudentCareerSystem = require("simulation.StudentCareerSystem")
local ActiveBuffSystem = require("simulation.ActiveBuffSystem")
local JingTaiService = require("simulation.JingTaiService")
local EconomySystem = require("simulation.EconomySystem")
local EconomyData = require("data.EconomyData")
local EconomyPanel = require("ui.EconomyPanel")
local LocationChrome = require("ui.LocationChrome")
local NpcPresentationData = require("data.NpcPresentationData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local NpcInterestService = require("simulation.NpcInterestService")
local NpcProfileService = require("simulation.NpcProfileService")
local ProfileComponents = require("ui.ProfileComponents")
local ProfileTitlesSection = require("ui.ProfileTitlesSection")
local PixelIcon = require("ui.PixelIcon")
local MoneyDisplay = require("ui.MoneyDisplay")
local InGameInfoModals = require("ui.InGameInfoModals")
local NpcRelationshipPresentation = require("ui.NpcRelationshipPresentation")
local NpcRelationshipDetail = require("ui.NpcRelationshipDetail")
local NpcEventReviewModal = require("ui.NpcEventReviewModal")
local NpcBreakupPage = require("ui.NpcBreakupPage")
local ResignationModal = require("ui.ResignationModal")
local LifeBackgroundData = require("data.LifeBackgroundData")
local AutoEventNotice = require("ui.AutoEventNotice")
local ZhouKaidanService = require("simulation.ZhouKaidanService")
local ResultValueFormatter = require("ui.ResultValueFormatter")
local MainPageTutorial = require("ui.MainPageTutorial")
local ResultCoachMark = require("ui.ResultCoachMark")
local EventOriginService = require("simulation.EventOriginService")
local FatherIllnessView = require("ui.FatherIllnessView")
local TextLayout = require("ui.TextLayout")
local FatherRecoveryModal = require("ui.FatherRecoveryModal")
local FatherIllnessService = require("simulation.FatherIllnessService")
local CarAccidentService = require("simulation.CarAccidentService")
local SmallBodyAccidentService = require("simulation.SmallBodyAccidentService")
local DentalConditionService = require("simulation.DentalConditionService")
local CarAccidentView = require("ui.CarAccidentView")
local GymPartTimePanel = require("ui.GymPartTimePanel")
local TrainingProjectPanel = require("ui.TrainingProjectPanel")
local ProfileOverview = require("ui.ProfileOverview")
local ProfileBody = require("ui.ProfileBody")
local ProfileHistory = require("ui.ProfileHistory")
local ForcedDecisionPage = require("ui.ForcedDecisionPage")
local EndLifeModal = require("ui.EndLifeModal")
local MoveOutModal = require("ui.MoveOutModal")
local AnnualMoneyReliefModal = require("ui.AnnualMoneyReliefModal")
local EarlyDebtRepaymentModal = require("ui.EarlyDebtRepaymentModal")
local DebtSystem = require("simulation.DebtSystem")
local DebtData = require("data.DebtData")

local AppView = {}

local PURCHASE_RECORD_PAGE_SIZE = 8
local MONTH_RECORD_PAGE_SIZE = 12

local FORCED_CAREER_PHASES = {
    STUDENT_TRANSITION = true,
    STUDENT_OCCUPATION_SELECT = true,
    OCCUPATIONAL_DISEASE_EVENT = true,
    SOCIAL_JOB_LOSS_EVENT = true,
    UNEMPLOYMENT_TO_FREELANCER_EVENT = true,
    STUDENT_CAREER_RESULT = true,
    FATHER_ILLNESS_EVENT = true,
    FATHER_DEATH_EVENT = true,
}

local function IsForcedResponseEvent(event)
    return event and (event.handlingPriority == "forced"
        or event.handling == "forced"
        or event.category == "FORCED_DECISION")
end

setmetatable(FORCED_CAREER_PHASES, {
    __index = function(_, key)
        return type(key) == "string" and key:sub(1, 13) == "CAR_ACCIDENT_" or nil
    end,
})

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 14
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function DestroyChildren(widget)
    local children = widget:GetChildren()
    while #children > 0 do children[#children]:Destroy() end
end

local NPC_LINK_ENTRIES = NpcPresentationData.LinkEntries()

local function Utf8Chars(text)
    local chars = {}
    for _, codepoint in utf8.codes(text or "") do
        table.insert(chars, utf8.char(codepoint))
    end
    return chars
end

local function NpcLinkEntry(npcId)
    if not npcId then return nil end
    for _, npc in ipairs(NPC_LINK_ENTRIES) do
        if npc.id == npcId then return npc end
    end
    return nil
end

local function FirstNpcLinkedContent(text, linkedNpcId)
    local content = text or ""
    local matchedNpc, matchedStart, matchedEnd = nil, nil, nil
    local candidates = linkedNpcId and { NpcLinkEntry(linkedNpcId) } or NPC_LINK_ENTRIES
    for _, npc in ipairs(candidates) do
        if npc then
            local startAt, endAt = content:find(npc.name, 1, true)
            if startAt and (not matchedStart or startAt < matchedStart) then
                matchedNpc, matchedStart, matchedEnd = npc, startAt, endAt
            end
        end
    end
    if not matchedNpc then return content, false end
    return content:sub(1, matchedStart - 1)
        .. '<link url="npc:' .. matchedNpc.id .. '">' .. matchedNpc.name .. '</link>'
        .. content:sub(matchedEnd + 1), true
end

local function DispatchTextLink(url, callbacks)
    local npcId = url and url:match("^npc:(.+)$")
    if npcId and callbacks and callbacks.onOpenNpc then
        callbacks.onOpenNpc(npcId)
        return
    end
    if url == "profile:body-anomalies" and callbacks then
        if callbacks.onProfileTabChange then callbacks.onProfileTabChange("OVERVIEW") end
        if callbacks.onNavigate then callbacks.onNavigate("PROFILE") end
    end
end

local function ParseInlineText(content)
    local tokens = {}
    local position = 1
    local function AddText(value)
        if value and value ~= "" then
            table.insert(tokens, { kind = "text", text = value })
        end
    end
    while position <= #content do
        local breakStart, breakEnd = content:find("<br%s*/?>", position)
        local linkStart, linkEnd, url, label = content:find(
            '<link%s+url="([^"]+)">([^<]+)</link>', position
        )
        local nextStart = nil
        if breakStart and linkStart then nextStart = math.min(breakStart, linkStart)
        else nextStart = breakStart or linkStart end
        if not nextStart then
            AddText(content:sub(position))
            break
        end
        AddText(content:sub(position, nextStart - 1))
        if nextStart == breakStart then
            table.insert(tokens, { kind = "break" })
            position = breakEnd + 1
        else
            table.insert(tokens, { kind = "link", text = label, url = url })
            position = linkEnd + 1
        end
    end
    if #content == 0 then AddText("") end
    return tokens
end

local inlineMeasureCache = {}
local inlineMeasureCacheCount = 0
local inlineMeasureFontVersion = -1

local function MeasureInlineText(text, fontSize, fontWeight)
    local fontVersion = UI.GetFontVersion()
    if inlineMeasureFontVersion ~= fontVersion then
        inlineMeasureCache = {}
        inlineMeasureCacheCount = 0
        inlineMeasureFontVersion = fontVersion
    end
    local cacheKey = table.concat({
        tostring(fontSize), tostring(fontWeight or "normal"), text or "",
    }, "\31")
    local cached = inlineMeasureCache[cacheKey]
    if cached then return cached end

    local measured = UI.MeasureTextWidth(
        text,
        UI.Theme.FontSize(fontSize),
        UI.Theme.FontFace(nil, fontWeight)
    )
    if not measured or measured <= 0 then
        measured = (utf8.len(text or "") or #(text or ""))
            * UI.Theme.FontSize(fontSize)
    end
    if inlineMeasureCacheCount >= 512 then
        inlineMeasureCache = {}
        inlineMeasureCacheCount = 0
    end
    inlineMeasureCache[cacheKey] = measured
    inlineMeasureCacheCount = inlineMeasureCacheCount + 1
    return measured
end

local INLINE_NO_LINE_START = {
    ["，"] = true, ["。"] = true, ["！"] = true, ["？"] = true,
    ["；"] = true, ["："] = true, ["、"] = true, ["…"] = true,
    ["》"] = true, ["）"] = true, ["】"] = true, ["」"] = true,
    ["』"] = true, ["”"] = true, ["’"] = true, ["〉"] = true,
    [","] = true, ["."] = true, ["!"] = true, ["?"] = true,
    [";"] = true, [":"] = true, [")"] = true, ["]"] = true,
    ["}"] = true,
}

local INLINE_NO_LINE_END = {
    ["《"] = true, ["（"] = true, ["【"] = true,
    ["「"] = true, ["『"] = true, ["“"] = true, ["‘"] = true,
    ["〈"] = true, ["("] = true, ["["] = true, ["{"] = true,
}

local function WrapInlineTokens(tokens, maxWidth, fontSize, fontWeight)
    local lines = { {} }
    local width = 0
    local function NewLine()
        table.insert(lines, {})
        width = 0
    end
    local function AddSegment(kind, value, url)
        local line = lines[#lines]
        local previous = line[#line]
        if previous and previous.kind == kind and previous.url == url then
            previous.text = previous.text .. value
        else
            table.insert(line, { kind = kind, text = value, url = url })
        end
    end

    local units = {}
    for _, token in ipairs(tokens) do
        if token.kind == "break" then
            table.insert(units, { kind = "break" })
        elseif token.kind == "link" then
            table.insert(units, {
                kind = "link",
                text = token.text,
                url = token.url,
                width = MeasureInlineText(token.text, fontSize, fontWeight),
            })
        else
            for _, char in ipairs(Utf8Chars(token.text)) do
                if char == "\n" then
                    table.insert(units, { kind = "break" })
                else
                    table.insert(units, {
                        kind = "text",
                        text = char,
                        width = MeasureInlineText(char, fontSize, fontWeight),
                    })
                end
            end
        end
    end

    local function RequiredWidthFrom(index)
        local unit = units[index]
        local required = unit.width or 0
        local cursor = index

        -- Opening punctuation must stay with the following visible unit.
        while INLINE_NO_LINE_END[units[cursor].text] do
            local nextUnit = units[cursor + 1]
            if not nextUnit or nextUnit.kind == "break" then break end
            cursor = cursor + 1
            required = required + (units[cursor].width or 0)
        end

        -- Closing punctuation must stay behind the preceding character/link.
        while true do
            local nextUnit = units[cursor + 1]
            if not nextUnit or nextUnit.kind == "break"
                or not INLINE_NO_LINE_START[nextUnit.text] then
                break
            end
            cursor = cursor + 1
            required = required + (units[cursor].width or 0)
        end
        return required
    end

    for index, unit in ipairs(units) do
        if unit.kind == "break" then
            NewLine()
        else
            local requiredWidth = RequiredWidthFrom(index)
            if width > 0 and width + requiredWidth > maxWidth then NewLine() end
            AddSegment(unit.kind, unit.text, unit.url)
            width = width + (unit.width or 0)
        end
    end
    return lines
end

local function NpcLinkedText(text, props, callbacks)
    props = props or {}
    local original = text or ""
    local content = original
    local fontSize = props.fontSize or 14
    local disableNpcLink = props.disableNpcLink == true
    local forceLinkedLayout = props.forceLinkedLayout == true
    local hasNpcLink = false
    if not disableNpcLink then
        content, hasNpcLink = FirstNpcLinkedContent(content, props.linkedNpcId)
    end
    local hasMarkup = content:find("<link", 1, true) or content:find("<br", 1, true)
    if not forceLinkedLayout and not hasNpcLink and not hasMarkup then
        return Label(original, {
            width = props.width or (props.flexGrow == nil and "100%" or nil),
            flexGrow = props.flexGrow,
            flexShrink = props.flexShrink == nil and 1 or props.flexShrink,
            minWidth = props.minWidth,
            fontSize = fontSize,
            fontWeight = props.fontWeight,
            fontColor = props.fontColor or Theme.text,
            lineHeight = props.lineHeight,
            whiteSpace = "normal",
            wordBreak = props.wordBreak or "break-word",
        })
    end

    local panel = UI.Panel {
        width = props.width or (props.flexGrow == nil and "100%" or nil),
        flexGrow = props.flexGrow,
        flexShrink = props.flexShrink == nil and 0 or props.flexShrink,
        minWidth = props.minWidth or 0,
        gap = props.lineGap or 1,
    }
    local function SetContent(_, value)
        DestroyChildren(panel)
        local linked = value or ""
        if not disableNpcLink and not linked:find("<link", 1, true) then
            linked = FirstNpcLinkedContent(linked, props.linkedNpcId)
        end
        local viewportWidth = UI.GetWidth()
        local availableWidth = math.max(120, math.min(360,
            viewportWidth - (props.npcWrapInset or 72)))
        local requestedWidth = props.npcWrapWidth
        local maxWidth = math.max(120, math.min(availableWidth, requestedWidth or availableWidth) - 6)
        local lineHeight = math.ceil(UI.Theme.FontSize(fontSize) * (props.lineHeight or 1.35))
        local wrappedLines = WrapInlineTokens(
            ParseInlineText(linked), maxWidth, fontSize, props.fontWeight
        )
        panel:SetMinHeight(#wrappedLines * lineHeight + math.max(0, #wrappedLines - 1) * (props.lineGap or 1))
        for _, line in ipairs(wrappedLines) do
            local row = UI.Panel {
                width = "100%", minHeight = lineHeight,
                flexDirection = "row", alignItems = "center",
            }
            if #line == 0 then
                row:AddChild(Label(" ", { fontSize = fontSize }))
            end
            for _, segment in ipairs(line) do
                if segment.kind == "link" then
                    local currentUrl = segment.url
                    row:AddChild(UI.Panel {
                        minHeight = lineHeight,
                        flexShrink = 0,
                        justifyContent = "center",
                        borderBottomWidth = 1,
                        borderBottomColor = Theme.accent,
                        cursor = "pointer",
                        onClick = function() DispatchTextLink(currentUrl, callbacks) end,
                        children = { Label(segment.text, {
                            fontSize = fontSize,
                            fontWeight = props.fontWeight,
                            fontColor = Theme.accent,
                            whiteSpace = "nowrap",
                            flexShrink = 0,
                        }) },
                    })
                else
                    row:AddChild(Label(segment.text, {
                        fontSize = fontSize,
                        fontWeight = props.fontWeight,
                        fontColor = props.fontColor or Theme.text,
                        whiteSpace = "nowrap",
                        flexShrink = 0,
                    }))
                end
            end
            panel:AddChild(row)
        end
    end
    panel.SetContent = SetContent
    panel:SetContent(original)
    return panel
end

local function FirstEligibleEventNpcId(state, event)
    local npcId = event and ((event.npcIds and event.npcIds[1]) or event.eventNpcId)
    if npcId and NpcRelationshipService.IsIntroduced(state, npcId) then return npcId end
    return nil
end

local function FlowEventBody(text)
    local content = (text or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
    content = content:gsub("[ \t]+\n", "\n"):gsub("[ \t]+$", "")
    return content:gsub("^\n+", ""):gsub("\n+$", "")
end

local function Divider(color)
    return UI.Divider {
        thickness = 1,
        color = color or Theme.line,
        spacing = 0,
    }
end

-- Record pages live inside the main page ScrollView, so a nested VirtualList
-- would need competing scroll gestures and a fixed viewport. A bounded page
-- keeps the widget tree small while preserving the existing page scroll.
local function AddPagedRows(children, totalItems, pageSize, buildRow, dividerColor)
    if totalItems <= 0 then return end
    local totalPages = math.max(1, math.ceil(totalItems / pageSize))
    local rowsPanel = UI.Panel { width = "100%", gap = 0 }
    local pageStatus = totalPages > 1 and Label("", {
        flexGrow = 1,
        fontSize = 9,
        fontColor = Theme.muted,
    }) or nil

    local function RenderPage(page)
        DestroyChildren(rowsPanel)
        local firstOffset = (page - 1) * pageSize
        local lastOffset = math.min(totalItems - 1, firstOffset + pageSize - 1)
        for offset = firstOffset, lastOffset do
            local dataIndex = totalItems - offset
            rowsPanel:AddChild(buildRow(dataIndex))
            if offset < lastOffset then rowsPanel:AddChild(Divider(dividerColor)) end
        end
        if pageStatus then
            pageStatus:SetText(string.format(
                "显示 %d–%d / %d",
                firstOffset + 1,
                lastOffset + 1,
                totalItems
            ))
        end
        UI.MarkLayoutDirty()
    end

    table.insert(children, rowsPanel)
    if totalPages > 1 then
        local pagination = UI.Pagination.Compact(totalPages, 1, {
            size = "sm",
            variant = "text",
            shape = "square",
            buttonSize = 24,
            fontSize = 9,
            gap = 2,
            onChange = function(self, page) RenderPage(page) end,
        })
        table.insert(children, UI.Panel {
            width = "100%",
            minHeight = 30,
            flexDirection = "row",
            alignItems = "center",
            gap = 8,
            children = { pageStatus, pagination },
        })
    end
    RenderPage(1)
end

local function IconCaption(iconPath, text, props)
    props = props or {}
    return UI.Panel {
        width = props.width or "100%",
        minHeight = props.minHeight or 18,
        flexDirection = "row",
        alignItems = "center",
        gap = props.gap or 6,
        children = {
            PixelIcon.Build(iconPath, props.iconSize or 16),
            Label(text, {
                flexGrow = props.flexGrow,
                fontSize = props.fontSize or 10,
                fontColor = props.fontColor or Theme.info,
            }),
        },
    }
end

local EVENT_ICON_BY_ID = {}

local function ResolveEventIcon(event)
    local direct = EVENT_ICON_BY_ID[event.id]
    if direct then return direct end

    local text = table.concat({ event.id or "", event.title or "", event.body or "" }, " ")
    if text:find("偷拍", 1, true) or text:find("闪光", 1, true) then return PixelIcon.Paths.cameraFlash end
    if text:find("拍", 1, true) or text:find("镜头", 1, true) then return PixelIcon.Paths.camera end
    if text:find("视频", 1, true) or text:find("博主", 1, true) then return PixelIcon.Paths.youtube end
    if text:find("钥匙", 1, true) then return PixelIcon.Paths.key end
    if text:find("纪录", 1, true) or text:find("比赛", 1, true) or text:find("奖牌", 1, true) then return PixelIcon.Paths.ribbon end
    if text:find("毕业", 1, true) or text:find("学生", 1, true) or text:find("论文", 1, true) or text:find("科研", 1, true) then return PixelIcon.Paths.graduation end
    if text:find("程序", 1, true) or text:find("代码", 1, true) or text:find("技术", 1, true) then return PixelIcon.Paths.memory end
    if text:find("平台", 1, true) or text:find("在线", 1, true) or text:find("系统", 1, true) then return PixelIcon.Paths.liveStatus end
    if text:find("电话", 1, true) then return PixelIcon.Paths.phone end
    if text:find("消息", 1, true) or text:find("邀请", 1, true) or text:find("邮件", 1, true) then return PixelIcon.Paths.envelope end
    if text:find("失联", 1, true) or text:find("永久离开", 1, true) then return PixelIcon.Paths.brokenLink end
    if event.category == "npc" then return PixelIcon.Paths.relationship end
    return PixelIcon.Paths.clip
end

local function ResolveNpcEventPortrait(state, event)
    if event.category ~= "npc" then return nil, nil, 0 end
    local npcId = event.eventNpcId or (event.npcIds and event.npcIds[1])
    local npc = npcId and NpcPresentationData.Get(state, npcId) or nil
    local portraits = npc and npc.eventPortraits or nil
    if not npc then return nil, nil, 0 end
    local image = not portraits and npc.avatar
        or (portraits.byEvent and portraits.byEvent[event.id])
        or portraits.default
        or npc.avatar
    return image, npc.eventPortraitSize or 58, npc.eventPortraitOffsetX or 0
end

local EVENT_SOURCE_TAGS = {
    npc = { icon = "♟", text = "人物事件", color = { 180, 122, 42, 255 } },
    life = { icon = "⌂", text = "生活事件", color = { 102, 129, 116, 255 } },
    career = { icon = "▣", text = "职业事件", color = { 94, 117, 128, 255 } },
    body = { icon = "✚", text = "身体事件", color = { 158, 94, 45, 255 } },
    random = { icon = "◇", text = "偶发事件", color = { 88, 114, 104, 255 } },
    annual = { icon = "◷", text = "年度事件", color = { 94, 117, 128, 255 } },
}

local function EventSourceForDisplay(event)
    if event.source and EVENT_SOURCE_TAGS[event.source] then return event.source end
    if event.category == "npc" then return "npc" end
    if event.category == "career" then return "career" end
    if event.category == "body" or event.category == "body_combo" then return "body" end
    if event.category == "annual" then return "annual" end
    if event.category == "life" then return "life" end
    return "random"
end

local function EventTypeTag(icon, text, color, iconPath)
    if not iconPath and text == "身体事件" then iconPath = PixelIcon.Paths.bodyEvent end
    if not iconPath and text == "生活事件" then iconPath = PixelIcon.Paths.lifeEvent end
    local iconWidget = iconPath and PixelIcon.Build(iconPath, 13) or Label(icon, {
        width = 13,
        height = 14,
        textAlign = "center",
        verticalAlign = "middle",
        fontSize = 9,
        fontColor = color,
    })
    return UI.Panel {
        minHeight = 22,
        flexShrink = 0,
        paddingHorizontal = 6,
        paddingVertical = 3,
        flexDirection = "row",
        alignItems = "center",
        gap = 4,
        borderWidth = 1,
        borderColor = color,
        borderRadius = 0,
        backgroundColor = { 0, 0, 0, 0 },
        children = {
            iconWidget,
            Label(text, {
                height = 14,
                verticalAlign = "middle",
                fontSize = 8,
                fontColor = color,
                whiteSpace = "nowrap",
            }),
        },
    }
end

local function EventTypeTags(event)
    local children = {}
    if event.eventBadge then
        local icon, text = event.eventBadge:match("^(%S+)%s+(.+)$")
        if icon and text then
            table.insert(children, EventTypeTag(icon, text, { 180, 122, 42, 255 }))
        end
    end
    if #children == 0 then
        local source = EventSourceForDisplay(event)
        local config = EVENT_SOURCE_TAGS[source] or EVENT_SOURCE_TAGS.random
        table.insert(children, EventTypeTag(config.icon, config.text, config.color))
    end
    if IsForcedResponseEvent(event) then
        table.insert(children, EventTypeTag("!", "必须处理", Theme.danger))
    end
    return UI.Panel {
        flexShrink = 0,
        flexDirection = "row",
        alignItems = "center",
        gap = 5,
        children = children,
    }
end

local function ArchiveSection(code, title, rightText, children, props)
    props = props or {}
    local titleBar = props.titleBar == true
    local sectionChildren = {
        UI.Panel {
            width = "100%",
            minHeight = titleBar and 38 or 32,
            flexDirection = "row",
            alignItems = "center",
            paddingHorizontal = titleBar and 10 or 2,
            paddingVertical = titleBar and 8 or 4,
            backgroundColor = titleBar and Theme.headerSecondary or props.backgroundColor or Theme.surface,
            children = {
                Label(title, {
                    flexGrow = 1,
                    height = titleBar and 24 or 22,
                    alignSelf = "center",
                    verticalAlign = "middle",
                    fontSize = titleBar and 14 or 13,
                    fontColor = titleBar and Theme.textOnDark or Theme.text,
                }),
                props.rightWidget or Label(rightText or code, {
                    height = titleBar and 24 or 22,
                    alignSelf = "center",
                    verticalAlign = "middle",
                    fontSize = 10,
                    fontColor = titleBar and Theme.textOnDark or Theme.info,
                    textAlign = "right",
                }),
            },
        },
        Divider(props.accentColor or Theme.lineStrong),
    }
    for _, child in ipairs(children or {}) do
        table.insert(sectionChildren, child)
    end

    return UI.Panel {
        width = "100%",
        paddingTop = props.paddingTop or 14,
        paddingBottom = props.paddingBottom or 14,
        paddingHorizontal = props.paddingHorizontal or 14,
        gap = props.gap or 10,
        backgroundColor = props.backgroundColor or Theme.surface,
        borderLeftWidth = props.borderLeftWidth or 1,
        borderLeftColor = props.borderLeftColor or Theme.line,
        borderRightWidth = props.borderRightWidth or 1,
        borderRightColor = props.borderRightColor or Theme.line,
        borderBottomWidth = props.borderBottomWidth or 1,
        borderBottomColor = props.borderBottomColor or Theme.line,
        borderTopWidth = props.borderTopWidth or 0,
        borderTopColor = props.borderTopColor or Theme.line,
        backgroundImage = props.useFrame == false and nil or "image/ui/frame-panel-64.png",
        backgroundFit = props.useFrame == false and nil or "sliced",
        backgroundSlice = props.useFrame == false and nil or { 16, 16, 16, 16 },
        children = sectionChildren,
    }
end

local function FieldRow(label, value, valueColor)
    return UI.Panel {
        width = "100%",
        minHeight = 24,
        flexDirection = "row",
        alignItems = "flex-start",
        children = {
            Label(label, {
                width = "42%",
                fontSize = 10,
                fontColor = Theme.muted,
            }),
            Label(value, {
                width = "58%",
                fontSize = 12,
                fontColor = valueColor or Theme.text,
                textAlign = "right",
            }),
        },
    }
end

local function PrimaryAction(text, onClick, disabled)
    return UI.Button {
        text = text,
        width = 190,
        height = 42,
        alignSelf = "center",
        disabled = disabled or false,
        backgroundColor = disabled and Theme.surfaceMuted or Theme.header,
        hoverBackgroundColor = disabled and Theme.surfaceMuted or Theme.headerSecondary,
        pressedBackgroundColor = disabled and Theme.surfaceMuted or Theme.lineStrong,
        textColor = disabled and Theme.muted or Theme.textOnDark,
        borderWidth = 1,
        borderColor = disabled and Theme.line or Theme.accent,
        borderRadius = 2,
        fontSize = 12,
        onClick = onClick,
    }
end

local function BuildNpcRomanceConfirmationModal(npcName, existingRelationship, existingNpcName, onStay, onChoose)
    local question = existingNpcName
        and ("要结束与" .. existingNpcName .. "的关系，选择与" .. npcName .. "在一起吗？")
        or ("要抛弃那位素未谋面的另一半，选择与" .. npcName .. "在一起吗？")
    local consequence = existingNpcName
        and ("确认后，" .. existingNpcName .. "会成为前任，原有恋爱事件停止；之后仍可能在原来的地点遇见。生活背景会改为“与"
            .. npcName .. "恋爱中”。系统负责改表，不负责替你收拾现场。")
        or ("确认后，生活背景会改为“与" .. npcName .. "恋爱中”。系统不会替原来的伴侣发表意见。")
    local modal = UI.Modal {
        title = "关系确认",
        size = "sm",
        isOpen = false,
        closeOnOverlay = false,
        closeOnEscape = true,
        showCloseButton = false,
        borderRadius = 0,
        contentPadding = { 18, 20, 16, 20 },
        contentGap = 10,
        children = {
            Label("你已经不是单身。", { fontSize = 16 }),
            Label("当前生活背景：" .. existingRelationship, {
                fontSize = 10,
                fontColor = Theme.info,
            }),
            Label(question, {
                fontSize = 12,
                fontColor = Theme.text,
                whiteSpace = "normal",
                lineHeight = 1.35,
            }),
            Label(consequence, {
                fontSize = 10,
                fontColor = Theme.muted,
                whiteSpace = "normal",
                lineHeight = 1.3,
            }),
        },
    }
    modal:SetFooter(UI.Panel {
        width = "100%",
        flexDirection = "column",
        gap = 8,
        children = {
            UI.Button {
                text = "不要，我很忠诚",
                width = "100%",
                minHeight = 38,
                fontSize = 10,
                backgroundColor = Theme.surface,
                textColor = Theme.text,
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                borderRadius = 0,
                onClick = function()
                    modal:Close()
                    onStay()
                end,
            },
            UI.Button {
                text = "是的，就是这个人了",
                width = "100%",
                minHeight = 38,
                fontSize = 10,
                backgroundColor = Theme.header,
                textColor = Theme.textOnDark,
                borderWidth = 1,
                borderColor = Theme.accent,
                borderRadius = 0,
                onClick = function()
                    modal:Close()
                    onChoose()
                end,
            },
        },
    })
    return modal
end

local function BuildPixelScenePanel(state, callbacks, sceneActions, liveStatusView)
    local scene = MonthlyScene.Resolve(state)
    local progress = state.sceneObservationProgress or {}
    local discovered = progress.discoveredHotspots or {}
    local monthlyViewed = (progress.monthlyViewedHotspots or {})[scene.monthKey] or {}
    local monthlyChanged = (progress.monthlyChangedHotspots or {})[scene.monthKey] or {}
    local hasSickBodyDetails = scene.characterVariant == "sick"
    local initialNarration = scene.observations.defaultNarration
    local narration = NpcLinkedText(initialNarration, {
        width = "100%",
        height = 32,
        paddingRight = 76,
        fontSize = 10,
        fontColor = Theme.textOnDark,
        lineHeight = 1.15,
        forceLinkedLayout = true,
    }, callbacks)

    local function ShowObservation(text)
        narration:SetContent(text)
    end

    local function SceneLayer(path)
        return UI.Panel {
            position = "absolute",
            left = 0,
            right = 0,
            top = 0,
            bottom = 0,
            backgroundImage = path,
            backgroundFit = "fill",
        }
    end

    local markerRefs = {}

    local function MarkerVisible(hotspot)
        if discovered[hotspot] ~= true then return true end
        return monthlyChanged[hotspot] == true and monthlyViewed[hotspot] ~= true
    end

    local function ObservationMarker(hotspot, left, top)
        local icon = "image/ui/observation-icons/message.png"
        local marker = UI.Panel {
            position = "absolute",
            left = left,
            top = top,
            width = 16,
            height = 16,
            visible = MarkerVisible(hotspot),
            backgroundImage = icon,
            backgroundFit = "contain",
            pointerEvents = "none",
        }
        markerRefs[hotspot] = marker
        return marker
    end

    local function ActivateHotspot(hotspot)
        local observation = scene.observations[hotspot .. "Observation"]
        if hotspot == "cat" and callbacks.onInteractCat then
            local firstInteraction = callbacks.onInteractCat(scene.monthKey)
            if firstInteraction and liveStatusView and liveStatusView.RefreshFromState then
                liveStatusView:RefreshFromState()
            end
            observation = firstInteraction
                and "[ 场馆观察 ]<br>它勉强允许你摸了一下。压力 -5｜精力 +5"
                or "[ 场馆观察 ]<br>本月已经摸过了。它拒绝重复提供情绪劳动。"
        end
        if hotspot == "character" and hasSickBodyDetails then
            observation = observation .. '<br><link url="profile:body-anomalies">查看身体异常详情　→</link>'
        end
        callbacks.onObserveScene(
            hotspot,
            scene.observationIds[hotspot],
            scene.monthKey
        )
        if markerRefs[hotspot] then markerRefs[hotspot]:SetVisible(false) end
        ShowObservation(observation)

    end

    local function Hotspot(hotspot, label, left, top, width, height)
        local panel = UI.Panel {
            id = "sceneHotspot-" .. hotspot,
            position = "absolute",
            left = left,
            top = top,
            width = width,
            height = height,
            backgroundColor = { 0, 0, 0, 0 },
            borderWidth = 0,
            borderColor = Theme.accent,
            cursor = "pointer",
            ariaLabel = label,
            accessibilityLabel = label,
            onClick = function(self) ActivateHotspot(hotspot) end,
        }
        panel.focusable = true
        function panel:OnKeyDown(key)
            if key == KEY_RETURN or key == KEY_SPACE then ActivateHotspot(hotspot) end
        end
        return panel
    end

    local function VendingHotspot()
        local panel = UI.Panel {
            id = "sceneHotspot-vending",
            position = "absolute",
            left = "89.5%",
            top = "12%",
            width = "10.5%",
            height = "68%",
            backgroundColor = { 0, 0, 0, 0 },
            borderWidth = 0,
            cursor = "pointer",
            ariaLabel = "打开自动贩卖机",
            accessibilityLabel = "打开自动贩卖机",
            onClick = function()
                if sceneActions and sceneActions.openVending then
                    sceneActions.openVending()
                end
            end,
        }
        panel.focusable = true
        function panel:OnKeyDown(key)
            if key == KEY_RETURN or key == KEY_SPACE then
                if sceneActions and sceneActions.openVending then
                    sceneActions.openVending()
                end
            end
        end
        return panel
    end

    local function PartTimeHotspot()
        local status = sceneActions and sceneActions.getGymPartTimeStatus
            and sceneActions.getGymPartTimeStatus()
            or { used = 0, remaining = 0, maximum = 1 }
        local resultLocked = state.phase == "MONTH_RESULT"
        local available = not resultLocked and (status.remaining or 0) > 0
        local entryEnabled = not resultLocked
        local hint = available
            and string.format(
                "健身房兼职，本月 %d / %d",
                status.used or 0, status.maximum or 1
            )
            or (resultLocked and "本月已经进入处理结果，兼职入口已关闭"
                or "本月的临时班已经接满了")
        local panel = UI.Panel {
            id = "tutorial-gym-part-time-hotspot",
            position = "absolute",
            right = 7, bottom = 6,
            width = 64, height = 30,
            paddingHorizontal = 5,
            justifyContent = "center", alignItems = "center",
            backgroundColor = entryEnabled and Theme.accent or Theme.headerSecondary,
            borderWidth = 1,
            borderColor = entryEnabled and Theme.accentDark or Theme.disabled,
            borderRadius = 4,
            opacity = entryEnabled and 1 or 0.62,
            accessibilityLabel = hint,
            children = {
                Label("兼职  →", {
                    fontSize = 10,
                    fontWeight = "bold",
                    fontColor = entryEnabled and Theme.header or Theme.disabled,
                    pointerEvents = "none",
                }),
            },
            onClick = function()
                if not resultLocked and sceneActions and sceneActions.openGymPartTime then
                    sceneActions.openGymPartTime()
                end
            end,
        }
        panel.focusable = true
        function panel:OnKeyDown(key)
            if not resultLocked and (key == KEY_RETURN or key == KEY_SPACE) then
                if sceneActions and sceneActions.openGymPartTime then
                    sceneActions.openGymPartTime()
                end
            end
        end
        return panel
    end

    local windowLayer = SceneLayer(scene.assets.window)
    local baseLayer = SceneLayer(scene.assets.base)
    local equipmentLayer = SceneLayer(scene.assets.equipment)
    local catLayer = UI.Panel {
        position = "absolute",
        left = "62%",
        top = "62%",
        width = "18%",
        height = "24%",
        backgroundImage = scene.assets.cat,
        backgroundFit = "contain",
        pointerEvents = "none",
    }
    local characterLayer = SceneLayer(scene.assets.character)
    local expressionLayer = scene.characterExpression == "BLACK_FACE"
        and scene.characterVariant ~= "empty" and UI.Panel {
        position = "absolute",
        left = "48.1%",
        top = "55.5%",
        width = "3.8%",
        height = "9%",
        pointerEvents = "none",
        children = {
            UI.Panel {
                position = "absolute", left = "8%", top = "15%",
                width = "28%", height = 2, backgroundColor = Theme.header,
            },
            UI.Panel {
                position = "absolute", right = "8%", top = "15%",
                width = "28%", height = 2, backgroundColor = Theme.header,
            },
            UI.Panel {
                position = "absolute", left = "34%", top = "70%",
                width = "32%", height = 2, backgroundColor = Theme.header,
            },
        },
    } or nil
    local children = {
        windowLayer,
        baseLayer,
        equipmentLayer,
        catLayer,
        characterLayer,
        Hotspot("window", "观察窗外", "31%", "8%", "57%", "58%"),
        Hotspot("equipment", "观察器械", "2%", "10%", "28%", "64%"),
        Hotspot("character", "观察本人", "43%", "38%", "15%", "43%"),
        Hotspot("cat", "逗一下肥黑猫", "60.5%", "58%", "21%", "29%"),
        VendingHotspot(),
        ObservationMarker("equipment", "21%", "18%"),
        ObservationMarker("window", "84%", "21%"),
        ObservationMarker("character", "54%", "51%"),
    }
    if expressionLayer then table.insert(children, 6, expressionLayer) end
    table.insert(children, UI.Panel {
        position = "absolute",
        left = 0,
        right = 0,
        bottom = 0,
        height = 42,
        justifyContent = "flex-start",
        paddingHorizontal = 9,
        paddingTop = 5,
        paddingBottom = 5,
        backgroundColor = Theme.header,
        children = { narration },
    })
    table.insert(children, PartTimeHotspot())
    return UI.Panel {
        id = "tutorial-main-scene",
        width = "100%",
        aspectRatio = 780 / 300,
        minHeight = 118,
        backgroundColor = Theme.header,
        borderWidth = 2,
        borderColor = Theme.lineStrong,
        borderRadius = 2,
        overflow = "hidden",
        children = children,
    }
end

local function BuildLiveStatus(state)
    local live = UnifiedState.Ensure(state)
    local latest = state.stateHistory and state.stateHistory[#state.stateHistory]
    local showChanges = state.phase == "MONTH_RESULT" and latest and latest.month == state.time.month

    local function ClampPercent(value)
        return math.max(0, math.min(100, tonumber(value) or 0))
    end

    local function PercentWidth(value)
        return string.format("%.1f%%", ClampPercent(value))
    end

    local function StatusColors(key, value)
        value = ClampPercent(value)
        if key == "stress" then
            if value >= 80 then return Theme.danger, { 235, 207, 202, 255 } end
            if value >= 60 then return Theme.accentDark, Theme.accentSoft end
            if value >= 40 then return Theme.accent, { 235, 224, 191, 255 } end
            return Theme.success, { 211, 226, 215, 255 }
        end
        if key == "energy" and value < 25 then
            return Theme.danger, { 235, 207, 202, 255 }
        end
        return key == "health" and Theme.success or Theme.lineStrong, Theme.surfaceRaised
    end

    local function BuildTrack(row)
        local value = ClampPercent(row.value)
        local fillColor = StatusColors(row.key, value)
        local fill = UI.Panel {
            position = "absolute", left = 0, top = 0, bottom = 0,
            width = PercentWidth(value),
            backgroundColor = fillColor,
            pointerEvents = "none",
        }
        local recoverable = nil
        local temporaryLocked = nil
        local locked = nil
        if row.key == "health" then
            local maxHealth = ClampPercent(live.maxHealth or 100)
            local permanentMaxHealth = ClampPercent(
                live.permanentMaxHealth or maxHealth
            )
            value = math.min(value, maxHealth)
            fill:SetStyle({ width = PercentWidth(value) })
            recoverable = UI.Panel {
                position = "absolute", left = PercentWidth(value), top = 0, bottom = 0,
                width = PercentWidth(maxHealth - value),
                backgroundColor = { 154, 184, 161, 255 },
                pointerEvents = "none",
            }
            temporaryLocked = UI.Panel {
                position = "absolute", left = PercentWidth(maxHealth), top = 0, bottom = 0,
                width = PercentWidth(permanentMaxHealth - maxHealth),
                backgroundColor = { 196, 202, 198, 255 },
                borderLeftWidth = maxHealth < permanentMaxHealth and 1 or 0,
                borderLeftColor = Theme.lineStrong,
                pointerEvents = "none",
            }
            locked = UI.Panel {
                position = "absolute", right = 0, top = 0, bottom = 0,
                width = PercentWidth(100 - permanentMaxHealth),
                backgroundColor = { 139, 148, 143, 255 },
                borderLeftWidth = permanentMaxHealth < 100 and 1 or 0,
                borderLeftColor = Theme.lineStrong,
                pointerEvents = "none",
            }
        end
        return UI.Panel {
            height = 9,
            flexGrow = 1,
            flexShrink = 1,
            flexBasis = 0,
            minWidth = 0,
            overflow = "hidden",
            backgroundColor = Theme.surfaceMuted,
            borderWidth = 1,
            borderColor = Theme.line,
            borderRadius = 0,
            children = recoverable and { fill, recoverable, temporaryLocked, locked } or { fill },
        }, fill, recoverable, temporaryLocked, locked
    end

    local rows = {
        { key = "health", label = "健康", icon = PixelIcon.Paths.health, value = live.health,
            text = UnifiedState.HealthLabel(live.health), color = Theme.success },
        { key = "energy", label = "精力", icon = PixelIcon.Paths.energy, value = live.energy, text = UnifiedState.EnergyLabel(live.energy), color = Theme.lineStrong },
        { key = "stress", label = "压力", icon = PixelIcon.Paths.stress, value = live.stress, text = UnifiedState.StressLabel(live.stress), color = Theme.accentDark },
    }
    local children = {}
    local rowRefs = {}
    for _, row in ipairs(rows) do
        local rowChanged = showChanges and latest.before[row.key] ~= row.value
        local progressDisplay, progressFill, healthRecoverable,
            healthTemporaryCapMask, healthCapMask = BuildTrack(row)
        local valueMax = row.key == "health" and (live.maxHealth or 100) or 100
        local valueDelta = rowChanged and row.value - latest.before[row.key] or 0
        local normalValueText = string.format(
            "%d/%d",
            math.floor(row.value + 0.5),
            math.floor(valueMax + 0.5)
        )
        local changedValueText = string.format(
            "%d/%d %s%d",
            math.floor(row.value + 0.5),
            math.floor(valueMax + 0.5),
            valueDelta >= 0 and "↑" or "↓",
            math.floor(math.abs(valueDelta) + 0.5)
        )
        local valueLabel = Label(rowChanged and changedValueText or normalValueText, {
            width = 76,
            flexShrink = 0,
            fontSize = rowChanged and 8 or 9,
            textAlign = "right",
            whiteSpace = "nowrap",
            maxLines = 1,
        })
        local statusColor, statusBackground = StatusColors(row.key, row.value)
        local stateLabel = Label(row.text, {
            width = "100%", fontSize = 8, fontColor = statusColor,
            fontWeight = "bold", textAlign = "center", maxLines = 1,
        })
        local statusBadge = UI.Panel {
            width = 48, height = 19,
            flexShrink = 0,
            alignItems = "center", justifyContent = "center",
            paddingHorizontal = 2,
            backgroundColor = statusBackground,
            borderWidth = 1, borderColor = statusColor,
            borderRadius = 1,
            overflow = "hidden",
            children = { stateLabel },
        }
        rowRefs[row.key] = {
            progressFill = progressFill,
            healthRecoverable = healthRecoverable,
            healthTemporaryCapMask = healthTemporaryCapMask,
            healthCapMask = healthCapMask,
            valueLabel = valueLabel,
            stateLabel = stateLabel,
            statusBadge = statusBadge,
        }
        table.insert(children, UI.Panel {
            width = "100%",
            minHeight = 27,
            flexDirection = "row",
            alignItems = "center",
            gap = 6,
            children = {
                UI.Panel {
                    width = 22,
                    height = 20,
                    flexShrink = 0,
                    alignItems = "center",
                    justifyContent = "center",
                    children = { PixelIcon.Build(row.icon, 16) },
                },
                Label(row.label, {
                    width = 34,
                    flexShrink = 0,
                    fontSize = 10,
                    fontColor = Theme.muted,
                    whiteSpace = "nowrap",
                    maxLines = 1,
                }),
                progressDisplay,
                valueLabel,
                statusBadge,
            },
        })
    end
    local panel = UI.Panel {
        width = "100%",
        paddingHorizontal = 12,
        paddingVertical = 7,
        gap = 1,
        backgroundColor = Theme.surface,
        borderLeftWidth = 1,
        borderRightWidth = 1,
        borderBottomWidth = 1,
        borderColor = Theme.line,
        children = children,
    }
    function panel:RefreshFromState()
        local current = UnifiedState.Ensure(state)
        local values = {
            health = current.health,
            energy = current.energy,
            stress = current.stress,
        }
        local labels = {
            health = UnifiedState.HealthLabel(current.health),
            energy = UnifiedState.EnergyLabel(current.energy),
            stress = UnifiedState.StressLabel(current.stress),
        }
        for key, refs in pairs(rowRefs) do
            local value = values[key] or 0
            local maxHealth = key == "health" and ClampPercent(current.maxHealth or 100) or 100
            local permanentMaxHealth = key == "health" and ClampPercent(
                current.permanentMaxHealth or maxHealth
            ) or 100
            local displayedValue = math.min(ClampPercent(value), maxHealth)
            local statusColor, statusBackground = StatusColors(key, value)
            refs.progressFill:SetStyle({
                width = PercentWidth(displayedValue),
                backgroundColor = statusColor,
            })
            if refs.healthRecoverable then
                refs.healthRecoverable:SetStyle({
                    left = PercentWidth(displayedValue),
                    width = PercentWidth(maxHealth - displayedValue),
                })
            end
            if refs.healthCapMask then
                refs.healthCapMask:SetStyle({
                    width = PercentWidth(100 - permanentMaxHealth),
                    borderLeftWidth = permanentMaxHealth < 100 and 1 or 0,
                })
            end
            if refs.healthTemporaryCapMask then
                refs.healthTemporaryCapMask:SetStyle({
                    left = PercentWidth(maxHealth),
                    width = PercentWidth(permanentMaxHealth - maxHealth),
                    borderLeftWidth = maxHealth < permanentMaxHealth and 1 or 0,
                })
            end
            refs.valueLabel:SetText(string.format(
                "%d/%d",
                math.floor(value + 0.5),
                math.floor((key == "health" and maxHealth or 100) + 0.5)
            ))
            refs.stateLabel:SetText(labels[key] or "")
            refs.stateLabel:SetStyle({ fontColor = statusColor })
            refs.statusBadge:SetStyle({
                backgroundColor = statusBackground,
                borderColor = statusColor,
            })
        end
    end
    return panel
end

local function BuildResponseSection(state, ledger, event, callbacks)
    local selectedChoiceId = nil
    local submitting = false
    local submitButton = nil
    local rows = {}
    local rowRefs = {}
    local eventPortrait, eventPortraitSize, eventPortraitOffsetX = ResolveNpcEventPortrait(state, event)
    local eventTextWidth = math.max(160, math.min(330, UI.GetWidth() - 132))
    local linkedNpcId = FirstEligibleEventNpcId(state, event)
    local linkedNpc = NpcLinkEntry(linkedNpcId)
    local titleUsesNpcLink = linkedNpc and event.title
        and event.title:find(linkedNpc.name, 1, true) ~= nil
    local displayOrigin = EventOriginService.ForDisplay(state, event)

    local function BuildOriginRow()
        if not displayOrigin or #(displayOrigin.labels or {}) == 0 then return nil end
        return UI.Panel {
            width = "100%",
            minHeight = 25,
            paddingHorizontal = 8,
            paddingVertical = 5,
            flexDirection = "row",
            alignItems = "center",
            gap = 5,
            backgroundColor = Theme.backgroundSecondary,
            borderLeftWidth = 2,
            borderLeftColor = Theme.accent,
            borderRadius = 0,
            children = {
                Label("【来自于：" .. table.concat(displayOrigin.labels, " · ") .. "】", {
                    flexGrow = 1,
                    minWidth = 0,
                    height = 16,
                    alignSelf = "center",
                    verticalAlign = "middle",
                    translateY = 0,
                    fontSize = 9,
                    fontColor = Theme.accentDark,
                    whiteSpace = "normal",
                    wordBreak = "break-word",
                }),
            },
        }
    end

    local function SelectChoice(choice, index)
        if callbacks.onDismissAutoEventNotice then
            callbacks.onDismissAutoEventNotice()
        end
        if choice.cost and not EconomySystem.CanAfford(state, choice.cost) then return end
        if choice.coldActionBlocked then return end
        if SmallBodyAccidentService.BlockReasonForChoice(state, choice) then return end
        if DentalConditionService.BlockReasonForChoice(state, choice) then return end
        if ActiveBuffSystem.BlockReasonForChoice(state, choice) then return end
        if CarAccidentService.BlockReasonForChoice(state, choice) then return end
        if JingTaiService.BlockReasonForChoice(state, choice) then return end
        if ZhouKaidanService.BlockReasonForChoice(state, choice) then return end
        selectedChoiceId = choice.id
        for rowIndex, ref in ipairs(rowRefs) do
            local selected = rowIndex == index
            local routeStyle = ref.routeStyle
            ref.panel:SetStyle({
                backgroundColor = selected and (routeStyle and routeStyle.background or Theme.headerSecondary)
                    or (ref.affordable and (routeStyle and routeStyle.background or Theme.surface) or Theme.surfaceMuted),
                borderColor = selected and (routeStyle and routeStyle.border or Theme.lineStrong)
                    or (ref.affordable and (routeStyle and routeStyle.border or Theme.line) or Theme.disabled),
                borderLeftWidth = selected and 3 or 1,
                borderLeftColor = selected and (routeStyle and routeStyle.border or Theme.accent)
                    or (ref.affordable and (routeStyle and routeStyle.border or Theme.line) or Theme.disabled),
            })
            ref.marker:SetText((selected and "▣ " or "□ ") .. string.format("%02d", rowIndex))
            ref.marker:SetStyle({
                fontColor = selected and Theme.accent
                    or (ref.affordable and Theme.info or Theme.disabled),
            })
            ref.text:SetStyle({
                fontColor = selected and (routeStyle and routeStyle.text or Theme.textOnDark)
                    or (ref.affordable and Theme.text or Theme.disabled),
            })
        end
        submitButton:SetDisabled(false)
        submitButton:SetText("提交处理意见")
        submitButton:SetStyle({
            backgroundColor = Theme.header,
            borderColor = Theme.accent,
            textColor = Theme.textOnDark,
        })
    end

    for index, choice in ipairs(event.choices or {}) do
        local highSchoolRomanceBlocked = choice.relationshipRoute == "lover"
            and StudentCareerSystem.IsHighSchoolStudent(state)
        local exclusiveRomanceBlocked = choice.relationshipRoute == "lover"
            and choice.disallowPartnerReplacement == true
            and LifeBackgroundData.HasExistingPartner(
                state.lifeBackground, event.npcIds and event.npcIds[1]
            )
        local buffBlockReason, activeBuff = ActiveBuffSystem.BlockReasonForChoice(state, choice)
        local accidentBlockReason = CarAccidentService.BlockReasonForChoice(state, choice)
        local jingTaiBlockReason = JingTaiService.BlockReasonForChoice(state, choice)
        local zhouKaidanBlockReason = ZhouKaidanService.BlockReasonForChoice(state, choice)
        local smallAccidentBlockReason = SmallBodyAccidentService.BlockReasonForChoice(state, choice)
        local dentalBlockReason = DentalConditionService.BlockReasonForChoice(state, choice)
        local affordable = not highSchoolRomanceBlocked and not exclusiveRomanceBlocked
            and not choice.coldActionBlocked
            and not buffBlockReason
            and not accidentBlockReason
            and not jingTaiBlockReason
            and not zhouKaidanBlockReason
            and not smallAccidentBlockReason
            and not dentalBlockReason
            and (not choice.cost or EconomySystem.CanAfford(state, choice.cost))
        local routeStyle = NpcRelationshipPresentation.RouteStyle(choice.relationshipRoute)
        local marker = Label("□ " .. string.format("%02d", index), {
            width = 50,
            fontSize = 10,
            fontColor = affordable and Theme.info or Theme.disabled,
        })
        local row = UI.Panel {
            width = "100%",
            minHeight = 50,
            paddingHorizontal = 12,
            paddingVertical = 10,
            flexDirection = "row",
            alignItems = "center",
            backgroundColor = affordable and (routeStyle and routeStyle.background or Theme.surface) or Theme.surfaceMuted,
            borderWidth = 1,
            borderColor = affordable and (routeStyle and routeStyle.border or Theme.line) or Theme.disabled,
            borderRadius = 0,
            opacity = affordable and 1 or 0.62,
            cursor = affordable and "pointer" or "default",
            children = { marker },
            onClick = function(self)
                if affordable then SelectChoice(choice, index) end
            end,
        }
        local choiceText = Label(choice.text, {
            width = "100%", fontSize = 14,
            fontColor = affordable and (routeStyle and routeStyle.text or Theme.text) or Theme.disabled,
        })
        local choiceTextChildren = { choiceText }
        if routeStyle then
            table.insert(choiceTextChildren, 1, Label(routeStyle.icon .. " " .. routeStyle.label, {
                width = "100%", fontSize = 9, fontColor = routeStyle.text,
            }))
        end
        if choice.consequenceHint then
            table.insert(choiceTextChildren, Label(choice.consequenceHint, {
                width = "100%", fontSize = 9,
                fontColor = affordable and (routeStyle and routeStyle.text or Theme.muted) or Theme.disabled,
            }))
        end
        if choice.injuryWarning then
            table.insert(choiceTextChildren, Label(choice.injuryWarning, {
                width = "100%", fontSize = 9, fontColor = Theme.danger,
                whiteSpace = "normal", wordBreak = "break-word",
            }))
        elseif choice.injuryStatusHint then
            table.insert(choiceTextChildren, Label(choice.injuryStatusHint, {
                width = "100%", fontSize = 9, fontColor = Theme.accentDark,
                whiteSpace = "normal", wordBreak = "break-word",
            }))
        end
        if choice.coldRiskHint then
            table.insert(choiceTextChildren, Label(choice.coldRiskHint, {
                width = "100%", fontSize = 9,
                fontColor = choice.coldActionBlocked and Theme.disabled
                    or (choice.coldRiskHint:find("‼", 1, true) and Theme.danger or Theme.accentDark),
                whiteSpace = "normal", wordBreak = "break-word",
            }))
        end
        if highSchoolRomanceBlocked then
            table.insert(choiceTextChildren, Label("高中阶段暂不开放恋人分流", {
                width = "100%", fontSize = 9, fontColor = Theme.disabled,
            }))
        end
        if exclusiveRomanceBlocked then
            table.insert(choiceTextChildren, Label("你目前已经有一段需要认真对待的关系。", {
                width = "100%", fontSize = 9, fontColor = Theme.disabled,
            }))
        end
        if buffBlockReason then
            table.insert(choiceTextChildren, Label(buffBlockReason, {
                width = "100%", fontSize = 9, fontColor = Theme.disabled,
                whiteSpace = "normal", wordBreak = "break-word",
            }))
            table.insert(choiceTextChildren, Label(
                string.format("剩余：%d 个月", activeBuff.remainingMonths or 0), {
                    width = "100%", fontSize = 9, fontColor = Theme.disabled,
                }
            ))
            if choice.blockedNpcText then
                table.insert(choiceTextChildren, Label(choice.blockedNpcText, {
                    width = "100%", fontSize = 9, fontColor = Theme.muted,
                    whiteSpace = "normal", wordBreak = "break-word",
                }))
            end
        end
        if accidentBlockReason then
            table.insert(choiceTextChildren, Label(accidentBlockReason, {
                width = "100%", fontSize = 9, fontColor = Theme.disabled,
                whiteSpace = "normal", wordBreak = "break-word",
            }))
        end
        if smallAccidentBlockReason then
            table.insert(choiceTextChildren, Label(smallAccidentBlockReason, {
                width = "100%", fontSize = 9, fontColor = Theme.disabled,
                whiteSpace = "normal", wordBreak = "break-word",
            }))
        end
        if dentalBlockReason then
            table.insert(choiceTextChildren, Label(dentalBlockReason, {
                width = "100%", fontSize = 9, fontColor = Theme.disabled,
                whiteSpace = "normal", wordBreak = "break-word",
            }))
        end
        if jingTaiBlockReason then
            table.insert(choiceTextChildren, Label(jingTaiBlockReason, {
                width = "100%", fontSize = 9, fontColor = Theme.disabled,
                whiteSpace = "normal", wordBreak = "break-word",
            }))
        end
        if zhouKaidanBlockReason then
            table.insert(choiceTextChildren, Label(zhouKaidanBlockReason, {
                width = "100%", fontSize = 9, fontColor = Theme.disabled,
                whiteSpace = "normal", wordBreak = "break-word",
            }))
        end
        row:AddChild(UI.Panel { flexGrow = 1, minWidth = 0, gap = 3, children = choiceTextChildren })
        if choice.cost then
            row:AddChild(MoneyDisplay.Amount(-choice.cost, {
                fontSize = 10,
                iconSize = 14,
                fontColor = affordable and Theme.accentDark or Theme.disabled,
            }))
        end
        table.insert(rows, row)
        table.insert(rowRefs, {
            panel = row,
            marker = marker,
            text = choiceText,
            affordable = affordable,
            routeStyle = routeStyle,
        })
    end

    submitButton = PrimaryAction("请选择一项", function(self)
        if selectedChoiceId and not submitting then
            submitting = true
            self:SetDisabled(true)
            self:SetText("正在归档...")
            local result = callbacks.onResolveMonth(selectedChoiceId)
            if result ~= true then
                submitting = false
                self:SetDisabled(false)
                self:SetText(result == "resolve_failed"
                    and "处理失败，请重试" or "提交处理意见")
            end
        end
    end, true)

    local eventTextChildren = {
        NpcLinkedText(event.title, {
            fontSize = 17,
            fontWeight = "bold",
            lineHeight = 1.3,
            lineGap = 2,
            forceLinkedLayout = true,
            npcWrapWidth = eventTextWidth,
            linkedNpcId = linkedNpcId,
            disableNpcLink = linkedNpcId == nil,
        }, callbacks),
    }
    local originRow = BuildOriginRow()
    if originRow then table.insert(eventTextChildren, originRow) end
    table.insert(eventTextChildren, NpcLinkedText(FlowEventBody(event.body), {
        fontSize = 14,
        fontColor = Theme.text,
        lineHeight = 1.45,
        lineGap = 2,
        forceLinkedLayout = true,
        npcWrapWidth = eventTextWidth,
        linkedNpcId = linkedNpcId,
        disableNpcLink = linkedNpcId == nil or titleUsesNpcLink,
    }, callbacks))

    local content = {
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "flex-start",
            gap = 10,
            children = {
                UI.Panel {
                    width = eventPortrait and 58 or 38,
                    height = eventPortrait and 58 or 38,
                    flexShrink = 0,
                    justifyContent = "center",
                    alignItems = "center",
                    backgroundColor = Theme.backgroundSecondary,
                    borderWidth = 1,
                    borderColor = Theme.line,
                    borderRadius = 0,
                    overflow = "hidden",
                    cursor = linkedNpcId and "pointer" or "default",
                    onClick = linkedNpcId and function()
                        if callbacks.onOpenNpc then callbacks.onOpenNpc(linkedNpcId) end
                    end or nil,
                    children = eventPortrait and {
                        UI.Panel {
                            width = eventPortraitSize,
                            height = eventPortraitSize,
                            flexShrink = 0,
                            translateX = eventPortraitOffsetX,
                            backgroundImage = eventPortrait,
                            backgroundFit = "contain",
                        },
                    } or { PixelIcon.Build(ResolveEventIcon(event), 24) },
                },
                UI.Panel {
                    flexGrow = 1,
                    flexShrink = 1,
                    minWidth = 0,
                    gap = 8,
                    children = eventTextChildren,
                },
            },
        },
    }
    local relationshipContext = NpcRelationshipPresentation.BuildEventContext(state, event)
    if relationshipContext then table.insert(content, relationshipContext) end
    local relationshipNotice = NpcRelationshipPresentation.BuildRelationshipNodeNotice(event)
    if relationshipNotice then table.insert(content, relationshipNotice) end
    for _, row in ipairs(rows) do
        table.insert(content, row)
    end
    table.insert(content, submitButton)

    local section = ArchiveSection("RESPONSE", ">> 待本人处理 <<", "", content, {
        backgroundColor = Theme.surface,
        borderLeftColor = Theme.accent,
        borderLeftWidth = 2,
        borderRightWidth = 1,
        borderRightColor = Theme.line,
        borderTopWidth = 0,
        borderTopColor = Theme.line,
        borderBottomWidth = 1,
        borderBottomColor = Theme.line,
        accentColor = Theme.accent,
        titleBar = true,
        rightWidget = EventTypeTags(event),
    })
    section.id = "tutorial-response-event"
    return section
end

local function ForcedChoiceBlockReason(state, event, choice)
    if choice.relationshipRoute == "lover" and StudentCareerSystem.IsHighSchoolStudent(state) then
        return "当前人生阶段不能选择这条关系路线。"
    end
    if choice.relationshipRoute == "lover"
        and choice.disallowPartnerReplacement == true
        and LifeBackgroundData.HasExistingPartner(
            state.lifeBackground, event.npcIds and event.npcIds[1]
        ) then
        return "当前关系状态不允许选择这一项。"
    end
    if choice.coldActionBlocked then return "当前疾病状态不允许选择这一项。" end
    local reason = ActiveBuffSystem.BlockReasonForChoice(state, choice)
        or CarAccidentService.BlockReasonForChoice(state, choice)
        or JingTaiService.BlockReasonForChoice(state, choice)
        or ZhouKaidanService.BlockReasonForChoice(state, choice)
        or SmallBodyAccidentService.BlockReasonForChoice(state, choice)
        or DentalConditionService.BlockReasonForChoice(state, choice)
    if reason then return tostring(reason) end
    if choice.cost and not choice.allowsMedicalDebt
        and not EconomySystem.CanAfford(state, choice.cost) then
        return string.format("活钱不足：需要 %d。", choice.cost)
    end
    return nil
end

local function ForcedChoiceSummary(choice)
    if choice.consequenceHint and choice.consequenceHint ~= "" then
        return choice.consequenceHint
    end
    if type(choice.resultText) == "table" then return table.concat(choice.resultText, " ") end
    if type(choice.result) == "table" then return table.concat(choice.result, " ") end
    return choice.resultText or choice.result or "选择后将立即结算本月处理结果。"
end

local function BuildForcedResponsePage(state, event, callbacks)
    local options = {}
    local loanAdChoices = {}
    for _, choice in ipairs(event.choices or {}) do
        local blockReason = ForcedChoiceBlockReason(state, event, choice)
        local summary = ForcedChoiceSummary(choice)
        local requiresLoanAd = not blockReason and choice.allowsMedicalDebt
            and choice.seriousInjuryPartId ~= nil and (choice.cost or 0) > 0
            and not EconomySystem.CanAfford(state, choice.cost)
        if requiresLoanAd then loanAdChoices[choice.id] = true end
        local interest = requiresLoanAd and math.floor(
            choice.cost * DebtData.CarAccidentMedicalLoan.interestRate + 0.5
        ) or 0
        table.insert(options, {
            id = choice.id,
            title = choice.text or "处理这件事",
            description = blockReason or (requiresLoanAd
                and (summary .. "\n\n当前活钱不足。完整观看广告后，将自动借款并完成本次急诊处理。")
                or summary),
            resultSummary = blockReason and summary or (requiresLoanAd
                and string.format(
                    "借款本金 %d · 利息 %d · 总债务 %d；借款直接支付医疗费，不进入钱包。",
                    choice.cost, interest, choice.cost + interest
                ) or (choice.cost
                and (choice.allowsMedicalDebt
                    and string.format("费用 %d；当前余额足够，将直接支付。", choice.cost)
                    or string.format("需要支付活钱 %d。", choice.cost))
                or "选择后立即执行，不会自动替你撤销。")),
            confirmHint = requiresLoanAd
                and (summary .. "\n完整观看广告成功后会直接建立医疗债务并执行治疗，不需要再次点击。")
                or summary,
            confirmText = requiresLoanAd and "看广告并借款治疗" or nil,
            disabled = blockReason ~= nil,
            accent = choice.gameOver and "orange" or nil,
            icon = choice.gameOver and PixelIcon.Paths.warning
                or (event.source == "body" and PixelIcon.Paths.health or ResolveEventIcon(event)),
        })
    end
    return ForcedDecisionPage.Build {
        event = {
            id = event.id,
            category = "FORCED_DECISION",
            title = event.title or "必须处理的事项",
            description = (event.body or event.description
                or "这件事不能通过离开页面自动解决。")
                .. (event.medicalLoanAdMessage
                    and ("\n\n" .. event.medicalLoanAdMessage) or ""),
            image = event.forcedEventImage
                or (event.source == "body" and PixelIcon.Paths.warning or ResolveEventIcon(event)),
            warningText = "请选择处理方式。未完成选择前，其他页面暂时不可用。",
            options = options,
        },
        onConfirm = function(choiceId)
            if loanAdChoices[choiceId] then
                callbacks.onWatchSeriousInjuryMedicalLoanAd(choiceId)
            else
                callbacks.onResolveMonth(choiceId)
            end
        end,
    }
end

local function BuildResponseResultSection(state, ledger, callbacks)
    local snapshot = ledger.eventResultSnapshot or {}
    local result = snapshot.resultText or ledger.directResult or { "本月没有需要本人回应的事项。" }
    local choiceChanges = snapshot.choiceChanges or {}
    local monthlyChanges = snapshot.monthlyChanges or snapshot.visibleChanges or {}
    local automaticEventImpacts = snapshot.automaticEventImpacts or {}
    local resultTextWidth = math.max(160, math.min(350, UI.GetWidth() - 70))
    local nextLabel = state.time.month == 12 and "查看年度总结  →"
        or string.format("进入 %02d 月  →", state.time.month + 1)
    local advancing = false
    local categoryLabels = {
        TRAINING = "训练",
        BODY = "身体",
        STATE = "状态",
        RELATIONSHIP = "关系",
        OTHER = "其他",
    }
    local function ChangeValue(change)
        if change.changeType == "TRANSITION" then
            return tostring(change.before) .. " → " .. tostring(change.after)
        elseif change.changeType == "TOTAL" then
            return tostring(change.after) .. "次"
        elseif change.changeType == "COUNT" then
            return change.delta > 0 and ("+" .. tostring(change.delta)) or tostring(change.delta)
        end
        if change.delta > 0 then return "↑" .. tostring(change.delta) end
        return "↓" .. tostring(math.abs(change.delta))
    end

    local content = {}
    local resultNpcId = FirstEligibleEventNpcId(state, ledger.responseEvent)
    local resultNpc = NpcLinkEntry(resultNpcId)
    local newlyIntroducedNpcIds = snapshot.newlyIntroducedNpcIds
        or ledger.newlyIntroducedNpcIds or {}
    local resultNpcLinkUsed = false
    for _, line in ipairs(result) do
        local lineNpcId = nil
        if line:find("已解锁：", 1, true) == 1 then
            for _, npcId in ipairs(newlyIntroducedNpcIds) do
                local npc = NpcLinkEntry(npcId)
                if npc and line:find(npc.name, 1, true) then
                    lineNpcId = npcId
                    break
                end
            end
        end
        if not lineNpcId and not resultNpcLinkUsed then lineNpcId = resultNpcId end
        local lineNpc = NpcLinkEntry(lineNpcId)
        local canLinkNpc = lineNpc ~= nil
        local isHeadline = #content == 0
        table.insert(content, NpcLinkedText(line, {
            fontSize = isHeadline and 15 or 12,
            fontWeight = isHeadline and "bold" or "normal",
            fontColor = isHeadline and Theme.text or Theme.lineStrong,
            lineHeight = isHeadline and 1.35 or 1.45,
            lineGap = isHeadline and 2 or 3,
            npcWrapWidth = resultTextWidth,
            forceLinkedLayout = true,
            disableNpcLink = not canLinkNpc,
            linkedNpcId = lineNpcId,
        }, callbacks))
        if canLinkNpc and lineNpcId == resultNpcId
            and line:find(lineNpc.name, 1, true) then
            resultNpcLinkUsed = true
        end
    end

    if #result > 1 then
        table.insert(content, UI.Panel { width = "100%", height = 4, flexShrink = 0 })
    end
    if ledger.fatherMemoryText then
        table.insert(content, UI.Panel {
            width = "100%",
            paddingHorizontal = 10,
            paddingVertical = 9,
            gap = 4,
            borderLeftWidth = 3,
            borderLeftColor = Theme.danger,
            backgroundColor = Theme.backgroundSecondary,
            children = {
                Label("想起父亲", {
                    fontSize = 10, fontWeight = "bold", fontColor = Theme.danger,
                }),
                Label(ledger.fatherMemoryText, {
                    width = "100%", fontSize = 11, fontColor = Theme.text,
                    whiteSpace = "normal", wordBreak = "break-word", lineHeight = 1.5,
                }),
                Label("压力 +10　精力 -10", {
                    fontSize = 9, fontColor = Theme.muted,
                }),
            },
        })
    end

    local function AppendStageChangeCards(changes)
        for _, change in ipairs(changes) do
            local card = NpcRelationshipPresentation.BuildStageChangeCard(change)
            if card then table.insert(content, card) end
        end
    end
    AppendStageChangeCards(choiceChanges)
    AppendStageChangeCards(monthlyChanges)

    local function AppendChangeSection(title, changes)
        local visibleCount = 0
        for _, change in ipairs(changes) do
            if change.changeType ~= "TRANSITION" then visibleCount = visibleCount + 1 end
        end
        if visibleCount == 0 then return end
        table.insert(content, Divider(Theme.lineStrong))
        table.insert(content, Label(title, { fontSize = 11, fontColor = Theme.info }))
        for _, category in ipairs({ "TRAINING", "BODY", "STATE", "RELATIONSHIP", "OTHER" }) do
            local categoryShown = false
            for _, change in ipairs(changes) do
                if change.category == category and change.changeType ~= "TRANSITION" then
                    if not categoryShown then
                        categoryShown = true
                        table.insert(content, Label(categoryLabels[category] or "其他", {
                            fontSize = 9,
                            fontColor = Theme.muted,
                            marginTop = 3,
                        }))
                    end
                    table.insert(content, UI.Panel {
                        width = "100%",
                        minHeight = 20,
                        flexDirection = "row",
                        alignItems = "center",
                        children = {
                            Label(change.label, { flexGrow = 1, fontSize = 11 }),
                            Label(ChangeValue(change), {
                                fontSize = 11,
                                fontColor = Theme.text,
                                textAlign = "right",
                            }),
                        },
                    })
                end
            end
        end
    end
    AppendChangeSection("这次行动", choiceChanges)
    for _, impact in ipairs(automaticEventImpacts) do
        local values = {}
        for _, change in ipairs(impact.changes or {}) do
            table.insert(values, string.format(
                "%s %s",
                change.label,
                ResultValueFormatter.Signed(change.delta)
            ))
        end
        if #values > 0 then
            table.insert(content, UI.Panel {
                width = "100%",
                paddingHorizontal = 8,
                paddingVertical = 7,
                borderLeftWidth = 2,
                borderLeftColor = Theme.accent,
                backgroundColor = Theme.backgroundSecondary,
                children = {
                    Label(string.format(
                        "受到「%s」影响：%s",
                        impact.title or "普通事件",
                        table.concat(values, "，")
                    ), {
                        width = "100%",
                        fontSize = 10,
                        fontColor = Theme.text,
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                    }),
                },
            })
        end
    end
    AppendChangeSection("本月其余情况", monthlyChanges)
    local bodyDelta = ledger.bodyAttributeSnapshot and ledger.bodyAttributeSnapshot.delta or {}
    local bodyDataChanged = (bodyDelta.weightKg or 0) ~= 0
        or (bodyDelta.bodyFatPercent or 0) ~= 0
        or (bodyDelta.muscleMassKg or 0) ~= 0
        or (bodyDelta.strength or 0) ~= 0
        or (bodyDelta.endurance or 0) ~= 0
    if bodyDataChanged then
        table.insert(content, UI.Panel {
            width = "100%",
            minHeight = 32,
            paddingHorizontal = 7,
            justifyContent = "center",
            borderLeftWidth = 2,
            borderLeftColor = Theme.accentDark,
            backgroundColor = Theme.surfaceRaised,
            children = {
                Label("身体印象已更新。前往【本人】查看  →", {
                    fontSize = 10,
                    fontColor = Theme.text,
                }),
            },
            cursor = "pointer",
            onClick = function(self)
                callbacks.onProfileTabChange("OVERVIEW")
                callbacks.onNavigate("PROFILE")
            end,
        })
    end
    local careerPromotion = ledger.careerPromotion
    if careerPromotion and (careerPromotion.newLevel or 0)
        > (careerPromotion.oldLevel or 0) then
        table.insert(content, UI.Panel {
            width = "100%",
            minHeight = 78,
            paddingHorizontal = 12,
            paddingVertical = 11,
            gap = 5,
            borderLeftWidth = 4,
            borderLeftColor = Theme.accent,
            backgroundColor = { 235, 226, 193, 255 },
            children = {
                Label("◆ 本月升职", {
                    width = "100%",
                    fontSize = 11,
                    fontWeight = "bold",
                    fontColor = Theme.accentDark,
                }),
                Label(string.format(
                    "职业 Lv.%d  →  Lv.%d",
                    careerPromotion.oldLevel,
                    careerPromotion.newLevel
                ), {
                    width = "100%",
                    fontSize = 15,
                    fontWeight = "bold",
                    fontColor = Theme.text,
                }),
                Label("本月工作表现达到晋升要求。", {
                    width = "100%",
                    fontSize = 9,
                    fontColor = Theme.lineStrong,
                }),
            },
        })
    end
    if ledger.monthlyIncomeCredited or ledger.monthlyHousingCharged
        or ledger.monthlyFamilyObligationCharged or ledger.monthlyPetCostCharged then
        local moneyChanges = ledger.moneyChanges or {}
        local openingBalance = EconomySystem.Balance(state)
        local closingBalance = openingBalance
        if #moneyChanges > 0 then
            local first = moneyChanges[1]
            openingBalance = (first.balance or 0) - (first.delta or 0)
            closingBalance = moneyChanges[#moneyChanges].balance or openingBalance
        end
        local income = ledger.monthlyIncome or 0
        local housing = ledger.monthlyHousingCost or 0
        local debt = ledger.debtRepayment or 0
        local familyObligation = ledger.monthlyFamilyObligationCost or 0
        local petCost = ledger.monthlyPetCost or 0
        local gymPartTimeIncome = 0
        local officeOvertimeIncome = 0
        local movingCost = 0
        local divorcePropertySplit = 0
        for _, change in ipairs(moneyChanges) do
            local sourceId = tostring(change.sourceId or "")
            local delta = change.delta or 0
            if delta > 0 and sourceId:find("gym_part_time:", 1, true) == 1 then
                gymPartTimeIncome = gymPartTimeIncome + delta
            elseif delta > 0 and sourceId == "office_earning" then
                officeOvertimeIncome = officeOvertimeIncome + delta
            elseif delta < 0 and sourceId == "moving_cost" then
                movingCost = movingCost - delta
            elseif delta < 0 and sourceId == "divorce_property_split" then
                divorcePropertySplit = divorcePropertySplit - delta
            end
        end
        local knownChange = income + gymPartTimeIncome + officeOvertimeIncome
            - housing - debt - familyObligation - petCost
            - movingCost - divorcePropertySplit
        local totalChange = closingBalance - openingBalance
        local otherChange = totalChange - knownChange
        local background = state.lifeBackground or {}
        local incomeText
        if income <= 0 then
            incomeText = "工资没有到账。"
        elseif state.employmentStatus == "unemployed" or state.incomeMode == "unemployed" then
            incomeText = "工资没有到账。"
        elseif (state.identity and state.identity.category or state.occupation) == "family_caregiver" then
            incomeText = string.format("家庭公共账户 +%d", income)
        elseif (state.identity and state.identity.category or state.occupation) == "freelancer" then
            incomeText = string.format("零活到账 +%d", income)
        elseif (state.identity and state.identity.category or state.occupation) == "student" then
            incomeText = string.format("家庭拨款 +%d", income)
        else
            incomeText = string.format("工资到账 +%d", income)
        end
        local housingName = background.residence == "alone" and "独居住房"
            or background.residence == "shared" and "合租住房"
            or background.residence == "with_partner" and background.relationship == "married"
                and "共同住房贷"
            or background.residence == "with_partner" and "共同房租"
            or "住房支出"
        local billChildren = {
            Label(incomeText, { fontSize = 11, fontColor = Theme.text }),
        }
        if gymPartTimeIncome > 0 then
            table.insert(billChildren, Label(string.format(
                "健身房兼职 +%d", gymPartTimeIncome), {
                fontSize = 11, fontColor = Theme.text,
            }))
        end
        if officeOvertimeIncome > 0 then
            table.insert(billChildren, Label(string.format(
                "公司工位加班 +%d", officeOvertimeIncome), {
                fontSize = 11, fontColor = Theme.text,
            }))
        end
        if (ledger.monthlyHousingExpectedCost or housing) > 0 then
            table.insert(billChildren, Label(string.format("%s -%d", housingName, housing), {
                fontSize = 11, fontColor = Theme.text,
            }))
        end
        if debt > 0 then
            table.insert(billChildren, Label(string.format("债务还款 -%d", debt), {
                fontSize = 11, fontColor = Theme.text,
            }))
        end
        if movingCost > 0 then
            table.insert(billChildren, Label(string.format("搬家费用 -%d", movingCost), {
                fontSize = 11, fontColor = Theme.text,
            }))
        end
        if divorcePropertySplit > 0 then
            table.insert(billChildren, Label(string.format(
                "离婚财产分割 -%d", divorcePropertySplit), {
                fontSize = 11, fontColor = Theme.text,
            }))
        end
        if ledger.monthlyFamilyObligationKind == "child" then
            table.insert(billChildren, Label(string.format(
                "孩子费用 -%d", familyObligation), {
                fontSize = 11, fontColor = Theme.text,
            }))
        elseif ledger.monthlyFamilyObligationKind == "elder" then
            table.insert(billChildren, Label(string.format(
                "长辈照护费用 -%d", familyObligation), {
                fontSize = 11, fontColor = Theme.text,
            }))
        elseif ledger.monthlyFamilyObligationKind == "alimony" then
            table.insert(billChildren, Label(string.format(
                "赡养费 -%d", familyObligation), {
                fontSize = 11, fontColor = Theme.text,
            }))
        end
        if (ledger.monthlyPetCostExpected or petCost) > 0 then
            table.insert(billChildren, Label(string.format("宠物费用 -%d", petCost), {
                fontSize = 11, fontColor = Theme.text,
            }))
        end
        if otherChange ~= 0 then
            table.insert(billChildren, Label(string.format("本月其他收支 %s%d",
                otherChange > 0 and "+" or "", otherChange), {
                fontSize = 11, fontColor = Theme.text,
            }))
        end
        table.insert(billChildren, Label(string.format("活钱：%d → %d",
            openingBalance, closingBalance), {
            fontSize = 12, fontWeight = "bold", fontColor = Theme.accentDark,
        }))
        table.insert(content, UI.Panel {
            width = "100%",
            minHeight = 52,
            paddingHorizontal = 12,
            paddingVertical = 9,
            gap = 3,
            borderLeftWidth = 3,
            borderLeftColor = totalChange >= 0 and Theme.accentDark or Theme.danger,
            backgroundColor = Theme.surfaceRaised,
            children = billChildren,
        })
    end
    table.insert(content, UI.Panel {
        width = "100%",
        minHeight = 58,
        flexShrink = 0,
        paddingTop = 4,
        paddingBottom = 8,
        justifyContent = "center",
        alignItems = "center",
        children = {
            PrimaryAction(nextLabel, function(self)
                if advancing then return end
                advancing = true
                self:SetDisabled(true)
                callbacks.onNextMonth()
            end, false),
        },
    })

    return ArchiveSection("RESPONSE", ">> 处理结果 <<", "", content, {
        backgroundColor = Theme.surface,
        borderLeftColor = Theme.accent,
        borderLeftWidth = 2,
        accentColor = Theme.accent,
        titleBar = true,
    })
end

local function BuildAnnualReportPage(state, callbacks)
    local report = state.currentYearReport
    local wish = Definitions.WishLabels[report.initialWish] or "未登记"
    local commitment = Definitions.AnnualCommitmentLabels[report.commitment] or "未登记"
    local annualUnlocks = {}
    for _, unlock in ipairs(report.unlocks or {}) do table.insert(annualUnlocks, unlock) end
    table.insert(annualUnlocks, "结束人生")
    local function ReportEntry(label, primary, secondary, divider)
        local primaryText = primary or "未记录"
        local primaryHeight = TextLayout.EstimateMinHeight(primaryText, {
            fontSize = 15,
            fontWeight = "bold",
            lineHeight = 1.35,
            availableWidth = 300,
            safetyWidth = 18,
            extraHeight = 8,
        })
        local entryChildren = {
            Label(label, {
                width = "100%", height = "auto", flexShrink = 0,
                fontSize = 10, fontColor = Theme.info,
            }),
            Label(primaryText, {
                width = "100%", height = "auto", minHeight = math.max(24, primaryHeight),
                flexShrink = 0,
                fontSize = 15,
                fontWeight = "bold",
                lineHeight = 1.35,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
        }
        if secondary and secondary ~= "" then
            local secondaryHeight = TextLayout.EstimateMinHeight(secondary, {
                fontSize = 13,
                fontWeight = "bold",
                lineHeight = 1.4,
                availableWidth = 300,
                safetyWidth = 18,
                extraHeight = 8,
            })
            table.insert(entryChildren, Label(secondary, {
                width = "100%", height = "auto", minHeight = math.max(22, secondaryHeight),
                flexShrink = 0,
                fontSize = 13,
                fontWeight = "bold",
                lineHeight = 1.4,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }))
        end
        if divider then table.insert(entryChildren, Divider(Theme.line)) end
        return UI.Panel {
            width = "100%", height = "auto", flexShrink = 0,
            gap = 6,
            paddingBottom = divider and 2 or 4,
            children = entryChildren,
        }
    end
    local reportChildren = {}
    local function AddEntry(...)
        table.insert(reportChildren, ReportEntry(...))
    end
    AddEntry("年初愿望", wish, nil, true)
    AddEntry("年度安排", commitment, nil, true)
    AddEntry("实际发生", report.actualText, nil, false)
    AddEntry("身体结果", report.bodyText, nil, false)
    AddEntry("生活状态", report.lifeState or "仍在运行", nil, false)
    if report.trainingProjectText then
        AddEntry("训练课题", report.trainingProjectText, nil, false)
    end
    AddEntry("最重要的人", report.importantPerson or "暂无",
        report.importantPersonText or "本年度没有形成稳定的人物关系。", true)
    AddEntry("年度结果", report.endingTitle or "年度已结束",
        report.endingText or report.identification, false)
    AddEntry("已解锁", table.concat(annualUnlocks, " / "), nil, false)
    table.insert(reportChildren, UI.Button {
        text = "身体印象已完成年度更新　前往【本人】查看  →",
        width = "100%", height = 34, fontSize = 10,
        backgroundColor = Theme.surfaceRaised,
        hoverBackgroundColor = Theme.surfaceMuted,
        pressedBackgroundColor = Theme.surfaceMuted,
        textColor = Theme.text, borderWidth = 1,
        borderColor = Theme.accentDark, borderRadius = 0,
        onClick = function(self)
            callbacks.onProfileTabChange("OVERVIEW")
            callbacks.onNavigate("PROFILE")
        end,
    })
    table.insert(reportChildren,
        PrimaryAction("登记下一年度安排  →", function(self)
            callbacks.onBeginNextYearPlan()
        end, false))
    table.insert(reportChildren, UI.Button {
        text = "结束这一生", width = "100%", height = 38,
        fontSize = 11, fontWeight = "bold",
        backgroundColor = Theme.danger,
        hoverBackgroundColor = { 148, 48, 42, 255 },
        pressedBackgroundColor = { 116, 35, 31, 255 },
        textColor = Theme.textOnDark, borderWidth = 2,
        borderColor = Theme.danger, borderRadius = 0,
        onClick = function() callbacks.onRequestEndLife() end,
    })
    return ArchiveSection("ANNUAL REPORT", string.format(
        "%s · 第 %02d 年身体运行报告",
        report.playerName or state.playerName or "本人",
        report.year
    ), "ARCHIVED", reportChildren,
        { backgroundColor = Theme.surface, titleBar = true, borderLeftColor = Theme.success })
end

local function BuildMonthPage(state, callbacks, buildAnomalySummary, sceneActions)
    local familyPage = FatherIllnessView.Build(state, callbacks)
    if familyPage then return { familyPage } end
    local accidentPage = CarAccidentView.Build(state, callbacks)
    if accidentPage then return { accidentPage } end
    local careerPage = StudentCareerView.Build(state, callbacks)
    if careerPage then return { careerPage } end
    if (state.phase == "YEAR_REPORT" or state.phase == "ANNUAL_PLAN")
        and state.currentYearReport then
        return { BuildAnnualReportPage(state, callbacks) }
    end
    local ledger = state.currentLedger
    if not ledger then
        return {
            ArchiveSection("MONTH", "本月档案", "NOT GENERATED", {
                Label("月份数据尚未生成。", { fontSize = 14 }),
                PrimaryAction("生成本月档案  →", function(self)
                    callbacks.onPrepareMonth()
                end, false),
            }),
        }
    end

    local forcedResponse = state.phase == "MONTH_ACTIVE"
        and IsForcedResponseEvent(ledger.responseEvent)
    if forcedResponse then
        return { BuildForcedResponsePage(state, ledger.responseEvent, callbacks) }
    end

    if state.phase == "MONTH_RESULT" then
        local liveStatus = BuildLiveStatus(state)
        local children = {
            BuildPixelScenePanel(state, callbacks, sceneActions, liveStatus),
            liveStatus,
        }
        local trainingProjectPanel = TrainingProjectPanel.Build(state, ledger, callbacks)
        if trainingProjectPanel then table.insert(children, trainingProjectPanel) end
        table.insert(children, BuildResponseResultSection(state, ledger, callbacks))
        return children
    end

    local liveStatus = BuildLiveStatus(state)
    local children = {}
    table.insert(children, BuildPixelScenePanel(state, callbacks, sceneActions, liveStatus))
    table.insert(children, liveStatus)
    local trainingProjectPanel = TrainingProjectPanel.Build(state, ledger, callbacks)
    if trainingProjectPanel then table.insert(children, trainingProjectPanel) end
    if state.phase == "MONTH_ACTIVE" and ledger.responseEvent then
        table.insert(children, BuildResponseSection(state, ledger, ledger.responseEvent, callbacks))
    elseif state.phase == "MONTH_ACTIVE" then
        local responseFallback = ArchiveSection("MONTH", "本月处理", "NO RESPONSE REQUIRED", {
            Label("本月没有向本人征求重大意见。", { fontSize = 14 }),
            PrimaryAction("完成本月归档  →", function(self)
                callbacks.onResolveMonth(nil)
            end, false),
        })
        responseFallback.id = "tutorial-response-event"
        table.insert(children, responseFallback)
    end
    return children
end

local function BuildProfilePage(state, callbacks, buildAnomalySummary)
    local wish = Definitions.WishLabels[state.initialWish] or "未登记"
    local contentPanel = UI.Panel { width = "100%", gap = 10 }
    local tabRefs = {}
    local BuildRelationsTab = nil
    local SetActiveTab = nil

    local identityDisplay = state.identity and state.identity.displayName
        or tostring(state.occupation or "身份未登记")
    if state.occupation == "student" and state.studentCareer then
        identityDisplay = identityDisplay .. string.format(
            " / 第 %d 年", StudentCareerSystem.StageYear(state)
        )
    elseif state.employmentStatus == "unemployed" then
        identityDisplay = "失业中"
    end

    local function BuildOverviewTab()
        return ProfileOverview.Build(state, {
            onNavigate = callbacks.onNavigate,
            canResign = StudentCareerSystem.CanResign(state),
            onRequestResignation = callbacks.onRequestResignation,
            onRequestEarlyDebtRepayment = callbacks.onRequestEarlyDebtRepayment,
            onOpenProfileBody = function()
                callbacks.onProfileTabChange("BODY")
                SetActiveTab("BODY")
            end,
            onOpenProfileRelations = function()
                callbacks.onProfileTabChange("RELATIONS")
                SetActiveTab("RELATIONS")
            end,
            onRequestNpcDivorce = function()
                local partnerNpcId = state.lifeBackground
                    and state.lifeBackground.partnerNpcId or nil
                callbacks.onRequestNpcDivorce(partnerNpcId)
            end,
            onRequestNpcBreakup = function()
                local partnerNpcId = state.lifeBackground
                    and state.lifeBackground.partnerNpcId or nil
                callbacks.onRequestNpcBreakup(partnerNpcId)
            end,
            onRequestMoveOut = callbacks.onRequestMoveOut,
        }, identityDisplay, wish)
    end

    local function BuildBodyTab()
        return ProfileBody.Build(state)
    end

    local function BuildNpcDetailLegacy()
        local npcId = state.profileNpcId
        if not npcId then return BuildRelationsTab() end
        local config = NpcPresentationData.Get(state, npcId)
        local npcRelation = NpcRelationshipService.EnsureState(state, npcId)
        if not config or not npcRelation then return BuildRelationsTab() end
        if not npcRelation.introCompleted then
            return ProfileComponents.ModuleCard("人物关系", "只听说过名字", {
                UI.Panel {
                    width = "100%",
                    minHeight = 40,
                    flexDirection = "row",
                    alignItems = "center",
                    borderBottomWidth = 1,
                    borderBottomColor = Theme.line,
                    children = {
                        Label("< 返回关系列表", {
                            flexGrow = 1, fontSize = 11, fontColor = Theme.info,
                        }),
                        Label("尚未正式见面", { fontSize = 10, fontColor = Theme.muted }),
                    },
                    onClick = function(self) callbacks.onCloseNpc() end,
                },
                UI.Panel {
                    width = "100%",
                    flexDirection = "row",
                    alignItems = "center",
                    gap = 8,
                    children = {
                        UI.Panel {
                            width = 36, height = 36,
                            justifyContent = "center", alignItems = "center",
                            backgroundColor = Theme.header,
                            children = { Label("?", {
                                fontSize = 17, fontColor = Theme.textOnDark,
                            }) },
                        },
                        Label(config.name, { fontSize = 17, fontColor = Theme.text }),
                    },
                },
                Label(config.unknownDescription or "只知道名字，其他资料还没有走进视野。", {
                    width = "100%",
                    fontSize = 12,
                    fontColor = Theme.muted,
                    whiteSpace = "normal",
                }),
            })
        end
        local sharedExperiences = NpcRelationshipService.SortedExperiences(state, npcId)
        local currentNpcState = npcRelation.formerLoverStatusText
            or npcRelation.currentState
            or "暂无新的观察记录。"
        local fields = NpcProfileService.UnlockedFields(state, npcId)
        local relationshipLabel = NpcRelationshipService.RelationshipLabel(state, npcId)
        local showArchiveCode = NpcRelationshipService.AwarenessAtLeast(npcRelation, "FAMILIAR")
        local availability = npcRelation.permanentlyGone and (npcRelation.departureLabel or "已永久离开")
            or (npcRelation.temporarilyUnavailable and "最近没有出现" or "仍可遇见")
        local children = {
            UI.Panel {
                width = "100%",
                minHeight = 40,
                flexDirection = "row",
                alignItems = "center",
                borderBottomWidth = 1,
                borderBottomColor = Theme.line,
                children = {
                    Label("< 返回关系列表", { flexGrow = 1, fontSize = 11, fontColor = Theme.info }),
                    Label(showArchiveCode and config.code or "刚刚认识", {
                        fontSize = 10, fontColor = Theme.muted,
                    }),
                },
                onClick = function(self) callbacks.onCloseNpc() end,
            },
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 8,
                children = {
                    UI.Panel {
                        width = 84,
                        height = 84,
                        flexShrink = 0,
                        justifyContent = "center",
                        alignItems = "center",
                        backgroundColor = Theme.backgroundSecondary,
                        backgroundImage = config.profilePortrait,
                        backgroundFit = config.profilePortrait and "contain" or nil,
                        borderWidth = 1,
                        borderColor = Theme.line,
                        children = config.profilePortrait and {}
                            or { PixelIcon.Build(PixelIcon.Paths.hierarchy, 20) },
                    },
                    UI.Panel {
                        flexGrow = 1,
                        minWidth = 0,
                        gap = 5,
                        children = {
                            Label(config.name, { fontSize = 17, fontColor = Theme.text }),
                            Label(config.subtitle, {
                                width = "100%", fontSize = 11, fontColor = Theme.muted,
                                whiteSpace = "normal", maxLines = 2,
                            }),
                        },
                    },
                },
            },
        }
        local personalityTags = NpcRelationshipPresentation.BuildPersonalityTags(config)
        if personalityTags then table.insert(children, personalityTags) end
        if fields.trainingIdentity then
            table.insert(children, FieldRow("身份说明", fields.trainingIdentity))
        end
        if fields.schedule then
            table.insert(children, FieldRow("通常出现", fields.schedule))
        end
        local knownIdentity = {}
        if fields.occupation then table.insert(knownIdentity, fields.occupation) end
        if #knownIdentity > 0 then
            table.insert(children, FieldRow("已知身份", table.concat(knownIdentity, "，")))
        end
        if fields.competition then
            table.insert(children, FieldRow("已知经历", fields.competition))
        end
        if fields.record then
            table.insert(children, FieldRow("重要记录", fields.record, Theme.success))
        end
        table.insert(children, FieldRow("当前关系", relationshipLabel))
        if not config.hideRelationshipTrack then
            table.insert(children, NpcRelationshipPresentation.BuildStageTrack(config, npcRelation))
        end
        table.insert(children, FieldRow("出现状态", availability))
        table.insert(children, IconCaption(PixelIcon.Paths.clock, "最近观察"))
        table.insert(children, Label(currentNpcState, { fontSize = 13 }))
        table.insert(children, IconCaption(PixelIcon.Paths.clip, "共同记录"))
        for _, experience in ipairs(sharedExperiences) do
            table.insert(children, Label("· " .. experience.text, { fontSize = 12, fontColor = Theme.muted }))
        end
        if #sharedExperiences == 0 then
            table.insert(children, Label("暂无需要单独归档的共同经历。", { fontSize = 12, fontColor = Theme.disabled }))
        end
        local revealedFlags = npcRelation.revealedFlags or {}
        local revealed = {}
        if revealedFlags.jiahao_name_seen or revealedFlags.real_name_revealed then
            table.insert(revealed, "已知姓名：" .. (config.realName or "嘉豪"))
        end
        if revealedFlags.auxiliary_levi_title then
            table.insert(revealed, "获得称号：编外莱维")
        end
        if revealedFlags.levi_second_shout then
            table.insert(revealed, "训练默契：能接上莱维的第二声")
        end
        if #revealed > 0 then
            table.insert(children, IconCaption(PixelIcon.Paths.ribbon, "已解锁资料"))
            for _, text in ipairs(revealed) do
                table.insert(children, Label("· " .. text, {
                    fontSize = 12,
                    fontColor = Theme.muted,
                }))
            end
        end
        if npcRelation.relationshipResult then
            table.insert(children, FieldRow(
                "关系结果",
                NpcRelationshipPresentation.ResultLabel(npcRelation.relationshipResult),
                Theme.success
            ))
        end
        return ProfileComponents.ModuleCard(
            "人物关系", showArchiveCode and config.code or "刚刚认识", children
        )
    end

    local function BuildNpcDetail()
        local detail = NpcRelationshipDetail.Build(state, state.profileNpcId, callbacks)
        if detail then return detail end
        return BuildNpcDetailLegacy()
    end

    BuildRelationsTab = function()
        local children = {}
        local knownNpcIds = NpcPresentationData.KnownIds(state)
        local visibleNpcIds = NpcPresentationData.VisibleIds(state)
        for _, npcId in ipairs(visibleNpcIds) do
            local config = NpcPresentationData.Get(state, npcId)
            local npcRelation = NpcRelationshipService.EnsureState(state, npcId)
            local onlyHeardAbout = not npcRelation.introCompleted
            local monthsSinceLastSeen = npcRelation.monthsSinceLastSeen or 0
            local relationText = onlyHeardAbout and "仅听说"
                or NpcRelationshipService.RelationshipLabel(state, npcId)
            local recentText = onlyHeardAbout and "尚未正式见面"
                or (npcRelation.permanentlyGone and (npcRelation.departureLabel or "已永久离开")
                or (npcRelation.temporarilyUnavailable and "最近没有出现")
                or npcRelation.formerLoverStatusText
                or (monthsSinceLastSeen == 0 and "本月有记录"
                or (tostring(monthsSinceLastSeen) .. " 个月未见")
                ))
            local recentIcon = npcRelation.permanentlyGone and PixelIcon.Paths.brokenLink
                or (npcRelation.temporarilyUnavailable and PixelIcon.Paths.ghost or PixelIcon.Paths.clock)
            local compactTags = not onlyHeardAbout and NpcRelationshipPresentation.BuildPersonalityTags(config, {
                limit = 2,
                compact = true,
                inline = true,
            }) or nil
            local interestSelected = NpcInterestService.IsSelected(state, npcId)
            local interestAvailable = not onlyHeardAbout
                and NpcInterestService.CanSelect(state, npcId)
            local interestButton = nil
            if interestSelected or interestAvailable then
                interestButton = UI.Button {
                    id = "tutorial-npc-interest-" .. tostring(npcId),
                    width = 62,
                    height = 31,
                    flexShrink = 0,
                    marginLeft = 6,
                    paddingHorizontal = 4,
                    text = interestSelected and "◎ 关注中" or "◎ 关注",
                    fontSize = 9,
                    fontWeight = "bold",
                    textColor = Theme.accentDark,
                    backgroundColor = interestSelected and Theme.accentSoft or Theme.surface,
                    hoverBackgroundColor = Theme.accentSelected,
                    pressedBackgroundColor = Theme.accent,
                    borderWidth = 1,
                    borderColor = interestSelected and Theme.accentDark or Theme.line,
                    borderRadius = 0,
                    onClick = function(self, event)
                        if event and event.StopPropagation then event:StopPropagation() end
                        callbacks.onToggleNpcInterest(npcId)
                    end,
                }
            end
            local avatarChildren = {}
            if onlyHeardAbout or not config.avatar then
                table.insert(avatarChildren, Label(onlyHeardAbout and "?" or "▣", {
                    fontSize = 17, fontColor = Theme.textOnDark,
                }))
            end
            if config.locationLimited then
                table.insert(avatarChildren, UI.Panel {
                    position = "absolute",
                    left = 0,
                    top = 0,
                    width = 46,
                    height = 15,
                    justifyContent = "center",
                    alignItems = "center",
                    backgroundColor = Theme.accentDark,
                    borderWidth = 1,
                    borderColor = Theme.accent,
                    pointerEvents = "none",
                    children = {
                        Label("地点限定", {
                            fontSize = 8,
                            fontWeight = "bold",
                            fontColor = Theme.textOnDark,
                            textAlign = "center",
                            flexShrink = 0,
                        }),
                    },
                })
            end
            table.insert(children, UI.Panel {
                id = "tutorial-npc-card-" .. tostring(npcId),
                width = "100%", height = "auto", minHeight = 102, padding = 10,
                flexDirection = "row", alignItems = "center",
                overflow = "hidden",
                borderWidth = 1, borderColor = Theme.line, backgroundColor = Theme.surface,
                children = {
                    UI.Panel {
                        position = "relative",
                        width = 68, height = 68, flexShrink = 0,
                        justifyContent = "center", alignItems = "center",
                        backgroundColor = Theme.header,
                        backgroundImage = not onlyHeardAbout and config.avatar or nil,
                        backgroundFit = not onlyHeardAbout and config.avatar and "contain" or nil,
                        borderWidth = config.locationLimited and 2 or 0,
                        borderColor = config.locationLimited and Theme.accentDark or Theme.header,
                        children = avatarChildren,
                    },
                    UI.Panel {
                        width = 0, flexBasis = 0,
                        flexGrow = 1, flexShrink = 1, minWidth = 0,
                        paddingLeft = 10, gap = 3,
                        children = {
                            UI.Panel {
                                alignSelf = "stretch", minWidth = 0,
                                flexDirection = "row", alignItems = "center", gap = 6,
                                children = {
                                    UI.Panel {
                                        flexBasis = 0,
                                        flexGrow = 1,
                                        flexShrink = 1,
                                        minWidth = 0,
                                        overflow = "hidden",
                                        flexDirection = "row",
                                        alignItems = "center",
                                        gap = 6,
                                        children = {
                                            Label(config.name, {
                                                flexShrink = 0, fontSize = 15, fontColor = Theme.text,
                                            }),
                                            compactTags,
                                        },
                                    },
                                    Label(relationText, {
                                        maxWidth = 58,
                                        flexShrink = 0,
                                        fontSize = 11,
                                        fontColor = Theme.success,
                                        textAlign = "right",
                                        whiteSpace = "normal",
                                        wordBreak = "break-word",
                                        maxLines = 2,
                                    }),
                                },
                            },
                            Label(onlyHeardAbout
                                and (config.unknownDescription
                                    or "只知道名字，其他资料还没有走进视野。")
                                or (npcRelation.currentState or config.subtitle), {
                                width = "100%", fontSize = 10, fontColor = Theme.muted,
                                whiteSpace = "normal", maxLines = 2,
                            }),
                            UI.Panel {
                                width = "100%", flexDirection = "row", alignItems = "center", gap = 5,
                                children = {
                                    PixelIcon.Build(recentIcon, 14, { opacity = 0.68 }),
                                    Label(recentText, { fontSize = 10, fontColor = Theme.disabled }),
                                },
                            },
                        },
                    },
                    interestButton or UI.Panel { width = 0, height = 0, flexShrink = 0 },
                    Label(onlyHeardAbout and "" or ">", {
                        width = 20, fontSize = 17, textAlign = "right",
                    }),
                },
                onClick = onlyHeardAbout and nil or function(self) callbacks.onOpenNpc(npcId) end,
            })
        end
        if #visibleNpcIds == 0 then
            table.insert(children, UI.Panel {
                width = "100%",
                paddingVertical = 22,
                alignItems = "center",
                gap = 6,
                children = {
                    Label("还没有正式认识的人。", { fontSize = 13 }),
                    Label("地点里出现的问号，不算系统替你交过朋友。", {
                        fontSize = 10,
                        fontColor = Theme.muted,
                        whiteSpace = "normal",
                        textAlign = "center",
                    }),
                },
            })
        end
        return ProfileComponents.ModuleCard(
            "人物关系", "已认识 " .. tostring(#knownNpcIds) .. " 人", children
        )
    end

    local function BuildRecordsTabLegacy()
        local economy = EconomySystem.Ensure(state)
        local purchaseHistory = economy.purchaseHistory or {}
        local titlesSection = ProfileTitlesSection.Build(state)
        local jingTaiRecords = {}
        for _, record in pairs(
            state.jingTaiSystem and state.jingTaiSystem.records or {}
        ) do
            table.insert(jingTaiRecords, record)
        end
        table.sort(jingTaiRecords, function(a, b)
            if (a.acquiredMonth or 0) ~= (b.acquiredMonth or 0) then
                return (a.acquiredMonth or 0) > (b.acquiredMonth or 0)
            end
            return tostring(a.id or "") < tostring(b.id or "")
        end)
        if #state.history == 0 and #purchaseHistory == 0 and #jingTaiRecords == 0
            and not titlesSection then
            return ProfileComponents.ModuleCard("人生记录", "暂无", {
                UI.Panel {
                    width = "100%",
                    paddingVertical = 24,
                    alignItems = "center",
                    gap = 8,
                    children = {
                        Label("尚未形成可归档事件。", { fontSize = 15 }),
                        Label("系统将继续观察。", { fontSize = 12, fontColor = Theme.muted }),
                    },
                },
            })
        end
        local children = {}
        if titlesSection then table.insert(children, titlesSection) end
        if #jingTaiRecords > 0 then
            table.insert(children, UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                children = {
                    Label("永久状态与记录", {
                        flexGrow = 1,
                        fontSize = 11,
                        fontWeight = "bold",
                        fontColor = Theme.text,
                    }),
                    Label(string.format("%d 条", #jingTaiRecords), {
                        fontSize = 9,
                        fontColor = Theme.muted,
                    }),
                },
            })
            for _, record in ipairs(jingTaiRecords) do
                local recordTitle = record.id == "second_login" and "第二次上线"
                    or (record.id == "alive_photo" and "一张没有用途的照片" or "特殊记录")
                table.insert(children, UI.Panel {
                    width = "100%",
                    paddingLeft = 10,
                    paddingVertical = 8,
                    gap = 4,
                    borderLeftWidth = 2,
                    borderLeftColor = Theme.accentDark,
                    backgroundColor = Theme.backgroundSecondary,
                    children = {
                        Label(recordTitle, {
                            width = "100%",
                            fontSize = 12,
                            fontWeight = "bold",
                            fontColor = Theme.text,
                        }),
                        Label(record.text or "该记录没有提供进一步说明。", {
                            width = "100%",
                            fontSize = 9,
                            fontColor = Theme.muted,
                            whiteSpace = "normal",
                            wordBreak = "break-word",
                        }),
                    },
                })
            end
            if #purchaseHistory > 0 or #state.history > 0 then
                table.insert(children, Divider(Theme.lineStrong))
            end
        end
        if #purchaseHistory > 0 then
            table.insert(children, UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                children = {
                    Label("身体自救商店购入", {
                        flexGrow = 1,
                        fontSize = 11,
                        fontWeight = "bold",
                        fontColor = Theme.text,
                    }),
                    Label(string.format("%d 件", #purchaseHistory), {
                        fontSize = 9,
                        fontColor = Theme.muted,
                    }),
                },
            })
            AddPagedRows(children, #purchaseHistory, PURCHASE_RECORD_PAGE_SIZE, function(index)
                local purchase = purchaseHistory[index]
                local item = EconomyData.StoreById[purchase.itemId]
                local absoluteMonth = purchase.absoluteMonth or 1
                local purchaseYear = math.floor((absoluteMonth - 1) / 12) + 1
                local purchaseMonth = ((absoluteMonth - 1) % 12) + 1
                local itemName = item and item.name or purchase.itemId or "已下架商品"
                local itemType = item and (item.permanent and "长期装备" or "消耗品") or "商店商品"
                local rowHeader = {
                    IconCaption(PixelIcon.Paths.clip,
                        string.format("第 %d 年 %02d 月", purchaseYear, purchaseMonth), {
                            width = 82,
                            iconSize = 13,
                            fontSize = 8,
                            gap = 4,
                        }),
                    Label(itemName, {
                        flexGrow = 1,
                        minWidth = 0,
                        fontSize = 13,
                        fontWeight = "bold",
                        whiteSpace = "normal",
                    }),
                    MoneyDisplay.Amount(purchase.price or 0, {
                        fontSize = 9,
                        iconSize = 12,
                        fontColor = Theme.accentDark,
                    }),
                }
                return UI.Panel {
                    width = "100%",
                    paddingLeft = 10,
                    paddingVertical = 8,
                    gap = 5,
                    borderLeftWidth = 2,
                    borderLeftColor = Theme.accentDark,
                    backgroundColor = Theme.backgroundSecondary,
                    children = {
                        UI.Panel {
                            width = "100%",
                            flexDirection = "row",
                            alignItems = "center",
                            gap = 7,
                            children = rowHeader,
                        },
                        Label(itemType .. (item and (" · " .. item.effectText) or ""), {
                            width = "100%",
                            fontSize = 9,
                            fontColor = Theme.muted,
                            whiteSpace = "normal",
                            wordBreak = "break-word",
                        }),
                    },
                }
            end, Theme.line)
        end
        if #state.history > 0 then
            if #purchaseHistory > 0 then table.insert(children, Divider(Theme.lineStrong)) end
            table.insert(children, UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                children = {
                    Label("月份记录", {
                        flexGrow = 1,
                        fontSize = 11,
                        fontWeight = "bold",
                        fontColor = Theme.text,
                    }),
                    Label(string.format("%d 个月", #state.history), {
                        fontSize = 9,
                        fontColor = Theme.muted,
                    }),
                },
            })
            AddPagedRows(children, #state.history, MONTH_RECORD_PAGE_SIZE, function(index)
                local ledger = state.history[index]
                local archive = ledger.archiveSummary or {
                    ledger.settlement and ledger.settlement.headline or "月份已完成归档。",
                    ledger.settlement and ledger.settlement.detail or "系统没有追加说明。",
                }
                local archiveChildren = {
                    IconCaption(PixelIcon.Paths.clip, string.format(
                        "第 %d 年 %02d 月",
                        ledger.year,
                        ledger.month
                    ), {
                        iconSize = 14,
                    }),
                    NpcLinkedText(archive[1], { fontSize = 14 }, callbacks),
                }
                if archive[2] then
                    table.insert(archiveChildren, NpcLinkedText(archive[2], {
                        fontSize = 11,
                        fontColor = Theme.muted,
                    }, callbacks))
                end
                return UI.Panel {
                    width = "100%",
                    paddingLeft = 12,
                    paddingVertical = 9,
                    gap = 5,
                    borderLeftWidth = 2,
                    borderLeftColor = Theme.success,
                    children = archiveChildren,
                }
            end, Theme.line)
        end
        return ProfileComponents.ModuleCard(
            "人生记录",
            #jingTaiRecords > 0 and string.format("永久记录 %d 条", #jingTaiRecords)
                or (#purchaseHistory > 0 and string.format("商店购入 %d 件", #purchaseHistory)
                or "系统自动归档"),
            children
        )
    end

    local function BuildRecordsTab()
        return ProfileHistory.Build(state)
    end

    local tabBuilders = {
        OVERVIEW = BuildOverviewTab,
        BODY = BuildBodyTab,
        RELATIONS = BuildRelationsTab,
        RECORDS = BuildRecordsTab,
    }

    SetActiveTab = function(tabId, buildContent)
        for id, ref in pairs(tabRefs) do
            local active = id == tabId
            ref:SetStyle({
                backgroundColor = active and Theme.header or { 0, 0, 0, 0 },
                hoverBackgroundColor = active and Theme.headerSecondary or Theme.surfaceRaised,
                pressedBackgroundColor = active and Theme.headerSecondary or Theme.backgroundSecondary,
                borderWidth = 0,
                borderBottomWidth = active and 2 or 0,
                borderBottomColor = Theme.accent,
            })
            local label = ref:FindById("profileTabLabel")
            if label then label:SetStyle({ fontColor = active and Theme.textOnDark or Theme.muted }) end
        end
        DestroyChildren(contentPanel)
        contentPanel:AddChild((buildContent or tabBuilders[tabId])())
    end

    local tabs = {
        { id = "OVERVIEW", text = "总览", icon = PixelIcon.Paths.profilePerson },
        { id = "BODY", text = "身体", icon = PixelIcon.Paths.profileBody },
        { id = "RELATIONS", text = "关系", icon = PixelIcon.Paths.profileRelationship },
        { id = "RECORDS", text = "记录", icon = PixelIcon.Paths.profileRecords },
    }
    local initialTabId = state.profileTabId or "OVERVIEW"
    local tabRow, builtTabRefs = ProfileComponents.ProfileTabs(tabs, initialTabId, function(tabId)
        callbacks.onProfileTabChange(tabId)
        SetActiveTab(tabId)
    end)
    tabRefs = builtTabRefs

    local profileContent = {
        UI.Panel {
            width = "100%",
            paddingTop = 7,
            paddingHorizontal = 7,
            gap = 7,
            children = {
                UI.Panel {
                    width = "100%",
                    paddingHorizontal = 7,
                    paddingTop = 7,
                    paddingBottom = 15,
                    backgroundColor = Theme.backgroundSecondary,
                    children = { ProfileComponents.ProfileHeroHeader() },
                },
                tabRow,
            },
        },
    }
    table.insert(profileContent, contentPanel)
    local root = UI.Panel {
        width = "100%",
        gap = 10,
        children = profileContent,
    }
    if state.profileNpcId
        and NpcRelationshipService.IsIntroduced(state, state.profileNpcId)
        and NpcPresentationData.Get(state, state.profileNpcId) then
        SetActiveTab("RELATIONS", BuildNpcDetail)
    elseif state.profileTabId == "RELATIONS" then
        SetActiveTab("RELATIONS")
    elseif state.profileTabId == "BODY" then
        SetActiveTab("BODY")
    elseif state.profileTabId == "RECORDS" then
        SetActiveTab("RECORDS")
    else
        SetActiveTab("OVERVIEW")
    end
    return { root }
end

function AppView.Build(state, callbacks)
    if not state or not state.initialized then
        return SetupView.Build(callbacks)
    end

    local pageChildren = nil
    local pageOverlay = nil
    local forcedCareerPage = FORCED_CAREER_PHASES[state.phase] == true
    local activeResponseEvent = state.currentLedger and state.currentLedger.responseEvent
    local forcedResponsePage = state.phase == "MONTH_ACTIVE"
        and IsForcedResponseEvent(activeResponseEvent)
    local fullScreenForcedPage = forcedCareerPage or forcedResponsePage
    local lazyOverlayHost = UI.Panel {
        position = "absolute",
        left = 0, right = 0, top = 0, bottom = 0,
        pointerEvents = "box-none",
    }
    local pageCallbacks = setmetatable({}, { __index = callbacks })
    local settingsModal = nil
    local helpModal = nil
    local hospitalModal = nil
    local romanceConfirmationModal = nil
    local breakupConfirmationModal = nil
    local moveOutConfirmationModal = nil
    local npcEventReviewModal = nil
    local annualMoneyReliefModal = nil
    local resignationConfirmationModal = nil
    local gymPartTimeModal = nil
    local earlyDebtRepaymentModal = nil
    local moneyBalanceViews = {}
    local pendingRomanceChoiceId = nil
    local pendingLocationRomance = nil
    local function OpenSettingsModal()
        if not settingsModal then
            settingsModal = InGameInfoModals.BuildSettings({
                musicVolume = callbacks.getMusicVolumePercent
                    and callbacks.getMusicVolumePercent() or 65,
                soundEnabled = callbacks.getSoundEnabled
                    and callbacks.getSoundEnabled() ~= false,
                onMusicVolumeChange = callbacks.onMusicVolumeChange,
                onSoundEnabledChange = callbacks.onSoundEnabledChange,
                onReturnToTitle = function()
                    -- Pop the source Modal before the deferred title-page
                    -- rebuild. Otherwise its invisible overlay intercepts
                    -- every tap on the newly rendered start page.
                    if settingsModal and settingsModal:IsOpen() then
                        settingsModal:Close()
                    end
                    if callbacks.onReturnToTitle then callbacks.onReturnToTitle() end
                end,
            })
            lazyOverlayHost:AddChild(settingsModal)
            UI.MarkLayoutDirty()
        end
        settingsModal:Open()
    end
    local function OpenHelpModal()
        if not helpModal then
            helpModal = InGameInfoModals.BuildHelp()
            lazyOverlayHost:AddChild(helpModal)
            UI.MarkLayoutDirty()
        end
        helpModal:Open()
    end
    local function OpenMoneyReliefModal()
        if not annualMoneyReliefModal then
            annualMoneyReliefModal = AnnualMoneyReliefModal.Build({
                isClaimed = pageCallbacks.isAnnualMoneyReliefClaimed,
                onWatchAd = pageCallbacks.onWatchAnnualMoneyReliefAd,
                onBalanceChanged = function(balance)
                    for _, view in ipairs(moneyBalanceViews) do
                        MoneyDisplay.SetValue(view, balance)
                    end
                    UI.MarkLayoutDirty()
                end,
            })
            lazyOverlayHost:AddChild(annualMoneyReliefModal)
        end
        annualMoneyReliefModal:OpenForState()
    end
    local function OpenHospitalModal()
        if not hospitalModal then
            hospitalModal = BodyAnomalyPanel.BuildModal(callbacks)
            lazyOverlayHost:AddChild(hospitalModal)
            UI.MarkLayoutDirty()
        end
        hospitalModal:Open()
    end
    local function BuildAnomalySummary()
        return BodyAnomalyPanel.BuildSummary(state, OpenHospitalModal)
    end
    local function OpenGymPartTime()
        if state.phase == "MONTH_RESULT" then return end
        if not gymPartTimeModal then
            gymPartTimeModal = GymPartTimePanel.Build(state, pageCallbacks)
            lazyOverlayHost:AddChild(gymPartTimeModal)
            UI.MarkLayoutDirty()
        end
        gymPartTimeModal:OpenPartTime()
    end
    pageCallbacks.onOpenGymPartTime = OpenGymPartTime
    pageCallbacks.onRequestEarlyDebtRepayment = function()
        local summary = DebtSystem.Summary(state, 0)
        if summary.totalRemaining <= 0 then return end
        earlyDebtRepaymentModal = EarlyDebtRepaymentModal.Build({
            remaining = summary.totalRemaining,
            balance = EconomySystem.Balance(state),
            onConfirm = callbacks.onEarlyDebtRepayment,
        })
        lazyOverlayHost:AddChild(earlyDebtRepaymentModal)
        UI.MarkLayoutDirty()
        earlyDebtRepaymentModal:Open()
    end
    pageCallbacks.onRequestResignation = function()
        if not StudentCareerSystem.CanResign(state) then return end
        if not resignationConfirmationModal then
            resignationConfirmationModal = ResignationModal.Build(function()
                if callbacks.onConfirmResignation then callbacks.onConfirmResignation() end
            end, {
                caregiverFreelancer = state.dualCareer
                    and state.dualCareer.caregiverFreelancer == true,
            })
            lazyOverlayHost:AddChild(resignationConfirmationModal)
            UI.MarkLayoutDirty()
        end
        resignationConfirmationModal:Open()
    end
    pageCallbacks.onOpenNpcEventReview = function(npcId)
        if not npcEventReviewModal then
            npcEventReviewModal = NpcEventReviewModal.Build(state, npcId)
            lazyOverlayHost:AddChild(npcEventReviewModal)
            UI.MarkLayoutDirty()
        end
        npcEventReviewModal:Open()
    end
    pageCallbacks.onRequestNpcBreakup = function(npcId)
        if breakupConfirmationModal then
            breakupConfirmationModal:Open()
            return
        end
        local npc = npcId and NpcPresentationData.Get(state, npcId) or nil
        breakupConfirmationModal = NpcBreakupPage.BuildConfirmationModal(
            npc and npc.name or (state.lifeBackground and state.lifeBackground.partnerName)
                or "未具名恋人",
            function() end,
            function()
                if callbacks.onStartNpcBreakup then callbacks.onStartNpcBreakup(npcId) end
            end
        )
        lazyOverlayHost:AddChild(breakupConfirmationModal)
        UI.MarkLayoutDirty()
        breakupConfirmationModal:Open()
    end
    pageCallbacks.onRequestNpcDivorce = function(npcId)
        if breakupConfirmationModal then
            breakupConfirmationModal:Open()
            return
        end
        local npc = npcId and NpcPresentationData.Get(state, npcId) or nil
        breakupConfirmationModal = NpcBreakupPage.BuildConfirmationModal(
            npc and npc.name or (state.lifeBackground and state.lifeBackground.partnerName),
            function() end,
            function()
                if callbacks.onStartNpcDivorce then callbacks.onStartNpcDivorce(npcId) end
            end,
            { kind = "DIVORCE" }
        )
        lazyOverlayHost:AddChild(breakupConfirmationModal)
        UI.MarkLayoutDirty()
        breakupConfirmationModal:Open()
    end
    pageCallbacks.onRequestMoveOut = function()
        local background = state.lifeBackground
        if not background or background.residence == "with_partner" then return end
        if not moveOutConfirmationModal then
            moveOutConfirmationModal = MoveOutModal.Build(function(residence)
                return callbacks.onConfirmMoveOut
                    and callbacks.onConfirmMoveOut(residence) or false
            end, EconomySystem.CanAfford(state, 20), background.residence)
            lazyOverlayHost:AddChild(moveOutConfirmationModal)
            UI.MarkLayoutDirty()
        end
        moveOutConfirmationModal:Open()
    end
    pageCallbacks.onResolveMonth = function(choiceId)
        local ledger = state.currentLedger
        local event = ledger and ledger.responseEvent
        local selectedChoice = nil
        for _, choice in ipairs(event and event.choices or {}) do
            if choice.id == choiceId then
                selectedChoice = choice
                break
            end
        end
        local npcId = selectedChoice and selectedChoice.relationshipRoute == "lover"
            and event.npcIds and event.npcIds[1] or nil
        if npcId and LifeBackgroundData.HasExistingPartner(state.lifeBackground, npcId) then
            pendingRomanceChoiceId = choiceId
            local npc = NpcPresentationData.Get(state, npcId)
            local existingPartnerNpcId = state.lifeBackground
                and state.lifeBackground.partnerType == "npc"
                and state.lifeBackground.partnerNpcId or nil
            local existingPartner = existingPartnerNpcId
                and NpcPresentationData.Get(state, existingPartnerNpcId) or nil
            romanceConfirmationModal = BuildNpcRomanceConfirmationModal(
                npc and npc.name or "这个人",
                LifeBackgroundData.RelationshipLabel(state.lifeBackground),
                existingPartner and existingPartner.name
                    or (existingPartnerNpcId and state.lifeBackground.partnerName or nil),
                function()
                    pendingRomanceChoiceId = nil
                end,
                function()
                    local confirmedChoiceId = pendingRomanceChoiceId
                    pendingRomanceChoiceId = nil
                    if confirmedChoiceId then
                        callbacks.onResolveMonth(confirmedChoiceId, {
                            replaceExistingPartner = true,
                        })
                    end
                end
            )
            lazyOverlayHost:AddChild(romanceConfirmationModal)
            UI.MarkLayoutDirty()
            romanceConfirmationModal:Open()
            return "confirmation_required"
        end
        return callbacks.onResolveMonth(choiceId)
    end
    pageCallbacks.onResolveNpcLocationEvent = function(locationId, eventId, choiceId, options)
        options = options or {}
        local ledger = state.currentLedger or {}
        local runtime = ledger.trainingLocationEvents
            and ledger.trainingLocationEvents[locationId] or nil
        local event = runtime and (runtime.npcLocationEvent or runtime.npcIntroEvent) or nil
        local selectedChoice = nil
        if event and event.id == eventId then
            for _, choice in ipairs(event.choices or {}) do
                if choice.id == choiceId then
                    selectedChoice = choice
                    break
                end
            end
        end
        local npcId = selectedChoice and selectedChoice.relationshipRoute == "lover"
            and event and event.npcIds and event.npcIds[1] or nil
        if npcId and LifeBackgroundData.HasExistingPartner(state.lifeBackground, npcId) then
            pendingLocationRomance = {
                locationId = locationId,
                eventId = eventId,
                choiceId = choiceId,
                onResolved = options.onResolved,
            }
            local npc = NpcPresentationData.Get(state, npcId)
            local existingPartnerNpcId = state.lifeBackground
                and state.lifeBackground.partnerType == "npc"
                and state.lifeBackground.partnerNpcId or nil
            local existingPartner = existingPartnerNpcId
                and NpcPresentationData.Get(state, existingPartnerNpcId) or nil
            romanceConfirmationModal = BuildNpcRomanceConfirmationModal(
                npc and npc.name or "这个人",
                LifeBackgroundData.RelationshipLabel(state.lifeBackground),
                existingPartner and existingPartner.name
                    or (existingPartnerNpcId and state.lifeBackground.partnerName or nil),
                function()
                    pendingLocationRomance = nil
                end,
                function()
                    local pending = pendingLocationRomance
                    pendingLocationRomance = nil
                    if pending then
                        local result = callbacks.onResolveNpcLocationEvent(
                            pending.locationId,
                            pending.eventId,
                            pending.choiceId,
                            { replaceExistingPartner = true }
                        )
                        if type(result) == "table" and pending.onResolved then
                            pending.onResolved(result)
                        end
                    end
                end
            )
            lazyOverlayHost:AddChild(romanceConfirmationModal)
            UI.MarkLayoutDirty()
            romanceConfirmationModal:Open()
            return nil
        end
        return callbacks.onResolveNpcLocationEvent(locationId, eventId, choiceId, options)
    end
    if state.phase == "GAME_OVER" and state.currentYearReport then
        pageChildren, pageOverlay = GameOverPage.Build(state.currentYearReport, callbacks)
    elseif state.phase == "NPC_BREAKUP_EVENT" and state.breakupEvent then
        pageChildren = { NpcBreakupPage.Build(state, pageCallbacks) }
    elseif forcedCareerPage or forcedResponsePage then
        local _, economyOverlay, economyActions = EconomyPanel.Build(state, callbacks)
        pageChildren = BuildMonthPage(state, pageCallbacks, BuildAnomalySummary, economyActions)
        pageOverlay = UI.Panel {
            position = "absolute",
            left = 0, right = 0, top = 0, bottom = 0,
            pointerEvents = "box-none",
            children = { economyOverlay },
        }
    elseif state.currentPage == "LOCATIONS" then
        pageChildren, pageOverlay = LocationPage.Build(state, pageCallbacks)
    elseif state.currentPage == "PROFILE" then
        pageChildren = BuildProfilePage(state, pageCallbacks, BuildAnomalySummary)
    else
        local _, economyOverlay, economyActions = EconomyPanel.Build(state, callbacks)
        economyActions.openGymPartTime = OpenGymPartTime
        economyActions.getGymPartTimeStatus = callbacks.getGymPartTimeStatus
        pageChildren = BuildMonthPage(state, pageCallbacks, BuildAnomalySummary, economyActions)
        pageOverlay = UI.Panel {
            position = "absolute",
            left = 0, right = 0, top = 0, bottom = 0,
            pointerEvents = "box-none",
            children = { economyOverlay },
        }
    end
    if state.currentPage ~= "LOCATIONS" and state.phase ~= "GAME_OVER"
        and state.phase ~= "NPC_BREAKUP_EVENT"
        and not forcedCareerPage and not forcedResponsePage and state.phase ~= "MONTH_RESULT" then
        table.insert(pageChildren, Label("本页面由系统自动生成。部分事实未经本人批准。", {
            fontSize = 9,
            fontColor = Theme.disabled,
            textAlign = "right",
            marginTop = 6,
            marginBottom = 10,
        }))
    end

    ---@type Modal
    local nextYearPlanModal = nil
    if state.phase == "ANNUAL_PLAN" and state.currentYearReport then
        nextYearPlanModal = AnnualPlanModal.Build(function(commitment)
            callbacks.onRegisterAnnualPlan(commitment.id, commitment.hiddenWeeklyTargetRange)
        end, {
            isOpen = true,
            title = string.format("第 %02d 年度计划", state.time.year + 1),
        })
    end

    local pendingCoachGuide = state.uiState and state.uiState.resultCoachGuide or nil
    local reopenMoneyRelief = callbacks.consumeMoneyReliefGuideReopen
        and callbacks.consumeMoneyReliefGuideReopen() or false
    if reopenMoneyRelief or (pendingCoachGuide
        and pendingCoachGuide.status == "active"
        and pendingCoachGuide.kind == "MONEY_RELIEF"
        and tonumber(pendingCoachGuide.step) == 2) then
        OpenMoneyReliefModal()
    end

    local overlayChildren = {}
    local endLifeModal = nil
    if state.phase == "YEAR_REPORT" then
        endLifeModal = EndLifeModal.Build(callbacks.onConfirmEndLife)
        pageCallbacks.onRequestEndLife = function()
            endLifeModal:Open()
        end
    end
    local autoEventNoticeHost = nil
    local autoEventNoticeWidget = nil
    local autoEventNotice = callbacks.getAutoEventNotice
        and callbacks.getAutoEventNotice() or nil
    if state.currentPage == "MONTH" and not fullScreenForcedPage
        and (state.phase == "MONTH_ACTIVE" or state.phase == "MONTH_RESULT")
        and autoEventNotice then
        local noticeWidget = AutoEventNotice.Build(autoEventNotice, {
            onDismiss = callbacks.onDismissAutoEventNotice,
            onPause = callbacks.onPauseAutoEventNotice,
            onResume = callbacks.onResumeAutoEventNotice,
        })
        noticeWidget.id = "tutorial-monthly-notice"
        autoEventNoticeWidget = noticeWidget
        autoEventNoticeHost = UI.Panel {
            id = "monthly-notice-host",
            position = "absolute",
            left = 20,
            right = 96,
            -- Refined after the first layout pass so the notice's bottom edge
            -- sits exactly on the top edge of the cranial-theater scene.
            top = 136,
            alignItems = "flex-start",
            pointerEvents = "box-none",
            children = {
                UI.Panel {
                    width = "100%",
                    maxWidth = 440,
                    pointerEvents = "box-none",
                    children = { noticeWidget },
                },
            },
        }
        table.insert(overlayChildren, autoEventNoticeHost)
        if callbacks.onAutoEventNoticeMounted then
            callbacks.onAutoEventNoticeMounted(noticeWidget)
        end
    end
    if pageOverlay then table.insert(overlayChildren, pageOverlay) end
    if nextYearPlanModal then table.insert(overlayChildren, nextYearPlanModal) end
    if endLifeModal then table.insert(overlayChildren, endLifeModal) end
    table.insert(overlayChildren, lazyOverlayHost)
    if (state.phase == "MONTH_RESULT" or state.phase == "YEAR_REPORT")
        and FatherIllnessService.IsRecoveryNoticePending(state) then
        table.insert(overlayChildren, FatherRecoveryModal.Build(
            callbacks.onAcknowledgeFatherRecovery
        ))
    end

    if not fullScreenForcedPage
        and callbacks.getTutorialHelpHint and callbacks.getTutorialHelpHint() then
        table.insert(overlayChildren, UI.Panel {
            position = "absolute",
            left = 16, right = 16, top = 14,
            zIndex = 80,
            alignItems = "center",
            pointerEvents = "box-none",
            children = {
                UI.Panel {
                    width = "100%",
                    maxWidth = 440,
                    minHeight = 42,
                    paddingHorizontal = 11,
                    paddingVertical = 9,
                    flexDirection = "row",
                    alignItems = "center",
                    gap = 8,
                    backgroundColor = Theme.surface,
                    borderWidth = 1,
                    borderColor = Theme.accent,
                    borderRadius = 0,
                    cursor = "pointer",
                    onClick = callbacks.onDismissTutorialHelpHint,
                    children = {
                        Label("提示", {
                            flexShrink = 0, fontSize = 9,
                            fontColor = Theme.accentDark, fontWeight = "bold",
                        }),
                        Label("之后可以在右上角【帮助】中重新查看。", {
                            flexGrow = 1, minWidth = 0, fontSize = 9,
                            fontColor = Theme.text, whiteSpace = "normal",
                        }),
                        Label("×", {
                            flexShrink = 0, fontSize = 11, fontColor = Theme.muted,
                        }),
                    },
                },
            },
        })
    end

    local tutorialOverlay = nil
    if not fullScreenForcedPage
        and state.currentPage == "MONTH" and state.phase == "MONTH_ACTIVE"
        and MainPageTutorial.IsActive(state) then
        tutorialOverlay = MainPageTutorial.Build(state, {
            onAdvance = callbacks.onAdvanceMainPageTutorial,
            onSkip = callbacks.onSkipMainPageTutorial,
        })
        table.insert(overlayChildren, tutorialOverlay)
    end
    local resultCoachOverlay = nil
    local resultCoachGuide = state.uiState and state.uiState.resultCoachGuide or nil
    if not fullScreenForcedPage and not tutorialOverlay
        and resultCoachGuide and resultCoachGuide.status == "active" then
        resultCoachOverlay = ResultCoachMark.Build(resultCoachGuide, {
            onAdvance = callbacks.onAdvanceResultCoachGuide,
            onSkip = callbacks.onSkipResultCoachGuide,
            onBeforeAdvance = function(step)
                if resultCoachGuide.kind == "MONEY_RELIEF" and step == 2
                    and annualMoneyReliefModal and annualMoneyReliefModal:IsOpen() then
                    annualMoneyReliefModal:Close()
                end
            end,
            onBeforeSkip = function(step)
                if resultCoachGuide.kind == "MONEY_RELIEF" and step == 2
                    and annualMoneyReliefModal and annualMoneyReliefModal:IsOpen() then
                    annualMoneyReliefModal:Close()
                end
            end,
            resolveTargetRect = function()
                if resultCoachGuide.kind == "MONEY_RELIEF"
                    and tonumber(resultCoachGuide.step) == 2
                    and annualMoneyReliefModal then
                    return annualMoneyReliefModal:GetCoachTargetRect()
                end
                return nil
            end,
        })
        if resultCoachOverlay then table.insert(overlayChildren, resultCoachOverlay) end
    end

    local mainScrollView = UI.ScrollView {
        id = "tutorial-main-scroll",
        width = "100%", flexGrow = 1, flexBasis = 0,
        scrollY = true, showScrollbar = false,
        backgroundColor = Theme.background,
        children = {
            UI.Panel {
                id = "tutorial-page-content",
                width = "100%", paddingHorizontal = 5, paddingTop = 5, gap = 5,
                children = pageChildren,
            },
        },
    }

    -- A forced response owns the whole viewport. Keeping it inside the normal
    -- top bar / date strip / bottom navigation made a blocking life decision
    -- look like an ordinary monthly card and also wasted a large part of the
    -- phone screen. The outer game frame remains, but all regular chrome is
    -- removed until the decision has been resolved.
    local viewportContent
    if fullScreenForcedPage then
        viewportContent = UI.ScrollView {
            id = "forced-decision-scroll",
            width = "100%", height = "100%",
            scrollY = true, showScrollbar = false,
            backgroundColor = Theme.surface,
            children = {
                UI.Panel {
                    width = "100%", minHeight = "100%",
                    backgroundColor = Theme.surface,
                    children = pageChildren,
                },
            },
        }
    else
        viewportContent = UI.Panel {
            width = "100%", height = "100%",
            flexDirection = "column",
            children = {
                LocationChrome.LocationTopBar(state, {
                    onOpenSettings = OpenSettingsModal,
                    onOpenHelp = OpenHelpModal,
                    onOpenMoneyRelief = OpenMoneyReliefModal,
                    onMoneyBalanceView = function(view)
                        table.insert(moneyBalanceViews, view)
                    end,
                }),
                mainScrollView,
                (state.phase == "GAME_OVER" or state.phase == "NPC_BREAKUP_EVENT")
                    and UI.Panel { width = "100%", height = 0 }
                    or LocationChrome.LocationBottomNavigation(state, callbacks),
            },
        }
    end

    local appRoot = UI.Panel {
        width = "100%",
        height = "100%",
        pointerEvents = "box-none",
        -- 背景延伸到 iPhone 灵动岛与 TapTap 原生菜单区域；
        -- 可交互内容仍由 SafeAreaView 负责避让。
        backgroundColor = Theme.header,
        justifyContent = "center",
        alignItems = "center",
        children = {
            UI.SafeAreaView {
                width = "100%",
                height = "100%",
                edges = "none",
                nativeMenuInset = false,
                justifyContent = "center",
                alignItems = "center",
                padding = 6,
                children = {
                    UI.Panel {
                        width = "100%",
                        height = "100%",
                        padding = 7,
                        flexDirection = "column",
                        backgroundColor = Theme.header,
                        backgroundImage = "image/ui/frame-outer-96.png",
                        backgroundFit = "sliced",
                        backgroundSlice = { 18, 18, 18, 18 },
                        borderRadius = 0,
                        children = {
                            viewportContent,
                        },
                    },
                },
            },
            UI.Panel {
                position = "absolute",
                left = 0, right = 0, top = 0, bottom = 0,
                pointerEvents = "box-none",
                children = overlayChildren,
            },
        },
    }
    local function RefreshAutoEventNoticeLayout(root)
        if not autoEventNoticeHost then return end
        local scene = root:FindById("tutorial-main-scene")
        if not scene then return end
        local rootRect = root:GetAbsoluteLayoutForHitTest()
        local sceneRect = scene:GetAbsoluteLayoutForHitTest()
        local noticeRect = autoEventNoticeWidget
            and autoEventNoticeWidget:GetAbsoluteLayoutForHitTest()
            or autoEventNoticeHost:GetAbsoluteLayoutForHitTest()
        local noticeHeight = noticeRect.h or 0
        if noticeHeight <= 0 then noticeHeight = 56 end
        autoEventNoticeHost:SetStyle({
            top = math.max(6, sceneRect.y - rootRect.y - noticeHeight),
        })
    end
    if autoEventNoticeHost then
        function appRoot:RefreshTutorialLayout()
            RefreshAutoEventNoticeLayout(self)
        end
    end
    if tutorialOverlay then
        function appRoot:RefreshTutorialLayout()
            RefreshAutoEventNoticeLayout(self)
            -- RefreshAutoEventNoticeLayout changes the absolute host's `top`.
            -- Yoga still exposes the previous coordinates until the next layout
            -- pass, which made the tutorial outline lag one position behind the
            -- visible monthly notice. Settle that move before measuring target.
            if autoEventNoticeHost then UI.Layout() end
            tutorialOverlay:RefreshTarget(self)
            tutorialOverlay:PlayPulse()
        end
    end
    if resultCoachOverlay then
        local needsResultPageSettle = (resultCoachGuide.kind == "ARUO_DRUG"
                and (resultCoachGuide.step == 3 or resultCoachGuide.step == 4))
            or (resultCoachGuide.kind == "NPC" and resultCoachGuide.step == 4)
        appRoot._resultCoachLayoutPending = true
        appRoot._resultCoachNeedsDeferredTarget = resultCoachGuide.step > 1
        local coachTargetsModal = resultCoachGuide.kind == "MONEY_RELIEF"
            and tonumber(resultCoachGuide.step) == 2
        appRoot._resultCoachLayoutStage = needsResultPageSettle and "wait_page"
            or (resultCoachGuide.step > 1 and not coachTargetsModal and "scroll" or "show")
        appRoot._resultCoachTargetAttempts = 0
        appRoot._resultCoachReadyAt = nil
        function appRoot:PrepareResultCoachLayout()
            local guide = state.uiState and state.uiState.resultCoachGuide or nil
            if not guide or guide.step <= 1 then return true end
            local targetId = ResultCoachMark.TargetId(guide)
            if not targetId then return false end
            local target = self:FindById(targetId)
            if not target then return false end
            -- SetScroll clamps against cached contentHeight_. Refresh it only
            -- after the deferred page-layout wait, otherwise a freshly
            -- collapsed special-location section can leave a stale clamp.
            if mainScrollView.UpdateContentSize then
                mainScrollView:UpdateContentSize()
            end
            local scrollRect = mainScrollView:GetAbsoluteLayoutForHitTest()
            local targetRect = target:GetAbsoluteLayoutForHitTest()
            local _, scrollY = mainScrollView:GetScroll()
            local desiredTop = scrollRect.y
                + ResultCoachMark.TargetScrollInset(guide)
            mainScrollView:SetScroll(0, scrollY + targetRect.y - desiredTop)
            local _, settledScrollY = mainScrollView:GetScroll()
            print(string.format(
                "[TutorialLayout] kind=%s step=%d target=%s contentH=%.1f scroll=%.1f->%.1f",
                tostring(guide.kind), tonumber(guide.step) or 0, tostring(targetId),
                select(2, mainScrollView:GetContentSize()) or 0,
                scrollY or 0, settledScrollY or 0
            ))
            return true
        end
        function appRoot:RefreshTutorialLayout()
            RefreshAutoEventNoticeLayout(self)
            resultCoachOverlay:RefreshTarget(self)
            resultCoachOverlay:ShowReady()
            resultCoachOverlay:PlayPulse()
        end
    end
    return appRoot
end

return AppView
