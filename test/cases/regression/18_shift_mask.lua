-- Regression: `<<`, `>>` and `~>>` inside a trace must mask the shift count the
-- way the interpreter does (upstream issue #1560).
--
-- Where it broke: the VM masks the count with 31 where the hardware does not
-- (LJ_TARGET_MASKSHIFT is 0 on 32-bit ARM and PPC, and vm_arm.dasc/vm_ppc.dasc
-- emit `and cnt, cnt, #31`); the recorder emitted the IR shift directly from
-- BC_BSHL/BC_BSHR/BC_BSAR, with no BAND, so `x << 32` came out as 0 in a trace
-- and as `x` in the interpreter -- and 63 of the next 63 counts were wrong the
-- same way. `bit.lshift()` was always right, because recff_bit_shift() adds the
-- BAND; that is the contract the operators must follow (ADR-052).
--
-- On x86-64 and arm64 the hardware masks, the BAND is folded away and the case
-- is a no-op check; on arm and ppc it is the difference.

local H = require "harness"

local bit = require "bit"

local X = 0x12345678

-- Counts on both sides of the word size, plus the wrap-around a negative count
-- gets from the mask.
local COUNTS = {0, 1, 7, 31, 32, 33, 63, 64, -1}

local function hot(op, n)
  local r
  for i = 1, 200 do r = op(X, n) end   -- past hotloop: the trace is used
  return r
end

local OPS = {
  ["<<"]  = function(x, n) return x << n end,
  [">>"]  = function(x, n) return x >> n end,
  ["~>>"] = function(x, n) return x ~>> n end,
}

local WANT = {
  ["<<"]  = bit.lshift,
  [">>"]  = bit.rshift,
  ["~>>"] = bit.arshift,
}

H.test("the compiled operators agree with bit.*", function()
  for name, op in pairs(OPS) do
    local want = WANT[name]
    for _, n in ipairs(COUNTS) do
      local got = hot(op, n)
      H.eq(want(X, n), got, ("x %s %d"):format(name, n))
    end
  end
end)

-- The constant count goes through the folder instead of the operand path; it
-- has to end in the same place.
H.test("a constant count of 32 and more is masked too", function()
  local function f()
    local r
    for i = 1, 200 do r = X << 32 end
    return r
  end
  H.eq(bit.lshift(X, 32), f(), "x << 32 com contagem constante")
end)
