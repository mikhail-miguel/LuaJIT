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

H.test("52: table.unpack ranges and plain tables", function()
  -- table.unpack is a function of its own since DEBT-028; the 5.1 unpack is
  -- still there under its old name (ADR-012) and reads the array part raw.
  H.ok(unpack ~= table.unpack, "table.unpack is not the 5.1 unpack any more")
  H.eq(1, table.unpack({1, 2}, 1, 1))
  H.eq(3, select("#", table.unpack({1, 2, 3})))
  H.eq(2, select("#", table.unpack({1, 2, 3}, 2, 3)))
  H.eq(0, select("#", table.unpack({}, 1, 0)))
  H.eq("2,3", table.concat({table.unpack({1, 2, 3}, 2, 3)}, ","))
  H.eq("2,3", table.concat({unpack({1, 2, 3}, 2, 3)}, ","))
end)

-- BEHAVIOUR-PIN: Lua 5.2.4 uses lua_rawgeti. DEBT-028 follows Lua 5.3, which implements table.unpack on top of lua_geti, so a
-- hole or an index past the array part asks __index before giving up.
-- Measured on lua5.3.6:
--   table.unpack(setmetatable({1,2,3}, {__index=function(_,k) return 100+k end}), 1, 5)
--   -> 1  2  3  104  105
H.test("52: table.unpack honours __index", function()
  local t = setmetatable({1, 2, 3}, {__index = function(_, i) return 100 + i end})
  H.eq("1,2,3,104,105", table.concat({table.unpack(t, 1, 5)}, ","))
  H.eq(5, select("#", table.unpack(t, 1, 5)))
  -- __index as a table, and a hole in the middle of the range.
  local base = {[7] = "seven"}
  H.eq("nil,seven,nil",
    table.concat({(function(...)
      local out = {}
      for i = 1, select("#", ...) do out[i] = tostring((select(i, ...))) end
      return unpack(out)
    end)(table.unpack(setmetatable({}, {__index = base}), 6, 8))}, ","))
  local hole = setmetatable({1}, {
    __index = function(_, k) if k == 3 then return 33 end end,
  })
  H.eq(4, select("#", table.unpack(hole, 1, 4)))
  H.eq(33, select(3, table.unpack(hole, 1, 4)))
  H.eq(nil, select(2, table.unpack(hole, 1, 4)))
end)

H.test("52: table.unpack propagates an error raised by __index", function()
  local t = setmetatable({}, {__index = function() error("boom") end})
  local ok, err = pcall(table.unpack, t, 1, 1)
  H.eq(false, ok)
  H.ok(tostring(err):find("boom", 1, true) ~= nil, "the __index error surfaces")
end)

-- BEHAVIOUR-PIN(5.2): the 5.1 unpack keeps reading raw values, and it is the
-- only form that does — table.unpack never falls back to it.
H.test("52: the 5.1 unpack still reads raw values", function()
  local t = setmetatable({}, {__index = function(_, i) return i * 10 end})
  H.eq(nil, (unpack(t, 1, 1)))
  H.eq(10, (table.unpack(t, 1, 1)))
end)

-- BEHAVIOUR-PIN(5.2): two deviations that DEBT-028 does not close, kept
-- explicit so that changing either one is a decision and not an accident.
--   * the default last index is the raw length (#t), not __len: the reference
--     computes it with luaL_len, so it stops at 1 for the table below;
--   * the first argument has to be a table, like the 5.1 unpack; the reference
--     accepts any value with a length and an __index.
H.test("52: table.unpack length and argument deviations are pinned", function()
  local t = setmetatable({1, 2, 3}, {__len = function() return 1 end})
  H.eq(3, select("#", table.unpack(t)), "default end stays the raw length")
  local ok = pcall(table.unpack, 3)
  H.eq(false, ok, "a non-table argument is refused")
end)

H.needs()

H.test("52: unpack of huge ranges does not crash", function()
  -- Lua 5.2 errors with "too many results"; LuaJIT must at least stay sane.
  local ok = pcall(table.unpack, {}, 1, 1e7)
  H.eq("boolean", type(ok))
end)
