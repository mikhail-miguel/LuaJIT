-- Upstream issue #1551, "Inconsistent results for x^2 between JIT and VM".
--
-- `pow(x, 2)` and `x * x` differ by one ulp for some x. The interpreter calls
-- pow(); the compiler folded `x ^ 2` into IR_MUL, so a loop that went through a
-- trace returned a different value than the same expression interpreted. Fixed
-- in this tree by dropping the fold (src/lj_opt_fold.c, ADR-052): the trace now
-- calls pow() like the interpreter.
--
-- The probe compares the fourth iteration (already compiled, hotloop=1) with
-- the same expression evaluated with the JIT off, in the same process.

jit.opt.start("hotloop=1")

local X = 123456789
local a
for i = 1, 4 do a = X ^ 2 end     -- the fourth value comes out of a trace

jit.off()
local b = X ^ 2                   -- interpreted

local function hex(v) return string.format("%.13a", v) end

if a == b then
  print("verdict: PASS  " .. hex(a) .. " == " .. hex(b))
else
  print("verdict: FAIL  compiled=" .. hex(a) .. " interpreted=" .. hex(b))
  os.exit(1)
end
