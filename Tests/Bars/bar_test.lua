local addonName, ns, Fake = ...

-- The bar through the whole addon: commands in, frames out.
local function load()
    local api, frame = Fake.Load(ns, addonName)
    return api, frame, api.SlashCmdList.LEGACYINTERRUPTS
end

-- The icon frames that are showing, in creation order. Each icon owns one Cooldown frame.
local function shownIcons(api)
    local icons = {}
    for _, cooldown in ipairs(Fake.Frames(api, "Cooldown")) do
        if cooldown.parent.shown then
            icons[#icons + 1] = { frame = cooldown.parent, cooldown = cooldown }
        end
    end
    return icons
end

local function handle(api)
    return api.frames[2]
end

local tests = {}

function tests.the_bar_starts_empty_with_its_handle_out()
    local api = load()
    assert(#shownIcons(api) == 0)
    assert(handle(api).shown)
    local point = handle(api).calls.SetPoint
    assert(point[1] == "CENTER" and point[2] == api.UIParent and point[5] == -120)
    assert(handle(api).calls.EnableMouse[1] == true)
end

function tests.test_puts_every_interrupt_on_cooldown()
    local api, _, slash = load()
    slash("test")
    local icons = shownIcons(api)
    assert(#icons == 8)
    local started = icons[1].cooldown.calls.SetCooldown
    assert(started[1] == 100 and started[2] == 10, "Kick: 10 seconds from now")
    assert(icons[4].cooldown.calls.SetCooldown[2] == 30, "Counterspell")
    assert(icons[1].frame.calls.SetSize[1] == 40 and icons[1].frame.calls.SetAlpha[1] == 1)
    local first, last = icons[1].frame.calls.SetPoint, icons[8].frame.calls.SetPoint
    assert(first[4] == -147 and last[4] == 147, "eight icons of 40 with 2 between, centred")
    assert(first[5] == 31, "above the handle: 9 + 2 + 20")
end

function tests.icons_leave_when_their_cooldown_ends()
    local api, _, slash = load()
    slash("test")
    local timer = api.timers[#api.timers]
    assert(math.abs(timer.seconds - 5.05) < 0.001, "Earth Shock is the first to end")
    api.now = 105.1
    timer.fn()
    assert(#shownIcons(api) == 7)
    api.now = 200
    api.timers[#api.timers].fn()
    assert(#shownIcons(api) == 0)
end

function tests.an_old_timer_does_not_redraw_a_newer_bar()
    local api, _, slash = load()
    slash("test")
    local old = api.timers[#api.timers]
    slash("clear")
    assert(#shownIcons(api) == 0)
    slash("test")
    local count = #api.timers
    old.fn()
    assert(#api.timers == count, "the stale timer did nothing")
end

function tests.show_unused_keeps_dimmed_placeholders()
    local api, _, slash = load()
    slash("unused on")
    local icons = shownIcons(api)
    assert(#icons == 8)
    assert(icons[1].frame.calls.SetAlpha[1] == 0.45 and icons[1].cooldown.calls.Clear)
    ns.model:Used(ns.Interrupts.ById(2139), "Frosty")
    ns.bar:Refresh()
    icons = shownIcons(api)
    assert(#icons == 8 and icons[4].frame.calls.SetAlpha[1] == 1)
    assert(icons[4].cooldown.calls.SetCooldown[2] == 30)
end

function tests.names_columns_size_and_direction_follow_the_settings()
    local api, _, slash = load()
    slash("names off")
    slash("columns 4")
    slash("size 20")
    slash("grow down")
    slash("test")
    local icons = shownIcons(api)
    local nameText = icons[1].frame.calls.SetSize
    assert(nameText[1] == 20)
    assert(icons[1].frame.calls.SetPoint[5] == -21, "below the handle: 9 + 2 + 10")
    assert(icons[5].frame.calls.SetPoint[5] == -43, "second row one step further down")
    local lines = Fake.Lines(api)
    assert(
        lines[#lines]
            == "size 20, columns 4, padding 2, grow down, names off, unused off, world on, bg on, track both, feed off, feedrows 5, feedtime 30"
    )
    assert(api.LegacyInterruptsDB.settings.columns == 4)
end

-- The name printed on each showing icon ("" when none).
local function names(api)
    local found = {}
    for index = 1, #shownIcons(api) do
        found[index] = ns.bar.icons[index].name.text
    end
    return found
end

function tests.two_casters_of_one_interrupt_are_told_apart_by_name()
    local api, _, slash = load()
    slash("names auto")
    local counterspell, kick = ns.Interrupts.ById(2139), ns.Interrupts.ById(1766)
    ns.model:Used(counterspell, "Frosty")
    ns.model:Used(kick, "Stabby")
    ns.bar:Refresh()
    assert(table.concat(names(api), "|") == "|", "one of each: no names")
    ns.model:Used(counterspell, "Icy")
    ns.bar:Refresh()
    assert(#shownIcons(api) == 3)
    assert(table.concat(names(api), "|") == "Frosty||Icy", "both Counterspells named, the Kick not")
    api.now = 111
    ns.bar:Refresh()
    assert(table.concat(names(api), "|") == "Frosty|Icy", "the Kick is over")
end

function tests.names_can_be_always_or_never()
    local api, _, slash = load()
    ns.model:Used(ns.Interrupts.ById(2139), "Frosty")
    slash("names on")
    assert(names(api)[1] == "Frosty")
    ns.model:Used(ns.Interrupts.ById(2139), "Icy")
    slash("names off")
    assert(table.concat(names(api), "|") == "|")
end

function tests.test_takes_a_number_of_casters()
    local api, _, slash = load()
    slash("test 2")
    assert(#shownIcons(api) == 16)
    local found = names(api)
    assert(found[1] == "Test 1" and found[2] == "Test 2" and found[16] == "Test 2")
    slash("clear")
    slash("test 99")
    assert(#shownIcons(api) == 32, "five casters at most, and the bar holds 32 icons")
end

function tests.an_interrupt_left_off_never_shows()
    local api, _, slash = load()
    ns.Settings.SetTracked(api.LegacyInterruptsDB.settings, "silence", false)
    slash("test")
    assert(#shownIcons(api) == 7)
    ns.model:Used(ns.Interrupts.ById(15487), "Shadow")
    slash("unused on")
    assert(#shownIcons(api) == 7)
end

function tests.only_the_tracked_kind_of_unit_gets_on_the_bar()
    local api, _, slash = load()
    local pummel, kick = ns.Interrupts.ById(6552), ns.Interrupts.ById(1766)
    slash("track players")
    ns.model:Used(pummel, "Defias Enforcer", "npc")
    ns.model:Used(kick, "Stabby", "player")
    ns.bar:Refresh()
    assert(#shownIcons(api) == 1)
    slash("track npcs")
    ns.model:Used(pummel, "Defias Enforcer", "npc")
    ns.model:Used(kick, "Shanky", "player")
    ns.bar:Refresh()
    assert(#shownIcons(api) == 2, "what was already running stays")
    slash("test")
    assert(#shownIcons(api) == 10, "the test always shows")
end

function tests.a_wrong_value_says_what_is_expected()
    local api, _, slash = load()
    slash("size huge")
    assert(Fake.Lines(api)[1] == "size takes a number from 16 to 100")
    assert(api.LegacyInterruptsDB.settings.size == 40)
end

function tests.lock_hides_the_handle_and_stops_the_mouse()
    local api, _, slash = load()
    slash("lock")
    assert(handle(api).calls.EnableMouse[1] == false)
    assert(api.LegacyInterruptsDB.settings.locked == true)
    handle(api).scripts.OnDragStart()
    assert(handle(api).calls.StartMoving == nil)
    slash("unlock")
    handle(api).scripts.OnDragStart()
    assert(handle(api).calls.StartMoving)
end

function tests.a_drag_saves_the_position_and_reset_forgets_it()
    local api, _, slash = load()
    handle(api):SetPoint("TOPLEFT", api.UIParent, "BOTTOMLEFT", 300, 400)
    handle(api).scripts.OnDragStop()
    local position = api.LegacyInterruptsDB.settings.position
    assert(position.point == "TOPLEFT" and position.relativePoint == "BOTTOMLEFT")
    assert(position.x == 300 and position.y == 400)
    slash("reset")
    assert(api.LegacyInterruptsDB.settings.position == nil)
    assert(handle(api).calls.SetPoint[1] == "CENTER")
end

function tests.the_bar_hides_where_it_is_switched_off()
    local api, frame, slash = load()
    slash("bg off")
    slash("test")
    assert(handle(api).shown and #shownIcons(api) == 8)
    function api.IsInInstance()
        return true, "pvp"
    end
    frame:Fire("ZONE_CHANGED_NEW_AREA")
    assert(not handle(api).shown)
    assert(#shownIcons(api) == 0)
end

return tests
