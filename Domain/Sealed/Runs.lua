local _, ns = ...

-- Spell ids as runs of consecutive numbers. One pair of comparison bars tests one run (lo..hi), so
-- fewer runs mean fewer frames.
local Runs = {}
ns.Runs = Runs

-- { { lo, hi }, ... } for a list of ids, in ascending order.
function Runs.Of(ids)
    local sorted = {}
    for index, id in ipairs(ids) do
        sorted[index] = id
    end
    table.sort(sorted)
    local runs = {}
    for _, id in ipairs(sorted) do
        local last = runs[#runs]
        if last and id == last[2] + 1 then
            last[2] = id
        elseif not last or id ~= last[2] then
            runs[#runs + 1] = { id, id }
        end
    end
    return runs
end
