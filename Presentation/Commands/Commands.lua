local _, ns = ...

-- The /li slash command.
-- Ports: probe (Toggle, Mark), model (Test, Clear), bar (Refresh, ResetPosition), options (Open, Refresh), settings() returning
-- the settings table, output(text); version is the TOC version; fonts (optional: Describe(), D-34).
local Commands = {}
Commands.__index = Commands
ns.Commands = Commands

local Settings = ns.Settings

function Commands.New(deps, output)
    return setmetatable({
        probe = deps.probe,
        model = deps.model,
        bar = deps.bar,
        options = deps.options,
        prototype = deps.prototype,
        watch = deps.watch,
        logSetup = deps.logSetup,
        feed = deps.feed,
        lanes = deps.lanes,
        audit = deps.audit,
        notes = deps.notes,
        settings = deps.settings,
        version = deps.version,
        fonts = deps.fonts,
        output = output,
    }, Commands)
end

-- `dev`: the commands for testing the addon itself. They record to the saved variables (names of
-- the players you target among it), so they are not in the list every player sees.
function Commands:Help(dev)
    if dev then
        self.output("/li notes on, /li notes off: save each enemy cast line's width (read after /reload)")
        self.output("/li probe, /li mark <note>: record what the client reports")
        self.output("/li duel: open the prototype window and record; again to stop")
        self.output("/li audit: list the spells whose names are as wide as an interrupt's (then /reload)")
        self.output("/li proto: the sealed id prototype window; /li proto test: feed it an interrupt")
        return
    end
    self.output("/li: open the options; /li help: this list")
    self.output("/li test [casters]: put every interrupt on the bar; /li clear: empty it")
    self.output("/li lock, /li unlock (drag the handle), /li reset (position)")
    self.output("/li <setting> <value>, /li settings lists them")
    self.output("/li check: light your target's interrupt as a test of the bar")
    self.output("/li log on, /li log off: a combat log filter for enemy casts (needs /reload)")
    self.output("/li fix: pick that filter again when the bar says it is not seeing casts (reloads)")
    self.output("/li version; /li help dev: commands for testing the addon")
end

function Commands:Lock(locked)
    self.settings().locked = locked
    self.bar:Refresh()
    self.options:Refresh()
    self.output(locked and "Locked." or "Unlocked: drag the handle.")
end

-- Everything a test fight needs in one command: the prototype window open and the recording running.
-- The same command ends the recording; the window stays for reading.
function Commands:Duel()
    if self.probe:IsRunning() then
        self.probe:Stop()
        return
    end
    if not self.prototype:IsOpen() then
        self.prototype:Toggle()
    end
    self.probe:Start()
    self.output("Target your opponent.")
    if self.logSetup:Status() ~= "on" then
        self.output("No combat log lines of enemies will come: /li log on, then /reload, sets that up.")
    end
    self.output("Use the three buttons in the window to note what just happened. /li duel again ends it.")
end

function Commands:Handle(message)
    local text = (message or ""):match("^%s*(.-)%s*$")
    local command, rest = text:match("^(%S*)%s*(.*)$")
    command = command:lower()
    if command == "" or command == "config" or command == "options" then
        if not self.options:Open() then
            self.output("Open Options > AddOns > LegacyInterrupts.")
        end
        return
    end
    if command == "probe" then
        self.probe:Toggle()
    elseif command == "mark" then
        self.probe:Mark(rest ~= "" and rest or "mark")
    elseif command == "version" then
        self.output("version " .. self.version)
    elseif command == "test" then
        self.model:Test(tonumber(rest))
        self.feed:Test()
        self.bar:Refresh()
    elseif command == "log" then
        local wanted = rest:lower()
        if wanted == "on" or wanted == "off" then
            self.logSetup:Want(wanted)
        else
            if self.fonts then
                self.output(self.fonts:Describe())
            end
            self.logSetup:Report()
        end
    elseif command == "check" then
        local lane = self.lanes:Check()
        if lane then
            local what = lane.caster .. "'s " .. lane.interrupt.name
            self.output(what .. " should now show on the bar, counting down. If it does not, tell the author.")
        else
            self.output("Target a player of a class with an interrupt first (not yourself), then /li check.")
        end
    elseif command == "fix" then
        self.logSetup:Fix()
    elseif command == "notes" then
        local on = rest:lower() == "on"
        self.notes(on)
        self.output(on and "Width notes on: saved at the next /reload, with your target's name." or "Width notes off.")
    elseif command == "help" then
        self:Help(rest:lower() == "dev")
    elseif command == "audit" then
        self.audit:Run()
    elseif command == "duel" then
        self:Duel()
    elseif command == "proto" then
        if rest:lower() == "widths" then
            local lines = self.lanes:Describe()
            self.output(#lines == 0 and "No lanes: target or focus an enemy player." or "Our lines and their widths:")
            for _, line in ipairs(lines) do
                self.output(line)
            end
        elseif rest:lower() == "test" then
            if not self.prototype:IsOpen() then
                self.prototype:Toggle()
            end
            self.watch:Test()
        elseif self.prototype:Toggle() then
            self.output("Prototype open: target a unit or show enemy nameplates, and watch its casts.")
        end
    elseif command == "clear" then
        self.model:Clear()
        self.feed:Clear()
        self.bar:Refresh()
    elseif command == "lock" or command == "unlock" then
        self:Lock(command == "lock")
    elseif command == "reset" then
        self.bar:ResetPosition()
        self.output("Position reset.")
    elseif command == "settings" then
        self.output(table.concat(Settings.Lines(self.settings()), ", "))
    elseif Settings.Knows(command) then
        local ok, reason = Settings.Set(self.settings(), command, rest)
        if ok then
            self.lanes:Rebuild() -- redraws the bar too
            self.options:Refresh()
            self.output(table.concat(Settings.Lines(self.settings()), ", "))
        else
            self.output(reason)
        end
    else
        self:Help()
    end
end
