local _, ns = ...

-- A probe session: the lines recorded while the owner played, capped so SavedVariables stay small.
-- Counts keep going past the cap, so the summary is right even when lines were dropped.
local Recorder = {}
Recorder.__index = Recorder
ns.Recorder = Recorder

-- A session is plain data (it is saved as is): when it began, its lines, a count per event.
function Recorder.NewSession(startedAt)
    return { startedAt = startedAt, log = {}, counts = {}, dropped = 0 }
end

function Recorder.New(session, limit)
    return setmetatable({ session = session, limit = limit }, Recorder)
end

function Recorder:Add(event, line)
    local session = self.session
    session.counts[event] = (session.counts[event] or 0) + 1
    if #session.log < self.limit then
        session.log[#session.log + 1] = line
    else
        session.dropped = session.dropped + 1
    end
end

-- "EVENT count" per event, most frequent first, names in order within a count.
function Recorder:Summary()
    local names = {}
    for name in pairs(self.session.counts) do
        names[#names + 1] = name
    end
    local counts = self.session.counts
    table.sort(names, function(a, b)
        if counts[a] ~= counts[b] then
            return counts[a] > counts[b]
        end
        return a < b
    end)
    local lines = {}
    for index, name in ipairs(names) do
        lines[index] = name .. " " .. counts[name]
    end
    return lines
end

function Recorder:Lines()
    return #self.session.log
end

function Recorder:Dropped()
    return self.session.dropped
end
