-- Regression: behaviour of the standard library entry points that Lua 5.1
-- programs use every day. New compatibility stages must be purely additive
-- here -- if one of these changes, that is a breaking change.

local H = require "harness"

H.test("table library", function()
  local t = {3, 1, 2}
  table.sort(t)
  H.eq("123", table.concat(t))
  table.sort(t, function(a, b) return a > b end)
  H.eq("321", table.concat(t))
  local u = {1, 2, 3}
  table.insert(u, 4)
  table.insert(u, 1, 0)
  H.eq("01234", table.concat(u))
  H.eq(4, table.remove(u))
  H.eq(0, table.remove(u, 1))
  H.eq("123", table.concat(u))
  table.sort({})
  H.err(function() table.sort({1, "x"}) end)
end)

H.test("string.format conversions", function()
  H.eq("  42", string.format("%4d", 42))
  H.eq("42  ", string.format("%-4d", 42))
  H.eq("0x2a", string.format("%#x", 42))
  H.eq("2A", string.format("%X", 42))
  H.eq("3.142", string.format("%.3f", math.pi))
  H.eq("2.50", string.format("%.2f", 2.5))
  H.eq("3", string.format("%d", 3.0))
  H.eq("abc", string.format("%s", "abc"))
  H.eq("  x", string.format("%3s", "x"))
  H.eq("%", string.format("%%"))
  H.eq("\"a\\\"b\"", string.format("%q", 'a"b'))
  H.eq("1.000000e+00", string.format("%e", 1))
  H.eq("1", string.format("%g", 1))
  H.err(function() string.format("%d", "x") end)
  H.err(function() string.format("%d") end)
end)

H.test("string.byte/char round trip", function()
  local s = "LuaJIT"
  local bytes = {string.byte(s, 1, -1)}
  H.eq(#s, #bytes)
  H.eq(s, string.char(unpack(bytes)))
  H.eq(nil, string.byte("", 1))
end)

H.test("string.find plain and pattern modes", function()
  H.eq(2, string.find("a.b", ".", 1, true))
  H.eq(2, string.find("a.b", "%."))
  H.eq(nil, string.find("abc", "z"))
  local s, e = string.find("hello", "l+")
  H.eq(3, s) H.eq(4, e)
end)

H.test("string.gsub limits and function/table replacements", function()
  H.eq("1 1 a", (string.gsub("a a a", "a", "1", 2)))
  H.eq("A B", (string.gsub("a b", "%a", string.upper)))
  H.eq("x=y", (string.gsub("a=b", "%a+", {a = "x", b = "y"})))
  local n
  local _, count = string.gsub("aaa", "a", "b")
  H.eq(3, count)
end)

H.test("string.rep with and without separator", function()
  H.eq("aaa", string.rep("a", 3))
  H.eq("", string.rep("a", 0))
  H.eq("a-a-a", string.rep("a", 3, "-"))
  -- BEHAVIOUR-PIN(5.3): negative counts are silently treated as 0.
  H.eq("", string.rep("a", -1))
end)

H.test("math library", function()
  H.eq(3, math.floor(3.7))
  H.eq(4, math.ceil(3.2))
  H.eq(3, math.abs(-3))
  H.eq(2, math.max(1, 2))
  H.eq(1, math.min(1, 2))
  H.eq(4, math.sqrt(16))
  H.eq(0, math.sin(0) + 0)
  H.eq(0.5, math.fmod(7, 2) / 2)
  H.eq(8, math.ldexp(2, 2))
  if jit and jit.os == "Windows" then
    -- Windows defines LUAJIT_NO_LOG2 (a weak-CRT workaround). Its log/constant
    -- path returns 2.9999999999999996 for log(8, 2), unlike log2 on the other
    -- targets. Keep the exact assertion there and tolerate only this rounding.
    H.near(3, math.log(8, 2), 1e-12)
  else
    H.eq(3, math.log(8, 2))
  end
  H.eq(1024, math.pow(2, 10))
  local i, f = math.modf(3.7)
  H.eq(3, i)
  H.near(0.7, f)
  H.eq(0, math.atan2(0, 1))
  H.ok(math.huge > 0)
  H.ok(math.pi > 3.14 and math.pi < 3.15)
  local r = math.random()
  H.ok(r >= 0 and r < 1)
  local k = math.random(5)
  H.ok(k >= 1 and k <= 5)
  local m = math.random(2, 3)
  H.ok(m >= 2 and m <= 3)
  math.randomseed(42)
  local a = math.random(1000)
  math.randomseed(42)
  H.eq(a, math.random(1000), "randomseed must be deterministic")
end)

H.test("os library", function()
  H.eq("string", type(os.date("%Y")))
  H.eq("number", type(os.time()))
  local t = os.date("*t", 0)
  H.eq("table", type(t))
  H.eq(1970, t.year)
  H.ok(os.getenv("PATH") ~= nil)
  H.ok(os.clock() >= 0)
  H.eq(nil, os.getenv("DEFINITELY_NOT_SET_" .. tostring(os.time())))
end)

H.test("io library: write, read, lines, seek", function()
  local path = os.tmpname and os.tmpname() or "/tmp/luajit_test_io.txt"
  local f = assert(io.open(path, "w"))
  f:write("line1\nline2\n")
  f:close()
  local g = assert(io.open(path, "r"))
  H.eq("line1", g:read("*l"))
  H.eq("line2", g:read("*l"))
  H.eq(nil, g:read("*l"))
  H.eq(0, g:seek("set", 0))
  H.eq("li", g:read(2))
  g:close()
  local count = 0
  for line in io.lines(path) do count = count + 1 end
  H.eq(2, count)
  H.eq(true, os.remove(path))
end)

H.test("io.read formats on a string-backed file", function()
  local path = os.tmpname and os.tmpname() or "/tmp/luajit_test_io2.txt"
  local f = assert(io.open(path, "w"))
  f:write("42 3.5 abc\nxyz")
  f:close()
  local g = assert(io.open(path, "r"))
  H.eq(42, g:read("*n"))
  H.eq(3.5, g:read("*n"))
  H.eq("abc", g:read("*l"):match("%a+"))
  H.eq("xyz", g:read("*a"))
  g:close()
  os.remove(path)
end)

H.test("package.loaded and require", function()
  H.eq("table", type(package.loaded))
  H.eq("table", type(package.preload))
  H.eq("string", type(package.path))
  H.ok(package.loaded.string ~= nil)
  package.preload["luajit_test_mod"] = function() return {v = 7} end
  local m = require "luajit_test_mod"
  H.eq(7, m.v)
  H.eq(m, require "luajit_test_mod", "require caches results")
  H.err(function() require "definitely_missing_module_xyz" end, "module")
end)
