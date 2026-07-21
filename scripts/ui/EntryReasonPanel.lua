local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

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
    })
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
    local decisionText = BodyLabel("尚未形成本人判断。")
    local resultText = BodyLabel("尚未登记健身房结果。")

    local panel = UI.Panel {
        width = "100%",
        paddingHorizontal = 12,
        paddingVertical = 11,
        gap = 7,
        backgroundColor = Theme.surfaceRaised,
        borderLeftWidth = 2,
        borderLeftColor = Theme.accentDark,
        borderRadius = 0,
        children = {
            Label("触发记录", { fontSize = 9, fontColor = Theme.info }),
            triggerText,
            Label("本人判断", { fontSize = 9, fontColor = Theme.info }),
            decisionText,
            Label("登记结果", { fontSize = 9, fontColor = Theme.info }),
            resultText,
        },
    }

    local function SetContent(text)
        local paragraphs = SplitReason(text)
        triggerText:SetText(paragraphs[1] or "未记录触发事件。")
        decisionText:SetText(paragraphs[2] or "本人尚未形成判断。")
        resultText:SetText(paragraphs[3] or "尚未登记结果。")
    end

    return panel, SetContent
end

return EntryReasonPanel
