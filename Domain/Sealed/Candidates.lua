local _, ns = ...

-- The lines the combat log would write if a known enemy used an interrupt (D-16), each with how wide
-- it draws. A hidden line whose width equals a candidate's is taken to be that line. Widths can
-- coincide, between candidates (counted here) and with lines of other spells (not knowable here).
local Candidates = {}
ns.Candidates = Candidates

-- The game colours each part of a line by itself (braces, name, action, spell, full stop), so the
-- text is drawn as separate runs and letters do not tuck together across a boundary. A plain copy
-- of the same words measured narrower than the real line in game (2026-11-26). `run` wraps a part
-- the same way; the colour itself does not matter for the width.
local function run(text)
    return "|cffffffff" .. text .. "|r"
end

local function braced(name)
    return run("[") .. run(name) .. run("]")
end

-- The ways the enUS client writes "source cast spell" under our filter (seen in game 2026-11-26):
-- aimed at the player, and with no destination. Each is { plain, marked }: the words as read, and
-- the same split into runs for measuring. Other languages word it differently: enUS only.
--
-- Measured in game (2026-11-26, saved widths): the real "[Apolo Wiz] cast Counterspell [You]." is
-- 183.22 wide, ours split into runs 180.55. The 2.67 left over is the width of one space: the game
-- builds the line from parts with empty ones in between, and removes doubled spaces only where they
-- touch, so one survives behind a colour code. `GAP` adds that space, before the full stop.
local GAP = run(" ")

function Candidates.Lines(source, spell)
    local start = braced(source) .. " " .. run("cast") .. " " .. run(spell)
    return {
        {
            plain = "[" .. source .. "] cast " .. spell .. " [You].",
            marked = start .. " " .. braced("You") .. GAP .. run("."),
        },
        { plain = "[" .. source .. "] cast " .. spell .. ".", marked = start .. GAP .. run(".") },
    }
end

-- How far a width may be from a candidate's and still match, in the font string's own units.
-- 1.5: in game (2026-11-26) the real Counterspell line lit a cell half a unit from another candidate
-- and not its own lane, so the game's line and our plain copy of it differ by up to about that.
Candidates.TOLERANCE = 1.5

-- names: casters to expect; catalog: the interrupts; spellName(interrupt) -> the client's name of it;
-- measure(text) -> its width. Returns the list, each { interrupt, source, text, width, clash }, and
-- how many of them have another candidate of a different interrupt within the tolerance.
function Candidates.Build(names, catalog, spellName, measure)
    local list = {}
    for _, source in ipairs(names) do
        for _, interrupt in ipairs(catalog) do
            local spell = spellName(interrupt)
            for _, line in ipairs(Candidates.Lines(source, spell)) do
                list[#list + 1] =
                    { interrupt = interrupt, source = source, text = line.plain, width = measure(line.marked) }
            end
        end
    end
    local clashes = 0
    for _, candidate in ipairs(list) do
        for _, other in ipairs(list) do
            if
                other.interrupt ~= candidate.interrupt
                and math.abs(other.width - candidate.width) <= 2 * Candidates.TOLERANCE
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
