-- table.clone(t): an extension of the OpenResty fork, not a Lua function.
--
-- The contract pinned here was measured against the fork it comes from, not
-- against a Lua release -- no reference implementation has table.clone. The
-- probe in test/tools/refprobe/table_clone.lua runs the same script under both
-- builds and the outputs are identical, line for line:
--
--   shallow copy (nested tables are shared), the metatable is NOT copied, the
--   copy is a new table (writing to it leaves the original alone), a table
--   value in the hash part is preserved, a second argument is ignored, and a
--   non-table argument raises the usual "table expected" error.
--
-- The last point is not cosmetic: the template copy that BC_TDUP makes at load
-- time nils out a table value in the node part (that is how the compiler marks
-- a dead key), so a clone implemented on top of it would silently lose entries.
-- `test/tools/refprobe/table_clone.lua` checks item 6 for exactly that reason.
--
-- Registration follows the other table extensions of this tree (table.new,
-- table.clear): a preloaded submodule, so `require "table.clone"` returns the
-- function and the field appears in `table` once it has been required. It is a
-- fork extension, not Lua compatibility, so it has no row in the compatibility
-- matrix (ADR-046).

local H = require "harness"

local clone = require "table.clone"

H.test("the module returns the function and installs the field", function()
  H.eq("function", type(clone))
  H.ok(table.clone == clone, "table.clone is the module value")
end)

H.test("it copies the array and hash parts, shallowly", function()
  local nested = {a = 1}
  local t = {nested, 10, 20, x = nested, y = "s"}
  local c = clone(t)
  H.eq(3, #c)
  H.eq(10, c[2])
  H.eq("s", c.y)
  H.ok(c[1] == nested, "nested table is shared")
  H.ok(c.x == nested, "nested table in the hash part is shared")
  local n = 0
  for _ in pairs(c) do n = n + 1 end
  H.eq(5, n)
  H.eq(nil, next(clone({})))
end)

H.test("a table value in the hash part survives the copy", function()
  local marker = {}
  local c = clone({key = marker})
  H.ok(c.key == marker, "table value was dropped by the copy")
end)

H.test("the metatable is not copied", function()
  local mt = {__index = function() return "from-mt" end}
  local src = setmetatable({}, mt)
  local c = clone(src)
  H.eq(nil, getmetatable(c))
  H.eq(nil, c.missing)
  H.ok(getmetatable(src) == mt, "the original keeps its metatable")
end)

H.test("the copy is a new table", function()
  local src = {1, 2, 3}
  local c = clone(src)
  H.ok(c ~= src, "clone returned the same table")
  c[1] = "changed"
  c.extra = true
  H.eq(1, src[1])
  H.eq(nil, src.extra)
  H.eq("changed", c[1])
end)

H.test("the argument checks are the library's", function()
  local ok, err = pcall(clone, 42)
  H.ok(not ok, "a number was accepted")
  H.ok(tostring(err):find("table expected", 1, true) ~= nil,
       "message: " .. tostring(err))
  local ok2, err2 = pcall(clone)
  H.ok(not ok2, "no argument was accepted")
  H.ok(tostring(err2):find("table expected", 1, true) ~= nil,
       "message: " .. tostring(err2))
  -- A second argument is ignored by the origin, so it is ignored here.
  H.ok(clone({}, "ignored") ~= nil, "second argument changed the result")
end)

H.needs("compiler")  -- nothing to compare in a build without a compiler
H.test("a hot loop clones the same thing with and without the JIT", function()
  local under = {v = 1, nested = {}}
  local function run(n)
    local last
    for i = 1, n do last = clone(under) end
    return last
  end
  local jit_was_on = jit and jit.status()
  if jit then jit.flush(); jit.on() end
  local hot = run(300)
  if jit then jit.off() end
  local cold = run(3)
  if jit then
    if jit_was_on then jit.on() else jit.off() end
  end
  H.eq(1, hot.v)
  H.eq(1, cold.v)
  H.ok(hot ~= under and cold ~= under, "the clone aliased the source")
  H.ok(hot.nested == under.nested, "the nested table is shared")
end)
H.needs()  -- the rest of the file does not need a compiler

H.test("a hot loop with the JIT on still records the call", function()
  if not (jit and jit.status()) then return end
  jit.flush()
  local under = {v = 2}
  for i = 1, 300 do clone(under) end
  local util = require "jit.util"
  local traces = 0
  while util.traceinfo(traces + 1) do traces = traces + 1 end
  H.ok(traces > 0, "no trace was recorded for the loop that clones")
end)
