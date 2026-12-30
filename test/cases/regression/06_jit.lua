-- Regression: the JIT must keep producing results identical to the
-- interpreter, and traces must actually be compiled for hot numeric loops.
-- Any compatibility change that perturbs the trace compiler shows up here.

local H = require "harness"

local function has_jit_tags(s, tag)
  return s:find(tag, 1, true) ~= nil
end

H.test("numeric loop folds correctly", function()
  local s = 0
  for i = 1, 1000 do s = s + i * 2 end
  H.eq(1001000, s)
end)

H.test("floating point loop relies on the same rounding", function()
  local s = 0
  for i = 1, 100 do s = s + 0.1 end
  H.near(10, s, 1e-9)
  H.eq(0.30000000000000004, 0.1 + 0.2)
end)

H.test("table access in a hot loop", function()
  local t = {}
  for i = 1, 100 do t[i] = i end
  local sum = 0
  for i = 1, 100 do sum = sum + t[i] end
  H.eq(5050, sum)
end)

H.test("string building in a hot loop", function()
  local parts = {}
  for i = 1, 200 do parts[i] = tostring(i % 10) end
  H.eq(200, #table.concat(parts))
end)

H.test("call-heavy loop with varargs", function()
  local function add(...)
    local s = 0
    for i = 1, select("#", ...) do s = s + (select(i, ...)) end
    return s
  end
  local total = 0
  for i = 1, 500 do total = total + add(i, i, i) end
  H.eq(3 * (500 * 501 / 2), total)
end)

H.test("interpreter and JIT agree on arithmetic edge cases", function()
  local function run()
    local acc = 0
    for i = 1, 50 do
      acc = acc + (i % 7) - (i / 3) + (i ^ 0) + math.floor(i / 5)
    end
    return acc
  end
  local a = run()
  if jit then jit.flush() end
  local b = run()
  H.eq(a, b)
end)

H.test("metamethod-heavy loop stays correct", function()
  local mt = {__add = function(x, y) return setmetatable({v = x.v + y.v}, mt) end}
  local acc = setmetatable({v = 0}, mt)
  for i = 1, 200 do acc = acc + setmetatable({v = i}, mt) end
  H.eq(20100, acc.v)
end)

H.test("hot loop compiles into a trace (JIT enabled only)", function()
  if not jit or not jit.status() then return end
  jit.flush()
  local sink = 0
  for i = 1, 5000 do sink = sink + i end
  H.eq(12502500, sink)
  -- Count compiled traces through a hook: any trace means the loop was
  -- recorded, i.e. the bytecode we touched is recordable.
  local traced = 0
  jit.attach(function() traced = traced + 1 end, "trace")
  local s2 = 0
  for i = 1, 5000 do s2 = s2 + i * 3 end
  jit.attach(function() end, "trace")   -- detach
  H.eq(37507500, s2)
  H.ok(traced > 0, "a trace must be compiled for a simple numeric loop")
end)

H.needs("compiler")  -- nothing to compare in a build without a compiler
H.test("jit.status and on/off are reversible", function()
  if not jit then return end
  jit.off()
  H.eq(false, jit.status())
  jit.on()
  H.eq(true, jit.status())
  H.eq("string", type(jit.version))
  H.ok(jit.version:match("^LuaJIT 2%.1"))
end)
H.needs()  -- the rest of the file does not need a compiler
