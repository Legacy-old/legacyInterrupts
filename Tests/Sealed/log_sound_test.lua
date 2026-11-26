local _, ns = ...
local LogFilter = ns.LogFilter

local MASKS = { hostilePlayers = 32078, hostileUnits = 32334, mine = 17681 }

-- Blizzard's saved table as the owner has it: two filters, the second picked.
local function saved()
    local function filter(name)
        return {
            name = name,
            quickButtonName = name,
            settings = { lineColoring = true, lineColorPriority = 1, timestamp = true, hideBuffs = true },
            colors = { eventColoring = { SPELL_DAMAGE = { r = 0.5, g = 0.5, b = 0.5, a = 1 } }, unitColoring = {} },
            filters = { { eventList = { SWING_DAMAGE = true }, sourceFlags = { [17681] = true } }, { destFlags = {} } },
        }
    end
    return { currentFilter = 2, filters = { filter("My actions"), filter("What happened to me?") } }
end

local tests = {}

-- The soundness rule shared with the other two addons (docs/combat-log-alignment.md, section 5).
function tests.a_filter_of_a_newer_version_is_theirs_to_keep_right()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    local theirs = table_.filters[3]
    theirs.legacyInterruptsVersion, theirs.tooltip, theirs.settings.braces = 5, "theirs", false
    table_.currentFilter = 1
    assert(LogFilter.Sound(table_) == true and LogFilter.Refresh(table_, MASKS) == false, "not rebuilt at logout")
    local ok, previous = LogFilter.Install(table_, MASKS)
    assert(ok and previous == "My actions" and table_.currentFilter == 3, "picked")
    assert(table_.filters[3] == theirs and theirs.tooltip == "theirs" and theirs.legacyInterruptsVersion == 5)
end

function tests.every_kind_of_line_must_be_on_and_in_its_colour()
    for _, kind in ipairs(LogFilter.KINDS) do
        local table_ = saved()
        LogFilter.Install(table_, MASKS)
        local ours = table_.filters[3]
        ours.filters[1].eventList[kind.event] = nil
        assert(LogFilter.Sound(table_) == false, kind.event .. " switched off")
        assert(LogFilter.Refresh(table_, MASKS) == true and LogFilter.Sound(table_) == true)
        ours = table_.filters[3]
        ours.colors.eventColoring[kind.event].g = 0.75
        assert(LogFilter.Sound(table_) == false, kind.event .. " in another colour")
        ours.colors.eventColoring[kind.event] = nil
        assert(LogFilter.Sound(table_) == false, kind.event .. " with no colour")
        assert(LogFilter.Refresh(table_, MASKS) == true and LogFilter.Sound(table_) == true)
        assert(LogFilter.KindOf({ kind.colour[1], kind.colour[2], kind.colour[3] }) == kind.label)
    end
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    table_.filters[3].colors.eventColoring = nil
    assert(LogFilter.Sound(table_) == false)
    table_.filters[3].colors = nil
    assert(LogFilter.Sound(table_) == false and LogFilter.Refresh(table_, MASKS) == true and LogFilter.Sound(table_))
end

function tests.an_older_or_unmarked_filter_is_rebuilt_and_a_sound_one_is_not()
    local table_ = saved()
    LogFilter.Install(table_, MASKS)
    assert(LogFilter.Sound(table_) == true and LogFilter.Refresh(table_, MASKS) == false)
    for _, mark in ipairs({ 3, "4", false }) do
        table_.filters[3].legacyInterruptsVersion = mark or nil
        assert(LogFilter.Sound(table_) == false, "mark " .. tostring(mark))
        assert(LogFilter.Refresh(table_, MASKS) == true and table_.filters[3].legacyInterruptsVersion == 4)
    end
    local built = table_.filters[3]
    table_.currentFilter = 1
    assert(LogFilter.Install(table_, MASKS) == true and table_.currentFilter == 3)
    assert(table_.filters[3] ~= built and LogFilter.Sound(table_) == true, "installing builds it anew, as before")
end

return tests
