# 02 — Plano por etapas

Ordenação: primeiro o que **mais se usa**, entre aquilo que **menos pode
quebrar**. Risco baixo = mudança aditiva, isolada, testável sem tocar a VM;
risco alto = mexe em `lj_parse`, `lj_meta`, `lj_record` ou na representação de
valores.

Critério de ordenação explícito: `uso` (1–5, quanto código real depende) e
`risco` (1–5). A ordem executa `uso` decrescente, com `risco` crescente como
desempate. Etapas que dependem de outra (por exemplo `<close>` depende de
`__close` na VM) aparecem depois da sua dependência.

Cada etapa termina com **um commit** contendo: implementação, testes novos
(`test/cases/`), atualização de `matrix.md`/`baseline.txt`, e as seções
correspondentes de `03-state.md` e `05-pending.md`.

## Visão geral

| # | etapa | versão | uso | risco | escopo | estado |
|---|-------|--------|-----|-------|--------|--------|
| 0 | fundação | — | 5 | 1 | suíte de testes, inventário executável, documentação | concluída |
| 1 | aditivos da 5.2 | 5.2 | 5 | 1 | `rawlen`, `table.pack/unpack`, `package.searchers`, `coroutine.running`, `debug.getuservalue`, `%q` numérico | **concluída** |
| 2 | metatabela da 5.2 | 5.2 | 4 | 3 | `__len` em tabelas, `__pairs`/`__ipairs` | **concluída** (parcial: `ipairs`/`__index` e `__gc` ficaram para depois) |
| 3 | bibliotecas 5.3 isoladas | 5.3 | 5 | 2 | `utf8` completa, `string.pack/unpack/packsize`, `math.random` inteiro | **concluída** (`utf8` na Etapa 3, `string.pack` e `math.random` na 3b) |
| 4 | aritmética 5.3 | 5.3 | 5 | 4 | `//`, `__idiv`, `math.type/tointeger/ult/maxinteger/mininteger`, bit a bit sem truncar em silêncio | **parcial** (`//`, `__idiv`, `math.type/tointeger/ult` entregues; bit a bit de 64 bits, erro em float fracionário, `__band` e `maxinteger` ficaram ABSENT/decisão, ver seção) |
| 5 | biblioteca 5.4 | 5.4 | 3 | 2 | `warn`, `coroutine.close`, `debug.setcstacklimit`, `error(nil)→string`, opções de `collectgarbage`, `__name` no `tostring` | **concluída** (`test/cases/54_lib.lua`; `error(nil)` mantido, ver seção) |
| 6 | linguagem 5.4 | 5.4 | 3 | 5 | `<const>`, `<close>` + `__close`, variável de controle de `for` read-only | **concluída** |
| 7 | linguagem 5.5 | 5.5 | 2 | 4 | `global` (declarações), `table.create`, `collectgarbage("param")`, limite de cadeia `__call` | **concluída** (`collectgarbage("param")` e limite `__call` ficaram ABSENT, ver seção) |
| 8 | C API 5.2+ | 5.2–5.4 | 2 | 2 | `lua_rawlen`, `lua_compare`, `lua_rotate`, `lua_absindex`, `lua_pushglobaltable`, `luaL_*`, `lua_geti/seti` | **concluída** (`make capitest`, 30 testes em C com JIT ligado e desligado) |
| 9 | C API 5.4+ | 5.4 | 1 | 4 | `lua_newuserdatauv`, `lua_closethread`, `lua_setcstacklimit` | **concluída** (`nuvalue > 1` declarado como erro; `make capitest`) |

Estimativas de uso: 5 = praticamente todo código moderno; 4 = bibliotecas;
3 = código de aplicação com recursos avançados; 2 = embedders e tooling;
1 = casos raros.

## Etapa 0 — Fundação (concluída)

**Entrega.** Suíte de testes própria (`test/run.lua` + `test/harness.lua`),
inventário executável (`test/tools/inventory.lua`), documentação viva,
alvos `make test` / `make inventory` / `make compat`.

**Por que primeiro.** O LuaJIT não distribui suíte de testes. Sem uma, qualquer
"compatibilidade" é opinião. A suíte roda cada caso duas vezes — JIT ligado e
desligado — porque metade das regressões possíveis aparece só em um dos
caminhos.

**Aceite.** `make test` verde no commit base, cobrindo núcleo, metatabelas,
corrotinas, erros, biblioteca padrão, JIT e lexer/parser.

## Etapa 1 — Aditivos da 5.2 (uso 5, risco 1) — concluída

**Escopo.**
* `rawlen(v)` — `#` sem metamétodo, aceitando string e tabela.
* `table.pack(...)` (com campo `n`) e `table.unpack` (alias de `unpack`).
* `package.searchers` como alias de `package.loaders` (mesma tabela, não cópia,
  para que `package.loaders[1] = ...` continue funcionando).
