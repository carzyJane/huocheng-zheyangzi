local UnifiedState = require("core.UnifiedState")

local EventOriginService = {}

local LIFE_STATUS_LABELS = {
    single = "单身",
    dating = "恋爱中",
    married = "已婚",
    divorced = "离异",
    alone = "独居",
    with_partner = "与伴侣同住",
    with_parents = "与父母同住",
    shared = "合租",
    none = "无照护责任",
    children = "正在照顾孩子",
    elder = "正在照顾长辈",
    has_pet = "正在养宠物",
}

local CAREER_LABELS = {
    high_school_student = "高中生",
    graduate_academic = "研究生／博士生",
    technical_role = "技术岗位",
    administrative_role = "行政岗位",
    medical_care = "医疗护理岗位",
    education_role = "教育岗位",
    delivery_rider = "外卖骑手",
    caregiver_child = "家庭照护者",
    freelancer = "自由职业者",
    office_technical = "技术岗位",
    office_admin = "行政岗位",
    public_education = "教育岗位",
}

local PART_LABELS = {
    shoulder = "肩部",
    knee = "膝部",
    wrist = "手腕",
    waist = "腰部",
    ankle = "脚踝",
    neck = "颈部",
}

local function Add(labels, value)
    if not value or value == "" then return end
    for _, existing in ipairs(labels) do
        if existing == value then return end
    end
    if #labels < 2 then table.insert(labels, value) end
end

local function StrongestAnomaly(state, minimumLevel)
    local strongestId, strongest = nil, nil
    for partId, anomaly in pairs(state.activeAnomalies or {}) do
        local level = anomaly.level or 1
        if level >= (minimumLevel or 1)
            and (not strongest or level > (strongest.level or 1)) then
            strongestId, strongest = partId, anomaly
        end
    end
    return strongestId, strongest
end

local function AnomalyLabel(state, partId, minimumLevel)
    local anomaly = partId and state.activeAnomalies
        and state.activeAnomalies[partId] or nil
    if not anomaly then
        partId, anomaly = StrongestAnomaly(state, minimumLevel)
    end
    if not anomaly then return nil end
    local part = anomaly.part or anomaly.label or PART_LABELS[partId] or partId
    return string.format("%s异常 Lv.%d", part, anomaly.level or 1)
end

local function LifeOrigins(event, labels)
    Add(labels, LIFE_STATUS_LABELS[event.requiredStatus] or event.requiredStatus)
end

local function CareerOrigins(state, event, labels)
    Add(labels, CAREER_LABELS[event.jobKey] or event.jobKey)
    local trigger = event.extraTrigger
    local careerMonths = state.careerMajorProgress
        and state.careerMajorProgress.monthsInCurrentJob or 0
    if not trigger and event.earlyExtraTrigger
        and careerMonths < (event.minCareerMonths or 0) then
        trigger = event.earlyExtraTrigger
    end
    if trigger == "lower_or_waist_anomaly" then
        local knee = state.activeAnomalies and state.activeAnomalies.knee
        local waist = state.activeAnomalies and state.activeAnomalies.waist
        local partId = waist and "waist" or (knee and "knee" or nil)
        Add(labels, AnomalyLabel(state, partId))
    elseif trigger == "any_anomaly" then
        Add(labels, AnomalyLabel(state))
    elseif trigger == "body_growth" then
        Add(labels, "身体围度或力量变化")
    end
end

local function BodyEventOrigins(state, event, labels)
    if event.targetAnomalyId then
        Add(labels, AnomalyLabel(state, event.targetAnomalyId))
    elseif event.bodyEventType == "FOLLOWUP" then
        Add(labels, AnomalyLabel(state))
    elseif event.partId then
        Add(labels, (PART_LABELS[event.partId] or event.partId) .. "身体信号")
    end
end

local function BodyComboOrigins(state, event, labels)
    local live = UnifiedState.Ensure(state)
    if event.id == "health_zero_warning" then
        Add(labels, "健康归零")
    elseif event.id == "energy_zero_warning" then
        Add(labels, "精力耗尽")
    elseif event.id == "stress_overload_warning" then
        Add(labels, "压力严重超载")
    elseif event.id == "serious_injury_warning" then
        Add(labels, AnomalyLabel(state, nil, 4) or "严重伤病")
    elseif event.id == "body_shutdown" then
        Add(labels, "健康过低")
        Add(labels, "精力与压力同时失衡")
    elseif event.id == "continue_this_month" then
        Add(labels, "精力不足")
        Add(labels, "压力偏高")
    elseif event.id == "false_health" then
        Add(labels, "长期疲劳")
        Add(labels, "压力偏高")
    elseif event.id == "energy_without_health" then
        Add(labels, "健康恢复不足")
    elseif event.id == "high_pressure_alertness" then
        Add(labels, "压力偏高")
    elseif event.id == "golden_window" then
        Add(labels, "身体状态良好")
    else
        if live.health <= 40 then Add(labels, "健康偏低") end
        if live.energy <= 30 then Add(labels, "精力不足") end
        if live.stress >= 70 then Add(labels, "压力偏高") end
    end
end

function EventOriginService.Capture(state, event)
    if not state or not event or event.category == "npc" or event.source == "npc" then
        return nil
    end
    local labels = {}
    if event.isLifeStatusMajorEvent or event.kind == "LIFE_STATUS_MAJOR" then
        LifeOrigins(event, labels)
    elseif event.isCareerMajorEvent or event.kind == "CAREER_MAJOR" then
        CareerOrigins(state, event, labels)
    elseif event.category == "body_combo" then
        BodyComboOrigins(state, event, labels)
    elseif event.category == "body" then
        BodyEventOrigins(state, event, labels)
    end
    if #labels == 0 then return nil end
    local origin = {
        labels = labels,
        capturedMonth = state.time and state.time.absoluteMonth or nil,
    }
    event.displayOrigin = origin
    return origin
end

function EventOriginService.ForDisplay(state, event)
    if not event or event.category == "npc" or event.source == "npc" then return nil end
    if event.displayOrigin and #(event.displayOrigin.labels or {}) > 0 then
        return event.displayOrigin
    end
    return EventOriginService.Capture(state, event)
end

return EventOriginService
