-- Regression: the four VM entry points that make LJ_52META visible (item 12b).
--
-- The port of an architecture to this tree is not done when it compiles: the
-- metamethod surfaces live in the VM, and a port copies the VM of an older tree.
-- Four handlers have to be routed by hand, and all four were missing on s390x
-- until this case existed:
--
--   * BC_LEN (the `#` operator): a table with a metatable must go through
--     lj_meta_len, honour __len and only then fall back to the raw length;
--   * the `pairs` fast function: a table with a metatable must fall back to the
--     C body, which looks __pairs up (lib_base.c);
--   * the `ipairs` fast function: same, for __ipairs;
--   * the `ipairs_aux` iterator: it answers from the array part, so a table with
--     a metatable must fall back to the C body, which resolves every index
--     through __index and stops at the first nil (DEBT-005).
--
-- Measured on s390x before the fix, in the CI run of the port:
-- `#setmetatable({}, {__len = ...})` answered 0, `ipairs` stopped at the first
-- raw hole, and 16 tests of 52_meta.lua were reported as skipped because the
-- binary feature probe (test/run.lua, `f.meta52`) answered false. After the fix
-- the probe answers true, the 16 tests run, and this file pins the same four
-- surfaces one by one so that the next port fails here instead of skipping the
-- other case silently.
--
-- Gated on `meta52` on purpose: a build with LUAJIT_DISABLE_LUA52META does not
-- have the surface and must skip, not fail (00_flags.lua is the case that
-- asserts the flag removes all of it or none).

local H = require "harness"

H.needs("meta52")

--------------------------------------------------------------------------
-- The `#` operator (BC_LEN).
--------------------------------------------------------------------------

H.test("len: __len answers for a table that has one", function()
  local t = setmetatable({1, 2, 3}, {__len = function() return 42 end})
  H.eq(42, #t)
end)

H.test("len: the same answer in a loop and outside it", function()
  local t = setmetatable({}, {__len = function() return 3 end})
  local last
  for _ = 1, 200 do last = #t end
  H.eq(3, last, "hot loop")
  H.eq(3, #t, "cold call")
end)

H.test("len: a table without a metatable keeps the raw length", function()
  local t = {}
  for i = 1, 7 do t[i] = i end
  H.eq(7, #t)
  -- The raw length is what lj_tab_len computes: a hole in the middle does not
  -- have to be pinned here (52_meta.lua does it), the point is that the fast
  -- path still answers without a metatable.
  H.eq(7, #setmetatable({1, 2, 3, 4, 5, 6, 7}, {__index = function() return 0 end}))
end)

H.test("len: an error raised by __len propagates", function()
  local t = setmetatable({}, {__len = function() error("boom") end})
  H.err(function() return #t end, "boom")
end)

--------------------------------------------------------------------------
-- pairs() and ipairs() (the two fast functions).
--------------------------------------------------------------------------

H.test("pairs: __pairs controls the iterator", function()
  local t = setmetatable({real = 1}, {
    __pairs = function(self)
      local k = 0
      return function()
        k = k + 1
        if k <= 2 then return k, k * 100 end
      end, self, nil
    end,
  })
  local acc = {}
  for k, v in pairs(t) do acc[#acc+1] = k .. "=" .. tostring(v) end
  H.eq("1=100 2=200", table.concat(acc, " "))
end)

H.test("pairs: a table without __pairs iterates its raw contents", function()
  local t = setmetatable({a = 1}, {__index = function() return "no" end})
  local count = 0
  for _ in pairs(t) do count = count + 1 end
  H.eq(1, count)
end)

H.test("ipairs: __ipairs controls the iterator", function()
  local t = setmetatable({}, {
    __ipairs = function(self)
      local k = 0
      return function()
        k = k + 1
        if k <= 2 then return k, k * 10 end
      end, self, 0
    end,
  })
  local acc = {}
  for k, v in ipairs(t) do acc[#acc+1] = k .. "=" .. tostring(v) end
  H.eq("1=10 2=20", table.concat(acc, " "))
end)

--------------------------------------------------------------------------
-- ipairs() and __index (the ipairs_aux fast path).
--------------------------------------------------------------------------

H.test("ipairs: __index answers past the array part", function()
  local t = setmetatable({1}, {__index = function(_, k)
    if k <= 3 then return k * 10 end
  end})
  local acc = {}
  for k, v in ipairs(t) do acc[#acc+1] = k .. "=" .. tostring(v) end
  H.eq("1=1 2=20 3=30", table.concat(acc, " "))
end)

H.test("ipairs: __index table answers past the array part", function()
  local t = setmetatable({1}, {__index = {[2] = "two", [3] = "three"}})
  local acc = {}
  for k, v in ipairs(t) do acc[#acc+1] = k .. "=" .. tostring(v) end
  H.eq("1=1 2=two 3=three", table.concat(acc, " "))
end)

H.test("ipairs: the loop stops at the first nil from __index", function()
  local t = setmetatable({1}, {__index = function(_, k)
    if k == 2 then return "two" end
  end})
  local count = 0
  for _ in ipairs(t) do count = count + 1 end
  H.eq(2, count)
end)

H.test("ipairs: __index and __len in the same table", function()
  local t = setmetatable({1}, {
    __index = function(_, k) if k <= 3 then return k end end,
    __len = function() return 5 end,
  })
  local acc = {}
  for k in ipairs(t) do acc[#acc+1] = k end
  H.eq("1 2 3", table.concat(acc, " "), "ipairs follows __index")
  H.eq(5, #t, "__len is still the one of the metatable")
end)

H.needs()
