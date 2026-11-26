local addonName, ns, Fake = ...
local LogFilter = ns.LogFilter

-- Repairs of the shared filter setup from the drill of 2026-11-26. The same three tests are in
-- LegacyInterrupts, LegacyECDC and LegacyIncomingCC (docs/combat-log-alignment.md, section 5).
local SLASH, DB = "LEGACYINTERRUPTS", "LegacyInterruptsDB"
local MASKS = { hostilePlayers = 32078, hostileUnits = 32334, mine = 17681 }

local function saved()
    local function filter(name)
        return {
            name = name,
            settings = { lineColoring = true, lineColorPriority = 1, timestamp = true },
            colors = { eventColoring = {} },
            filters = { { eventList = { SWING_DAMAGE = true }, sourceFlags = { [17681] = true } }, { destFlags = {} } },
        }
    end
    return { currentFilter = 2, filters = { filter("My actions"), filter("What happened to me?") } }
end

local function copy(value)
    if type(value) ~= "table" then
        return value
    end
    local result = {}
    for key, inner in pairs(value) do
        result[key] = copy(inner)
    end
    return result
end

local function load(table_)
    local api = Fake.New()
    api.Blizzard_CombatLog_Filters = table_
    api.COMBATLOG_FILTER_HOSTILE_PLAYERS, api.COMBATLOG_FILTER_HOSTILE_UNITS = 32078, 32334
    api.COMBATLOG_FILTER_MINE = 17681
    api.StaticPopupDialogs, api.shownDialogs = {}, {}
    function api.StaticPopup_Show(name)
        api.shownDialogs[#api.shownDialogs + 1] = api.StaticPopupDialogs[name]
    end
    function api.ReloadUI() end
    local frame = ns.Start(api)
    frame:Fire("ADDON_LOADED", addonName)
    return api, frame, api.SlashCmdList[SLASH]
end

local tests = {}

function tests.a_changed_filter_that_is_not_picked_takes_one_reload()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    table_.filters[3].settings.braces = false
    table_.currentFilter = 1
    local api, frame = load(table_)
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(#api.shownDialogs == 1 and table_.currentFilter == 1, "asked once, nothing during the session")
    frame:Fire("PLAYER_LOGOUT") -- what the reload does
    assert(LogFilter.Sound(table_) and LogFilter.IsCurrent(table_), "put right and picked by the one reload")
    assert(#table_.filters == 3, "not added a second time")
    api, frame = load(table_)
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(#api.shownDialogs == 0, "the next login is silent")
end

function tests.filters_that_load_late_are_set_up_at_a_later_entering_world()
    local api, frame = load(nil)
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(#api.shownDialogs == 0 and api[DB].logFilter.pending == nil)
    api.Blizzard_CombatLog_Filters = saved() -- the game's combat log loaded after us
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(#api.shownDialogs == 1 and api[DB].logFilter.pending == "on", "set up once the filters are there")
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(#api.shownDialogs == 1, "asked once a login")
end

function tests.a_changed_copy_that_is_picked_is_said_and_left_alone()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    table_.filters[4] = copy(table_.filters[3])
    table_.filters[4].legacyInterruptsVersion = nil -- a copy made in the game need not carry the mark
    table_.currentFilter = 4
    local api, frame, slash = load(table_)
    assert(LogFilter.ChangedCopy(table_) == false and ns.logSetup:Health() == "ok", "a true copy is as good")
    table_.filters[4].settings.braces = false
    assert(LogFilter.ChangedCopy(table_) == true and ns.logSetup:Health() == "copy")
    frame:Fire("PLAYER_ENTERING_WORLD")
    assert(#api.shownDialogs == 0, "no dialog: the copy is the player's")
    slash("log")
    assert(table.concat(Fake.Lines(api), "\n"):find("changed copy", 1, true), "but the log command says so")
    frame:Fire("PLAYER_LOGOUT")
    assert(table_.currentFilter == 4 and table_.filters[4].settings.braces == false, "never repaired")
    assert(LogFilter.Sound(table_), "the original is untouched and sound")
    table_.currentFilter = 3
    assert(LogFilter.ChangedCopy(table_) == false and ns.logSetup:Health() == "ok", "the original picked")
    assert(LogFilter.ChangedCopy(nil) == false)
end

return tests
