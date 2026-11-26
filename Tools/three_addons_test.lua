-- The three addons' real LogFilter.lua and LogSetup.lua, run against ONE saved filter table, as
-- they would be in one game client (docs/combat-log-alignment.md, section 5).
-- Run from anywhere: lua Tools/three_addons_test.lua
-- The three repositories lie side by side; this file is in one of them.
local here = (arg and arg[0] or "Tools/three_addons_test.lua"):gsub("\\", "/")
local ROOT = here:match("^(.-)[^/]+/Tools/[^/]+$") or "../"
local ADDONS = {
    {
        name = "LegacyECDC",
        filter = "legacyECDC/Domain/Sealed/LogFilter.lua",
        setup = "legacyECDC/Application/Sealed/LogSetup.lua",
        key = "SealedLogSetup",
    },
    {
        name = "LegacyIncomingCC",
        filter = "legacyIncommingCc/Domain/Log/LogFilter.lua",
        setup = "legacyIncommingCc/Application/Log/LogSetup.lua",
        key = "LogSetup",
    },
    {
        name = "LegacyInterrupts",
        filter = "legacyInterrupts/Domain/Sealed/LogFilter.lua",
        setup = "legacyInterrupts/Application/Sealed/LogSetup.lua",
        key = "SealedLogSetup",
    },
}
local MASKS = { hostilePlayers = 32078, hostileUnits = 32334, mine = 17681 }

local function filter(name)
    return {
        name = name,
        quickButtonName = name,
        hasQuickButton = true,
        quickButtonDisplay = { solo = true, party = true, raid = true },
        settings = { lineColoring = true, lineColorPriority = 1, timestamp = true, braces = false },
        colors = { eventColoring = {}, unitColoring = {} },
        filters = { { eventList = { SWING_DAMAGE = true }, sourceFlags = { [17681] = true } }, { destFlags = {} } },
    }
end

