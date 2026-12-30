-- Sonda minima do DEBT-077: o que o LuaJIT recebe quando o C devolve
-- `struct { double x, y; }` por valor, comparado com o oraculo compilado.
-- Imprime os bits crus dos dois dobros para distinguir registrador errado,
-- ponteiro oculto errado e memoria nao inicializada.

local ffi = require("ffi")
local path = arg and arg[1]
if not path or path == "" then
  print("verdict: SKIP  sem biblioteca")
  os.exit(2)
end

ffi.cdef[[
  typedef struct { double x, y; } pair;
  pair abi_pair(double x, double y);
  double abi_pair_expected(void);
  double abi_args(double x, double y);
]]
local lib = ffi.load(path)

ffi.cdef[[ void abi_seen_get(unsigned int out[12]); ]]
local ok_diag, fn_diag = pcall(function() return lib.abi_seen_get end)
local have_diag = ok_diag and fn_diag ~= nil
if not have_diag then
  print("diag: ausente pcall=" .. tostring(ok_diag) .. " simbolo=" .. tostring(fn_diag))
end

local want = lib.abi_pair_expected()
local args = lib.abi_args(1.5, -2.25)
local p = lib.abi_pair(1.5, -2.25)
local got = p.x * 1000 + p.y
local bytes = ffi.string(ffi.cast("const unsigned char *", p), ffi.sizeof(p))
local hex = (bytes:gsub(".", function(c)
  return string.format("%02x", c:byte())
end))

print(("ffi.abi: fpu=%s softfp=%s"):format(tostring(ffi.abi("fpu")), tostring(ffi.abi("softfp"))))
print(("args: %.17g (esperado 1497.75)"):format(args))
print(("oracle: %.17g"):format(want))
print(("p.x = %.17g  p.y = %.17g"):format(p.x, p.y))
print(("bytes: %s"):format(hex))
if have_diag then
  local seen = ffi.new("unsigned int[12]")
  lib.abi_seen_get(seen)
  print(("C viu: $a1=%08x $a2=%08x $a3=%08x 16sp=%08x 20sp=%08x 24sp=%08x 28sp=%08x")
    :format(seen[0], seen[1], seen[2], seen[3], seen[4], seen[5], seen[6]))
  local f = ffi.cast("double *", seen)
  print(("C viu FPR: $f12=%.17g $f14=%.17g"):format(f[7], f[9]))
  print("esperado C: $a2=00000000 $a3=3ff80000 16sp=00000000 20sp=c0020000")
end
print(("soma: %.17g (esperado %.17g)"):format(got, want))

if math.abs(args - 1497.75) > 1e-9 then
  print("verdict: FAIL argumentos double nao chegaram")
  os.exit(1)
elseif math.abs(want - 1497.75) > 1e-9 then
  print("verdict: FAIL oraculo C inesperado")
  os.exit(1)
elseif math.abs(got - want) > 1e-9 then
  print("verdict: FAIL struct de dois dobros por valor")
  os.exit(1)
end
print("verdict: PASS struct de dois dobros por valor")
