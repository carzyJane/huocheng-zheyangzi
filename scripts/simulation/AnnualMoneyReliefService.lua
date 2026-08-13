local EconomySystem = require("simulation.EconomySystem")

local Service = {}
Service.Reward = 300

function Service.Ensure(state)
    state.annualMoneyRelief = state.annualMoneyRelief or { claimedYears = {} }
    state.annualMoneyRelief.claimedYears = state.annualMoneyRelief.claimedYears or {}
    return state.annualMoneyRelief
end

function Service.Year(state)
    return math.max(1, state.time and state.time.year or 1)
end

function Service.IsClaimed(state)
    return Service.Ensure(state).claimedYears[tostring(Service.Year(state))] == true
end

function Service.Claim(state)
    local relief = Service.Ensure(state)
    local yearKey = tostring(Service.Year(state))
    if relief.claimedYears[yearKey] then return nil, "今年已经领过了。" end
    relief.claimedYears[yearKey] = true
    EconomySystem.Earn(state, state.currentLedger, Service.Reward, "annual_rewarded_ad_relief")
    return { reward = Service.Reward, balance = EconomySystem.Balance(state), year = Service.Year(state) }
end

return Service
