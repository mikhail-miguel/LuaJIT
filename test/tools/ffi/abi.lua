-- FFI calling-convention probe (the half that needs a C compiler).
--
--   luajit test/tools/ffi/abi.lua /caminho/libabi_probe.so
--
-- Every check prints one line `verdict: PASS|FAIL|SKIP`; the exit status is 1
-- only when a check fails, so `make ffiabi` is usable as a gate. The oracle is
-- on the C side (test/tools/ffi/abi.c): each function returns the value the ABI
-- delivered and a second function returns the value the arguments were supposed
-- to carry, and this file compares the two. A number written here in Lua would
-- only prove that Lua agrees with Lua.
--
-- Why the C half exists at all: LuaJIT refuses to cast a Lua function to a C
-- function pointer whose prototype carries a struct by value ("cannot convert
-- 'function' to 'int (*)()'"), so structs by value can only be exercised
-- through a compiled library. The scalar half -- integers past the register
-- file, interleaved integers and doubles, narrow integers, variadic calls -- is
-- covered by test/cases/regression/19_ffi_call_abi.lua, which runs in the
-- suite on every architecture.

local ffi = require("ffi")

-- Uma linha antes de cada etapa, com flush: se o processo morrer *dentro* da
-- chamada (segfault sob emulador, por exemplo), o log diz em qual etapa parou.
-- Sem isto, um crash no meio da sonda deixa o log com o cabeçalho e mais nada.
local function trace(name)
  io.write("check: ", name, "\n")
  io.flush()
end


local path = arg and arg[1]
if not path or path == "" then
  print("verdict: SKIP  sem o caminho da biblioteca de sonda")
  os.exit(0)
end

trace("carregar " .. path)
local ok_load, lib = pcall(ffi.load, path)
if not ok_load then
  print("verdict: SKIP  nao carregou " .. tostring(path) .. ": " .. tostring(lib))
  os.exit(0)
end

trace("declarar as funcoes")
local ok_cdef = pcall(ffi.cdef, [[
  typedef struct { int a, b; } abi_small;
  typedef struct { int v[8]; } abi_big;
  typedef struct { double x, y; } abi_pair;
  typedef struct { int64_t a; int32_t b; int8_t c; } abi_mixed_struct;

  long abi_sum10(long, long, long, long, long, long, long, long, long, long);
  long abi_sum10_expected(void);
  long abi_sum10_signed(long, long, long, long, long, long, long, long, long, long);
  long abi_sum10_signed_expected(void);
  double abi_mixed(int, double, int, double, int, double, int, double, int,
                   double, double, double);
  double abi_mixed_expected(void);
  int64_t abi_narrow(int8_t, int16_t, int32_t, int64_t);
  int64_t abi_narrow_expected(void);
  uint64_t abi_narrow_unsigned(uint8_t, uint16_t, uint32_t);
  uint64_t abi_narrow_unsigned_expected(void);
  int abi_small_by_value(abi_small);
  int abi_small_by_value_expected(void);
  int abi_big_by_value(abi_big);
  int abi_big_by_value_expected(void);
  int64_t abi_mixed_struct_by_value(abi_mixed_struct);
  int64_t abi_mixed_struct_by_value_expected(void);
  abi_small abi_small_return(int, int);
  int abi_small_return_expected(void);
  abi_pair abi_pair_return(double, double);
  double abi_pair_return_expected(void);
  abi_big abi_big_return(int);
  int abi_big_return_expected(void);
  long abi_va_sumints(int, ...);
  long abi_va_sumints_expected(void);
  double abi_va_sumdoubles(int, ...);
  double abi_va_sumdoubles_expected(void);
  double abi_va_mixed(int, ...);
  double abi_va_mixed_expected(void);
  long abi_call_cb10(long (*)(long, long, long, long, long,
                              long, long, long, long, long));
  long abi_call_cb10_expected(void);
  double abi_call_cbmix(double (*)(int, double, int, double, int, double,
                                   int, double, int, double, double, double));
  double abi_call_cbmix_expected(void);
]])
if not ok_cdef then
  print("verdict: SKIP  a biblioteca nao tem os simbolos da sonda (build antigo?)")
  os.exit(0)
end

local failures, checks, skipped = 0, 0, 0

local function check(name, got, expected, tolerance)
  checks = checks + 1
  local same
  if type(got) ~= "number" or type(expected) ~= "number" then
    same = got == expected
  elseif tolerance then
    same = math.abs(got - expected) <= tolerance
  else
    same = got == expected
  end
  if same then
    print(string.format("verdict: PASS  %s (%s)", name, tostring(got)))
  else
    failures = failures + 1
    print(string.format("verdict: FAIL  %s: obtido %s, esperado %s",
      name, tostring(got), tostring(expected)))
  end
end

--------------------------------------------------------------------------
-- Scalar half: the suite covers it too, and the probe repeats it so that a
-- failure here and a failure there can be told apart (ccall alone against
-- ccall plus the callback trampoline).
--------------------------------------------------------------------------

trace("dez inteiros long")
check("dez inteiros long",
  tonumber(lib.abi_sum10(1, 2, 3, 4, 5, 6, 7, 8, 9, 10)),
  tonumber(lib.abi_sum10_expected()))

trace("dez inteiros long, negativos")
check("dez inteiros long, negativos",
  tonumber(lib.abi_sum10_signed(-1, -2, -3, -4, -5, -6, -7, -8, -9, -10)),
  tonumber(lib.abi_sum10_signed_expected()))

trace("inteiros e dobros alternados")
check("inteiros e dobros alternados",
  lib.abi_mixed(1, 0.5, 2, 0.25, 3, 0.125, 4, 0.0625, 5, 0.03125, 6, 7),
  lib.abi_mixed_expected(), 1e-9)

trace("inteiros estreitos com sinal")
check("inteiros estreitos com sinal",
  tonumber(lib.abi_narrow(ffi.cast("int8_t", -1), ffi.cast("int16_t", -300),
    ffi.cast("int32_t", -70000), ffi.cast("int64_t", -9000000))),
  tonumber(lib.abi_narrow_expected()))

trace("inteiros estreitos sem sinal")
check("inteiros estreitos sem sinal",
  tonumber(lib.abi_narrow_unsigned(ffi.cast("uint8_t", 255),
    ffi.cast("uint16_t", 65535), ffi.cast("uint32_t", 4294967295))),
  tonumber(lib.abi_narrow_unsigned_expected()))

--------------------------------------------------------------------------
-- Structs by value and by return: the reason this probe is in C.
--------------------------------------------------------------------------

local small = ffi.new("abi_small")
small.a, small.b = 1, 2
trace("struct de 8 bytes por valor")
check("struct de 8 bytes por valor",
  lib.abi_small_by_value(small), lib.abi_small_by_value_expected())

local big = ffi.new("abi_big")
for k = 0, 7 do big.v[k] = k + 1 end
trace("struct de 32 bytes por valor")
check("struct de 32 bytes por valor",
  lib.abi_big_by_value(big), lib.abi_big_by_value_expected())

local mixed = ffi.new("abi_mixed_struct")
mixed.a, mixed.b, mixed.c = 7, 8, 9
trace("struct misto (64/32/8 bits) por valor")
check("struct misto (64/32/8 bits) por valor",
  tonumber(lib.abi_mixed_struct_by_value(mixed)),
  tonumber(lib.abi_mixed_struct_by_value_expected()))

local s = lib.abi_small_return(11, 22)
trace("struct de 8 bytes devolvido por valor")
check("struct de 8 bytes devolvido por valor",
  s.a * 1000 + s.b, lib.abi_small_return_expected())

local p = lib.abi_pair_return(1.5, -2.25)
trace("struct de dois dobros devolvido por valor")
check("struct de dois dobros devolvido por valor",
  p.x * 1000 + p.y, lib.abi_pair_return_expected(), 1e-9)

local br = lib.abi_big_return(10)
local bsum = 0
for k = 0, 7 do bsum = bsum + br.v[k] end
trace("struct de 32 bytes devolvido por valor")
check("struct de 32 bytes devolvido por valor", bsum,
  lib.abi_big_return_expected())

--------------------------------------------------------------------------
-- Variadic: the default promotions and the varargs area.
--------------------------------------------------------------------------

trace("varargs com dez inteiros")
check("varargs com dez inteiros",
  tonumber(lib.abi_va_sumints(10, ffi.cast("int", 1), ffi.cast("int", 2),
    ffi.cast("int", 3), ffi.cast("int", 4), ffi.cast("int", 5),
    ffi.cast("int", 6), ffi.cast("int", 7), ffi.cast("int", 8),
    ffi.cast("int", 9), ffi.cast("int", 10))),
  tonumber(lib.abi_va_sumints_expected()))

trace("varargs com oito dobros")
check("varargs com oito dobros",
  lib.abi_va_sumdoubles(8, 1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5),
  lib.abi_va_sumdoubles_expected(), 1e-9)

trace("varargs alternando inteiro e dobro")
check("varargs alternando inteiro e dobro",
  lib.abi_va_mixed(6, ffi.cast("int", 1), 1.5, ffi.cast("int", 2), 2.5,
    ffi.cast("int", 3), 3.5, ffi.cast("int", 4), 4.5,
    ffi.cast("int", 5), 5.5, ffi.cast("int", 6), 6.5),
  lib.abi_va_mixed_expected(), 1e-9)

--------------------------------------------------------------------------
-- The callback direction: C calls into Lua.
--
-- The trampoline that turns a Lua function into a C function pointer is machine
-- code written per architecture (lj_ccallback.c). An architecture without one
-- refuses the cast with a named error; the checks are then reported as SKIP and
-- counted, so the summary line never pretends the direction was verified.
-- Probed, not assumed: the cast is attempted here.
--------------------------------------------------------------------------

local callbacks_ok, callbacks_err = pcall(ffi.cast, "int (*)(int)",
  function(x) return x end)

local function skip(name, why)
  checks, skipped = checks + 1, skipped + 1
  print(string.format("verdict: SKIP  %s: %s", name, why))
end

if not callbacks_ok then
  skip("callback com dez inteiros", tostring(callbacks_err))
  skip("callback com inteiros e dobros alternados", tostring(callbacks_err))
else
  local cb10 = ffi.cast(
    "long (*)(long,long,long,long,long,long,long,long,long,long)",
    function(a, b, c, d, e, f, g, h, i, j)
      return a + 2*b + 3*c + 4*d + 5*e + 6*f + 7*g + 8*h + 9*i + 10*j
    end)
  check("callback com dez inteiros", tonumber(lib.abi_call_cb10(cb10)),
    tonumber(lib.abi_call_cb10_expected()))

  local cbmix = ffi.cast("double (*)(int,double,int,double,int,double,int,double,"
    .. "int,double,double,double)",
    function(a, b, c, d, e, f, g, h, i, j, k, l)
      return a + b + 10*c + d + 100*e + f + 1000*g + h + 10000*i + j + 1e5*k
        + 1e6*l
    end)
  check("callback com inteiros e dobros alternados", lib.abi_call_cbmix(cbmix),
    lib.abi_call_cbmix_expected(), 1e-9)
end

--------------------------------------------------------------------------

print(string.format("%d checks, %d failed, %d skipped", checks, failures, skipped))
if failures > 0 then
  print("verdict: FAIL  " .. failures .. " de " .. checks .. " verificacoes")
  os.exit(1)
end
os.exit(0)
