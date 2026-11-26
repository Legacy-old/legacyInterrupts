local _, ns = ...

-- Client port of the bar: time, zone, spell icons and timers.
-- Uses: GetTime, IsInInstance, C_Spell.GetSpellTexture (GetSpellTexture), C_Timer.After.
local Client = {}
Client.__index = Client
ns.BarClient = Client

local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

function Client.New(api)
    return setmetatable({ api = api }, Client)
end

function Client:Now()
    local now = self.api.GetTime
    return type(now) == "function" and now() or 0
end

function Client:InstanceType()
    local inInstance = self.api.IsInInstance
    if type(inInstance) ~= "function" then
        return "none"
    end
    local _, instanceType = inInstance()
    return instanceType or "none"
end

function Client:Texture(spellId)
    local spells = self.api.C_Spell
    local read = type(spells) == "table" and spells.GetSpellTexture or self.api.GetSpellTexture
    return type(read) == "function" and read(spellId) or UNKNOWN_ICON
end

-- Calls fn once after `seconds`. Without timers nothing is scheduled: the bar then redraws on the
-- next event or command instead.
function Client:After(seconds, fn)
    local timer = self.api.C_Timer
    if type(timer) == "table" and type(timer.After) == "function" then
        timer.After(seconds, fn)
    end
end
