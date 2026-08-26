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
    return UI.Button { text = text, width = primary and 190 or 80, height = 38,
        fontSize = 10, fontWeight = primary and "bold" or nil,
        backgroundColor = primary and Theme.header or Theme.surface,
        hoverBackgroundColor = primary and Theme.headerSecondary or Theme.surfaceRaised,
        pressedBackgroundColor = primary and Theme.lineStrong or Theme.surfaceMuted,
        textColor = primary and Theme.textOnDark or Theme.text,
        borderWidth = 1, borderColor = primary and Theme.accent or Theme.lineStrong,
        borderRadius = 0, onClick = onClick }
end

local function Eyebrow(text)
    return Label(text, { width = "100%", fontSize = 8, fontWeight = "bold",
        fontColor = Theme.muted, letterSpacing = 1 })
end

local function RewardBlock(value, subtitle)
    return UI.Panel { width = "100%", minHeight = 78,
        paddingHorizontal = 14, paddingVertical = 11,
        flexDirection = "row", alignItems = "center", gap = 13,
        backgroundColor = Theme.surfaceRaised,
        borderLeftWidth = 3, borderLeftColor = Theme.accent,
        children = {
            MoneyDisplay.Icon(38),
            UI.Panel { flexGrow = 1, minWidth = 0, gap = 3, children = {
                Eyebrow("年度补给"),
                MoneyDisplay.Amount("+" .. tostring(value), { label = "活钱",
                    fontSize = 18, iconSize = 0, fontColor = Theme.accentDark }),
                subtitle and Label(subtitle, { width = "100%", fontSize = 9,
                    fontColor = Theme.muted, whiteSpace = "normal" }) or nil,
            } },
        } }
end

function ModalView.Build(callbacks)
    local modal
    local content = UI.Panel {
        id = "tutorial-money-relief-modal",
        width = "100%", gap = 14,
    }
    local footer = UI.Panel { width = "100%", flexDirection = "row",
        justifyContent = "flex-end", gap = 8,
        paddingLeft = 10, paddingRight = 10 }
    modal = UI.Modal { title = "活钱", size = "sm", isOpen = false,
        closeOnOverlay = false, closeOnEscape = true, showCloseButton = false,
        borderRadius = 0, borderWidth = 2, borderColor = Theme.lineStrong,
        headerBgColor = Theme.backgroundSecondary,
        headerStripeColor = Theme.accent, headerStripeHeight = 3,
        contentPadding = { 19, 20, 17, 20 },
        footerPadding = { 10, 20, 16, 20 }, children = { content } }
    modal:SetFooter(footer)

    -- This modal can be open while the result guide rebuilds the root. Close
    -- it before destruction so it cannot survive in UI's global overlay stack.
    local inheritedDestroy = modal.Destroy
    function modal:Destroy()
        self:Close()
        return inheritedDestroy(self)
    end

    -- Modal content is deliberately outside Modal.children, so normal
    -- FindById cannot reach it. Expose the actual rendered dialog rectangle
    -- for the step-2 coach mark instead.
    function modal:GetCoachTargetRect()
        if not self:IsOpen() or not self.modalLayout_ then return nil end
        local rect = self.modalLayout_
        return { x = rect.x, y = rect.y, w = rect.w, h = rect.h }
    end

    local function Close() modal:Close() end
    local function ShowClaimed()
        modal:SetTitle("活钱"); content:ClearChildren(); footer:ClearChildren()
        content:AddChild(Label("今年已经领过了。", {
            width = "100%", fontSize = 15, fontWeight = "bold" }))
        content:AddChild(Label("明年再来。", { width = "100%", fontSize = 11,
            fontColor = Theme.muted }))
        content:AddChild(UI.Panel { width = "100%", paddingHorizontal = 12,
            paddingVertical = 10, backgroundColor = Theme.surfaceRaised,
            flexDirection = "row", alignItems = "center", children = {
                Label("本年度剩余次数", { flexGrow = 1, fontSize = 10,
                    fontColor = Theme.muted }),
                Label("0 / 1", { fontSize = 13, fontWeight = "bold",
                    fontColor = Theme.accentDark }),
            } })
        footer:AddChild(Button("知道了", true, Close)); UI.MarkLayoutDirty()
    end
    local function ShowSuccess(result)
        modal:SetTitle("到账了"); content:ClearChildren(); footer:ClearChildren()
        content:AddChild(RewardBlock(result.reward or 300, "奖励已经进入活钱余额。"))
        content:AddChild(Label("今年的额度已经领完了。", { width = "100%",
            fontSize = 11, fontColor = Theme.muted }))
        footer:AddChild(Button("知道了", true, Close)); UI.MarkLayoutDirty()
    end
    local function ShowAvailable(message)
        modal:SetTitle("活钱"); content:ClearChildren(); footer:ClearChildren()
        content:AddChild(UI.Panel { width = "100%", gap = 5, children = {
            Label("手头有点紧？", { width = "100%", fontSize = 15,
                fontWeight = "bold" }),
            Label("看一段广告，领取今年的活钱。", { width = "100%",
                fontSize = 11, fontColor = Theme.muted, whiteSpace = "normal" }),
        } })
        content:AddChild(RewardBlock(300, "每个游戏年份只能领取一次。"))
        content:AddChild(UI.Panel { width = "100%", flexDirection = "row",
            alignItems = "center", paddingHorizontal = 2, children = {
                Label("本年度剩余次数", { flexGrow = 1, fontSize = 9,
                    fontColor = Theme.muted }),
                Label("1 / 1", { fontSize = 11, fontWeight = "bold",
                    fontColor = Theme.lineStrong }),
            } })
        if message then content:AddChild(Label(message, { width = "100%", fontSize = 9,
            fontColor = Theme.danger, whiteSpace = "normal" })) end
        local watchButton
        watchButton = Button("看广告 · 领取 +300", true, function()
            watchButton:SetDisabled(true); watchButton:SetText("广告准备中……")
            modal:Close()
            callbacks.onWatchAd(function(result, failure)
                if result then
                    if callbacks.onBalanceChanged then
                        callbacks.onBalanceChanged(result.balance)
                    end
                    ShowSuccess(result)
                else ShowAvailable(failure or "广告暂时无法播放，请稍后重试。") end
                modal:Open()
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
