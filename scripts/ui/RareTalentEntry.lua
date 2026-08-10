local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local RareTalentData = require("data.RareTalentData")
local PixelIcon = require("ui.PixelIcon")

local RareTalentEntry = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function RareTalentEntry.Build(onChange, requestRewardAd)
    local current = nil
    local remaining = RareTalentData.MaxFreeDraws
    local modal = nil
    local resultArea = nil
    local introArea = nil
    local nameLabel = Label("", { fontSize = 15, whiteSpace = "normal" })
    local rarityLabel = Label("", { fontSize = 9, fontColor = Theme.accentDark })
    local descriptionLabel = Label("", { fontSize = 11, whiteSpace = "normal" })
    local effectLabel = Label("", { fontSize = 10, fontColor = Theme.muted, whiteSpace = "normal" })
    local remainingLabel = Label("", { fontSize = 9, fontColor = Theme.info })
    local adStatusLabel = Label("", {
        fontSize = 10, fontColor = Theme.accentDark, whiteSpace = "normal", visible = false,
    })
    local drawButton = nil
    local entryButton = nil
    local entryLabel = Label("获取稀有天赋", { fontSize = 9 })
    local adPending = false

    local function RefreshButtons()
        local entryText = current and ("稀有天赋 · " .. current.name) or "获取稀有天赋"
        entryLabel:SetText(entryText)
        remainingLabel:SetText(string.format("本档案剩余抽取次数：%d / %d", remaining, RareTalentData.MaxFreeDraws))
        local exhausted = remaining <= 0
        if exhausted then
            drawButton:SetText("本档案抽取次数已用完")
        elseif adPending then
            drawButton:SetText("广告加载中…")
        else
            drawButton:SetText(current and string.format("观看广告再抽一次（剩余 %d 次）", remaining)
                or string.format("观看广告抽取（剩余 %d 次）", remaining))
        end
        drawButton:SetStyle({ width = "100%" })
        drawButton:SetDisabled(exhausted or adPending)
        drawButton:SetOpacity(1)
    end

    local function ApplyTalentDraw()
        if remaining <= 0 then return end
        remaining = remaining - 1
        current = RareTalentData.Copy(RareTalentData.Draw())
        nameLabel:SetText("你获得了：" .. current.name)
        rarityLabel:SetText(current.rarity)
        descriptionLabel:SetText(current.description)
        effectLabel:SetText(current.effect)
        introArea:SetVisible(false)
        resultArea:SetVisible(true)
        RefreshButtons()
        if onChange then onChange(RareTalentData.Copy(current), remaining) end
    end

    local function RequestAdDraw()
        if remaining <= 0 or adPending then return end
        adStatusLabel:SetVisible(false)
        adStatusLabel:SetText("")
        adPending = true
        RefreshButtons()
        -- 激励视频由宿主覆盖播放。先收起游戏弹窗，避免它继续压在
        -- 视频画面上；广告回调后再打开以展示结果或错误提示。
        modal:Close()

        local resolved = false
        local function Complete(success, message)
            if resolved then return end
            resolved = true
            adPending = false
            if success then
                ApplyTalentDraw()
            else
                adStatusLabel:SetText(message or "广告暂时无法播放，请稍后重试。")
                adStatusLabel:SetVisible(true)
                RefreshButtons()
            end
            UI.MarkLayoutDirty()
            modal:Open()
        end

        if requestRewardAd then
            requestRewardAd(Complete)
        else
            Complete(false, "当前环境暂不支持广告，请在 TapTap 真机环境中重试。")
        end
    end

    entryButton = UI.Button {
        height = 30,
        maxWidth = 210,
        paddingHorizontal = 10,
        fontSize = 9,
        backgroundColor = Theme.accentSoft,
        hoverBackgroundColor = Theme.surfaceRaised,
        pressedBackgroundColor = Theme.surfaceMuted,
        textColor = Theme.text,
        borderWidth = 1,
        borderColor = Theme.accentDark,
        borderRadius = 0,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "center",
        gap = 5,
        children = {
            PixelIcon.Build(PixelIcon.Paths.rareTalent, 16),
            entryLabel,
        },
        onClick = function() modal:Open() end,
    }

    introArea = UI.Panel {
        width = "100%", gap = 8,
        children = {
            Label("从 12 种稀有天赋中随机获得 1 种。", { fontSize = 12 }),
            Label("每次抽取需要完整观看一次激励广告。", {
                fontSize = 10, fontColor = Theme.info, whiteSpace = "normal",
            }),
            Label("同时只能拥有一种。再次抽取会立即替换当前天赋。", {
                fontSize = 10, fontColor = Theme.muted, whiteSpace = "normal",
            }),
        },
    }
    resultArea = UI.Panel {
        width = "100%", gap = 8, visible = false,
        children = {
            rarityLabel, nameLabel, descriptionLabel,
            UI.Panel {
                width = "100%", padding = 10,
                backgroundColor = Theme.surfaceRaised,
                borderLeftWidth = 3, borderLeftColor = Theme.accentDark,
                children = { effectLabel },
            },
        },
    }

    drawButton = UI.Button {
        text = "观看广告抽取（剩余 10 次）",
        width = "100%",
        minHeight = 38,
        fontSize = 11,
        backgroundColor = Theme.header,
        hoverBackgroundColor = Theme.headerSecondary,
        textColor = Theme.textOnDark,
        borderWidth = 1,
        borderColor = Theme.accent,
        borderRadius = 0,
        onClick = RequestAdDraw,
    }

    modal = UI.Modal {
        title = "稀有天赋",
        size = "md",
        isOpen = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        borderRadius = 0,
        contentPadding = { 18, 20, 16, 20 },
        contentGap = 12,
        children = { introArea, resultArea, remainingLabel, adStatusLabel, drawButton },
    }
    modal:SetFooter(UI.Panel {
        width = "100%", alignItems = "flex-end",
        children = {
            UI.Button {
                text = "保留并关闭", width = 108, height = 34, fontSize = 10,
                backgroundColor = Theme.surface, textColor = Theme.text,
                borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
                onClick = function() modal:Close() end,
            },
        },
    })
    RefreshButtons()

    return entryButton, modal
end

return RareTalentEntry
