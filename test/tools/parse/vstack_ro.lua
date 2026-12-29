-- Sonda do DEBT-068: o parse não pode corromper o vstack quando ele cresce.
--
-- O defeito (achado pelo job `flags` do CI, com `LUAJIT_ENABLE_LUA55COMPAT`): em
-- `parse_for_iter()` a marcação de "variável de controle read-only" era escrita
-- como
--
--   ls->vstack[var_new(ls, nvars++, indexname)].info |= VSTACK_RO;
--
-- e `var_new()` pode crescer o vetor com `lj_mem_growvec()`, que realoca e
-- libera o bloco anterior. A ordem entre o operando do array (`ls->vstack`) e a
-- expressão do índice não é especificada em C, e o GCC avalia o operando
-- primeiro: a marcação caía no vetor **antigo**, já liberado. O resultado era um
-- vstack com lixo no meio, que o `gola_fixup()` depois lia como um `goto`
-- pendente e reportava `undefined label '<lixo>'` — de forma intermitente,
-- porque dependia de o GC reutilizar o bloco.
--
-- Como a sonda mede: um arquivo grande (o do caso do #1562 tem o padrão que
-- reproduz — `for` genérico dentro de `while` dentro de função com muitos
-- locais) é carregado muitas vezes com o GC forçado a andar a cada carga. Com o
-- defeito, a taxa medida foi de 4117 falhas em 20000 cargas (20,6%), e cada
-- falha é um `loadfile` que devolve `nil` com a mensagem do parser.
--
--   luajit test/tools/parse/vstack_ro.lua [arquivo] [cargas]
--
-- Sai com 1 na primeira carga que falhar, 0 se todas passarem.

local path = arg and arg[1] or "test/cases/regression/22_arm64_int_aload_fp.lua"
local rounds = tonumber(arg and arg[2]) or 2000

local f = io.open(path, "r")
if not f then
  io.write("verdict: SKIP  nao abri ", path, "\n")
  os.exit(0)
end
f:close()

io.write(string.format("== sonda do vstack (Lua %s, %s, %d cargas de %s)\n",
  tostring(_VERSION), tostring(jit and jit.version), rounds, path))

local bad, first = 0, nil
for i = 1, rounds do
  -- `step` com 1 KB: o GC anda um pouco a cada alocação, que é o que faz o bloco
  -- liberado ser reutilizado e o lixo aparecer. Sem isso o defeito fica quieto.
  collectgarbage("step", 1)
  local fn, err = loadfile(path)
  if not fn then
    bad = bad + 1
    if not first then first = tostring(err) end
  end
end

if bad == 0 then
  io.write(string.format("verdict: PASS  %d cargas, nenhuma falha de parse\n", rounds))
  os.exit(0)
end
io.write(string.format("verdict: FAIL  %d de %d cargas falharam; primeira: %s\n",
  bad, rounds, first))
os.exit(1)
