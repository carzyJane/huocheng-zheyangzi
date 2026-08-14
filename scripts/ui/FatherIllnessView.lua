local DebtData = require("data.DebtData")
local EconomySystem = require("simulation.EconomySystem")
local FatherIllnessService = require("simulation.FatherIllnessService")
local ForcedDecisionPage = require("ui.ForcedDecisionPage")
local PixelIcon = require("ui.PixelIcon")

local FatherIllnessView = {}

local function FormatMoney(value)
    local digits = tostring(math.max(0, math.floor(value or 0)))
    local formatted = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if formatted:sub(1, 1) == "," then formatted = formatted:sub(2) end
    return "¥" .. formatted
end

local function LoanAmounts(definition)
    local interest = math.floor(definition.principal * definition.interestRate + 0.5)
    return interest, definition.principal + interest
end

local function BuildInitialEvent(state, callbacks)
    local illness = FatherIllnessService.Ensure(state)
    local cost = FatherIllnessService.TreatmentCost
    local balance = EconomySystem.Balance(state)
    local canPayCash = balance >= cost
    local medicalInterest, medicalTotal = LoanAmounts(DebtData.FatherMedicalLoan)
    local paymentId = canPayCash and "pay_cash"
        or illness.loanEligibilityUnlocked and "use_medical_loan"
        or "watch_loan_ad"
    local paymentDescription = canPayCash
        and "使用当前现金支付本次治疗费。"
        or illness.loanEligibilityUnlocked
            and "当前现金不足，已获得低息医疗借款资格。"
            or "钱不够。完整观看广告后，将自动借款并完成治疗。"
    local paymentSummary = canPayCash
        and string.format("治疗费 %s　当前现金 %s",
            FormatMoney(cost), FormatMoney(balance))
        or string.format(
            "借款利率 2%%　本金 %s　利息 %s　总债务 %s\n借款直接支付治疗费，不会进入钱包。",
            FormatMoney(cost), FormatMoney(medicalInterest), FormatMoney(medicalTotal))
    local paymentHint = canPayCash
        and "确认后现金直接扣除，父亲本次疾病得到治疗。"
        or illness.loanEligibilityUnlocked
            and "确认后借款直接用于治疗，并记录一笔低息医疗债务。"
            or "完整观看广告成功后会直接建立医疗债务并支付治疗费，不需要再次点击。"
    local paymentConfirm = canPayCash and "确认支付治疗费"
        or illness.loanEligibilityUnlocked and "确认借款治疗"
        or "看广告并借款治疗"
    local options = {{
        id = paymentId,
        title = "支付治疗费",
        description = paymentDescription,
        resultSummary = paymentSummary,
        confirmHint = paymentHint,
        confirmText = paymentConfirm,
        icon = PixelIcon.Paths.liveStatus,
        accent = "orange",
    }}
    table.insert(options, {
        id = "defer_treatment",
        title = "暂时不治疗",
        description = "本次不支付治疗费。",
        resultSummary = "这项决定会被记录。",
        confirmHint = "确认后本次事件结束。",
        confirmText = "确认暂时不治疗",
        icon = PixelIcon.Paths.warning,
    })

    local statusLine = illness.adMessage and ("\n\n" .. illness.adMessage) or ""
    return ForcedDecisionPage.Build {
        event = {
            id = "FATHER_ILLNESS_EVENT",
            category = "MAJOR_LIFE_EVENT",
            title = "父亲生病",
            description = string.format(
                "手机突然响了，是母亲。\n\n"
                    .. "母亲：“你爸最近一直不舒服，今天去医院检查了。”\n\n"
                    .. "她停了一会儿。\n\n"
                    .. "母亲：“医生说不能再拖，要尽快治疗。”\n\n"
                    .. "父亲：“没多大事，你忙你的。”\n\n"
                    .. "你看了一眼账户余额。\n\n"
                    .. "需要治疗费：%s%s",
                FormatMoney(cost), statusLine),
            image = PixelIcon.Paths.fatherIllnessEvent,
            warningText = "这是一项必须处理的重大人生事件。",
            options = options,
        },
        onConfirm = function(optionId)
            if optionId == "pay_cash" then callbacks.onPayFatherTreatment()
            elseif optionId == "watch_loan_ad" then callbacks.onWatchFatherMedicalLoanAd()
            elseif optionId == "use_medical_loan" then callbacks.onUseFatherMedicalLoan()
            elseif optionId == "defer_treatment" then callbacks.onDeferFatherTreatment() end
        end,
    }
end

local function BuildDeathEvent(callbacks)
    return ForcedDecisionPage.Build {
        event = {
            id = "FATHER_DEATH_EVENT",
            category = "MAJOR_LIFE_EVENT",
            title = "父亲去世",
            description = "母亲：“你爸走了。”",
            image = PixelIcon.Paths.warning,
            warningText = "这项通知必须确认后才能继续。",
            options = {{
                id = "acknowledge_father_death",
                title = "确认消息",
                description = "这条消息会写进人生记录。",
                resultSummary = "之后的一段时间里，有些小时候的细节会反复回来。",
                confirmHint = "确认后继续生活。",
                confirmText = "确认消息",
                icon = PixelIcon.Paths.warning,
                accent = "orange",
            }},
        },
        onConfirm = function() callbacks.onAcknowledgeFatherDeath() end,
    }
end

function FatherIllnessView.Build(state, callbacks)
    if state.phase == "FATHER_ILLNESS_EVENT" then return BuildInitialEvent(state, callbacks) end
    if state.phase == "FATHER_DEATH_EVENT" then return BuildDeathEvent(callbacks) end
    return nil
end

return FatherIllnessView
