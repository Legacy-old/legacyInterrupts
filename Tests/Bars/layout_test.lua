local _, ns = ...
local Layout = ns.Layout

local function settings(overrides)
    local base = { size = 40, padding = 2, columns = 3, growUp = true, world = true, battleground = true }
    for key, value in pairs(overrides or {}) do
        base[key] = value
    end
    return base
end

local tests = {}

function tests.one_row_is_centred()
    local positions = Layout.Positions(3, settings())
    assert(positions[1].x == -42 and positions[2].x == 0 and positions[3].x == 42)
    assert(positions[1].y == 0 and positions[3].y == 0)
    assert(Layout.Positions(1, settings())[1].x == 0)
    assert(#Layout.Positions(0, settings()) == 0)
end

function tests.further_rows_grow_up_and_centre_on_their_own()
    local positions = Layout.Positions(5, settings())
    assert(positions[4].y == 42 and positions[5].y == 42)
    assert(positions[4].x == -21 and positions[5].x == 21)
end

function tests.rows_can_grow_down()
    local positions = Layout.Positions(4, settings({ growUp = false }))
    assert(positions[4].y == -42 and positions[4].x == 0)
end

function tests.shown_by_zone()
    local both = settings()
    assert(Layout.Shown(both, "none") and Layout.Shown(both, "pvp"))
    local worldOnly = settings({ battleground = false })
    assert(Layout.Shown(worldOnly, "party") and Layout.Shown(worldOnly, "raid"))
    assert(not Layout.Shown(worldOnly, "pvp") and not Layout.Shown(worldOnly, "arena"))
    assert(not Layout.Shown(settings({ world = false }), "none"))
end

return tests
