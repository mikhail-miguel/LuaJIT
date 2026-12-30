-- Prova integral do __gc em tabelas (DEBT-078/033), trasladada do patch de
-- orientacao para o harness deste fork, ligado por padrao desde a etapa 37.
local H = require "harness"
H.needs("tabgc")
H.test("__gc em tabelas: ordem inversa, fraqueza, ressurreicao, erro e JIT", function()

local function full()
  collectgarbage("collect")
end
local function batch(fn)
  full()
  collectgarbage("stop")
  fn()
  full()
  collectgarbage("restart")
end

local order = {}
local mt = {__gc = function(t)
  order[#order+1] = t.child.id
end}
batch(function()
  local a, b, c = {}, {}, {}
  a.child, b.child, c.child = {id=1}, {id=2}, {id=3}
  a.next, b.next, c.next = b, c, a
  setmetatable(b, mt)
  setmetatable(a, mt)
  setmetatable(c, mt)
  setmetatable(a, mt)
end)
assert(table.concat(order) == "312")
local late = 0
batch(function()
  local m = {}
  local t = setmetatable({}, m)
  m.__gc = function() late = late+1 end
  assert(getmetatable(t) == m)
end)
assert(late == 0)

local k, v = setmetatable({}, {__mode="k"}), setmetatable({}, {__mode="v"})
local observed
batch(function()
  local t = setmetatable({}, {__gc=function(x)
    observed = v[1] == nil and v.x == nil and k[x].owner == x
  end})
  v[1], v.x, k[t] = t, t, {owner=t}
end)
assert(observed)
full()
assert(next(k) == nil)

local alive, count = nil, 0
local res = {__gc=function(x) alive=x; count=count+1 end}
batch(function() setmetatable({n=42}, res) end)
assert(count == 1 and alive.n == 42)
v[1] = alive
full()
assert(v[1] == alive)
alive = nil
full()
full()
assert(count == 1 and v[1] == nil)
batch(function() setmetatable({}, res) end)
assert(count == 2)
setmetatable(alive, res)
alive = nil
full()
assert(count == 3 and alive)
alive = nil
full()
assert(count == 3)

local done, errors = 0, 0
batch(function()
  setmetatable({}, {__gc=function() done = done+1 end})
  setmetatable({}, {__gc=function() errors = errors+1; error("expected") end})
end)
assert(done == 1 and errors == 1)
full()

local seen, calls = {}, 0
local hotmt = {__gc=function(t)
  calls = calls+1
  seen[t.id] = (seen[t.id] or 0)+1
end}
local function produce()
  for i=1,100 do setmetatable({id=i}, hotmt) end
end
local traced = false
local function trace(event, id, fn)
  if event == "stop" and fn == produce then traced = true end
end
local on = jit.status()
if on then
  jit.flush()
  jit.opt.start("hotloop=1")
  jit.attach(trace, "trace")
end
batch(produce)
if on then
  jit.attach(trace)
  assert(traced, "producer trace did not compile")
end
full()
assert(calls == 100, calls)
for i=1,100 do assert(seen[i] == 1, i) end
print("PASS tabgc", calls, on and "JIT" or "interpreter")

-- Exercise TNEW without any stores in the allocated table.
local empty = 0
local emt = {__gc=function() empty=empty+1 end}
batch(function()
  for i=1,100 do setmetatable({}, emt) end
end)
assert(empty == 100, empty)

-- The same metatable becomes eligible halfway through the loop.
local dynamic, changed = {}, 0
batch(function()
  for i=1,100 do
    if i == 51 then dynamic.__gc = function() changed=changed+1 end end
    setmetatable({}, dynamic)
  end
end)
assert(changed == 50, changed)

local hits = {}
local stepmt = {__gc=function(t) hits[t.id]=(hits[t.id] or 0)+1 end}
for i=1,10000 do
  setmetatable({id=i}, stepmt)
  if i%97 == 0 then collectgarbage("step", 1) end
end
full()
full()
for i=1,10000 do assert(hits[i] == 1, i) end
print("PASS TNEW, dynamic metatable, incremental steps")

end)
H.needs()
