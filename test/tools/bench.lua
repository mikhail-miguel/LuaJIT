-- Micro-benchmarks for the compatibility stages.
--
--   luajit test/tools/bench.lua [--repeat=N] [--json]
--
-- Purpose: every stage that touches the interpreter, the trace compiler or the
-- metatable dispatch path must prove it did not move the fast paths. Run this
-- before and after such a stage and compare. Absolute numbers depend on the
-- machine; only the ratio matters.
--
-- The workloads are deliberately tiny and cache friendly so the measurement is
-- dominated by bytecode dispatch, not by memory.

local repeat_ = 5
local as_json = false
for i = 1, #arg do
  local a = arg[i]
  if a:match("^%-%-repeat=") then repeat_ = tonumber(a:match("=(%d+)")) or repeat_
  elseif a == "--json" then as_json = true end
end

-- Force the trace compiler on: these benchmarks measure the JIT product.
if jit then jit.on() jit.flush() end

local function bench(name, fn)
  local best = math.huge
  for _ = 1, repeat_ do
    local t0 = os.clock()
    fn()
    local dt = os.clock() - t0
    if dt < best then best = dt end
  end
  return best
end

local results = {}
local function run(name, fn, units)
  local dt = bench(name, fn)
  results[#results+1] = {name = name, seconds = dt, units = units or 1}
  if not as_json then
    io.write(string.format("%-34s %8.2f ms  (%6.2f ns/op)\n",
      name, dt * 1000, dt * 1e9 / (units or 1)))
  end
end

--------------------------------------------------------------------------
-- 1. Numeric loop: the canonical JIT workload.
--------------------------------------------------------------------------
local N = 5e6
run("numeric loop", function()
  local s = 0
  for i = 1, N do s = s + i % 7 end
  if s < 0 then os.exit(1) end
end, N)

--------------------------------------------------------------------------
-- 2. Heavy table access, array part.
--------------------------------------------------------------------------
local t = {}
for i = 1, 1000 do t[i] = i end
run("array access", function()
  local s = 0
  for i = 1, 1000 do s = s + t[i] end
  if s < 0 then os.exit(1) end
end, 1000)

--------------------------------------------------------------------------
-- 3. #t on a plain table (the path __len support could have slowed down).
--------------------------------------------------------------------------
local plain = {1, 2, 3, 4, 5, 6, 7, 8}
run("length of plain table", function()
  local s = 0
  for i = 1, 1e6 do s = s + #plain end
  if s < 0 then os.exit(1) end
end, 1e6)

--------------------------------------------------------------------------
-- 4. #s on a string.
--------------------------------------------------------------------------
local str = "abcdefgh"
run("length of string", function()
  local s = 0
  for i = 1, 1e6 do s = s + #str end
  if s < 0 then os.exit(1) end
end, 1e6)

--------------------------------------------------------------------------
-- 5. #t on a table with a metatable but no __len (the worst case introduced by
--    honouring __len: the VM must check the 'no metamethod' flag).
--------------------------------------------------------------------------
local meta = setmetatable({1, 2, 3, 4, 5, 6, 7, 8}, {__index = function() end})
run("length of table with metatable", function()
  local s = 0
  for i = 1, 1e6 do s = s + #meta end
  if s < 0 then os.exit(1) end
end, 1e6)

--------------------------------------------------------------------------
-- 6. pairs() over a small table (affected by __pairs support).
--------------------------------------------------------------------------
local pt = {a = 1, b = 2, c = 3}
run("pairs on plain table", function()
  local s = 0
  for i = 1, 2e5 do
    for k, v in pairs(pt) do s = s + v end
  end
  if s < 0 then os.exit(1) end
end, 2e5)

--------------------------------------------------------------------------
-- 7. Function call overhead.
--------------------------------------------------------------------------
local function add(a, b) return a + b end
run("function calls", function()
  local s = 0
  for i = 1, 2e6 do s = s + add(i, 1) end
  if s < 0 then os.exit(1) end
end, 2e6)

--------------------------------------------------------------------------
-- 8. String building, exercises the buffer and the string interner.
--------------------------------------------------------------------------
run("string concat buffer", function()
  local acc = 0
  for i = 1, 2e5 do
    acc = acc + #("x" .. i)
  end
  if acc < 0 then os.exit(1) end
end, 2e5)

--------------------------------------------------------------------------
-- 9. string.format, touched by the %q changes.
--------------------------------------------------------------------------
run("string.format %d", function()
  local n = 0
  for i = 1, 2e5 do n = n + #string.format("%d", i) end
  if n < 0 then os.exit(1) end
end, 2e5)

--------------------------------------------------------------------------
-- 10. rawlen, added in stage 1.
--------------------------------------------------------------------------
run("rawlen on table", function()
  local s = 0
  for i = 1, 1e6 do s = s + rawlen(plain) end
  if s < 0 then os.exit(1) end
end, 1e6)

--------------------------------------------------------------------------
-- 11. math.random with an integer range: the recorder emits guards for the
--     5.3 preconditions since stage 3b, so this workload proves that the
--     addition did not cost the compiled path.
--------------------------------------------------------------------------
run("math.random(1,100) loop", function()
  math.randomseed(1)
  local s = 0
  for i = 1, 1e6 do s = s + math.random(1, 100) end
  if s < 0 then os.exit(1) end
end, 1e6)

--------------------------------------------------------------------------
-- 12. Floor division ("//", Lua 5.3). Compared against plain division in the
--     same run: if the trace compiler handles the new bytecode the two are in
--     the same ballpark; if it bailed out, this is an order of magnitude slower.
--------------------------------------------------------------------------
run("integer division //", function()
  local s = 0
  for i = 1, 1e6 do s = s + i // 3 end
  if s < 0 then os.exit(1) end
end, 1e6)

run("plain division /", function()
  local s = 0
  for i = 1, 1e6 do s = s + i / 3 end
  if s < 0 then os.exit(1) end
end, 1e6)

if as_json then
  io.write("{\n")
  for i, r in ipairs(results) do
    io.write(string.format('  "%s": %.6f%s\n', r.name, r.seconds,
      i < #results and "," or ""))
  end
  io.write("}\n")
else
  io.write(string.format("\nbest of %d runs each; JIT %s\n", repeat_,
    jit and (jit.status() and "on" or "off") or "absent"))
end
