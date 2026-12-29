-- Upstream issue #1561, "TOBIT narrowing skips constants outside the int32
-- range since f80b349".
--
-- Since f80b349 (#1411) a constant is narrowed in TOBIT mode only if it fits an
-- int32, so `bit.tobit(a + 0xd76aa478)` loses the integer ADD path: the trace
-- carries a num ADD and a TOBIT instead. That is a **performance** report, not
-- a wrong result, so this probe has no pass/fail verdict: it prints the two
-- timings and the verdict SKIP. The oracle that would turn it into a gate is
-- the shape of the IR, and the command to look at it is in README.md.
--
-- Reference numbers from the issue (ARM64 macOS, 1e7 iterations): 0.01 s for
-- the small constant against 0.06 s for the big one after f80b349, where both
-- were 0.01 s before.

local tobit, band = bit.tobit, bit.band
local t = {}
for i = 1, 16 do t[i] = i end

local function small(n)
  local a = 0
  for i = 1, n do a = tobit(a + t[band(i, 15) + 1] + 0x576aa478) end
  return a
end

local function big(n)
  local a = 0
  for i = 1, n do a = tobit(a + t[band(i, 15) + 1] + 0xd76aa478) end
  return a
end

small(1000); big(1000)   -- warm up before measuring

local function time(f)
  local c = os.clock()
  local r = f(1e6)
  return os.clock() - c, r
end

local ts, rs = time(small)
local tb, rb = time(big)

print(string.format("  0x576aa478 (cabe em int32): %.3f s, resultado %d", ts, rs))
print(string.format("  0xd76aa478 (fora de int32): %.3f s, resultado %d", tb, rb))
print(string.format("verdict: SKIP  sem oráculo de reprovação; razão big/small = %.1fx",
  tb / (ts > 0 and ts or 1e-9)))
