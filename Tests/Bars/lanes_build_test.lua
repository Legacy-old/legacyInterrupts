local addonName, ns, Fake = ...

-- New lane frames are built a few at a time (D-32), and a spare lane used again is whole.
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
    return api, frame
end

local function built()
    local count = 0
    for _ in pairs(ns.bar.laneIcons) do
        count = count + 1
    end
    return count
end

-- Runs every timer, also those a timer starts, as the client would over the next frames.
local function runTimers(api)
    local index = 1
    while api.timers[index] do
        api.timers[index].fn()
        index = index + 1
    end
end

local function castLine(frame, text)
    frame:Fire("COMBAT_LOG_MESSAGE", text, 1, 128 / 255, 0, 0)
end

local function hidden()
    return { target = { name = "Hidden One" }, focus = { name = "Hidden Two" } }
end

local tests = {}

function tests.many_new_lanes_are_built_over_several_frames()
    local api, frame = load(hidden())
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(ns.laneWatch.count == 14, "class hidden: seven lanes each")
    local first = built()
    assert(first > 0 and first < 14, "some at once, not all")
    assert(#ns.bar.lanes == first and ns.bar.lanes[1].key == "Hidden One\0kick", "the target's come first")
    assert(ns.bar.laneIcons["Hidden One\0kick"].square.shown, "and work as soon as they are there")
    api.now = 300
    castLine(frame, Fake.SECRET) -- a line while lanes are still to be built: fed to those that exist
    assert(ns.bar.laneIcons["Hidden One\0kick"].times[1] == 300)
    runTimers(api)
    assert(built() == 14 and #ns.bar.lanes == 14)
    for index, lane in ipairs(ns.laneWatch.lanes) do
        assert(ns.bar.lanes[index].key == lane.key, "in their fixed order")
        assert(ns.bar.laneIcons[lane.key].square.shown)
    end
    local late = ns.bar.laneIcons["Hidden Two\0silence"]
    assert(late.times[1] == nil and #late.places[1] == 2, "built after the line: assigned, and never fed it")
    api.now = 301
    castLine(frame, "x")
    assert(late.times[1] == 301)
end

function tests.one_step_builds_a_few()
    local api, frame = load(hidden())
    frame:Fire("PLAYER_TARGET_CHANGED")
    local first, timers = built(), #api.timers
    api.timers[timers].fn()
    assert(built() > first and built() < 14 and #api.timers == timers + 1, "a few more, and the next step asked for")
end

function tests.without_a_timer_every_lane_is_built_at_once()
    local api, frame = load(hidden())
    api.C_Timer = nil
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(built() == 14 and #ns.bar.lanes == 14)
end

function tests.a_change_of_target_while_lanes_are_being_built_leaves_none_behind()
    local api, frame = load(hidden())
    frame:Fire("PLAYER_TARGET_CHANGED")
    api.units.target, api.units.focus = { name = "Apolo Wiz", class = "MAGE" }, nil
    frame:Fire("PLAYER_TARGET_CHANGED")
    frame:Fire("PLAYER_FOCUS_CHANGED")
    runTimers(api)
    assert(built() == 1 and #ns.bar.lanes == 1 and ns.bar.lanes[1].key == "Apolo Wiz\0counterspell")
    api.units.target = { name = "Hidden One" }
    frame:Fire("PLAYER_TARGET_CHANGED")
    frame:Fire("PLAYER_TARGET_CHANGED") -- twice before a step: still one lane each
    runTimers(api)
    assert(built() == 7 and #ns.bar.lanes == 7)
    local squares = {}
    for _, icon in pairs(ns.bar.laneIcons) do
        assert(not squares[icon.square], "no lane frame is used twice")
        squares[icon.square] = true
    end
end

function tests.a_spare_lane_used_again_with_more_lines_cuts_every_name()
    local api, frame = load({ target = { name = "Apolo Wiz", class = "MAGE" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    local icon = ns.bar.laneIcons["Apolo Wiz\0counterspell"]
    api.units.target = nil
    frame:Fire("PLAYER_TARGET_CHANGED")
    api.C_Spell = {
        GetSpellName = function(id)
            return ({ [16979] = "Feral Charge (Bear)", [1238122] = "Feral Charge" })[id]
        end,
    }
    api.units.target = { name = "Bo", class = "DRUID" }
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(ns.bar.laneIcons["Bo\0feralcharge"] == icon and #icon.places[1] == 4, "the spare lane, with four lines")
    for place = 1, #icon.places do
        for index, item in ipairs(icon.places[place]) do
            local width = item.label.calls.SetWidth
            assert(width and width[1] == 40, "place " .. place .. " item " .. index .. " is not cut to the icon")
        end
    end
end

return tests
