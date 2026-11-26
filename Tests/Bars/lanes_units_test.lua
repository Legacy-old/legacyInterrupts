local addonName, ns, Fake = ...

-- Whose lanes there are: a pet's lane belongs to that pet (D-30), and a player who plainly cannot
-- be attacked gets none (D-31).
local function load(units)
    local api, frame = Fake.Load(ns, addonName)
    api.units = units or {}
    function api.UnitIsPlayer(unit)
        return unit == "player" or (api.units[unit] ~= nil and not unit:find("pet$"))
    end
    function api.UnitExists(unit)
        return api.units[unit] ~= nil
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

local function laneKeys()
    local keys = {}
    for index, lane in ipairs(ns.laneWatch.lanes or {}) do
        keys[index] = lane.source .. ":" .. lane.interrupt.key
    end
    return table.concat(keys, ",")
end

local function expects(icon, pet)
    local width = #ns.Candidates.Lines(pet, "Spell Lock")[1].marked * 6
    return icon.places[1][1].cell.a.calls.SetMinMaxValues[2] == width - 0.25
end

local tests = {}

function tests.another_pet_gets_cells_built_for_its_own_line()
    local api, frame = load({ target = { name = "Legacy Foe", class = "WARLOCK" }, targetpet = { name = "Shaafenn" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(expects(ns.bar.laneIcons["Legacy Foe\0spelllock\0Shaafenn"], "Shaafenn"))
    api.units.targetpet = { name = "Zhar" }
    frame:Fire("UNIT_PET", "target")
    assert(laneKeys() == "Legacy Foe:spelllock")
    assert(expects(ns.bar.laneIcons["Legacy Foe\0spelllock\0Zhar"], "Zhar"), "the new pet's line, not the old one's")
    assert(ns.bar.laneIcons["Legacy Foe\0spelllock\0Shaafenn"] == nil and #ns.bar.lanes == 1, "never fed: gone")
end

function tests.the_old_pets_lane_lingers_while_its_cooldown_may_run()
    local api, frame = load({ target = { name = "Legacy Foe", class = "WARLOCK" }, targetpet = { name = "Shaafenn" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    local old = ns.bar.laneIcons["Legacy Foe\0spelllock\0Shaafenn"]
    api.now = 200
    frame:Fire("COMBAT_LOG_MESSAGE", Fake.SECRET, 1, 128 / 255, 0, 0)
    api.units.targetpet = { name = "Zhar" }
    frame:Fire("PLAYER_TARGET_CHANGED") -- the same warlock, targeted again with the other pet out
    local new = ns.bar.laneIcons["Legacy Foe\0spelllock\0Zhar"]
    assert(new ~= old and expects(new, "Zhar") and expects(old, "Shaafenn"))
    assert(#ns.bar.lanes == 2 and ns.bar.lanes[2].lingering == true and old.square.shown)
    assert(rawequal(old.places[1][1].cell.a.value, Fake.SECRET), "and keeps what it shows")
    api.now = 231
    ns.bar.frame.scripts.OnUpdate(ns.bar.frame, 0.6)
    assert(#ns.bar.lanes == 1 and not old.square.shown, "30 seconds on it is gone")
end

function tests.a_player_who_cannot_be_attacked_gets_no_lane()
    local api, frame = load({ target = { name = "Stabby", class = "ROGUE" } })
    api.hostile.target = false
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(laneKeys() == "" and #ns.bar.lanes == 0)
end

function tests.an_answer_the_client_seals_or_cannot_give_still_makes_lanes()
    local api, frame = load({ target = { name = "Stabby", class = "ROGUE" } })
    api.hostile.target = Fake.SECRET
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(laneKeys() == "Stabby:kick")
    api.units.target = { name = "Apolo Wiz", class = "MAGE" }
    api.UnitCanAttack = nil
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(laneKeys() == "Apolo Wiz:counterspell")
end

function tests.a_duel_opponent_gets_lanes_when_the_duel_starts()
    local api, frame = load({ target = { name = "Stabby", class = "ROGUE" } })
    api.hostile.target = false
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(laneKeys() == "")
    api.hostile.target = true
    frame:Fire("UNIT_FACTION", "target")
    assert(laneKeys() == "Stabby:kick" and ns.bar.laneIcons["Stabby\0kick"].square.shown)
    api.hostile.target = false
    frame:Fire("UNIT_FACTION", "target")
    assert(laneKeys() == "", "and loses them when it is over")
end

-- Nothing may depend on UNIT_FACTION arriving (LegacyECDC's rule for the same case): the duel is
-- the one thing seen working in game.
function tests.a_duel_opponent_gets_lanes_without_any_event_saying_so()
    local api, frame = load({ target = { name = "Stabby", class = "ROGUE" } })
    api.hostile.target = false
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(laneKeys() == "")
    api.hostile.target = true -- the duel began; no event told us
    frame:Fire("COMBAT_LOG_MESSAGE", Fake.SECRET, 1, 128 / 255, 0, 0)
    assert(laneKeys() == "Stabby:kick", "the first cast line makes us look again")
    local icon = ns.bar.laneIcons["Stabby\0kick"]
    assert(rawequal(icon.places[1][1].cell.a.value, Fake.SECRET), "and that very line is fed to the new lane")
    api.hostile.target = false
    frame:Fire("PLAYER_REGEN_DISABLED")
    assert(laneKeys() == "", "entering combat looks again too")
end

return tests
