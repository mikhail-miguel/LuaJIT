-- Upstream issue #1567, "x64: Incorrect results when XLOAD fusion crosses FFI
-- calls writing to the same output buffer".
--
-- Three calls to `modf` write through the same pointer; the assembler fused the
-- load of `out[0]` into the `addsd` that consumes it, moving the load past the
-- following calls, so the sum added the last value three times. Fixed in this
-- tree in src/lj_asm_x86.h (ADR-052): a call between a load and its use breaks
-- the fusion, and that covers IR_CALLXS as well as IR_CALLS.
--
-- `ffi.C.modf` resolves the symbol from the process (libm on Linux/BSD, libSystem
-- on macOS, msvcrt/ucrt on Windows), so the probe runs everywhere FFI exists.

local ok, ffi = pcall(require, "ffi")
if not ok then
  print("verdict: SKIP  sem a biblioteca ffi nesta construção")
  return
end

ffi.cdef[[double modf(double x, double *out);]]

if not pcall(function() return ffi.C.modf end) then
  print("verdict: SKIP  modf nao resolve em ffi.C neste sistema")
  return
end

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

if sum == 690000 then
  print("verdict: PASS  soma 690000, o buffer foi relido depois de cada chamada")
else
  print(string.format("verdict: FAIL  soma %.0f, esperado 690000", sum))
  os.exit(1)
end
