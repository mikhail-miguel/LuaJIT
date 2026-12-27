-- Lua 5.2 compatibility: string.format("%q") for non-finite numbers and the
-- remaining string-library details introduced by 5.2.

local H = require "harness"

H.test("52: %q of infinity produces a loadable number literal", function()
  local s = string.format("%q", 1/0)
  H.eq("1e9999", s)
  local v = (loadstring or load)("return " .. s)()
  H.eq("number", type(v))
  H.eq(1/0, v)
  H.eq("-1e9999", string.format("%q", -1/0))
  H.eq(-1/0, (loadstring or load)("return " .. string.format("%q", -1/0))())
end)

H.test("52: %q of NaN is a loadable expression", function()
  local s = string.format("%q", 0/0)
  H.eq("(0/0)", s)
  local v = (loadstring or load)("return " .. s)()
  H.eq("number", type(v))
  H.ok(v ~= v, "result must be NaN")
end)

H.test("52: %q still quotes ordinary strings", function()
  H.eq('"abc"', string.format("%q", "abc"))
  H.eq('"a\\"b"', string.format("%q", 'a"b'))
  H.eq('"\\0"', string.format("%q", "\0"))
  -- LuaJIT escapes a newline as backslash + newline (as Lua 5.1 does); the
  -- important contract is that the result loads back unchanged.
  H.eq("a\nb", (loadstring or load)("return " .. string.format("%q", "a\nb"))())
  local tricky = "\1\127\\\n\""
  H.eq(tricky, (loadstring or load)("return " .. string.format("%q", tricky))())
end)

H.test("52: %q leaves finite numbers unchanged", function()
  H.eq("3", string.format("%q", 3))
  H.eq("0.5", string.format("%q", 0.5))
  H.eq("-2", string.format("%q", -2))
end)

H.test("52: %s honours __tostring, width is preserved", function()
  H.eq("X", string.format("%s", setmetatable({}, {__tostring = function() return "X" end})))
  H.eq("  x", string.format("%3s", "x"))
  H.eq("x  ", string.format("%-3s", "x"))
  H.eq(" ab", string.format("%3s", "ab"))
end)

H.test("52: string.rep separator", function()
  H.eq("a-a-a", string.rep("a", 3, "-"))
  H.eq("", string.rep("a", 0, "-"))
  H.eq("a", string.rep("a", 1, "-"))
  H.eq("abc", string.rep("abc", 1, ","))
end)
