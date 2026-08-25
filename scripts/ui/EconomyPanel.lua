local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local EconomySystem = require("simulation.EconomySystem")
local SpendingComponents = require("ui.SpendingComponents")
local MoneyDisplay = require("ui.MoneyDisplay")
local ActiveBuffSystem = require("simulation.ActiveBuffSystem")

local EconomyPanel = {}

-- 两个消费弹窗共用同一内容高度基准。商店比贩卖机多一行分类 Tab，
-- 因此列表区少 30px，最终弹窗外框高度保持一致。
local SHOP_MODAL_LIST_HEIGHT = 468
local STORE_CATEGORY_ROW_HEIGHT = 30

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

local function ProductCard(item, price, buttonText, enabled, onClick, statusText)
    local children = {
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            gap = 8,
            children = {
                Label(item.name, {
                    flexGrow = 1, minWidth = 0, fontSize = 12,
                    fontWeight = "bold", whiteSpace = "normal",
                    wordBreak = "break-word",
                }),
                MoneyDisplay.Amount(price, {
                    flexShrink = 0, fontSize = 11, iconSize = 15,
                    fontColor = Theme.accentDark,
                }),
            },
        },
        Label(item.effectText, { fontSize = 10, fontColor = Theme.lineStrong, whiteSpace = "normal" }),
        Label("“" .. item.description .. "”", {
            fontSize = 9,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            wordBreak = "break-word",
        }),
    }
    if statusText then
        table.insert(children, Label(statusText, {
            fontSize = 9,
            fontColor = Theme.disabled,
            whiteSpace = "normal",
            wordBreak = "break-word",
        }))
    end
    table.insert(children, ActionButton(buttonText, enabled, onClick))
    return UI.Panel {
        width = "100%",
        paddingHorizontal = 10,
        paddingVertical = 9,
        gap = 5,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        borderRadius = 0,
        backgroundColor = Theme.surface,
        children = children,
    }
end

