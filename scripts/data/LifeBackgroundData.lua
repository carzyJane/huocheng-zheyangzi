local NpcData = require("data.NpcData")
local EconomyData = require("data.EconomyData")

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

function LifeBackgroundData.PartnerName(background)
    if not background or background.partnerType ~= "npc" then return nil end
    if background.partnerName and background.partnerName ~= "" then
        return background.partnerName
    end
    local npc = background.partnerNpcId and NpcData.Get(background.partnerNpcId) or nil
    return npc and npc.name or nil
end

function LifeBackgroundData.Copy(background)
    if not background then return nil end
    return {
        relationship = background.relationship,
        residence = background.residence,
        care = background.care,
        pet = background.pet,
        partnerType = background.partnerType,
        partnerNpcId = background.partnerNpcId,
        partnerName = background.partnerName,
        previousRelationship = background.previousRelationship,
        divorceObligation = background.divorceObligation,
    }
end

local function IsHighSchoolStudent(specializationId)
    return specializationId == "high_school_student"
end

function LifeBackgroundData.RelationshipOptions(specializationId)
    if IsHighSchoolStudent(specializationId) then
        return { LifeBackgroundData.Relationships[1], LifeBackgroundData.Relationships[2] }
    end
    return LifeBackgroundData.Relationships
end

function LifeBackgroundData.CareOptions(identityId, specializationId)
    if identityId == "family_caregiver" then
        return { LifeBackgroundData.CareResponsibilities[2], LifeBackgroundData.CareResponsibilities[3] }
    end
    if IsHighSchoolStudent(specializationId) then
        return { LifeBackgroundData.CareResponsibilities[1], LifeBackgroundData.CareResponsibilities[3] }
    end
    return LifeBackgroundData.CareResponsibilities
end

function LifeBackgroundData.ResidenceOptions(relationship, specializationId)
    if IsHighSchoolStudent(specializationId)
        or relationship == "single" or relationship == "divorced" then
        return { LifeBackgroundData.Residences[1], LifeBackgroundData.Residences[3], LifeBackgroundData.Residences[4] }
    end
    return LifeBackgroundData.Residences
end

local function WithCost(options, costFor)
    local result = {}
    for _, option in ipairs(options or {}) do
        local costText = costFor(option.value)
        table.insert(result, {
            value = option.value,
            label = option.label,
            costLabel = "花费" .. costText .. "活钱",
        })
    end
    return result
end

function LifeBackgroundData.RelationshipCostOptions(specializationId)
    local result = {}
    for _, option in ipairs(LifeBackgroundData.RelationshipOptions(specializationId)) do
        table.insert(result, { value = option.value, label = option.label })
    end
    return result
end

function LifeBackgroundData.ResidenceCost(value, relationship)
    if value == "alone" then return EconomyData.Housing.alone end
    if value == "shared" then return EconomyData.Housing.shared end
    if value == "with_partner" and relationship == "dating" then
        return EconomyData.Housing.partnerDatingRent
    end
    if value == "with_partner" and relationship == "married" then
        return EconomyData.Housing.partnerMarriedMortgage
    end
    return 0
end

function LifeBackgroundData.ResidenceCostOptions(relationship, specializationId)
    return WithCost(LifeBackgroundData.ResidenceOptions(relationship, specializationId), function(value)
        return tostring(LifeBackgroundData.ResidenceCost(value, relationship))
    end)
end

function LifeBackgroundData.CareCostOptions(identityId, specializationId)
    return WithCost(LifeBackgroundData.CareOptions(identityId, specializationId), function(value)
        if value == "children" then return "10～30" end
        if value == "elder" then return "10～30" end
        return "0"
    end)
end

function LifeBackgroundData.PetCostOptions()
    return WithCost(LifeBackgroundData.Pets, function(value)
        return tostring(value == "has_pet" and EconomyData.LivingCosts.pet or 0)
    end)
end

function LifeBackgroundData.EstimatedMonthlyLivingCost(background)
    if not background then return 0 end
    local total = LifeBackgroundData.ResidenceCost(
        background.residence, background.relationship
    )
    if background.care == "children" then
        total = total + EconomyData.LivingCosts.childEstimate
    elseif background.care == "elder" then
        total = total + EconomyData.LivingCosts.elderEstimate
    elseif background.divorceObligation == "alimony" then
        total = total + EconomyData.LivingCosts.alimony
    end
    if background.pet == "has_pet" then total = total + EconomyData.LivingCosts.pet end
    return total
end

