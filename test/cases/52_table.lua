-- Lua 5.2 compatibility: table.pack / table.unpack.

local H = require "harness"

H.needs("table_pack")

H.test("52: table.pack keeps values and the count", function()
  local t = table.pack(1, 2, 3)
  H.eq("table", type(t))
  H.eq(3, t.n)
  H.eq(1, t[1])
  H.eq(3, t[3])
  H.eq(3, #t)
end)

H.test("52: table.pack counts nils in between and at the end", function()
  local t = table.pack(1, nil, 3, nil)
  H.eq(4, t.n, "n must count arguments, holes included")
  H.eq(1, t[1])
  H.eq(nil, t[2])
  H.eq(3, t[3])
  H.eq(nil, t[4])
  H.eq(0, table.pack().n)
end)

H.test("52: table.pack interoperates with table.unpack", function()
  local args = table.pack(table.unpack({10, 20, 30}))
  H.eq(3, args.n)
  H.eq("10,20,30", table.concat(args, ","))
end)

H.test("52: table.unpack is the 5.1 unpack", function()
  H.eq(unpack, table.unpack)
  H.eq(1, table.unpack({1, 2}, 1, 1))
  H.eq(3, select("#", table.unpack({1, 2, 3})))
  H.eq(2, select("#", table.unpack({1, 2, 3}, 2, 3)))
  H.eq(0, select("#", table.unpack({}, 1, 0)))
end)

-- BEHAVIOUR-PIN(5.2): table.unpack reads raw values only, like the 5.1
-- unpack it aliases. Lua 5.3 goes through __index. Tracked as
-- LUA52-TABLE-UNPACK-INDEX in docs/compat/01-inventory.md: honouring the
-- metamethod would move the hottest loop of unpack off the raw table lookup
-- and out of the trace compiler, which is not a trade this fork makes.
H.test("52: table.unpack reads raw values (documented deviation)", function()
  local t = setmetatable({}, {__index = function(_, i) return i * 10 end})
  H.eq(nil, (table.unpack(t, 1, 1)))
end)

H.needs()

H.test("52: unpack of huge ranges does not crash", function()
  -- Lua 5.2 errors with "too many results"; LuaJIT must at least stay sane.
  local ok = pcall(table.unpack, {}, 1, 1e7)
  H.eq("boolean", type(ok))
end)
