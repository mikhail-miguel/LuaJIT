-- Regression: metamethod dispatch and object protocol. Live code relies on
-- the exact order and the exact error messages, so all of it is pinned here.

local H = require "harness"

-- A second, structurally distinct metatable used to prove that __eq requires
-- both operands to share the *same* metatable handler.
local mt_cmp = {}

H.test("__index function and table chains", function()
  local base = {greet = function() return "hi" end}
  local mid = setmetatable({}, {__index = base})
  local top = setmetatable({}, {__index = mid})
  H.eq("hi", top:greet())
  local logged = {}
  local t = setmetatable({}, {__index = function(_, k) logged[#logged + 1] = k return k .. "!" end})
  H.eq("x!", t.x)
  H.eq(1, #logged)
end)

H.test("__newindex function and table", function()
  local store = {}
  local t = setmetatable({}, {__newindex = store})
  t.a = 1
  H.eq(1, store.a)
  H.eq(nil, rawget(t, "a"))
  local hits = 0
  local u = setmetatable({}, {__newindex = function(t2, k, v) hits = hits + 1 rawset(t2, k, v) end})
  u.b = 2
  H.eq(2, u.b)
  H.eq(1, hits)
  u.b = 3
  H.eq(1, hits, "existing key must bypass __newindex")
end)

H.test("arithmetic metamethods, both operand orders", function()
  local mt = {
    __add = function(a, b) return "add" end,
    __sub = function() return "sub" end,
    __mul = function() return "mul" end,
    __div = function() return "div" end,
    __mod = function() return "mod" end,
    __pow = function() return "pow" end,
    __unm = function() return "unm" end,
    __concat = function() return "cat" end,
  }
  local o = setmetatable({}, mt)
  H.eq("add", o + 1)
  H.eq("add", 1 + o)
  H.eq("sub", o - 1)
  H.eq("mul", 2 * o)
  H.eq("div", o / 2)
  H.eq("mod", o % 2)
  H.eq("pow", o ^ 2)
  H.eq("unm", -o)
  H.eq("cat", o .. "x")
  H.eq("cat", "x" .. o)
end)

H.test("numeric coercion wins over metamethods", function()
  local hits = 0
  local o = setmetatable({}, {__add = function() hits = hits + 1 return "mt" end})
  H.eq("mt", o + 1)
  H.eq(1, hits)
end)

H.test("__eq, __lt, __le semantics", function()
  local calls = {}
  local mt = {
    __eq = function(a, b) calls[#calls + 1] = "eq" return a.v == b.v end,
    __lt = function(a, b) calls[#calls + 1] = "lt" return a.v < b.v end,
    __le = function(a, b) calls[#calls + 1] = "le" return a.v <= b.v end,
  }
  local a, b = setmetatable({v = 1}, mt), setmetatable({v = 2}, mt)
  H.eq(true, a < b)
  H.eq(false, a > b)
  H.eq(true, a <= b)
  H.eq(false, a >= b)
  H.eq(false, a == b)
  H.eq(false, setmetatable({v = 1}, mt) == setmetatable({v = 1}, mt_cmp), "different mt")
end)

H.needs("meta52")

H.test("__call works and __len is honoured for tables (5.2)", function()
  local c = setmetatable({}, {__call = function(self, x) return x * 2 end})
  H.eq(10, c(5))
  -- Since stage 2 (LJ_52META) __len is honoured for tables, as in Lua 5.2.
  -- Tables whose metatable has no __len keep the fast #t path.
  local s = setmetatable({}, {__len = function() return 42 end})
  H.eq(42, #s)
  H.eq(3, #"abc")
  H.eq(3, #{1, 2, 3})
  H.eq(3, #setmetatable({1, 2, 3}, {}))
end)

H.needs()

H.needs("name_meta")

H.test("__tostring and __metatable", function()
  local o = setmetatable({}, {__tostring = function() return "OBJ" end})
  H.eq("OBJ", tostring(o))
  H.eq("OBJ", tostring(o))
  -- Since stage 5 (LJ_54LIB) __name is honoured by tostring(), as in Lua 5.2+
  -- (ADR-019). The previous pin asserted the 5.1 output "table: 0x..."; a
  -- non-string __name is still ignored, and __tostring still wins.
  local n = setmetatable({}, {__name = "MyType"})
  H.ok(tostring(n):match("^MyType: 0x") ~= nil, tostring(n))
  H.ok(tostring(setmetatable({}, {__name = 42})):match("^table: 0x") ~= nil)
  local both = setmetatable({}, {__name = "T", __tostring = function() return "T!" end})
  H.eq("T!", tostring(both))
  local p = setmetatable({}, {__metatable = "locked"})
  H.eq("locked", getmetatable(p))
  H.err(function() setmetatable(p, {}) end, "protected metatable")
end)

H.needs("not_tabgc")

H.test("__gc on userdata-like values is 5.1 compatible", function()
  -- BEHAVIOUR-PIN(5.2): LuaJIT only runs __gc for userdata and cdata, never
  -- for tables. Lua 5.2+ finalises tables too. Tracked as LUA52-__gc-table.
  -- With __gc on tables enabled by default (DEBT-033/078) this build finalizes
  -- tables, and this test is skipped by H.needs("not_tabgc") above; a build
  -- with LUAJIT_DISABLE_TABGC restores the 5.1 behaviour and runs this pin.
  local collected = false
  do local t = setmetatable({}, {__gc = function() collected = true end}) end
  collectgarbage() collectgarbage()
  H.eq(false, collected)
end)

H.needs()

H.test("string metatable drives string methods", function()
  local s = "abc"
  H.eq(3, s:len())
  H.eq("ABC", s:upper())
  H.eq("b", s:sub(2, 2))
  H.eq("table", type(getmetatable("")))
  H.eq("table", type(getmetatable("").__index))
end)

H.test("error messages for bad operand types", function()
  H.err(function() return {} < {} end, "compare")
  H.err(function() return {} .. "x" end, "concatenate")
  H.err(function() return #nil end, "length")
  H.err(function() return nil .. "x" end, "concatenate")
  H.err(function() local t = nil; return t.x end, "index")
  H.err(function() local t = nil; t.x = 1 end, "index")
end)

H.needs("meta52")

H.test("__pairs is honoured and plain iteration is unaffected", function()
  -- Since stage 2 (LJ_52META) __pairs works as in Lua 5.2. Tables without
  -- the metamethod keep the raw fast path.
  local t = setmetatable({1, 2}, {__pairs = function() return function() end, nil, nil end})
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  H.eq(0, n)
  local raw = 0
  for _ in pairs(setmetatable({1, 2}, {})) do raw = raw + 1 end
  H.eq(2, raw)
end)

H.needs()
