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

-- A frame, texture or font string. A method the fake does not know records its arguments in
-- `calls`, so layout calls need no fakes and tests can read what was last set.
local Frame = {}
local frameMeta = {
    __index = function(_, key)
        return Frame[key] or function(self, ...)
            self.calls[key] = { n = select("#", ...), ... }
        end
    end,
}

local function newWidget(api, kind, parent, template)
    local widget = { api = api, kind = kind, parent = parent, template = template }
    widget.events, widget.scripts, widget.calls, widget.shown = {}, {}, {}, true
    return setmetatable(widget, frameMeta)
end

function Frame:CreateTexture()
    return newWidget(self.api, "Texture", self)
end

function Frame:CreateFontString()
    return newWidget(self.api, "FontString", self)
end

-- As in the client, a change of visibility runs OnShow or OnHide.
function Frame:SetShown(shown)
    shown = shown and true or false
    local changed = self.shown ~= shown
    self.shown = shown
    local script = changed and self.scripts[shown and "OnShow" or "OnHide"]
    if script then
        script(self)
    end
end

function Frame:Show()
    self:SetShown(true)
end

function Frame:Hide()
    self:SetShown(false)
end

function Frame:IsShown()
    return self.shown
end

function Frame:SetChecked(checked)
    self.checked = checked and true or false
end

function Frame:GetChecked()
    return self.checked
end

-- As in the client, setting a slider's value runs its OnValueChanged script.
function Frame:SetValue(value)
    local changed = self.value ~= value
    self.value = value
    if changed and self.scripts.OnValueChanged then
        self.scripts.OnValueChanged(self, value)
    end
end

function Frame:GetValue()
    return self.value
end

function Frame:SetText(text)
    self.text = text
end

function Frame:GetText()
    return self.text
end

-- Six units per character; a secret text has a secret width, as we expect of the client.
function Frame:GetStringWidth()
    if rawequal(self.text, Fake.SECRET) then
        return Fake.SECRET
    end
    if self.api.missingFonts and self.api.missingFonts[self.font] then
        return 0 -- a font file this client does not have
    end
    -- One of the addon's own fonts, loaded: its check letters measure as that font's must.
    local own = self.font and self.api.fontWidths and self.api.fontWidths[self.font]
    if own and own[self.text] then
        return own[self.text]
    end
    return type(self.text) == "string" and #self.text * 6 * (own and own.scale or 1) or 0
end

function Frame:SetFont(path)
    self.font = path
end

function Frame:GetPoint()
    local point = self.calls.SetPoint or {}
    return point[1], point[2], point[3], point[4], point[5]
end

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
    -- The game's error handler. In a test an error is a failure, unless the test puts its own here.
    api.geterrorhandler = function()
        return function(problem)
            error(problem, 0)
        end
    end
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
    function api.CreateFrame(kind, _, parent, template)
        local frame = newWidget(api, kind, parent, template)
        api.frames[#api.frames + 1] = frame
        return frame
    end
    api.UIParent = newWidget(api, "Frame")
    api.opened = {}
    api.Settings = {
        RegisterCanvasLayoutCategory = function(frame, title)
            return { ID = 7, frame = frame, title = title }
        end,
        RegisterAddOnCategory = function(category)
            api.category = category
        end,
        OpenToCategory = function(id)
            api.opened[#api.opened + 1] = id
        end,
    }
    api.timers = {}
    api.C_Timer = {
        After = function(seconds, fn)
            api.timers[#api.timers + 1] = { seconds = seconds, fn = fn }
        end,
    }
    function api.UnitCanAttack(_, unit)
        return api.hostile[unit]
    end
    api.hostile = { target = true, focus = true } -- who the tests target is an enemy unless they say otherwise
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
        IsAddOnLoaded = function(name)
            return api.loadedAddOns[name] == true
        end,
    }
    api.loadedAddOns = {}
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

-- Frames of one kind, in creation order; with `template`, only those made from it.
function Fake.Frames(api, kind, template)
    local found = {}
    for _, frame in ipairs(api.frames) do
        if frame.kind == kind and (not template or frame.template == template) then
            found[#found + 1] = frame
        end
    end
    return found
end

-- What the addon's own fonts (Presentation/Sealed/WidthMatch.lua) measure their check letters as;
-- any other text `scale` (default 1) times as wide as in the game's fonts.
function Fake.OwnFonts(ns, scale)
    local widths = {}
    for _, font in ipairs(ns.SealedWidthMatch.OWN) do
        widths[ns.SealedWidthMatch.FOLDER .. font.file] =
            { [font.wide] = 10 * font.ratio, [font.narrow] = 10, scale = scale }
    end
    return widths
end

-- Loads the addon into a fresh fake client and returns the client and the event frame.
-- `noOwnFonts`: the client does not load the addon's font files.
function Fake.Load(ns, addonName, noOwnFonts)
    local api = Fake.New()
    api.fontWidths = not noOwnFonts and Fake.OwnFonts(ns) or nil
    local frame = ns.Start(api)
    frame:Fire("ADDON_LOADED", addonName)
    return api, frame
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
