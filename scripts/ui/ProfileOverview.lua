local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local ProfileComponents = require("ui.ProfileComponents")
local ProfileArchiveModel = require("ui.ProfileArchiveModel")
local UnifiedState = require("core.UnifiedState")
local PixelIcon = require("ui.PixelIcon")

local ProfileOverview = {}

local function Label(text, props)
    props = props or {}; props.text = text; props.fontColor = props.fontColor or Theme.text
    return UI.Label(props)
end

local function PortraitCard(label, value, icon)
    return UI.Panel {
        flexGrow = 1, flexBasis = 0, minWidth = 0, minHeight = 76,
        padding = 8, gap = 5, alignItems = "center",
        borderWidth = 1, borderColor = Theme.line, backgroundColor = Theme.surface,
        children = {
            PixelIcon.Build(icon, 19),
            Label(label, { fontSize = 8, fontColor = Theme.muted }),
            Label(value, { width = "100%", fontSize = 11, fontWeight = "bold",
                textAlign = "center", whiteSpace = "normal", maxLines = 2 }),
        },
    }
end

function ProfileOverview.Build(state, callbacks, identityDisplay, wish)
    local model = ProfileArchiveModel.Collect(state)
    local impressions = model.evaluations
    local live = UnifiedState.Ensure(state)
    local careerStatus = state.employmentStatus == "unemployed" and "失业"
        or (state.occupation == "freelancer" and "自由职业"
        or (state.occupation == "family_caregiver" and "全职照护" or "在职"))
    local healthStatus = live.maxHealth < 60 and "需要处理"
        or (live.maxHealth < 90 and "需要留意" or "一般")
    local statusRows = {}
    for _, item in ipairs(model.important) do
        table.insert(statusRows, UI.Button {
            width = "100%", minHeight = 54, paddingHorizontal = 9, paddingVertical = 7,
            flexDirection = "row", alignItems = "center", gap = 8,
            borderWidth = 1, borderColor = Theme.line, backgroundColor = Theme.surface,
            hoverBackgroundColor = Theme.surfaceRaised,
            onClick = function() callbacks.onOpenProfileBody() end,
            children = {
                PixelIcon.Build(PixelIcon.Paths.warning, 16),
                UI.Panel { flexGrow = 1, minWidth = 0, gap = 2, children = {
                    UI.Panel { width = "100%", flexDirection = "row", gap = 7, children = {
                        Label(item.name, { flexGrow = 1, minWidth = 0, fontSize = 11, fontWeight = "bold" }),
                        Label(item.kind, { fontSize = 8,
                            fontColor = item.kind == "永久" and Theme.danger or Theme.accentDark }),
                    } },
                    Label(item.impact, { width = "100%", fontSize = 8, fontColor = Theme.muted,
                        whiteSpace = "normal", maxLines = 1 }),
                } },
                Label(">", { width = 14, fontSize = 13, textAlign = "right" }),
            },
        })
    end
    if #statusRows == 0 then
        table.insert(statusRows, Label("当前没有需要优先展示的身体状态。", {
            width = "100%", paddingVertical = 12, fontSize = 10, fontColor = Theme.muted,
        }))
    end
    table.insert(statusRows, UI.Button {
        text = "查看全部身体状态  →", width = "100%", height = 31,
        fontSize = 9, borderWidth = 1, borderColor = Theme.line,
        backgroundColor = Theme.backgroundSecondary, onClick = callbacks.onOpenProfileBody,
    })
    local archive = state.currentLedger and state.currentLedger.archiveSummary
    local monthSummary = archive and archive[1] or "本月仍在进行，详细经过由【本月】页面保存。"
    local children = {
        ProfileComponents.ModuleCard("角色身份", careerStatus, {
            Label(state.playerName or "本人", { fontSize = 18, fontWeight = "bold" }),
            Label(identityDisplay, { fontSize = 15, fontWeight = "bold" }),
            Label("最初愿望：" .. wish, { fontSize = 10, fontColor = Theme.muted }),
            UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", children = {
                Label("当前职业状态：" .. careerStatus, { flexGrow = 1, fontSize = 9 }),
                callbacks.canResign and UI.Button {
                    text = "辞职", width = 62, height = 28, fontSize = 8,
                    borderWidth = 1, borderColor = Theme.line, backgroundColor = Theme.surfaceRaised,
                    onClick = callbacks.onRequestResignation,
                } or nil,
            } },
        }, { accentColor = Theme.accentDark }),
        ProfileComponents.ModuleCard("核心画像", "只保留摘要", {
            UI.Panel { width = "100%", flexDirection = "row", gap = 7, children = {
                PortraitCard("体型", impressions.bodyType, PixelIcon.Paths.bodyType),
                PortraitCard("力量", impressions.strength, PixelIcon.Paths.strength),
                PortraitCard("健康状态", healthStatus, PixelIcon.Paths.health),
                PortraitCard("职业状态", careerStatus, PixelIcon.Paths.hierarchy),
            } },
        }),
        ProfileComponents.ModuleCard("当前重点状态", string.format("%d 项", model.activeCount), statusRows),
        ProfileComponents.ModuleCard("本月摘要", nil, {
            Label(monthSummary, { width = "100%", fontSize = 10, whiteSpace = "normal" }),
            UI.Button { text = "详细经过请前往【本月】查看  →", width = "100%", height = 31,
                fontSize = 9, borderWidth = 1, borderColor = Theme.line,
                backgroundColor = Theme.backgroundSecondary,
                onClick = function() callbacks.onNavigate("MONTH") end },
        }),
    }
    return UI.Panel { width = "100%", gap = 10, children = children }
end

return ProfileOverview