* `coroutine.running()` devolvendo `(co, ismain)`.
* `debug.getlocal(level, -n)` para varargs.
* `string.format("%q", inf/nan)` emitindo literal numérico recarregável.

**Aceite.** Cada item com teste em `test/cases/52_*.lua`; matriz 5.2 sobe de
20 para 26 conformes; nenhuma regressão.

**Risco.** Baixo, com uma exceção: `coroutine.running` passa a devolver dois
valores. Código que faz `if coroutine.running() then` continua funcionando; o
único caso afetado é quem captura o segundo valor em múltipla atribuição, que
antes recebia `nil` e agora recebe `true`. Documentado como mudança de
comportamento intencional em `04-decisions.md`.

## Etapa 2 — Metatabela da 5.2 (uso 4, risco 3) — concluída

**Escopo.** `__len` para tabelas, `__pairs`/`__ipairs`, `ipairs` honrando
`__index`, `__gc` para tabelas (se o custo no GC for aceitável).

**Risco.** `__len` e `ipairs` ficam no caminho quente do interpretador e do
trace compiler; é obrigatório medir antes/depois (`make bench`) e garantir que
o caminho "sem metatabela" não ganhe nenhum teste extra.
`__gc` para tabelas é o item mais arriscado do lote: o GC do LuaJIT é
incremental e separado por tipo; finalizar tabelas exige uma passada extra e
pode custar memória. Se a medição piorar, `__gc` fica de fora e vira desvio
documentado (é o comportamento atual do upstream).

## Etapa 3 — Bibliotecas 5.3 isoladas (uso 5, risco 2)

**Escopo.** `utf8` completa (`char`, `charpattern`, `codes`, `codepoint`, `len`,
`offset`), `string.pack/unpack/packsize` com todos os formatos da 5.4
(`<>=!`, `bBhHlLjJiITfdnszxX`, `c<n>`), `math.random` com argumentos inteiros.

**Por que antes do `//`.** São bibliotecas novas, em arquivos novos, sem
interferência no caminho quente: dão muito valor por unidade de risco. E
`string.pack` é pré-requisito prático de bibliotecas modernas (serialização,
protocolos binários).

**Aceite.** Porte fiel de `lutf8lib.c` e `lstrlib.c` da 5.4.9, com os testes da
suíte oficial do Lua adaptados para `test/cases/53_utf8.lua` e
`test/cases/53_pack.lua`. Erros e mensagens equivalentes ao original.

## Etapa 4 — Aritmética 5.3 (uso 5, risco 4) — **parcial** (4a-x64 e 4b-x64 entregues; 4c pendente)

**Escopo.** Operador `//`, metamétodo `__idiv`, `math.type`,
`math.tointeger`, `math.ult`, `math.maxinteger`/`mininteger`
(`2^53-1`/`-2^53`, os inteiros exatos em `double`), bit a bit recusando floats
com parte fracionária e não truncando em silêncio.

**Decisão de implementação.** O `//` será um opcode real (`BC_IDIV*`), porque
desugar para chamada de função quebraria o trace compiler justamente no código
que mais usa divisão inteira. O opcode entra no cluster aritmético existente,
com `MM_idiv`, fold de constantes e gravação de IR (`IR_DIV` + `FPMATH_FLOOR`).

**Risco.** É a etapa que toca mais arquivos: `lj_bc.h`, `lj_bc.c`, `lj_parse.c`,
`lj_meta.c`, `lj_obj.[ch]`, `lj_vmmath.c`, `lj_record.c`, `lj_opt_fold.c` e os
sete `vm_*.dasc`. Mitigação: implementar primeiro no interpretador, validar
com a suíte inteira, e só então habilitar a gravação de IR; arquiteturas sem
hardware de teste recebem o mesmo padrão dos outros opcodes aritméticos e são
marcadas como "não verificadas em hardware" em `05-pending.md`.

**Como foi entregue.** Opcode real `BC_IDIVVN/NV/VV` no cluster aritmético (a
ordem interna preserva o mapeamento linear `OPR -> BC`), `MM_idiv` fora do
bloco `ORDER ARITH` para não deslocar o índice `(MM - MM_add)` usado pelas IR,
`lj_vm_idiv` (uma única definição de `floor(x/y)`) usada pelo fold de
constantes e pelo metamétodo, e gravação no JIT como `IR_DIV` + `IR_FPMATH`
`FLOOR` — nenhum opcode de IR novo. No interpretador o `//` sempre passa por
`lj_meta_arith`; custo medido no `make bench`: `//` 1,41 ms contra `/` 1,40 ms,
ou seja, o laço quente continua compilado (ADR-016).

