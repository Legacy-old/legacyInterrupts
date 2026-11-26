local _, ns = ...
local Settings = ns.Settings

local tests = {}

function tests.nothing_saved_gives_the_defaults()
    local settings = Settings.Normalize(nil)
    assert(settings.size == 40 and settings.columns == 8 and settings.padding == 2)
    assert(settings.growUp == true and settings.names == "on" and settings.showUnused == false)
    assert(settings.locked == false and settings.world == true and settings.battleground == true)
    assert(settings.position == nil and next(settings.disabled) == nil)
end

function tests.saved_values_survive_and_bad_ones_are_repaired()
    local saved = { size = 500, columns = "many", names = true, position = { point = "CENTER" } }
    local settings = Settings.Normalize(saved)
    assert(settings == saved, "repaired in place, so the saved table stays the live one")
    assert(settings.size == 100 and settings.columns == 8 and settings.names == "on", "the old switch")
    assert(settings.position == nil)
end

function tests.a_whole_position_is_kept()
    local position = { point = "TOP", relativePoint = "BOTTOM", x = 3, y = -4 }
    assert(Settings.Normalize({ position = position }).position == position)
end

function tests.numbers_are_set_within_their_range()
    local settings = Settings.Normalize(nil)
    assert(Settings.Set(settings, "size", "32.7") == true and settings.size == 32)
    local ok, reason = Settings.Set(settings, "columns", "0")
    assert(ok == false and reason == "columns takes a number from 1 to 20")
    assert(settings.columns == 8)
    ok, reason = Settings.Set(settings, "padding", "wide")
    assert(ok == false and reason == "padding takes a number from 0 to 20")
end

function tests.switches_take_their_two_words()
    local settings = Settings.Normalize(nil)
    assert(Settings.Set(settings, "grow", "DOWN") == true and settings.growUp == false)
    assert(Settings.Set(settings, "unused", "on") == true and settings.showUnused == true)
    assert(Settings.Set(settings, "bg", "off") == true and settings.battleground == false)
    local ok, reason = Settings.Set(settings, "names", "yes")
    assert(ok == false and reason == "names takes auto, on or off")
    assert(Settings.Set(settings, "names", "Off") == true and settings.names == "off")
    assert(Settings.Normalize({ names = "sometimes" }).names == "on")
    assert(Settings.Set(settings, "colour", "red") == false)
    assert(Settings.Knows("grow") and not Settings.Knows("colour"))
end

function tests.lines_read_back_as_commands()
    local lines = Settings.Lines(Settings.Normalize(nil))
    local expected = "size 40, columns 8, padding 2, grow up, names on, unused off, world on, bg on, track both"
        .. ", feed off, feedrows 5, feedtime 30, minimap on"
    assert(table.concat(lines, ", ") == expected)
end

function tests.values_read_back_as_text()
    local settings = Settings.Normalize({ size = 99 })
    assert(Settings.Get(settings, "size") == "99")
    assert(Settings.Get(settings, "grow") == "up" and Settings.Get(settings, "names") == "on")
    assert(Settings.Option("size").label == "Icon size" and Settings.Option("locked").on == "on")
end

function tests.players_creatures_or_both()
    local settings = Settings.Normalize(nil)
    assert(settings.track == "both")
    assert(Settings.Tracks(settings, "player") and Settings.Tracks(settings, "npc"))
    assert(Settings.Set(settings, "track", "players") == true)
    assert(Settings.Tracks(settings, "player") and not Settings.Tracks(settings, "npc"))
    assert(Settings.Set(settings, "track", "npcs") == true)
    assert(not Settings.Tracks(settings, "player") and Settings.Tracks(settings, "npc"))
    assert(Settings.Tracks(settings, nil), "a unit of unknown kind is never dropped")
    local ok, reason = Settings.Set(settings, "track", "pets")
    assert(ok == false and reason == "track takes both, players or npcs")
end

function tests.the_earlier_default_for_names_becomes_always_once()
    local old = Settings.Normalize({ names = "auto" })
    assert(old.names == "on" and old.version == 2)
    old.names = "auto"
    assert(Settings.Normalize(old).names == "auto", "chosen after the change: kept")
    assert(Settings.Normalize({ names = "off" }).names == "off")
end

function tests.an_interrupt_can_be_left_off()
    local settings = Settings.Normalize(nil)
    assert(Settings.IsTracked(settings, "kick"))
    Settings.SetTracked(settings, "kick", false)
    assert(not Settings.IsTracked(settings, "kick") and settings.disabled.kick == true)
    Settings.SetTracked(settings, "kick", true)
    assert(Settings.IsTracked(settings, "kick") and settings.disabled.kick == nil)
end

return tests
