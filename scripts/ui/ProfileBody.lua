local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local ProfileComponents = require("ui.ProfileComponents")
local ProfileArchiveModel = require("ui.ProfileArchiveModel")
local BodyData = require("simulation.BodyData")
local PixelIcon = require("ui.PixelIcon")

local ProfileBody = {}

local function Label(text, props)
    props = props or {}; props.text = text; props.fontColor = props.fontColor or Theme.text
    return UI.Label(props)
end

local TYPE_COLORS = {
    ["临时"] = Theme.accentDark, ["长期"] = Theme.info,
    ["永久"] = Theme.danger, ["当前维护"] = Theme.success,
    ["训练装备"] = Theme.success,
}

local function StateRow(item)
    local expanded = false
    local detailChildren = {
        Label("来源：" .. tostring(item.source or "未归档"), {
            width = "100%", fontSize = 8, fontColor = Theme.muted,
        }),
        Label("影响：" .. tostring(item.impact or "暂无进一步说明。"), {
            width = "100%", fontSize = 9, whiteSpace = "normal", wordBreak = "break-word",
        }),
    }
    if item.currentEffect then
        table.insert(detailChildren, Label("当前效果：" .. tostring(item.currentEffect), {
            width = "100%", fontSize = 9, fontWeight = "bold",
            fontColor = Theme.accentDark,
            whiteSpace = "normal", wordBreak = "break-word",
        }))
    end
    table.insert(detailChildren, Label(tostring(item.recovery or ""), {
        width = "100%", fontSize = 8, fontColor = Theme.success,
        whiteSpace = "normal", wordBreak = "break-word",
    }))
    local details = UI.Panel {
        width = "100%", visible = false, paddingTop = 7, gap = 5,
        borderTopWidth = 1, borderTopColor = Theme.line,
        children = detailChildren,
    }
    local arrow = PixelIcon.Chevron("right", 14, { color = Theme.lineStrong })
    local card = UI.Panel {
        width = "100%", padding = 9, gap = 6, cursor = "pointer",
        borderWidth = 1, borderColor = Theme.line, backgroundColor = Theme.surface,
        children = {
            UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
                children = {
                    UI.Panel { width = 30, height = 30, flexShrink = 0,
                        justifyContent = "center", alignItems = "center",
                        backgroundColor = Theme.backgroundSecondary,
                        borderWidth = 1, borderColor = Theme.line,
                        children = { PixelIcon.Build(PixelIcon.Paths.health, 18) } },
                    UI.Panel { flexGrow = 1, minWidth = 0, gap = 2, children = {
                        Label(item.name, { width = "100%", fontSize = 12,
                            fontWeight = "bold", whiteSpace = "normal", maxLines = 2 }),
                        Label(item.impact, { width = "100%", fontSize = 8, fontColor = Theme.muted,
                            whiteSpace = "normal", maxLines = 1 }),
                    } },
                    Label(item.statusLabel or item.kind, {
                        width = item.statusLabel and 42 or 30, height = 24, flexShrink = 0,
                        textAlign = "center", verticalAlign = "middle", fontSize = 8,
                        fontColor = item.statusLabel and Theme.accentDark
                            or TYPE_COLORS[item.kind] or Theme.accentDark }),
                    arrow,
                } },
            details,
        },
    }
    local function Toggle()
        expanded = not expanded
        details:SetVisible(expanded)
        arrow:SetDirection(expanded and "down" or "right")
        UI.MarkLayoutDirty()
    end
    card.props.onClick = Toggle
    card.focusable = true
    function card:OnKeyDown(key)
        if key == KEY_RETURN or key == KEY_SPACE then Toggle() end
    end
    return card
end

local function Section(title, kind, items, emptyText)
    local children = {}
    for _, item in ipairs(items) do table.insert(children, StateRow(item)) end
    if #children == 0 then
        table.insert(children, Label(emptyText, {
            width = "100%", paddingVertical = 10, fontSize = 9, fontColor = Theme.disabled,
        }))
    end
    return ProfileComponents.ModuleCard(title, #items > 0 and string.format("%d 项", #items) or "暂无",
        children, { accentColor = TYPE_COLORS[kind] or Theme.line })
end

function ProfileBody.Build(state)
    local model = ProfileArchiveModel.Collect(state)
    local impressionHint = Label("点击评价可查看具体解释。", {
        width = "100%", paddingTop = 6, fontSize = 8, fontColor = Theme.disabled,
    })
    local impressions = model.evaluations
    local evaluationItems = {
        { id = "bodyType", label = "体型", value = impressions.bodyType },
        { id = "strength", label = "力量", value = impressions.strength },
        { id = "endurance", label = "耐力", value = impressions.endurance },
        { id = "recovery", label = "恢复", value = impressions.recovery },
    }
    local children = {
        Section("临时状态", "临时", model.temporary, "当前没有短期身体状态。"),
        Section("长期状态", "长期", model.longTerm, "当前没有需要长期管理的身体状态。"),
        Section("永久状态 / 重大身体记录", "永久", model.permanent, "当前没有永久身体记录。"),
        Section("当前维护", "当前维护", model.maintenance,
            "当前没有正在生效的身体维护商品或服务。"),
    }
    table.insert(children, ProfileComponents.BodyImpressionSection(
        evaluationItems,
        function(value) impressionHint:SetText(BodyData.ImpressionDescription(value)) end,
        impressionHint
    ))
    if model.talent then
        table.insert(children, ProfileComponents.ModuleCard("天赋档案", model.talent.rarity, {
            Label(model.talent.name or "未命名天赋", { fontSize = 12, fontWeight = "bold" }),
            Label(model.talent.description or "该天赋没有留下说明。", {
                width = "100%", fontSize = 9, fontColor = Theme.muted,
                whiteSpace = "normal", wordBreak = "break-word",
            }),
            Label(model.talent.effect or "", {
                width = "100%", fontSize = 9, fontColor = Theme.accentDark,
                whiteSpace = "normal", wordBreak = "break-word",
            }),
        }, { accentColor = Theme.accentDark }))
    end
    return UI.Panel { width = "100%", gap = 10, children = children }
end

return ProfileBody
