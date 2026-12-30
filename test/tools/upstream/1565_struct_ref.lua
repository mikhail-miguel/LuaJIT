-- Upstream issue #1565, "FFI: Copy of struct passed by reference not anchored
-- during call (Win x64, ARM64)".
--
-- Only the ABIs that pass a large struct by reference are affected: Windows x64
-- and ARM64. On x86-64 SysV the struct is copied onto the stack by the caller,
-- so the probe skips there instead of pretending to test something.
--
-- run.sh compiles 1565_struct_ref.c into a shared library and passes its path as
-- arg[1]; without it the probe reports what is missing.

local ffi = require "ffi"

if not (jit.arch == "arm64" or ffi.os == "Windows") then
  print("verdict: SKIP  só ABIs que passam struct grande por referência (arm64, Windows x64)")
  return
end

if not arg[1] then
  print("verdict: SKIP  sem a biblioteca compilada (run.sh compila 1565_struct_ref.c)")
  return
end

ffi.cdef[[
typedef struct { double v[8]; } Big1565;
int luajit_probe_changed(Big1565 big, void (*callback)(void));
]]

local lib = ffi.load(arg[1])
local big = ffi.new("Big1565", {{1, 2, 3, 4, 5, 6, 7, 8}})

local keep = {}
local callback = ffi.cast("void (*)(void)", function()
  collectgarbage()
  for i = 1, 1000 do keep[#keep + 1] = ffi.new("Big1565") end
end)

local bad = 0
for i = 1, 100 do bad = bad + lib.luajit_probe_changed(big, callback) end

if bad == 0 then
  print("verdict: PASS  nenhuma das 100 chamadas viu o argumento mudar")
else
  print(("verdict: FAIL  %d de 100 chamadas viram o argumento mudar"):format(bad))
  os.exit(1)
end
