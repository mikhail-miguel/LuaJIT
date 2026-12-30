-- Upstream issue #1563, "FFI: JIT returns a stale int32_t after a dynamically
-- indexed byte store in a union".
--
-- After `u.word = 0`, a store to `u.bytes[offset]` and a read of `u.word` must
-- see the store. The alias analysis declared `int` and `u8` non-aliasing (only
-- signedness pairs were allowed to alias), so the load kept the value of the
-- earlier store. Fixed in this tree in src/lj_opt_mem.c (ADR-052): two integer
-- accesses of different width are only dismissed when the allocations are
-- provably different.
--
-- Reported against b82d612, which is our base: it failed here as
-- "FAIL 58 2 65536 0" before the fix.

local ffi = require "ffi"
local bit = require "bit"

if not ffi.abi("le") then
  print("verdict: SKIP  o relato é little-endian; ffi.abi('le') é falso aqui")
  return
end

local u = ffi.new("union { int32_t word; uint8_t bytes[4]; }")

for i = 1, 10000 do
  local offset = bit.band(i, 3)
  u.word = 0
  u.bytes[offset] = 1
  local value = u.word
  local expected = bit.lshift(1, offset * 8)
  if value ~= expected then
    print(string.format("verdict: FAIL  iteracao %d, offset %d: esperado %d, obtido %d",
      i, offset, expected, value))
    os.exit(1)
  end
end

print("verdict: PASS  10000 idas e voltas entre int32 e bytes no mesmo union")
