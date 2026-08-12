local Service = {}

Service.CoverageRate = 0.60

function Service.Eligibility(state)
    local occupation = state.occupation or (state.identity and state.identity.category)
    if state.employmentStatus == "unemployed"
        or (state.unemploymentState and state.unemploymentState.isUnemployed) then
        return false, "unemployed"
    end
    if occupation == "student" then return false, "student" end
    if occupation == "family_caregiver" then return false, "family_caregiver" end
    if occupation == "freelancer" then return false, "freelancer" end
    return state.employmentStatus == "employed", "employee"
end

function Service.Quote(state, baseCost, options)
    options = options or {}
    baseCost = math.max(0, math.floor(tonumber(baseCost) or 0))
    local eligible, reason = Service.Eligibility(state)
    if options.excluded == true then eligible, reason = false, options.reason or "excluded" end
    local reduction = eligible and math.floor(baseCost * Service.CoverageRate + 0.5) or 0
    return {
        baseCost = baseCost,
        reduction = reduction,
        actualCost = baseCost - reduction,
        covered = eligible,
        reason = reason,
        coverageRate = eligible and Service.CoverageRate or 0,
    }
end

function Service.CostHint(quote, suffix)
    local text
    if quote.covered then
        text = string.format("原价 %d / 员工医保 -%d / 实付 %d",
            quote.baseCost, quote.reduction, quote.actualCost)
    else
        text = string.format("无员工医保 / 实付 %d", quote.actualCost)
    end
    return suffix and (text .. " / " .. suffix) or text
end

return Service
