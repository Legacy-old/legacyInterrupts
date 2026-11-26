local _, ns = ...
local Settings = ns.Settings

local tests = {}

function tests.nothing_saved_gives_the_defaults()
    local settings = Settings.Normalize(nil)
    assert(settings.size == 40 and settings.columns == 8 and settings.padding == 2)
    assert(settings.growUp == true and settings.names == false and settings.showUnused == false)
    assert(settings.locked == false and settings.world == true and settings.battleground == true)
    assert(settings.position == nil)
end

function tests.saved_values_survive_and_bad_ones_are_repaired()
    local saved = { size = 500, columns = "many", names = true, position = { point = "CENTER" } }
    local settings = Settings.Normalize(saved)
    assert(settings == saved, "repaired in place, so the saved table stays the live one")
    assert(settings.size == 100 and settings.columns == 8 and settings.names == true)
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
    assert(ok == false and reason == "names takes on or off")
    assert(Settings.Set(settings, "colour", "red") == false)
    assert(Settings.Knows("grow") and not Settings.Knows("locked"))
end

function tests.lines_read_back_as_commands()
    local lines = Settings.Lines(Settings.Normalize(nil))
    assert(
        table.concat(lines, ", ") == "size 40, columns 8, padding 2, grow up, names off, unused off, world on, bg on"
    )
end

return tests
