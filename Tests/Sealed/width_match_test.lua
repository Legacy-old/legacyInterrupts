local addonName, ns, Fake = ...

-- The width match experiment (D-16). The fake measures six units a character and cannot clip, so
-- this proves which widths and ranges go where, and that a sealed width is never touched.
local CAST = { 1, 128 / 255, 0 }

local function load(target)
    local api, frame = Fake.Load(ns, addonName)
    api.C_Spell = {
        GetSpellName = function(id)
            return ({ [1766] = "Kick", [2139] = "Counterspell" })[id]
        end,
    }
    function api.UnitIsPlayer(unit)
        return unit == "target" and target ~= nil
    end
    local name = api.GetUnitName
    function api.GetUnitName(unit, ...)
        if unit == "target" then
            return target
        end
        return name(unit, ...)
    end
    return api, frame, api.SlashCmdList.LEGACYINTERRUPTS
end

local function cellFor(match, lo)
    for _, item in ipairs(match.cells) do
        if item.cell.a.calls.SetMinMaxValues[2] == lo then
            return item
        end
    end
    return nil
end

-- The width our fake gives a candidate line: six units a character of its marked form.
local function width(source, spell, index)
    return #ns.Candidates.Lines(source, spell)[index].marked * 6
end

local tests = {}

-- As the probe measures in tests: the same six units a character in both fonts.
local function measure(text)
    return { #text * 6, #text * 6 }
end

function tests.candidates_are_every_interrupt_with_and_without_a_destination()
    local catalog = { ns.Interrupts.ById(1766), ns.Interrupts.ById(2139) }
    local list, clashes = ns.Candidates.Build({ "Apolo Wiz" }, catalog, function(interrupt)
        return { interrupt.name }
    end, measure)
    assert(#list == 4 and clashes == 0)
    assert(list[1].text == "[Apolo Wiz] cast Kick [You]." and list[1].widths[1] == width("Apolo Wiz", "Kick", 1))
    assert(list[2].text == "[Apolo Wiz] cast Kick." and list[2].interrupt.key == "kick")
    assert(list[3].text == "[Apolo Wiz] cast Counterspell [You]." and list[3].source == "Apolo Wiz")
end

function tests.two_interrupts_of_one_signature_are_counted_as_alike()
    local catalog = { ns.Interrupts.ById(1766), ns.Interrupts.ById(6552) }
    local names = function(interrupt)
        return { interrupt.name }
    end
    local list, clashes = ns.Candidates.Build({ "A" }, catalog, names, function()
        return { 100, 200 }
    end)
    assert(clashes == 4 and list[1].clash == true)
    local _, none = ns.Candidates.Build({}, catalog, names, measure)
    assert(none == 0)
end

function tests.a_signature_matches_only_when_every_font_does()
    local Candidates = ns.Candidates
    assert(Candidates.Alike({ 100, 200 }, { 100.2, 199.9 }, 0.25))
    assert(not Candidates.Alike({ 100, 200 }, { 100.2, 203 }, 0.25), "as wide in one typeface, not in the other")
    assert(not Candidates.Alike({ 100 }, { 100, 200 }, 0.25))
    local ranges = Candidates.Ranges({ 100, 200 }, 0.25)
    assert(ranges[1][1] == 99.75 and ranges[2][2] == 200.25)
    assert(Candidates.TOLERANCE == 0.25)
end

function tests.opening_the_window_builds_candidates_for_the_target()
    local _, _, slash = load("Apolo Wiz")
    slash("proto")
    local candidates, alike = ns.prototype.matchNote.text:match("^width match: (%d+) candidates, (%d+) alike$")
    assert(candidates == "16" and tonumber(alike) > 0, "at six units a character some names are equally wide")
    local match = ns.prototype.log.lines[1].match
    local expected = width("Apolo Wiz", "Counterspell", 1)
    local item = cellFor(match, expected - 0.25)
    assert(item, "a cell answers to that line's width")
    assert(item.cell.b.calls.SetMinMaxValues[1] == expected + 0.25 and item.duration == 30)
    assert(match.cells[17].duration == nil and match.cells[17].cell.a.calls.SetMinMaxValues[2] == -2)
end

function tests.a_sealed_line_feeds_its_sealed_width_to_every_cell()
    local api, frame, slash = load("Apolo Wiz")
    slash("proto")
    api.now = 500
    frame:Fire("COMBAT_LOG_MESSAGE", Fake.SECRET, CAST[1], CAST[2], CAST[3], 0)
    local line = ns.prototype.log.lines[1]
    assert(line.facts.text == "#1  CAST  rgb 255 128 0  width sealed  0s ago")
    for index, item in ipairs(line.match.cells) do
        assert(rawequal(item.cell.a.value, Fake.SECRET) and rawequal(item.cell.b.value, Fake.SECRET))
        if index <= 16 then
            assert(item.cooldown.calls.SetCooldown[1] == 500)
        end
    end
end

function tests.a_new_target_gives_new_candidates_and_none_gives_none()
    local api, frame, slash = load("Apolo Wiz")
    slash("proto")
    function api.GetUnitName(unit)
        return unit == "target" and "Bo" or "Legacy Lock"
    end
    frame:Fire("PLAYER_TARGET_CHANGED")
    local match = ns.prototype.log.lines[1].match
    assert(
        cellFor(match, width("Bo", "Kick", 2) - 0.25)
            and not cellFor(match, width("Apolo Wiz", "Counterspell", 1) - 0.25)
    )
    function api.UnitIsPlayer()
        return false
    end
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(ns.prototype.matchNote.text == "width match: 0 candidates, 0 alike")
end

function tests.a_refused_width_clears_the_square()
    local api, frame, slash = load("Apolo Wiz")
    slash("proto")
    ns.prototype.probe.sealed.GetStringWidth = function()
        error("secret text")
    end
    frame:Fire("COMBAT_LOG_MESSAGE", Fake.SECRET, CAST[1], CAST[2], CAST[3], 0)
    local line = ns.prototype.log.lines[1]
    assert(line.facts.text == "#1  CAST  rgb 255 128 0  width refused  0s ago")
    assert(line.match.cells[1].cell.a.value == 0 and api ~= nil)
end

function tests.with_the_window_never_opened_nothing_is_measured()
    local api, frame = load("Apolo Wiz")
    frame:Fire("PLAYER_TARGET_CHANGED")
    frame:Fire("COMBAT_LOG_MESSAGE", Fake.SECRET, CAST[1], CAST[2], CAST[3], 0)
    assert(ns.prototype.frame == nil and api ~= nil, "the window is still not built")
end

return tests
