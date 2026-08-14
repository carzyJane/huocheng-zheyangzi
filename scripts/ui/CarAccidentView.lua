local UI = require("urhox-libs/UI")
local CarAccidentData = require("data.CarAccidentData")
local CarAccidentService = require("simulation.CarAccidentService")
local DebtData = require("data.DebtData")
local EconomySystem = require("simulation.EconomySystem")
local ForcedDecisionPage = require("ui.ForcedDecisionPage")
local PixelIcon = require("ui.PixelIcon")

local View = {}

local function Money(value)
    local s = tostring(math.max(0, math.floor(value or 0))):reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if s:sub(1, 1) == "," then s = s:sub(2) end
    return "¥" .. s
end

local function CostText(state, base)
    local actual = CarAccidentService.ActualCost(state, base)
    local reduction = base - actual
    return string.format("治疗费用 %s\n医保减免 -%s\n实际支付 %s",
        Money(base), Money(reduction), Money(actual)), actual
end

local function FundingMode(state, purpose, cost, cashId)
    local a = CarAccidentService.Ensure(state)
    local balance = EconomySystem.Balance(state)
    if balance >= cost then
        return cashId, "使用当前现金支付。", nil,
            "确认后直接扣除现金。", nil
    end
    local interest = math.floor(cost * DebtData.CarAccidentMedicalLoan.interestRate + 0.5)
    if a.loanEligibility[purpose] then
        return "loan_" .. purpose,
            "当前现金不足，已获得医疗应急借款资格。",
            string.format("借款利率 2%%\n本金 %s　利息 %s　总债务 %s",
                Money(cost), Money(interest), Money(cost + interest)),
            "借款直接支付医疗费用，不会进入钱包。",
            "确认借款支付"
    end
    return "ad_" .. purpose,
        "当前现金不足。完整观看广告后，将自动借款并完成本次医疗处理。",
        string.format("借款利率 2%%\n本金 %s　利息 %s　总债务 %s",
            Money(cost), Money(interest), Money(cost + interest)),
        "完整观看广告成功后会直接建立医疗债务并支付医疗费，不会向钱包发钱，也不需要再次点击。",
        "看广告并借款处理"
end

local function Initial(state, callbacks)
    local a = CarAccidentService.Ensure(state)
    local options = {}
    for _, id in ipairs({ "surgery", "conservative" }) do
        local def = CarAccidentData.Treatments[id]
        local summary, actual = CostText(state, def.cost)
        local optionId, fundingText, loanText, fundingHint, fundingConfirm = FundingMode(
            state, "treatment_" .. id, actual, "pay_" .. id
        )
        local dialogue = id == "conservative"
            and "医生：“也可以保守治疗。”\n你：“区别呢？”\n医生：“便宜。”\n你：“医学上的区别。”\n医生：“刚才那个也是医学区别。”\n\n"
            or ""
        local healthResult = id == "surgery"
            and "健康 -20，健康上限永久 -5，术后恢复 2 个月。"
            or "健康 -25，健康上限永久 -15，获得永久旧伤。"
        local paymentHint = fundingText .. "\n" .. summary
        if loanText then paymentHint = paymentHint .. "\n" .. loanText end
        paymentHint = paymentHint .. "\n" .. fundingHint
        table.insert(options, {
            id = optionId, title = def.title,
            description = dialogue ~= "" and dialogue or "接受手术治疗，之后进入术后恢复。",
            resultSummary = healthResult,
            confirmHint = paymentHint,
            confirmText = fundingConfirm or ("确认" .. def.title),
            icon = PixelIcon.Paths.health, accent = id == "surgery" and "orange" or "default",
        })
    end
    table.insert(options, {
        id = "no_money", title = "我没钱", description = "不治疗，也不借款。",
        resultSummary = "不扣钱；健康上限永久 -30；获得【严重腿伤】。",
        confirmHint = "医生：“你确定不治疗？”\n你：“余额比较确定。”",
        confirmText = "确认不治疗", icon = PixelIcon.Paths.warning, accent = "orange",
    })
    local uninsuredReason = ({
        unemployed = "【因为失业，没有员工医保理赔】",
        family_caregiver = "【因为是全职照护者，没有员工医保理赔】",
        freelancer = "【因为是自由职业者，没有员工医保理赔】",
    })[a.insuranceReason] or "【没有员工医保理赔】"
    local insurance = a.hadInsurance and "【员工在职医保】\n本次治疗费用减免 60%。"
        or (uninsuredReason
            .. "\n本次治疗费用不减免。\n医生：“系统里显示你是灵活的。”\n你：“哪里灵活？”\n医生：“付款方式。”")
    local status = a.adMessage and ("\n\n" .. a.adMessage) or ""
    return ForcedDecisionPage.Build {
        event = {
            id = "CAR_ACCIDENT_INITIAL", category = "MAJOR_LIFE_EVENT",
            title = "那辆车没有刹住",
            description = "司机：“我也没想到它真不刹。”\n医生：“腿伤得比较重。”\n" .. insurance .. status,
            image = PixelIcon.Paths.carAccidentEvent,
            warningText = "这是一项必须处理的重大人生事件。",
            options = options,
        },
        onConfirm = function(id)
            if id == "pay_surgery" then callbacks.onCarAccidentPayTreatment("surgery")
            elseif id == "pay_conservative" then callbacks.onCarAccidentPayTreatment("conservative")
            elseif id == "no_money" then callbacks.onCarAccidentNoMoney()
            elseif id:sub(1, 3) == "ad_" then callbacks.onCarAccidentWatchLoanAd(id:sub(4))
            elseif id:sub(1, 5) == "loan_" then callbacks.onCarAccidentUseTreatmentLoan(id:sub(16)) end
        end,
    }
