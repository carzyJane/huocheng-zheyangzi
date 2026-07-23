local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local EconomyData = require("data.EconomyData")
local EconomySystem = require("simulation.EconomySystem")

local EconomyPanel = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function ActionButton(text, enabled, onClick)
    return UI.Button {
        text = text,
        width = "100%",
        minHeight = 32,
        fontSize = 9,
        backgroundColor = enabled and Theme.header or Theme.surfaceMuted,
        hoverBackgroundColor = enabled and Theme.headerSecondary or Theme.surfaceMuted,
        pressedBackgroundColor = enabled and Theme.headerSecondary or Theme.surfaceMuted,
        textColor = enabled and Theme.textOnDark or Theme.disabled,
        borderWidth = 1,
        borderColor = enabled and Theme.lineStrong or Theme.line,
        borderRadius = 0,
        disabled = not enabled,
        onClick = enabled and onClick or nil,
    }
end

local function ProductCard(item, price, buttonText, enabled, onClick)
    return UI.Panel {
        width = "100%",
        paddingHorizontal = 10,
        paddingVertical = 9,
        gap = 5,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        borderRadius = 0,
        backgroundColor = Theme.surface,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 8,
                children = {
                    Label(item.name, { flexGrow = 1, fontSize = 12, fontWeight = "bold" }),
                    Label(tostring(price), { fontSize = 11, fontColor = Theme.accentDark }),
                },
            },
            Label(item.effectText, { fontSize = 10, fontColor = Theme.lineStrong, whiteSpace = "normal" }),
            Label("“" .. item.description .. "”", {
                fontSize = 9,
                fontColor = Theme.muted,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
            ActionButton(buttonText, enabled, onClick),
        },
    }
end

local function ShopEntryButton(props)
    local centerChildren = {
        Label(props.title, { fontSize = 13, fontWeight = "bold" }),
        Label(props.subtitle, {
            fontSize = 9,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            maxLines = 2,
        }),
    }
    if props.status then
        table.insert(centerChildren, UI.Panel {
            alignSelf = "flex-start",
            paddingHorizontal = 6,
            paddingVertical = 2,
            borderWidth = 1,
            borderColor = Theme.accentDark,
            borderRadius = 2,
            backgroundColor = Theme.accentSoft,
            children = {
                Label(props.status, { fontSize = 8, fontColor = Theme.accentDark }),
            },
        })
    end
    return UI.Button {
        width = "100%",
        minHeight = 66,
        paddingHorizontal = 12,
        paddingVertical = 10,
        flexDirection = "row",
        alignItems = "center",
        gap = 10,
        borderWidth = 1,
        borderColor = Theme.line,
        borderRadius = 4,
        backgroundColor = Theme.surface,
        hoverBackgroundColor = Theme.surfaceRaised,
        pressedBackgroundColor = Theme.backgroundSecondary,
        onClick = props.onClick,
        children = {
            UI.Panel {
                width = 34,
                height = 34,
                flexShrink = 0,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = Theme.header,
                borderRadius = 2,
                children = {
                    Label(props.icon, { fontSize = 15, fontColor = Theme.accent }),
                },
            },
            UI.Panel {
                flexGrow = 1,
                flexShrink = 1,
                minWidth = 0,
                gap = 3,
                children = centerChildren,
            },
            Label("→", { fontSize = 16, fontColor = Theme.lineStrong, flexShrink = 0 }),
        },
    }
end

