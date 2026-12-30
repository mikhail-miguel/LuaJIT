-- Regression: a trace must return exactly what the interpreter returns for
-- math.floor() and math.ceil(), including the sign of zero.
--
-- Where it broke (DEBT-054, reported by the MAD fork `aecfd466`): the
-- interpreter and the trace disagreed about -0.0 in two independent ways.
--
--   * `recff_math_round()` (src/lj_ffrecord.c) narrows the FPMATH result to an
--     integer when the folded value passes `lj_num2int_ok()`, and -0.0 passes
--     it. That is right where the VM fast function also narrows (x86, x64 in
--     dual-number mode, arm, ppc, mips: they all return the int tag) and wrong
--     on arm64, whose macro hands back a number: there the interpreter keeps
--     -0.0 and the trace returned 0. The recorder now follows the VM
--     (LJ_FPRND_NARROW in src/lj_arch.h).
--   * `shortcut_conv_num_int()` (src/lj_opt_fold.c) replaced the round trip
--     num(int(x)) of a guarded narrowing with x itself, which is the identity
--     for every integral value except -0.0. So on the narrowing targets the
--     trace computed 1/-0.0 = -inf where the interpreter computed 1/0 = +inf.
--     The shortcut no longer applies to an FPMATH result.
--
-- The first half explains the arm64 failure, the second the arm and the
-- dual-number x86 failures: `1/math.floor(-0.0)` came out as +inf in one path
-- and -inf in the other, and a sum that mixes both gives NaN.
--
-- The case does not pin an absolute value for the sign of zero, because the
-- number model of this fork is the dual one on some targets (ADR-002/021): it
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

H.test("the trace returns what the interpreter returns, per input", function()
  for name, f in pairs(ROUND) do
    for _, x in ipairs(INPUTS) do
      local c, t = cold(f, x), hot(f, x)
      H.ok(c == t and 1 / c == 1 / t,
           ("%s(%s): interpreter %s (1/r = %s), trace %s (1/r = %s)")
           :format(name, tostring(x), tostring(c), tostring(1 / c),
                   tostring(t), tostring(1 / t)))
    end
  end
end)

-- The argument does not come from a constant: the recorder sees the value that
-- happens to arrive and emits a guarded conversion, so every other value
-- leaves the trace and is recorded again. The sum must still be the one the
-- interpreter produces for the same sequence.
H.needs("compiler")  -- nothing to compare in a build without a compiler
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
H.needs()  -- the rest of the file does not need a compiler

if jit then
  if jit_was_on then jit.on() else jit.off() end
end
