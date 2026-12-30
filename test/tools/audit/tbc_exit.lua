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
