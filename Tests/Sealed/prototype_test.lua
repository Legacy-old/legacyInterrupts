local addonName, ns, Fake = ...

-- The sealed id prototype through the whole addon. The fake cannot clip, so these tests prove what is
-- fed where and that a secret is never touched; whether the client then shows the right cell is an
-- in-game question.
local function load()
    local api, frame = Fake.Load(ns, addonName)
    api.C_Spell = {
        GetSpellName = function(id)
            return id
        end,
        GetSpellTexture = function(id)
            return id
        end,
    }
    return api, frame, api.SlashCmdList.LEGACYINTERRUPTS
end

local function row(index)
    return ns.prototype.rows[index]
end

local tests = {}

function tests.runs_join_consecutive_ids()
    local runs = ns.Runs.Of({ 8046, 8042, 8044, 8045, 10412, 10413, 10414, 8044 })
    assert(#runs == 3)
    assert(runs[1][1] == 8042 and runs[1][2] == 8042)
    assert(runs[2][1] == 8044 and runs[2][2] == 8046)
    assert(runs[3][1] == 10412 and runs[3][2] == 10414)
end

function tests.the_window_is_built_on_first_use()
    local api, _, slash = load()
    local before = #api.frames
    assert(not ns.prototype:IsOpen())
    slash("proto")
    assert(ns.prototype:IsOpen() and #api.frames > before + 300)
    assert(#row(1).cells == 13, "thirteen runs of ids for the eight interrupts")
    slash("proto")
    assert(not ns.prototype:IsOpen())
end

function tests.a_cell_spans_its_run_on_two_bars()
    local _, _, slash = load()
    slash("proto")
    local kick = row(1).cells[1]
    assert(kick.cell.a.calls.SetMinMaxValues[1] == 1765 and kick.cell.a.calls.SetMinMaxValues[2] == 1766)
    assert(kick.cell.b.calls.SetMinMaxValues[1] == 1769 and kick.cell.b.calls.SetMinMaxValues[2] == 1770)
    assert(kick.cell.content.calls.SetClipsChildren[1] == true and kick.duration == 10)
end

function tests.a_sealed_cast_is_fed_on_untouched()
    local api, frame, slash = load()
    slash("proto")
    api.now = 250
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "target", Fake.SECRET, Fake.SECRET)
    local first = row(1)
    for _, item in ipairs(first.cells) do
        assert(rawequal(item.cell.a.value, Fake.SECRET) and rawequal(item.cell.b.value, Fake.SECRET))
        assert(item.cooldown.calls.SetCooldown[1] == 250 and item.cooldown.calls.SetCooldown[2] == item.duration)
    end
    assert(rawequal(first.name.text, Fake.SECRET), "the name the client gave goes straight to the text")
    assert(first.facts.text == "#1  target  id sealed")
end

function tests.newest_is_on_top_and_six_are_kept()
    local api, frame, slash = load()
    slash("proto")
    for index = 1, 8 do
        api.now = 300 + index
        frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "focus", "cast", 1000 + index)
    end
    assert(row(1).facts.text == "#8  focus  id 1008" and row(6).facts.text == "#3  focus  id 1003")
    assert(row(2).cells[1].cooldown.calls.SetCooldown[1] == 307, "a row keeps its own cast's start time")
end

function tests.only_watched_units_and_only_while_open()
    local api, frame, slash = load()
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast", 1766)
    slash("proto")
    assert(type(row(1).facts.text) ~= "string", "nothing was kept while the window was closed")
    api.hostile.nameplate2 = true
    api.hostile.nameplate3 = false
    api.now = 400
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 1)
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 2)
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate3", "cast", 3)
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate2", "cast", 4)
    assert(row(1).facts.text == "#1  nameplate2  id 4")
    api.hostile.nameplate5 = Fake.SECRET
    api.now = 401
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate5", "cast", 5)
    assert(row(1).facts.text == "#2  nameplate5  id 5", "a sealed answer counts as watched")
    api.now = 402
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", Fake.SECRET, "cast", Fake.SECRET)
    assert(row(1).facts.text == "#3  sealed unit  id sealed")
end

function tests.one_cast_seen_through_two_tokens_counts_once()
    local api, frame, slash = load()
    slash("proto")
    api.hostile.nameplate1 = true
    api.now = 500
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast", 6552)
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "cast", 6552)
    assert(row(1).facts.text == "#1  target  id 6552" and row(2).facts.text == "")
end

