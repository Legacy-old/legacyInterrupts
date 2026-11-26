local _, ns = ...

-- Guarded client calls for the probe. A probe asks for things the client may lack or refuse, so a
-- missing function and a raised error both become a word in the log instead of a Lua error.
local Calls = {}
ns.ProbeCalls = Calls

Calls.MISSING = "<missing>"
Calls.ERROR = "<error>"

local function pick(index, ok, ...)
    if not ok then
        return Calls.ERROR
    end
    return (select(index, ...))
end

-- Result number `index` of fn(...), or MISSING / ERROR.
function Calls.Get(index, fn, ...)
    if type(fn) ~= "function" then
        return Calls.MISSING
    end
    return pick(index, pcall(fn, ...))
end

-- api[space][name], or nil when the namespace or the function is absent.
function Calls.In(api, space, name)
    local namespace = api[space]
    if type(namespace) ~= "table" then
        return nil
    end
    return namespace[name]
end

-- A labelled value. Lists of these are what the client port returns: the value may be nil or secret,
-- so it is carried, never inspected, until Describe turns it into text.
function Calls.Pair(label, value)
    return { label, value }
end
