-- Regression: the limit on a closure's upvalues is 120 (it was 60).
--
-- Why 120 and not 255, the width of the field in the prototype: the trace
-- compiler packs the upvalue number together with a hash into 16 bits, which
-- "effectively limits LJ_MAX_UPVAL to 127" (src/lj_record.c, lj_record_uref),
-- so a larger limit would accept prototypes that can never be recorded. 120
-- keeps the whole limit recordable, which is what the last test checks.
--
-- The limit is a parser contract (src/lj_parse.c, checklimit), it travels in
-- the bytecode (a prototype carries its upvalue count, so a dumped closure
-- reloads with the same number), and it sizes the format list of io.lines()
-- (src/lib_io.c). The origin of the change is in the fork inventory
-- (docs/inventory/forks.md, F3: openresty/luajit2 b6f2c457).

local H = require "harness"

local LIMIT = 120

-- Build a closure with `n` real upvalues. The values come from the argument
-- table, not from constants: the parser folds constants and the closure would
-- carry no upvalue at all, measuring nothing.
local function closure_with(n)
  local parts, rets, args = {}, {}, {}
  for i = 1, n do
    parts[i] = "local a" .. i .. " = A[" .. i .. "]"
    rets[i] = "a" .. i
    args[i] = i
  end
  local src = "local A = ...; " .. table.concat(parts, " ") ..
              "; return function() return " .. table.concat(rets, "+") .. " end"
  local f, err = loadstring(src)
  if not f then return nil, err end
  local ok, g = pcall(f, args)
  if not ok then return nil, g end
  return g
end

local function sum_to(n)
  return n * (n + 1) / 2
end

H.test("a closure at the limit compiles, carries 120 upvalues and reads them", function()
  local g, err = closure_with(LIMIT)
  H.ok(g ~= nil, "120 upvalues: " .. tostring(err))
  H.eq(LIMIT, debug.getinfo(g, "u").nups)
  H.eq(sum_to(LIMIT), g())
end)

H.test("one above the limit is refused, with the number in the message", function()
  local g, err = closure_with(LIMIT + 1)
  H.ok(g == nil, "a closure with 121 upvalues compiled")
  H.ok(tostring(err):find("more than " .. LIMIT .. " upvalues", 1, true) ~= nil,
       "message: " .. tostring(err))
end)

H.test("the limit travels in the bytecode", function()
  local g = closure_with(LIMIT)
  local h = assert(loadstring(string.dump(g)))
  H.eq(LIMIT, debug.getinfo(h, "u").nups)
end)

H.test("a closure with 120 upvalues still records and runs in a trace", function()
  local g = closure_with(LIMIT)
  if jit then jit.flush() end
  local r
  for i = 1, 200 do r = g() end
  H.eq(sum_to(LIMIT), r)
  if jit and jit.status() then
    local util = require "jit.util"
    local traces = 0
    while util.traceinfo(traces + 1) do traces = traces + 1 end
    H.ok(traces > 0, "no trace was recorded for the 120-upvalue closure")
  end
end)
