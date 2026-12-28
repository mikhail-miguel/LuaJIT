-- Proof for DEBT-026: `make test` keeps producing a complete TAP stream when a
-- case file aborts, and the line that replaces the lost results names the file.
--
-- The suite is the tool under test here, so the cases are generated in a
-- temporary directory and `test/run.lua` is run against them as a subprocess.
-- Four ways of dying are covered, one file each, with a healthy file *after*
-- them: if the run survived, its tests are in the output.
--
--   luajit test/tools/runner-selftest.lua     (also `make runnertest`)

local script = arg[0]:gsub("\\", "/")
local rootdir = script:match("^(.*)/test/") or "."
local interp = arg[-1] or "luajit"
local runner = rootdir .. "/test/run.lua"

local problems = {}
local function check(cond, what)
  if not cond then problems[#problems+1] = what end
  return cond
end

local function shell_quote(s)
  return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

local function write(path, text)
  local f = assert(io.open(path, "wb"))
  f:write(text)
  f:close()
end

local function read_all(path)
  local f = io.open(path, "rb")
  if not f then return "" end
  local s = f:read("*a") or ""
  f:close()
  return s
end

local have_timeout = (function()
  local r = os.execute("command -v timeout >/dev/null 2>&1")
  return r == 0 or r == true
end)()

-- ffi is the cheapest way to a real signal; a build without it still exercises
-- the "process exited" half of the report through os.exit.
local have_ffi = pcall(require, "ffi")

local dir = os.tmpname()
os.remove(dir)
local made = os.execute("mkdir -p " .. shell_quote(dir .. "/cases"))
assert(made == 0 or made == true, "cannot create the fixture directory")

-- A plain failing assertion: the run has to keep going and say which file.
write(dir .. "/cases/01_fail.lua", [[
local H = require "harness"
H.test("passes", function() H.eq(1, 1) end)
H.test("fails", function() H.eq(1, 2, "on purpose") end)
]])

write(dir .. "/cases/02_crash.lua", [[
local H = require "harness"
H.test("passes before the crash", function() H.eq(1, 1) end)
]] .. (have_ffi
  and [[local ffi = require "ffi"
H.test("crashes", function() ffi.cast("int *", 0)[0] = 1 end)
]]
  or [[H.test("crashes", function() os.exit(9) end)
]]))

if have_timeout then
  write(dir .. "/cases/03_hang.lua", [[
local H = require "harness"
H.test("passes before the hang", function() H.eq(1, 1) end)
H.test("hangs", function() while true do end end)
]])
end

write(dir .. "/cases/04_exit.lua", [[
local H = require "harness"
H.test("passes before the exit", function() H.eq(1, 1) end)
H.test("exits", function() os.exit(9) end)
]])

write(dir .. "/cases/05_after.lua", [[
local H = require "harness"
H.test("still here", function() H.eq(1, 1) end)
H.test("and here", function() H.eq(2, 2) end)
]])

local out = os.tmpname()
-- --verbose: every test has to be in the output, or "the run continued" is
-- indistinguishable from "nothing was printed".
local cmd = string.format("%s %s %s --timeout=3 --verbose >%s 2>&1",
  shell_quote(interp), shell_quote(runner), shell_quote(dir .. "/cases"),
  shell_quote(out))
local status = os.execute(cmd)
local text = read_all(out)
os.remove(out)
os.execute("rm -rf " .. shell_quote(dir))

-- os.execute hands back the raw wait status in the 5.1 mode this fork keeps for
-- library code: 256 * exit code.
local code = status == true and 0 or (status > 255 and math.floor(status / 256) or status)
check(code == 1, "the run must fail (exit 1) when a case file aborts, got " .. tostring(code))

local failures = {}
for line in text:gmatch("[^\r\n]+") do
  if line:match("^not ok ") then failures[#failures+1] = line end
end

local function find(pattern)
  for _, line in ipairs(failures) do
    if line:find(pattern, 1, false) then return line end
  end
  return nil
end

check(find("01_fail%.lua:fails") ~= nil,
  "a failing assertion must be attributed to its file and test")
check(find("02_crash%.lua: the case file did not finish") ~= nil,
  "a file that dies must be reported by name")
if have_ffi then
  -- An instrumented build catches the fault itself and exits 1 with a report;
  -- the report has to name that, not the status.
  check(text:find("died on signal 11", 1, true) ~= nil or
        text:find("died in AddressSanitizer", 1, true) ~= nil,
    "the report must say the process died on a signal")
else
  check(text:find("exited with status 9", 1, true) ~= nil,
    "the report must say the process exited (no ffi in this build)")
end
check(find("04_exit%.lua: the case file did not finish") ~= nil,
  "a file that calls os.exit mid-run must be reported by name")
if have_timeout then
  check(find("03_hang%.lua: the case file did not finish") ~= nil,
    "a file that never returns must be reported by name")
  check(text:find("did not finish within 3 s", 1, true) ~= nil,
    "the report must say the timeout cut the file")
end
check(text:find("%[off%] [^\n]*05_after%.lua:still here") ~= nil,
  "the file after the aborts must still run, in both modes")
check(text:find("02_crash%.lua:passes before the crash") ~= nil,
  "what a dying file reported before it died must survive")

-- The stream keeps its shape: one counter, one summary, and the count of
-- failures the caller greps for.
local summary = text:match("\n(%d+ tests, %d+ passed, %d+ failed, %d+ skipped)")
check(summary ~= nil, "the run must end with a summary line")
if summary then
  local failed = tonumber(summary:match("(%d+) failed"))
  local expected = 2 + 1 + 1 + (have_timeout and 1 or 0)
  check(failed == expected, string.format(
    "expected %d failures in the summary, got %d", expected, failed))
end
local last = nil
for line in text:gmatch("[^\r\n]+") do
  local n = line:match("^ok (%d+) %- ") or line:match("^not ok (%d+) %- ")
  if n then last = tonumber(n) end
end
check(last ~= nil and tonumber(summary and summary:match("^(%d+) tests")) == last,
  "the last printed test number must equal the test count in the summary")

if #problems > 0 then
  io.write("runner self-test: ", #problems, " problem(s)\n")
  for _, p in ipairs(problems) do io.write("  - ", p, "\n") end
  io.write("\n--- run output ---\n", text)
  os.exit(1)
end
io.write("runner self-test: ok (abort reported by file, run continued)\n")
os.exit(0)
