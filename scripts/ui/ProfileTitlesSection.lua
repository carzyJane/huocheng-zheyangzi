local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local ProfileComponents = require("ui.ProfileComponents")
local PixelIcon = require("ui.PixelIcon")
local NpcPresentationData = require("data.NpcPresentationData")

local ProfileTitlesSection = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function ProfileTitlesSection.Collect(state)
    local titles = {}
    for npcId, relation in pairs(state.npcStates or state.npcRelations or {}) do
        if relation.revealedFlags and relation.revealedFlags.auxiliary_levi_title then
            local source = NpcPresentationData.Get(state, npcId)
            local acquiredYear, acquiredMonth = nil, nil
            for _, experience in ipairs(relation.sharedExperiences or {}) do
                if experience.id == "levi_auxiliary_title" then
                    acquiredYear, acquiredMonth = experience.year, experience.month
                    break
                end
            end
            table.insert(titles, {
                id = "levi_auxiliary_title",
                name = "编外莱维",
                description = "莱维化累计达到 3 次。系统确认你已掌握基本精神。",
                source = source and source.name or "静态",
                year = acquiredYear,
                month = acquiredMonth,
            })
        end
    end
    table.sort(titles, function(a, b) return tostring(a.id) < tostring(b.id) end)
    return titles
end

function ProfileTitlesSection.Build(state)
    local titles = ProfileTitlesSection.Collect(state)
    if #titles == 0 then return nil end
    local children = {}
    for _, title in ipairs(titles) do
        local sourceText = "来源：" .. title.source
        if title.year and title.month then
            sourceText = string.format("第 %d 年 %02d 月｜%s", title.year, title.month, sourceText)
        end
        table.insert(children, UI.Panel {
            width = "100%",
            paddingLeft = 10,
            paddingVertical = 8,
            gap = 4,
            borderLeftWidth = 2,
            borderLeftColor = Theme.accentDark,
            backgroundColor = Theme.backgroundSecondary,
            children = {
                UI.Panel {
                    width = "100%", flexDirection = "row", alignItems = "center", gap = 7,
                    children = {
                        PixelIcon.Build(PixelIcon.Paths.ribbon, 15),
                        Label(title.name, { fontSize = 12, fontWeight = "bold" }),
                    },
                },
                Label(title.description, {
                    width = "100%", fontSize = 9, fontColor = Theme.muted,
                    whiteSpace = "normal", wordBreak = "break-word",
                }),
                Label(sourceText, { width = "100%", fontSize = 8, fontColor = Theme.disabled }),
            },
        })
    end
    return ProfileComponents.ModuleCard("已获称号", string.format("%d 项", #titles), children, {
        accentColor = Theme.accentDark,
    })
end

return ProfileTitlesSection
