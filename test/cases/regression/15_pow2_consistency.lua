-- Regression: `x ^ 2` in a trace must give the same bits as `x ^ 2` in the
-- interpreter (upstream issue #1551).
--
-- Where it broke: the folder turned `x ^ 2` into IR_MUL (src/lj_opt_fold.c,
-- simplify_numpow_k), and `x * x` differs from `pow(x, 2)` by one ulp for some
-- x -- 123456789 is the one the report used. The interpreter always called
-- pow(), so a loop that crossed the hot-loop threshold returned a value the
-- same expression returned at a cold call site. The fold is gone (ADR-052);
-- `x ^ 0` and `x ^ 1` stay, because those are exact.
--
-- The case compares the two paths bit for bit, on both sides of the point where
-- the trace is formed, and does not depend on the number model: it only
-- requires that the JIT not change the result.

local H = require "harness"

if not jit then return end

-- pow(2, x) and x*x disagree for these; each one is checked as a literal
-- because the trace only exists for the call site it was recorded at.
local INPUTS = {123456789, 3, 7, 1e8 + 1, -123456789, 2^26 + 1}

local function hot(x)
  local r
  for i = 1, 200 do r = x ^ 2 end    -- past hotloop (56): compiled
  return r
end

local function cold(x)
  return x ^ 2                       -- its own call site: interpreted
end

H.needs("compiler")  -- nothing to compare in a build without a compiler
H.test("the trace returns the same bits as the interpreter", function()
  local was_on = jit.status()
  jit.on()
  for _, x in ipairs(INPUTS) do
    local t, c = hot(x), cold(x)
    H.ok(t == c, ("x^2 with x = %s: trace %s, interpreter %s")
         :format(tostring(x), string.format("%.17g", t), string.format("%.17g", c)))
  end
  if not was_on then jit.off() end
end)
H.needs()  -- the rest of the file does not need a compiler

-- The same expression with the JIT off entirely, in case the trace above was
-- not formed at all (an architecture may refuse to compile it).
H.test("with the JIT off the answer is the same", function()
  local was_on = jit.status()
  jit.off()
  local off = {}
  for i, x in ipairs(INPUTS) do off[i] = x ^ 2 end
  if was_on then jit.on() end
  for i, x in ipairs(INPUTS) do
    H.ok(off[i] == cold(x), ("JIT off, x = %s: %s vs %s")
         :format(tostring(x), string.format("%.17g", off[i]),
                 string.format("%.17g", cold(x))))
  end
end)
