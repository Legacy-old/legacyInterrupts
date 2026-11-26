local _, ns = ...

-- Use case (D-13, D-17): keep our combat log filter in place. Blizzard's combat log only reads its
-- saved filter table as it loads, and breaks if an addon applies a filter during a session, so the
-- table is edited at logout (a /reload counts) and the game picks it up by itself.
-- The first time the addon runs it sets this up without being asked and offers the one reload it
-- takes (D-17). `/li log off` takes the filter out and stops that; `/li log on` brings it back.
-- The filter is shared with LegacyECDC and LegacyIncomingCC: while one of them is loaded it is never
-- taken out.
-- When the player has picked another filter, all three are blind (the game uses one filter). The
-- filter is then picked again at the next reload; one of the addons offers that reload at login, and
-- `Fix` (a button, `/li fix`) does it at once. Never during a session: applying a filter from an addon
-- breaks the game's combat log until a reload.
-- Ports: client (LogFilters, LogMasks, AddonLoaded), state (a saved table: pending, previous, optedOut, failed),
-- output(text), askReload(text) (offers a reload; the owner may say later), reload() (reloads the
-- interface; false when it cannot).
local LogSetup = {}
LogSetup.__index = LogSetup
ns.SealedLogSetup = LogSetup

local LogFilter = ns.LogFilter
local SELF = "LegacyInterrupts"
local COMMAND = "/li"
local SHARERS = { "LegacyECDC", "LegacyIncomingCC" }

function LogSetup.New(deps)
    return setmetatable({
        client = deps.client,
        state = deps.state,
        output = deps.output,
        askReload = deps.askReload,
        reload = deps.reload,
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
    if not LogFilter.IsCurrent(saved) then
        return "other"
    end
    -- "copy": a filter of our name is picked, but it is a copy that was changed. Said, never repaired.
    return LogFilter.ChangedCopy(saved) and "copy" or "ok"
end

-- Whether the player has switched the filter off (`log off`): a reload then sets nothing up.
function LogSetup:OptedOut()
    return self.state.optedOut == true
end

-- The other addons that use the same filter (docs/combat-log-alignment.md): the first one running.
function LogSetup:Sharer()
    for _, name in ipairs(SHARERS) do
        if self.client:AddonLoaded(name) then
            return name
        end
    end
    return nil
end

-- Whether this addon is the one to speak for all that are loaded: the first by name. The same rule
-- in each of them, so that the player gets one dialog, not three.
function LogSetup:Leads()
    for _, name in ipairs(SHARERS) do
        if name < SELF and self.client:AddonLoaded(name) then
            return false
        end
    end
    return true
end

-- Picks the filter again, now: marks it to be picked and reloads (the game applies the saved table
-- as its combat log loads). Asking for this ends an earlier `log off`. Returns false when the
-- interface could not be reloaded from here; the player then types /reload.
function LogSetup:Fix()
    self.state.pending, self.state.optedOut = "on", nil
    if self.reload and self.reload() then
        return true
    end
    self.output("Type /reload to pick the 'Interrupts' combat log filter again.")
    return false
end

function LogSetup:Want(wanted)
    self.state.optedOut = wanted == "off" or nil
    local sharer = wanted == "off" and self:Sharer()
    if sharer then
        self.state.pending = nil
        self.output("This addon no longer sets the combat log filter up.")
        self.output("The 'Interrupts' combat log filter stays: " .. sharer .. " uses it too.")
        return
    end
    -- "Already off" only when the filter is not installed: installed but not picked still has to go.
    local already = wanted == "on" and self:Status() == "on"
        or wanted == "off" and not LogFilter.Find(self.client:LogFilters())
    if already then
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
    if self:Health() == "copy" then
        self.output("The picked 'Interrupts' filter is a changed copy: enemy casts may not be recognised.")
        self.output("Pick the original 'Interrupts' filter in the Combat Log tab, or type " .. COMMAND .. " fix.")
    end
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
        -- The player's own pick stays theirs: only when ours is the one in use does the filter
        -- from before it come back. (Decided here; LogFilter.Remove is shared with two addons.)
        local keep = state.previous
        if type(saved) == "table" and not LogFilter.IsCurrent(saved) then
            local picked = type(saved.filters) == "table" and saved.filters[saved.currentFilter]
            keep = type(picked) == "table" and picked.name or keep
        end
        LogFilter.Remove(saved, keep)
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
    local state = self.state
    if state.failed then
        self.output("The combat log filter was not added: " .. state.failed .. ".")
        state.failed = nil
    end
    local saved = self.client:LogFilters()
    if type(saved) ~= "table" then
        return -- the game's combat log is not loaded yet: the next entering-world looks again
    end
    self.greeted = true
    if not state.optedOut and not LogFilter.Sound(saved) then
        -- An older version, or its settings were changed: it is rebuilt at logout by itself. When
        -- it is not the picked one either, the same reload picks it.
        if not LogFilter.IsCurrent(saved) then
            state.pending = "on"
        end
        self.askReload(
            "LegacyInterrupts needs to put its combat log filter right (it was changed, or the addon was updated).\n"
                .. "It takes one reload."
        )
        return
    end
    if state.optedOut or self:Status() == "on" then
        return
    end
    if LogFilter.Find(saved) then
        -- Installed, but another filter is picked: ours is picked again at the next reload or
        -- logout, whichever of the three addons gets there. One of them says so.
        state.pending = "on"
        if self:Leads() then
            self.askReload(
                "The combat log is on another filter, so enemy spell casts are not seen.\n"
                    .. "A reload picks the 'Interrupts' filter again. (/li log off stops this.)"
            )
        end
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
