local _, ns = ...
local Events = ns.ProbeEvents

local tests = {}

function tests.power_and_auras_only_for_watched_units()
    assert(Events.Keep("UNIT_POWER_UPDATE", "target", "P"))
    assert(Events.Keep("UNIT_AURA", "player", "P"))
    assert(not Events.Keep("UNIT_POWER_FREQUENT", "nameplate4", "P"))
    assert(not Events.Keep("UNIT_POWER_UPDATE", "<secret>", "P"))
end

function tests.group_members_casts_are_left_out()
    assert(not Events.Keep("UNIT_SPELLCAST_SUCCEEDED", "raid12", "P"))
    assert(not Events.Keep("UNIT_SPELLCAST_START", "party1", "P"))
    assert(not Events.Keep("UNIT_COMBAT", "raidpet3", "P"))
    assert(Events.Keep("UNIT_SPELLCAST_SUCCEEDED", "nameplate2", "P"))
    assert(Events.Keep("UNIT_SPELLCAST_SUCCEEDED", "<secret>", "P"))
end

function tests.an_interrupted_group_member_is_kept()
    assert(Events.Keep("UNIT_SPELLCAST_INTERRUPTED", "party1", "P"))
    assert(Events.Keep("UNIT_SPELLCAST_CHANNEL_STOP", "raid3", "P"))
    assert(Events.EndedEarly("UNIT_SPELLCAST_INTERRUPTED"))
    assert(not Events.EndedEarly("UNIT_SPELLCAST_STOP"))
end

function tests.only_our_own_addon_messages()
    assert(Events.Keep("CHAT_MSG_ADDON", "P", "P"))
    assert(not Events.Keep("CHAT_MSG_ADDON", "DBM", "P"))
end

function tests.the_combat_log_event_is_never_registered()
    for _, event in ipairs(Events.LIST) do
        assert(event ~= "COMBAT_LOG_EVENT_UNFILTERED" and event ~= "COMBAT_LOG_EVENT")
    end
end

return tests
