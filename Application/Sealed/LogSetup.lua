local _, ns = ...

-- Use case (D-13): put our combat log filter in, or take it out, when the owner asks. Blizzard's
-- combat log only reads its saved filter table as it loads, and breaks if an addon applies a filter
-- during a session, so the table is edited at logout (a /reload counts) and the game picks it up
-- by itself. Nothing is written unless the owner asked with `/li log on` or `/li log off`.
-- Ports: client (LogFilters, LogMasks), state (a saved table: pending, previous), output(text).
local LogSetup = {}
LogSetup.__index = LogSetup
ns.SealedLogSetup = LogSetup

local LogFilter = ns.LogFilter

function LogSetup.New(deps)
    return setmetatable({ client = deps.client, state = deps.state, output = deps.output }, LogSetup)
end

function LogSetup.Events()
    return { "PLAYER_LOGOUT" }
end

-- "on": our filter is the one the game uses now. "off": it is not.
function LogSetup:Status()
    return LogFilter.IsCurrent(self.client:LogFilters()) and "on" or "off"
end

function LogSetup:Want(wanted)
    if wanted == self:Status() then
        self.state.pending = nil
        self.output("The combat log filter is already " .. wanted .. ".")
        return
    end
    self.state.pending = wanted
    if wanted == "on" then
        self.output("At the next /reload the combat log gets an 'Interrupts' filter and uses it.")
        self.output("Your own filters stay as they are. /li log off takes it out again.")
    else
        self.output("At the next /reload the 'Interrupts' filter is removed and your filter is picked again.")
    end
    self.output("Type /reload now.")
end

function LogSetup:Report()
    local pending = self.state.pending and (", " .. self.state.pending .. " at the next /reload") or ""
    self.output("Combat log filter: " .. self:Status() .. pending .. ".")
end

function LogSetup:OnEvent()
    local state = self.state
    local saved = self.client:LogFilters()
    if state.pending == "on" then
        local ok, previous = LogFilter.Install(saved, self.client:LogMasks())
        if ok then
            state.previous = previous or state.previous
            state.failed = nil
        else
            state.failed = previous
        end
    elseif state.pending == "off" then
        LogFilter.Remove(saved, state.previous)
        state.previous, state.failed = nil, nil
    else
        LogFilter.Refresh(saved, self.client:LogMasks()) -- our own filter, from an older version
    end
    state.pending = nil
end

-- Why the last "on" did not happen, said once after the reload.
function LogSetup:Greet()
    if self.state.failed then
        self.output("The combat log filter was not added: " .. self.state.failed .. ".")
        self.state.failed = nil
    end
end
