local addonName, ns, Fake = ...

-- The text feed under the bar, through the whole addon: combat log lines in, rows out.
local CAST = { 1, 128 / 255, 0 }

-- The text rows are off unless asked for (D-19); these tests ask.
local function load()
    local api, frame = Fake.Load(ns, addonName)
    api.LegacyInterruptsDB.settings.feedText = true
    return api, frame, api.SlashCmdList.LEGACYINTERRUPTS
end

local function castLine(frame, text)
    frame:Fire("COMBAT_LOG_MESSAGE", text, CAST[1], CAST[2], CAST[3], 0)
end

-- "age text" of each row that shows something, top row first.
local function rows()
    local found = {}
    for _, row in ipairs(ns.feedList.rows) do
        local age, text = row.age.text, row.text.text
        if type(age) == "string" and age ~= "" then
            found[#found + 1] = age .. " " .. (rawequal(text, Fake.SECRET) and "<secret>" or text)
        end
    end
    return table.concat(found, "|")
end

local tests = {}

function tests.lines_keep_the_newest_and_forget_the_old()
    local lines = ns.FeedLines.New()
    local first, second, third = { at = 10 }, { at = 20 }, { at = 30 }
    lines:Add(first)
    lines:Add(second)
    lines:Add(third)
    local active = lines:Active(35, 30, 2)
    assert(#active == 2 and active[1] == third and active[2] == second)
    assert(#lines:Active(45, 30, 5) == 2, "the one from 10 is 35 old: gone")
    assert(lines:Remove(second) == true and lines:Remove(second) == false)
    lines:Clear()
    assert(#lines:Active(45, 30, 5) == 0)
end

function tests.an_enemy_instant_shows_without_the_prototype_window()
    local api, frame = load()
    assert(not ns.feedList.frame.shown)
    api.now = 200
    castLine(frame, Fake.SECRET)
    assert(ns.feedList.frame.shown and rows() == "0s <secret>", "the sealed line goes to the row untouched")
    api.now = 207.9
    ns.feedList.frame.scripts.OnUpdate(ns.feedList.frame, 0.3)
    assert(rows() == "7s <secret>")
end

function tests.newest_on_top_rows_and_time_follow_the_settings()
    local api, frame, slash = load()
    slash("feedrows 2")
    slash("feedtime 10")
    for index = 1, 3 do
        api.now = 300 + index
        castLine(frame, "line " .. index)
    end
    assert(rows() == "0s line 3|1s line 2")
    api.now = 312.5
    ns.feedList:Refresh()
    assert(rows() == "9s line 3", "line 2 is over 10 old and gone")
    api.now = 320
    ns.feedList:Refresh()
    assert(rows() == "" and not ns.feedList.frame.shown)
end

function tests.hard_casts_stay_off_the_feed_with_the_window_closed()
    local api, frame = load()
    api.now = 400
    frame:Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast", Fake.SECRET)
    castLine(frame, "Frostbolt")
    assert(rows() == "")
    api.now = 410
    castLine(frame, "Blizzard")
    assert(rows() == "0s Blizzard")
    api.now = 410.2
    api.hostile.nameplate3 = true
    frame:Fire("UNIT_SPELLCAST_CHANNEL_START", "nameplate3", "cast", Fake.SECRET)
    assert(rows() == "", "an enemy nameplate's channel takes the line back")
end

function tests.the_feed_sits_away_from_the_icons()
    local _, frame, slash = load()
    castLine(frame, "Kick")
    local point = ns.feedList.frame.calls.SetPoint
    assert(point[1] == "TOP" and point[2] == ns.bar.frame and point[3] == "BOTTOM", "icons grow up: text below")
    slash("grow down")
    point = ns.feedList.frame.calls.SetPoint
    assert(point[1] == "BOTTOM" and point[3] == "TOP")
end

function tests.feed_off_shows_nothing_and_keeps_nothing()
    local _, frame, slash = load()
    slash("feed off")
    castLine(frame, "Kick")
    assert(rows() == "")
    slash("feed on")
    assert(rows() == "", "what came while it was off is not kept")
    castLine(frame, "Pummel")
    assert(rows() == "0s Pummel")
end

function tests.test_and_clear_reach_the_feed()
    local _, _, slash = load()
    slash("test")
    assert(rows() == "0s [Test 1] cast Counterspell [You].|4s [Test 2] cast Kick [You].|9s [Test 1] cast Pummel.")
    slash("clear")
    assert(rows() == "")
    ns.options.buttons.test.scripts.OnClick()
    assert(rows() ~= "")
end

function tests.the_game_is_asked_for_log_lines_again_at_combat_and_login()
    local api, frame, slash = load()
    local enabled, asked = false, 0
    api.C_CombatLog = {
        AreFilteredEventsEnabled = function()
            return enabled
        end,
        SetFilteredEventsEnabled = function(on)
            enabled, asked = on, asked + 1
        end,
    }
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(enabled == true and asked == 1)
    enabled = false -- the player opened and closed the game's Combat Log tab
    frame:Fire("PLAYER_REGEN_DISABLED")
    assert(enabled == true and asked == 2)
    slash("proto")
    slash("proto")
    assert(enabled == true, "closing the prototype window does not stop the feed's lines")
    slash("feed off")
    enabled = false
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(enabled == true and asked == 3, "the icons on the bar need the lines too, text or not")
end

function tests.the_options_switch_turns_the_feed_off()
    local _, frame = load()
    local check = ns.options.checks.feed
    check:SetChecked(false)
    check.scripts.OnClick(check)
    castLine(frame, "Kick")
    assert(rows() == "")
end

return tests
