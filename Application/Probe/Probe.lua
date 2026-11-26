local _, ns = ...

-- Use case: record what the client tells addons while the owner plays, so the tracker is designed on
-- observed facts (T-001). One command starts it, the same command stops it; the session is saved with
-- the saved variables.
-- Ports: client (IsSecret, Now, Static, Enum, Spell, SpellName, Unit, Power, Interrupter, AuraUpdate,
-- CombatText, LossOfControl, SendTest; PREFIX), store (Add), events (Register, Unregister), output(text).
local Probe = {}
Probe.__index = Probe
ns.Probe = Probe

local Describe, Recorder, Events = ns.Describe, ns.Recorder, ns.ProbeEvents

local LIMIT = 8000

function Probe.New(deps)
    return setmetatable({
        client = deps.client,
        store = deps.store,
        events = deps.events,
        output = deps.output,
        ids = deps.ids,
    }, Probe)
end

function Probe:IsRunning()
    return self.recorder ~= nil
end

function Probe:Text(value)
    local client = self.client
    return Describe.Value(value, function(candidate)
        return client:IsSecret(candidate)
    end)
end

-- Appends "label=value" for each pair the client port returned.
function Probe:Labelled(fields, pairs)
    for _, pair in ipairs(pairs or {}) do
        fields[#fields + 1] = pair[1] .. "=" .. self:Text(pair[2])
    end
    return fields
end

function Probe:Record(event, fields)
    local seconds = self.client:Now() - self.startedAt
    self.recorder:Add(event, Describe.Line(seconds, event, fields))
end

function Probe:Snapshot()
    local client = self.client
    self:Record("STATIC", self:Labelled({}, client:Static()))
    self:Record("ENUM", self:Labelled({}, client:Enum()))
    for _, id in ipairs(self.ids) do
        self:Record("SPELL", self:Labelled({ tostring(id) }, client:Spell(id)))
    end
    self:Record("UNIT", self:Labelled({}, client:Unit("player")))
    self:Record("UNIT", self:Labelled({}, client:Unit("target")))
end

function Probe:Send(reason)
    self:Record("SEND", self:Labelled({ reason }, self.client:SendTest(reason)))
end

function Probe:Start()
    if self.recorder then
        return
    end
    self.startedAt = self.client:Now()
    local session = Recorder.NewSession(self.startedAt)
    self.store:Add(session)
    self.recorder = Recorder.New(session, LIMIT)
    self:Snapshot()
    local refused = {}
    for _, event in ipairs(Events.LIST) do
        if not self.events:Register(event) then
            refused[#refused + 1] = event
        end
    end
    self:Record("REFUSED", refused)
    self:Send("start")
    self.output("Recording. Play the fight: interrupts that land, interrupts that hit nothing.")
    self.output("/li mark <note> notes a moment. /li probe again stops.")
end

function Probe:Stop()
    if not self.recorder then
        return
    end
    self:Send("stop")
    self:Record("STATIC", self:Labelled({}, self.client:Static()))
    for _, event in ipairs(Events.LIST) do
        self.events:Unregister(event)
    end
    local recorder = self.recorder
    self.recorder = nil
    local dropped = recorder:Dropped()
    local tail = dropped > 0 and (", " .. dropped .. " more not kept (log full)") or ""
    self.output("Stopped: " .. recorder:Lines() .. " lines" .. tail .. ".")
    local summary = recorder:Summary()
    for index = 1, math.min(#summary, 8) do
        self.output("  " .. summary[index])
    end
    self.output("Type /reload to save it to disk.")
end

function Probe:Toggle()
    if self.recorder then
        self:Stop()
    else
        self:Start()
    end
end

-- A note in the log at this moment, with a fresh look at the target and an addon message test.
function Probe:Mark(note)
    if not self.recorder then
        self.output("Not recording. /li probe starts.")
        return
    end
    self:Record("MARK", { note })
    self:Record("UNIT", self:Labelled({}, self.client:Unit("target")))
    self:Send("mark")
    self.output("Marked: " .. note)
end

-- What else to read for this event. The raw arguments stay untouched: a secret one is only passed on.
function Probe:Extra(event, unit, ...)
    local client = self.client
    if Events.IsSpellcast(event) then
        local pairs = {}
        local spell = (select(3, ...))
        if not client:IsSecret(spell) and type(spell) == "number" then
            pairs = client:SpellName(spell)
        end
        if Events.EndedEarly(event) then
            for _, pair in ipairs(client:Interrupter((select(4, ...)))) do
                pairs[#pairs + 1] = pair
            end
        end
        return pairs
    elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" then
        return client:Power(unit)
    elseif event == "UNIT_AURA" then
        return client:AuraUpdate((select(2, ...)))
    elseif event == "COMBAT_TEXT_UPDATE" then
        return client:CombatText()
    elseif event == "LOSS_OF_CONTROL_ADDED" or event == "LOSS_OF_CONTROL_UPDATE" then
        return client:LossOfControl()
    elseif event == "PLAYER_TARGET_CHANGED" then
        return client:Unit("target")
    elseif event == "PLAYER_FOCUS_CHANGED" then
        return client:Unit("focus")
    elseif event == "NAME_PLATE_UNIT_ADDED" and unit ~= Describe.SECRET then
        return client:Unit(unit)
    end
    return nil
end

function Probe:OnEvent(event, ...)
    if not self.recorder then
        return
    end
    local fields = {}
    for index = 1, select("#", ...) do
        fields[index] = self:Text((select(index, ...)))
    end
    local unit = fields[1] or ""
    if not Events.Keep(event, unit, self.client.PREFIX) then
        return
    end
    self:Record(event, self:Labelled(fields, self:Extra(event, unit, ...)))
end