`math.maxinteger`/`math.mininteger` **não** entraram: anunciar `2^53-1` como
inteiro máximo seria mentira útil pela metade (a referência usa `2^63-1`) e
qualquer código que compare com esses valores passaria a tomar decisões
erradas. Ficou registrado em `05-pending.md` com o motivo.

**Correção de registro (esta rodada).** A seção abaixo dizia "concluída", mas a
entrega não cobre o escopo inteiro. Verificado com `src/luajit`: os operadores
`& | ~ << >>` existem, porém são aritmética de 32 bits (`-1 >> 1` dá
`2147483647`, `1 << 70` dá `64`), e float fracionário é convertido em silêncio
(`1.5 | 0` dá `2`). Por isso `LUA53-BITOPS-64`, `LUA53-BITOPS-MM` e
`LUA53-BITOPS-ERR` seguem ABSENT. Fechar isso muda o significado de código
LuaJIT 2.1 existente e exige mexer em `lj_carith`, `lj_meta_bitop`,
`lj_record` e `lj_opt_narrow`; depende de decisão de compatibilidade (ver
pendências). Por isso a etapa está **parcial**.

**Decisão do usuário (rodada seguinte).** Os itens pendentes da etapa 4 vão
atrás de uma flag 5.3 (padrão 2.1 preservado). Escopo real, medido no código:

* `lj_meta_bitop` (`src/lj_meta.c`) já cobre cdata int64; o caminho de número
  usa `lj_vm_tobit` e não chama metamétodo (`__band` etc.).
* Os caminhos rápidos dos `vm_*.dasc` (BAND/BOR/BXOR/SHL/SHR/SAR/BNOT) convertem
  float com `lj_vm_tobit` e nunca passam pelo erro de fração: a flag precisa
  desviar esses opcodes para o helper nas sete arquiteturas.
* `lj_record`/`lj_opt_narrow` gravam bit a bit em 32 bits: sob a flag o
  gravador tem de abortar ou guardar o tipo (64 bits não cabem em `double`
  exato acima de 2^53).

Divisão proposta: 4a flag + helper (erro em float fracionário, `__band` etc.,
interpretador; JIT aborta bitop sob flag); 4b gravação no JIT; 4c inteiros de 64
bits (representação: cdata int64 ou limite declarado). Cada subetapa com
`make test` JIT ligado/desligado e matriz regenerada.

**Etapa 4a-x64 (entregue).** Flag `LUAJIT_ENABLE_LUA53BITOPS` (`LJ_53BITOPS`,
padrão desligado; em outra arquitetura o `lj_arch.h` para com `#error`).
Com a flag, x64: o caminho rápido de `ins_bitop` em `vm_x64.dasc` salta para
`vmeta_bitop` (`-D BITOPS53` vem do `src/Makefile`); `lj_meta_bitop` aplica
fração como erro (`LUA53` "number has no integer representation"), faixa int32
como erro explícito e despacha `__band/__bor/__bxor/__shl/__shr/__bnot`; a
constante não é dobrada em tempo de compilação; o gravador aborta bitops
(NYIBC) nesta entrega (a gravação com guardas entrou na 4b, abaixo). Prova: `test/cases/53_bitops.lua`, 7 casos; `make test` com a flag
880 casos, 0 falha; sem a flag 858 passam e 22 são pulados (os 12 do modo
estrito). Limitações declaradas: 32 bits (4c), shifts por >= 32 continuam
mascarados, mensagem de tipo errado é a do 2.1, `bit.*` inalterada, demais
arquiteturas não compilam com a flag (ver `05-pending.md`).

**Etapa 4b (entregue, x64).** `rec_bit53_guard` em `lj_record.c`: para cada
operando numérico, guarda `x == floor(x)` e `-2^31 <= x <= 2^31-1` (side-exit);
operando não numérico ou constante fora de int32 aborta o trace. Prova:
`test/cases/53_bitops.lua`, casos de laço quente com fração no fim e com
constante fracionária; `make test` com a flag 884 casos, 874 passam, 0 falha.
Laço `for` com `&` compila (`jit.v`: `TRACE 1 loop`).

## Etapa 5 — Biblioteca 5.4 (uso 3, risco 2) — **concluída**

**Escopo.** `warn` (com controle `@on`/`@off`), `coroutine.close`,
`debug.setcstacklimit` (stub documentado se não houver pilha C substituível),
`error(nil)` virando string, `collectgarbage("generational"/"param")` como
alias semânticos, `__name` no `tostring`, `for` com controle read-only.

**Como foi entregue.** `warn`, `coroutine.close`, `debug.setcstacklimit`,
`__name` no `tostring` e os dois nomes de modo do `collectgarbage` entraram sob
a flag nova `LJ_54LIB` (ADR-019). Três correções de rota em relação ao plano:

