-- Regressão (upstream #1562): no arm64, uma carga inteira que um uso em ponto
-- flutuante pegou sem CONV não pode virar instrução com registrador de FPR no
-- campo de GPR.
--
-- Onde doía: depois do LOOP, as cópias de um `num MUL`/`num ULT` passam a citar
-- o `int ALOAD` do mesmo slot, sem CONV. O uso em FP aloca esse ALOAD num
-- registrador de ponto flutuante -- `d11`, RID 43, no relato. A guarda de tipo
-- que `asm_ahuvload()` emite compara os bits altos do valor carregado:
-- `emit_nm(as, A64I_CMPx | A64F_SH(A64SH_LSR, 32), k, tmp)` com `tmp` = 43. O
-- número 43 precisa de seis bits, `A64F_M()` escreve `(m << 16)` e o sexto bit
-- cai no bit 21 da palavra, que separa a forma estendida da forma com
-- deslocamento: sai `cmp x19, x11, lsr #32` com o bit 21 ligado, codificação não
-- alocada, SIGILL no arm64 nativo.
--
-- A correção (ADR-058) reconhece no assembler que a carga está num registrador
-- de FP e emite o caminho que faltava: carga em GPR e `FCVT_F64_S32` para o
-- registrador de FP, que é a conversão que o IR não trouxe. O caso tem dois
-- oráculos, porque a palavra inválida pode ser emitida sem que a trace chegue a
-- ser executada:
--
--   1. toda trace formada é varrida atrás da palavra inválida, do mesmo jeito
--      que a sonda `test/tools/upstream/1562_arm64_sigill.lua` faz;
--   2. o programa do relato roda compilado e interpretado, e os valores têm de
--      bater -- é a prova de que a instrução que sobrou faz a conta certa, não
--      só que ela existe.
--
-- A qual trace o defeito pega depende das penalidades de aborto, que são
-- aleatórias; por isso as rodadas com `jit.flush()` no começo de cada uma.

local H = require "harness"

local arm64 = jit.arch == "arm64"
local why = "o defeito é do back-end arm64; aqui jit.arch = " .. tostring(jit.arch)

-- O programa do relato (código do reprodutor no issue, MIT como o projeto).
local function allocate(needs, weights, food)
  local got, open = {}, {}
  for i = 1, #needs do
    got[i] = 0
    open[#open + 1] = i
  end
  local left = food
  while #open > 0 and left > 1e-9 do
    local weighted = 0
    for _, i in ipairs(open) do
      weighted = weighted + needs[i] * weights[i]
    end
    if weighted <= 0 then break end
    local scale = left / weighted
    local still_open, filled = {}, false
    for _, i in ipairs(open) do
      if got[i] + needs[i] * weights[i] * scale >= needs[i] then
        left = left - (needs[i] - got[i])
        got[i] = needs[i]
        filled = true
      else
        still_open[#still_open + 1] = i
      end
    end
    if not filled then
      for _, i in ipairs(open) do
        got[i] = got[i] + needs[i] * weights[i] * scale
      end
      left = 0
    end
    open = still_open
  end
  return got
end

local function F(x) return (x + 0.5) - 0.5 end

-- Os `num` MUL/ULT que o relato descreve só aparecem com estas formas: valores
-- com metade, pesos inteiros e `food` que sobra ou falta de propósito.
local CALLS = {
  { { F(48) }, { 3 }, F(48) },
  { { 40.800000000000004 }, { 3 }, 40.800000000000004 },
  { { 60, F(51), F(24), F(9) }, { 3, 1, 1, 1 }, F(144) },
  { { 60, 60 }, { 1, 3 }, F(120) },
  { { 60, F(51), F(24), F(51), F(24) }, { 1, 1, 1, 1, 1 }, F(210) },
  { { F(51) }, { 3 }, F(51) },
  { { F(51), F(48), 60 }, { 3, 1, 1 }, F(159) },
  { { 40.800000000000004 }, { 3 }, 40.800000000000004 },
  { { 60, F(51), F(51), F(9), F(51) }, { 1, 1, 1, 1, 1 }, F(222) },
  { { 60, F(51), F(24) }, { 1, 1, 1 }, F(135) },
  { { F(48) }, { 3 }, F(48) },
  { { 60, F(51), F(48), F(48), F(48) }, { 3, 1, 1, 1, 1 }, F(255) },
  { { F(48), F(36), F(36), F(51) }, { 1, 1, 1, 1 }, F(171) },
  { { F(51), 60 }, { 1, 3 }, F(111) },
}

local ROUNDS = 200

local bad, formed = 0, 0

-- A varredura lê as palavras como bytes da string que `jit.util.tracemc()`
-- devolve: não precisa de FFI e não aloca dentro do retorno de `trace`.
local function scan(what, tr)
  if what ~= "stop" then return end
  local util = require "jit.util"
  local mcode = util.tracemc(tr)
  if not mcode then return end
  formed = formed + 1
  for i = 1, #mcode - 3, 4 do
    local b1, b2, b3, b4 = mcode:byte(i, i + 3)
    local w = b1 + b2 * 256 + b3 * 65536 + b4 * 16777216
    -- ADD/SUB com a forma estendida e o campo de deslocamento setado: não
    -- alocada. É o mesmo predicado da sonda.
    if bit.band(w, 0x1f200000) == 0x0b200000 and
       bit.band(w, 0x00c00000) ~= 0 then
      bad = bad + 1
    end
  end
end

local function run_calls()
  local out = {}
  for _, call in ipairs(CALLS) do
    out[#out + 1] = allocate(call[1], call[2], call[3])
  end
  return out
end

-- A varredura só faz sentido com o compilador ligado: na variante `-joff` do
-- runner nenhuma trace é formada, e o caso seria uma asserção vazia.
H.test_if(arm64 and jit.status(), "arm64: nenhuma trace com a palavra inválida do #1562",
function()
  jit.attach(scan, "trace")
  for _ = 1, ROUNDS do
    jit.flush()
    run_calls()
  end
  jit.attach(scan)  -- desanexa
  H.ok(formed > 0, "o caso exercitou o compilador")
  H.eq(0, bad, "palavras inválidas nas traces formadas")
end, { reason = why })

H.test_if(arm64, "arm64: o programa do relato dá o mesmo compilado e interpretado",
function()
  jit.on()
  local compiled = run_calls()
  jit.off()
  local interpreted = run_calls()
  jit.on()
  for i = 1, #compiled do
    local fast, slow = compiled[i], interpreted[i]
    H.eq(#slow, #fast, "tamanho do resultado da chamada " .. i)
    for k = 1, #slow do
      H.eq(slow[k], fast[k], ("chamada %d, resultado %d"):format(i, k))
    end
  end
end, { reason = why })
