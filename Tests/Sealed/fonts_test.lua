local addonName, ns, Fake = ...

-- The fonts lines are measured in (D-34): the addon's own when all four load, else the game's. The
-- fake measures six units a character in the game's fonts and cannot clip: this proves which fonts
-- are used, what is measured again when they change, and what the player is told.
local CAST = { 1, 128 / 255, 0 }
local tests = {}

-- The client's format strings (as in candidates_test.lua): with them a cell answers to every font.
local GLOBALS = {
    TEXT_MODE_A_STRING_2 = "%1$s %3$s %2$s %4$s %5$s%6$s.",
    TEXT_MODE_A_STRING_SOURCE_UNIT = "%1$s|Hunit:%2$s:%3$s|h%4$s|h",
    TEXT_MODE_A_STRING_DEST_UNIT = "%1$s|Hunit:%2$s:%3$s|h%4$s|h",
    TEXT_MODE_A_STRING_SPELL = "|Hspell:%1$s:%2$s:%3$s|h%4$s|h",
    TEXT_MODE_A_STRING_ACTION = "|Haction:%1$s|h%2$s|h",
    TEXT_MODE_A_STRING_BRACE_UNIT = "|c%1$s[|r%2$s|c%3$s]|r",
    ACTION_SPELL_CAST_SUCCESS = "cast",
    UNIT_YOU_DEST = "You",
}

-- The addon on a client with a mage targeted. `setup(api)` runs before the addon loads.
local function load(setup)
    local api = Fake.New()
    if setup then
        setup(api)
    end
    local frame = ns.Start(api)
    frame:Fire("ADDON_LOADED", addonName)
    function api.UnitIsPlayer(unit)
        return unit == "player" or unit == "target"
    end
    function api.GetUnitName(unit)
        return unit == "player" and "Legacy Lock" or unit == "target" and "Bo" or nil
    end
    function api.UnitClass()
        return "MAGE", "MAGE"
    end
    frame:Fire("PLAYER_TARGET_CHANGED")
    return api, frame
end

-- Seconds pass while the bar is drawn.
local function wait(api, seconds)
    for _ = 1, seconds do
        api.now = api.now + 1
        ns.bar.frame.scripts.OnUpdate(ns.bar.frame, 1)
    end
end

local function said(api, text)
    local count = 0
    for _, line in ipairs(Fake.Lines(api)) do
        if line:find(text, 1, true) then
            count = count + 1
        end
    end
    return count
end

local function lane()
    return ns.bar.laneIcons["Bo\0counterspell"]
end

