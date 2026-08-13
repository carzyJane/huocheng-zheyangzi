local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local MoneyDisplay = require("ui.MoneyDisplay")

local ModalView = {}

local function Label(text, props)
    props = props or {}; props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function Button(text, primary, onClick)
    return UI.Button { text = text, width = primary and 190 or 100, height = 38,
        fontSize = 10, fontWeight = primary and "bold" or nil,
        backgroundColor = primary and Theme.header or Theme.surface,
        hoverBackgroundColor = primary and Theme.headerSecondary or Theme.surfaceRaised,
        pressedBackgroundColor = primary and Theme.lineStrong or Theme.surfaceMuted,
        textColor = primary and Theme.textOnDark or Theme.text,
        borderWidth = 1, borderColor = primary and Theme.accent or Theme.lineStrong,
        borderRadius = 0, onClick = onClick }
end

function ModalView.Build(callbacks)
    local modal
    local content = UI.Panel { width = "100%", gap = 11 }
    local footer = UI.Panel { width = "100%", flexDirection = "row",
        justifyContent = "flex-end", gap = 8 }
    modal = UI.Modal { title = "活钱", size = "sm", isOpen = false,
        closeOnOverlay = false, closeOnEscape = true, showCloseButton = false,
        borderRadius = 0, contentPadding = { 18, 20, 16, 20 }, children = { content } }
    modal:SetFooter(footer)

    local function Close() modal:Close() end
    local function ShowClaimed()
        modal:SetTitle("活钱"); content:ClearChildren(); footer:ClearChildren()
        content:AddChild(Label("今年已经领过了。\n明年再来。", {
            width = "100%", fontSize = 14, lineHeight = 1.55, whiteSpace = "normal" }))
        content:AddChild(Label("本年度剩余次数：0 / 1", {
            width = "100%", fontSize = 11, fontWeight = "bold", fontColor = Theme.accentDark }))
        footer:AddChild(Button("知道了", true, Close)); UI.MarkLayoutDirty()
    end
    local function ShowSuccess(result)
        modal:SetTitle("到账了"); content:ClearChildren(); footer:ClearChildren()
        content:AddChild(MoneyDisplay.Amount("+" .. tostring(result.reward or 300), {
            label = "活钱", fontSize = 18, iconSize = 22, fontColor = Theme.accentDark }))
        content:AddChild(Label("今年的额度已经领完了。", { fontSize = 11 }))
        footer:AddChild(Button("知道了", true, Close)); UI.MarkLayoutDirty()
    end
    local function ShowAvailable(message)
        modal:SetTitle("活钱"); content:ClearChildren(); footer:ClearChildren()
        content:AddChild(Label("手头有点紧？\n看一段广告，领取今年的活钱。", {
            width = "100%", fontSize = 13, lineHeight = 1.55, whiteSpace = "normal" }))
        content:AddChild(Label("奖励", { fontSize = 9, fontColor = Theme.muted }))
        content:AddChild(MoneyDisplay.Amount("+300", { label = "活钱", fontSize = 17,
            iconSize = 21, fontColor = Theme.accentDark }))
        content:AddChild(Label("说明\n每年仅可领取 1 次", {
            width = "100%", fontSize = 10, lineHeight = 1.5, whiteSpace = "normal" }))
        if message then content:AddChild(Label(message, { width = "100%", fontSize = 9,
            fontColor = Theme.danger, whiteSpace = "normal" })) end
        local watchButton
        watchButton = Button("看广告 · 领取 +300", true, function()
            watchButton:SetDisabled(true); watchButton:SetText("广告准备中……")
            callbacks.onWatchAd(function(result, failure)
                if result then ShowSuccess(result) else ShowAvailable(failure or "广告暂时无法播放，请稍后重试。") end
            end)
        end)
        footer:AddChild(Button("取消", false, Close)); footer:AddChild(watchButton)
        UI.MarkLayoutDirty()
    end
    function modal:OpenForState()
        if callbacks.isClaimed() then ShowClaimed() else ShowAvailable() end
        self:Open()
    end
    return modal
end

return ModalView
