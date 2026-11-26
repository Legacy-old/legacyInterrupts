local _, ns = ...

-- Use case: what the bar shows right now, and the two ways a cooldown gets onto it: a detected use
-- (`Used`, the port any future detection calls) and the test mode.
-- Ports: client (Now, InstanceType), settings() returning the settings table.
local BarModel = {}
BarModel.__index = BarModel
ns.BarModel = BarModel

local Layout, Settings = ns.Layout, ns.Settings

function BarModel.New(deps)
    return setmetatable({
        cooldowns = deps.cooldowns,
        catalog = deps.catalog,
        client = deps.client,
        settings = deps.settings,
    }, BarModel)
end

-- An interrupt was used by `source` (a name, or nil) just now. `kind` is "player" or "npc" (nil when
-- unknown); a kind the owner does not track is ignored.
function BarModel:Used(interrupt, source, kind)
    local settings = self.settings()
    if Settings.IsTracked(settings, interrupt.key) and Settings.Tracks(settings, kind) then
        self.cooldowns:Use(interrupt, source, self.client:Now())
    end
end

BarModel.MAX_TESTERS = 5

-- Puts every interrupt on cooldown as if `casters` players ("Test 1", "Test 2", ...) had just used it.
function BarModel:Test(casters)
    local now = self.client:Now()
    casters = math.max(1, math.min(BarModel.MAX_TESTERS, math.floor(casters or 1)))
    for _, interrupt in ipairs(self.catalog) do
        for caster = 1, casters do
            if Settings.IsTracked(self.settings(), interrupt.key) then
                self.cooldowns:Use(interrupt, "Test " .. caster, now)
            end
        end
    end
end

-- The name on an icon: always with names "on", never with "off"; with "auto" only when the same
-- interrupt is running more than once, so two mages' Counterspells can be told apart.
local function label(mode, entry, running)
    if not entry.startedAt or mode == "off" then
        return nil
    end
    if mode == "on" or running[entry.interrupt.key] > 1 then
        return entry.source
    end
    return nil
end

function BarModel:Clear()
    self.cooldowns:Clear()
end

-- { visible, icons, nextExpiry }. An icon is a running entry (interrupt, source, startedAt, duration)
-- or, with "show unused", a placeholder holding only its interrupt; `name` is what to print on it.
function BarModel:View()
    local settings = self.settings()
    local now = self.client:Now()
    local active = {}
    for _, entry in ipairs(self.cooldowns:Active(now)) do
        if Settings.IsTracked(settings, entry.interrupt.key) then
            active[#active + 1] = entry
        end
    end
    local icons = active
    if settings.showUnused then
        local running = {}
        for _, entry in ipairs(active) do
            local key = entry.interrupt.key
            running[key] = running[key] or {}
            table.insert(running[key], entry)
        end
        icons = {}
        for _, interrupt in ipairs(self.catalog) do
            if Settings.IsTracked(settings, interrupt.key) then
                for _, entry in ipairs(running[interrupt.key] or { { interrupt = interrupt } }) do
                    icons[#icons + 1] = entry
                end
            end
        end
    end
    while #icons > Layout.MAX_ICONS do
        table.remove(icons)
    end
    local count = {}
    for _, entry in ipairs(active) do
        count[entry.interrupt.key] = (count[entry.interrupt.key] or 0) + 1
    end
    local named = {}
    for index, entry in ipairs(icons) do
        named[index] = {
            interrupt = entry.interrupt,
            source = entry.source,
            startedAt = entry.startedAt,
            duration = entry.duration,
            name = label(settings.names, entry, count),
        }
    end
    return {
        visible = Layout.Shown(settings, self.client:InstanceType()),
        icons = named,
        nextExpiry = self.cooldowns:NextExpiry(now),
    }
end
