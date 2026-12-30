-- Sonda: listagem de bytecode com constantes e com número de linha.
--
-- Roda tanto na origem (OpenResty LuaJIT) quanto neste fork, e a saída é
-- comparada linha a linha. Cobre as três superfícies que o item toca:
--
--   * `jit.bc.dump(fn)` — a lista de sempre, que passa a trazer KGC/KN;
--   * `jit.bc.dump(fn, out, all, true)` — a lista com a linha de origem;
--   * `jit.util.funcbc(fn, pc [, 1])` — o par de sempre e o trio com a linha.
--
-- O chunk é escolhido para exercitar os três tipos de constante que a lista
-- imprime (string, proto e tabela), constantes numéricas, salto para trás,
-- vararg e proto aninhado (a lista com `all` desce nos filhos).

local jbc = require("jit.bc")
local jutil = require("jit.util")

local function chunk(...)
  local t = { 1, 2, 3, nome = "x" }
  local function inner(x) return x + 1, t, "s" end
  for i = 1, 2 do t[i] = inner(i) end
  local s = 0
  for _, v in ipairs(t) do s = s + v end
  return inner, t, s, ...
end

-- Coletor: cada chamada de `write` vira uma linha, sem tocar em arquivo.
local lines = {}
local out = {
  write = function(_, ...)
    lines[#lines+1] = (table.concat({...}):gsub("\n$", ""))
  end,
  close = function() end,
  flush = function() end,
}

local function show(title, fn)
  lines = {}
  fn()
  print("== " .. title)
  for i = 1, #lines do print(lines[i]) end
end

show("dump plain", function() jbc.dump(chunk, out, true) end)
show("dump lineinfo", function() jbc.dump(chunk, out, true, true) end)

-- Comparação do dump com e sem `all`: os filhos aparecem uma vez só.
show("dump single", function() jbc.dump(chunk, out) end)

-- Constantes de número. Esta é a única seção em que as duas árvores diferem,
-- e de propósito: a origem imprime KN a partir do índice 1 e omite a
-- constante de índice 0; este fork imprime a partir do 0 (ADR-047). O resto do
-- arquivo tem de sair idêntico.
local function numeros() return 2^40, 1e300 end
show("dump numeros", function() jbc.dump(numeros, out, true) end)

-- A codificação numérica de uma instrução não serve para comparar as duas
-- árvores: este fork renumerou opcodes (BC_TBC e a ordem dos cabeçalhos de
-- função), e é por isso que o dump tem versão própria. A sonda compara o que
-- é contrato: nome do opcode, as três partes do modo, a linha e a aridade.
local bcnames = require("jit.vmdef").bcnames
local format = string.format

local function describe(pc, lineinfo)
  local ins, m, l = jutil.funcbc(chunk, pc, lineinfo)
  if not ins then return "none (" .. select("#", jutil.funcbc(chunk, pc, lineinfo)) .. ")" end
  local ma, mb, mc = m & 7, (m >> 3) & 15, (m >> 7) & 15
  local oidx = 6 * (ins & 0xff)
  return format("%s ma=%d mb=%d mc=%d line=%s n=%d",
    bcnames:sub(oidx+1, oidx+6), ma, mb, mc, tostring(l),
    select("#", jutil.funcbc(chunk, pc, lineinfo)))
end

print("== funcbc: par (sem lineinfo) e trio (com lineinfo)")
for pc = 1, 8 do
  print(pc, describe(pc), describe(pc, 1))
end
print("== funcbc: lineinfo = 0 explicito")
print(describe(1, 0))
print("== funcbc past the end")
print(describe(1000), describe(1000, 1))
