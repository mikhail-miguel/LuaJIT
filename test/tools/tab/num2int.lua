-- Sonda do DEBT-069: a conversao double -> int32_t do alvo tem de recusar
-- todo valor que nao seja inteiro exato.
--
-- `lj_num2int_check()` (asm por alvo) devolve o int32_t convertido em caso de
-- sucesso e `0x8000000080000000` em caso de falha. O valor de falha nao e
-- decorativo: `lj_num2int_cond()` testa `(uint32_t)i64 < LJ_MAX_ASIZE`, e a
-- metade baixa e o que reprova a conversao. Um alvo que devolva
-- `0x8000000000000000` -- com os 32 bits baixos zerados -- faz toda chave nao
-- inteira "caber na faixa": `countint()` passa a contar `1.5` como o indice
-- 0, `bestasize()` desconta uma chave que nao existe, o rehash escolhe um
-- tamanho que nao cresce e `lj_tab_newkey()` gira para sempre.
--
-- No convidado loongarch64 isso aparecia como `local x = 1.5` travando o
-- parser: a primeira constante fracionaria da `kt` e o primeiro rehash.
--
-- A sonda olha o efeito, nao o registrador: ela mede que uma tabela cheia de
-- chaves fracionarias continua correta, que as chaves voltam inteiras (e nao
-- como o indice 0) e que compilar uma constante fracionaria termina.

local n = 0
local function check(name, f)
  f()
  n = n + 1
  io.write("  ok ", name, "\n")
end

-- 1. Tabela cheia de chaves fracionarias: cada uma delas e hash part, e
--    countint() tem de recusar todas. Se aceitar, o rehash encolhe o
--    tamanho e a insercao nao termina.
check("tabela de chaves fracionarias", function()
  local t = {}
  for i = 1, 40 do t[i + 0.5] = i end
  for i = 1, 40 do
    assert(t[i + 0.5] == i, "chave perdida: " .. tostring(i + 0.5))
  end
  assert(t[0.5] == nil and t[40.5] == 40, "chave fracionaria lida errado")
  -- A chave 0 e a que 1.5 viraria com a conversao errada.
  assert(t[0] == nil, "1.5 foi gravado como indice 0")
  assert(t[1] == nil, "1.5 foi gravado como indice 1")
end)

-- 2. O caso minimo observado no convidado: uma constante fracionaria solta,
--    compilada sem executar nada.
check("constante fracionaria compila", function()
  local f, e = loadstring("local x = 1.5")
  assert(f, e)
  local g, e2 = loadstring("local x, y = 1.5, 2.5")
  assert(g, e2)
end)

-- 3. A mesma conversao pelo lado da VM: um indice fracionario tem de virar
--    nil, e nao o slot 0.
check("indice fracionario nao colide com 0", function()
  local t = { [0] = "zero", [1] = "um" }
  assert(t[0.5] == nil, "0.5 caiu no slot 0")
  assert(t[1.5] == nil, "1.5 caiu no slot 0 ou 1")
  t[0.5] = "meio"
  assert(t[0] == "zero" and t[1] == "um", "escrita fracionaria vazou para inteiro")
end)

io.write("num2int: ", n, " ok\n")
