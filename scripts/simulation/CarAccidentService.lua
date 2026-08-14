local CarAccidentData = require("data.CarAccidentData")
local DebtData = require("data.DebtData")
local DebtSystem = require("simulation.DebtSystem")
local EconomySystem = require("simulation.EconomySystem")
local ActiveBuffSystem = require("simulation.ActiveBuffSystem")
local UnifiedState = require("core.UnifiedState")
local EmployeeMedicalInsuranceService = require("simulation.EmployeeMedicalInsuranceService")
local MajorMedicalEventPolicy = require("simulation.MajorMedicalEventPolicy")

local Service = {}

local function Month(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

local function InsuranceSnapshot(state)
    return EmployeeMedicalInsuranceService.Eligibility(state)
end

function Service.Ensure(state)
    state.carAccidentState = state.carAccidentState or {}
    local accident = state.carAccidentState
    accident.status = accident.status or "not_occurred"
    accident.triggered = accident.triggered == true
    accident.legInjuryType = accident.legInjuryType or "none"
    accident.permanentRecords = accident.permanentRecords or {}
    accident.loanEligibility = accident.loanEligibility or {}
    if accident.pendingForcedEvent == "prosthesis_offer"
        or accident.prosthesisInstalledMonth
        or accident.prosthesisOfferDismissed
        or accident.prosthesisHospitalAvailable then
        accident.prosthesisOfferTriggered = true
    end
    if accident.triggered and not accident.insuranceReason then
        if accident.hadInsurance then
            accident.insuranceReason = "employee"
        elseif accident.careerTypeAtAccident == "family_caregiver" then
            accident.insuranceReason = "family_caregiver"
        elseif accident.careerTypeAtAccident == "freelancer" then
            accident.insuranceReason = "freelancer"
        else
            accident.insuranceReason = "unemployed"
        end
    end
    UnifiedState.Ensure(state)
    DebtSystem.Ensure(state)
    return accident
end

function Service.PendingType(state)
    local pending = Service.Ensure(state).pendingForcedEvent
    return pending and ("CAR_ACCIDENT_" .. pending:upper()) or nil
end

function Service.ApplyPendingPhase(state)
    local phase = Service.PendingType(state)
    if phase then state.phase, state.currentPage = phase, "MONTH" end
    return phase
end

local function Queue(accident, eventId, dueMonth)
    accident.pendingForcedEvent = eventId
    accident.pendingDueMonth = dueMonth
end

function Service.CheckAfterSettlement(state)
    local a, now = Service.Ensure(state), Month(state)
    if not a.triggered and MajorMedicalEventPolicy.CanTriggerCarAccident(state) then
        a.triggered = true
        a.status = "pending_treatment"
        a.accidentMonth = now
        a.careerTypeAtAccident = state.occupation or (state.identity and state.identity.category)
        a.hadInsurance, a.insuranceReason = InsuranceSnapshot(state)
        a.preAccidentMaxHealth = state.liveState.permanentMaxHealth
            or state.liveState.maxHealth or 100
        a.returnPhase = "MONTH_RESULT"
        Queue(a, "initial", now)
        MajorMedicalEventPolicy.MarkTriggered(
            state, "car_accident", CarAccidentData.Treatments.surgery.cost
        )
        return Service.ApplyPendingPhase(state)
    end
    local due = {
        { "metal_plate", a.treatment == "surgery" and (a.accidentMonth + 6), a.metalPlateEventTriggered },
        { "weather_forecast", a.treatment == "conservative" and (a.accidentMonth + 3), a.weatherForecastEventTriggered },
        { "prosthesis_offer", a.treatment == "no_money" and (a.accidentMonth + 2), a.prosthesisOfferTriggered },
        { "firmware", a.prosthesisInstalledMonth and (a.prosthesisInstalledMonth + 6), a.firmwareEventTriggered },
        { "natural_walk_pro", a.legInjuryType == "sport_prosthesis" and a.prosthesisInstalledMonth and (a.prosthesisInstalledMonth + 12), a.naturalWalkProEventTriggered },
        { "insurance_followup", a.hadInsurance and (a.accidentMonth + 4), a.insuranceFollowupTriggered },
    }
    if not a.pendingForcedEvent then
        for _, item in ipairs(due) do
            if item[2] and now >= item[2] and not item[3] then
                if item[1] == "prosthesis_offer" then
                    a.prosthesisOfferTriggered = true
                    a.prosthesisOfferSource = "forced_notice"
                end
                a.returnPhase = "MONTH_RESULT"
                Queue(a, item[1], now)
                return Service.ApplyPendingPhase(state)
            end
        end
    end
    return false
end

function Service.ActualCost(state, baseCost)
    return math.floor(baseCost * (Service.Ensure(state).hadInsurance and 0.4 or 1) + 0.5)
end

local function SetCap(state, newCap)
    state.liveState.permanentMaxHealth = math.max(
        CarAccidentData.MinimumHealthCap,
        math.min(100, newCap)
    )
    UnifiedState.RecalculateHealthCap(
        state, state.currentLedger, "car_accident_permanent_cap"
    )
end

local function Record(a, id)
    a.permanentRecords[id] = true
end

local function Finish(state)
    local a = Service.Ensure(state)
    a.pendingForcedEvent = nil
    a.pendingDueMonth = nil
    a.adMessage = nil
    state.phase = a.returnPhase or "MONTH_RESULT"
    a.returnPhase = nil
end

local function ApplyTreatment(state, treatmentId)
    local a, def = Service.Ensure(state), CarAccidentData.Treatments[treatmentId]
    local live = UnifiedState.Ensure(state)
    UnifiedState.ApplyDelta(state, state.currentLedger, "car_accident:" .. treatmentId,
        "liveState.health", -def.healthLoss)
    SetCap(state, (live.permanentMaxHealth or live.maxHealth or 100) - def.capLoss)
    a.treatment = treatmentId
    a.legInjuryType = treatmentId == "surgery" and "surgery" or "old_injury"
    if treatmentId == "surgery" then
        ActiveBuffSystem.Add(state, state.currentLedger, {
            id = "post_surgery_recovery", category = "leg_recovery", source = "car accident",
            name = "术后恢复", description = "恢复期间不能进行高强度腿部训练。",
            remainingMonths = 2, blocksHighIntensityLegTraining = true,
        })
        a.surgeryRecoveryEndMonth = Month(state) + 2
    else
        Record(a, "old_injury")
    end
    a.status = "treated"
    Finish(state)
    return true
end

function Service.PayTreatment(state, treatmentId)
    local a, def = Service.Ensure(state), CarAccidentData.Treatments[treatmentId]
    if a.pendingForcedEvent ~= "initial" or not def then return false end
    local cost = Service.ActualCost(state, def.cost)
    if not EconomySystem.Spend(state, state.currentLedger, cost, "car_accident_treatment") then return false end
    return ApplyTreatment(state, treatmentId)
end

local function LoanPurposeAllowed(state, purpose)
    local a = Service.Ensure(state)
    local treatmentId = purpose and purpose:match("^treatment_(.+)$") or nil
    if treatmentId then
        return a.pendingForcedEvent == "initial"
            and CarAccidentData.Treatments[treatmentId] ~= nil
    end
    local prosthesisKind = purpose and purpose:match("^prosthesis_(.+)$") or nil
    if prosthesisKind then
        local validOffer = a.pendingForcedEvent == "prosthesis_offer"
            or (a.prosthesisOfferSource == "hospital"
                and Service.CanInstallAtHospital(state))
        return validOffer and CarAccidentData.Prostheses[prosthesisKind] ~= nil
    end
    return false
end

function Service.UnlockLoan(state, purpose)
    local a = Service.Ensure(state)
    if not LoanPurposeAllowed(state, purpose) then return false end
    a.loanEligibility[purpose] = true
    a.adMessage = "已获得医疗应急借款资格。借款只用于本次医疗支付。"
    return true
end

local function Borrow(state, purpose, cost, title)
    local a = Service.Ensure(state)
    if not LoanPurposeAllowed(state, purpose)
        or not a.loanEligibility[purpose] then return false end
    local debt, created = DebtSystem.Create(state, {
        sourceEventId = "car_accident_" .. purpose,
        type = DebtData.CarAccidentMedicalLoan.type,
        title = title or DebtData.CarAccidentMedicalLoan.title,
        principal = cost,
        interestRate = DebtData.CarAccidentMedicalLoan.interestRate,
        createdMonth = Month(state),
    })
    if not created then return false end
    a.loanEligibility[purpose] = nil
    a.lastMedicalDebtId = debt.id
    return true
end

function Service.BorrowForTreatment(state, treatmentId)
    if Service.Ensure(state).pendingForcedEvent ~= "initial" then return false end
    local def = CarAccidentData.Treatments[treatmentId]
    if not def or not Borrow(state, "treatment_" .. treatmentId,
        Service.ActualCost(state, def.cost), "车祸治疗应急借款") then return false end
    return ApplyTreatment(state, treatmentId)
end

function Service.ChooseNoMoney(state)
    local a = Service.Ensure(state)
    if a.pendingForcedEvent ~= "initial" then return false end
    UnifiedState.ApplyDelta(state, state.currentLedger, "car_accident:no_treatment",
        "liveState.health", -30)
    SetCap(state, (state.liveState.permanentMaxHealth
        or state.liveState.maxHealth or 100) - 30)
    a.treatment, a.legInjuryType = "no_money", "severe_injury"
    Record(a, "severe_injury")
    a.status = "awaiting_prosthesis_offer"
    Finish(state)
    return true
end

function Service.InstallProsthesis(state, kind, useLoan)
    local a, def = Service.Ensure(state), CarAccidentData.Prostheses[kind]
    local fromHospital = a.prosthesisOfferSource == "hospital"
        and Service.CanInstallAtHospital(state)
    if (a.pendingForcedEvent ~= "prosthesis_offer" and not fromHospital) or not def then
        return false
    end
    if useLoan then
        if not Borrow(state, "prosthesis_" .. kind, def.cost, def.title .. "医疗借款") then return false end
    elseif not EconomySystem.Spend(state, state.currentLedger, def.cost, "prosthesis_purchase") then
        return false
    end
    a.permanentRecords.severe_injury = nil
    a.legInjuryType = def.injuryType
    Record(a, def.injuryType)
    a.prosthesisInstalledMonth = Month(state)
    a.prosthesisHospitalAvailable = false
    SetCap(state, math.min(a.preAccidentMaxHealth or 100,
        (state.liveState.permanentMaxHealth
            or state.liveState.maxHealth or 100) + def.capGain))
    a.status = "prosthesis_installed"
    if fromHospital then
        a.prosthesisOfferSource = nil
        a.adMessage = nil
    else
        Finish(state)
    end
    return true
end

function Service.PostponeProsthesis(state)
    local a = Service.Ensure(state)
    if a.prosthesisOfferSource == "hospital" and Service.CanInstallAtHospital(state) then
        a.prosthesisOfferSource = nil
        a.adMessage = nil
        return true
    end
    if a.pendingForcedEvent ~= "prosthesis_offer" then return false end
    a.prosthesisOfferDismissed = true
    a.prosthesisHospitalAvailable = true
    Finish(state)
    return true
end

function Service.CanInstallAtHospital(state)
    local a = Service.Ensure(state)
    return a.prosthesisHospitalAvailable == true
        and a.prosthesisInstalledMonth == nil
        and a.legInjuryType == "severe_injury"
end

function Service.OpenProsthesisAtHospital(state)
    local a = Service.Ensure(state)
    if not Service.CanInstallAtHospital(state) or a.pendingForcedEvent then return false end
    a.prosthesisOfferSource = "hospital"
    return true
end

function Service.ResolveFollowup(state, choice)
    local a, eventId = Service.Ensure(state), Service.Ensure(state).pendingForcedEvent
    if eventId == "metal_plate" then a.metalPlateEventTriggered = true; Record(a, "metal_plate")
    elseif eventId == "weather_forecast" then a.weatherForecastEventTriggered = true; Record(a, "weather_station")
    elseif eventId == "firmware" then a.firmwareEventTriggered = true; a.outdoorBlockedMonth = Month(state)
    elseif eventId == "natural_walk_pro" then
        if choice == "renew" then
            if not EconomySystem.Spend(state, state.currentLedger, 199, "natural_walk_pro") then
                return false
            end
            Record(a, "natural_walk_pro")
        end
        a.naturalWalkProEventTriggered = true
    elseif eventId == "insurance_followup" then a.insuranceFollowupTriggered = true
    else return false end
    Finish(state)
    return true
end

function Service.IsRunningLocked(state)
    local t = Service.Ensure(state).legInjuryType
    return t == "severe_injury" or t == "basic_prosthesis"
end

function Service.IsHighIntensityLegTrainingLocked(state)
    local a = Service.Ensure(state)
    return a.legInjuryType == "severe_injury"
        or ActiveBuffSystem.GetById(state, "post_surgery_recovery") ~= nil
end

function Service.BlockReasonForChoice(state, choice)
    if not choice then return nil end
    local text = table.concat({ tostring(choice.id or ""), tostring(choice.title or ""),
        tostring(choice.label or ""), tostring(choice.trainingPlan or "") }, " "):lower()
    local legRelated = text:find("腿", 1, true) or text:find("跑步", 1, true)
        or text:find("leg", 1, true) or text:find("run", 1, true)
    if not legRelated then return nil end
    if Service.IsRunningLocked(state) and (text:find("跑步", 1, true) or text:find("run", 1, true)) then
        return "当前腿部状态不能跑步。"
    end
    if Service.IsHighIntensityLegTrainingLocked(state)
        and (choice.highIntensity or choice.highConsumption) then
        return "当前腿部状态不能进行高强度腿部训练。"
    end
    return nil
end

return Service
