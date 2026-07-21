local LifeBackgroundData = {}

LifeBackgroundData.Relationships = {
    { value = "single", label = "单身" },
    { value = "dating", label = "恋爱中" },
    { value = "married", label = "已婚" },
    { value = "divorced", label = "离异" },
}

LifeBackgroundData.Residences = {
    { value = "alone", label = "独居" },
    { value = "with_partner", label = "与伴侣同住" },
    { value = "with_parents", label = "与父母同住" },
    { value = "shared", label = "合租" },
}

LifeBackgroundData.CareResponsibilities = {
    { value = "none", label = "无照护责任" },
    { value = "children", label = "有孩子" },
    { value = "elder", label = "照顾长辈" },
}

LifeBackgroundData.Pets = {
    { value = "none", label = "无宠物" },
    { value = "has_pet", label = "有宠物" },
}

local function FindLabel(options, value)
    for _, option in ipairs(options) do
        if option.value == value then return option.label end
    end
    return "未登记"
end

function LifeBackgroundData.Copy(background)
    if not background then return nil end
    return {
        relationship = background.relationship,
        residence = background.residence,
        care = background.care,
        pet = background.pet,
    }
end

function LifeBackgroundData.CareOptions(identityId)
    if identityId == "family_caregiver" then
        return { LifeBackgroundData.CareResponsibilities[2], LifeBackgroundData.CareResponsibilities[3] }
    end
    return LifeBackgroundData.CareResponsibilities
end

function LifeBackgroundData.ResidenceOptions(relationship)
    if relationship == "single" or relationship == "divorced" then
        return { LifeBackgroundData.Residences[1], LifeBackgroundData.Residences[3], LifeBackgroundData.Residences[4] }
    end
    return LifeBackgroundData.Residences
end

function LifeBackgroundData.Normalize(background, identityId)
    local normalized = LifeBackgroundData.Copy(background)
    if normalized and (normalized.relationship == "single" or normalized.relationship == "divorced")
        and normalized.residence == "with_partner" then
        normalized.residence = "alone"
    end
    if normalized and identityId == "family_caregiver" and normalized.care == "none" then
        local options = LifeBackgroundData.CareOptions(identityId)
        normalized.care = options[1].value
    end
    return normalized
end

function LifeBackgroundData.Random(identityId)
    local relationship = LifeBackgroundData.Relationships[math.random(1, #LifeBackgroundData.Relationships)].value
    local residencePool = LifeBackgroundData.ResidenceOptions(relationship)
    local careOptions = LifeBackgroundData.CareOptions(identityId)
    local background = {
        relationship = relationship,
        residence = residencePool[math.random(1, #residencePool)].value,
        care = careOptions[math.random(1, #careOptions)].value,
        pet = LifeBackgroundData.Pets[math.random(1, #LifeBackgroundData.Pets)].value,
    }
    return background
end

function LifeBackgroundData.Summary(background)
    if not background then return "尚未生成" end
    return table.concat({
        FindLabel(LifeBackgroundData.Relationships, background.relationship),
        FindLabel(LifeBackgroundData.Residences, background.residence),
        FindLabel(LifeBackgroundData.CareResponsibilities, background.care),
        FindLabel(LifeBackgroundData.Pets, background.pet),
    }, " · ")
end

function LifeBackgroundData.Tags(background)
    if not background then return {} end
    return {
        "relationship:" .. background.relationship,
        "residence:" .. background.residence,
        "care:" .. background.care,
        "pet:" .. background.pet,
    }
end

function LifeBackgroundData.ReasonLine(specializationLabel, background)
    if not background then return nil end
    local role = specializationLabel and ("当前身份细分登记为“" .. specializationLabel .. "”。") or ""
    return role .. "生活背景登记为：" .. LifeBackgroundData.Summary(background) .. "。"
end

return LifeBackgroundData
