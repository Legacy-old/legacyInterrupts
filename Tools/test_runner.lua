-- Usage: lua test_runner.lua <test file> <runtime files in TOC order...>
-- Loads the addon into a fresh namespace, then runs every function the test file returns.
-- Each test file gets its own process. No WoW client is emulated.
local ADDON_NAME = "LegacyInterrupts"
local testPath = assert(arg[1], "test file path is required")
local ns = {}

local function run(path, ...)
    local chunk, loadError = loadfile(path)
    assert(chunk, loadError)
    return chunk(...)
end

for index = 2, #arg do
    run(arg[index], ADDON_NAME, ns)
end

-- Shared fakes live in Tests/Support and are passed to each test file as the third vararg.
local tools = arg[0]:match("^(.*)[/\\]") or "."
local fake = run(tools .. "/../Tests/Support/fake_client.lua", ADDON_NAME)

local tests = run(testPath, ADDON_NAME, ns, fake)
assert(type(tests) == "table", testPath .. " must return a table of test functions")

local names = {}
for name in pairs(tests) do
    names[#names + 1] = name
end
table.sort(names)

local failed = 0
for _, name in ipairs(names) do
    local ok, err = pcall(tests[name])
    if ok then
        io.write("  ok    ", name, "\n")
    else
        failed = failed + 1
        io.write("  FAIL  ", name, "\n        ", tostring(err), "\n")
    end
end
io.write(string.format("%s: %d passed, %d failed\n", testPath, #names - failed, failed))
os.exit(failed == 0 and #names > 0 and 0 or 1)
