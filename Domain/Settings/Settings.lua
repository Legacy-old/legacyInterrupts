local _, ns = ...

-- The bar's settings (D-06): their defaults, their limits, and how a typed value changes one.
-- The slash command and the options panel both edit through here, so they behave the same.
local Settings = {}
ns.Settings = Settings

Settings.DEFAULTS = {
    size = 40,
    columns = 8,
    padding = 2,
    growUp = true,
    names = "on",
    track = "both",
    showUnused = false,
    locked = false,
    world = true,
    battleground = true,
    feedText = false,
    minimap = true,
    feedRows = 5,
    feedSeconds = 30,
}

Settings.UNUSED_ALPHA = 0.45

-- The words of `/li <word> <value>`, in the order `/li settings` lists them.
Settings.ORDER = {
    "size",
    "columns",
    "padding",
    "grow",
    "names",
    "unused",
    "world",
    "bg",
    "track",
    "feed",
    "feedrows",
    "feedtime",
    "minimap",
}

-- A number has min and max, a switch has on and off words, a choice has its list.
local OPTIONS = {
    size = { key = "size", min = 16, max = 100, label = "Icon size" },
    columns = { key = "columns", min = 1, max = 20, label = "Icons per row" },
    padding = { key = "padding", min = 0, max = 20, label = "Space between icons" },
    grow = { key = "growUp", on = "up", off = "down", label = "Further rows go up" },
    names = {
        key = "names",
        choices = { "auto", "on", "off" },
        label = "Name on the icon",
        choiceLabels = {
            auto = "When an interrupt shows twice",
            on = "Always (cut to the icon's width)",
            off = "Never",
        },
    },
    unused = { key = "showUnused", on = "on", off = "off", label = "Show ready interrupts of target and focus, dimmed" },
    world = { key = "world", on = "on", off = "off", label = "In the world, dungeons and raids" },
    bg = { key = "battleground", on = "on", off = "off", label = "In battlegrounds and arenas" },
    track = {
        key = "track",
        choices = { "both", "players", "npcs" },
        label = "Whose interrupts",
        choiceLabels = {
            both = "Players and creatures",
            players = "Players only",
            npcs = "Creatures only (not recognised yet)",
        },
    },
    feed = { key = "feedText", on = "on", off = "off", label = "Also list enemy instants as text under the bar" },
    feedrows = { key = "feedRows", min = 1, max = 10, label = "Rows of text" },
    feedtime = { key = "feedSeconds", min = 5, max = 120, label = "Seconds a row stays" },
    minimap = { key = "minimap", on = "on", off = "off", label = "Minimap button" },
    locked = { key = "locked", on = "on", off = "off", label = "Lock the bar (hides the handle)" },
}

local function isChoice(option, value)
    for _, choice in ipairs(option.choices) do
        if choice == value then
            return true
        end
    end
    return false
end

local function validPosition(position)
    return type(position) == "table"
        and type(position.point) == "string"
        and type(position.relativePoint) == "string"
        and type(position.x) == "number"
        and type(position.y) == "number"
end

-- Fills what is missing or of the wrong kind in a saved table, in place, and returns it.
function Settings.Normalize(saved)
    if type(saved) ~= "table" then
        saved = {}
    end
    -- Before "auto" existed, names was a switch.
    if type(saved.names) == "boolean" then
        saved.names = saved.names and "on" or "auto"
    end
    -- Version 2: the name always shows (D-20). A saved "auto" was the earlier default, not a choice.
    if saved.version ~= 2 then
        if saved.names == "auto" then
            saved.names = "on"
        end
        saved.version = 2
    end
    for key, default in pairs(Settings.DEFAULTS) do
        if type(saved[key]) ~= type(default) then
            saved[key] = default
        end
    end
    for _, option in pairs(OPTIONS) do
        if option.min then
            saved[option.key] = math.max(option.min, math.min(option.max, math.floor(saved[option.key])))
        elseif option.choices and not isChoice(option, saved[option.key]) then
            saved[option.key] = Settings.DEFAULTS[option.key]
        end
    end
    if not validPosition(saved.position) then
        saved.position = nil
    end
    if type(saved.disabled) ~= "table" then
        saved.disabled = {}
    end
    return saved
end

function Settings.Knows(word)
    return OPTIONS[word] ~= nil
end

-- What the options panel needs to draw a setting: label, and min/max, on/off or choices.
function Settings.Option(word)
    return OPTIONS[word]
end

-- A setting's value as the text `Set` takes back.
function Settings.Get(settings, word)
    local option = OPTIONS[word]
    local value = settings[option.key]
    if option.on then
        return value and option.on or option.off
    end
    return tostring(value)
end

-- Sets one setting from typed text. Returns true, or false and what was expected.
function Settings.Set(settings, word, text)
    local option = OPTIONS[word]
    if not option then
        return false, "unknown setting"
    end
    if option.min then
        local number = tonumber(text)
        if not number or number < option.min or number > option.max then
            return false, word .. " takes a number from " .. option.min .. " to " .. option.max
        end
        settings[option.key] = math.floor(number)
        return true
    end
    local value = (text or ""):lower()
    if option.choices then
        if not isChoice(option, value) then
            local last = #option.choices
            return false,
                word .. " takes " .. table.concat(option.choices, ", ", 1, last - 1) .. " or " .. option.choices[last]
        end
        settings[option.key] = value
        return true
    end
    if value ~= option.on and value ~= option.off then
        return false, word .. " takes " .. option.on .. " or " .. option.off
    end
    settings[option.key] = value == option.on
    return true
end

-- Whether interrupts of this kind of unit ("player" or "npc") are wanted. An unknown kind always is.
function Settings.Tracks(settings, kind)
    local track = settings.track
    if kind == "player" then
        return track ~= "npcs"
    elseif kind == "npc" then
        return track ~= "players"
    end
    return true
end

-- "word value" for every setting, as `/li` would take it back.
function Settings.Lines(settings)
    local lines = {}
    for index, word in ipairs(Settings.ORDER) do
        lines[index] = word .. " " .. Settings.Get(settings, word)
    end
    return lines
end

-- Each interrupt can be left off the bar; `key` is the interrupt's key in the catalog.
function Settings.IsTracked(settings, key)
    return settings.disabled[key] ~= true
end

function Settings.SetTracked(settings, key, tracked)
    settings.disabled[key] = (not tracked) and true or nil
end
