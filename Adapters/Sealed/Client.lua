local _, ns = ...

-- Client port of the sealed-id prototype. A value that may be secret is only handed on to a client
-- function that accepts secrets (C_Spell.GetSpellName, GetSpellTexture); it is never inspected here.
-- Uses: issecretvalue, GetTime, UnitCanAttack, C_Spell.GetSpellName, C_Spell.GetSpellTexture,
-- C_CombatLog.AreFilteredEventsEnabled, SetFilteredEventsEnabled, the COMBATLOG window,
-- Blizzard_CombatLog_Filters, COMBATLOG_FILTER_HOSTILE_PLAYERS, _HOSTILE_UNITS, _MINE,
-- TEXT_MODE_A_STRING_*, ACTION_SPELL_CAST_SUCCESS, UNIT_YOU_DEST, C_AddOns.IsAddOnLoaded.
local Client = {}
Client.__index = Client
ns.SealedClient = Client

function Client.New(api)
    return setmetatable({ api = api }, Client)
end

function Client:IsSecret(value)
    local check = self.api.issecretvalue
    return type(check) == "function" and check(value) == true
end

function Client:Now()
    local now = self.api.GetTime
    return type(now) == "function" and now() or 0
end

-- "yes", "no", or "sealed" when the client will not say.
function Client:Hostile(unit)
    local canAttack = self.api.UnitCanAttack
    if type(canAttack) ~= "function" then
        return "yes"
    end
    local answer = canAttack("player", unit)
    if self:IsSecret(answer) then
        return "sealed"
    end
    return answer and "yes" or "no"
end

-- The whole name of a unit when it is a player and the client says so plainly, else nil.
function Client:PlayerName(unit)
    local api = self.api
    if type(api.UnitIsPlayer) ~= "function" or type(api.GetUnitName) ~= "function" then
        return nil
    end
    local isPlayer = api.UnitIsPlayer(unit)
    if self:IsSecret(isPlayer) or not isPlayer then
        return nil
    end
    return self:Name(unit)
end

-- GetUnitName is the game's own Lua and compares the realm inside: on a hidden name it raises
-- (docs/combat-log-alignment.md). Called guarded; a name it will not give is no name.
function Client:Name(unit)
    local ok, name = pcall(self.api.GetUnitName, unit, true)
    if not ok or self:IsSecret(name) or type(name) ~= "string" or name == "" then
        return nil
    end
    return name
end

-- The name of a unit's pet ("targetpet"), or nil when it has none or the client hides it.
function Client:PetName(unit)
    local api = self.api
    if type(api.UnitExists) ~= "function" or type(api.GetUnitName) ~= "function" then
        return nil
    end
    local pet = unit .. "pet"
    local exists = api.UnitExists(pet)
    if self:IsSecret(exists) or not exists then
        return nil
    end
    return self:Name(pet)
end

-- A unit's class token ("MAGE"), or nil when the client hides it.
function Client:ClassOf(unit)
    local read = self.api.UnitClass
    if type(read) ~= "function" then
        return nil
    end
    local _, class = read(unit)
    if self:IsSecret(class) or type(class) ~= "string" then
        return nil
    end
    return class
end

-- Combat log lines only come while the game's filtered events are on, which Blizzard's combat log
-- turns on and off with its own window. KeepLines(true) turns them on if they are off;
-- KeepLines(false) turns them off again only if we turned them on and Blizzard's window is not
-- showing. The way GangWinrate does it (LogSetup.lua:259-279). The filter itself is never touched.
function Client:KeepLines(on)
    local log = self.api.C_CombatLog
    if
        type(log) ~= "table"
        or type(log.AreFilteredEventsEnabled) ~= "function"
        or type(log.SetFilteredEventsEnabled) ~= "function"
    then
        return
    end
    if on then
        if log.AreFilteredEventsEnabled() == false then
            log.SetFilteredEventsEnabled(true)
            self.linesEnabledByUs = true
        end
        return
    end
    local window = self.api.COMBATLOG
    local showing = type(window) == "table" and type(window.IsShown) == "function" and window:IsShown() == true
    if self.linesEnabledByUs and not showing then
        log.SetFilteredEventsEnabled(false)
    end
    self.linesEnabledByUs = false
end

-- Blizzard's saved combat log filters (the table the game writes to disk and reads as its combat log
-- loads), or nil. Edited only at logout, by Application/Sealed/LogSetup.lua.
function Client:LogFilters()
    return self.api.Blizzard_CombatLog_Filters
end

-- The client's own strings for writing a cast line (Blizzard_CombatLog.lua builds every line from
-- them), or nil when one is missing: the candidates are then built from our own guess.
-- The same list in LegacyECDC and LegacyIncomingCC (docs/combat-log-alignment.md).
local LOG_STRINGS = {
    format = "TEXT_MODE_A_STRING_2",
    source = "TEXT_MODE_A_STRING_SOURCE_UNIT",
    dest = "TEXT_MODE_A_STRING_DEST_UNIT",
    spell = "TEXT_MODE_A_STRING_SPELL",
    action = "TEXT_MODE_A_STRING_ACTION",
    braceUnit = "TEXT_MODE_A_STRING_BRACE_UNIT",
    cast = "ACTION_SPELL_CAST_SUCCESS",
    you = "UNIT_YOU_DEST",
}

function Client:LogStrings()
    local strings = {}
    for key, global in pairs(LOG_STRINGS) do
        local value = self.api[global]
        if self:IsSecret(value) or type(value) ~= "string" or value == "" then
            return nil
        end
        strings[key] = value
    end
    return strings
end

-- Whether another addon is running (LegacyECDC and LegacyIncomingCC share our combat log filter).
function Client:AddonLoaded(name)
    local addOns = self.api.C_AddOns
    if type(addOns) ~= "table" or type(addOns.IsAddOnLoaded) ~= "function" then
        return false
    end
    return addOns.IsAddOnLoaded(name) and true or false
end

-- The client's unit masks for combat log filters.
function Client:LogMasks()
    local api = self.api
    return {
        hostilePlayers = api.COMBATLOG_FILTER_HOSTILE_PLAYERS,
        hostileUnits = api.COMBATLOG_FILTER_HOSTILE_UNITS,
        mine = api.COMBATLOG_FILTER_MINE,
    }
end

local function spellRead(api, name)
    local spells = api.C_Spell
    local read = type(spells) == "table" and spells[name]
    return type(read) == "function" and read or nil
end

-- The spell's name as the client gives it for this id: possibly secret, only good for SetText.
-- Second result false when the client has no such function.
function Client:NameOf(id)
    local read = spellRead(self.api, "GetSpellName")
    if not read then
        return nil, false
    end
    return read(id), true
end

-- Likewise the icon, only good for SetTexture.
function Client:TextureOf(id)
    local read = spellRead(self.api, "GetSpellTexture")
    if not read then
        return nil, false
    end
    return read(id), true
end
