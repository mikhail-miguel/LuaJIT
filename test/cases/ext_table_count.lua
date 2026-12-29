-- table.nkeys(t) and table.isempty(t): extensions of the OpenResty fork.
--
-- Measured against the fork they come from, like table.clone() (item 4):
-- test/tools/refprobe/table_count.lua runs the same script under both builds
-- and the outputs are identical, line for line.
--
-- The contract: nkeys() counts every key of the array part and of the node
-- part, holes included -- so it is not `#`, which is only a border -- and
-- isempty() answers the same question as `nkeys(t) == 0`. Both accept exactly
-- one table. A value of `false` is a key; a nil is not.
--
-- The trace recorder of isempty() is the interesting part: it asks the
-- question at record time and keeps the runtime answer as a guard, so a trace
-- recorded on an empty table must leave the trace as soon as the table gets a
-- key. The last two tests exercise that, with the JIT on.

local H = require "harness"

local isempty = require "table.isempty"
local nkeys = require "table.nkeys"

H.test("the modules return the functions and install the fields", function()
  H.eq("function", type(isempty))
  H.eq("function", type(nkeys))
  H.ok(table.isempty == isempty, "table.isempty is the module value")
  H.ok(table.nkeys == nkeys, "table.nkeys is the module value")
end)

H.test("nkeys counts keys, not the border", function()
  local holes = {1, 2, nil, 4}
  H.eq(3, nkeys(holes))
  H.eq(4, #holes)
  H.eq(0, nkeys({}))
  H.eq(3, nkeys({10, 20, 30}))
  H.eq(2, nkeys({a = 1, b = 2}))
  H.eq(3, nkeys({1, 2, x = "a"}))
  H.eq(1, nkeys({a = false}))
end)

H.test("isempty agrees with nkeys == 0", function()
  local cases = {{}, {1, 2, nil, 4}, {10, 20, 30}, {a = 1}, {a = false}}
  for i, t in ipairs(cases) do
    H.eq(nkeys(t) == 0, isempty(t),
         ("case %d: nkeys=%d isempty=%s"):format(i, nkeys(t), tostring(isempty(t))))
  end
end)

H.test("a table that loses its keys becomes empty again", function()
  local t = {1, 2, 3, k = 1}
  t[1] = nil
  t.k = nil
  H.eq(2, nkeys(t))
  H.ok(not isempty(t), "still has two keys")
  t[2] = nil
  t[3] = nil
  H.eq(0, nkeys(t))
  H.ok(isempty(t), "empty again")
end)

H.test("the argument checks are the library's", function()
  local ok1, err1 = pcall(nkeys, 42)
  H.ok(not ok1, "a number was accepted")
  H.ok(tostring(err1):find("table expected", 1, true) ~= nil,
       "message: " .. tostring(err1))
  local ok2, err2 = pcall(isempty, "s")
  H.ok(not ok2, "a string was accepted")
  H.ok(tostring(err2):find("table expected", 1, true) ~= nil,
       "message: " .. tostring(err2))
  local ok3, err3 = pcall(nkeys)
  H.ok(not ok3, "no argument was accepted")
  H.ok(tostring(err3):find("table expected", 1, true) ~= nil,
       "message: " .. tostring(err3))
end)

H.needs("compiler")  -- nothing to compare in a build without a compiler
H.test("a hot loop answers the same with and without the JIT", function()
  local under = {1, 2, 3, a = 4}
  local function run(n)
    local k, e
    for i = 1, n do k = nkeys(under); e = isempty(under) end
    return k, e
  end
  local jit_was_on = jit and jit.status()
  if jit then jit.flush(); jit.on() end
  local hotk, hote = run(300)
  if jit then jit.off() end
  local coldk, colde = run(3)
  if jit then
    if jit_was_on then jit.on() else jit.off() end
  end
  H.eq(4, hotk) H.eq(4, coldk)
  H.eq(false, hote) H.eq(false, colde)
end)
H.needs()  -- the rest of the file does not need a compiler

H.test("isempty leaves a trace recorded on an empty table when it fills", function()
  if not (jit and jit.status()) then return end
  jit.flush()
  local t = {}
  local function run(n)
    local r
    for i = 1, n do r = isempty(t) end
    return r
  end
  H.eq(true, run(300))   -- trace recorded with the table empty
  t.x = 1                -- now it has a key: the recorded answer is wrong
  H.eq(false, run(300))
  t.x = nil
  H.eq(true, run(300))
end)

H.test("nkeys leaves the trace when the table grows", function()
  if not (jit and jit.status()) then return end
  jit.flush()
  local t = {1}
  local function run(n)
    local r
    for i = 1, n do r = nkeys(t) end
    return r
  end
  H.eq(1, run(300))
  t[2] = 2
  H.eq(2, run(300))
  t[2] = nil
  H.eq(1, run(300))
end)
