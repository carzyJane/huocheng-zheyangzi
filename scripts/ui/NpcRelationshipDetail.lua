local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")
local ProfileComponents = require("ui.ProfileComponents")
local NpcPresentationData = require("data.NpcPresentationData")
local NpcProfileService = require("simulation.NpcProfileService")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local NpcRelationshipPresentation = require("ui.NpcRelationshipPresentation")
local NpcEventReviewService = require("simulation.NpcEventReviewService")
local TextLayout = require("ui.TextLayout")

local NpcRelationshipDetail = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 11
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function SectionTitle(iconPath, text)
    return UI.Panel {
        width = "100%",
        minHeight = 18,
        flexDirection = "row",
        alignItems = "center",
        gap = 6,
        children = {
            PixelIcon.Build(iconPath, 14),
            Label(text, { fontSize = 9, fontColor = Theme.info }),
        },
    }
end

local function ValueRow(label, value, valueColor)
    return UI.Panel {
        width = "100%",
        minHeight = 24,
        flexDirection = "row",
        alignItems = "flex-start",
        gap = 6,
        children = {
            Label(label, {
                flexGrow = 42,
                flexBasis = 0,
                minWidth = 0,
                fontSize = 9,
                fontColor = Theme.muted,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
            Label(value or "尚未记录", {
                flexGrow = 58,
                flexBasis = 0,
                minWidth = 0,
                fontSize = 10,
                fontColor = valueColor or Theme.text,
                textAlign = "right",
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
        },
    }
end

local function CurrentRelationship(npcRelation)
    if npcRelation.relationshipResult then
        return NpcRelationshipPresentation.ResultLabel(npcRelation.relationshipResult)
    end
    return "尚未分流"
end

local function BuildUnknown(config, callbacks)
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
            onClick = function() callbacks.onCloseNpc() end,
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
            width = "100%", fontSize = 12, fontColor = Theme.muted,
            whiteSpace = "normal", wordBreak = "break-word",
        }),
    })
end

local function BuildPortraitColumn(config, npcRelation)
    local fullBody, stateText = NpcPresentationData.ResolveFullBody(config, npcRelation)
    local imageChildren = {}
    if not fullBody then
        table.insert(imageChildren, Label(config.avatarText or "人", {
            fontSize = 34,
            fontColor = Theme.lineStrong,
            textAlign = "center",
        }))
    end
    return UI.Panel {
        flexGrow = 2,
        flexBasis = 0,
        minWidth = 112,
        minHeight = 360,
        paddingLeft = 10,
        gap = 8,
        borderLeftWidth = 1,
        borderLeftColor = Theme.line,
        children = {
            Label("全身贴图", {
                width = "100%",
                fontSize = 10,
                fontWeight = "bold",
                fontColor = Theme.info,
                textAlign = "center",
            }),
            UI.Panel {
                width = "100%",
                height = 272,
                flexShrink = 0,
                justifyContent = "center",
                alignItems = "center",
                backgroundImage = fullBody,
                backgroundFit = fullBody and "contain" or nil,
                children = imageChildren,
            },
            UI.Panel {
                width = "58%",
                height = 2,
                alignSelf = "center",
                backgroundColor = Theme.line,
                opacity = 0.32,
            },
            Label(stateText or "人物形象尚未完成归档。", {
                width = "100%",
                fontSize = 9,
                fontColor = Theme.muted,
                textAlign = "center",
                whiteSpace = "normal",
                wordBreak = "break-word",
                maxLines = 3,
            }),
        },
    }
end

