local _, ns = ...

-- A lane (D-18) is a fixed place on the bar for one interrupt of one known enemy: "Apolo Wiz's
-- Counterspell". The addon knows which lanes exist; whether a lane is lit is decided by the client's
-- drawing (the width match) and never known here.
local Lanes = {}
ns.Lanes = Lanes

-- units: { { name, class, pet } ... } in order of importance. class is the class token, or nil when
-- the client hides it (then every interrupt gets a lane); pet is the name of the unit's pet, if it
-- has one. wanted(interrupt) leaves interrupts out.
function Lanes.Build(units, catalog, wanted)
    local lanes, seen = {}, {}
    for _, unit in ipairs(units) do
        if not seen[unit.name] then
            seen[unit.name] = true
            for _, interrupt in ipairs(catalog) do
                -- A pet's interrupt needs the pet's name: the combat log names the pet, not the owner.
                -- Without a pet in sight there is no name to expect, so no lane.
                -- Its name is part of the lane's key (D-30): another pet is another lane, built for its
                -- own line, and the old pet's lane goes as any lane that is no longer wanted.
                local caster, key = unit.name, unit.name .. "\0" .. interrupt.key
                if interrupt.pet then
                    caster = unit.pet
                    key = caster and key .. "\0" .. caster
                end
                if caster and (not unit.class or interrupt.class == unit.class) and wanted(interrupt) then
                    lanes[#lanes + 1] = {
                        key = key,
                        source = unit.name,
                        caster = caster,
                        interrupt = interrupt,
                    }
                end
            end
        end
    end
    return lanes
end

-- The name to print on a lane: always with names "on", never with "off"; with "auto" only when the
-- same interrupt has more than one lane.
function Lanes.Label(mode, lane, lanes)
    if mode == "off" then
        return nil
    elseif mode == "on" then
        return lane.source
    end
    for _, other in ipairs(lanes) do
        if other ~= lane and other.interrupt == lane.interrupt then
            return lane.source
        end
    end
    return nil
end
