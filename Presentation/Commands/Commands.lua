local _, ns = ...

-- The /li slash command.
-- Ports: probe (Toggle, Mark), model (Test, Clear), bar (Refresh, ResetPosition), settings() returning
-- the settings table, output(text); version is the TOC version.
local Commands = {}
Commands.__index = Commands
ns.Commands = Commands

local Settings = ns.Settings

function Commands.New(deps, output)
    return setmetatable({
        probe = deps.probe,
        model = deps.model,
        bar = deps.bar,
        settings = deps.settings,
        version = deps.version,
        output = output,
    }, Commands)
end

function Commands:Help()
    self.output("/li test: put every interrupt on the bar; /li clear: empty it")
    self.output("/li lock, /li unlock (drag the handle), /li reset (position)")
    self.output("/li <setting> <value>, /li settings lists them")
    self.output("/li probe, /li mark <note>: record what the client reports")
    self.output("/li version")
end

function Commands:Lock(locked)
    self.settings().locked = locked
    self.bar:Refresh()
    self.output(locked and "Locked." or "Unlocked: drag the handle.")
end

function Commands:Handle(message)
    local text = (message or ""):match("^%s*(.-)%s*$")
    local command, rest = text:match("^(%S*)%s*(.*)$")
    command = command:lower()
    if command == "probe" then
        self.probe:Toggle()
    elseif command == "mark" then
        self.probe:Mark(rest ~= "" and rest or "mark")
    elseif command == "version" then
        self.output("version " .. self.version)
    elseif command == "test" then
        self.model:Test()
        self.bar:Refresh()
    elseif command == "clear" then
        self.model:Clear()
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
            self.bar:Refresh()
            self.output(table.concat(Settings.Lines(self.settings()), ", "))
        else
            self.output(reason)
        end
    else
        self:Help()
    end
end
