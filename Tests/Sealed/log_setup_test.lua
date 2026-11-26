local addonName, ns, Fake = ...
local LogFilter = ns.LogFilter

local MASKS = { hostilePlayers = 32078, hostileUnits = 32334, mine = 17681 }

-- Blizzard's saved table as the owner has it: two filters, the second picked.
local function saved()
    local function filter(name)
        return {
            name = name,
            quickButtonName = name,
            hasQuickButton = true,
            quickButtonDisplay = { solo = true, party = true, raid = true },
            settings = { lineColoring = true, lineColorPriority = 1, timestamp = true, hideBuffs = true },
            colors = { eventColoring = { SPELL_DAMAGE = { r = 0.5, g = 0.5, b = 0.5, a = 1 } }, unitColoring = {} },
            filters = { { eventList = { SWING_DAMAGE = true }, sourceFlags = { [17681] = true } }, { destFlags = {} } },
        }
    end
    return { currentFilter = 2, filters = { filter("My actions"), filter("What happened to me?") } }
end

local function load(table_)
    local api = Fake.New()
    api.Blizzard_CombatLog_Filters = table_
    api.COMBATLOG_FILTER_HOSTILE_PLAYERS, api.COMBATLOG_FILTER_HOSTILE_UNITS = 32078, 32334
    api.COMBATLOG_FILTER_MINE = 17681
    local frame = ns.Start(api)
    frame:Fire("ADDON_LOADED", addonName)
    return api, frame, api.SlashCmdList.LEGACYINTERRUPTS
end

-- The automatic setup of the combat log filter (D-17), through the whole addon.
local tests = {}

