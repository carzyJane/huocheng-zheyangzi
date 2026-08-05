local ResultValueFormatter = {}

function ResultValueFormatter.Compact(value)
    if type(value) ~= "number" then return tostring(value or 0) end
    if value == math.floor(value) then return tostring(math.floor(value)) end
    local formatted = string.format("%.1f", value)
    local compact = formatted:gsub("%.?0+$", "")
    return compact
end

function ResultValueFormatter.Signed(value)
    local prefix = type(value) == "number" and value > 0 and "+" or ""
    return prefix .. ResultValueFormatter.Compact(value)
end

return ResultValueFormatter
