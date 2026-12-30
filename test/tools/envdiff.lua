-- Run with Lua 5.2-5.5 and this fork. Only the fork needs the E modifier.
local mode = jit and "tE" or "t"
local count = 0
local function check(label, actual, expected)
  assert(actual == expected, label .. ": " .. tostring(actual))
  count = count + 1
  print(label, actual)
end
local env = {x = 7, setmetatable = setmetatable, n = 0}
local function compile(s)
  return load(s, "=envdiff", mode, env)
end
local f = assert(compile("x = x + 1; return _ENV, x"))
local name, value = debug.getupvalue(f, 1)
check("name", name, "_ENV")
check("binding", value == env, true)
local e, x = f()
check("identity", e == env, true)
check("read", x, 8)
check("write", env.x, 8)
check("shadow", assert(compile("local _ENV = {x=3}; return x"))(), 3)
local get, set = assert(compile([[
  return function() return x end, function(e) _ENV = e end
]]))()
check("capture", get(), 8)
set({x = 11})
check("rebind", get(), 11)
local loop = assert(compile("local s=0; for i=1,10000 do s=s+x end; return s"))
check("loop", loop(), 80000)
env.x = 9
check("mutation", loop(), 90000)
assert(compile([[
  local t = setmetatable({}, {__gc=function() n=n+1 end})
]]))()
collectgarbage()
collectgarbage()
check("finalized", env.n, 1)
if jit or _VERSION == "Lua 5.5" then
  check("contextual", assert(compile("local global=2; return global"))(), 2)
  check("declared", assert(compile("global x; return x"))(), 9)
  check("strict", compile("global x; return unknown") == nil, true)
  check("const", compile("global y<const> = 1; y=2") == nil, true)
end
io.stderr:write(count, " checks\n")
