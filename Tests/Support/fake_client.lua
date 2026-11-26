-- Fake WoW client for offline tests: just enough of frames, chat, time and secret values for what
-- LegacyInterrupts uses. This proves wiring and logic only; it says nothing about the real client.
local Fake = {}

-- Stands in for a secret value: the fake issecretvalue recognises it, and any code that compares,
-- measures or concatenates it instead of asking first fails the test.
Fake.SECRET = setmetatable({}, {
    __eq = function()
        error("compared a secret value")
    end,
    __concat = function()
        error("concatenated a secret value")
    end,
    __len = function()
        error("measured a secret value")
    end,
    __tostring = function()
        error("converted a secret value to text")
    end,
})

local Frame = {}
Frame.__index = Frame

function Frame:RegisterEvent(event)
    if self.api.refused[event] then
        error("cannot register " .. event)
    end
    self.events[event] = true
end

function Frame:UnregisterEvent(event)
    self.events[event] = nil
end

function Frame:SetScript(name, handler)
    self.scripts[name] = handler
end

-- Delivers an event as the client would: only to a frame that registered it.
function Frame:Fire(event, ...)
    if self.events[event] and self.scripts.OnEvent then
        self.scripts.OnEvent(self, event, ...)
    end
end

function Fake.New()
    local api = { messages = {}, frames = {}, refused = {}, unknown = {}, sent = {}, now = 100 }
    api.SlashCmdList = {}
    api.DEFAULT_CHAT_FRAME = {
        AddMessage = function(_, text)
            api.messages[#api.messages + 1] = text
        end,
    }
    function api.issecretvalue(value)
        return rawequal(value, Fake.SECRET)
    end
    function api.GetTime()
        return api.now
    end
    function api.CreateFrame()
        local frame = setmetatable({ api = api, events = {}, scripts = {} }, Frame)
        api.frames[#api.frames + 1] = frame
        return frame
    end
    function api.GetBuildInfo()
        return "1.60.1", "70938", "Nov 15 2026", 16001
    end
    function api.IsInInstance()
        return false, "none"
    end
    function api.GetUnitName(unit)
        return unit == "player" and "Legacy Lock" or nil
    end
    api.C_AddOns = {
        GetAddOnMetadata = function(_, field)
            return field == "Version" and "0.1.0" or nil
        end,
    }
    api.C_EventUtils = {
        IsEventValid = function(event)
            return not api.unknown[event]
        end,
    }
    api.C_ChatInfo = {
        RegisterAddonMessagePrefix = function()
            return true
        end,
        SendAddonMessage = function(prefix, text, channel, target)
            api.sent[#api.sent + 1] = { prefix = prefix, text = text, channel = channel, target = target }
            return 0
        end,
    }
    return api
end

-- Chat lines without the addon's coloured prefix.
function Fake.Lines(api)
    local lines = {}
    for index, text in ipairs(api.messages) do
        lines[index] = (text:gsub("^|c%x%x%x%x%x%x%x%x.-|r: ", ""))
    end
    return lines
end

return Fake
