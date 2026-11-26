local _, ns = ...
local Recorder = ns.Recorder

local tests = {}

function tests.lines_are_kept_in_order()
    local session = Recorder.NewSession(5)
    local recorder = Recorder.New(session, 10)
    recorder:Add("A", "one")
    recorder:Add("B", "two")
    assert(session.startedAt == 5)
    assert(session.log[1] == "one" and session.log[2] == "two")
    assert(recorder:Lines() == 2 and recorder:Dropped() == 0)
end

function tests.past_the_limit_lines_drop_but_counts_go_on()
    local session = Recorder.NewSession(0)
    local recorder = Recorder.New(session, 2)
    for _ = 1, 5 do
        recorder:Add("A", "line")
    end
    assert(recorder:Lines() == 2)
    assert(recorder:Dropped() == 3)
    assert(session.counts.A == 5)
end

function tests.summary_lists_the_most_frequent_first()
    local recorder = Recorder.New(Recorder.NewSession(0), 10)
    recorder:Add("B", "x")
    recorder:Add("A", "x")
    recorder:Add("C", "x")
    recorder:Add("C", "x")
    local summary = recorder:Summary()
    assert(summary[1] == "C 2" and summary[2] == "A 1" and summary[3] == "B 1")
end

return tests
