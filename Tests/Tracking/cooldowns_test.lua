local _, ns = ...
local Cooldowns, Interrupts = ns.Cooldowns, ns.Interrupts

local kick, counterspell = Interrupts.ById(1766), Interrupts.ById(2139)

local tests = {}

function tests.a_use_runs_for_the_interrupts_cooldown()
    local cooldowns = Cooldowns.New()
    cooldowns:Use(kick, "Stabby", 100)
    local active = cooldowns:Active(109.9)
    assert(#active == 1 and active[1].interrupt == kick and active[1].source == "Stabby")
    assert(active[1].startedAt == 100 and active[1].duration == 10)
    assert(#cooldowns:Active(110) == 0)
    assert(#cooldowns:Active(105) == 0, "a finished entry is forgotten")
end

function tests.each_source_has_its_own_entry_oldest_first()
    local cooldowns = Cooldowns.New()
    cooldowns:Use(counterspell, "Frosty", 100)
    cooldowns:Use(kick, "Stabby", 101)
    cooldowns:Use(kick, "Shanky", 102)
    cooldowns:Use(kick, nil, 103)
    local active = cooldowns:Active(104)
    assert(#active == 4)
    assert(active[1].source == "Frosty" and active[2].source == "Stabby")
    assert(active[3].source == "Shanky" and active[4].source == nil)
end

function tests.a_second_use_by_the_same_source_restarts_it()
    local cooldowns = Cooldowns.New()
    cooldowns:Use(kick, "Stabby", 100)
    cooldowns:Use(counterspell, "Frosty", 101)
    cooldowns:Use(kick, "Stabby", 108)
    local active = cooldowns:Active(112)
    assert(#active == 2)
    assert(active[1].source == "Frosty" and active[2].startedAt == 108)
end

function tests.next_expiry_is_the_soonest_end()
    local cooldowns = Cooldowns.New()
    assert(cooldowns:NextExpiry(100) == nil)
    cooldowns:Use(counterspell, "Frosty", 100)
    cooldowns:Use(kick, "Stabby", 105, 3)
    assert(cooldowns:NextExpiry(106) == 108)
    assert(cooldowns:NextExpiry(109) == 130)
    cooldowns:Clear()
    assert(cooldowns:NextExpiry(109) == nil)
end

return tests
