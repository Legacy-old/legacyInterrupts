local _, ns = ...

-- The enemy instants on show (D-15): the combat log lines that came lately, newest first. An entry
-- is whatever the feed handed over; only its `at` (when it came) is read here.
local Lines = {}
Lines.__index = Lines
ns.FeedLines = Lines

local KEPT = 20

function Lines.New()
    return setmetatable({ entries = {} }, Lines)
end

function Lines:Add(entry)
    table.insert(self.entries, 1, entry)
    self.entries[KEPT + 1] = nil
end

function Lines:Remove(entry)
    for index, kept in ipairs(self.entries) do
        if kept == entry then
            table.remove(self.entries, index)
            return true
        end
    end
    return false
end

function Lines:Clear()
    self.entries = {}
end

-- At most `rows` entries younger than `seconds`, newest first. Older ones are forgotten.
function Lines:Active(now, seconds, rows)
    local active = {}
    for index = #self.entries, 1, -1 do
        if now - self.entries[index].at >= seconds then
            table.remove(self.entries, index)
        end
    end
    for index = 1, math.min(rows, #self.entries) do
        active[index] = self.entries[index]
    end
    return active
end
