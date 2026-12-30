-- Upstream issue #1565, o caso que separa duas cópias vivas ao mesmo tempo.
--
-- A sonda simples (`1565_struct_ref.lua`) prova que a cópia por referência
-- sobrevive a um callback que roda o GC. Esta prova o caso seguinte: o callback
-- faz **outra** chamada FFI que também passa struct grande por referência,
-- então duas cópias precisam estar ancoradas ao mesmo tempo. Uma âncora única
-- no `lua_State` (a opção recusada na estimativa, `docs/audit/debt063-estimate.md`)
-- passaria na sonda simples e falharia aqui: a chamada de dentro sobrescreveria
-- a âncora da de fora.
--
-- `run.sh` compila `1565_struct_ref.c` e passa o caminho da biblioteca em
-- arg[1]; sem ela a sonda declara o que falta, em vez de morrer.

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
int luajit_probe_inner(Big1565 big);
int luajit_probe_outer(Big1565 big, void (*callback)(void));
]]

local lib = ffi.load(arg[1])
local big = ffi.new("Big1565", {{1, 2, 3, 4, 5, 6, 7, 8}})

local keep = {}
local inner_bad = 0

-- O callback roda o GC, enche o heap de objetos do mesmo tamanho e faz a
-- chamada de dentro: é a segunda cópia viva, e ela pode reusar o endereço da
-- cópia de fora se a de fora já tiver sido coletada.
local callback = ffi.cast("void (*)(void)", function()
  collectgarbage()
  for i = 1, 500 do keep[#keep + 1] = ffi.new("Big1565") end
  inner_bad = inner_bad + lib.luajit_probe_inner(big)
end)

local outer_bad = 0
for i = 1, 100 do outer_bad = outer_bad + lib.luajit_probe_outer(big, callback) end

if outer_bad == 0 and inner_bad == 0 then
  print("verdict: PASS  as duas cópias sobreviveram ao callback em 100 chamadas")
else
  print(("verdict: FAIL  %d de 100 externas e %d de 100 internas mudaram"):format(
    outer_bad, inner_bad))
  os.exit(1)
end