end

local function Prosthesis(state, callbacks)
    local accident = CarAccidentService.Ensure(state)
    local options = {}
    for _, kind in ipairs({ "basic", "sport" }) do
        local def = CarAccidentData.Prostheses[kind]
        local optionId, fundingText, loanText, fundingHint, fundingConfirm = FundingMode(
            state, "prosthesis_" .. kind, def.cost, "buy_" .. kind
        )
        local healthResult = string.format("健康上限 +%d，且不超过事故前上限。", def.capGain)
        local paymentHint = "【义肢不纳入员工医保理赔】\n费用不减免。\n"
            .. fundingText .. "\n购买费用 " .. Money(def.cost)
        if loanText then paymentHint = paymentHint .. "\n" .. loanText end
        paymentHint = paymentHint .. "\n" .. fundingHint
        table.insert(options, {
            id = optionId, title = def.title,
            description = (kind == "basic"
                and "恢复部分健康上限；可以正常行走，仍不能跑步。"
                or "恢复更多健康上限；解锁跑步和绝大多数腿部训练。"),
            resultSummary = healthResult,
            confirmHint = paymentHint,
            confirmText = fundingConfirm or "确认购买", icon = PixelIcon.Paths.health,
        })
    end
    local openedFromHospital = accident.prosthesisOfferSource == "hospital"
    table.insert(options, {
        id = "postpone",
        title = openedFromHospital and "暂时离开"
            or "可以在【地点-医院】处安装义肢",
        description = openedFromHospital
            and "本次不安装。之后仍可返回医院处理。"
            or "结束本次提醒。以后可以前往【地点-医院】选择义肢。",
        resultSummary = "不会永久失去义肢购买资格，也不会产生费用。",
        confirmHint = openedFromHospital and "离开不会消耗本月地点处理次数。"
            or "确认后，这条事件提醒不会再次自动弹出。",
        confirmText = openedFromHospital and "暂时离开" or "以后去医院安装",
        icon = PixelIcon.Paths.warning,
    })
    return ForcedDecisionPage.Build {
        event = { id = "CAR_ACCIDENT_PROSTHESIS", category = "MAJOR_LIFE_EVENT",
            title = "你这个还能换",
            description = "医生：“你这个情况，现在有新方案。”\n你：“能治？”\n医生：“能换。”\n你：“？”\n医生：“义肢。”\n【义肢不纳入员工医保理赔】\n本次安装费用不减免。",
            image = PixelIcon.Paths.warning, warningText = "请选择处理方式。", options = options },
        onConfirm = function(id)
            if id == "buy_basic" then callbacks.onCarAccidentInstallProsthesis("basic", false)
            elseif id == "buy_sport" then callbacks.onCarAccidentInstallProsthesis("sport", false)
            elseif id == "postpone" then callbacks.onCarAccidentPostponeProsthesis()
            elseif id:sub(1, 3) == "ad_" then callbacks.onCarAccidentWatchLoanAd(id:sub(4))
            elseif id == "loan_prosthesis_basic" then callbacks.onCarAccidentInstallProsthesis("basic", true)
            elseif id == "loan_prosthesis_sport" then callbacks.onCarAccidentInstallProsthesis("sport", true) end
        end,
    }
