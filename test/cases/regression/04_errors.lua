-- Regression: error propagation, pcall/xpcall/error, and debug.traceback.

local H = require "harness"

H.test("pcall returns false plus the error object", function()
  local ok, e = pcall(function() error("x") end)
  H.eq(false, ok)
  H.ok(tostring(e):match("x$"))
  local ok2, a, b = pcall(function() return 1, 2 end)
  H.eq(true, ok2)
  H.eq(1, a)
  H.eq(2, b)
end)

H.test("xpcall passes extra arguments (5.2 behaviour, already present)", function()
  local ok, v = xpcall(function(a, b) return a + b end,
                       function(e) return "handler:" .. tostring(e) end, 2, 3)
  H.eq(true, ok)
  H.eq(5, v)
  local ok2, v2 = xpcall(function() error("bang") end, function(e) return "H" end)
  H.eq(false, ok2)
  H.eq("H", v2)
end)

H.test("error objects survive intact", function()
  local obj = {code = 42}
  local ok, e = pcall(function() error(obj) end)
  H.eq(false, ok)
  H.eq(42, e.code)
  local ok2, e2 = pcall(function() error(obj, 0) end)
  H.eq(obj, e2)
end)

H.test("nested pcall and rethrow", function()
  local depth = 0
  local function f(n)
    depth = depth + 1
    if n == 0 then error("bottom") end
    local ok, e = pcall(f, n - 1)
    if not ok then error(e, 0) end
  end
  local ok, e = pcall(f, 5)
  H.eq(false, ok)
  H.ok(tostring(e):match("bottom"))
  H.eq(6, depth)
end)

H.test("debug.traceback includes the message and stack", function()
  local tb = debug.traceback("msg", 1)
  H.ok(tostring(tb):match("^msg"))
  H.ok(tostring(tb):match("in function"))
  local tb2 = debug.traceback()
  H.ok(tostring(tb2):match("stack traceback"))
end)

H.test("debug.getinfo fields", function()
  local function f(a, b) return a + b end
  local info = debug.getinfo(f, "u")
  H.eq("number", type(info.nparams))
  H.eq(2, info.nparams)
  H.eq(false, info.isvararg)
  H.eq(true, debug.getinfo(function(...) return ... end, "u").isvararg)
  local i2 = debug.getinfo(f, "S")
  H.eq("Lua", i2.what)
  local i3 = debug.getinfo(print, "S")
  H.eq("C", i3.what)
  local i4 = debug.getinfo(1, "l")
  H.eq("number", type(i4.currentline))
end)

H.test("error with non-string, non-table values", function()
  for _, v in ipairs({true, function() end, coroutine.create(function() end)}) do
    local ok, e = pcall(function() error(v) end)
    H.eq(false, ok)
    H.eq(v, e)
  end
end)

H.test("pcall does not catch outside errors in the handler", function()
  local ok, e = pcall(function() error("first") end)
  H.eq(false, ok)
  local ok2 = pcall(function() error(e) end)
  H.eq(false, ok2)
  -- Numbers are converted to strings and get a position prefix (5.1 rule).
  local ok3, e3 = pcall(function() error(42) end)
  H.eq(false, ok3)
  H.ok(tostring(e3):match("42$"))
end)

H.test("stack overflow is catchable", function()
  local function rec() return 1 + rec() end
  local ok, e = pcall(rec)
  H.eq(false, ok)
  H.ok(tostring(e):match("stack overflow"))
end)
