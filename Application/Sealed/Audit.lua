local _, ns = ...

-- Use case (D-23): find out, on the real client with its real fonts, which other spells have a
-- name as wide as an interrupt's. Such a spell, cast by an enemy we watch, would light the
-- interrupt's icon. Only our own plain text is measured here: spell names the client gives for ids
-- we ask about. Nothing from the combat log is involved.
--
-- A line is "[caster] cast <spell>[ [You]]." drawn as separate runs, so its width is the sum of
-- its parts and two lines of one caster differ exactly by their spell names' widths. Three ways to
-- collide with an interrupt's line, per font:
--   same      the other spell's name is as wide as the interrupt's;
--   +You      the other spell aimed at you is as wide as the interrupt with no destination;
--   -You      the other spell with no destination is as wide as the interrupt aimed at you.
-- Ports: client (After), spellName(id), spellNames(interrupt), measure(text) -> signature,
-- strings() (optional: the client's words for a cast line, Candidates.Lines), catalog, store (a saved table), output(text).
local Audit = {}
Audit.__index = Audit
ns.SealedAudit = Audit

local Candidates = ns.Candidates

-- The ids asked about: the classic spells, Season of Discovery's, and Forever's own.
Audit.RANGES = { { 1, 40000 }, { 400000, 470000 }, { 1210000, 1335000 } }
local BATCH = 4000
local KEEP = 40 -- names listed per interrupt and way of colliding

function Audit.New(deps)
    return setmetatable({
        client = deps.client,
        spellName = deps.spellName,
        spellNames = deps.spellNames,
        measure = deps.measure,
        strings = deps.strings,
        catalog = deps.catalog,
        store = deps.store,
        output = deps.output,
        ranges = deps.ranges or Audit.RANGES,
    }, Audit)
end

-- Whether signature `other`, shifted by `shift` per font, matches `target`.
local function matches(other, shift, target, fonts, tolerance)
    for font = 1, fonts do
        if math.abs(other[font] + shift[font] - target[font]) > tolerance then
            return false
        end
    end
    return true
end

-- Compares every collected name with every interrupt name, once with the first font only and once
-- with all fonts, and writes both down.
function Audit:Compare(names)
    local zero, you = {}, {}
    local lines = Candidates.Lines("X", "Y", self.strings and self.strings() or nil)
    local withYou, without = self.measure(lines[1].marked), self.measure(lines[2].marked)
    local fonts = #without
    for font = 1, fonts do
        zero[font], you[font] = 0, withYou[font] - without[font]
    end
    local minus = {}
    for font = 1, fonts do
        minus[font] = -you[font]
    end
    local ways = { same = zero, ["+You"] = you, ["-You"] = minus }
    local result = { fonts = fonts, tolerance = Candidates.TOLERANCE, names = 0, interrupts = {} }
    local widths = {}
    for name in pairs(names) do
        widths[name] = self.measure(name)
        result.names = result.names + 1
    end
    -- byFonts[n]: how many names are as wide as an interrupt's when the first n fonts are used.
    local oneFont, allFonts, byFonts = 0, 0, {}
    for font = 1, fonts do
        byFonts[font] = 0
    end
    for _, interrupt in ipairs(self.catalog) do
        local own = {}
        for _, name in ipairs(self.spellNames(interrupt)) do
            own[name] = true
        end
        for name in pairs(own) do
            local target = widths[name] or self.measure(name)
            local found = { one = {}, all = {} }
            for other, signature in pairs(widths) do
                if not own[other] then
                    for way, shift in pairs(ways) do
                        if matches(signature, shift, target, 1, Candidates.TOLERANCE) then
                            oneFont = oneFont + 1
                            for font = 1, fonts do
                                if not matches(signature, shift, target, font, Candidates.TOLERANCE) then
                                    break
                                end
                                byFonts[font] = byFonts[font] + 1
                            end
                            if #found.one < KEEP then
                                found.one[#found.one + 1] = other .. " (" .. way .. ")"
                            end
                            if matches(signature, shift, target, fonts, Candidates.TOLERANCE) then
                                allFonts = allFonts + 1
                                if #found.all < KEEP then
                                    found.all[#found.all + 1] = other .. " (" .. way .. ")"
                                end
                            end
                        end
                    end
                end
            end
            table.sort(found.one)
            table.sort(found.all)
            result.interrupts[name] = found
        end
    end
    result.oneFont, result.allFonts, result.byFonts = oneFont, allFonts, byFonts
    self.store.audit = result
    self.output(result.names .. " spell names compared with the interrupts' names.")
    self.output("As wide using 1, 2, ... fonts: " .. table.concat(byFonts, ", ") .. ".")
    self.output("Type /reload to save the list.")
    self.running = false
end

-- Collects the names a batch of ids at a time, so the game does not stall, then compares.
function Audit:Run()
    if self.running then
        self.output("The audit is already running.")
        return
    end
    self.running = true
    self.output("Collecting spell names; this takes a few seconds.")
    local names, range, id = {}, 1, self.ranges[1][1]
    local function step()
        local left = BATCH
        while left > 0 and range <= #self.ranges do
            local name = self.spellName(id)
            if type(name) == "string" and name ~= "" then
                names[name] = true
            end
            id, left = id + 1, left - 1
            if id > self.ranges[range][2] then
                range = range + 1
                id = self.ranges[range] and self.ranges[range][1]
            end
        end
        if range <= #self.ranges then
            self.client:After(0.01, step)
        else
            self:Compare(names)
        end
    end
    step()
end
