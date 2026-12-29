-- table.isarray(t): extension of the OpenResty fork (item 6 of the fork queue).
--
-- Measured against the fork it comes from: test/tools/refprobe/table_isarray.lua
-- runs the same script under both builds and the outputs are identical, line
-- for line.
--
-- The name suggests contiguity, and the origin does **not** check it: the array
-- part is integer-keyed by construction, so only the node part is examined, and
-- a key there has to be an integral number. Consequences, all pinned below
-- because they surprise:
--
--   * holes are fine: {[3]=3, [5]=5} and {"a", nil, true} are arrays;
--   * zero and negative integral keys are fine: {[0]=0} and {[-1]=1} are arrays;
--   * a fractional key, a string key, a boolean key or a table key make it
--     false;
--   * an empty table is an array, including one created with hash capacity.
--
-- The recorder computes the answer at record time and keeps the runtime call as
-- a guard (like table.isempty), so a trace recorded on an array has to leave the
-- trace when a string key appears. The last test is the one that fails if that
-- guard is removed.

local H = require "harness"

local isarray = require "table.isarray"

H.test("the module returns the function and installs the field", function()
  H.eq("function", type(isarray))
  H.ok(table.isarray == isarray, "table.isarray is the module value")
end)

H.test("the examples of the origin's documentation", function()
  H.eq(true, isarray{"a", true, 3.14})
  H.eq(false, isarray{dog = 3})
  H.eq(true, isarray{})
end)

H.test("holes do not make a table stop being an array", function()
  H.eq(true, isarray{"a", nil, true, 3.14}, "hole in the array part")
  H.eq(true, isarray{[3] = 3, [5] = 5}, "holes in the node part")
  H.eq(true, isarray{[2] = 2}, "single node key")
end)

H.test("integral keys pass, fractional ones do not", function()
  H.eq(true, isarray{[3] = "a"})
  H.eq(true, isarray{[5.0] = "a"})
  H.eq(true, isarray{[2 ^ 31] = 1})
  H.eq(true, isarray{[2 ^ 53] = 1})
  H.eq(false, isarray{[5.3] = 4})
  H.eq(false, isarray{[-3.5] = 1})
end)

H.test("zero and negative integral keys still count as array keys", function()
  -- Surprising, and it is what the origin does: the rule is about the type of
  -- the key, not about its position.
  H.eq(true, isarray{[0] = 0})
  H.eq(true, isarray{[-1] = 1})
  H.eq(true, isarray{[-3.0] = 1})
end)

H.test("any other key type makes it false", function()
  H.eq(false, isarray{["1"] = 3, ["2"] = 4})
  H.eq(false, isarray{["dog"] = 3})
  H.eq(false, isarray{[true] = 1})
  H.eq(false, isarray{"dog", "cat", true, ["bird"] = 3})
end)

H.test("an empty table with hash capacity is still an array", function()
  local new = require "table.new"
  H.eq(true, isarray(new(0, 20)))
  H.eq(true, isarray(new(20, 0)))
end)

H.test("the argument check is the library's", function()
  local ok, err = pcall(isarray, 42)
  H.ok(not ok, "a number was accepted")
  H.ok(tostring(err):find("table expected", 1, true) ~= nil,
       "message: " .. tostring(err))
end)

H.needs("compiler")  -- nothing to compare in a build without a compiler
H.test("a hot loop answers the same with and without the JIT", function()
  local arr = {1, 2, 3}
  local hash = {a = 1}
  local function run(n)
    local a, h
    for i = 1, n do a = isarray(arr); h = isarray(hash) end
    return a, h
  end
  local jit_was_on = jit and jit.status()
  if jit then jit.flush(); jit.on() end
  local hota, hoth = run(300)
  if jit then jit.off() end
  local colda, coldh = run(3)
  if jit then
    if jit_was_on then jit.on() else jit.off() end
  end
  H.eq(true, hota) H.eq(true, colda)
  H.eq(false, hoth) H.eq(false, coldh)
end)
H.needs()  -- the rest of the file does not need a compiler

H.test("a trace recorded on an array leaves it when a string key appears", function()
  if not (jit and jit.status()) then return end
  jit.flush()
  local t = {1, 2, 3}
  local function run(n)
    local r
    for i = 1, n do r = isarray(t) end
    return r
  end
  H.eq(true, run(300))   -- trace recorded with a pure array
  t.name = "x"           -- now a string key: the recorded answer is wrong
  H.eq(false, run(300))
  t.name = nil
  H.eq(true, run(300))
end)
