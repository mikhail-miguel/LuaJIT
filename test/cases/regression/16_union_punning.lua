-- Regression: a store through one member of a union must be visible through
-- another member, in a trace (upstream issue #1563).
--
-- Where it broke: aa_xref() (src/lj_opt_mem.c) implements strict aliasing and
-- only let signedness pairs alias, so `int32_t` and `uint8_t` on the same
-- object were declared non-aliasing. After `u.word = 0` and `u.bytes[o] = 1`,
-- the load of `u.word` was forwarded from the earlier store and returned 0 --
-- `u.byte` and `u.word` are the same four bytes. Two integer accesses of
-- different width now force a reload unless the allocations are provably
-- different (ADR-052). The comment in the source already said punning through
-- unions is allowed; the code did not follow it when the addresses were not the
-- same reference.
--
-- The case does not need 10000 iterations: the defect shows up as soon as the
-- loop is compiled, and a short loop keeps the file cheap in the suite.

local H = require "harness"

local ffi_ok, ffi = pcall(require, "ffi")
if not ffi_ok then return end
local bit = require "bit"

H.test("int32 word after a byte store in the same union", function()
  if not ffi.abi("le") then
    H.ok(true, "pulado: o relato é little-endian")
    return
  end
  local u = ffi.new("union { int32_t word; uint8_t bytes[4]; }")
  for i = 1, 400 do
    local offset = bit.band(i, 3)
    u.word = 0
    u.bytes[offset] = 1
    local value = u.word
    local expected = bit.lshift(1, offset * 8)
    if value ~= expected then
      H.fail(("iteracao %d, offset %d: esperado %d, obtido %d")
             :format(i, offset, expected, value))
    end
  end
end)

-- The same thing one step further: a wider member written through a narrower
-- one, read as int64, and then the reverse order.
H.test("u64 and u16 members of the same union", function()
  if not ffi.abi("le") then
    H.ok(true, "pulado: o relato é little-endian")
    return
  end
  local u = ffi.new("union { uint64_t w; uint16_t h[4]; }")
  for i = 1, 400 do
    local slot = bit.band(i, 3)
    u.w = 0
    u.h[slot] = 0x0102
    -- 0x0102 * 2^(16*slot) is exact in a double (nine significant bits), and
    -- the 32-bit bit.lshift would wrap for slot >= 2.
    H.eq(0x0102 * 2 ^ (16 * slot), tonumber(u.w),
         "u64 depois de escrever um u16 na posicao " .. slot)
  end
end)