local function BuildInfoColumn(state, npcId, config, npcRelation)
    local fields = NpcProfileService.UnlockedFields(state, npcId)
    local sharedExperiences = NpcRelationshipService.SortedExperiences(state, npcId)
    local availability = npcRelation.permanentlyGone and (npcRelation.departureLabel or "已永久离开")
        or (npcRelation.temporarilyUnavailable and "最近没有出现" or "仍可遇见")
    local shortDescription = config.shortDescription or config.subtitle or config.description
    local shortDescriptionFontSize = 10
    local shortDescriptionLineHeight = 1.5
    local infoTextWidth = math.max(180, (UI.GetWidth() - 72) * 0.6 - 20)
    local function WrappedInfoLabel(text, props)
        props = props or {}
        local fontSize = props.fontSize or 10
        local lineHeight = props.lineHeight or 1.4
        props.width = props.width or "100%"
        props.minHeight = props.minHeight or TextLayout.EstimateMinHeight(text, {
            fontSize = fontSize,
            lineHeight = lineHeight,
            availableWidth = infoTextWidth,
            fontWeight = props.fontWeight,
        })
        props.flexShrink = 0
        props.lineHeight = lineHeight
        props.whiteSpace = props.whiteSpace or "normal"
        props.wordBreak = props.wordBreak or "break-word"
        return Label(text, props)
    end
    local children = {
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            gap = 8,
            children = {
                UI.Panel {
                    width = 46,
                    height = 46,
                    flexShrink = 0,
                    justifyContent = "center",
                    alignItems = "center",
                    backgroundColor = Theme.backgroundSecondary,
                    backgroundImage = config.profilePortrait or config.avatar,
                    backgroundFit = (config.profilePortrait or config.avatar) and "contain" or nil,
                    borderWidth = 1,
                    borderColor = Theme.line,
                    children = (config.profilePortrait or config.avatar) and {}
                        or { Label(config.avatarText or "人", {
                            fontSize = 16, fontColor = Theme.text,
                        }) },
                },
                UI.Panel {
                    flexGrow = 1,
                    minWidth = 0,
                    gap = 3,
                    children = {
                        Label(config.name, {
                            width = "100%",
                            fontSize = 16,
                            fontWeight = "bold",
                            whiteSpace = "normal",
                            wordBreak = "break-word",
                        }),
                        Label(config.identity or "身份尚未了解", {
                            width = "100%",
                            fontSize = 9,
                            fontColor = Theme.muted,
                            whiteSpace = "normal",
                            wordBreak = "break-word",
                            maxLines = 2,
                        }),
                    },
                },
            },
        },
        Label(shortDescription, {
            width = "100%",
            minHeight = TextLayout.EstimateMinHeight(shortDescription, {
                fontSize = shortDescriptionFontSize,
                lineHeight = shortDescriptionLineHeight,
                availableWidth = infoTextWidth,
                minLines = 2,
            }),
            flexShrink = 0,
            paddingBottom = 3,
            fontSize = shortDescriptionFontSize,
            lineHeight = shortDescriptionLineHeight,
            fontColor = Theme.muted,
            verticalAlign = "top",
            whiteSpace = "normal",
            wordBreak = "break-word",
        }),
    }

    local tags = NpcRelationshipPresentation.BuildPersonalityTags(config, {
        limit = 4,
        compact = true,
    })
    if tags then table.insert(children, tags) end

    local knownIdentity = {}
    if fields.occupation then table.insert(knownIdentity, fields.occupation) end
    if #knownIdentity > 0 then
        table.insert(children, ValueRow("已知身份", table.concat(knownIdentity, "，")))
    end
    if fields.trainingIdentity then
        table.insert(children, ValueRow("身份说明", fields.trainingIdentity))
    end
    if fields.schedule then table.insert(children, ValueRow("通常出现", fields.schedule)) end
    if fields.competition then table.insert(children, ValueRow("已知经历", fields.competition)) end
    if fields.record then table.insert(children, ValueRow("重要记录", fields.record, Theme.success)) end

    table.insert(children, UI.Panel {
        width = "100%", height = 1, backgroundColor = Theme.line,
    })
    if config.relationshipBranches ~= false then
        table.insert(children, ValueRow("当前关系", CurrentRelationship(npcRelation)))
    end
    table.insert(children, ValueRow(
        "关系阶段", NpcRelationshipService.RelationshipLabel(state, npcId)
    ))
    table.insert(children, ValueRow("出现状态", availability))

    table.insert(children, SectionTitle(PixelIcon.Paths.clock, "最近观察"))
    table.insert(children, WrappedInfoLabel(
        npcRelation.formerLoverStatusText
            or npcRelation.currentState
            or "暂无新的观察记录。",
        {
        width = "100%",
        fontSize = 10,
        fontColor = Theme.text,
        whiteSpace = "normal",
        wordBreak = "break-word",
    }))

    table.insert(children, SectionTitle(PixelIcon.Paths.clip, "共同记录"))
    if #sharedExperiences == 0 then
        table.insert(children, WrappedInfoLabel("暂无需要单独归档的共同经历。", {
            width = "100%", fontSize = 9, fontColor = Theme.disabled,
        }))
    else
        for _, experience in ipairs(sharedExperiences) do
            table.insert(children, WrappedInfoLabel("· " .. experience.text, {
                width = "100%", fontSize = 9, fontColor = Theme.muted,
            }))
        end
    end

    local revealedFlags = npcRelation.revealedFlags or {}
    if revealedFlags.jiahao_name_seen or revealedFlags.real_name_revealed
        or revealedFlags.auxiliary_levi_title or revealedFlags.levi_second_shout then
        table.insert(children, SectionTitle(PixelIcon.Paths.ribbon, "已解锁资料"))
    end
    if revealedFlags.jiahao_name_seen or revealedFlags.real_name_revealed then
        table.insert(children, WrappedInfoLabel("· 已知姓名：" .. (config.realName or "嘉豪"), {
            width = "100%", fontSize = 9, fontColor = Theme.muted,
        }))
    end
    if revealedFlags.auxiliary_levi_title then
        table.insert(children, WrappedInfoLabel("· 获得称号：编外莱维", {
            width = "100%", fontSize = 9, fontColor = Theme.muted,
        }))
    end
    if revealedFlags.levi_second_shout then
        table.insert(children, WrappedInfoLabel("· 训练默契：能接上莱维的第二声", {
            width = "100%", fontSize = 9, fontColor = Theme.muted,
        }))
    end
    if npcRelation.relationshipResult then
        table.insert(children, ValueRow(
            "关系结果",
            NpcRelationshipPresentation.ResultLabel(npcRelation.relationshipResult),
            Theme.success
        ))
    end

    return UI.Panel {
        flexGrow = 3,
        flexBasis = 0,
        minWidth = 180,
        paddingRight = 10,
        gap = 12,
        children = children,
    }
