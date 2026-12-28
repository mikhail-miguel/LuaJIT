-- Regression: a trace must return exactly what the interpreter returns for
-- math.floor() and math.ceil(), including the sign of zero.
--
-- Where it can break: `recff_math_round()` (src/lj_ffrecord.c) narrows the
-- FPMATH result to an integer whenever the folded value passes
-- `lj_num2int_ok()`, and -0.0 passes it. On x86/x64 in dual-number mode, on arm
-- and on ppc the VM's own fast function narrows as well, so the trace agrees
-- with the interpreter there. On arm64 and mips the fast function hands back a
-- *number* (`b ->fff_resn` in vm_<arch>.dasc), so the interpreter keeps -0.0
-- while a trace returned the integer 0: `1/math.floor(-0.0)` changed from -inf
-- to +inf and `math.type()` from "float" to "integer" (DEBT-054, reported by
-- the MAD fork; the fix narrows only where the VM narrows).
--
-- The case does not pin an absolute value for the sign of zero, because the
-- number model of this fork is the dual one on those targets (ADR-002/021): it
-- pins the contract that the JIT must not change the result, which holds on
-- every architecture. The runner executes the file twice (JIT on and off); the
-- comparison here is inside one process, so the file also compares the two
-- paths in the run whose default is "on".

local H = require "harness"

-- Restore the mode the runner chose, so the two runs of the file stay
-- independent and later files see what they expect.
local jit_was_on = jit and jit.status()

local ROUND = {floor = math.floor, ceil = math.ceil}

-- Signs of zero and integral results, on both sides of the int32 range: the
-- narrowing only kicks in for values that fit an int, so the last two inputs
-- check that the un-narrowed path still produces the same number.
local INPUTS = {-0.0, -0.5, 0.0, 0.5, 3.5, -3.5, 1e10, -1e10}

-- 200 iterations: past the default hotloop threshold (56), so the second half
-- runs compiled. `cold` is a different call site, so it has no trace and the
-- interpreter answers.
local function hot(f, x)
  local r
  for i = 1, 200 do r = f(x) end
  return r
end

local function cold(f, x)
  return f(x)
end

for name, f in pairs(ROUND) do
  for _, x in ipairs(INPUTS) do
    local c, t = cold(f, x), hot(f, x)
    H.ok(c == t and 1 / c == 1 / t,
         ("%s(%s): interpreter %s (1/r = %s), trace %s (1/r = %s)")
         :format(name, tostring(x), tostring(c), tostring(1 / c),
                 tostring(t), tostring(1 / t)))
  end
end

-- The argument does not come from a constant: the recorder sees the value that
-- happens to arrive and emits a guarded conversion, so every other value
-- leaves the trace and is recorded again. The sum must still be the one the
-- interpreter produces for the same sequence.
H.test("alternating -0.0 and -0.5 through a table agree with the interpreter", function()
  local vals = {-0.0, -0.5}
  local function run()
    local sum = 0
    for i = 1, 200 do sum = sum + 1 / math.floor(vals[(i % 2) + 1]) end
    return sum
  end
  if jit then jit.off() end
  local c = run()
  if jit then jit.on() end
  local t = run()
  H.ok(1 / c == 1 / t,
       ("interpreter sum %s (1/s = %s), trace sum %s (1/s = %s)")
       :format(tostring(c), tostring(1 / c), tostring(t), tostring(1 / t)))
end)

if jit then
  if jit_was_on then jit.on() else jit.off() end
end
