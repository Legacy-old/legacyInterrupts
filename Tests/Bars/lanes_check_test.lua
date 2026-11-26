local addonName, ns, Fake = ...

-- `/li check`: a lane lit with its own numbers, to see the bar work without an enemy's cast.
local function load(units)
    local api, frame = Fake.Load(ns, addonName)
    api.units = units or {}
    function api.UnitIsPlayer(unit)
        return unit == "player" or api.units[unit] ~= nil
    end
    function api.GetUnitName(unit)
        return unit == "player" and "Legacy Lock" or (api.units[unit] and api.units[unit].name)
    end
    function api.UnitClass(unit)
        local class = api.units[unit] and api.units[unit].class
        return class, class
    end
    return api, frame, api.SlashCmdList.LEGACYINTERRUPTS
end

local tests = {}

function tests.without_a_lane_it_says_what_to_target()
    local api, _, slash = load()
    slash("check")
    assert(Fake.Lines(api)[#api.messages]:find("^Target a player of a class with an interrupt first"))
end

function tests.the_targets_lane_is_fed_its_own_width_and_starts_counting()
    local api, frame, slash = load({ target = { name = "Apolo Wiz", class = "MAGE" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    api.now = 100
    slash("check")
    assert(Fake.Lines(api)[#api.messages]:find("^Apolo Wiz's Counterspell should now show on the bar"))
    local item = ns.bar.laneIcons["Apolo Wiz\0counterspell"].places[1][1]
    local width = #ns.Candidates.Lines("Apolo Wiz", "Counterspell")[1].marked * 6
    assert(item.cell.a.value == width and item.cell.b.value == width)
    local started = item.cooldown.calls.SetCooldown
    assert(started[1] == 100 and started[2] == 30)
    assert(#api.LegacyInterruptsDB.widthLog == 0, "a check is not a line: nothing is noted")
end

function tests.a_line_right_after_someones_hard_cast_still_reaches_the_lanes()
    local api, frame = load({ target = { name = "Jedi Mind", class = "ROGUE" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    api.now = 100
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate3", "cast", Fake.SECRET) -- another enemy's Frostbolt
    api.now = 100.3
    local line = "[Jedi Mind] cast Kick [You]."
    frame:Fire("COMBAT_LOG_MESSAGE", line, 1, 128 / 255, 0, 0)
    local item = ns.bar.laneIcons["Jedi Mind\0kick"].places[1][1]
    assert(item.cell.a.value == #line * 6, "the bar tells lines apart by width, so it takes every one")
    assert(item.cooldown.calls.SetCooldown[1] == 100.3)
    assert(#ns.feedList.lines:Active(api.now, 30, 5) == 0, "the list of instants leaves it out, as before")
end

return tests
