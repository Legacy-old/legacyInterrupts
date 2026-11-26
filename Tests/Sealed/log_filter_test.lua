local addonName, ns, Fake = ...
local LogFilter = ns.LogFilter

local MASKS = { hostilePlayers = 32078, hostileUnits = 32334, mine = 17681 }

-- Blizzard's saved table as the owner has it: two filters, the second picked.
local function saved()
    local function filter(name)
        return {
            name = name,
            quickButtonName = name,
            hasQuickButton = true,
            quickButtonDisplay = { solo = true, party = true, raid = true },
            settings = { lineColoring = true, lineColorPriority = 1, timestamp = true, hideBuffs = true },
            colors = { eventColoring = { SPELL_DAMAGE = { r = 0.5, g = 0.5, b = 0.5, a = 1 } }, unitColoring = {} },
            filters = { { eventList = { SWING_DAMAGE = true }, sourceFlags = { [17681] = true } }, { destFlags = {} } },
        }
    end
    return { currentFilter = 2, filters = { filter("My actions"), filter("What happened to me?") } }
end

local function load(table_)
    local api = Fake.New()
    api.Blizzard_CombatLog_Filters = table_
    api.COMBATLOG_FILTER_HOSTILE_PLAYERS, api.COMBATLOG_FILTER_HOSTILE_UNITS = 32078, 32334
    api.COMBATLOG_FILTER_MINE = 17681
    local frame = ns.Start(api)
    frame:Fire("ADDON_LOADED", addonName)
    return api, frame, api.SlashCmdList.LEGACYINTERRUPTS
end

local tests = {}

