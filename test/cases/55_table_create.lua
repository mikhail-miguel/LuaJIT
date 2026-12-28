-- Lua 5.5 table.create (ADR-028).
--
-- Every expectation below was measured on the Lua 5.5.1 reference built from
-- the v5.5.1 tag of the github.com/lua/lua mirror; the contract probe is
-- test/tools/refprobe/table_create.lua and both sides print byte-identical
-- output (docs/audit/7-evidence.md, section 5.2).
--
-- Contract of this file:
--   * table.create(n [, m]) returns one value: an empty table preallocated for
--     n array slots and m hash slots. Nothing is filled, so # is 0.
--   * n has to have an integer representation and to be within [0, 2^31-1]:
--     "number has no integer representation" and "out of range" as in the
--     reference, including for a negative n (the reference checks the unsigned
--     value) and for a numeric string.
--
-- The callee name in the argument-error messages is matched as [^']* on
-- purpose: a fast function called from a Lua frame reports '?' instead of its
-- name in this tree, a pre-existing divergence that affects every builtin and
-- is registered as DEBT-052. Called directly, the fork prints 'create' with
-- the reference text (measured, docs/audit/7-evidence.md, section 5.2).

local H = require "harness"

local create = table.create

H.test("5.5: table.create is a function in the table library", function()
  H.eq("function", type(create))
  H.eq("function", type(table.create))
end)

H.test("5.5: table.create returns an empty table", function()
  local t = create(3)
  H.eq("table", type(t))
  H.eq(0, #t)
  H.eq(nil, next(t))
  -- Exactly one result.
  H.eq(1, select("#", create(1)))
  H.eq(1, select("#", create(1, 2, 3)))
  -- The table is a fresh, mutable, ordinary table.
  t[1], t[2] = "a", "b"
  H.eq(2, #t)
  H.eq("ab", t[1] .. t[2])
  H.neq(t, create(3))
end)

H.test("5.5: table.create accepts 0 and a missing second argument", function()
  H.eq(0, #create(0))
  H.eq(0, #create(0, 0))
  H.eq(0, #create(1, nil))
  H.eq(0, next(create(1, nil)) == nil and 0 or 1)
end)

H.test("5.5: table.create preallocates the array part", function()
  -- The array part is really allocated: a table created with room for 100000
  -- slots costs memory even though it is empty. The threshold is loose on
  -- purpose (the reference uses 16 bytes per slot, this fork 8).
  collectgarbage("collect")
  local before = collectgarbage("count")
  local big = create(100000)
  local grown = collectgarbage("count") - before
  H.ok(grown > 100, "expected the array part to be allocated, grew " ..
    tostring(grown) .. " KB")
  H.eq(0, #big)
  big = nil
  collectgarbage("collect")
end)

H.test("5.5: table.create coerces numeric strings", function()
  H.eq(0, #create("3"))
  H.eq(0, #create("3", "2"))
  H.eq(0, #create(" 7 "))
  H.eq(0, #create("0x10"))
end)

H.test("5.5: table.create rejects non-numbers", function()
  H.err(function() return create() end,
    "bad argument #1 to '[^']*' %(number expected, got no value%)")
  H.err(function() return create(nil) end,
    "bad argument #1 to '[^']*' %(number expected, got nil%)")
  H.err(function() return create(true) end,
    "bad argument #1 to '[^']*' %(number expected, got boolean%)")
  H.err(function() return create("x") end,
    "bad argument #1 to '[^']*' %(number expected, got string%)")
  H.err(function() return create({}) end,
    "bad argument #1 to '[^']*' %(number expected, got table%)")
  H.err(function() return create(1, "x") end,
    "bad argument #2 to '[^']*' %(number expected, got string%)")
  H.err(function() return create(1, false) end,
    "bad argument #2 to '[^']*' %(number expected, got boolean%)")
end)

H.test("5.5: table.create integer-representation errors", function()
  H.err(function() return create(2.5) end,
    "bad argument #1 to '[^']*' %(number has no integer representation%)")
  H.err(function() return create("2.5") end,
    "bad argument #1 to '[^']*' %(number has no integer representation%)")
  H.err(function() return create(1, 2.5) end,
    "bad argument #2 to '[^']*' %(number has no integer representation%)")
  -- NaN and the infinities have no integer representation either.
  H.err(function() return create(math.huge) end, "no integer representation")
  H.err(function() return create(-math.huge) end, "no integer representation")
  H.err(function() return create(0 / 0) end, "no integer representation")
end)

H.test("5.5: table.create range errors, negative values included", function()
  H.err(function() return create(-1) end,
    "bad argument #1 to '[^']*' %(out of range%)")
  H.err(function() return create(-1.0) end,
    "bad argument #1 to '[^']*' %(out of range%)")
  H.err(function() return create(1, -1) end,
    "bad argument #2 to '[^']*' %(out of range%)")
  -- The reference checks the value cast to unsigned against INT_MAX, so the
  -- ceiling is 2^31-1 and not the integer space of 5.5.
  H.err(function() return create(2 ^ 31) end,
    "bad argument #1 to '[^']*' %(out of range%)")
  H.err(function() return create(1e10) end,
    "bad argument #1 to '[^']*' %(out of range%)")
  H.err(function() return create(1, 2 ^ 31) end,
    "bad argument #2 to '[^']*' %(out of range%)")
end)

H.test("5.5: table.create in a loop and under the JIT", function()
  local total = 0
  for i = 1, 1000 do
    local t = create(i)
    if type(t) == "table" and #t == 0 then total = total + 1 end
  end
  H.eq(1000, total)
end)
