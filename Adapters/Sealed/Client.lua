local _, ns = ...

-- Client port of the sealed-id prototype. A value that may be secret is only handed on to a client
-- function that accepts secrets (C_Spell.GetSpellName, GetSpellTexture); it is never inspected here.
-- Uses: issecretvalue, GetTime, UnitCanAttack, C_Spell.GetSpellName, C_Spell.GetSpellTexture,
-- C_CombatLog.AreFilteredEventsEnabled, SetFilteredEventsEnabled, the COMBATLOG window,
-- Blizzard_CombatLog_Filters, COMBATLOG_FILTER_HOSTILE_PLAYERS, _HOSTILE_UNITS, _MINE.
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
    local name = api.GetUnitName(unit, true)
    if self:IsSecret(name) or type(name) ~= "string" or name == "" then
        return nil
    end
    return name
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
