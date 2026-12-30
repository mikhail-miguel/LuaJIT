-- ABI: what crosses the FFI boundary is what the calling convention says.
--
-- The suite runs this case in every architecture it is built for, so the
-- architecture that gets it green is the architecture whose ABI was actually
-- checked. It is the suite half of the RISC-V 64 port's proof; the half that
-- needs structs by value and a C compiler is test/tools/ffi/ (`make ffiabi`,
-- docs/compat/09-riscv64-port.md §5), because LuaJIT cannot cast a Lua function
-- to a C function pointer whose prototype carries a struct by value.
--
-- What it covers, and why each one is a place where an architecture gets the
-- convention wrong:
--
--   * integer arguments past the register file -- read from the stack. This
--     one is the loongarch64 regression test of DEBT-071: the VM's
--     ->vm_ffi_call copied eight times too many bytes of stack arguments, over
--     the CCState/r23/ra words it had just saved, and the process died with
--     signal 11 before the first test ran;
--   * integers and doubles *interleaved* -- an ABI with separate integer and
--     floating-point register files (riscv64, arm64) counts the two
--     independently, and that is where index arithmetic goes wrong;
--   * doubles past the floating-point register file;
--   * narrow integer arguments and results -- sign and zero extension;
--   * a struct returned by value (libc's div), both members;
--   * variadic calls -- the default argument promotions and the varargs area,
--     which is a different code path from the fixed arguments.
--
-- The first block goes through a Lua callback cast to a C function pointer, so
-- one call exercises both halves of the convention: the argument setup in
-- lj_ccall and the argument reading in lj_ccallback. That block is gated on the
-- build having a callback trampoline; the blocks below it call C through the
-- library (struct by value, variadic) and run everywhere. s390x is the
-- architecture where the two halves differ in what exists: it has the call
-- direction and no callback direction (DEBT-065).
--
-- Note on variadic calls: the FFI infers the type of a vararg from the Lua
-- value, and a Lua number becomes a *double* (lj_ccall_ctid_vararg). Passing an
-- integer to `%d` therefore requires an explicitly typed value --
-- ffi.cast("int", n) -- which is what the cases below do. Without the cast the
-- C side reads the low half of a double, and that is the FFI's documented
-- behaviour, not a defect.

local H = require "harness"

local ffi_ok, ffi = pcall(require, "ffi")
if not ffi_ok then return end

local ok_cdef = pcall(ffi.cdef, [[
  typedef struct { int quot, rem; } abi_div_t;
  abi_div_t div(int, int);
  int snprintf(char *str, size_t size, const char *format, ...);
  int _snprintf(char *str, size_t size, const char *format, ...);
]])
if not ok_cdef then return end

--------------------------------------------------------------------------
-- Integer arguments: registers first, then the stack.
--
-- From here to the "narrow integers" block the argument arrives through a Lua
-- callback cast to a C function pointer, so these tests need the callback
-- trampoline. An architecture without one (s390x, DEBT-065) skips them with the
-- reason instead of failing; the C-call half below -- a struct returned by
-- value, variadic calls, a fixed-argument call with mixed types -- does not use
-- a callback and keeps running there.
--------------------------------------------------------------------------

H.needs("ffi_callbacks")

H.test("ten integer arguments arrive in the declared order", function()
  local f = ffi.cast("int (*)(int,int,int,int,int,int,int,int,int,int)",
    function(a, b, c, d, e, f_, g, h, i, j)
      return a + 2*b + 3*c + 4*d + 5*e + 6*f_ + 7*g + 8*h + 9*i + 10*j
    end)
  -- 1..10 weighted by position: a permutation changes the sum, and so does a
  -- lost stack argument (it would read as 0 or as its neighbour).
  H.eq(385, f(1, 2, 3, 4, 5, 6, 7, 8, 9, 10), "soma ponderada pela posicao")
end)

H.test("ten integer arguments, all negative", function()
  local f = ffi.cast("int64_t (*)(int64_t,int64_t,int64_t,int64_t,int64_t,"
    .. "int64_t,int64_t,int64_t,int64_t,int64_t)",
    function(...)
      local t = {...}
      local s = 0
      for k = 1, #t do s = s + k * t[k] end
      return s
    end)
  -- -1 .. -10 weighted: -385; a lost sign turns it positive.
  H.eq(-385, tonumber(f(-1, -2, -3, -4, -5, -6, -7, -8, -9, -10)),
    "soma com sinais")
end)

--------------------------------------------------------------------------
-- Mixed integer and double arguments.
--------------------------------------------------------------------------

H.test("integers and doubles interleaved keep their places", function()
  local f = ffi.cast("double (*)(int,double,int,double,int,double,int,double,"
    .. "int,double,double,double)",
    function(a, b, c, d, e, f_, g, h, i, j, k, l)
      return a + b + 10*c + d + 100*e + f_ + 1000*g + h + 10000*i + j
        + 1e5*k + 1e6*l
    end)
  -- 1 + .5 + 20 + .25 + 300 + .125 + 4000 + .0625 + 50000 + .03125
  --   + 6e5 + 7e6
  H.near(7654321.96875, f(1, 0.5, 2, 0.25, 3, 0.125, 4, 0.0625, 5, 0.03125,
    6, 7), 1e-9, "valor com inteiros e dobros alternados")
end)

H.test("doubles past the floating-point register file", function()
  local f = ffi.cast("double (*)(double,double,double,double,double,double,"
    .. "double,double,double,double,double,double)",
    function(...)
      local n = select("#", ...)
      local s = 0
      for k = 1, n do s = s + k * select(k, ...) end
      return s
    end)
  -- 1..12 weighted by position: 650.
  H.near(650, f(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12), 1e-9, "dobros na pilha")
end)

--------------------------------------------------------------------------
-- Narrow integers: sign and zero extension across the boundary.
--------------------------------------------------------------------------

H.test("narrow integer arguments are extended, not truncated", function()
  local f = ffi.cast("int64_t (*)(int8_t,int16_t,int32_t,int64_t)",
    function(a, b, c, d) return a + b + c + d end)
  H.eq(-9070301, tonumber(f(-1, -300, -70000, -9000000)),
    "soma de inteiros estreitos negativos")
  local u = ffi.cast("uint64_t (*)(uint8_t,uint16_t,uint32_t)",
    function(a, b, c) return a + b + c end)
  H.eq(4295033085, tonumber(u(255, 65535, 4294967295)),
    "soma de inteiros estreitos sem sinal")
end)

H.needs()

--------------------------------------------------------------------------
-- A struct returned by value, from the C side.
--------------------------------------------------------------------------

if pcall(function() return ffi.C.div end) then
  H.test("libc returns a struct by value", function()
    local d = ffi.C.div(17, 5)
    H.eq(3, d.quot, "quociente")
    H.eq(2, d.rem, "resto")
    local n = ffi.C.div(-17, 5)
    H.eq(-3, n.quot, "quociente negativo")
    H.eq(-2, n.rem, "resto negativo")
  end)
end

--------------------------------------------------------------------------
-- Variadic call: the default promotions and the varargs area.
--------------------------------------------------------------------------

-- UCRT does not export snprintf as a symbol: MinGW can resolve only the
-- internal __stdio_common_vsprintf entry point.  Use the public MSVCRT
-- _snprintf fallback on Windows, while keeping ffi.C.snprintf everywhere else.
local snprintf_ok, snprintf = pcall(function() return ffi.C.snprintf end)
if not snprintf_ok and jit.os == "Windows" then
  local load_ok, crt = pcall(ffi.load, "msvcrt")
  if load_ok then
    snprintf_ok, snprintf = pcall(function() return crt._snprintf end)
  end
end
if snprintf_ok then
  H.test("variadic call keeps integers and doubles in order", function()
    local buf = ffi.new("char[64]")
    local n = snprintf(buf, 64, "%d %.2f %d %.2f",
      ffi.cast("int", 42), 0.5, ffi.cast("int", -7), 2.25)
    H.eq(15, n, "caracteres escritos")
    H.eq("42 0.50 -7 2.25", ffi.string(buf), "texto formatado")
  end)

  H.test("variadic call past the register file", function()
    local buf = ffi.new("char[256]")
    snprintf(buf, 256, "%s %d %d %d %d %d %d %d %d %d %.1f %.1f",
      "x", ffi.cast("int", 1), ffi.cast("int", 2), ffi.cast("int", 3),
      ffi.cast("int", 4), ffi.cast("int", 5), ffi.cast("int", 6),
      ffi.cast("int", 7), ffi.cast("int", 8), ffi.cast("int", 9),
      1.5, 2.5)
    H.eq("x 1 2 3 4 5 6 7 8 9 1.5 2.5", ffi.string(buf),
      "dez inteiros e dois dobros no varargs")
  end)
end

--------------------------------------------------------------------------
-- Fixed-argument C functions with mixed types (no callback involved).
--------------------------------------------------------------------------

if pcall(ffi.cdef, "double ldexp(double, int);") and pcall(function()
  return ffi.C.ldexp end) then
  H.test("C call with a double and an int", function()
    H.eq(3.0, ffi.C.ldexp(0.75, 2), "mantissa e expoente")
    H.eq(0.1875, ffi.C.ldexp(3, -4), "expoente negativo")
  end)
end
