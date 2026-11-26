local _, ns = ...

-- Prototype use case (D-11): hand each finished cast of a watched unit to the display, sealed spell
-- id and all, so the client's own drawing can show whether it was an interrupt. Lua never learns it.
-- Ports: client (IsSecret, Now, Hostile), display (IsOpen, Push), catalog (the interrupts), onCast(now).
local Watch = {}
Watch.__index = Watch
ns.SealedWatch = Watch

function Watch.New(deps)
    return setmetatable({
        client = deps.client,
        display = deps.display,
        onCast = deps.onCast,
        catalog = deps.catalog,
        count = 0,
        tested = 0,
    }, Watch)
end

function Watch.Events()
    return { "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_CHANNEL_START" }
end

-- Target and focus are watched whoever they are (so a friend can stand in for an enemy); nameplate
-- units only when they are not known to be friendly.
local function watched(client, unit)
    if unit == "target" or unit == "focus" then
        return true
    end
    return unit:find("^nameplate%d") ~= nil and client:Hostile(unit) ~= "no"
end

function Watch:OnEvent(_, unit, _, spellId)
    local client = self.client
    local unitText = "sealed unit"
    if not client:IsSecret(unit) then
        if type(unit) ~= "string" or not watched(client, unit) then
            return
        end
        unitText = unit
    end
    -- One cast is reported once per unit token of the caster (target and its nameplate): keep the first.
    local now = client:Now()
    -- Every cast that sends an event has a cast time or is a channel: players' instants send none.
    if self.onCast then
        self.onCast(now)
    end
    if not self.display:IsOpen() then
        return
    end
    if now == self.lastAt and unitText ~= self.lastUnit then
        return
    end
    self.lastAt, self.lastUnit = now, unitText
    self.count = self.count + 1
    self.display:Push({
        value = spellId,
        sealed = client:IsSecret(spellId),
        unit = unitText,
        now = now,
        number = self.count,
    })
end

-- Feeds the next interrupt's first id as a plain number, as if a watched unit had used it: shows
-- that the cells and their timers work without needing an enemy.
function Watch:Test()
    self.tested = self.tested % #self.catalog + 1
    self.count = self.count + 1
    self.display:Push({
        value = self.catalog[self.tested].ids[1],
        sealed = false,
        unit = "test",
        now = self.client:Now(),
        number = self.count,
    })
end
