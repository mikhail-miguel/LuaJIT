-- Probe: what does debug.getinfo(level, "t").istailcall report?
--
-- Run under the Lua 5.3.6 and 5.4.8 references and under the fork; the outputs
-- are compared by hand for the audit trail (DEBT-031, ADR-039). The fork does
-- not implement the option, so every case fails there with the same error --
-- that difference is the deviation being measured, not a bug in this file.
--
-- A frame reports istailcall = true when the function it belongs to was
-- entered by a tail call, i.e. its caller's frame was replaced. That is the
-- only externally visible trace of a tail call, so it is a good measure of how
-- much frame state a VM has to keep to answer the question.
local function info(level)
  local i = debug.getinfo(level, "t")
  if not i then return "no frame" end
  return tostring(i.istailcall)
end

local function try(label, fn)
  local ok, a, b = pcall(fn)
  if ok then
    io.write(string.format("%-40s ok    %s %s\n", label, tostring(a),
      b == nil and "" or tostring(b)))
  else
    io.write(string.format("%-40s ERR   %s\n", label,
      tostring(a):gsub("^.-:%d+: ", "")))
  end
end

local function normal() return info(1), info(2) end
local function tailcallee() return info(1), info(2) end
local function tailcaller() return tailcallee() end
local function notail() local a, b = tailcallee() return a, b end
local function tailcall3() return tailcaller() end
local function tailcall_deep() return tailcall3() end
local mt = setmetatable({}, {__call = function(_, ...) return info(1), info(2) end})
local obj = {m = function(self) return info(1), info(2) end}

try("plain call: level 1, 2", function() return normal() end)
try("tail call: callee level 1, 2", function() return tailcaller() end)
try("no tail call: callee level 1, 2", function() return notail() end)
try("tail call chain of 3", function() return tailcall_deep() end)
try("tail call from the main chunk", function()
  local function f() return info(1), info(2) end
  return f()
end)
try("tail call from a pcall'd function", function()
  return pcall(function() return tailcaller() end)
end)
try("normal call from a pcall'd function", function()
  return pcall(function() return notail() end)
end)
try("method call (no tail call)", function() return obj:m() end)
try("tail call through __call", function() return mt() end)
try("tail call inside a coroutine", function()
  local co = coroutine.create(function() return tailcaller() end)
  return coroutine.resume(co)
end)
try("inside a for iterator (no tail call)", function()
  for k in function() return info(1), info(2) end do return k end
end)
try("getinfo(1, \"t\") on a C function", function()
  return pcall(string.rep, "x", 2) and info(1)
end)
try("istailcall is a boolean", function()
  return type(debug.getinfo(1, "t").istailcall)
end)
