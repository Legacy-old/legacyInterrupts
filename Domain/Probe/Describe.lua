local _, ns = ...

-- Turns a value the client handed us into text that is safe to keep. A secret value must not be
-- compared, measured or saved, so the secret check comes before anything else touches the value.
local Describe = {}
ns.Describe = Describe

Describe.SECRET = "<secret>"

-- `isSecret(value)` is the client's issecretvalue, injected.
function Describe.Value(value, isSecret)
    if isSecret(value) then
        return Describe.SECRET
    end
    local kind = type(value)
    if kind == "nil" then
        return "nil"
    elseif kind == "boolean" then
        return value and "true" or "false"
    elseif kind == "number" then
        if value == math.floor(value) and math.abs(value) < 1e15 then
            return string.format("%d", value)
        end
        return string.format("%.3f", value)
    elseif kind == "string" then
        return (value:gsub("[\t\r\n]", " "))
    end
    return "<" .. kind .. ">"
end

-- One log line: seconds since the session began, the event, then its fields, tab separated.
function Describe.Line(seconds, event, fields)
    return string.format("%.2f", seconds) .. "\t" .. event .. "\t" .. table.concat(fields, "\t")
end
