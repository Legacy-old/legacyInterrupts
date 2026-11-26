local _, ns = ...

-- Which interrupts are on cooldown: one entry per interrupt and source ("who used it"). Times are
-- the client's GetTime seconds. How a use is detected is not this module's business.
local Cooldowns = {}
Cooldowns.__index = Cooldowns
ns.Cooldowns = Cooldowns

function Cooldowns.New()
    return setmetatable({ entries = {}, order = 0 }, Cooldowns)
end

-- `source` is a display name, or nil when nobody could be named. A second use by the same source
-- restarts its entry. `duration` defaults to the interrupt's cooldown.
function Cooldowns:Use(interrupt, source, now, duration)
    self.order = self.order + 1
    self.entries[interrupt.key .. "\0" .. (source or "")] = {
        interrupt = interrupt,
        source = source,
        startedAt = now,
        duration = duration or interrupt.cooldown,
        order = self.order,
    }
end

-- Entries still running at `now`, oldest use first. Finished ones are forgotten.
function Cooldowns:Active(now)
    local active = {}
    for id, entry in pairs(self.entries) do
        if now < entry.startedAt + entry.duration then
            active[#active + 1] = entry
        else
            self.entries[id] = nil
        end
    end
    table.sort(active, function(a, b)
        return a.order < b.order
    end)
    return active
end

-- When the next running entry ends, or nil when none runs.
function Cooldowns:NextExpiry(now)
    local soonest
    for _, entry in ipairs(self:Active(now)) do
        local expiry = entry.startedAt + entry.duration
        if not soonest or expiry < soonest then
            soonest = expiry
        end
    end
    return soonest
end

function Cooldowns:Clear()
    self.entries = {}
end
