local _, ns = ...

-- Probe sessions in the saved variables (`LegacyInterruptsDB.probe.sessions`), newest first.
-- The client writes them to disk at /reload and logout; the newest KEEP sessions are kept.
local Store = {}
Store.__index = Store
ns.ProbeStore = Store

local KEEP = 3

function Store.New(db)
    if type(db.probe) ~= "table" then
        db.probe = {}
    end
    if type(db.probe.sessions) ~= "table" then
        db.probe.sessions = {}
    end
    return setmetatable({ sessions = db.probe.sessions }, Store)
end

function Store:Add(session)
    table.insert(self.sessions, 1, session)
    while #self.sessions > KEEP do
        table.remove(self.sessions)
    end
end
