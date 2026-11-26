local addonName, ns, Fake = ...

-- The composition root: loading, the slash command, and event routing.
local tests = {}

function tests.offline_there_is_no_frame()
    assert(ns.frame == nil)
end

function tests.it_waits_for_its_own_addon_loaded()
    local api = Fake.New()
    local frame = ns.Start(api)
    frame:Fire("ADDON_LOADED", "SomethingElse")
    assert(api.SlashCmdList.LEGACYINTERRUPTS == nil)
    frame:Fire("ADDON_LOADED", addonName)
    assert(type(api.SlashCmdList.LEGACYINTERRUPTS) == "function")
    assert(api.SLASH_LEGACYINTERRUPTS1 == "/li")
    assert(type(api.LegacyInterruptsDB.probe.sessions) == "table")
    assert(frame.events.ADDON_LOADED == nil)
end

function tests.events_reach_the_probe_once_it_records()
    local api = Fake.New()
    local frame = ns.Start(api)
    frame:Fire("ADDON_LOADED", addonName)
    api.SlashCmdList.LEGACYINTERRUPTS("probe")
    frame:Fire("UNIT_COMBAT", "player", "WOUND", "", 12, 1)
    assert(api.LegacyInterruptsDB.probe.sessions[1].counts.UNIT_COMBAT == 1)
end

function tests.the_command_explains_itself_and_knows_the_version()
    local api = Fake.New()
    local frame = ns.Start(api)
    frame:Fire("ADDON_LOADED", addonName)
    api.SlashCmdList.LEGACYINTERRUPTS("help")
    local shown = #api.messages
    api.SlashCmdList.LEGACYINTERRUPTS("help dev")
    api.SlashCmdList.LEGACYINTERRUPTS("  VERSION ")
    local lines = Fake.Lines(api)
    assert(lines[1]:find("^/li: open the options"))
    assert(lines[2]:find("^/li test") and lines[5]:find("^/li check"))
    for index = 1, shown do
        assert(not lines[index]:find("probe") and not lines[index]:find("audit"), "testing commands are apart")
    end
    assert(lines[shown + 1]:find("^/li notes on") and lines[shown + 2]:find("^/li probe"))
    assert(lines[#lines] == "version 0.1.0", "the fake client's metadata")
end

function tests.every_interrupt_id_maps_back()
    local ids = ns.Interrupts.Ids()
    assert(#ids == 22)
    for _, id in ipairs(ids) do
        assert(ns.Interrupts.ById(id).cooldown > 0)
    end
    assert(ns.Interrupts.ById(1769).key == "kick")
    assert(ns.Interrupts.ById(133) == nil)
end

return tests
