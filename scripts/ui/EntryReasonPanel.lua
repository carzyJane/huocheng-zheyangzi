local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")

local EntryReasonPanel = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function BodyLabel(text)
    return Label(text, {
        width = "100%",
        fontSize = 12,
        lineHeight = 1.4,
        whiteSpace = "normal",
        wordBreak = "break-word",
        flexShrink = 0,
    })
end

local function SectionLabel(text)
    return Label(text, { fontSize = 9, fontColor = Theme.info })
end

local function SplitReason(text)
    local paragraphs = {}
    local normalized = (text or ""):gsub("<br><br>", "\31")
    for paragraph in normalized:gmatch("([^\31]+)") do
        local plain = paragraph:gsub("<br>", "\n")
        table.insert(paragraphs, plain)
    end
    return paragraphs
end

function EntryReasonPanel.Build()
    local triggerText = BodyLabel("选择身份后，系统将在此生成入场原因。")
    local decisionText = Label("尚未形成本人判断。", {
        width = "100%", fontSize = 14, lineHeight = 1.35,
        whiteSpace = "normal", wordBreak = "break-word",
        flexShrink = 0,
    })
    local resultText = BodyLabel("尚未登记健身房结果。")
    local conclusionText = Label("等待登记", { fontSize = 14, fontColor = Theme.accentDark })

    local resultPanel = UI.Panel {
        width = "100%", paddingHorizontal = 10, paddingVertical = 9, gap = 5,
        flexShrink = 0,
        backgroundColor = { Theme.accentSoft[1], Theme.accentSoft[2], Theme.accentSoft[3], 110 },
        children = {
            SectionLabel("登记结果"),
            resultText,
            conclusionText,
        },
    }

    local panel = UI.Panel {
        width = "100%",
        flexShrink = 0,
        paddingHorizontal = 14,
        paddingVertical = 12,
        gap = 9,
        backgroundColor = Theme.surface,
        borderLeftWidth = 2,
        borderLeftColor = Theme.accentDark,
        borderRadius = 0,
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center", gap = 7,
                children = {
                    PixelIcon.Build(PixelIcon.Paths.clip, 18),
                    Label("03 ENTRY REASON / 入场原因", { fontSize = 12, fontColor = Theme.info }),
                },
            },
            SectionLabel("触发记录"),
            triggerText,
            SectionLabel("本人判断"),
            decisionText,
            resultPanel,
        },
    }

    local function SetContent(text)
        local paragraphs = SplitReason(text)
        triggerText:SetText(paragraphs[1] or "未记录触发事件。")
        decisionText:SetText(paragraphs[2] or "本人尚未形成判断。")
        resultText:SetText(paragraphs[3] or "尚未登记结果。")
        conclusionText:SetText(paragraphs[3] and "年卡已办理" or "等待登记")
        UI.MarkLayoutDirty()
    end

    return panel, SetContent
end

return EntryReasonPanel
