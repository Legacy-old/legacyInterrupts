local _, ns = ...

-- Use case: what the bar shows right now, and the two ways a cooldown gets onto it: a detected use
-- (`Used`, the port any future detection calls) and the test mode.
-- Ports: client (Now, InstanceType), settings() returning the settings table.
local BarModel = {}
BarModel.__index = BarModel
ns.BarModel = BarModel

local Layout = ns.Layout

function BarModel.New(deps)
    return setmetatable({
        cooldowns = deps.cooldowns,
        catalog = deps.catalog,
        client = deps.client,
        settings = deps.settings,
    }, BarModel)
end

-- An interrupt was used by `source` (a name, or nil) just now.
function BarModel:Used(interrupt, source)
    self.cooldowns:Use(interrupt, source, self.client:Now())
end

-- Puts every interrupt on cooldown as if "Test" had just used it.
function BarModel:Test()
    local now = self.client:Now()
    for _, interrupt in ipairs(self.catalog) do
        self.cooldowns:Use(interrupt, "Test", now)
    end
end

function BarModel:Clear()
    self.cooldowns:Clear()
end

-- { visible, icons, nextExpiry }. An icon is a running entry (interrupt, source, startedAt, duration)
-- or, with "show unused", a placeholder holding only its interrupt.
function BarModel:View()
    local settings = self.settings()
    local now = self.client:Now()
    local active = self.cooldowns:Active(now)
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
            for _, entry in ipairs(running[interrupt.key] or { { interrupt = interrupt } }) do
                icons[#icons + 1] = entry
            end
        end
    end
    while #icons > Layout.MAX_ICONS do
        table.remove(icons)
    end
    return {
        visible = Layout.Shown(settings, self.client:InstanceType()),
        icons = icons,
        nextExpiry = self.cooldowns:NextExpiry(now),
    }
end