local function dump(value, indent)
    indent = indent or ""
    if type(value) ~= "table" then
        return tostring(value)
    end
    local keys = {}
    for key in pairs(value) do
        keys[#keys + 1] = key
    end
    table.sort(keys, function(a, b)
        return tostring(a) < tostring(b)
    end)
    local parts = {}
    for _, key in ipairs(keys) do
        parts[#parts + 1] = indent .. tostring(key) .. "=" .. dump(value[key], indent .. " ")
    end
    return "{" .. table.concat(parts, ",") .. "}"
end

-- A client with the given addons installed; each has its own saved state, all share `saved`.
local function world(names, saved, states)
    local w = { saved = saved, dialogs = {}, reloads = 0, said = {}, setups = {}, states = states or {} }
    local loaded = {}
    for _, name in ipairs(names) do
        loaded[name] = true
    end
    for _, addon in ipairs(ADDONS) do
        if loaded[addon.name] then
            local ns = {}
            assert(loadfile(ROOT .. addon.filter))(addon.name, ns)
            assert(loadfile(ROOT .. addon.setup))(addon.name, ns)
            w.states[addon.name] = w.states[addon.name] or {}
            w.setups[addon.name] = ns[addon.key].New({
                client = {
                    LogFilters = function()
                        return w.saved
                    end,
                    LogMasks = function()
                        return MASKS
                    end,
                    AddonLoaded = function(_, other)
                        return loaded[other] == true
                    end,
                },
                state = w.states[addon.name],
                output = function(text)
                    w.said[#w.said + 1] = addon.name .. ": " .. text
                end,
                askReload = function(text)
                    w.dialogs[#w.dialogs + 1] = { by = addon.name, text = text }
                end,
                reload = function()
                    w.reloads = w.reloads + 1
                    return true
                end,
            })
            w.LogFilter = ns.LogFilter
        end
    end
    function w.each(event)
        for _, addon in ipairs(ADDONS) do
            if w.setups[addon.name] then
                w.setups[addon.name]:OnEvent(event)
            end
        end
    end
    return w
end

-- A session: login, optionally something in between, logout. Returns the world; `states` carry on.
local function session(names, saved, states, during)
    local w = world(names, saved, states)
    w.each("PLAYER_ENTERING_WORLD")
    if during then
        during(w)
    end
    w.each("PLAYER_LOGOUT")
    return w
end

local ALL = { "LegacyECDC", "LegacyIncomingCC", "LegacyInterrupts" }
local passed = 0
local function check(condition, what)
    if not condition then
        error("FAILED: " .. what, 2)
    end
    passed = passed + 1
end

local function picked(saved)
    local current = saved.filters[saved.currentFilter]
    return current and current.name
end

local function count(saved, name)
    local n = 0
    for _, item in ipairs(saved.filters) do
        if item.name == name then
            n = n + 1
        end
    end
    return n
end

-- 1. A fresh install of all three: one filter, picked, sound for each of them.
local saved = { currentFilter = 2, filters = { filter("My actions"), filter("What happened to me?") } }
local w = session(ALL, saved)
check(count(saved, "Interrupts") == 1 and picked(saved) == "Interrupts", "fresh install: one filter, picked")
check(#saved.filters == 3 and saved.filters[1].name == "My actions", "the player's own filters are untouched")
check(saved.filters[1].settings.braces == false, "and so are their settings")
local states = w.states

-- 2. Further sessions change nothing at all: no rebuilding of each other's filter.
local before = dump(saved)
for _ = 1, 3 do
    w = session(ALL, saved, states)
    check(#w.dialogs == 0, "set up: a login is silent")
end
check(dump(saved) == before, "three more sessions: the saved table is byte for byte the same")
for _, addon in ipairs(ALL) do
    check(w.setups[addon]:Health() == "ok", addon .. " finds the filter picked")
end

-- 3. The tester's case: the player clicks another filter mid-session.
session(ALL, saved, states, function(now)
    saved.currentFilter = 1
    for _, addon in ipairs(ALL) do
        check(now.setups[addon]:Health() == "other", addon .. " sees that another filter is picked")
    end
end)
check(picked(saved) == "My actions", "nothing re-picks it behind the player's back in that session")
-- Next login: exactly one dialog, by the first addon by name; all repair at logout.
w = session(ALL, saved, states)
check(#w.dialogs == 1 and w.dialogs[1].by == "LegacyECDC", "one dialog for the three, from LegacyECDC")
check(picked(saved) == "Interrupts" and count(saved, "Interrupts") == 1, "picked again at the reload, not added again")
check(#saved.filters == 3, "no filter added or lost")
w = session(ALL, saved, states)
check(#w.dialogs == 0 and dump(saved) == before, "and the table is exactly as it was before the click")

-- 4. The Fix, from each addon in turn, with the others loaded.
for _, addon in ipairs(ALL) do
    session(ALL, saved, states, function(now)
        saved.currentFilter = 2
        check(now.setups[addon]:Fix() == true and now.reloads == 1, addon .. ": Fix reloads")
        check(picked(saved) == "What happened to me?", addon .. ": Fix applies nothing mid-session")
    end)
    check(
        picked(saved) == "Interrupts" and dump(saved) == before,
        addon .. ": after the reload it is picked, table unchanged"
    )
end

-- 5. Any one or two of the three installed: the first by name among them asks.
for _, names in ipairs({
    { "LegacyInterrupts" },
    { "LegacyIncomingCC" },
    { "LegacyECDC" },
    { "LegacyIncomingCC", "LegacyInterrupts" },
    { "LegacyECDC", "LegacyInterrupts" },
}) do
    saved.currentFilter = 1
    w = session(names, saved, {})
    local label = table.concat(names, "+")
    check(#w.dialogs == 1 and w.dialogs[1].by == names[1], label .. ": one dialog, from " .. names[1])
    check(picked(saved) == "Interrupts" and count(saved, "Interrupts") == 1, label .. ": picked again")
end

-- 6. An addon the player switched off with `log off` stays out of it; the others still repair.
states = {}
session(ALL, saved, states, function(now)
    now.setups.LegacyInterrupts:Want("off")
end)
check(
    count(saved, "Interrupts") == 1 and picked(saved) == "Interrupts",
    "log off in one: the filter stays, the others use it"
)
saved.currentFilter = 1
session(ALL, saved, states)
check(
    states.LegacyInterrupts.pending == nil and states.LegacyInterrupts.optedOut == true,
    "the opted-out addon queues nothing"
)
check(picked(saved) == "Interrupts", "the other two picked it again")

-- 7. All three opted out: the player's pick is theirs; the last one out takes the filter away.
states = {}
session(ALL, saved, states)
session({ "LegacyECDC" }, saved, states, function(now)
    now.setups.LegacyECDC:Want("off")
end)
check(count(saved, "Interrupts") == 0 and #saved.filters == 2, "alone and switched off: the filter is taken out")
check(
    saved.filters[1].name == "My actions" and saved.filters[2].name == "What happened to me?",
    "the player's filters remain"
)

-- 8. A copy of the filter made in the chat settings, picked: counts as picked, nobody nags.
saved = { currentFilter = 2, filters = { filter("My actions"), filter("What happened to me?") } }
states = {}
session(ALL, saved, states)
local function copyOf(value)
    if type(value) ~= "table" then
        return value
    end
    local result = {}
    for key, inner in pairs(value) do
        result[key] = copyOf(inner)
    end
    return result
end
saved.filters[4] = copyOf(saved.filters[3])
saved.filters[4].legacyInterruptsVersion = nil -- a copy need not carry the mark
saved.currentFilter = 4
w = session(ALL, saved, states)
check(#w.dialogs == 0, "a picked copy named Interrupts: no dialog")
for _, addon in ipairs(ALL) do
    check(w.setups[addon]:Health() == "ok", addon .. " takes the copy as picked")
end
-- 8b. The copy was changed: every addon says so, none asks, none repairs it (it is the player's).
saved.filters[4].settings.braces = false
before = dump(saved)
w = session(ALL, saved, states)
check(#w.dialogs == 0, "a changed copy: no dialog")
for _, addon in ipairs(ALL) do
    check(w.setups[addon]:Health() == "copy", addon .. " sees that the picked copy was changed")
end
check(dump(saved) == before, "and the table is left as it was")

-- 9. An older build of one addon beside newer ones (it only talks, as before): nothing breaks.
saved = { currentFilter = 2, filters = { filter("My actions"), filter("What happened to me?") } }
states = {}
session(ALL, saved, states)
before = dump(saved)
saved.currentFilter = 1
states.LegacyInterrupts = { optedOut = true } -- stands in for a build that never re-picks
session(ALL, saved, states)
check(picked(saved) == "Interrupts", "the newer two repair it")
session(ALL, saved, states)
check(dump(saved) == before, "and the table settles to the same state")

print("PASS: " .. passed .. " checks, three addons on one filter table")