end

local function BuildEventReviewEntry(state, npcId, callbacks)
    local records = NpcEventReviewService.GetRecords(state, npcId)
    local latest = records[#records]
    local latestRecord = latest and NpcEventReviewService.ResolveRecord(latest) or nil
    return UI.Panel {
        id = "tutorial-npc-event-review-" .. tostring(npcId),
        width = "100%",
        minHeight = 66,
        paddingHorizontal = 12,
        paddingVertical = 10,
        flexDirection = "row",
        alignItems = "center",
        gap = 9,
        backgroundColor = Theme.backgroundSecondary,
        borderWidth = 1,
        borderColor = Theme.line,
        borderLeftWidth = 3,
        borderLeftColor = Theme.accentDark,
        borderRadius = 0,
        cursor = "pointer",
        onClick = function()
            if callbacks.onOpenNpcEventReview then
                callbacks.onOpenNpcEventReview(npcId)
            end
        end,
        children = {
            PixelIcon.Build(PixelIcon.Paths.clip, 22),
            UI.Panel {
                flexGrow = 1,
                minWidth = 0,
                gap = 4,
                children = {
                    Label("重大事件回顾", {
                        width = "100%",
                        fontSize = 11,
                        fontWeight = "bold",
                    }),
                    Label(latestRecord and ("最近：" .. latestRecord.title)
                        or "剧情事件发生后会自动归档。", {
                        width = "100%",
                        fontSize = 9,
                        fontColor = latestRecord and Theme.muted or Theme.disabled,
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                        maxLines = 2,
                    }),
                },
            },
            UI.Panel {
                width = 68,
                flexShrink = 0,
                alignItems = "flex-end",
                gap = 6,
                children = {
                    Label(string.format("已记录 %02d", #records), {
                        width = "100%",
                        flexShrink = 0,
                        fontSize = 8,
                        fontColor = Theme.info,
                        textAlign = "right",
                    }),
                    Label("查看全部  →", {
                        width = "100%",
                        flexShrink = 0,
                        fontSize = 9,
                        fontColor = Theme.accentDark,
                        textAlign = "right",
                    }),
                },
            },
        },
    }
end

function NpcRelationshipDetail.Build(state, npcId, callbacks)
    local config = NpcPresentationData.Get(state, npcId)
    local npcRelation = NpcRelationshipService.EnsureState(state, npcId)
    if not config or not npcRelation then return nil end
    if not npcRelation.introCompleted then return BuildUnknown(config, callbacks) end

    local showArchiveCode = NpcRelationshipService.AwarenessAtLeast(npcRelation, "FAMILIAR")
    local body = UI.Panel {
        width = "100%",
        flexDirection = "row",
        flexWrap = "wrap",
        -- Let the taller column define the row height. Stretching both columns
        -- to the portrait's minimum height made long relationship text overflow
        -- into the following major-event review card.
        alignItems = "flex-start",
        children = {
            BuildInfoColumn(state, npcId, config, npcRelation),
            BuildPortraitColumn(config, npcRelation),
        },
    }
    return ProfileComponents.ModuleCard(
        "人物关系",
        showArchiveCode and config.code or "刚刚认识",
        {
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
                },
                onClick = function() callbacks.onCloseNpc() end,
            },
            -- Keep the primary archive action above the variable-height detail
            -- columns so it remains visible and gives the tutorial a stable target.
            BuildEventReviewEntry(state, npcId, callbacks),
            body,
            Label("关系信息只展示已经发生、并被本人知道的部分。", {
                width = "100%",
                paddingTop = 8,
                borderTopWidth = 1,
                borderTopColor = Theme.line,
                fontSize = 8,
                fontColor = Theme.disabled,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
        },
        { gap = 12 }
    )
end

return NpcRelationshipDetail
