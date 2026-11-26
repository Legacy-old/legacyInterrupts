local _, ns, Fake = ...
local Describe = ns.Describe

local function isSecret(value)
    return rawequal(value, Fake.SECRET)
end

local tests = {}

function tests.plain_values_become_text()
    assert(Describe.Value(nil, isSecret) == "nil")
    assert(Describe.Value(true, isSecret) == "true")
    assert(Describe.Value(false, isSecret) == "false")
    assert(Describe.Value(1766, isSecret) == "1766")
    assert(Describe.Value(1.5, isSecret) == "1.500")
    assert(Describe.Value("nameplate3", isSecret) == "nameplate3")
    assert(Describe.Value({}, isSecret) == "<table>")
end

function tests.a_secret_is_named_without_being_touched()
    assert(Describe.Value(Fake.SECRET, isSecret) == "<secret>")
end

function tests.text_keeps_one_line_and_its_columns()
    assert(Describe.Value("a\tb\nc", isSecret) == "a b c")
end

function tests.a_line_is_time_event_and_fields()
    assert(Describe.Line(1.234, "MARK", { "kick", "x=1" }) == "1.23\tMARK\tkick\tx=1")
    assert(Describe.Line(0, "REFUSED", {}) == "0.00\tREFUSED\t")
end

return tests
