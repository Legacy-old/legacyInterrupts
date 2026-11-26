local _, ns = ...

-- Use case (D-13, D-17): keep our combat log filter in place. Blizzard's combat log only reads its
-- saved filter table as it loads, and breaks if an addon applies a filter during a session, so the
-- table is edited at logout (a /reload counts) and the game picks it up by itself.
-- The first time the addon runs it sets this up without being asked and offers the one reload it
-- takes (D-17). `/li log off` takes the filter out and stops that; `/li log on` brings it back.
-- Ports: client (LogFilters, LogMasks), state (a saved table: pending, previous, optedOut, failed),
-- output(text), askReload(text) (offers a reload; the owner may say later).
local LogSetup = {}
LogSetup.__index = LogSetup
ns.SealedLogSetup = LogSetup

local LogFilter = ns.LogFilter

function LogSetup.New(deps)
    return setmetatable({
        client = deps.client,
        state = deps.state,
        output = deps.output,
        askReload = deps.askReload,
    }, LogSetup)
end

function LogSetup.Events()
    return { "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD" }
end

-- "on": our filter is the one the game uses now. "off": it is not.
function LogSetup:Status()
    return LogFilter.IsCurrent(self.client:LogFilters()) and "on" or "off"
end

-- "ok": our filter is picked. "other": it is installed but the player has picked another one, so no
-- enemy lines come (a click on its name in the game's Combat Log tab picks it again, at once).
-- "none": not installed, or the game's filters are not loaded yet.
function LogSetup:Health()
    local saved = self.client:LogFilters()
    if not LogFilter.Find(saved) then
        return "none"
    end
    return LogFilter.IsCurrent(saved) and "ok" or "other"
end

function LogSetup:Want(wanted)
    self.state.optedOut = wanted == "off" or nil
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

function LogSetup:AtLogout()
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

-- Once per login, when the game's filters are loaded: say why the last setup failed, set up by
-- itself the first time, and say so when the player has picked another filter.
function LogSetup:AtLogin()
    if self.greeted then
        return
    end
    self.greeted = true
    local state = self.state
    if state.failed then
        self.output("The combat log filter was not added: " .. state.failed .. ".")
        state.failed = nil
    end
    local saved = self.client:LogFilters()
    if state.optedOut or type(saved) ~= "table" or self:Status() == "on" then
        return
    end
    if LogFilter.Find(saved) then
        self.output("The combat log is on another filter, so enemy instants are not listed.")
        self.output("Click Interrupts at the top of the Combat Log chat tab. /li log off stops this notice.")
        return
    end
    state.pending = "on"
    self.askReload(
        "LegacyInterrupts adds a combat log filter named 'Interrupts' to see enemy spell casts.\n"
            .. "Your own filters are kept. It takes one reload to finish."
    )
end

function LogSetup:OnEvent(event)
    if event == "PLAYER_LOGOUT" then
        self:AtLogout()
    else
        self:AtLogin()
    end
end
