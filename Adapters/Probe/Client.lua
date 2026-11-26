local _, ns = ...

-- Client port of the probe: every read the probe makes, behind guarded calls (Calls.lua).
-- Each method returns a list of { label, value } pairs; values may be nil or secret.
-- Uses: issecretvalue, GetTime, GetBuildInfo, IsInInstance, C_Secrets.*, C_ChatInfo.*, C_Spell.GetSpellName,
-- Unit* reads, GetPlayerInfoByGUID, UnitNameFromGUID, C_CombatText, C_LossOfControl, Enum.SecrecyLevel.
local Client = {}
Client.__index = Client
ns.ProbeClient = Client

local Calls = ns.ProbeCalls
local Get, In, Pair = Calls.Get, Calls.In, Calls.Pair

Client.PREFIX = "LINTPROBE"

function Client.New(api)
    return setmetatable({ api = api }, Client)
end

function Client:IsSecret(value)
    local check = self.api.issecretvalue
    if type(check) ~= "function" then
        return false
    end
    return check(value) == true
end

function Client:Now()
    local now = self.api.GetTime
    return type(now) == "function" and now() or 0
end

function Client:Static()
    local api = self.api
    return {
        Pair("version", Get(1, api.GetBuildInfo)),
        Pair("build", Get(2, api.GetBuildInfo)),
        Pair("interface", Get(4, api.GetBuildInfo)),
        Pair("instance", Get(2, api.IsInInstance)),
        Pair("aurasSecret", Get(1, In(api, "C_Secrets", "ShouldAurasBeSecret"))),
        Pair("cooldownsSecret", Get(1, In(api, "C_Secrets", "ShouldCooldownsBeSecret"))),
        Pair("chatLockdown", Get(1, In(api, "C_ChatInfo", "InChatMessagingLockdown"))),
        Pair("combat", Get(1, api.InCombatLockdown)),
        -- Why combat log lines do or do not come: whether the game sends them now, whether Blizzard's
        -- log window shows, and which of its filters is picked.
        Pair("logLines", Get(1, In(api, "C_CombatLog", "AreFilteredEventsEnabled"))),
        Pair(
            "logWindow",
            Get(1, function()
                return api.COMBATLOG:IsShown()
            end)
        ),
        Pair(
            "logFilter",
            Get(1, function()
                local saved = api.Blizzard_CombatLog_Filters
                return saved.filters[saved.currentFilter].name
            end)
        ),
    }
end

function Client:Enum()
    local levels = type(self.api.Enum) == "table" and self.api.Enum.SecrecyLevel
    if type(levels) ~= "table" then
        return { Pair("SecrecyLevel", Calls.MISSING) }
    end
    return {
        Pair("NeverSecret", levels.NeverSecret),
        Pair("AlwaysSecret", levels.AlwaysSecret),
        Pair("ContextuallySecret", levels.ContextuallySecret),
    }
end

function Client:Spell(id)
    local api = self.api
    return {
        Pair("name", Get(1, In(api, "C_Spell", "GetSpellName"), id)),
        Pair("cast", Get(1, In(api, "C_Secrets", "GetSpellCastSecrecy"), id)),
        Pair("aura", Get(1, In(api, "C_Secrets", "GetSpellAuraSecrecy"), id)),
        Pair("cooldown", Get(1, In(api, "C_Secrets", "GetSpellCooldownSecrecy"), id)),
    }
end

function Client:SpellName(id)
    return { Pair("spell", Get(1, In(self.api, "C_Spell", "GetSpellName"), id)) }
end

function Client:Power(unit)
    local api = self.api
    return {
        Pair("powerType", Get(2, api.UnitPowerType, unit)),
        Pair("power", Get(1, api.UnitPower, unit)),
        Pair("powerMax", Get(1, api.UnitPowerMax, unit)),
    }
end

