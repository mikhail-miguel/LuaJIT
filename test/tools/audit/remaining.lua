-- Run separately on Lua 5.3, Lua 5.4 and the fork. No PRNG sequence oracle.
local function draw()
  for i=1,128 do
    local n = math.random(-7,5)
    assert(n >= -7 and n <= 5 and n % 1 == 0)
  end
  return math.random(-7,-7)
end
math.randomseed(42)
local singleton = draw()
local zero, z = pcall(math.random,0)
local empty = pcall(math.random,3,2)
local frac = pcall(math.random,1.5,2)
print("random", singleton, empty, frac, zero, zero and type(z) or "-")
assert(singleton == -7 and not empty and not frac)
if _VERSION == "Lua 5.3" then assert(not zero); return end
assert(zero and type(z) == "number")
local function gc(mode, ...)
  local previous = collectgarbage(mode, ...)
  assert(previous == "generational" or previous == "incremental")
  return previous
end
gc("incremental")
local a = gc("generational",20,100)
local b = gc("generational")
local c = gc("incremental",200,100,13)
local d = gc("incremental")
local invalid = pcall(collectgarbage,"not-a-mode")
print("gc",a,b,c,d,invalid)
assert(a == "incremental" and d == a and not invalid)
assert(b == c and b == (jit and "incremental" or "generational"))