end

local FOLLOWUPS = {
    metal_plate = { title = "拆钢板", text = "医生：“恢复得不错。”\n你：“那我可以走了？”\n医生：“可以。”\n……\n医生：“钢板以后也可以拆。”\n你：“多少钱？”\n医生：“你突然走得很快。”", action = "知道了" },
    weather_forecast = { title = "天气预报", text = "你：“腿有点疼。”\n手机：“明日有雨。”\n你：“……”", action = "收下人体气象台" },
    firmware = { title = "您的腿需要更新", text = "手机通知：“您的义肢存在重要固件更新。”\n你：“腿为什么有固件？”\n客服：“为了改善您的行走体验。”\n更新中……\n99%\n你：“……”\n客服：“请勿在更新过程中移动。”\n第二天：“更新完成，修复了一些已知问题。”\n你：“什么问题？”\n客服：“已知问题。”", action = "立即更新" },
    insurance_followup = { title = "理赔回访", text = "客服：“请问此次事故是否影响了您的正常生活？”", choices = { "影响很大", "有一点", "完全没有" } },
}

local function Followup(eventId, callbacks)
    local def = FOLLOWUPS[eventId]
    local options = {}
    for index, label in ipairs(def.choices or { def.action }) do
        table.insert(options, { id = def.choices and ("answer_" .. index) or "confirm",
            title = label, description = eventId == "insurance_followup" and "客服：“好的。”" or "确认这条消息。",
            resultSummary = eventId == "insurance_followup" and "本次回访已完成。" or nil,
            confirmText = "确认", icon = PixelIcon.Paths.warning })
    end
    return ForcedDecisionPage.Build { event = { id = "CAR_ACCIDENT_" .. eventId,
        category = "MAJOR_LIFE_EVENT", title = def.title, description = def.text,
        image = PixelIcon.Paths.warning, warningText = "确认后继续。", options = options },
        onConfirm = function(choice) callbacks.onCarAccidentResolveFollowup(choice) end }
end

local function NaturalWalk(state, callbacks)
    return ForcedDecisionPage.Build { event = { id = "CAR_ACCIDENT_NATURAL_WALK_PRO",
        category = "MAJOR_LIFE_EVENT", title = "自然步态 Pro",
        description = "手机通知：“您的「自然步态 Pro」将在3天后到期。”\n你：“走路还有会员？”\n客服：“基础行走永久免费。”\n你：“那 Pro 是什么？”\n客服：“走得自然。”",
        image = PixelIcon.Paths.warning, warningText = "不续费不会损失任何行动能力。",
        options = {
            { id = "renew", title = "续费　¥199 / 年", description = "获得纪念状态【自然步态 Pro】。", resultSummary = "走路和昨天基本一样。", confirmText = "续费", icon = PixelIcon.Paths.liveStatus, disabled = EconomySystem.Balance(state) < 199 },
            { id = "decline", title = "不续费", description = "不影响走路、训练或正常游戏。", confirmText = "不续费", icon = PixelIcon.Paths.warning },
        } }, onConfirm = callbacks.onCarAccidentResolveFollowup }
end

function View.Build(state, callbacks)
    local eventId = CarAccidentService.Ensure(state).pendingForcedEvent
    if eventId == "initial" then return Initial(state, callbacks) end
    if eventId == "prosthesis_offer" then return Prosthesis(state, callbacks) end
    if eventId == "natural_walk_pro" then return NaturalWalk(state, callbacks) end
    if FOLLOWUPS[eventId] then return Followup(eventId, callbacks) end
    return nil
end

return View
