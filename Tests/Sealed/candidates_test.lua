local addonName, ns, Fake = ...

-- The expected lines built from the client's own format strings (D-27). The same construction, and
-- the same first two tests, as LegacyECDC and LegacyIncomingCC (docs/combat-log-alignment.md).
local tests = {}

-- Format strings shaped like the client's (the real ones are read in game).
local STRINGS = {
    format = "%1$s %3$s %2$s %4$s %5$s%6$s.",
    source = "%1$s|Hunit:%2$s:%3$s|h%4$s|h",
    dest = "%1$s|Hunit:%2$s:%3$s|h%4$s|h",
    spell = "|Hspell:%1$s:%2$s:%3$s|h%4$s|h",
    action = "|Haction:%1$s|h%2$s|h",
    braceUnit = "|c%1$s[|r%2$s|c%3$s]|r",
    cast = "cast",
    you = "You",
}

-- The client's names for them.
local GLOBALS = {
    TEXT_MODE_A_STRING_2 = STRINGS.format,
    TEXT_MODE_A_STRING_SOURCE_UNIT = STRINGS.source,
    TEXT_MODE_A_STRING_DEST_UNIT = STRINGS.dest,
    TEXT_MODE_A_STRING_SPELL = STRINGS.spell,
    TEXT_MODE_A_STRING_ACTION = STRINGS.action,
    TEXT_MODE_A_STRING_BRACE_UNIT = STRINGS.braceUnit,
    ACTION_SPELL_CAST_SUCCESS = STRINGS.cast,
    UNIT_YOU_DEST = STRINGS.you,
}

-- The whole addon on a client that has the strings, with a mage targeted.
local function load()
    local api = Fake.New()
    for name, value in pairs(GLOBALS) do
        api[name] = value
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

function tests.a_candidate_is_built_as_the_game_builds_the_line()
    local lines = ns.Candidates.Lines("Bo", "Blink", STRINGS)
    local name = "|Hunit:0:Bo|h|cffffffff[|r|cffffffffBo|r|cffffffff]|r|h"
    local rest = " |Haction:SPELL_CAST_SUCCESS|hcast|h |Hspell:0:0:SPELL_CAST_SUCCESS|h|cffffffffBlink|r|h"
    assert(lines[2].marked == name .. rest .. ".", lines[2].marked)
    local you = " |Hunit:0:You|h|cffffffff[|r|cffffffffYou|r|cffffffff]|r|h"
    assert(lines[1].marked == name .. rest .. you .. ".", lines[1].marked)
    assert(lines[1].plain == "[Bo] cast Blink [You]." and lines[2].plain == "[Bo] cast Blink.")
end

function tests.without_usable_strings_the_candidate_is_our_own_cut()
    local own = ns.Candidates.Lines("Bo", "Blink")
    assert(own[2].marked:find("Blink|r|cffffffff |r|cffffffff.|r", 1, true))
    local odd = { format = "%1$s %3$s %2$s %4$q." }
    for key, value in pairs(STRINGS) do
        odd[key] = odd[key] or value
    end
    assert(ns.Candidates.Lines("Bo", "Blink", odd)[2].marked == own[2].marked, "a format we cannot fill")
end

function tests.every_name_of_a_spell_is_built_from_the_strings()
    local list = ns.Candidates.For("Cat", { "Feral Charge", "Feral Charge (Bear)" }, function(text)
        return { #text }
    end, STRINGS)
    assert(#list == 4 and list[3].text == "[Cat] cast Feral Charge (Bear) [You].")
    assert(list[3].marked == ns.Candidates.Lines("Cat", "Feral Charge (Bear)", STRINGS)[1].marked)
    assert(list[3].widths[1] == #list[3].marked and list[4].marked:find("|Hspell:", 1, true))
end

function tests.the_client_gives_its_strings_only_when_all_are_there()
    local api = Fake.New()
    local client = ns.SealedClient.New(api)
    assert(client:LogStrings() == nil, "a client without them")
    for name, value in pairs(GLOBALS) do
        api[name] = value
    end
    local strings = client:LogStrings()
    assert(strings.format == STRINGS.format and strings.you == "You" and strings.braceUnit == STRINGS.braceUnit)
    api.TEXT_MODE_A_STRING_SPELL = Fake.SECRET
    assert(client:LogStrings() == nil, "a hidden one is not looked at")
    api.TEXT_MODE_A_STRING_SPELL = ""
    assert(client:LogStrings() == nil)
end

function tests.how_many_fonts_are_matched_depends_on_where_the_copy_comes_from()
    assert(ns.Candidates.Matched(4, STRINGS) == 4, "the game's own construction: every font")
    assert(ns.Candidates.Matched(4, nil) == 1 and ns.Candidates.Matched(1, STRINGS) == 1, "our own cut: the first")
end

function tests.with_the_clients_strings_a_lane_answers_to_every_font()
    load()
    local lane = ns.laneWatch.lanes[1]
    local marked = ns.Candidates.Lines("Bo", "Counterspell", STRINGS)
    assert(lane.texts[1] == "[Bo] cast Counterspell [You]." and lane.signatures[1][1] == #marked[1].marked * 6)
    local cell = ns.bar.laneIcons["Bo\0counterspell"].places[1][1].cell
    assert(#cell.links == 4 and ns.widthProbe:Fonts() == 4, "matched in all four")
    for _, link in ipairs(cell.links) do
        assert(link.a.calls.SetMinMaxValues[2] == #marked[1].marked * 6 - 0.25)
    end
end

function tests.the_saved_notes_say_what_the_copies_were_built_from()
    local api, frame = load()
    api.LegacyInterruptsDB.notes = true
    frame:Fire("COMBAT_LOG_MESSAGE", "twelve chars", 1, 128 / 255, 0, 0)
    local log = api.LegacyInterruptsDB.widthLog
    assert(#log == 1 and log[1].widths[4] == 72)
    assert(log.strings.format == STRINGS.format and log.strings.cast == "cast")
    assert(log.sample[2] == ns.Candidates.Lines("Bo", "Counterspell", STRINGS)[2].marked)
end

function tests.without_the_strings_the_notes_say_so()
    local api, frame = Fake.Load(ns, addonName)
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
    api.LegacyInterruptsDB.notes = true
    frame:Fire("COMBAT_LOG_MESSAGE", "twelve chars", 1, 128 / 255, 0, 0)
    local log = api.LegacyInterruptsDB.widthLog
    assert(log.strings == "none" and log.sample[1] == ns.Candidates.Lines("Bo", "Counterspell")[1].marked)
end

return tests
