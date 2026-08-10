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
    local options = {{
        id = "pay_cash",
        title = "支付治疗费",
        description = canPayCash and "使用当前现金支付本次治疗费。"
            or "当前现金不足，不能透支支付。",
        resultSummary = string.format("治疗费 %s　当前现金 %s",
            FormatMoney(cost), FormatMoney(balance)),
        confirmHint = "确认后现金直接扣除，父亲本次疾病得到治疗。",
        confirmText = "确认支付治疗费",
        icon = PixelIcon.Paths.liveStatus,
        accent = canPayCash and "orange" or "default",
        disabled = not canPayCash,
    }}
    if illness.loanEligibilityUnlocked then
        table.insert(options, {
            id = "use_medical_loan",
            title = "使用低息医疗借款支付",
            description = "借款将直接用于本次治疗，不会进入钱包。",
            resultSummary = string.format(
                "利率 2%%；本金 %s　利息 %s　总债务 %s。",
                FormatMoney(cost), FormatMoney(medicalInterest), FormatMoney(medicalTotal)),
            confirmHint = "确认后父亲得到治疗，同时记录一笔低息医疗债务。",
            confirmText = "确认借款治疗",
            icon = PixelIcon.Paths.hierarchy,
            accent = "orange",
        })
    else
        table.insert(options, {
            id = "watch_loan_ad",
            title = "看广告解锁低息借贷",
            description = "完整观看一次广告，获得本次低息医疗借款资格。",
            resultSummary = string.format(
                "利率 2%%；总债务 %s。广告不会向钱包发钱。", FormatMoney(medicalTotal)),
            confirmHint = "广告完成后仍需再次确认是否借款治疗。",
            confirmText = "观看广告",
            icon = PixelIcon.Paths.hierarchy,
        })
    end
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
                "父亲：\n“医生说要尽快治。”\n\n需要治疗费：%s%s",
                FormatMoney(cost), statusLine),
            image = PixelIcon.Paths.warning,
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
            description = "母亲：\n“你爸走了。”",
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
