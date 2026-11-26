local _, ns = ...

-- Where the bar's icons go, and where the bar is shown at all.
local Layout = {}
ns.Layout = Layout

Layout.MAX_ICONS = 32

-- Centre offsets { x, y } of `count` icons from the centre of the first row: rows of
-- `settings.columns`, each row centred, further rows above (growUp) or below.
function Layout.Positions(count, settings)
    local step = settings.size + settings.padding
    local direction = settings.growUp and 1 or -1
    local positions = {}
    for index = 1, count do
        local row = math.floor((index - 1) / settings.columns)
        local column = (index - 1) % settings.columns
        local inRow = math.min(settings.columns, count - row * settings.columns)
        positions[index] = { x = (column - (inRow - 1) / 2) * step, y = row * step * direction }
    end
    return positions
end

-- `instanceType` is IsInInstance's second value: "pvp" and "arena" are battlegrounds here,
-- everything else (open world, dungeons, raids) is the world.
function Layout.Shown(settings, instanceType)
    if instanceType == "pvp" or instanceType == "arena" then
        return settings.battleground
    end
    return settings.world
end