function EconomyPanel.Build(state, callbacks)
    local ledger = state.currentLedger
    local economy = EconomySystem.Ensure(state)
    local month = EconomySystem.EnsureMonth(state, ledger)
    local monthClosed = ledger.settlement ~= nil or ledger.healthLocationsAutoSettled == true
    local balanceLabels = {}
    local vendingModal = nil
    local storeModal = nil
    local vendingList = UI.Panel { width = "100%", gap = 8 }
    local storeList = UI.Panel { width = "100%", gap = 8 }
    local vendingMessage = Label("每月最多购买一件。买完直接进身体，不进背包。", {
        fontSize = 9, fontColor = Theme.muted, whiteSpace = "normal",
    })
    local storeMessage = Label("商店负责以后少遭一点罪，不负责今天立刻变强。", {
        fontSize = 9, fontColor = Theme.muted, whiteSpace = "normal",
    })
    local activeCategory = "TRAINING"
    local tabRefs = {}

    local function RefreshBalance()
        local text = "余额 " .. tostring(EconomySystem.Balance(state))
        for _, label in ipairs(balanceLabels) do label:SetText(text) end
    end

    local function AddBalanceLabel(props)
        local label = Label("余额 " .. tostring(economy.balance), props)
        table.insert(balanceLabels, label)
        return label
    end

    local function RefreshVending()
        vendingList:ClearChildren()
        local purchased = month.vendingPurchased or monthClosed
        for _, item in ipairs(EconomyData.VendingItems) do
            local price = EconomySystem.VendingPrice(state, item)
            local affordable = EconomySystem.CanAfford(state, price)
            local enabled = not purchased and affordable
            local buttonText = month.vendingPurchased and "本月已购买"
                or (monthClosed and "本月已结束"
                    or (affordable and ("购买　" .. price) or "余额不足"))
            vendingList:AddChild(ProductCard(item, price, buttonText, enabled, function()
                local result = callbacks.onPurchaseVendingItem(item.id)
                vendingMessage:SetText(result and result.message or "机器没有响应。可能也在等发工资。")
                RefreshBalance()
                RefreshVending()
                UI.MarkLayoutDirty()
            end))
        end
    end

    local function RefreshTabs()
        for category, ref in pairs(tabRefs) do
            local active = category == activeCategory
            ref:SetStyle({
                backgroundColor = active and Theme.header or Theme.surface,
                borderColor = active and Theme.lineStrong or Theme.line,
                textColor = active and Theme.textOnDark or Theme.text,
            })
        end
    end

    local function RefreshStore()
        storeList:ClearChildren()
        local stock = EconomySystem.MonthStock(state, ledger, activeCategory)
        if #stock == 0 then
            storeList:AddChild(Label("这个分类本月已经被你买空了。消费主义短暂失败。", {
                fontSize = 10, fontColor = Theme.muted, whiteSpace = "normal",
            }))
        end
        for _, item in ipairs(stock) do
            local affordable = EconomySystem.CanAfford(state, item.price)
            local purchased = EconomySystem.PurchasedThisMonth(state, ledger, item.id)
            local needsAnomaly = item.requiresAnomaly and not next(state.activeAnomalies or {})
            local enabled = not monthClosed and affordable and not purchased and not needsAnomaly
            local buttonText = purchased and "本月已购买"
                or (monthClosed and "本月已结束"
                    or (needsAnomaly and "当前无身体异常"
                        or (affordable and ("购买　" .. item.price) or "余额不足")))
            storeList:AddChild(ProductCard(item, item.price, buttonText, enabled, function()
                local result = callbacks.onPurchaseStoreItem(item.id)
                storeMessage:SetText(result and result.message or "商店没有响应。")
                RefreshBalance()
                RefreshStore()
                UI.MarkLayoutDirty()
            end))
        end
    end

    local vendingScroll = UI.ScrollView {
        width = "100%",
        height = 360,
        scrollY = true,
        showScrollbar = false,
        children = { vendingList },
    }
    vendingModal = UI.Modal {
        title = "自动贩卖机",
        size = "md",
        isOpen = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        borderRadius = 0,
        contentPadding = { 16, 18, 14, 18 },
        contentGap = 9,
        onClose = function() callbacks.onRefresh() end,
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                children = {
                    Label("今天怎么办", { flexGrow = 1, fontSize = 12, fontColor = Theme.info }),
                    AddBalanceLabel({ fontSize = 11, fontColor = Theme.accentDark }),
                },
            },
            vendingMessage,
            vendingScroll,
        },
    }

    local tabRow = UI.Panel { width = "100%", flexDirection = "row", gap = 6 }
    for _, category in ipairs({ "TRAINING", "MAINTENANCE" }) do
        local button = UI.Button {
            text = category == "TRAINING" and "训练装备" or "身体维护",
            flexGrow = 1,
            height = 34,
            fontSize = 10,
            borderWidth = 1,
            borderRadius = 0,
            onClick = function()
                activeCategory = category
                RefreshTabs()
                RefreshStore()
            end,
        }
        tabRefs[category] = button
        tabRow:AddChild(button)
    end
    local storeScroll = UI.ScrollView {
        width = "100%",
        height = 330,
        scrollY = true,
        showScrollbar = false,
        children = { storeList },
    }
    storeModal = UI.Modal {
        title = "身体自救商店",
        size = "md",
        isOpen = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        borderRadius = 0,
        contentPadding = { 16, 18, 14, 18 },
        contentGap = 9,
        onClose = function() callbacks.onRefresh() end,
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                children = {
                    Label("以后可能少遭一点罪", { flexGrow = 1, fontSize = 12, fontColor = Theme.info }),
                    AddBalanceLabel({ fontSize = 11, fontColor = Theme.accentDark }),
                },
            },
            storeMessage,
            tabRow,
            storeScroll,
        },
    }

    local entryChildren = {
        UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            children = {
                Label("消费入口", { fontSize = 15, fontWeight = "bold" }),
                Label("今天怎么办 / 以后少遭一点罪", {
                    flexGrow = 1, fontSize = 8, fontColor = Theme.disabled, textAlign = "center",
                }),
                AddBalanceLabel({ fontSize = 10, fontColor = Theme.accentDark }),
            },
        },
        ShopEntryButton {
            icon = "▣",
            title = "自动贩卖机",
            subtitle = "便宜、即时、本次生效",
            status = month.vendingPurchased and "已购买" or nil,
            onClick = function()
                RefreshVending()
                vendingModal:Open()
            end,
        },
        ShopEntryButton {
            icon = "◇",
            title = "身体自救商店",
            subtitle = "装备、恢复与长期增益",
            onClick = function()
                RefreshTabs()
                RefreshStore()
                storeModal:Open()
            end,
        },
    }
    if EconomySystem.Owns(state, "ancestral_massage_gun") then
        local used = month.massageGunUsed or monthClosed
        local equipmentMessage = Label("", { fontSize = 9, fontColor = Theme.muted })
        local massageButton = nil
        massageButton = ActionButton(
            used and "祖传筋膜枪 · 本月已使用" or "使用祖传筋膜枪　压力 -5",
            not used,
            function()
                local result = callbacks.onUseMassageGun()
                equipmentMessage:SetText(result and result.message or "筋膜枪拒绝开机。")
                if result and result.ok then
                    massageButton:SetDisabled(true)
                    massageButton:SetText("祖传筋膜枪 · 本月已使用")
                    massageButton:SetStyle({
                        backgroundColor = Theme.surfaceMuted,
                        textColor = Theme.disabled,
                        borderColor = Theme.line,
                    })
                end
            end
        )
        table.insert(entryChildren, massageButton)
        table.insert(entryChildren, equipmentMessage)
    end

    RefreshTabs()
    RefreshVending()
    RefreshStore()

    local entryPanel = UI.Panel {
        width = "100%",
        marginTop = 7,
        gap = 8,
        backgroundColor = Theme.background,
        children = entryChildren,
    }
    local overlay = UI.Panel {
        position = "absolute",
        left = 0, right = 0, top = 0, bottom = 0,
        pointerEvents = "box-none",
        children = { vendingModal, storeModal },
    }
    local actions = {
        openVending = function()
            RefreshVending()
            vendingModal:Open()
        end,
        openStore = function()
            RefreshTabs()
            RefreshStore()
            storeModal:Open()
        end,
    }
    return entryPanel, overlay, actions
end

return EconomyPanel
