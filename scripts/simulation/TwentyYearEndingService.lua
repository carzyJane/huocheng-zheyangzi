local TwentyYearEndingService = {}

TwentyYearEndingService.ThresholdMonths = 240

local function CurrentMonth(state)
    return math.max(1, state.time and state.time.absoluteMonth or 1)
end

function TwentyYearEndingService.Ensure(state)
    if not state.twentyYearEnding then
        state.twentyYearEnding = {
            status = CurrentMonth(state) >= TwentyYearEndingService.ThresholdMonths
                and "PENDING" or "NOT_REACHED",
            triggeredAtMonth = CurrentMonth(state) >= TwentyYearEndingService.ThresholdMonths
                and CurrentMonth(state) or nil,
        }
    end
    return state.twentyYearEnding
end

function TwentyYearEndingService.CheckAfterSettlement(state)
    local progress = TwentyYearEndingService.Ensure(state)
    if progress.status == "NOT_REACHED"
        and CurrentMonth(state) >= TwentyYearEndingService.ThresholdMonths then
        progress.status = "PENDING"
        progress.triggeredAtMonth = CurrentMonth(state)
        return true
    end
    return false
end

function TwentyYearEndingService.IsPending(state)
    return TwentyYearEndingService.Ensure(state).status == "PENDING"
end

function TwentyYearEndingService.ContinueLife(state)
    local progress = TwentyYearEndingService.Ensure(state)
    if progress.status ~= "PENDING" then return false end
    progress.status = "CONTINUED"
    progress.decidedAtMonth = CurrentMonth(state)
    progress.choice = "CONTINUE"

    local ledger = state.currentLedger
    if ledger then
        ledger.events = ledger.events or {}
        table.insert(ledger.events, {
            id = "twenty_year_life_continues",
            kind = "LIFE_MILESTONE",
            title = "二十年以后，日子还会继续",
            body = "你曾认真考虑过要不要把生活停在这里，后来决定继续。",
            status = "永久记录",
        })
        ledger.archiveSummary = ledger.archiveSummary or {}
        local milestone = "第 20 年：你曾经认真考虑过，要不要把生活停在这里。后来你决定继续。"
        ledger.archiveSummary[2] = ledger.archiveSummary[2]
            and (ledger.archiveSummary[2] .. "\n" .. milestone) or milestone
    end
    return true
end

function TwentyYearEndingService.EndLife(state)
    local progress = TwentyYearEndingService.Ensure(state)
    if progress.status ~= "PENDING" then return false end
    progress.status = "ENDED"
    progress.decidedAtMonth = CurrentMonth(state)
    progress.choice = "END"
    return true
end

return TwentyYearEndingService