function tests.install_adds_a_third_filter_and_picks_it()
    local table_ = saved()
    local before = table_.filters[1].colors.eventColoring
    local ok, previous = LogFilter.Install(table_, MASKS)
    assert(ok == true and previous == "What happened to me?")
    assert(#table_.filters == 3 and table_.currentFilter == 3 and LogFilter.IsCurrent(table_))
    assert(table_.filters[1].name == "My actions" and table_.filters[1].colors.eventColoring == before)
    assert(table_.filters[1].settings.lineColorPriority == 1, "the owner's filters are untouched")
end

function tests.the_filter_passes_enemy_casts_and_colours_by_event()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    local ours = table_.filters[3]
    assert(ours.name == "Interrupts" and ours.settings.hideBuffs == true, "built on a copy of theirs")
    assert(ours.settings.timestamp == false, "the bar shows the age itself")
    assert(ours.settings.braces == true and ours.settings.unitColoring == true and ours.settings.spellBraces == false)
    local first, second = ours.filters[1], ours.filters[2]
    assert(first.sourceFlags[32078] == true and first.sourceFlags[32334] == true and first.destFlags == nil)
    assert(first.eventList.SPELL_CAST_SUCCESS == true and first.eventList.SPELL_INTERRUPT == true)
    assert(first.eventList.SWING_DAMAGE == nil)
    assert(second.destFlags[17681] == true, "Blizzard indexes filters[2].destFlags")
    assert(ours.settings.lineColoring == true and ours.settings.lineColorPriority == 3)
    local cast = ours.colors.eventColoring.SPELL_CAST_SUCCESS
    assert(cast.r == 1 and math.abs(cast.g - 128 / 255) < 1e-9 and cast.b == 0 and cast.a == 1)
    assert(ours.colors.eventColoring.SPELL_MISSED_RESIST.g == 1 and ours.colors.eventColoring.SPELL_DAMAGE == nil)
end

function tests.the_text_settings_never_come_from_the_players_filter()
    local table_ = saved()
    for _, filter in ipairs(table_.filters) do
        filter.settings = { braces = false, timestamp = true, fullText = true, unitColoring = false }
    end
    LogFilter.Install(table_, MASKS)
    local settings = table_.filters[3].settings
    for key, value in pairs(LogFilter.SETTINGS) do
        assert(settings[key] == value, key)
    end
    assert(table_.filters[1].settings.braces == false, "theirs stay theirs")
end

function tests.a_changed_filter_is_not_sound_and_is_rebuilt()
    local table_ = saved()
    assert(LogFilter.Sound(table_) == true, "not installed: nothing to repair")
    LogFilter.Install(table_, MASKS)
    assert(LogFilter.Sound(table_) == true and LogFilter.Refresh(table_, MASKS) == false)
    table_.filters[3].settings.braces = false
    assert(LogFilter.Sound(table_) == false)
    assert(LogFilter.Refresh(table_, MASKS) == true and table_.filters[3].settings.braces == true)
    table_.filters[3].filters[1].eventList.SPELL_CAST_SUCCESS = false
    assert(LogFilter.Sound(table_) == false)
    table_.filters[3].filters[1].eventList.SPELL_CAST_SUCCESS = true
    table_.filters[3].legacyInterruptsVersion = 3
    assert(LogFilter.Sound(table_) == false, "an older version")
end

function tests.a_second_install_rebuilds_in_place()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    table_.currentFilter = 1
    local ok, previous = LogFilter.Install(table_, MASKS)
    assert(ok and previous == "My actions" and #table_.filters == 3 and table_.currentFilter == 3)
    ok, previous = LogFilter.Install(table_, MASKS)
    assert(ok and previous == nil, "ours was already picked: nothing to remember")
end

function tests.remove_takes_it_out_and_picks_the_old_one()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    assert(LogFilter.Remove(table_, "What happened to me?") == true)
    assert(#table_.filters == 2 and table_.currentFilter == 2 and LogFilter.Find(table_) == nil)
    assert(LogFilter.Remove(table_, "What happened to me?") == false)
end

function tests.it_refuses_without_a_table_or_the_constants()
    local ok, reason = LogFilter.Install(nil, MASKS)
    assert(ok == false and reason == "the game has no saved combat log filters yet")
    ok, reason = LogFilter.Install(saved(), { mine = 17681 })
    assert(ok == false and reason == "the game's combat log constants are missing")
end

function tests.a_colour_names_its_kind()
    assert(LogFilter.KindOf({ 255, 128, 0 }) == "cast")
    assert(LogFilter.KindOf({ 254, 129, 0 }) == "cast", "one step of rounding either way")
    assert(LogFilter.KindOf({ 255, 0, 255 }) == "interrupt landed")
    assert(LogFilter.KindOf({ 124, 128, 131 }) == nil)
end

function tests.log_on_waits_for_the_reload_then_writes()
    local table_ = saved()
    local api, frame, slash = load(table_)
    slash("log on")
    assert(#table_.filters == 2, "nothing is written during the session")
    assert(api.LegacyInterruptsDB.logFilter.pending == "on")
    local lines = Fake.Lines(api)
    assert(lines[#lines] == "Type /reload now.")
    frame:Fire("PLAYER_LOGOUT")
    assert(#table_.filters == 3 and table_.currentFilter == 3)
    assert(api.LegacyInterruptsDB.logFilter.pending == nil)
    assert(api.LegacyInterruptsDB.logFilter.previous == "What happened to me?")
end

function tests.log_off_puts_it_back_at_the_next_reload()
    local table_ = saved()
    local api, frame, slash = load(table_)
    slash("log on")
    frame:Fire("PLAYER_LOGOUT")
    slash("log")
    assert(Fake.Lines(api)[#api.messages] == "Combat log filter: on.")
    slash("log on")
    assert(Fake.Lines(api)[#api.messages] == "The combat log filter is already on.")
    slash("log off")
    slash("log")
    assert(Fake.Lines(api)[#api.messages] == "Combat log filter: on, off at the next /reload.")
    frame:Fire("PLAYER_LOGOUT")
    assert(#table_.filters == 2 and table_.currentFilter == 2)
    assert(api.LegacyInterruptsDB.logFilter.previous == nil)
end

function tests.a_logout_without_a_request_writes_nothing()
    local table_ = saved()
    local _, frame = load(table_)
    frame:Fire("PLAYER_LOGOUT")
    assert(#table_.filters == 2 and table_.currentFilter == 2)
end

function tests.lines_are_labelled_by_kind_and_duel_warns_when_it_is_off()
    local table_ = saved()
    local api, frame, slash = load(table_)
    slash("duel")
    local warned = false
    for _, line in ipairs(Fake.Lines(api)) do
        warned = warned or line:find("^No combat log lines of enemies will come") ~= nil
    end
    assert(warned)
    frame:Fire("COMBAT_LOG_MESSAGE", Fake.SECRET, 1, 128 / 255, 0, 0)
    assert(ns.prototype.log.lines[1].facts.text == "#1  CAST  rgb 255 128 0  width sealed  0s ago")
end

local CAST = { 1, 128 / 255, 0 }

local function castLine(frame, text)
    frame:Fire("COMBAT_LOG_MESSAGE", text, CAST[1], CAST[2], CAST[3], 0)
end

local function shown()
    local texts = {}
    for index, line in ipairs(ns.prototype.log.lines) do
        if type(line.text.text) == "string" and line.text.text ~= "" then
            texts[index] = line.text.text
        end
    end
    return table.concat(texts, "|")
end

function tests.a_replayed_line_is_not_a_cast()
    local _, frame, slash = load(saved())
    slash("proto")
    frame:Fire("COMBAT_LOG_MESSAGE", "old Counterspell", CAST[1], CAST[2], CAST[3], 1)
    assert(shown() == "")
    castLine(frame, "Counterspell")
    assert(shown() == "Counterspell")
end

function tests.a_cast_with_a_cast_time_stays_off_the_feed()
    local api, frame, slash = load(saved())
    slash("proto")
    api.now = 700
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast", Fake.SECRET)
    api.now = 700.2
    castLine(frame, "Frostbolt")
    assert(shown() == "", "the event came first: the line never shows")
    api.now = 705
    castLine(frame, "Counterspell")
    assert(shown() == "Counterspell", "no event near it: an instant")
end

function tests.a_line_that_came_before_its_cast_event_is_taken_back()
    local api, frame, slash = load(saved())
    slash("proto")
    api.now = 800
    castLine(frame, "Counterspell")
    api.now = 810
    castLine(frame, "Blizzard")
    assert(shown() == "Blizzard|Counterspell")
    api.now = 810.3
    frame:Fire("UNIT_SPELLCAST_CHANNEL_START", "target", "cast", Fake.SECRET)
    assert(shown() == "Counterspell", "the channel's line is gone, the older instant stays")
end

function tests.lines_of_other_kinds_are_never_hidden()
    local api, frame, slash = load(saved())
    slash("proto")
    api.now = 900
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast", Fake.SECRET)
    frame:Fire("COMBAT_LOG_MESSAGE", "interrupted", 1, 0, 1, 0)
    frame:Fire("COMBAT_LOG_MESSAGE", "someone else's filter", 0.5, 0.5, 0.5, 0)
    assert(shown() == "someone else's filter|interrupted")
end

function tests.an_older_filter_is_rebuilt_at_logout_without_being_asked()
    local table_ = saved()
    local _, frame, slash = load(table_)
    slash("log on")
    frame:Fire("PLAYER_LOGOUT")
    local ours = table_.filters[3]
    assert(ours.legacyInterruptsVersion == LogFilter.VERSION and ours.filters[1].eventList.SPELL_CAST_START == nil)
    ours.legacyInterruptsVersion = nil
    ours.filters[1].eventList.SPELL_CAST_START = true
    table_.currentFilter = 1
    frame:Fire("PLAYER_LOGOUT")
    assert(table_.filters[3].filters[1].eventList.SPELL_CAST_START == nil, "rebuilt")
    assert(table_.currentFilter == 1 and #table_.filters == 3, "the picked filter is left alone")
    local same = table_.filters[3]
    frame:Fire("PLAYER_LOGOUT")
    assert(table_.filters[3] == same, "up to date: untouched")
end

return tests