function tests.test_feeds_each_interrupt_in_turn_and_clear_empties()
    local _, _, slash = load()
    slash("proto test")
    assert(ns.prototype:IsOpen() and row(1).facts.text == "#1  test  id 1766")
    assert(row(1).cells[1].cell.a.value == 1766 and row(1).name.text == 1766)
    ns.prototype.testButton.scripts.OnClick()
    assert(row(1).facts.text == "#2  test  id 6552" and row(2).facts.text == "#1  test  id 1766")
    ns.prototype.clearButton.scripts.OnClick()
    assert(row(1).facts.text == "" and row(1).cells[1].cell.a.value == 0)
    assert(row(1).cells[1].cooldown.calls.Clear)
end

function tests.a_combat_log_line_is_drawn_sealed_with_its_plain_colour()
    local api, frame, slash = load()
    frame:Fire("COMBAT_LOG_MESSAGE", "ignored while closed", 1, 1, 1, 1)
    slash("proto")
    api.now = 600
    frame:Fire("COMBAT_LOG_MESSAGE", Fake.SECRET, 124 / 255, 0.50196, 131 / 255, 7)
    local line = ns.prototype.log.lines[1]
    assert(rawequal(line.text.text, Fake.SECRET), "the text goes to the widget untouched")
    assert(line.facts.text == "#1  rgb 124 128 131  0s ago")
    local colour = line.text.calls.SetTextColor
    assert(math.abs(colour[1] - 124 / 255) < 0.001 and math.abs(colour[3] - 131 / 255) < 0.001)
    api.now = 603.4
    ns.prototype:Elapsed(0.6)
    assert(line.facts.text == "#1  rgb 124 128 131  3s ago")
end

function tests.a_sealed_colour_is_said_not_shown()
    local api, frame, slash = load()
    slash("proto")
    frame:Fire("COMBAT_LOG_MESSAGE", "You hit.", Fake.SECRET, 1, 1, 0)
    local line = ns.prototype.log.lines[1]
    assert(line.facts.text == "#1  colour sealed  0s ago" and line.text.text == "You hit.")
    assert(line.text.calls.SetTextColor[1] == 1)
    for index = 2, 10 do
        api.now = 100 + index
        frame:Fire("COMBAT_LOG_MESSAGE", "line " .. index, 1, 1, 1, 0)
    end
    assert(ns.prototype.log.lines[1].text.text == "line 10" and ns.prototype.log.lines[8].text.text == "line 3")
    ns.prototype.clearButton.scripts.OnClick()
    assert(ns.prototype.log.lines[1].text.text == "")
end

function tests.the_games_log_lines_are_kept_on_while_the_window_is_open()
    local api, _, slash = load()
    slash("feed off") -- with the feed on, the lines stay on after the window closes (feed_test)
    local enabled, calls = false, {}
    api.C_CombatLog = {
        AreFilteredEventsEnabled = function()
            return enabled
        end,
        SetFilteredEventsEnabled = function(on)
            enabled = on
            calls[#calls + 1] = on
        end,
    }
    slash("proto")
    assert(enabled == true)
    slash("proto")
    assert(enabled == false and #calls == 2, "turned off again, since we turned them on")
    enabled = true
    slash("proto")
    slash("proto")
    assert(enabled == true and #calls == 2, "already on: left alone, both ways")
    enabled = false
    slash("proto")
    api.COMBATLOG = {
        IsShown = function()
            return true
        end,
    }
    slash("proto")
    assert(enabled == true, "Blizzard's own window is showing: left on")
end

function tests.duel_opens_the_window_and_records_in_one_command()
    local api, frame, slash = load()
    slash("duel")
    assert(ns.prototype:IsOpen() and ns.probe:IsRunning())
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "target", Fake.SECRET, Fake.SECRET)
    assert(row(1).facts.text == "#1  target  id sealed", "the window shows it")
    local session = api.LegacyInterruptsDB.probe.sessions[1]
    assert(session.counts.UNIT_SPELLCAST_SUCCEEDED == 1, "and the recording keeps it")
    ns.prototype.markButtons[3].scripts.OnClick()
    local marked = false
    for _, line in ipairs(session.log) do
        marked = marked or line:find("\tMARK\tinterrupt used with nothing to hit$") ~= nil
    end
    assert(marked)
    slash("duel")
    assert(not ns.probe:IsRunning() and ns.prototype:IsOpen(), "the window stays for reading")
    assert(frame.events.UNIT_SPELLCAST_SUCCEEDED and frame.events.COMBAT_LOG_MESSAGE, "the window still listens")
    local lines = Fake.Lines(api)
    assert(lines[#lines] == "Type /reload to save it to disk.")
end

return tests
