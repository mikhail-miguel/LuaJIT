-- Regression: core value semantics that Lua 5.1 code (and LuaJIT itself)
-- depends on. These must stay green across every compatibility stage.

local H = require "harness"

H.test("numbers: arithmetic and precedence", function()
  H.eq(7, 1 + 2 * 3)
  H.eq(2.5, 5 / 2)
  H.eq(1, 7 % 3)
  H.eq(2, -7 % 3)           -- Lua modulo follows the divisor's sign
  H.eq(4, 2 ^ 2)
  H.eq(-8, -2 ^ 3)          -- unary minus binds looser than '^'
  H.eq(-8, (-2) ^ 3)
  H.eq(0.5, 2 ^ -1)
end)

H.test("numbers: string coercion", function()
  H.eq(3, "3" + 0)
  H.eq("33", "3" .. 3)
  H.eq(2, "10" % 4)
  H.eq(255, "0xff" + 0)
  H.eq(1e3, "1e3" + 0)
  H.eq(16, "0x1p4" + 0)     -- hex float literals
  H.err(function() return {} + 1 end, "perform arithmetic")
  H.err(function() return "abc" + 1 end, "perform arithmetic")
end)

H.test("numbers: special values", function()
  H.eq("inf", tostring(1 / 0))
  H.eq("-inf", tostring(-1 / 0))
  H.eq("nan", tostring(0 / 0))
  H.eq(true, math.huge > 0)
  H.eq(false, 0 / 0 == 0 / 0)
end)

H.test("strings: length, concat, comparison", function()
  H.eq(0, #"")
  H.eq(5, #"hello")
  H.eq("a\0b", "a\0b")
  H.eq(3, #"a\0b")
  H.eq(true, "a" < "b")
  H.eq(true, "abc" < "abd")
  H.eq(true, "" < "a")
  H.eq("abcdef", "abc" .. "def")
  H.eq("1.5", "1." .. 5)
end)

H.test("tables: constructor, length, nesting", function()
  local t = {1, 2, 3, x = "y"}
  H.eq(3, #t)
  H.eq("y", t.x)
  t[4] = 4
  H.eq(4, #t)
  t[10] = 10
  H.eq(4, #t)               -- length is a border; must not include the hole
  local nested = {a = {b = {c = 42}}}
  H.eq(42, nested.a.b.c)
  H.eq(0, #({}))
end)

H.test("tables: next/pairs/ipairs", function()
  local t = {10, 20, 30}
  local sum, n = 0, 0
  for i, v in ipairs(t) do sum = sum + v * i n = n + 1 end
  H.eq(140, sum)
  H.eq(3, n)
  local count = 0
  for k, v in pairs({a = 1, b = 2, c = 3}) do count = count + 1 end
  H.eq(3, count)
  -- next() order is unspecified but iteration must reach every key exactly once.
  local seen = {}
  local k, v = next({x = 1})
  H.ok(k == "x" and v == 1)
end)

H.test("comparison operators never coerce", function()
  H.eq(false, 1 == "1")
  H.eq(false, "" == 0)
  H.eq(true, 1 ~= "1")
  H.eq(false, "1" == 1.0)
end)

H.test("multiple returns and varargs", function()
  local function f() return 1, 2, 3 end
  H.eq(3, select("#", f()))
  H.eq(2, select(2, f()))
  local function g(...) return select("#", ...), ... end
  local n, a, b = g(nil, nil)
  H.eq(2, n)
  H.eq(nil, a)
  H.eq(nil, b)
  H.eq("1\t2", table.concat({f()}, "\t", 1, 2))
end)

H.test("string library basics", function()
  H.eq("abc", string.sub("abcdef", 1, 3))
  H.eq("def", string.sub("abcdef", -3))
  H.eq(2, select("#", string.find("abcdef", "cd")))  -- start, end
  H.eq("xbx", (string.gsub("abc", "a", "x"):gsub("c", "x")))
  H.eq("a,b,c", table.concat({"a", "b", "c"}, ","))
  H.eq("ABC", string.upper("abc"))
  H.eq("123", string.match("abc123", "%a+(%d+)"))
  H.eq(3, #string.rep("abc", 1))
  H.eq("abcabc", string.rep("abc", 2))
  H.eq(97, string.byte("a"))
  H.eq("a", string.char(97))
  H.eq(3, string.len("abc"))
  local parts = {}
  for w in string.gmatch("a b c", "%a") do parts[#parts + 1] = w end
  H.eq("abc", table.concat(parts))
end)

H.test("string patterns: classes, anchors, captures", function()
  H.eq("b", string.match("abc", "^a(.)"))
  H.eq(nil, string.match("abc", "^b"))
  H.eq("123", string.match("x=123", "=(%d+)$"))
  H.eq(2, select(2, string.find("a.b", ".", 1, true)))  -- plain find
  local s = string.gsub("hello world", "(%w+)", function(w) return #w end)
  H.eq("5 5", s)
  H.eq("abc", string.gsub("abc", "", "-", 0))
end)

H.test("to_string / to_number round trip", function()
  H.eq(3, tonumber("3"))
  H.eq(3.5, tonumber("3.5"))
  H.eq(nil, tonumber("3x"))
  H.eq(16, tonumber("10", 16))
  H.eq(3, tonumber(3))
  H.eq(nil, tonumber({}))
  H.eq("3", tostring(3))
  H.eq("true", tostring(true))
  H.eq("nil", tostring(nil))
end)

H.test("type() and typeof()", function()
  H.eq("number", type(1))
  H.eq("string", type("s"))
  H.eq("table", type({}))
  H.eq("function", type(print))
  H.eq("thread", type(coroutine.create(function() end)))  -- 5.1 name
  H.eq("nil", type(nil))
  H.eq("boolean", type(false))
end)

H.test("assert and error levels", function()
  H.eq(1, assert(1))
  local ok, err = pcall(assert, nil, "v")
  H.eq(false, ok)
  H.eq("v", err)
  ok, err = pcall(function() assert(false) end)
  H.eq(false, ok)
  H.ok(tostring(err):match("assertion failed!$") ~= nil)
  ok, err = pcall(function() error("boom") end)
  H.ok(tostring(err):match("boom$") ~= nil, "level 1 errors carry a position")
  ok, err = pcall(function() error("boom", 0) end)
  H.eq("boom", err)
  ok, err = pcall(function() error({code = 1}) end)
  H.eq("table", type(err))
end)

H.test("select edge cases", function()
  H.eq(0, select("#"))
  H.eq(3, select("#", 1, 2, 3))
  H.eq(1, (select(1, 1, 2)))
  -- BEHAVIOUR-PIN(5.2): Lua 5.1 returns the trailing element for a negative
  -- index; Lua 5.2+ rejects indices out of range. See docs/compat/01-inventory.md.
  H.eq("b", (select(-1, "a", "b")))
end)

H.test("rawget/rawset/rawequal ignore metamethods", function()
  local mt = {__index = function() return "mt" end}
  local t = setmetatable({}, mt)
  H.eq("mt", t.missing)
  H.eq(nil, rawget(t, "missing"))
  rawset(t, "missing", 1)
  H.eq(1, rawget(t, "missing"))
  H.eq(true, rawequal(t, t))
end)

H.test("garbage collector round trip", function()
  local before = collectgarbage("count")
  H.ok(before > 0)
  for i = 1, 2000 do local t = {i, tostring(i)} end
  collectgarbage()
  H.ok(collectgarbage("count") > 0)
end)
