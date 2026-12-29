-- `jit.prngstate` — leitura e escrita do estado do PRNG do compilador (item 8).
--
-- Item 8 do §8 de `docs/inventory/forks.md`: é extensão de fork (o Lua de
-- referência não tem `jit`), então fica fora da matriz (ADR-046) e o registro é
-- o `01-inventory.md`, a etapa de `03-state.md` e a nota da release. A origem é
-- `openresty/luajit2` `8b510167`, cujo contrato hoje é mais largo que o commit
-- original: a função devolve uma tabela de 8 inteiros (as quatro palavras de
-- 32 bits do `PRNGState`, cada uma partida em metade baixa e metade alta) e,
-- com argumento, troca o estado antes de devolver o anterior.
--
-- A sonda `test/tools/refprobe/jit_prngstate.lua` mediu o comportamento na
-- origem compilada antes deste caso existir: 21 linhas idênticas, incluindo as
-- sete mensagens de erro. O estado inicial é semeado do sistema, então nada
-- aqui compara valores antes de fixar um estado conhecido.
--
-- Construção sem JIT (`LUAJIT_DISABLE_JIT`, um dos jobs `flags` do CI): a
-- função continua existindo e devolve oito zeros, ignorando o argumento. O caso
-- fixa esse contrato em vez de pular, porque o job `flags` fixa a contagem de
-- pulos de cada configuração.

local H = require "harness"

local jit = require("jit")
local prngstate = jit.prngstate

-- `jit.status()` é falso tanto com o JIT desligado (o modo `off` do runner)
-- quanto numa construção sem JIT (`LUAJIT_DISABLE_JIT`, job `flags`). Quem
-- separa os dois é `jit.on()`: a construção sem JIT o recusa com "JIT compiler
-- permanently disabled by build option". Ligo e desligo de volta para não
-- mudar o modo em que a suíte está rodando.
local has_jit = false
do
  local was_on = jit.status()
  has_jit = pcall(jit.on)
  if has_jit and not was_on then jit.off() end
end

-- Lido no carregamento do arquivo, antes de qualquer teste mexer no estado: é
-- a semente que veio do `global_State`. Serve de contraprova do
-- `J->prng = g->prng` do `lj_trace_initstate` — sem ele, o estado nasceria
-- zerado.
local seeded = prngstate()

local function state(...)
  local t = prngstate(...)
  H.eq("table", type(t), "o retorno é sempre uma tabela")
  H.eq(8, #t, "oito elementos")
  for i = 1, 8 do H.eq("number", type(t[i]), "elemento " .. i .. " é número") end
  return t
end

local function same(a, b)
  if #a ~= #b then return false end
  for i = 1, #a do if a[i] ~= b[i] then return false end end
  return true
end

H.test("jit.prngstate existe e le o estado como oito numeros", function()
  H.eq("function", type(prngstate))
  H.eq(1, select("#", prngstate()), "devolve um valor")
  local a, b = state(), state()
  H.ok(a ~= b, "cada leitura devolve uma tabela nova")
  H.ok(same(a, b), "duas leituras seguidas concordam")
end)

H.test("o estado nasce semeado do global_State", function()
  if not has_jit then return end
  local nonzero = false
  for i = 1, 8 do if seeded[i] ~= 0 then nonzero = true end end
  H.ok(nonzero, "o estado inicial não é todo zero")
end)

H.test("um inteiro entra na primeira palavra e zera o resto", function()
  local before = state()
  local old = state(1)
  H.ok(same(old, before), "o retorno é o estado anterior")
  if not has_jit then return end  -- sem JIT o argumento é ignorado
  local now = state()
  H.eq(1, now[1])
  for i = 2, 8 do H.eq(0, now[i], "elemento " .. i) end
end)

H.test("um par de inteiros monta a primeira palavra de 32 em 32 bits", function()
  prngstate({ 2, 3 })
  if not has_jit then return end
  local now = state()
  H.eq(2, now[1])
  H.eq(3, now[2])
  for i = 3, 8 do H.eq(0, now[i], "elemento " .. i) end
end)

H.test("oito inteiros preenchem as quatro palavras", function()
  prngstate({ 1, 2, 3, 4, 5, 6, 7, 8 })
  if not has_jit then return end
  local now = state()
  for i = 1, 8 do H.eq(i, now[i], "elemento " .. i) end
end)

H.test("tabela vazia zera o estado e nil so le", function()
  prngstate({})
  local zeroed = state()
  if has_jit then
    for i = 1, 8 do H.eq(0, zeroed[i], "elemento " .. i) end
  end
  prngstate(7)
  local before = prngstate(nil)
  H.ok(same(before, state()), "nil nao troca o estado")
end)

H.test("o estado fixado sobrevive a leituras e a compilacoes", function()
  prngstate(1)
  local fixed = state()
  -- Força o compilador a trabalhar; o estado não pode andar sozinho.
  local function hot(n) local s = 0 for i = 1, n do s = s + i end return s end
  for _ = 1, 20 do hot(10) end
  H.ok(same(fixed, state()), "o estado continua o que foi fixado")
end)

H.test("o limite de 32 bits e o que a origem aceita", function()
  -- 2^32-1 e 2^31 são aceitos dos dois lados; 2^32 não.
  H.noerr(function() prngstate(4294967295) end, "2^32-1 entra")
  H.noerr(function() prngstate(2^31) end, "2^31 entra")
  H.noerr(function() prngstate(0) end, "zero entra")
  if has_jit then
    -- 2^32 não cabe em 32 bits: fica para o caso dos erros, abaixo.
    H.ok(not pcall(prngstate, 2^32), "2^32 é recusado")
  end
end)

H.test("argumento fora do contrato e erro nomeado", function()
  if not has_jit then
    -- Sem JIT o argumento é ignorado: nada a checar além do retorno.
    H.eq("table", type(prngstate(1.5)))
    return
  end
  local pattern = "PRNG state must be an array with up to 8 integers"
  H.err(function() prngstate(1.5) end, pattern, "float solto")
  H.err(function() prngstate(2^32) end, pattern, "2^32")
  H.err(function() prngstate({ 1, 2, 3, 4, 5, 6, 7, 8, 9 }) end, pattern,
    "nove elementos")
  H.err(function() prngstate({ 1, 2, 3.5 }) end, pattern, "elemento float")
  H.err(function() prngstate({ 1, 2, "x" }) end, pattern, "elemento string")
  -- Os de tipo errado batem antes, na checagem de tabela.
  H.err(function() prngstate("x") end, "table expected, got string")
  H.err(function() prngstate(true) end, "table expected, got boolean")
end)

H.test("erro de argumento nao mexe no estado", function()
  if not has_jit then return end
  prngstate({ 9, 8, 7, 6, 5, 4, 3, 2 })
  local before = state()
  pcall(prngstate, { 1, 2, 3, 4, 5, 6, 7, 8, 9 })
  pcall(prngstate, 1.5)
  H.ok(same(before, state()), "o estado ficou onde estava")
end)
