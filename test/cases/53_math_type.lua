-- math.type, math.tointeger and math.ult (Lua 5.3) for the LuaJIT fork.
--
-- Dual runtime: the file runs unchanged under the Lua 5.4.9 reference used to
-- generate the expectations (lua54 test/run.lua test/cases/53_math_type.lua).
-- The one place where this fork legitimately differs — there is no integer
-- subtype, so whole numbers report "integer" regardless of how they were
-- written (ADR-016) — is pinned separately and only when running on LuaJIT.
--
-- Cases:
--   * math.type answers "integer"/"float" for numbers and nil for anything
--     else, without converting strings;
--   * math.tointeger returns the value only when it has an exact integer
--     representation, and nil otherwise;
--   * math.ult compares as unsigned 64-bit, so negatives sort above positives,
--     and rejects operands without an integer representation.

local H = require "harness"

-- True when the interpreter is this fork (the jit namespace only exists here).
local on_luajit = type(jit) == "table"

H.test("math.type reports integer or float, nil for non-numbers", function()
  H.eq("integer", math.type(3))
  H.eq("integer", math.type(-3))
  H.eq("integer", math.type(0))
  H.eq("float", math.type(3.5))
  H.eq("float", math.type(-0.5))
  H.eq(nil, math.type("10"))   -- unlike math.tointeger, strings are not converted
  H.eq(nil, math.type(nil))
  H.eq(nil, math.type({}))
  H.eq(nil, math.type(true))
end)

H.test("math.tointeger converts what has an exact integer representation", function()
  H.eq(3, math.tointeger(3))
  H.eq(-3, math.tointeger(-3))
  H.eq(4, math.tointeger(4.0))
  H.eq(4, math.tointeger("4"))
  H.eq(nil, math.tointeger(3.5))
  H.eq(nil, math.tointeger("4.5"))
  H.eq(nil, math.tointeger("x"))
  H.eq(nil, math.tointeger(nil))
  H.eq(nil, math.tointeger(1 / 0))
  H.eq(nil, math.tointeger(0 / 0))
end)

H.test("math.tointeger refuses values outside the 64-bit range", function()
  H.eq(nil, math.tointeger(2 ^ 70))
  H.eq(nil, math.tointeger(-2 ^ 70))
  H.eq(2 ^ 53, math.tointeger(2 ^ 53))
end)

H.test("math.ult compares as unsigned 64-bit", function()
  H.eq(true, math.ult(1, 2))
  H.eq(false, math.ult(2, 1))
  H.eq(false, math.ult(1, 1))
  -- Negatives wrap to huge unsigned values, as in the reference.
  H.eq(false, math.ult(-1, 2))
  H.eq(true, math.ult(2, -1))
  H.eq(true, math.ult(-2, -1))
  -- Strings are converted first, like every other integer helper.
  H.eq(true, math.ult("1", 2))
end)

H.test("math.ult rejects operands without an integer representation", function()
  H.err(function() return math.ult(1.5, 2) end, "number has no integer representation")
  H.err(function() return math.ult(1, 2.5) end, "number has no integer representation")
  H.err(function() return math.ult(1 / 0, 2) end, "number has no integer representation")
end)

H.test("declared deviation: whole numbers above 2^53 report integer", function()
  -- The reference says "float" here, because 2^60 is written as a float
  -- literal; this runtime cannot tell the two apart, so it reports the type
  -- that makes 5.3 code work (ADR-016). Pinned so a future change is visible.
  if on_luajit then
    H.eq("integer", math.type(2 ^ 60))
    H.eq("integer", math.type(-(2 ^ 60)))
  else
    H.eq("float", math.type(2 ^ 60))
  end
end)
