local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local EconomyPanel = require("ui.EconomyPanel")
local EconomySystem = require("simulation.EconomySystem")

local HealthLocationsPage = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function Join(items, separator)
    return table.concat(items or {}, separator or "、")
end

local function ChangeText(change)
    if change.text then return string.format("%s　%s", change.label, change.text) end
    local delta = change.delta or 0
    return string.format("%s　%s%s", change.label, delta > 0 and "+" or "", tostring(delta))
end

local SERVICE_COPY = {
    HOSPITAL = "检查与处理异常",
    MASSAGE = "缓解压力和疲劳",
    STREET = "即时快乐，身体记账",
}

function HealthLocationsPage.Build(state, callbacks)
    local ledger = state.currentLedger or {}
    local locations = ledger.healthLocations or {}
    local modal = nil
    local modalContent = UI.Panel { width = "100%", gap = 10 }

    local function ShowResult(location, result)
        modalContent:ClearChildren()
        modalContent:AddChild(Label("处理结果", { fontSize = 10, fontColor = Theme.info }))
        for _, line in ipairs(result.text or {}) do
            modalContent:AddChild(Label(line, { fontSize = 13, whiteSpace = "normal" }))
        end
        if #(result.changes or {}) > 0 then
            local changes = UI.Panel {
                width = "100%", padding = 10, gap = 5,
                backgroundColor = Theme.surfaceRaised,
                borderLeftWidth = 3, borderLeftColor = Theme.accentDark,
            }
            for _, change in ipairs(result.changes) do
                changes:AddChild(Label(ChangeText(change), { fontSize = 11 }))
            end
            modalContent:AddChild(changes)
        end
        modal:SetTitle(location.name .. " / 已处理")
    end

    local function OpenLocation(location)
        if ledger.healthLocationHandledId or location.locked or location.handled then return end
        modal:SetTitle(location.name)
        modalContent:ClearChildren()
        modalContent:AddChild(Label(location.event.title, { fontSize = 16 }))
        modalContent:AddChild(Label(location.event.body, {
            fontSize = 12, fontColor = Theme.muted, whiteSpace = "normal",
        }))
        for _, choice in ipairs(location.event.choices or {}) do
            local affordable = not choice.cost or EconomySystem.CanAfford(state, choice.cost)
            local choiceTitle = "□  " .. choice.text
            if choice.cost then choiceTitle = choiceTitle .. "　" .. tostring(choice.cost) end
            modalContent:AddChild(UI.Panel {
                width = "100%", minHeight = 52, padding = 10, gap = 4,
                borderWidth = 1, borderColor = Theme.lineStrong,
                backgroundColor = affordable and Theme.surface or Theme.surfaceMuted,
                opacity = affordable and 1 or 0.62,
                onClick = affordable and function()
                    local result = callbacks.onResolveHealthLocation(location.id, choice.id)
                    if result then ShowResult(location, result) end
                end or nil,
                children = {
                    Label(choiceTitle, { fontSize = 13 }),
                    Label("可能方向：" .. choice.direction, { fontSize = 9, fontColor = Theme.muted }),
                    not affordable and Label("余额不足。身体维护暂不支持赊账。", {
                        fontSize = 9, fontColor = Theme.accentDark,
                    }) or nil,
                },
            })
        end
        modal:Open()
    end

    modal = UI.Modal {
        title = "健康现场", size = "md", isOpen = false,
        closeOnOverlay = false, closeOnEscape = true, showCloseButton = true,
        borderRadius = 0, contentPadding = { 18, 20, 16, 20 }, contentGap = 10,
        onClose = function() callbacks.onRefresh() end,
        children = { modalContent },
    }
    modal:SetFooter(UI.Panel {
        width = "100%", alignItems = "flex-end",
        children = {
            UI.Button {
                text = "关闭", width = 88, height = 34, fontSize = 10,
                backgroundColor = Theme.surface, textColor = Theme.text,
                borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
                onClick = function()
                    modal:Close()
                end,
            },
        },
    })

    local monthClosed = ledger.settlement ~= nil or ledger.healthLocationsAutoSettled == true

    local function InteractionState(location)
        local handled = location.handled == true
        local locked = (ledger.healthLocationHandledId and not handled) or (monthClosed and not handled)
        local actionText = handled and "本月已处理" or (locked and "本月未处理" or "进入处理  →")
        return handled, locked, actionText
    end

    local function BuildCoreCard(location, index)
        local handled, locked, actionText = InteractionState(location)
        local resultSummary = nil
        if handled and location.result and location.result.text then
            resultSummary = UI.Panel {
                width = "100%", paddingTop = 5, gap = 2,
                borderTopWidth = 1, borderTopColor = Theme.line,
                children = {
                    Label("本月处理结果：", { fontSize = 9, fontColor = Theme.info }),
                    Label(Join(location.result.text, " "), {
                        fontSize = 9, fontColor = Theme.muted,
                        whiteSpace = "normal", maxLines = 2,
                    }),
                },
            }
        end
        local cardChildren = {
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
                children = {
                    Label(string.format("%02d  %s", index, location.name), {
                        flexGrow = 1, fontSize = 13, fontWeight = "bold",
                    }),
                    Label(location.status, {
                        fontSize = 9,
                        fontColor = handled and Theme.accentDark or (locked and Theme.disabled or Theme.success),
                    }),
                },
            },
            Label(location.description, {
                fontSize = 10, fontColor = Theme.muted,
                whiteSpace = "normal", maxLines = 2,
            }),
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
                children = {
                    Label("信号：" .. Join(location.signals, " / "), {
                        flexGrow = 1, fontSize = 9, fontColor = Theme.info,
                        whiteSpace = "normal", maxLines = 2,
                    }),
                    Label(actionText, {
                        fontSize = 9,
                        fontColor = locked and Theme.disabled
                            or (handled and Theme.accentDark or Theme.lineStrong),
                    }),
                },
            },
        }
        if resultSummary then table.insert(cardChildren, resultSummary) end
        return UI.Panel {
            width = "100%", paddingHorizontal = 10, paddingVertical = 8, gap = 5,
            borderWidth = 1, borderColor = handled and Theme.accentDark or Theme.lineStrong,
            borderLeftWidth = handled and 3 or 1,
            borderLeftColor = handled and Theme.accentDark or Theme.lineStrong,
            backgroundColor = locked and Theme.surfaceMuted or Theme.surface,
            opacity = locked and 0.62 or 1,
            onClick = (not handled and not locked) and function() OpenLocation(location) end or nil,
            children = cardChildren,
        }
    end

    local function BuildServiceCard(location)
        local handled, locked, actionText = InteractionState(location)
        return UI.Panel {
            minHeight = 82,
            paddingHorizontal = 7,
            paddingVertical = 7,
            gap = 4,
            borderWidth = 1,
            borderColor = handled and Theme.accentDark or Theme.lineStrong,
            backgroundColor = locked and Theme.surfaceMuted or Theme.surface,
            opacity = locked and 0.62 or 1,
            onClick = (not handled and not locked) and function() OpenLocation(location) end or nil,
            children = {
                Label(location.name, { fontSize = 11, fontWeight = "bold" }),
                Label(location.status, {
                    fontSize = 8,
                    fontColor = handled and Theme.accentDark
                        or (locked and Theme.disabled or Theme.success),
                }),
                Label(SERVICE_COPY[location.id] or location.description, {
                    flexGrow = 1,
                    fontSize = 8,
                    fontColor = Theme.muted,
                    whiteSpace = "normal",
                    maxLines = 2,
                }),
                Label(actionText, {
                    fontSize = 8,
                    textAlign = "right",
                    fontColor = locked and Theme.disabled
                        or (handled and Theme.accentDark or Theme.lineStrong),
                }),
            },
        }
    end

    local economyPanel, economyOverlay = EconomyPanel.Build(state, callbacks)
    local coreCards = {}
    local serviceGrid = UI.SimpleGrid { columns = 3, gap = 6 }
    for index, location in ipairs(locations) do
        if location.id == "LOAD" or location.id == "ACTIVITY" or location.id == "RECOVERY" then
            table.insert(coreCards, BuildCoreCard(location, index))
        else
            serviceGrid:AddChild(BuildServiceCard(location))
        end
    end
    local sectionChildren = {
        UI.Panel {
            width = "100%", paddingHorizontal = 12, paddingVertical = 10,
            flexDirection = "row", alignItems = "center",
            backgroundColor = Theme.header,
            children = {
                Label("本月健康现场", { flexGrow = 1, fontSize = 16, fontColor = Theme.textOnDark }),
                Label((ledger.healthLocationHandledId or monthClosed) and "可处理 00 次" or "可处理 01 次", {
                    fontSize = 10, fontColor = Theme.accent,
                }),
            },
        },
        UI.Panel {
            width = "100%", paddingHorizontal = 10, paddingVertical = 8, gap = 3,
            children = {
                Label("生活会在所有地方继续。你只能主动处理其中一件。", {
                    fontSize = 10, fontColor = Theme.muted, whiteSpace = "normal",
                }),
            },
        },
        Label("主要健康现场", { fontSize = 9, fontColor = Theme.info }),
    }
    for _, card in ipairs(coreCards) do table.insert(sectionChildren, card) end
    table.insert(sectionChildren, UI.Panel {
        width = "100%", gap = 6, paddingTop = 2,
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                children = {
                    Label("常驻服务", { flexGrow = 1, fontSize = 9, fontColor = Theme.info }),
                    Label("医院 / 按摩 / 路边摊", { fontSize = 8, fontColor = Theme.disabled }),
                },
            },
            serviceGrid,
        },
    })
    table.insert(sectionChildren, economyPanel)
    table.insert(sectionChildren, Label("本页面根据身份、身体状态与本月事件自动生成。", {
        fontSize = 8, fontColor = Theme.disabled, textAlign = "right", marginTop = 4,
    }))
    if ledger.healthLocationsEasterEgg then
        table.insert(sectionChildren, Label("部分事实未经本人批准。", {
            fontSize = 9, fontColor = Theme.disabled, textAlign = "right",
        }))
    end

    local section = UI.Panel {
        width = "100%", gap = 7,
        backgroundColor = Theme.background,
        children = sectionChildren,
    }
    return { section }, UI.Panel {
        position = "absolute",
        left = 0, right = 0, top = 0, bottom = 0,
        pointerEvents = "box-none",
        children = { modal, economyOverlay },
    }
end

return HealthLocationsPage