function tests.own_fonts_are_used_when_all_measure_as_they_must()
    local api = load(function(api)
        api.fontWidths = Fake.OwnFonts(ns)
    end)
    local own, missing = ns.widthProbe:Own()
    assert(own and #missing == 0 and ns.widthProbe:Fonts() == #ns.SealedWidthMatch.OWN)
    assert(ns.widthProbe.sealed == ns.widthProbe.ours[1].sealed, "the first font's strings are ours")
    local fonts = api.LegacyInterruptsDB.widthLog.fonts
    assert(fonts[1]:find("^try 1: LegacyWidth1.ttf: ours;"), fonts[1])
    ns.commands:Handle("log")
    assert(said(api, "Measuring in the addon's own 4 fonts.") == 1)
end

function tests.the_games_fonts_are_used_when_ours_do_not_load_and_it_is_said_once_given_up()
    local api = load()
    local own, missing = ns.widthProbe:Own()
    assert(not own and #missing == 4 and missing[1] == "LegacyWidth1.ttf" and ns.widthProbe:Fonts() == 4)
    assert(
        ns.widthProbe.sealed == ns.widthProbe.fonts[1].sealed and ns.widthProbe.sealed ~= ns.widthProbe.ours[1].sealed
    )
    wait(api, 20)
    assert(said(api, "own fonts did not load") == 0, "not yet: they are tried again")
    assert(ns.fontWatch:Warning() == nil and #ns.minimap.deps.status() == 2)
    assert(not ns.feedList.frame.shown, "and the feed shows nothing")
    wait(api, 20)
    local _, tries = ns.widthProbe:Checks()
    assert(tries == 30, "not tried for ever: " .. tries)
    assert(said(api, "own fonts did not load (LegacyWidth1.ttf, LegacyWidth2.ttf") == 1, "said once in chat")
    local warning = ns.SealedFontWatch.WARNING
    assert(ns.feedList.frame.shown and ns.feedList.rows[1].text.text == warning, "and under the bar")
    assert(not ns.feedList.fixButton.shown, "the filter's button is not for this")
    local status = ns.minimap.deps.status()
    assert(status[3][1] == warning and status[3][2] == false, "and on the minimap button")
    ns.commands:Handle("log")
    assert(said(api, "the addon's own did not load (LegacyWidth1.ttf") == 1)
    assert(api.LegacyInterruptsDB.widthLog.fonts[1]:find("^try 30: LegacyWidth1.ttf: not ours;"))
end

function tests.one_font_measuring_wrongly_is_enough_to_fall_back()
    load(function(api)
        api.fontWidths = Fake.OwnFonts(ns)
        local third = ns.SealedWidthMatch.OWN[3]
        -- Replaced or not loaded: the font string measures in some other font.
        api.fontWidths[ns.SealedWidthMatch.FOLDER .. third.file] = { [third.wide] = 60, [third.narrow] = 20 }
    end)
    local own, missing = ns.widthProbe:Own()
    assert(not own and #missing == 1 and missing[1] == ns.SealedWidthMatch.OWN[3].file)
end

function tests.fonts_taken_late_rebuild_the_lanes_so_a_line_matches_in_them()
    local api, frame = load()
    api.LegacyInterruptsDB.notes = true
    local marked = ns.laneWatch.lanes[1].marked[1]
    local icon = lane()
    assert(icon.places[1][1].cell.a.calls.SetMinMaxValues[2] == #marked * 6 - 0.25, "first in the game's fonts")
    frame:Fire("COMBAT_LOG_MESSAGE", marked, CAST[1], CAST[2], CAST[3], 0)
    assert(icon.times[1] and #api.LegacyInterruptsDB.widthLog == 1)
    api.fontWidths = Fake.OwnFonts(ns, 2) -- ours: twice as wide
    wait(api, 2)
    assert(ns.widthProbe:Own(), "taken at the next try")
    assert(#api.LegacyInterruptsDB.widthLog == 0, "notes in the game's fonts are dropped")
    assert(api.LegacyInterruptsDB.widthLog.fonts[1]:find("ours;", 1, true))
    icon = lane()
    local cell = icon.places[1][1].cell
    assert(cell.a.calls.SetMinMaxValues[2] == #marked * 12 - 0.25, "measured again in ours")
    assert(icon.times[1] == nil and cell.a.value ~= #marked * 6, "what it showed is gone")
    frame:Fire("COMBAT_LOG_MESSAGE", marked, CAST[1], CAST[2], CAST[3], 0)
    assert(cell.a.value == #marked * 12 and cell.b.calls.SetMinMaxValues[1] == #marked * 12 + 0.25, "and it matches")
    assert(#api.LegacyInterruptsDB.widthLog == 1 and api.LegacyInterruptsDB.widthLog[1].widths[1] == #marked * 12)
end

function tests.cells_made_for_fewer_game_fonts_are_made_again_for_ours()
    local api, frame = load(function(api)
        for name, value in pairs(GLOBALS) do
            api[name] = value
        end
        api.missingFonts = { ["Fonts\\SKURRI.TTF"] = true }
    end)
    assert(ns.widthProbe:Fonts() == 3 and ns.bar.fonts == 3 and #lane().places[1][1].cell.links == 3)
    ns.commands:Handle("proto")
    local log = ns.prototype.log
    frame:Fire("COMBAT_LOG_MESSAGE", "a line", CAST[1], CAST[2], CAST[3], 0)
    assert(#log.entries == 1 and #log.lines[1].match.cells[1].cell.links == 3)
    local old = log.lines[1].match
    api.fontWidths = Fake.OwnFonts(ns, 2)
    wait(api, 2)
    assert(ns.widthProbe:Fonts() == 4 and ns.bar.fonts == 4)
    local cell = lane().places[1][1].cell
    assert(#cell.links == 4, "a lane's cells answer to all four")
    local marked = ns.laneWatch.lanes[1].marked[1]
    for _, link in ipairs(cell.links) do
        assert(link.a.calls.SetMinMaxValues[2] == #marked * 12 - 0.25)
    end
    assert(#log.entries == 0, "the window's lines in the game's fonts are gone")
    assert(not old.square.shown and log.lines[1].match ~= old and #log.lines[1].match.cells[1].cell.links == 4)
    local measured = false
    for _, item in ipairs(log.lines[1].match.cells) do
        measured = measured or item.cell.a.calls.SetMinMaxValues[2] == #marked * 12 - 0.25
    end
    assert(measured, "and its candidates are measured again in ours")
end

return tests
