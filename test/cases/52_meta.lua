-- Lua 5.2 compatibility: metatable semantics for tables (stage 2).
--
-- LJ_52META makes __len and __pairs/__ipairs visible for tables. This is the
-- one place where a Lua 5.1 program can observe a difference: only if it
-- attaches such a metamethod to a table and relied on it being ignored.
-- Tables without those metamethods keep the fast paths, which the benchmarks
-- in test/tools/bench.lua verify.

local H = require "harness"

H.needs("meta52")

-- ------------------------------------------------------------------ __len

H.needs({"meta52", "rawlen"})

H.test("52: __len is honoured for tables", function()
  local t = setmetatable({1, 2, 3}, {__len = function() return 42 end})
  H.eq(42, #t)
  H.eq(3, rawlen(t), "rawlen must stay raw")
end)

H.needs("meta52")

H.test("52: __len receives the object as argument", function()
  local seen
  local t = setmetatable({}, {__len = function(self) seen = self return 1 end})
  H.eq(1, #t)
  H.eq(t, seen)
end)

H.test("52: __len returning a table value", function()
  local t = setmetatable({}, {__len = function() return "abc" end})
  H.eq("abc", #t, "any value is returned unmodified")
end)

H.test("52: tables without __len keep the raw length", function()
  H.eq(3, #{1, 2, 3})
  H.eq(3, #setmetatable({1, 2, 3}, {}))
  H.eq(0, #{})
  local withindex = setmetatable({1, 2}, {__index = function() return 1 end})
  H.eq(2, #withindex, "__index alone must not affect #")
end)

H.test("52: cdata length is untouched by table __len support", function()
  -- BEHAVIOUR-PIN(pre-existing): # on cdata errors in this snapshot, for both
  -- fixed arrays and VLAs, even though upstream LuaJIT supports it for VLAs.
  -- Tracked as PENDING-CDATA-LEN in docs/compat/05-pending.md. What matters
  -- here is that enabling table __len did not make it worse.
  local ffi = require "ffi"
  local vla = ffi.new("int[?]", 4)
  H.err(function() return #vla end)
  H.eq(16, ffi.sizeof(ffi.new("int[4]")))
  H.eq(4, ffi.sizeof(vla) / ffi.sizeof("int"))
end)

H.needs("rawlen")

H.test("52: string length is never affected by metamethods", function()
  H.eq(3, #"abc")
  H.eq(3, ("abc"):len())
  H.eq(3, rawlen("abc"))
end)

H.needs("meta52")

H.test("52: __len errors propagate", function()
  local t = setmetatable({}, {__len = function() error("boom") end})
  H.err(function() return #t end, "boom")
end)

H.test("52: __len works inside a hot loop (JIT and interpreter)", function()
  local t = setmetatable({}, {__len = function() return 3 end})
  local sum = 0
  for i = 1, 2000 do sum = sum + #t end
  H.eq(6000, sum)
end)

-- -------------------------------------------------------- __pairs/__ipairs

H.test("52: __pairs controls pairs()", function()
  local t = setmetatable({10, 20}, {
    __pairs = function(self)
      local i = 0
      return function() i = i + 1 if i <= 2 then return "k" .. i, i * 100 end end
    end,
  })
  local keys, vals = {}, {}
  for k, v in pairs(t) do keys[#keys+1] = k vals[#vals+1] = v end
  H.eq("k1k2", table.concat(keys))
  H.eq("100200", table.concat(vals))
end)

H.test("52: __pairs can return any three values", function()
  local t = setmetatable({}, {__pairs = function(s) return function(s2, k) return nil end, s, "start" end})
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  H.eq(0, n)
end)

H.test("52: __ipairs controls ipairs()", function()
  local t = setmetatable({}, {
    __ipairs = function(self)
      local i = 0
      return function() i = i + 1 if i <= 3 then return i, i * 10 end end
    end,
  })
  local acc = {}
  for i, v in ipairs(t) do acc[#acc+1] = i .. "=" .. v end
  H.eq("1=10,2=20,3=30", table.concat(acc, ","))
end)

H.test("52: tables without __pairs iterate raw", function()
  local t = setmetatable({1, 2, 3}, {})
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  H.eq(3, n)
  local m = 0
  for _ in ipairs(setmetatable({1, 2}, {})) do m = m + 1 end
  H.eq(2, m)
end)

H.test("52: __pairs does not affect next()", function()
  local t = setmetatable({1, 2}, {__pairs = function() return function() end, nil, nil end})
  H.eq(1, (next(t)))
  H.eq(1, t[1])
end)

H.test("52: pairs on non-tables still errors", function()
  H.err(function() for _ in pairs(1) do end end)
  H.err(function() for _ in pairs(nil) do end end)
end)

H.test("52: __pairs in a hot loop stays correct", function()
  local t = setmetatable({}, {__pairs = function() return function() return nil end end})
  local calls = 0
  for i = 1, 500 do
    for _ in pairs(t) do calls = calls + 1 end
  end
  H.eq(0, calls)
end)
