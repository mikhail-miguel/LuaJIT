-- Regression: lexer and parser features already shipped by LuaJIT 2.1
-- (goto, \z, \x, hex floats, long strings/brackets). Future stages extend the
-- lexer, so all of these must be locked down first.

local H = require "harness"

H.test("goto and labels", function()
  local n = 0
  for i = 1, 10 do
    if i % 2 == 0 then goto continue end
    n = n + 1
    ::continue::
  end
  H.eq(5, n)
  -- forward jumps and labels at the end of a block
  local function f(x)
    local r
    if x > 0 then goto done end
    r = "negative"
    goto fin
    ::done::
    r = "positive"
    ::fin::
    return r
  end
  H.eq("positive", f(1))
  H.eq("negative", f(-1))
end)

H.test("string escapes", function()
  H.eq("\65", "A")
  H.eq("A", "\x41")
  H.eq(2, #"a\z
       b")
  H.eq("\n\t\r\a\b\f\v\\\"'", "\n\t\r\a\b\f\v\\\"'")
  H.eq(1, #"\0")
  H.eq("\255", string.char(255))
end)

H.test("long strings and long brackets", function()
  H.eq("abc", [==[abc]==])
  H.eq(0, #[[]])
  H.eq(" ]] ", [=[ ]] ]=])
  H.eq(3, #"a\nb")
  H.eq(4, #[[a\nb]])
end)

H.test("numeric literal forms", function()
  H.eq(255, 0xff)
  H.eq(255, 0xFF)
  H.eq(16, 0x1p4)
  H.eq(0.5, 0x1p-1)
  H.eq(1000, 1e3)
  H.eq(0.001, 1E-3)
  H.eq(3, 3.)
  H.eq(0.5, .5)
end)

H.test("comments of every flavour", function()
  --[==[ a long comment ]==]
  local x = 1 --[[ inline ]] + 1
  H.eq(2, x)
  local y = 1 --[==[ another ]==]
  H.eq(1, y)
end)

H.test("function declaration sugar and method syntax", function()
  local t = {}
  function t.a() return "a" end
  function t:b() return "b", self end
  H.eq("a", t.a())
  local v, self = t:b()
  H.eq("b", v)
  H.eq(t, self)
  t.c = function(...) return select("#", ...) end
  H.eq(3, t.c(1, 2, 3))
end)

H.test("lexical scoping and closures", function()
  local x = 1
  local function f() return x end
  x = 2
  H.eq(2, f())
  local function counter()
    local n = 0
    return function() n = n + 1 return n end
  end
  local c1, c2 = counter(), counter()
  H.eq(1, c1())
  H.eq(2, c1())
  H.eq(1, c2())
end)

H.test("operator precedence table", function()
  H.eq(7, 1 + 2 * 3)
  H.eq(9, (1 + 2) * 3)
  H.eq(true, not false and true or false)
  H.eq("ab", "a" .. ("b"))
  H.eq(5, 2 + 3 ^ 1)
end)

H.test("table constructors: trailing separators, mixed keys", function()
  local t = {1, 2, 3,}
  H.eq(3, #t)
  local u = {[1] = "a", ["b"] = 2, c = 3,}
  H.eq("a", u[1])
  H.eq(2, u.b)
  H.eq(3, u.c)
  local function f() return 1, 2 end
  local v = {f(), f()}
  H.eq(3, #v)  -- last call expands
end)
