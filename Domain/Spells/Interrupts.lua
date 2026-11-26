local _, ns = ...

-- The interrupts LegacyInterrupts knows. Classes, cooldowns and ids come from OmniBar v34's vanilla
-- table (OmniBar_Vanilla.lua:29-60, 72-75, 63). Not checked on Forever yet: the probe records each
-- id's name and secrecy so wrong or missing ranks show up (docs/forever-api.md).
local Interrupts = {}
ns.Interrupts = Interrupts

Interrupts.LIST = {
    { key = "kick", class = "ROGUE", cooldown = 10, ids = { 1766, 1767, 1768, 1769 } },
    { key = "pummel", class = "WARRIOR", cooldown = 10, ids = { 6552, 6554 } },
    { key = "shieldbash", class = "WARRIOR", cooldown = 12, ids = { 72, 1671, 1672 } },
    { key = "counterspell", class = "MAGE", cooldown = 30, ids = { 2139 } },
    { key = "earthshock", class = "SHAMAN", cooldown = 5, ids = { 8042, 8044, 8045, 8046, 10412, 10413, 10414 } },
    { key = "feralcharge", class = "DRUID", cooldown = 15, ids = { 16979 } },
    { key = "spelllock", class = "WARLOCK", cooldown = 30, ids = { 19244, 19647 } },
    { key = "silence", class = "PRIEST", cooldown = 45, ids = { 15487 } },
}

local byId = {}
for _, interrupt in ipairs(Interrupts.LIST) do
    for _, id in ipairs(interrupt.ids) do
        byId[id] = interrupt
    end
end

-- The interrupt a spell id belongs to, or nil.
function Interrupts.ById(id)
    return byId[id]
end

-- Every known id, in list order.
function Interrupts.Ids()
    local ids = {}
    for _, interrupt in ipairs(Interrupts.LIST) do
        for _, id in ipairs(interrupt.ids) do
            ids[#ids + 1] = id
        end
    end
    return ids
end