function LifeBackgroundData.Normalize(background, identityId, specializationId)
    local normalized = LifeBackgroundData.Copy(background)
    if normalized and normalized.partnerType == "npc"
        and normalized.partnerNpcId and not normalized.partnerName then
        normalized.partnerName = LifeBackgroundData.PartnerName(normalized)
    end
    if normalized and IsHighSchoolStudent(specializationId) then
        if normalized.relationship == "married" or normalized.relationship == "divorced" then
            normalized.relationship = "single"
        end
        if normalized.residence == "with_partner" then normalized.residence = "with_parents" end
        if normalized.care == "children" then normalized.care = "none" end
    end
    if normalized and (normalized.relationship == "single" or normalized.relationship == "divorced")
        and normalized.residence == "with_partner" then
        normalized.residence = "alone"
    end
    if normalized and identityId == "family_caregiver" and normalized.care == "none" then
        local options = LifeBackgroundData.CareOptions(identityId, specializationId)
        normalized.care = options[1].value
    end
    return normalized
end

function LifeBackgroundData.Random(identityId, specializationId)
    local relationshipOptions = LifeBackgroundData.RelationshipOptions(specializationId)
    local relationship = relationshipOptions[math.random(1, #relationshipOptions)].value
    local residencePool = LifeBackgroundData.ResidenceOptions(relationship, specializationId)
    local careOptions = LifeBackgroundData.CareOptions(identityId, specializationId)
    local background = {
        relationship = relationship,
        residence = residencePool[math.random(1, #residencePool)].value,
        care = careOptions[math.random(1, #careOptions)].value,
        pet = LifeBackgroundData.Pets[math.random(1, #LifeBackgroundData.Pets)].value,
    }
    return LifeBackgroundData.Normalize(background, identityId, specializationId)
end

function LifeBackgroundData.Summary(background)
    if not background then return "尚未生成" end
    return table.concat({
        LifeBackgroundData.RelationshipLabel(background),
        FindLabel(LifeBackgroundData.Residences, background.residence),
        FindLabel(LifeBackgroundData.CareResponsibilities, background.care),
        FindLabel(LifeBackgroundData.Pets, background.pet),
    }, " · ")
end

function LifeBackgroundData.RelationshipLabel(background)
    if not background then return "未登记" end
    local partnerName = LifeBackgroundData.PartnerName(background)
    if (background.relationship == "dating" or background.relationship == "married")
        and background.partnerType == "npc"
        and partnerName then
        return background.relationship == "married"
            and ("与" .. partnerName .. "已婚")
            or ("与" .. partnerName .. "恋爱中")
    end
    return FindLabel(LifeBackgroundData.Relationships, background.relationship)
end

function LifeBackgroundData.Details(background)
    if not background then
        return { relationship = "未登记", residence = "未登记", care = "未登记", pet = "未登记" }
    end
    return {
        relationship = LifeBackgroundData.RelationshipLabel(background),
        residence = FindLabel(LifeBackgroundData.Residences, background.residence),
        care = FindLabel(LifeBackgroundData.CareResponsibilities, background.care),
        pet = FindLabel(LifeBackgroundData.Pets, background.pet),
    }
end

function LifeBackgroundData.HasExistingPartner(background, npcId)
    if not background then return false end
    if background.partnerType == "npc" and background.partnerNpcId == npcId then return false end
    return background.relationship == "dating" or background.relationship == "married"
end

function LifeBackgroundData.SetNpcPartner(state, npcId, npcName)
    if not state then return nil end
    local background = state.lifeBackground or {
        relationship = "single", residence = "alone", care = "none", pet = "none",
    }
    local sameNpcPartner = background.partnerType == "npc"
        and background.partnerNpcId == npcId
    if LifeBackgroundData.HasExistingPartner(background, npcId) then
        background.previousRelationship = background.relationship
        if background.residence == "with_partner" then background.residence = "alone" end
    end
    -- Re-syncing an existing NPC partner must preserve a marriage reached through
    -- life events. A newly selected NPC partner always starts from dating.
    if not sameNpcPartner
        or (background.relationship ~= "dating" and background.relationship ~= "married") then
        background.relationship = "dating"
    end
    background.partnerType = "npc"
    background.partnerNpcId = npcId
    background.partnerName = npcName or "这个人"
    state.lifeBackground = background
    state.lifeTags = LifeBackgroundData.Tags(background)
    return background
end

function LifeBackgroundData.Tags(background)
    if not background then return {} end
    local tags = {
        "relationship:" .. background.relationship,
        "residence:" .. background.residence,
        "care:" .. background.care,
        "pet:" .. background.pet,
    }
    if background.partnerType == "npc" and background.partnerNpcId then
        table.insert(tags, "partner:npc:" .. background.partnerNpcId)
    end
    return tags
end

return LifeBackgroundData
