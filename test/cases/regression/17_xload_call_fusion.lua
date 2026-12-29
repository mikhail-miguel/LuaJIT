-- Regression: a load fused into the instruction that consumes it must not be
-- moved past a call that writes the same memory (upstream issue #1567).
--
-- Where it broke: the assembler fuses an IR_XLOAD into the operand of the next
-- instruction, so the load happens at the *use*, not where the IR put it. The
-- conflict scan that guards the fusion (noconflict(), src/lj_asm_x86.h) treated
-- IR_CALLS and IR_NEWREF as barriers but not IR_CALLXS, so with three `modf`
-- calls writing through the same pointer the sum added the last value three
-- times: 1797872 instead of 690000. IR_CALLXS is now a barrier as well, and the
-- XLOAD fusion asks for that check (ADR-052).
--
-- The case is the reported program, shortened: it only needs the calls to write
-- through the same buffer at the same buffer contents.

local H = require "harness"

local ffi_ok, ffi = pcall(require, "ffi")
if not ffi_ok then return end

local has_modf = pcall(ffi.cdef, "double modf(double x, double *out);")
if not has_modf then return end
local resolved = pcall(function() return ffi.C.modf end)
if not resolved then
  H.ok(true, "pulado: modf nao resolve em ffi.C neste sistema")
  return
end

H.test("three calls through one output buffer", function()
  local out = ffi.new("double[1]")
  local function read(x)
    ffi.C.modf(x, out)
    return out[0]
  end
  local sum = 0
  for i = 1, 30000 do
    local a, b, c = read(1), read(2), read(20)
    sum = sum + a + b + c
  end
  H.eq(690000, sum, "soma das fracoes lidas do buffer reaproveitado")
end)

-- `modf(x, iptr)` returns the fractional part and writes the integral part
-- through the pointer, so the buffer holds i for i + 0.5. Reading a stale
-- buffer would return an earlier i (or the first one, every time).
H.test("the buffer is re-read after each call, whatever the call writes", function()
  local out = ffi.new("double[1]")
  local seen = {}
  for i = 1, 3000 do
    ffi.C.modf(i + 0.5, out)
    seen[#seen + 1] = out[0]
  end
  H.eq(1, seen[1], "primeira leitura")
  H.eq(3000, seen[#seen], "ultima leitura")
  H.eq(3000, #seen, "uma leitura por chamada")
end)