* `error(nil)` **não** vira string: a referência 5.4.9 mantém `nil` como objeto
  de erro e o fork já fazia o mesmo — o item da matriz foi corrigido, não o
  código;
* `debug.setcstacklimit` não guarda o valor: a 5.4.3+ ignora o argumento e
  responde sempre `200` (limite menor de pilha C é primitiva de crash);
* `collectgarbage("param", ...)` não existe na referência (levanta
  `invalid option`), então não foi implementado; só os dois nomes de modo.

`for` com controle read-only saiu daqui e foi para a etapa 7, onde o parser já
estará sendo tocado pelos atributos da 5.5.

## Etapa 6 — Linguagem 5.4 (uso 3, risco 5)

**Escopo.** Atributos `<const>` e `<close>`, chamada de `__close` na saída do
escopo (normal, `break`, `goto` e erro).

**Risco.** `__close` exige registrar variáveis a fechar por escopo e chamá-las
nos quatro caminhos de saída, inclusive no unwinding de erro. É a mudança mais
invasiva do plano depois de `_ENV`. Alternativa se o custo explodir: `__close`
em `pcall` apenas, com desvio documentado.

## Etapa 7 — Linguagem 5.5 (uso 2, risco 4)

**Escopo.** O comando contextual `global nome = ...` (a medição da ADR-027
mostrou que `global` **não** é palavra reservada na 5.5, e o fork segue a
referência), `table.create(narr, nrec)`, `collectgarbage("param")`, limite de
cadeia `__call` para 15.

**Entregue (etapa fechada na `compat-7`).** Parte 1: `global` (ADR-027,
`79284c6`). Parte 2: `table.create` (ADR-028). Parte 3:
`LUAJIT_ENABLE_LUA55COMPAT` com o `for` somente leitura, desligada por padrão
(ADR-029). Fora do escopo entregue, continuam ABSENT na matriz
`collectgarbage("param")` e o limite de cadeia `__call` de 15.

## Etapa 8 — C API 5.2+ (uso 2, risco 2) — concluída

**Entrega.** Onze símbolos aditivos, implementados só com a API pública (sem
tocar na VM): `lua_rawlen`, `lua_absindex`, `lua_compare` (EQ/LT/LE, LE com
`__le`), `lua_rotate`, `lua_geti`, `lua_seti` (com metamétodos),
`lua_isinteger` (**emulado**: número com valor inteiro exato, pois o LuaJIT
não tem subtipo inteiro), `lua_pushglobaltable` (macro), `luaL_len` (honra
`__len`), `luaL_tolstring`, `luaL_getsubtable`, `luaL_requiref`. Constantes
`LUA_OPEQ/LUA_OPLT/LUA_OPLE` em `src/lua.h`. `lua_copy` já existia.

**Aceite.** `make capitest` compila `test/api/capi52.c` contra `src/libluajit.a`
e roda 30 testes nos modos JIT ligado e JIT desligado, com saída TAP e status de
saída. Incluído em `make compat`.

**Limitação declarada.** A matriz (`test/tools/inventory.lua`) prova
presença do símbolo no cabeçalho por texto, não por link; a prova por link é o
`make capitest`. `lua_compare` com LE entre tipos sem `__le` devolve 0 em vez de
lançar erro como a 5.3.

**Matriz.** 62/7/20 → 73/7/9 (`docs/compat/matrix.md`, `README.md` regenerado).

## Etapa 9 — C API 5.4+ (uso 1, risco 4) — concluída

**Entrega.** `lua_newuserdatauv(L, sz, nuvalue)` (nuvalue 0 ou 1; nuvalue > 1 lança
erro, porque o LuaJIT tem um único uservalue por userdata — limitação declarada),
`lua_setcstacklimit` (responde 200 e ignora o argumento, como a referência 5.4.3+),
`lua_closethread(L, from)` (`from` ignorado, delega a `lua_resetthread`).

**Aceite.** `make capitest`: 35 testes por modo (JIT ligado e desligado), incluindo
o erro declarado para `nuvalue = 2` e `lua_closethread` num thread novo.

## Riscos transversais

| risco | mitigação |
|-------|-----------|
| bytecode novo invalidar `string.dump` antigo | versionar o dump (`lj_bcdump.h`) e documentar que chunks pré-compilados precisam ser regerados |
| regressão de desempenho | `make bench` antes/depois em cada etapa que toca VM; números em `03-state.md` |
| divergência silenciosa | toda lacuna vira item `PARTIAL` na matriz, com explicação |
| arquitetura não testada | padrão copiado dos opcodes existentes + marcação explícita em `05-pending.md` |