function Client:Unit(unit)
    local api = self.api
    local pairs = {
        Pair("unit", unit),
        Pair("exists", Get(1, api.UnitExists, unit)),
        Pair("isPlayer", Get(1, api.UnitIsPlayer, unit)),
        Pair("canAttack", Get(1, api.UnitCanAttack, "player", unit)),
        Pair("name", Get(1, api.GetUnitName, unit, true)),
        Pair("class", Get(2, api.UnitClass, unit)),
        Pair("guid", Get(1, api.UnitGUID, unit)),
        Pair("level", Get(1, api.UnitLevel, unit)),
        Pair("castingSecret", Get(1, In(api, "C_Secrets", "ShouldUnitSpellCastingBeSecret"), unit)),
        Pair("identitySecret", Get(1, In(api, "C_Secrets", "ShouldUnitIdentityBeSecret"), unit)),
        Pair("casting", Get(1, api.UnitCastingInfo, unit)),
        Pair("castSpell", Get(9, api.UnitCastingInfo, unit)),
    }
    for _, pair in ipairs(self:Power(unit)) do
        pairs[#pairs + 1] = pair
    end
    return pairs
end

-- Who interrupted a cast: the GUID as the event gave it, and what the client says about it.
function Client:Interrupter(guid)
    local api = self.api
    return {
        Pair("by", guid),
        Pair("byClass", Get(2, api.GetPlayerInfoByGUID, guid)),
        Pair("byName", Get(6, api.GetPlayerInfoByGUID, guid)),
        Pair("byUnitName", Get(1, api.UnitNameFromGUID, guid)),
    }
end

-- What a UNIT_AURA update says about itself: how many auras were added, and the first one's spell.
function Client.AuraUpdate(_, info)
    return {
        Pair(
            "full",
            Get(1, function()
                return info.isFullUpdate
            end)
        ),
        Pair(
            "added",
            Get(1, function()
                return info.addedAuras and #info.addedAuras
            end)
        ),
        Pair(
            "addedSpell",
            Get(1, function()
                return info.addedAuras and info.addedAuras[1] and info.addedAuras[1].spellId
            end)
        ),
        Pair(
            "updated",
            Get(1, function()
                return info.updatedAuraInstanceIDs and #info.updatedAuraInstanceIDs
            end)
        ),
        Pair(
            "removed",
            Get(1, function()
                return info.removedAuraInstanceIDs and #info.removedAuraInstanceIDs
            end)
        ),
    }
end

function Client:CombatText()
    local read = In(self.api, "C_CombatText", "GetCurrentEventInfo") or self.api.GetCurrentCombatTextEventInfo
    return { Pair("a", Get(1, read)), Pair("b", Get(2, read)), Pair("c", Get(3, read)) }
end

function Client:LossOfControl()
    local api = self.api
    local data = Get(1, In(api, "C_LossOfControl", "GetActiveLossOfControlData"), 1)
    local function field(name)
        return Get(1, function()
            return data[name]
        end)
    end
    return {
        Pair("count", Get(1, In(api, "C_LossOfControl", "GetActiveLossOfControlDataCount"))),
        Pair("locType", field("locType")),
        Pair("spellID", field("spellID")),
        Pair("school", field("lockoutSchool")),
        Pair("duration", field("duration")),
    }
end

-- Sends one addon message on the channel the player has (instance group, raid, party, else a whisper
-- to themself) and reports what the client answered. Acceptance is not delivery: delivery shows as a
-- CHAT_MSG_ADDON line with this prefix.
function Client:SendTest(text)
    local api = self.api
    Get(1, In(api, "C_ChatInfo", "RegisterAddonMessagePrefix"), Client.PREFIX)
    local channel, target = "WHISPER", Get(1, api.GetUnitName, "player", true)
    if Get(1, api.IsInGroup, 2) == true then
        channel, target = "INSTANCE_CHAT", nil
    elseif Get(1, api.IsInRaid) == true then
        channel, target = "RAID", nil
    elseif Get(1, api.IsInGroup) == true then
        channel, target = "PARTY", nil
    end
    local send = In(api, "C_ChatInfo", "SendAddonMessage")
    return {
        Pair("channel", channel),
        Pair("result", Get(1, send, Client.PREFIX, text, channel, target)),
        Pair("chatLockdown", Get(1, In(api, "C_ChatInfo", "InChatMessagingLockdown"))),
    }
end
