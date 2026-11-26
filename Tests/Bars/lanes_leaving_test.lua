local addonName, ns, Fake = ...

-- Lanes that leave (D-22): split from lanes_test.lua to keep both under the line limit.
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

local tests = {}

function tests.a_lane_that_was_never_fed_goes_at_once()
    local api, frame = load({ target = { name = "Apolo Wiz", class = "MAGE" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    local icon = ns.bar.laneIcons["Apolo Wiz\0counterspell"]
    api.units.target = nil
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(not icon.square.shown and #ns.bar.lanes == 0)
end

function tests.a_name_the_game_refuses_to_give_makes_no_lane_and_no_error()
    local api, frame = load({ target = { name = "Apolo Wiz", class = "MAGE" } })
    function api.GetUnitName(unit)
        if unit == "target" then
            error("attempt to compare a secret value") -- what the game's own Lua does on a hidden name
        end
        return "Legacy Lock"
    end
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(#ns.bar.lanes == 0 and ns.laneWatch.count == 0)
end

return tests