function tests.a_failed_setup_is_said_at_the_next_login()
    local api, frame, slash = load(nil)
    slash("log on")
    frame:Fire("PLAYER_LOGOUT")
    local state = api.LegacyInterruptsDB.logFilter
    assert(state.failed == "the game has no saved combat log filters yet" and state.pending == nil)
    frame:Fire("PLAYER_ENTERING_WORLD")
    local lines = Fake.Lines(api)
    assert(lines[#lines] == "The combat log filter was not added: the game has no saved combat log filters yet.")
    assert(state.failed == nil)
end

-- The game's own dialog, as far as the addon uses it.
local function withDialogs(api)
    api.StaticPopupDialogs, api.shownDialogs, api.reloads = {}, {}, 0
    function api.StaticPopup_Show(name)
        api.shownDialogs[#api.shownDialogs + 1] = api.StaticPopupDialogs[name]
    end
    function api.ReloadUI()
        api.reloads = api.reloads + 1
    end
end

function tests.the_first_login_sets_it_up_and_offers_the_reload()
    local table_ = saved()
    local api, frame = load(table_)
    withDialogs(api)
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(#api.shownDialogs == 1 and api.shownDialogs[1].button1 == "Reload")
    assert(api.shownDialogs[1].text:find("combat log filter named 'Interrupts'", 1, true))
    assert(api.LegacyInterruptsDB.logFilter.pending == "on" and #table_.filters == 2)
    api.shownDialogs[1].OnAccept()
    assert(api.reloads == 1)
    frame:Fire("PLAYER_LOGOUT") -- what the reload does
    assert(#table_.filters == 3 and table_.currentFilter == 3)
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(#api.shownDialogs == 1, "asked once a login")
end

function tests.later_still_sets_it_up_at_the_next_logout()
    local table_ = saved()
    local api, frame = load(table_)
    withDialogs(api)
    frame:Fire("PLAYER_ENTERING_WORLD")
    api.shownDialogs[1].OnCancel()
    assert(api.reloads == 0)
    frame:Fire("PLAYER_LOGOUT")
    assert(#table_.filters == 3 and table_.currentFilter == 3)
end

function tests.a_changed_or_older_filter_asks_for_a_reload_and_is_put_right()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    table_.filters[3].settings.braces = false -- as a tester's copy of their own filter had it
    local api, frame = load(table_)
    withDialogs(api)
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(#api.shownDialogs == 1 and api.shownDialogs[1].text:find("put its combat log filter right", 1, true))
    frame:Fire("PLAYER_LOGOUT")
    assert(table_.filters[3].settings.braces == true and table_.currentFilter == 3)
    assert(LogFilter.Sound(table_))
end

function tests.once_set_up_a_login_is_silent()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    local api, frame = load(table_)
    withDialogs(api)
    local before = #api.messages
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(#api.shownDialogs == 0 and #api.messages == before)
end

function tests.another_filter_picked_is_put_right_at_the_next_reload()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    table_.currentFilter = 1
    local api, frame = load(table_)
    withDialogs(api)
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(#api.shownDialogs == 1 and table_.currentFilter == 1, "offered, and nothing changed mid-session")
    assert(api.shownDialogs[1].text:find("^The combat log is on another filter"))
    assert(api.LegacyInterruptsDB.logFilter.pending == "on")
    frame:Fire("PLAYER_LOGOUT")
    assert(table_.currentFilter == 3 and #table_.filters == 3, "picked again, not added again")
end

function tests.only_the_first_of_the_addons_by_name_asks()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    table_.currentFilter = 1
    local api, frame = load(table_)
    withDialogs(api)
    api.loadedAddOns.LegacyECDC = true
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(#api.shownDialogs == 0, "LegacyECDC comes first by name: it asks")
    assert(api.LegacyInterruptsDB.logFilter.pending == "on", "but this one repairs at logout as well")
end

function tests.fix_picks_the_filter_again_by_a_reload()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    table_.currentFilter = 1
    local api, frame, slash = load(table_)
    local reloads = 0
    function api.ReloadUI()
        reloads = reloads + 1
    end
    slash("log off") -- an earlier opt-out ends when the player asks for the fix
    api.loadedAddOns.LegacyECDC = nil
    slash("fix")
    local state = api.LegacyInterruptsDB.logFilter
    assert(reloads == 1 and state.pending == "on" and state.optedOut == nil)
    assert(table_.currentFilter == 1, "nothing is applied during the session")
    frame:Fire("PLAYER_LOGOUT")
    assert(table_.currentFilter == 3)
    api.ReloadUI = nil
    slash("fix")
    local lines = Fake.Lines(api)
    assert(lines[#lines] == "Type /reload to pick the 'Interrupts' combat log filter again.")
end

function tests.a_copy_of_the_filter_picked_counts_as_picked()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    table_.filters[4] = { name = "Interrupts", settings = {}, colors = {}, filters = {} }
    table_.currentFilter = 4 -- a copy made in the game's chat settings
    assert(LogFilter.IsCurrent(table_) == true and LogFilter.Find(table_) == 3)
    table_.currentFilter = 9
    assert(LogFilter.IsCurrent(table_) == false and LogFilter.IsCurrent(nil) == false)
end

function tests.the_filter_stays_while_another_addon_that_uses_it_is_loaded()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    local api, frame, slash = load(table_)
    api.loadedAddOns.LegacyIncomingCC = true
    slash("log off")
    local state = api.LegacyInterruptsDB.logFilter
    assert(state.optedOut == true and state.pending == nil)
    frame:Fire("PLAYER_LOGOUT")
    assert(#table_.filters == 3 and table_.currentFilter == 3, "it is theirs too")
    local lines = Fake.Lines(api)
    assert(lines[#lines] == "The 'Interrupts' combat log filter stays: LegacyIncomingCC uses it too.")
    api.loadedAddOns.LegacyIncomingCC = nil
    slash("log off")
    frame:Fire("PLAYER_LOGOUT")
    assert(#table_.filters == 2, "alone, it is taken out")
end

function tests.log_off_stops_the_automatic_setup()
    local table_ = saved()
    local api, frame, slash = load(table_)
    withDialogs(api)
    slash("log off")
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(#api.shownDialogs == 0 and api.LegacyInterruptsDB.logFilter.optedOut == true)
    frame:Fire("PLAYER_LOGOUT")
    assert(#table_.filters == 2)
    slash("log on")
    assert(api.LegacyInterruptsDB.logFilter.optedOut == nil)
end

function tests.without_the_dialog_system_it_says_what_to_type()
    local api, frame = load(saved())
    frame:Fire("PLAYER_ENTERING_WORLD")
    local lines = Fake.Lines(api)
    assert(lines[#lines] == "Type /reload to finish.")
    assert(api.LegacyInterruptsDB.logFilter.pending == "on")
end

function tests.before_the_games_filters_exist_nothing_is_asked()
    local api, frame = load(nil)
    withDialogs(api)
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(#api.shownDialogs == 0 and api.LegacyInterruptsDB.logFilter.pending == nil)
end

function tests.another_filter_picked_shows_a_warning_under_the_bar()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    local _, frame = load(table_)
    local function firstRow()
        local row = ns.feedList.rows[1]
        return row and row.text.text or nil
    end
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(not ns.feedList.frame.shown, "ours is picked: nothing to say")
    table_.currentFilter = 1 -- the player clicks "My actions" in the Combat Log tab
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(ns.feedList.frame.shown)
    assert(firstRow() == "Enemy casts are not seen: wrong combat log filter.")
    assert(ns.feedList.rows[2].text.text == "Click Interrupts above the Combat Log, or:")
    assert(ns.feedList.rows[1].age.text == "" and ns.feedList.fixButton.shown)
    local fixed = 0
    ns.feedList.fix = function()
        fixed = fixed + 1
    end
    ns.feedList.fixButton.scripts.OnClick()
    assert(fixed == 1)
    table_.currentFilter = 3 -- and clicks "Interrupts" again
    frame:Fire("PLAYER_REGEN_DISABLED")
    assert(not ns.feedList.frame.shown)
    table_.currentFilter = 1
    frame:Fire("PLAYER_TARGET_CHANGED")
    assert(ns.feedList.frame.shown, "the warning shows whether or not text rows are wanted")
end

function tests.log_off_takes_the_filter_out_when_another_is_picked_and_keeps_that_pick()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    table_.currentFilter = 2 -- the player clicked their second filter in the Combat Log tab
    local picked = table_.filters[2].name
    local api, frame, slash = load(table_)
    slash("log off")
    assert(api.LegacyInterruptsDB.logFilter.pending == "off", "installed, so there is something to take out")
    frame:Fire("PLAYER_LOGOUT")
    assert(#table_.filters == 2 and LogFilter.Find(table_) == nil)
    assert(table_.filters[table_.currentFilter].name == picked, "their own pick is still picked")
    slash("log off")
    local lines = Fake.Lines(api)
    assert(lines[#lines] == "The combat log filter is already off.")
end

return tests
