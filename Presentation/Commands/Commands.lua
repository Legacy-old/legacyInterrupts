local _, ns = ...

-- The /li slash command.
-- Ports: probe (Toggle, Mark), output(text); version is the TOC version.
local Commands = {}
Commands.__index = Commands
ns.Commands = Commands

function Commands.New(deps, output)
    return setmetatable({ probe = deps.probe, version = deps.version, output = output }, Commands)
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
    else
        self.output("/li probe: start or stop recording what the client reports")
        self.output("/li mark <note>: note a moment while recording")
        self.output("/li version")
    end
end
