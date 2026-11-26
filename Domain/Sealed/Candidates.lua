local _, ns = ...

-- The lines the combat log would write if a known enemy used an interrupt (D-16), each with how wide
-- it draws. A hidden line whose widths equal a candidate's is taken to be that line. A width is
-- measured in several fonts at once (a "signature", D-23): two different spells whose lines are
-- equally wide in one typeface are almost never equally wide in another.
-- What the three addons that read the combat log this way share: docs/combat-log-alignment.md.
local Candidates = {}
ns.Candidates = Candidates

-- The game colours parts of a line by themselves, so the text is drawn as separate runs: letters do
-- not tuck together across a boundary, and each run's width is rounded to whole pixels. A copy only
-- measures like the real line when it is cut into the same runs. `run` wraps a part the way the
-- game does; the colour itself does not matter for the width.
-- From here to `faithful` the code is the same in LegacyECDC, LegacyInterrupts and LegacyIncomingCC:
-- a change in one is a change in all three.
local function run(text)
    return "|cffffffff" .. text .. "|r"
end

local BRACE = "ffffffff"
local EVENT = "SPELL_CAST_SUCCESS"

-- Fills a client format string ("%2$s ... %1$s", or "%s" in order) without the client's `format`.
-- Returns nil when something in it is not understood.
local function fill(template, ...)
    local values, used = { ... }, 0
    local text = template:gsub("%%(%d+)%$[sd]", function(position)
        return tostring(values[tonumber(position)] or "")
    end)
    text = text:gsub("%%[sd]", function()
        used = used + 1
        return tostring(values[used] or "")
    end)
    if text:find("%%") then
        return nil
    end
    return text
end

-- A line built as Blizzard's combat log builds it under our filter's settings (LogFilter.SETTINGS:
-- names and spells coloured, the action not, braces round names only, no icons shown), from the
-- client's own format strings (Blizzard_CombatLog.lua, CombatLog_OnEvent). The link markup draws
-- nothing; what it links to does not matter. `dest` is nil for a line with no destination.
local function faithful(strings, source, spell, dest)
    local function unit(template, name)
        local braced = fill(strings.braceUnit, BRACE, run(name), BRACE)
        return braced and fill(template, "", "0", name, braced)
    end
    local sourceText = unit(strings.source, source)
    local destText = dest and unit(strings.dest, dest) or ""
    local spellText = fill(strings.spell, 0, 0, EVENT, run(spell), 0)
    local actionText = fill(strings.action, EVENT, strings.cast)
    if not (sourceText and destText and spellText and actionText) then
        return nil
    end
    local text = fill(strings.format, sourceText, spellText, actionText, destText, "", "", "", "", "", "", "")
    if not text then
        return nil
    end
    text = text:gsub(" [ ]+", " ") -- as the game: extra spaces,
    text = text:gsub(" ([.,])", "%1") -- a space before a full stop or comma,
    text = text:gsub("^([ .,]+)", "") -- and any of them at the start
    return text
end

local function braced(name)
    return run("[") .. run(name) .. run("]")
end

-- The copy used when the client's format strings are not there: every part a run of its own, and one
-- extra space before the full stop. Exact in the default font only: there it measured 183.22 against
-- the real 183.2188 for "[Apolo Wiz] cast Counterspell [You].", but in the other three fonts it is
-- one or two screen pixels off (LegacyECDC's saved widths of a duel, 2026-11-26). The "extra space"
-- was rounding that came out right in one font, not a space the game writes.
local GAP = run(" ")

-- The ways the client writes "source cast spell" under our filter (both seen in game 2026-11-26):
-- aimed at the player, and with no destination. Each is { plain, marked }: the words as read, and
-- the text to measure. `strings` (optional) are the client's own: { format, source, dest, spell,
-- action, braceUnit, cast, you } (Adapters/Sealed/Client.lua, LogStrings). Without them the words
-- are English and the cut into runs is our own.
function Candidates.Lines(source, spell, strings)
    local you = strings and strings.you or "You"
    local cast = strings and strings.cast or "cast"
    local start = braced(source) .. " " .. run(cast) .. " " .. run(spell)
    local lines = {
        {
            plain = "[" .. source .. "] " .. cast .. " " .. spell .. " [" .. you .. "].",
            marked = start .. " " .. braced(you) .. GAP .. run("."),
        },
        { plain = "[" .. source .. "] " .. cast .. " " .. spell .. ".", marked = start .. GAP .. run(".") },
    }
    if strings then
        lines[1].marked = faithful(strings, source, spell, you) or lines[1].marked
        lines[2].marked = faithful(strings, source, spell, nil) or lines[2].marked
    end
    return lines
end

-- How far a width may be from a candidate's and still match, in the font string's own units.
-- A copy built from the client's strings measures as the game's line does, so the window only has to
-- cover rounding. It was 1.5 while the copy was still wrong; that let any spell name about as long
-- as an interrupt's light its icon (a druid's Feral Charge on another cast, 2026-11-26).
Candidates.TOLERANCE = 0.25

-- How many fonts of a signature the bar's icons answer to while the copy is our own cut, which is
-- exact in the first font only (D-26).
Candidates.MATCHED = 1

-- How many of `fonts` measured fonts a cell answers to: all of them when the copies are built from
-- the client's own strings (D-27), else the proven first.
function Candidates.Matched(fonts, strings)
    return strings and fonts or math.min(fonts, Candidates.MATCHED)
end

-- Whether two signatures match: every font's width within the tolerance.
function Candidates.Alike(first, second, tolerance)
    for index = 1, math.max(#first, #second) do
        if not first[index] or not second[index] or math.abs(first[index] - second[index]) > tolerance then
            return false
        end
    end
    return true
end

-- A signature as the ranges a comparison cell takes: { lo, hi } per font.
function Candidates.Ranges(widths, tolerance)
    local ranges = {}
    for index, width in ipairs(widths) do
        ranges[index] = { width - tolerance, width + tolerance }
    end
    return ranges
end

-- Every line a caster's interrupt can produce: each name the spell goes by, with and without a
-- destination. measure(text) -> its signature. `strings`: see Lines.
-- Returns { { text, marked, widths }, ... }.
function Candidates.For(caster, spellNames, measure, strings)
    local list = {}
    for _, spell in ipairs(spellNames) do
        for _, line in ipairs(Candidates.Lines(caster, spell, strings)) do
            list[#list + 1] = { text = line.plain, marked = line.marked, widths = measure(line.marked) }
        end
    end
    return list
end

-- names: casters to expect; catalog: the interrupts; spellNames(interrupt) -> the names the client
-- has for it. Returns the list, each { interrupt, source, text, widths, clash }, and how many of them
-- have another candidate of a different interrupt with a matching signature.
function Candidates.Build(names, catalog, spellNames, measure, strings)
    local list = {}
    for _, source in ipairs(names) do
        for _, interrupt in ipairs(catalog) do
            for _, line in ipairs(Candidates.For(source, spellNames(interrupt), measure, strings)) do
                line.interrupt, line.source = interrupt, source
                list[#list + 1] = line
            end
        end
    end
    local clashes = 0
    for _, candidate in ipairs(list) do
        for _, other in ipairs(list) do
            if
                other.interrupt ~= candidate.interrupt
                and Candidates.Alike(other.widths, candidate.widths, 2 * Candidates.TOLERANCE)
            then
                candidate.clash = true
            end
        end
        if candidate.clash then
            clashes = clashes + 1
        end
    end
    return list, clashes
end
