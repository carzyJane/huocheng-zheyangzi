local ForcedDecisionPage = require("ui.ForcedDecisionPage")
local FatherIllnessService = require("simulation.FatherIllnessService")
local EconomySystem = require("simulation.EconomySystem")
local PixelIcon = require("ui.PixelIcon")

local FatherIllnessView = {}

local function FormatMoney(value)
    local digits = tostring(math.max(0, math.floor(value or 0)))
    local formatted = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if formatted:sub(1, 1) == "," then formatted = formatted:sub(2) end
    return "¥" .. formatted
end

local function BuildInitialEvent(state, callbacks)
    local illness = FatherIllnessService.Ensure(state)
    local cost = FatherIllnessService.TreatmentCost
    local balance = EconomySystem.Balance(state)
    local canPayCash = balance >= cost
    local options = {
        {
            id = "pay_cash",
            title = "支付治疗费",
            description = canPayCash
                and "使用当前现金支付本次治疗费。"
                or "当前现金不足，不能透支支付。",
            resultSummary = string.format(
                "治疗费 %s　当前现金 %s", FormatMoney(cost), FormatMoney(balance)
            ),
            confirmHint = "确认后现金直接扣除，父亲本次疾病得到治疗。",
            confirmText = "确认支付治疗费",
            icon = PixelIcon.Paths.liveStatus,
            accent = canPayCash and "orange" or "default",
            disabled = not canPayCash,
        },
    }
    if illness.loanEligibilityUnlocked then
        table.insert(options, {
            id = "use_medical_loan",
            title = "使用医疗应急借款支付",
            description = "借款将直接用于本次治疗，不会进入钱包。",
            resultSummary = string.format(
                "新增医疗债务 %s；以后有月收入时自动按比例偿还。",
                FormatMoney(cost)
            ),
            confirmHint = "确认后父亲得到治疗，同时记录一笔真实医疗债务。",
            confirmText = "确认借款治疗",
            icon = PixelIcon.Paths.hierarchy,
            accent = "orange",
        })
    else
        table.insert(options, {
            id = "watch_loan_ad",
            title = "看广告解锁借贷",
            description = "完整观看一次广告，获得本次医疗应急借款资格。",
            resultSummary = "广告不会赠送现金，也不会让钱包增加 100,000。",
            confirmHint = "广告完成后仍需再次确认是否借款治疗。",
            confirmText = "观看广告",
            icon = PixelIcon.Paths.hierarchy,
        })
    end
    table.insert(options, {
        id = "defer_treatment",
        title = "暂时不治疗",
        description = "本次不支付治疗费。",
        resultSummary = "这件事会被记录；六个月后将收到父亲住院通知。",
        confirmHint = "确认后本次事件结束，并进入六个月等待状态。",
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
                FormatMoney(cost), statusLine
            ),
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

local function BuildHospitalizationEvent(callbacks)
    return ForcedDecisionPage.Build {
        event = {
            id = "FATHER_HOSPITALIZATION_EVENT",
            category = "MAJOR_LIFE_EVENT",
            title = "父亲住院",
            description = "母亲：\n“你爸住院了。”",
            image = PixelIcon.Paths.warning,
            warningText = "这项通知必须确认后才能继续。",
            options = {{
                id = "acknowledge_hospitalization",
                title = "确认通知",
                description = "父亲已经住院。",
                resultSummary = "本阶段只记录住院状态，不追加费用或其他后果。",
                confirmHint = "确认后写入父亲住院状态。",
                confirmText = "确认父亲住院",
                icon = PixelIcon.Paths.warning,
                accent = "orange",
            }},
        },
        onConfirm = function() callbacks.onAcknowledgeFatherHospitalization() end,
    }
end

function FatherIllnessView.Build(state, callbacks)
    if state.phase == "FATHER_ILLNESS_EVENT" then
        return BuildInitialEvent(state, callbacks)
    elseif state.phase == "FATHER_HOSPITALIZATION_EVENT" then
        return BuildHospitalizationEvent(callbacks)
    end
    return nil
end

return FatherIllnessView
