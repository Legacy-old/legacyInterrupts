local _, ns = ...

-- The audit (D-23): which spell names are as wide as an interrupt's. The measure here is made up,
-- so that the cases are plain: font one counts characters, font two counts capital letters.
local function measure(text)
    local capitals = select(2, text:gsub("%u", ""))
    return { #text * 6, capitals * 10 }
end

local SPELLS = {
    [1] = "Kick", -- the interrupt itself
    [2] = "Sap!", -- as long, as many capitals: alike in both fonts
    [3] = "Moon", -- as long, as many capitals
    [4] = "VIEW", -- as long, more capitals: alike in the first font only
    [5] = "Blizzard",
    [7] = "",
}

local function run(ranges)
    local store, said, pending = {}, {}, {}
    local audit = ns.SealedAudit.New({
        client = {
            After = function(_, _, fn)
                pending[#pending + 1] = fn
            end,
        },
        spellName = function(id)
            return SPELLS[id]
        end,
        spellNames = function(interrupt)
            return { interrupt.name }
        end,
        measure = measure,
        catalog = { ns.Interrupts.ById(1766) },
        store = store,
        output = function(text)
            said[#said + 1] = text
        end,
        ranges = ranges,
    })
    audit:Run()
    while #pending > 0 do
        table.remove(pending, 1)()
    end
    return store.audit, said, audit
end

local tests = {}

function tests.names_as_wide_in_one_font_and_in_all_are_told_apart()
    local result, said = run({ { 1, 8 } })
    assert(result.names == 5 and result.fonts == 2 and result.tolerance == 0.25)
    local kick = result.interrupts.Kick
    assert(table.concat(kick.one, ", ") == "Moon (same), Sap! (same), VIEW (same)")
    assert(table.concat(kick.all, ", ") == "Moon (same), Sap! (same)", "VIEW differs in the second font")
    assert(result.oneFont == 3 and result.allFonts == 2)
    assert(said[#said] == "Type /reload to save the list.")
    assert(said[#said - 1] == "As wide using 1, 2, ... fonts: 3, 2.")
    assert(result.byFonts[1] == 3 and result.byFonts[2] == 2)
end

function tests.the_interrupts_own_name_is_not_a_collision()
    local result = run({ { 1, 1 } })
    assert(result.names == 1 and #result.interrupts.Kick.one == 0)
end

function tests.ids_are_asked_in_batches_across_ranges()
    local result, _, audit = run({ { 1, 3 }, { 5, 5 } })
    assert(result.names == 4 and audit.running == false)
end

function tests.a_second_run_while_one_is_going_is_refused()
    local said = {}
    local audit = ns.SealedAudit.New({
        client = { After = function() end },
        spellName = function()
            return nil
        end,
        spellNames = function()
            return {}
        end,
        measure = measure,
        catalog = {},
        store = {},
        output = function(text)
            said[#said + 1] = text
        end,
        ranges = { { 1, 10000 } },
    })
    audit:Run()
    audit:Run()
    assert(said[#said] == "The audit is already running.")
end

return tests