function EconomyPanel.Build(state, callbacks)
    local ledger = state.currentLedger
    local economy = EconomySystem.Ensure(state)
    local month = EconomySystem.EnsureMonth(state, ledger)
    local monthClosed = ledger.settlement ~= nil or ledger.healthLocationsAutoSettled == true
    local balanceLabels = {}
    local spendingEntryRefs = {}
    local vendingModal = nil
    local storeModal = nil
    local modalHost = UI.Panel {
        position = "absolute",
        left = 0, right = 0, top = 0, bottom = 0,
        pointerEvents = "box-none",
    }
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

    local function GymPurchaseRewardHint()
        local rewards = state.gymPartTimeState and state.gymPartTimeState.journalRewards or {}
        local active = rewards.gym_old_hand == true
        return Label(active
            and "（健身房老油条生效 · 购入价格 -15%）"
            or "（健身房兼职可能有意外收获）", {
            fontSize = 8,
            fontColor = active and Theme.accentDark or Theme.muted,
            whiteSpace = "nowrap",
            textAlign = "right",
        })
    end

    local function RefreshBalance()
        local balance = EconomySystem.Balance(state)
        for _, label in ipairs(balanceLabels) do MoneyDisplay.SetValue(label, balance) end
    end

    local function AddBalanceLabel(props)
        props = props or {}
        props.iconSize = props.iconSize or 14
        local label = MoneyDisplay.Balance(economy.balance, props)
        table.insert(balanceLabels, label)
        return label
    end

    local function BalanceWithGymPurchaseHint()
        return UI.Panel {
            flexShrink = 0,
            alignItems = "flex-end",
            gap = 2,
            children = {
                AddBalanceLabel({ fontSize = 11, fontColor = Theme.accentDark }),
                GymPurchaseRewardHint(),
            },
        }
    end

    local function RefreshVending()
        vendingList:ClearChildren()
        local purchased = month.vendingPurchased or monthClosed
        for _, item in ipairs(EconomySystem.VendingItemsForState(state, ledger)) do
            local price = EconomySystem.VendingPrice(state, item)
            local affordable = EconomySystem.CanAfford(state, price)
            local activeDrug = item.id == "high_purity_mystery_drug"
                and ActiveBuffSystem.GetByCategory(state, "drug") or nil
            local drugBlocked = activeDrug ~= nil
            local useLimitReached = item.id == "high_purity_mystery_drug"
                and (state.enhancementSystem.mysteryDrugUses or 0) >= 2
            local enabled = not purchased and affordable and not drugBlocked
                and not useLimitReached
            local buttonText = month.vendingPurchased and "本月已购买"
                or (monthClosed and "本月已结束"
                    or (drugBlocked and "当前已有药物作用"
                        or (useLimitReached and "本局已使用两次"
                            or (affordable and "购买" or "活钱不足"))))
            local statusText = drugBlocked and string.format(
                "当前已有药物作用\n剩余：%d 个月\n暂不可再次使用",
                activeDrug.remainingMonths or 0
            ) or nil
            vendingList:AddChild(ProductCard(item, price, buttonText, enabled, function()
                local result = callbacks.onPurchaseVendingItem(item.id)
                vendingMessage:SetText(result and result.message or "机器没有响应。可能也在等活钱到账。")
                if result and result.ok
                    and spendingEntryRefs["tutorial-spending-vending"] then
                    spendingEntryRefs["tutorial-spending-vending"]:SetEntryStatus("已购买")
                end
                RefreshBalance()
                RefreshVending()
                UI.MarkLayoutDirty()
                if result and result.ok and callbacks.onPrepareAutomaticMoneyGuide
                    and callbacks.onPrepareAutomaticMoneyGuide() then
                    vendingModal:Close()
                end
            end, statusText))
        end
    end

    local function HighPurityDrugStocked()
        for _, item in ipairs(EconomySystem.VendingItemsForState(state, ledger)) do
            if item.id == "high_purity_mystery_drug" then return true end
        end
        return false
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
            local price = EconomySystem.StorePrice(state, item)
            local affordable = EconomySystem.CanAfford(state, price)
            local purchaseStatus = EconomySystem.StorePurchaseStatus(state, ledger, item)
            local purchased = purchaseStatus.limitReached
            local requirementMet, requirementText = EconomySystem.StoreRequirementStatus(
                state, item
            )
            local enabled = not monthClosed and affordable and not purchased and requirementMet
            local showsPurchaseProgress = item.repeatable == true
                and item.holdCharges ~= true and purchaseStatus.limit > 1
            local buttonText = ""
            if purchaseStatus.owned then
                buttonText = "已拥有"
            elseif showsPurchaseProgress then
                buttonText = string.format(
                    "已购买 %d/%d 次", purchaseStatus.count, purchaseStatus.limit
                )
            elseif purchased and item.holdCharges then
                buttonText = string.format(
                    "已持有 %d/%d", purchaseStatus.charges, purchaseStatus.limit
                )
            elseif purchased then
                buttonText = string.format(
                    "本月已购买 %d/%d", purchaseStatus.count, purchaseStatus.limit
                )
            elseif monthClosed then
                buttonText = "本月已结束"
            elseif not requirementMet then
                buttonText = requirementText
            elseif affordable then
                buttonText = item.buttonText or "购买"
            else
                buttonText = "活钱不足"
            end
            local statusText = item.holdCharges and string.format(
                "当前持有：%d / %d", purchaseStatus.charges, purchaseStatus.limit
            ) or (showsPurchaseProgress and (monthClosed and "本月已结束"
                or (not requirementMet and requirementText
                    or (not affordable and "活钱不足" or nil))) or nil)
            storeList:AddChild(ProductCard(item, price, buttonText, enabled, function()
                local result = callbacks.onPurchaseStoreItem(item.id)
                storeMessage:SetText(result and result.message or "商店没有响应。")
                RefreshBalance()
                RefreshStore()
                UI.MarkLayoutDirty()
                if result and result.ok and callbacks.onPrepareAutomaticMoneyGuide
                    and callbacks.onPrepareAutomaticMoneyGuide() then
                    storeModal:Close()
                end
            end, statusText))
        end
    end

    local function EnsureVendingModal()
        if vendingModal then return vendingModal end
        local activeDrug = ActiveBuffSystem.GetByCategory(state, "drug")
        if activeDrug and HighPurityDrugStocked() then
            vendingMessage:SetText("太屌利了。你身体里已经有人上班了，别再塞一个。")
        end
        local vendingScroll = UI.ScrollView {
            width = "100%", height = SHOP_MODAL_LIST_HEIGHT, scrollY = true,
            showScrollbar = false, children = { vendingList },
        }
        vendingModal = UI.Modal {
            title = "自动贩卖机", size = "md", isOpen = false,
            closeOnOverlay = true, closeOnEscape = true, showCloseButton = true,
            borderRadius = 0, contentPadding = { 16, 18, 14, 18 }, contentGap = 9,
            children = {
                UI.Panel {
                    width = "100%", flexDirection = "row", alignItems = "center",
                    children = {
                        Label("今天怎么办", { flexGrow = 1, fontSize = 12, fontColor = Theme.info }),
                        BalanceWithGymPurchaseHint(),
                    },
                },
                vendingMessage,
                vendingScroll,
            },
        }
        modalHost:AddChild(vendingModal)
        UI.MarkLayoutDirty()
        return vendingModal
    end

    local function EnsureStoreModal()
        if storeModal then return storeModal end
        local tabRow = UI.Panel { width = "100%", flexDirection = "row", gap = 6 }
        for _, category in ipairs({ "TRAINING", "MAINTENANCE" }) do
            local selectedCategory = category
            local button = UI.Button {
                text = selectedCategory == "TRAINING" and "训练装备" or "身体维护",
                flexGrow = 1, height = 34, fontSize = 10,
                borderWidth = 1, borderRadius = 0,
                onClick = function()
                    activeCategory = selectedCategory
                    RefreshTabs()
                    RefreshStore()
                end,
            }
            tabRefs[selectedCategory] = button
            tabRow:AddChild(button)
        end
        local storeScroll = UI.ScrollView {
            width = "100%",
            height = SHOP_MODAL_LIST_HEIGHT - STORE_CATEGORY_ROW_HEIGHT,
            scrollY = true,
            showScrollbar = false, children = { storeList },
        }
        storeModal = UI.Modal {
            title = "身体自救商店", size = "md", isOpen = false,
            closeOnOverlay = true, closeOnEscape = true, showCloseButton = true,
            borderRadius = 0, contentPadding = { 16, 18, 14, 18 }, contentGap = 9,
            children = {
                UI.Panel {
                    width = "100%", flexDirection = "row", alignItems = "center",
                    children = {
                        Label("以后可能少遭一点罪", { flexGrow = 1, fontSize = 12, fontColor = Theme.info }),
                        BalanceWithGymPurchaseHint(),
                    },
                },
                storeMessage,
                tabRow,
                storeScroll,
            },
        }
        modalHost:AddChild(storeModal)
        UI.MarkLayoutDirty()
        return storeModal
    end

    local balance = EconomySystem.Balance(state)
    local vendingAffordable = false
    for _, item in ipairs(EconomySystem.VendingItemsForState(state, ledger)) do
        if EconomySystem.VendingPrice(state, item) <= balance then
            vendingAffordable = true
            break
        end
    end
    local storeAffordable = false
    for _, category in ipairs({ "TRAINING", "MAINTENANCE" }) do
        for _, item in ipairs(EconomySystem.MonthStock(state, ledger, category)) do
            if EconomySystem.StorePrice(state, item) <= balance then
                storeAffordable = true
                break
            end
        end
        if storeAffordable then break end
    end
    local vendingStatus = month.vendingPurchased and "已购买"
        or (not vendingAffordable and "活钱不足" or nil)
    local storeStatus = not storeAffordable and "活钱不足" or nil
    local spendingEntries = {
        {
            id = "tutorial-spending-vending",
            iconPath = "image/ui/shop-entries/vending-machine.png",
            title = "自动贩卖机",
            subtitle = "每月限购 1 件 · 即时生效 · 藏有彩蛋",
            status = vendingStatus,
            statusColor = vendingStatus == "活钱不足" and Theme.disabled or nil,
            statusBackground = vendingStatus == "活钱不足" and Theme.surfaceMuted or nil,
            onClick = function()
                EnsureVendingModal()
                RefreshVending()
                local activeDrug = ActiveBuffSystem.GetByCategory(state, "drug")
                if activeDrug and HighPurityDrugStocked() then
                    vendingMessage:SetText(
                        "太屌利了。你身体里已经有人上班了，别再塞一个。"
                    )
                end
                vendingModal:Open()
            end,
        },
        {
            id = "tutorial-spending-self-help",
            iconPath = "image/ui/shop-entries/body-self-help.png",
            title = "身体自救商店",
            subtitle = "可买多件 · 单品各有限制 · 藏有彩蛋",
            status = storeStatus,
            statusColor = storeStatus and Theme.disabled or nil,
            statusBackground = storeStatus and Theme.surfaceMuted or nil,
            onClick = function()
                EnsureStoreModal()
                RefreshTabs()
                RefreshStore()
                storeModal:Open()
            end,
        },
    }
    local extraChildren = {}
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
        table.insert(extraChildren, massageButton)
        table.insert(extraChildren, equipmentMessage)
    end
    if EconomySystem.Owns(state, "foam_roller") then
        local used = month.foamRollerUsed or monthClosed
        local equipmentMessage = Label("", { fontSize = 9, fontColor = Theme.muted })
        local foamRollerButton = nil
        foamRollerButton = ActionButton(
            used and "泡沫轴 · 本月已使用" or "使用泡沫轴　压力 -3",
            not used,
            function()
                local result = callbacks.onUseFoamRoller()
                equipmentMessage:SetText(result and result.message or "泡沫轴滚去了别处。")
                if result and result.ok then
                    foamRollerButton:SetDisabled(true)
                    foamRollerButton:SetText("泡沫轴 · 本月已使用")
                    foamRollerButton:SetStyle({
                        backgroundColor = Theme.surfaceMuted,
                        textColor = Theme.disabled,
                        borderColor = Theme.line,
                    })
                end
            end
        )
        table.insert(extraChildren, foamRollerButton)
        table.insert(extraChildren, equipmentMessage)
    end

    -- Product cards are intentionally populated only when a shop is opened.
    -- Building both hidden inventories on every main-page render caused a large
    -- invisible widget tree to be laid out and updated every frame.

    local entryPanel = SpendingComponents.SpendingSection {
        balanceLabel = AddBalanceLabel({ fontSize = 10, fontColor = Theme.accentDark }),
        entries = spendingEntries,
        entryRefs = spendingEntryRefs,
        extraChildren = extraChildren,
    }
    local overlay = modalHost
    local actions = {
        openVending = function()
            EnsureVendingModal()
            RefreshVending()
            vendingModal:Open()
        end,
        openStore = function()
            EnsureStoreModal()
            RefreshTabs()
            RefreshStore()
            storeModal:Open()
        end,
    }
    return entryPanel, overlay, actions
end

return EconomyPanel
