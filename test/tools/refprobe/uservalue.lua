-- Probe: does debug.setuservalue accept any value, and what does
-- debug.getuservalue return? Run under the Lua 5.3.6 reference and under the
-- fork; the outputs must be identical (DEBT-029, ADR-038).
--
-- Lua 5.4 is deliberately not the reference here: its io userdata are created
-- with zero user values, so debug.setuservalue on io.tmpfile() is a no-op there
-- and the file would say nothing about the rule. Lua 5.3 has one user value per
-- userdata, which is the shape this fork implements (5.2 library).
local function ud()
  if newproxy then return newproxy() end       -- fork: 5.1 legacy constructor
  return io.tmpfile()                          -- reference: needs an io handle
end

local function show(label, ok, a, b)
  if ok then
    local extra = ""
    if b ~= nil then extra = " [" .. tostring(b) .. "]" end
    io.write(string.format("%-34s ok    %s%s\n", label, tostring(a), extra))
  else
    io.write(string.format("%-34s ERR   %s\n", label,
      tostring(a):gsub("^.-:%d+: ", "")))
  end
end

local function try(label, fn)
  local ok, a, b = pcall(fn)
  show(label, ok, a, b)
end

local u1, u2 = ud(), ud()

try("fresh getuservalue", function() return debug.getuservalue(u1) end)
try("setuservalue returns the ud", function()
  return debug.setuservalue(u1, 1) == u1
end)
try("get after number", function() return debug.getuservalue(u1) end)
try("string value", function()
  debug.setuservalue(u1, "s") return debug.getuservalue(u1)
end)
try("boolean false value", function()
  debug.setuservalue(u1, false) return tostring(debug.getuservalue(u1))
end)
try("nil value", function()
  debug.setuservalue(u1, nil) return tostring(debug.getuservalue(u1))
end)
try("table identity", function()
  local t = {tag = "x"}
  debug.setuservalue(u1, t) return debug.getuservalue(u1) == t
end)
try("function identity", function()
  local f = function() end
  debug.setuservalue(u1, f) return debug.getuservalue(u1) == f
end)
try("thread identity", function()
  local co = coroutine.create(function() end)
  debug.setuservalue(u1, co) return debug.getuservalue(u1) == co
end)
try("userdata identity", function()
  debug.setuservalue(u1, u2) return debug.getuservalue(u1) == u2
end)
try("one value per userdata", function()
  debug.setuservalue(u1, 1) debug.setuservalue(u2, 2)
  return tostring(debug.getuservalue(u1)) .. "," .. tostring(debug.getuservalue(u2))
end)
try("replacing a value", function()
  debug.setuservalue(u1, "a") debug.setuservalue(u1, "b")
  return debug.getuservalue(u1)
end)
try("get on a table", function() return tostring(debug.getuservalue({})) end)
try("get on a string", function() return tostring(debug.getuservalue("s")) end)
try("get on no value", function() return tostring(debug.getuservalue()) end)
try("set on a table", function() debug.setuservalue({}, 1) end)
try("set with no value arg", function() debug.setuservalue(u1) end)
try("set with no args", function() debug.setuservalue() end)
