local _, ns = ...

-- Every name the client has for an interrupt: its ids can carry different names (Feral Charge is
-- "Feral Charge (Bear)" under its classic id and "Feral Charge" under Forever's, D-23). Returns the
-- `spellNames(interrupt)` port; with no name from the client it gives the catalog's English one.
function ns.ComposeSpellNames(barClient)
    return function(interrupt)
        local names, seen = {}, {}
        for _, id in ipairs(interrupt.ids) do
            local name = barClient:SpellName(id)
            if type(name) == "string" and name ~= "" and not seen[name] then
                seen[name] = true
                names[#names + 1] = name
            end
        end
        if #names == 0 then
            names[1] = interrupt.name
        end
        return names
    end
end
