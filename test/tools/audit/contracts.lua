-- Run one probe with a PUC interpreter, or require it from the fork's suite.
local P = {}
local compile = loadstring or load
local function accepts(f, ...)
  return (pcall(f, ...))
end
local function output(...)
  local t = {}
  for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
  return table.concat(t, ",")
end
P["LUA52-SEARCHPATH"] = function()
  local path = os.tmpname()
  assert(io.open(path, "w")):close()
  local missing = path .. ".absent"
  local found = package.searchpath(path, missing .. ";?", "#", "")
  local none, why = package.searchpath("a.b", missing .. "?", ".", "_")
  os.remove(path)
  return output(found == path, none == nil, why:find("a_b",1,true) ~= nil,
                accepts(package.searchpath, {}, "?"))
end
P["LUA52-UPVALUEID"] = function()
  local function pair(x)
    return function() return x end, function(y) x = y end
  end
  local a, set = pair(1)
  local b, setb = pair(2)
  local id, join = debug.upvalueid, debug.upvaluejoin
  assert(id(a,1) == id(set,1) and id(a,1) ~= id(b,1))
  join(a,1,b,1)
  set(3)
  setb(4)
  return output(id(a,1) == id(b,1), a(), accepts(join,a,2,b,1), accepts(id,a,0))
end
P["LUA52-IO-LINES-FMT"] = function()
  local path = os.tmpname()
  local f = assert(io.open(path,"w"))
  f:write("12 ab\n34 cd")
  f:close()
  local it = io.lines(path,"*n","*L")
  local a,b = it()
  local c,d = it()
  local done = it() == nil
  os.remove(path)
  local g = assert(io.tmpfile())
  local bad = accepts(function() g:lines("*X")() end)
  g:close()
  return output(a,b==" ab\n",c,d==" cd",done,bad)
end
P["LUA53-IDIV-CDATA"] = function()
  local div = assert(compile("return function(a,b) return a // b end"))()
  local function int(n) return n end
  if jit then
    local ffi = require "ffi"
    int = function(n) return ffi.new("int64_t",n) end
  end
  return output(tonumber(div(int(-7),int(2))), tonumber(div(int(7),int(-2))),
    tonumber(div(int(-7),int(-2))), accepts(div,int(1),int(0)))
end
P["LUA53-BITOPS"] = function()
  local band = assert(compile("return function(a,b) return a & b end"))()
  local ops = assert(compile("return 7 & 3, 4 | 1, 7 ~ 2, ~0, 8 << -1, 1 >> -3, 1 << 32, 1 << 64"))
  return output(accepts(band,{},1),accepts(band,1.5,1),ops())
end
P["LUA53-ESC-U"] = function()
  local function literal(hex) return compile('return "\\u{'..hex..'}"') end
  local t = {}
  for _,h in ipairs{"0","7f","80","7ff","800","ffff","10000","10ffff","110000","","gg"} do
    local fn = literal(h)
    t[#t+1] = fn and (fn():gsub(".",function(c) return string.format("%02x",c:byte()) end)) or "err"
  end
  return table.concat(t,",")
end
P["LUA53-TABLE-MOVE"] = function()
  local a = {1,2,3}
  assert(table.move(a,1,3,2)==a and table.concat(a)=="1123")
  table.move(a,2,4,1)
  assert(table.concat(a)=="1233")
  local src = setmetatable({}, {__index=function(_,i) return i+7 end})
  local dst = {}
  assert(table.move(src,2,1,1,dst)==dst and next(dst)==nil)
  local edge = {}
  table.move({9},1,1,2147483647,edge)
  assert(edge[2147483647]==9)
  table.move(src,0,1,-1,dst)
  return output(dst[-1],dst[0],accepts(table.move,{}, {},1,1))
end
P["LUA53-MATH-FLOOR-INT"] = function()
  local f,c = math.floor,math.ceil
  assert(f(-1.2)==-2 and c(-1.2)==-1 and f(0)==0 and c(0)==0)
  return output(math.type(f(-1.2)),math.type(c(1.2)),math.type(f(2^53)),
    math.type(c(2^63)),math.type(f(math.huge)),accepts(f,{}),f(9007199254740993)==2^53, c(-9007199254740993)==-2^53)
end
P["LUA53-REMOVED-ALIASES"] = function()
  local function test(fn,...)
    if not fn then return "absent" end
    local ok,v = pcall(fn,...)
    if not ok then return "error" end
    if type(v)=="function" then return v() end
    return v
  end
  return output(test(math.pow,2,3)==8,test(math.atan2,0,1)==0,
    test(loadstring,"return 42"),test(unpack,{3,4},2,2),
    accepts(math.pow,{}),accepts(math.atan2,{}),accepts(unpack,1),test(loadstring,"?"))
end
P["LUA54-FOR-READONLY"] = function()
  local t = {}
  for _,s in ipairs{"for i=1,1 do i=2 end","for i,v in ipairs{1} do i=2 end",
    "for i,v in ipairs{1} do v=2 end","for i=1,1 do local i=3; i=4 end"} do
    local f = compile(s)
    t[#t+1] = tostring(f ~= nil and accepts(f))
  end
  return table.concat(t,",")
end
P["LUA54-RANDOM-INT"] = function()
  for i=1,128 do
    local n = math.random(-7,5)
    assert(n>=-7 and n<=5 and math.type(n)=="integer")
  end
  -- Odd singleton beyond the consecutive-integer range isolates input rounding.
  local n = 2^40
  local ok,v = pcall(math.random,n,n)
  return output(math.random(-3,-3),accepts(math.random,3,2),accepts(math.random,1.5,2),
    ok and v==n,math.type(math.random(0)),math.random(9007199254740993,9007199254740993)==2^53)
end
if ... == "tools.audit.contracts" then return P end
local key = ...
print(key .. "=" .. assert(P[key])())
