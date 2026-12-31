-- DEBT-002. Compare stdout with PUC 5.4 and -joff. Each event identifies
-- its slot, iteration, unwind state and the method found at close time.
local events = {}
local function record(self, err)
  events[#events+1] = self.name .. (err and "!" or ".")
end
local mt = {__close=record}
local function replacement(self, err)
  record(self,err)
  events[#events+1] = "changed"
  error("closing",0)
end
local function run(limit, mode)
  local outer <close> = setmetatable({name="outer"},mt)
  for i=1,limit do
    local a <close> = setmetatable({name="a"..i},mt)
    local b <close> = setmetatable({name="b"..i},{__close=record})
    if i == 193 then
      collectgarbage()
      if mode == 1 then return "early" end
      if mode == 2 then error("body",0) end
      if mode == 3 then getmetatable(b).__close = replacement end
      if mode == 4 then break end
    end
  end
  return "done"
end
for mode=0,4 do
  events = {}
  local ok, value = pcall(run,200,mode)
  print(mode,ok,value,table.concat(events,","))
end

-- A hot nil/false path must not elide validation on the first truthy value.
local function change(value)
  for i=1,200 do
    local candidate
    if i == 193 then candidate = value elseif i%2 == 0 then candidate = false end
    local x <close> = candidate
  end
end
events = {}
print("invalid", (pcall(change,{})), #events)
print("late", (pcall(change,setmetatable({name="late"},mt))), table.concat(events,","))

-- Re-enter Lua from a closing method while an outer slot is still live.
-- Compare error identity, including replacement during protected unwinding.
local bodyerr, closeerr = {}, {}
local function grow(n)
  if n == 0 then collectgarbage(); return 0 end
  return 1 + grow(n-1)
end
local closing = {__close=function(self, err)
  local tag = err == nil and "." or err == bodyerr and "!" or
    err == closeerr and "*" or "?"
  events[#events+1] = self.name .. tag
  if self.action then self.action() end
end}
local function register(name, action)
  return setmetatable({name=name, action=action}, closing)
end
local function replaceerror() error(closeerr,0) end
local function reenter()
  local nested <close> = register("nested")
  assert(grow(150) == 150)
end
local function unwind()
  local outer <close> = register("outer")
  for i=1,200 do
    local a <close> = register("a"..i, i == 193 and reenter or nil)
    local b <close> = register("b"..i, i == 193 and replaceerror or nil)
    if i == 193 then error(bodyerr,0) end
  end
end
events = {}
local ok, err = pcall(unwind)
assert(not ok and err == closeerr and #events == 388)
assert(table.concat(events,",",385) == "b193!,a193*,nested.,outer*")
print("reentry",table.concat(events,","))
