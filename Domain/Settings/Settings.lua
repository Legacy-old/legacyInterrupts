local _, ns = ...

-- The bar's settings (D-06): their defaults, their limits, and how a typed value changes one.
local Settings = {}
ns.Settings = Settings

Settings.DEFAULTS = {
    size = 40,
    columns = 8,
    padding = 2,
    growUp = true,
    names = false,
    showUnused = false,
    locked = false,
    world = true,
    battleground = true,
}

Settings.UNUSED_ALPHA = 0.45

-- The words of `/li <word> <value>`, in the order they are listed.
Settings.ORDER = { "size", "columns", "padding", "grow", "names", "unused", "world", "bg" }

local OPTIONS = {
    size = { key = "size", min = 16, max = 100 },
    columns = { key = "columns", min = 1, max = 20 },
    padding = { key = "padding", min = 0, max = 20 },
    grow = { key = "growUp", on = "up", off = "down" },
    names = { key = "names", on = "on", off = "off" },
    unused = { key = "showUnused", on = "on", off = "off" },
    world = { key = "world", on = "on", off = "off" },
    bg = { key = "battleground", on = "on", off = "off" },
}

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
    for key, default in pairs(Settings.DEFAULTS) do
        if type(saved[key]) ~= type(default) then
            saved[key] = default
        end
    end
    for _, word in ipairs(Settings.ORDER) do
        local option = OPTIONS[word]
        if option.min then
            saved[option.key] = math.max(option.min, math.min(option.max, math.floor(saved[option.key])))
        end
    end
    if not validPosition(saved.position) then
        saved.position = nil
    end
    return saved
end

function Settings.Knows(word)
    return OPTIONS[word] ~= nil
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
    if value ~= option.on and value ~= option.off then
        return false, word .. " takes " .. option.on .. " or " .. option.off
    end
    settings[option.key] = value == option.on
    return true
end

-- "word value" for every setting, as `/li` would take it back.
function Settings.Lines(settings)
    local lines = {}
    for index, word in ipairs(Settings.ORDER) do
        local option = OPTIONS[word]
        local value = settings[option.key]
        if not option.min then
            value = value and option.on or option.off
        end
        lines[index] = word .. " " .. value
    end
    return lines
end
