-- Upstream issue #1560, "Shift operators don't mask the shift count in compiled
-- code on ARM and PPC".
--
-- `x << n` with n >= 32 must mask the count with 31, as `bit.lshift()` does and
-- as the interpreter does. On 32-bit ARM and PPC the compiled path went through
-- recbit() without the BAND that recff_bit_shift() adds, so it shifted the
-- value out. The probe compares each operator with its `bit` counterpart:
-- they must agree on every architecture.
--
-- x86-64, x86 and arm64 passed upstream, so a PASS here on those targets is the
-- expected result; the probe exists to be run where the defect was reported and
-- to keep the contract written down.

-- O contrato é do código compilado: sem compilador, pulo declarado (s390x).
if not jit.status() then
  print("verdict: SKIP  JIT desligado nesta construção (alvo sem JIT ou -joff)")
  return
end

jit.opt.start("hotloop=1")

local bit = require "bit"

local X = 0x12345678
local bad = {}

local function check(name, got, want)
  if got ~= want then
    bad[#bad + 1] = string.format("%s: got %s, expected %s",
      name, bit.tohex(got), bit.tohex(want))
  end
end

for n = 31, 33 do
  local a, b, c
  for i = 1, 4 do
    a = X << n
    b = X >> n
    c = X ~>> n
  end
  check("x << " .. n, a, bit.lshift(X, n))
  check("x >> " .. n, b, bit.rshift(X, n))
  check("x ~>> " .. n, c, bit.arshift(X, n))
end

if #bad == 0 then
  print("verdict: PASS  compiled shifts agree with bit.* for counts 31..33")
else
  print("verdict: FAIL  " .. table.concat(bad, "; "))
  os.exit(1)
end
