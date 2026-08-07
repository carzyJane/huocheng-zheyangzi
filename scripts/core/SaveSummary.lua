local SaveSummary = {}

local SUMMARY_VERSION = 1

function SaveSummary.Build(state, archiveModifiedAt, saveVersion)
    if type(state) ~= "table" or type(state.time) ~= "table" then
        return nil, "state time is missing"
    end
    local year = tonumber(state.time.year) or 1
    local month = tonumber(state.time.month) or 1
    local absoluteMonth = tonumber(state.time.absoluteMonth)
        or ((year - 1) * 12 + month)
    return {
        summaryVersion = SUMMARY_VERSION,
        saveVersion = saveVersion,
        initialized = state.initialized == true,
        archiveModifiedAt = archiveModifiedAt,
        playerName = state.playerName or "本人",
        currentPage = state.currentPage or "MONTH",
        phase = state.phase,
        time = {
            absoluteMonth = absoluteMonth,
            year = year,
            month = month,
        },
    }, nil
end

function SaveSummary.Validate(summary, archiveModifiedAt, saveVersion)
    return type(summary) == "table"
        and summary.summaryVersion == SUMMARY_VERSION
        and summary.saveVersion == saveVersion
        and summary.initialized == true
        and type(summary.time) == "table"
        and type(summary.time.year) == "number"
        and type(summary.time.month) == "number"
        and type(summary.time.absoluteMonth) == "number"
        and type(summary.archiveModifiedAt) == "number"
        and summary.archiveModifiedAt == archiveModifiedAt
end

return SaveSummary
