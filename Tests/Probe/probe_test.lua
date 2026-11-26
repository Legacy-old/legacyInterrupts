local addonName, ns, Fake = ...

-- The probe over the real client adapter and a fake client: start, record, stop.
local function setup()
    local api = Fake.New()
    local frame = api.CreateFrame("Frame")
    frame:SetScript("OnEvent", function(_, event, ...)
        ns.OnLoad(api, frame)
        ns.probe:OnEvent(event, ...)
    end)
    ns.OnLoad(api, frame)
    frame:SetScript("OnEvent", function(_, event, ...)
        ns.probe:OnEvent(event, ...)
    end)
    return api, frame
end

local function session(api)
    return api.LegacyInterruptsDB.probe.sessions[1]
end

local function find(api, pattern)
    for _, line in ipairs(session(api).log) do
        if line:find(pattern) then
            return line
        end
    end
    return nil
end

local tests = {}

function tests.start_saves_a_snapshot_and_listens()
    local api, frame = setup()
    api.SlashCmdList.LEGACYINTERRUPTS("probe")
    assert(ns.probe:IsRunning())
    assert(frame.events.UNIT_SPELLCAST_SUCCEEDED and frame.events.UNIT_POWER_UPDATE)
    assert(find(api, "\tSTATIC\tversion=1.60.1\tbuild=70938\tinterface=16001\tinstance=none"))
    assert(find(api, "\tSPELL\t1766\tname=<missing>"), "C_Spell is absent in the fake")
    assert(find(api, "\tSEND\tstart\tchannel=WHISPER\tresult=0"))
    assert(api.sent[1].prefix == "LINTPROBE" and api.sent[1].target == "Legacy Lock")
    assert(addonName == "LegacyInterrupts")
end

function tests.a_secret_cast_is_recorded_without_touching_it()
    local api, frame = setup()
    ns.probe:Start()
    api.now = 101.5
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", Fake.SECRET, Fake.SECRET, Fake.SECRET, 7)
    assert(find(api, "^1%.50\tUNIT_SPELLCAST_SUCCEEDED\t<secret>\t<secret>\t<secret>\t7$"))
end

function tests.an_interrupted_cast_asks_who_did_it()
    local api, frame = setup()
    api.C_Spell = {
        GetSpellName = function(id)
            return id == 686 and "Shadow Bolt" or nil
        end,
    }
    function api.GetPlayerInfoByGUID(guid)
        assert(guid == "Player-1-00AB")
        return "Rogue", "ROGUE", "Orc", "Orc", 2, "Stabby", ""
    end
    ns.probe:Start()
    frame:Fire("UNIT_SPELLCAST_INTERRUPTED", "player", "cast-1", 686, "Player-1-00AB")
    local line = find(api, "UNIT_SPELLCAST_INTERRUPTED")
    assert(line:find("\tplayer\tcast%-1\t686\tPlayer%-1%-00AB\tspell=Shadow Bolt\tby=Player%-1%-00AB\t"), line)
    assert(line:find("byClass=ROGUE\tbyName=Stabby\tbyUnitName=<missing>$"), line)
end

function tests.a_secret_interrupter_is_passed_on_not_read()
    local api, frame = setup()
    function api.GetPlayerInfoByGUID()
        error("secret argument")
    end
    ns.probe:Start()
    frame:Fire("UNIT_SPELLCAST_INTERRUPTED", "party1", Fake.SECRET, Fake.SECRET, Fake.SECRET)
    local line = find(api, "UNIT_SPELLCAST_INTERRUPTED")
    assert(line:find("\tparty1\t<secret>\t<secret>\t<secret>\tby=<secret>\tbyClass=<error>\t"), line)
end

function tests.power_is_read_for_the_target_only()
    local api, frame = setup()
    function api.UnitPower(unit)
        return unit == "target" and 75 or 0
    end
    function api.UnitPowerType()
        return 3, "ENERGY"
    end
    ns.probe:Start()
    frame:Fire("UNIT_POWER_UPDATE", "target", "ENERGY")
    frame:Fire("UNIT_POWER_UPDATE", "nameplate9", "ENERGY")
    assert(find(api, "UNIT_POWER_UPDATE\ttarget\tENERGY\tpowerType=ENERGY\tpower=75\tpowerMax=<missing>$"))
    assert(not find(api, "nameplate9"))
    assert(session(api).counts.UNIT_POWER_UPDATE == 1)
end

function tests.refused_and_unknown_events_are_listed()
    local api, frame = setup()
    api.unknown.CHAT_MSG_SPELL_HOSTILEPLAYER_DAMAGE = true
    api.refused.COMBAT_LOG_MESSAGE = true
    ns.probe:Start()
    assert(find(api, "\tREFUSED\tCOMBAT_LOG_MESSAGE\tCHAT_MSG_SPELL_HOSTILEPLAYER_DAMAGE$"))
    assert(frame.events.UNIT_COMBAT)
end

function tests.stop_unregisters_and_tells_how_to_save()
    local api, frame = setup()
    ns.probe:Toggle()
    frame:Fire("UNIT_COMBAT", "player", "WOUND", "", Fake.SECRET, 1)
    ns.probe:Toggle()
    assert(not ns.probe:IsRunning())
    assert(next(frame.events) == nil)
    local lines = Fake.Lines(api)
    assert(lines[#lines] == "Type /reload to save it to disk.")
    local before = #session(api).log
    frame:Fire("UNIT_COMBAT", "player", "WOUND", "", 5, 1)
    assert(#session(api).log == before)
end

function tests.mark_notes_the_moment()
    local api = setup()
    ns.probe:Mark("too early")
    assert(Fake.Lines(api)[1] == "Not recording. /li probe starts.")
    ns.probe:Start()
    api.SlashCmdList.LEGACYINTERRUPTS("mark enemy kicked, nothing cast")
    assert(find(api, "\tMARK\tenemy kicked, nothing cast$"))
    assert(find(api, "\tSEND\tmark\t"))
end

function tests.only_three_sessions_are_kept()
    local api = setup()
    for _ = 1, 4 do
        ns.probe:Toggle()
        ns.probe:Toggle()
    end
    assert(#api.LegacyInterruptsDB.probe.sessions == 3)
end

return tests
