-- Floor division ("//", Lua 5.3) for the LuaJIT compatibility fork.
--
-- Dual runtime: every expectation here must hold both in this fork and in the
-- Lua 5.4.9 reference used to generate them (`lua54 test/run.lua <file>`). The
-- semantics implemented are the float ones of the reference, which is what a
-- runtime without an integer subtype can reproduce (docs/compat/04-decisions.md
-- ADR-002, ADR-016).
--
-- Cases:
--   * quotient floors towards minus infinity for every sign combination;
--   * the operator mixes with the other arithmetic operators and keeps the
--     precedence of `*`, `/` and `%`;
--   * numeric strings coerce, like every other arithmetic operator;
--   * tables with __idiv go through the metamethod, other non-numbers raise
--     the arithmetic error;
--   * constant folding at compile time agrees with the runtime result.

local H = require "harness"

H.test("floor division floors towards minus infinity", function()
  H.eq(3, 7 // 2)
  H.eq(-4, -7 // 2)
  H.eq(-4, 7 // -2)
  H.eq(3, -7 // -2)
  H.eq(4, 8 // 2)
  H.eq(0, 1 // 2)
  H.eq(-1, -1 // 2)
  local a, b = 7, 2
  H.eq(3, a // 2, "VN: variable // numeric constant")
  H.eq(3, 7 // b, "NV: numeric constant // variable")
  H.eq(3, a // b, "VV: variable // variable")
  H.eq(-4, -a // 2, "VN: negative variable // numeric constant")
end)

H.test("floor division of non-integral values", function()
  H.eq(3, 7.5 // 2)
  H.eq(-4, -7.5 // 2)
  H.eq(5, 2.5 // 0.5)
  H.eq(0, 0.5 // 2)
end)

H.test("floor division by zero follows the float rules", function()
  -- The reference raises only for integers; with floats it produces inf or
  -- NaN, which is the only form reachable here (no integer subtype).
  H.eq(1 / 0, 1 // 0.0)
  H.ok(0.0 / 0.0 ~= 0.0 / 0.0, "0.0 // 0.0 is NaN")
  H.ok((0.0 // 0.0) ~= (0.0 // 0.0), "result of 0.0 // 0.0 is NaN")
end)

H.test("floor division coerces numeric strings", function()
  H.eq(3, "7" // 2)
  H.eq(3, 7 // "2")
  H.eq(3, "7" // "2")
end)

H.test("floor division mixes with the other arithmetic operators", function()
  H.eq(4, 2 + 6 // 3)
  H.eq(3, 6 // 3 + 1)
  H.eq(1, 2 * 3 // 4)
  H.eq(-8, -7 // 2 * 2)
  H.eq(3, 100 // 10 // 3)      -- left associative
  H.eq(99, 100 // (10 // 3) * 3)  -- parentheses win
  H.eq(2, 2 ^ 3 // 3)          -- ^ binds tighter than //
end)

H.test("floor division has the precedence of mul, div and mod", function()
  H.eq(1, 2 + 3 // 3 - 2)      -- (2 + (3 // 3)) - 2
  H.eq(6, 2 * 3 // 1)          -- (2 * 3) // 1
  H.eq(1, 7 % 3 // 1)          -- (7 % 3) // 1
end)

H.test("floor division calls __idiv when an operand is not a number", function()
  local mt = {__idiv = function(a, b)
    local right = type(b) == "table" and b.v or b
    return "idiv:" .. a.v .. "/" .. right
  end}
  local a, b = setmetatable({v = 7}, mt), setmetatable({v = 2}, mt)
  H.eq("idiv:7/2", a // b)
  -- Only one side needs the metamethod.
  local one = setmetatable({v = 9}, mt)
  H.eq("idiv:9/3", one // 3)
end)

H.test("floor division on a non-number without metamethod raises", function()
  H.err(function() return {} // 1 end, "attempt to perform arithmetic on a table value")
  H.err(function() return 1 // {} end, "attempt to perform arithmetic on a table value")
  H.err(function() return nil // 1 end, "attempt to perform arithmetic on a nil value")
  -- The wording for the string case differs between engines ("attempt to
  -- perform arithmetic on a string value" here, "attempt to idiv ..." in the
  -- reference), so only the fact that it raises is pinned.
  H.err(function() return "x" // 1 end)
end)

H.test("unary minus and floor division", function()
  local x = 7
  H.eq(-4, -x // 2)            -- -(x) // 2 == floor(-7/2)
  H.eq(-4, (-x) // 2)
  H.eq(-4, -(x // 2) - 1)      -- (-3) - 1
end)

H.test("constant folding agrees with the runtime result", function()
  -- Compile-time folding takes a separate path (foldarith in the parser), so
  -- the two are compared explicitly.
  local function runtime(a, b) return a // b end
  H.eq(runtime(9, 2), 9 // 2)
  H.eq(runtime(-9, 2), -9 // 2)
  H.eq(runtime(9, -2), 9 // -2)
  H.eq(runtime(1e300, 1e299), 1e300 // 1e299)
end)

H.test("floor division keeps working inside loops and calls", function()
  local sum = 0
  for i = 1, 10 do sum = sum + i // 3 end
  H.eq(15, sum)                -- 0,0,1,1,1,2,2,2,3,3
  local function half(x) return x // 2 end
  H.eq(5, half(11))
  H.eq(-6, half(-11))
end)
