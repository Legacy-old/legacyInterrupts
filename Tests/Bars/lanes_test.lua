local addonName, ns, Fake = ...

-- Lanes on the real bar (D-18), through the whole addon. The fake measures six units a character
-- and cannot clip: this proves which lanes exist, what their cells answer to and what is fed.
local CAST = { 1, 128 / 255, 0 }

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

local function castLine(frame, text)
    frame:Fire("COMBAT_LOG_MESSAGE", text, CAST[1], CAST[2], CAST[3], 0)
end

-- The lanes wanted now (target and focus); a lingering lane is on the bar but not in this list.
local function laneKeys()
    local keys = {}
    for index, lane in ipairs(ns.laneWatch.lanes or {}) do
        keys[index] = lane.source .. ":" .. lane.interrupt.key
    end
    return table.concat(keys, ",")
end

local tests = {}

function tests.lanes_follow_the_class_and_leave_out_what_is_switched_off()
    local kick, pummel, bash = ns.Interrupts.ById(1766), ns.Interrupts.ById(6552), ns.Interrupts.ById(72)
    local units =
        { { name = "Bo", class = "WARRIOR" }, { name = "Al", class = "ROGUE" }, { name = "Bo", class = "WARRIOR" } }
    local lanes = ns.Lanes.Build(units, ns.Interrupts.LIST, function(interrupt)
        return interrupt ~= bash
    end)
    assert(#lanes == 2 and lanes[1].interrupt == pummel and lanes[2].interrupt == kick)
    assert(lanes[1].key == "Bo\0pummel")
    local all = ns.Lanes.Build({ { name = "Hidden" } }, ns.Interrupts.LIST, function()
        return true
    end)
    assert(#all == 7, "class hidden by the client: every interrupt but the pet's gets a lane")
end

function tests.a_name_shows_when_one_interrupt_has_two_lanes()
    local lanes = ns.Lanes.Build(
        { { name = "Al", class = "MAGE" }, { name = "Bo", class = "MAGE" } },
        ns.Interrupts.LIST,
        function()
            return true
        end
    )
    assert(ns.Lanes.Label("auto", lanes[1], lanes) == "Al" and ns.Lanes.Label("off", lanes[1], lanes) == nil)
    assert(
        ns.Lanes.Label("auto", lanes[1], { lanes[1] }) == nil and ns.Lanes.Label("on", lanes[1], { lanes[1] }) == "Al"
    )
end

function tests.targeting_a_mage_puts_a_counterspell_lane_on_the_bar()
    local api, frame = load()
    assert(laneKeys() == "")
    api.units.target = { name = "Apolo Wiz", class = "MAGE" }
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(laneKeys() == "Apolo Wiz:counterspell")
    local icon = ns.bar.laneIcons["Apolo Wiz\0counterspell"]
    assert(icon.square.shown and icon.square.calls.SetSize[1] == 40 and icon.duration == 30)
    assert(icon.square.calls.SetPoint[4] == 0 and icon.square.calls.SetPoint[5] == 31, "first place on the bar")
    local lines = ns.Candidates.Lines("Apolo Wiz", "Counterspell")
    local withYou = #lines[1].marked * 6
    local first = icon.places[1]
    assert(#first == 2 and first[1].cell.a.calls.SetMinMaxValues[2] == withYou - 0.25)
    assert(first[2].cell.b.calls.SetMinMaxValues[1] == #lines[2].marked * 6 + 0.25)
end

function tests.an_enemy_cast_line_is_fed_to_the_lane_untouched()
    local api, frame = load({ target = { name = "Apolo Wiz", class = "MAGE" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    local icon = ns.bar.laneIcons["Apolo Wiz\0counterspell"]
    api.now = 300
    castLine(frame, Fake.SECRET)
    local place = icon.places[1]
    assert(rawequal(place[1].cell.a.value, Fake.SECRET) and rawequal(place[2].cell.b.value, Fake.SECRET))
    assert(place[1].cooldown.calls.SetCooldown[1] == 300 and place[1].cooldown.calls.SetCooldown[2] == 30)
    api.now = 301
    castLine(frame, "[Apolo Wiz] cast Frost Nova.")
    assert(icon.places[2][1].cell.a.value == #"[Apolo Wiz] cast Frost Nova." * 6, "the next line takes the next place")
    assert(rawequal(icon.places[1][1].cell.a.value, Fake.SECRET), "and the first keeps what it has")
end

function tests.a_place_is_emptied_when_the_cooldown_has_passed()
    local api, frame = load({ target = { name = "Apolo Wiz", class = "MAGE" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    local icon = ns.bar.laneIcons["Apolo Wiz\0counterspell"]
    api.now = 400
    castLine(frame, "x")
    api.now = 420
    ns.bar.frame.scripts.OnUpdate(ns.bar.frame, 0.6)
    assert(icon.places[1][1].cell.a.value == 6, "20 of 30 seconds: still there")
    api.now = 430.1
    ns.bar.frame.scripts.OnUpdate(ns.bar.frame, 0.6)
    assert(icon.places[1][1].cell.a.value == 0 and ns.bar.lanesRunning == false)
end

function tests.a_lane_that_stays_keeps_what_it_shows_when_the_focus_changes()
    local api, frame = load({ target = { name = "Apolo Wiz", class = "MAGE" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    castLine(frame, Fake.SECRET)
    local icon = ns.bar.laneIcons["Apolo Wiz\0counterspell"]
    api.units.focus = { name = "Stabby", class = "ROGUE" }
    frame:Fire("PLAYER_FOCUS_CHANGED")
    assert(laneKeys() == "Apolo Wiz:counterspell,Stabby:kick")
    assert(
        ns.bar.laneIcons["Apolo Wiz\0counterspell"] == icon and rawequal(icon.places[1][1].cell.a.value, Fake.SECRET)
    )
    assert(ns.bar.laneIcons["Stabby\0kick"].square.calls.SetPoint[4] == 21, "two lanes, centred")
    api.units.target = nil
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(laneKeys() == "Stabby:kick" and icon.square.shown, "a cooldown may be running on it: it stays")
    api.now = 131
    ns.bar.frame.scripts.OnUpdate(ns.bar.frame, 0.6)
    assert(not icon.square.shown and #ns.bar.lanes == 1, "30 seconds on it is gone")
    api.units.target = { name = "Frosty", class = "MAGE" }
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(ns.bar.laneIcons["Frosty\0counterspell"] == icon, "the spare icon is used again")
    assert(icon.places[1][1].cell.a.value ~= Fake.SECRET, "and starts empty")
end

function tests.a_running_icon_outlives_a_change_of_target()
    local api, frame = load({ target = { name = "Apolo Wiz", class = "MAGE" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    api.now = 200
    castLine(frame, Fake.SECRET) -- their Counterspell
    local icon = ns.bar.laneIcons["Apolo Wiz\0counterspell"]
    api.now = 205
    api.units.target = { name = "Stabby", class = "ROGUE" }
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(icon.square.shown and rawequal(icon.places[1][1].cell.a.value, Fake.SECRET), "still counting")
    assert(icon.square.calls.SetPoint[4] == 21, "after the new target's lane")
    assert(icon.dimmed.calls.SetAlpha[1] == 0, "never dimmed while it lingers")
    castLine(frame, "[Stabby] cast Sprint.")
    assert(icon.times[2] == nil, "later casts do not reach it, so nothing pushes its icon out")
    api.now = 212 -- the rogue's Kick lane was fed at 205 and may run until 215
    api.units.target = { name = "Apolo Wiz", class = "MAGE" }
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(ns.bar.laneIcons["Apolo Wiz\0counterspell"] == icon and #ns.bar.lanes == 2)
    assert(rawequal(icon.places[1][1].cell.a.value, Fake.SECRET), "targeted again: same icon, same countdown")
    assert(ns.bar.lanes[1].lingering == nil and ns.bar.lanes[2].lingering == true, "now the rogue's lingers")
    api.now = 231
    ns.bar.frame.scripts.OnUpdate(ns.bar.frame, 0.6)
    assert(icon.places[1][1].cell.a.value == 0, "the cooldown is over")
end

function tests.settings_decide_the_lanes()
    local api, frame, slash = load({ target = { name = "Bo", class = "WARRIOR" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(laneKeys() == "Bo:pummel,Bo:shieldbash")
    ns.options.spells.pummel:SetChecked(false)
    ns.options.spells.pummel.scripts.OnClick(ns.options.spells.pummel)
    assert(laneKeys() == "Bo:shieldbash")
    slash("track npcs")
    assert(laneKeys() == "")
    slash("track both")
    local item = ns.bar.laneIcons["Bo\0shieldbash"].places[1][1]
    assert(item.label.text == "Bo", "the name is on by default, inside the cell so it shows only while lit")
    assert(item.label.calls.SetWidth[1] == 40 and item.label.calls.SetWordWrap[1] == false, "cut to the icon")
    slash("names off")
    assert(item.label.text == "" and api ~= nil)
    slash("size 24")
    assert(item.label.calls.SetWidth[1] == 24)
end

function tests.an_unlit_lane_is_invisible_unless_ready_interrupts_are_shown()
    local _, frame, slash = load({ target = { name = "Apolo Wiz", class = "MAGE" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    local icon = ns.bar.laneIcons["Apolo Wiz\0counterspell"]
    assert(icon.dimmed.calls.SetAlpha[1] == 0, "only the lit icon and its countdown ever show")
    slash("unused on")
    assert(icon.dimmed.calls.SetAlpha[1] == 0.45)
end

function tests.the_lanes_lines_and_widths_can_be_listed()
    local api, frame, slash = load({ target = { name = "Bo", class = "MAGE" } })
    slash("proto widths")
    assert(Fake.Lines(api)[1] == "No lanes: target or focus an enemy player.")
    frame:Fire("PLAYER_TARGET_CHANGED")
    slash("proto widths")
    local lines = Fake.Lines(api)
    local ours = ns.Candidates.Lines("Bo", "Counterspell")
    local first = #ours[1].marked * 6
    local four = "%.2f / %.2f / %.2f / %.2f"
    assert(lines[#lines - 1] == string.format(four .. "  [Bo] cast Counterspell [You].", first, first, first, first))
    local second = #ours[2].marked * 6
    assert(lines[#lines] == string.format(four .. "  [Bo] cast Counterspell.", second, second, second, second))
end

function tests.plain_widths_are_written_down_with_our_own_for_diagnosis()
    local api, frame, slash = load({ target = { name = "Bo", class = "MAGE" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    castLine(frame, "not asked for")
    assert(#api.LegacyInterruptsDB.widthLog == 0, "nothing is written down unless asked")
    slash("notes on")
    castLine(frame, Fake.SECRET)
    local sealed = api.LegacyInterruptsDB.widthLog[1]
    assert(sealed.sealed == true and sealed.widths == nil, "a sealed width is noted, not kept")
    api.now = 250
    castLine(frame, "twelve chars")
    local note = api.LegacyInterruptsDB.widthLog[1]
    assert(note.widths[1] == 72 and note.widths[2] == 72 and note.at == 250 and #note.ours == 2)
    assert(note.ours[1]:find("%[Bo%] cast Counterspell %[You%]%.$"))
end

function tests.a_warlocks_spell_lock_lane_expects_the_pets_name()
    local api, frame = load({ target = { name = "Legacy Foe", class = "WARLOCK" } })
    function api.UnitExists(unit)
        return api.units[unit] ~= nil
    end
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(laneKeys() == "", "no pet in sight: nothing to expect")
    api.units.targetpet = { name = "Shaafenn" }
    api.units.target.name = "Legacy Foe"
    local name = api.GetUnitName
    function api.GetUnitName(unit, ...)
        return unit == "targetpet" and "Shaafenn" or name(unit, ...)
    end
    function api.UnitIsPlayer(unit)
        return unit == "player" or unit == "target"
    end
    frame:Fire("UNIT_PET", "target")
    assert(laneKeys() == "Legacy Foe:spelllock", "the lane is the warlock's")
    local icon = ns.bar.laneIcons["Legacy Foe\0spelllock\0Shaafenn"]
    local expected = #ns.Candidates.Lines("Shaafenn", "Spell Lock")[1].marked * 6
    assert(icon.places[1][1].cell.a.calls.SetMinMaxValues[2] == expected - 0.25, "but the line names the pet")
    assert(icon.places[1][1].label.text == "Legacy Foe" and icon.duration == 30)
end

function tests.a_cell_answers_to_the_proven_font_while_every_font_is_measured()
    local _, frame = load({ target = { name = "Apolo Wiz", class = "MAGE" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    local cell = ns.bar.laneIcons["Apolo Wiz\0counterspell"].places[1][1].cell
    local width = #ns.Candidates.Lines("Apolo Wiz", "Counterspell")[1].marked * 6
    assert(ns.widthProbe:Fonts() == 4 and #ns.laneWatch.lanes[1].signatures[1] == 4, "measured in four")
    assert(#cell.links == ns.Candidates.MATCHED and #cell.links == 1, "matched on the first")
    assert(cell.content == cell.links[1].content)
    for _, link in ipairs(cell.links) do
        assert(link.a.calls.SetMinMaxValues[2] == width - 0.25 and link.b.calls.SetMinMaxValues[1] == width + 0.25)
    end
end

function tests.an_interrupt_is_expected_under_every_name_it_goes_by()
    local api, frame = load({ target = { name = "Bo", class = "DRUID" } })
    api.C_Spell = {
        GetSpellName = function(id)
            return ({ [16979] = "Feral Charge (Bear)", [1238122] = "Feral Charge" })[id]
        end,
    }
    frame:Fire("PLAYER_TARGET_CHANGED")
    local icon = ns.bar.laneIcons["Bo\0feralcharge"]
    assert(#icon.places[1] == 4, "two names, each with and without a destination")
    local texts = table.concat(ns.laneWatch.lanes[1].texts, "|")
    assert(
        texts:find("[Bo] cast Feral Charge (Bear) [You].", 1, true) and texts:find("[Bo] cast Feral Charge.", 1, true)
    )
end

function tests.oneself_and_creatures_get_no_lane()
    local api, frame = load({ target = { name = "Legacy Lock", class = "WARLOCK" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(laneKeys() == "")
    api.units.target = nil
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(laneKeys() == "")
end

function tests.lanes_come_before_the_test_icons()
    local _, frame, slash = load({ target = { name = "Apolo Wiz", class = "MAGE" } })
    frame:Fire("PLAYER_TARGET_CHANGED")
    slash("columns 20")
    slash("test")
    local lane = ns.bar.laneIcons["Apolo Wiz\0counterspell"].square.calls.SetPoint
    local firstIcon = ns.bar.icons[1].frame.calls.SetPoint
    assert(lane[4] < firstIcon[4], "the lane is to the left of the first known icon")
    assert(firstIcon[4] - lane[4] == 42)
end

return tests
