# 01 — Inventário de compatibilidade

Inventário do que o LuaJIT 2.1 (este fork, base `b82d612`) já oferece e do que
falta para cada versão de referência do Lua. A matriz detalhada, item por item,
é **gerada** por `test/tools/inventory.lua` em [`matrix.md`](matrix.md); este
documento é a leitura crítica dela: o que importa, quanto custa e o que pode
quebrar.

Referências usadas para decidir "o que é correto": código-fonte oficial do Lua
5.4.9 e 5.5.1 (`lstrlib.c`, `ltablib.c`, `lutf8lib.c`, `lbaselib.c`,
`lcorolib.c`, `liolib.c`, `ldblib.c`) e os manuais correspondentes, além da
suíte de testes oficial do Lua (`testes/`), que foi usada como especificação
executável durante a implementação.

## Números do baseline

| versão | conformes | parcial | ausente | total |
|--------|-----------|---------|---------|-------|
| 5.1 (superfície legada) | 4 | 0 | 0 | 4 |
| 5.2 | 30 | 2 | 13 | 45 |
| 5.3 | 9 | 3 | 8 | 20 |
| 5.4 | 9 | 2 | 2 | 13 |
| 5.5 | 2 | 1 | 2 | 5 |
| **total** | **54** | **8** | **25** | **87** |

(Atualizado na Etapa 7 (partes 1 e 2), contado por seção de [`matrix.md`](matrix.md).
Na parte 2, `LUA55-TABLE-CREATE` passou de ABSENT a OK: a sonda agora mede o
contrato (tabela vazia, aridade, coerção de string, `no integer representation`
e `out of range`), não só a presença da função. Na parte 3, `LUA54-FOR-READONLY`
passou de ABSENT a **PARTIAL**, com a flag no título: a regra existe, mas atrás
de `LUAJIT_ENABLE_LUA55COMPAT`, desligada por padrão porque restringe código
válido hoje (ADR-029); a mesma sonda devolve OK numa build com a flag.
A linha `LUA55-GLOBAL-RESERVED` foi **removida** na etapa 7: medindo a
referência, `global` não é palavra reservada na 5.5, então a lacuna não existia;
no lugar entrou `LUA55-GLOBAL-CONST`, e o total de verificações continua 87. O total
anterior, 55/7/29 de 91, contava quatro verificações **duplicadas** — `LUA53-IDIV`, `LUA53-TABLE-MOVE`,
`LUA53-MATH-RANDOM` e `LUA53-MATH-TYPE` estavam registradas duas vezes em
`test/tools/inventory.lua`; a duplicação foi removida e a matriz regenerada
(DEBT-021). O baseline original, em `b82d612`, era 34/1/52 de 87 — antes de o
inventário ganhar a seção 5.1, era 25/1/52 de 78. Regerado por `make inventory`;
a tabela por item está em [`matrix.md`](matrix.md).)

## O que o fork já tem (não precisa ser feito)

O snapshot base já é bem mais compatível do que o LuaJIT 2.1 de 2017, e isso
muda o plano: várias coisas que normalmente encabeçariam a lista já estão
prontas e só precisam de **teste de fixação**.

* `goto`/labels, `\z`, `\xXX`, literais hexadecimais com expoente (`0x1p4`).
* Desde a Etapa 6: `<const>` e `<close>` (com `__close` em toda saída de
  escopo, inclusive `break`/`goto`/erro) — ADR-020.
* `load` com a assinatura 5.2 completa: chunk em string, `chunkname`, `mode`
  (`"t"`/`"b"`, aplicado estritamente) e `env`.
* `_ENV` léxico **opt-in** com o modificador `E` em `load`, `loadfile` e
  `loadstring` (ADR-034): closures, sombreamento e reatribuição usam a upvalue
  lexical; sem `E`, o modelo 5.1 permanece intacto.
* Desde a Etapa 1: `rawlen`, `table.pack/unpack`, `package.searchers`,
  `coroutine.running()` com `(co, ismain)`, `debug.get/setuservalue` e `%q`
  numérico recarregável.
* `xpcall` com argumentos extras, `assert` devolvendo todos os argumentos,
  `debug.getinfo` com `nparams`/`isvararg`, `debug.upvalueid`,
  `debug.upvaluejoin`, `coroutine.isyieldable`.
* `string.rep` com separador, `'%s'` respeitando `__tostring`,
  `package.searchpath`, `table.move`, `\u{XXX}`.
* Operadores bit a bit `& | ~ << >>` no parser e na VM (implementação prévia do
  fork, **32 bits**, sem metamétodos — ver "desvios" abaixo).
* `os.exit(true/false)`, `io.read("L")`, `io.lines` com formatos,
  `collectgarbage("isrunning")`.
* Aliases 5.1 preservados: `unpack`, `loadstring`, `math.pow`, `math.atan2`,
  `math.ldexp`, `setfenv`/`getfenv`, `module`.

## Lacunas por área

### Linguagem / parser

| item | versão | uso | risco | observação |
|------|--------|-----|-------|------------|
| `//` e `__idiv` | 5.3 | **altíssimo** — todo código 5.3+ usa | médio | exige opcode novo ou desugaring; toca parser, meta, fold e JIT |
| `<const>`, `<close>`, `__close` | 5.4 | alto (resource safety) | alto | `__close` precisa de estado por escopo na VM |
| `_ENV` léxico | 5.2 | médio | **alto** | **implementado opt-in com `E`** (ADR-034); sem `E` o modelo 5.1 permanece, e `setfenv` não sincroniza a upvalue |
| `global` (declarações) | 5.5 | baixo hoje | médio | **feito na etapa 7**, e **não** é palavra reservada: `global` só é palavra em posição de comando seguida de Nome ou `*`, e a declaração liga o modo "todos os globais declarados" **naquele chunk**. Medido contra a Lua 5.5.1: `local global = 1`, `global = 1`, `t.global` continuam válidos (ver [`../audit/7-evidence.md`](../audit/7-evidence.md) e ADR-027) |
| subtipo `integer` 64 bits | 5.3 | altíssimo (semântica) | inviável | números são `double`; mudar isso reescreve a VM e o GC |
| bit a bit de 64 bits | 5.3 | médio | alto | hoje trunca em 32 bits, silenciosamente |
| metamétodos bit a bit (`__band`…) | 5.3 | baixo | baixo | aditivo, mas mexe na tabela de metamétodos |
| erro em float não-integral em bit a bit | 5.3 | baixo | baixo | hoje trunca em vez de errar |
| `__len` para tabelas | 5.2 | médio (OO) | médio | **feito na Etapa 2** (`LJ_52META`), com o flag `nomm` preservando o caminho rápido |
| `__pairs` / `__ipairs` | 5.2 | baixo | baixo | **feito na Etapa 2** |
| `__gc` para tabelas | 5.2 | baixo | alto | LuaJIT só finaliza `userdata`/`cdata` |
| `__name` no `tostring` | 5.4 | baixo | baixo | hoje só aparece em mensagens de erro |
| `tostring(3.0)` → `"3.0"` | 5.3 | médio (serialização) | alto (depende do subtipo) | só faz sentido com `math.type` |
| `select(-1)` rejeitado | 5.2 | baixo | **nenhum** | mudança de comportamento 5.1 → precisa decisão |
| `error(nil)` virar string | 5.4 | baixo | baixo | aditivo e seguro |
| variável de controle de `for` read-only | 5.4 (erro de compilação desde 5.5) | baixo | **conflito provado**: quebra código válido hoje | só no parser, mas **atrás da flag** `LUAJIT_ENABLE_LUA55COMPAT` (ADR-027): a referência recusa compilar `for i = 1, 3 do i = i + 10 end` |

### Biblioteca padrão

| item | versão | uso | risco | observação |
|------|--------|-----|-------|------------|
| `table.pack`, `table.unpack` | 5.2 | **altíssimo** | nenhum | puramente aditivo |
| `rawlen` | 5.2 | alto | nenhum | `#` para string/tabela sem metamétodo |
| `package.searchers` (alias) | 5.2 | médio | nenhum | espelhar `package.loaders` |
| `coroutine.running()` → `(co, ismain)` | 5.2 | alto | nenhum | devolver 2º valor booleano |
| `debug.getuservalue/setuservalue` | 5.2 | médio (C API) | baixo | precisa de `lua_getuservalue` no core |
| `debug.getlocal` com índice negativo | 5.2 | baixo | baixo | varargs |
| `string.format('%q', inf/nan)` | 5.2 | médio | baixo | hoje gera `"inf"` (string), não round-trip numérico |
| `string.pack/unpack/packsize` | 5.3 | **alto** (binário) | médio | porte direto de `lstrlib.c`, isolado em lib |
| `utf8` (6 funções) | 5.3 | **alto** (i18n) | baixo | biblioteca nova, isolada |
| `math.type/tointeger/ult/maxinteger` | 5.3 | alto | alto | sem subtipo inteiro, é emulação |
| `math.random` inteiro e `randomseed` com 2 sementes | 5.4 | alto | baixo | aditivo |
| `table.create` | 5.5 | baixo | nenhum | **feito na 7.2**: aditivo; `n` inteiro ≥ 0 com teto `INT_MAX`, segundo argumento opcional, um resultado, tabela vazia pré-alocada (medido na 5.5.1) |
| `for` com controle somente leitura | 5.4/5.5 | baixo | **alto** (restringe código válido) | **feito na 7.3** atrás de `LUAJIT_ENABLE_LUA55COMPAT`: só a primeira variável; a build padrão continua aceitando `i = i + 2` no corpo (ADR-029) |
| `warn` | 5.4 | médio | baixo | precisa de registro de mensagens |
| `coroutine.close` | 5.4 | médio | médio | fechar pilha de corrotina suspensa |
| `debug.setcstacklimit` | 5.4 | baixo | baixo | pode ser stub documentado |
| `collectgarbage("generational")` | 5.4 | baixo | alto | LuaJIT tem GC próprio; só alias semântico |
| `collectgarbage("param")` | 5.5 | baixo | baixo | mapear para opções existentes |

### C API

A C API do LuaJIT cobre parte do que a 5.2 introduziu (`luaL_newlib`,
`luaL_setfuncs`, `luaL_testudata`, `luaL_traceback`, `luaL_loadbufferx`,
`lua_copy`). Faltam, e são baratos: `lua_rawlen`, `lua_compare`, `lua_rotate`,
`lua_absindex`, `lua_pushglobaltable`, `luaL_requiref`, `luaL_tolstring`,
`luaL_len`, `luaL_getsubtable`. Mais caros e dependentes do subtipo inteiro:
`lua_geti/seti`, `lua_isinteger`, `lua_newuserdatauv`.

A 5.4 trouxe ainda `lua_resetthread`, que é `lua_closethread(L, NULL)`: fecha
as variáveis pendentes de uma thread, devolve-a ao estado de nova e reporta o
resultado como status. Entrou na etapa 13 (linha `LUA54API-RESETTHREAD` da
matriz), com duas divergências deliberadas declaradas em ADR-045, o contrato
provado contra o Lua 5.4.9 em `test/tools/refprobe/resetthread.c` e um caso que
o exercita pela API C em todas as arquiteturas do CI
(`test/cases/54_resetthread.lua`). Na mesma etapa o limite de upvalues subiu de
60 para 120 (inventário de forks, F3): isso muda o que **compila**, não o que
existe em tempo de execução.

**Fora da matriz, porque é extensão de fork** (janela por thread, também em C):
`lua_getexdata`/`lua_setexdata` e `lua_getexdata2`/`lua_setexdata2`, o par C do
`thread.exdata`/`thread.exdata2` (openresty `c844a613` e `341aded9`, item 11 da
fila do inventário de forks). São o mesmo ponteiro opaco do lado C, herdado pela
corrotina filha e independente entre pai e filho; existem também em construção
sem FFI, mas a biblioteca Lua só é registrada quando há FFI, como na origem
(ADR-049). Prova em `test/tools/refprobe/thread_exdata.c` (saída idêntica à da
origem, pela API C e pela biblioteca) e caso em `test/cases/ext_thread_exdata.lua`.

**Fora da matriz, porque é extensão de fork:** `lua_hashstring(L, idx)` e
`lua_hash(str, len)` (tarantool/luajit `b8587faf`, item 9 da fila do inventário
de forks). A primeira devolve o hash que **esta** árvore usa para a string na
tabela de strings; a segunda é a variante **sem semente** do mesmo algoritmo da
origem. Aqui elas não coincidem — a tabela desta árvore é chaveada
(`LUAJIT_SECURITY_STRHASH` e a semente do `global_State`) —, e é isso que a
ADR-048 declara. Prova em `test/tools/refprobe/lua_hashstring.c` (valores de
`lua_hash` idênticos aos da origem) e caso em `test/cases/ext_lua_hashstring.lua`,
pela API C, no CI.

O uso disso é diferente do uso da biblioteca padrão: quem embute LuaJIT em C
sofre com a ausência; quem escreve Lua puro, não. Por isso a C API vem depois
da biblioteca padrão no plano.

### Extensões do fork (fora da matriz)

Recursos que **não existem em nenhuma versão de referência do Lua** e que este
fork carrega; por definição eles não medem conformidade e ficam fora da matriz
(ADR-046). Cada um tem caso na suíte e, quando há uma árvore para comparar,
sonda diferencial em `test/tools/refprobe/`.

| extensão | origem | contrato | estado |
|----------|--------|----------|--------|
| `table.new(n [, m])` | OpenResty | tabela vazia pré-alocada | presente desde a camada legada |
| `table.clear(t)` | OpenResty | esvazia a tabela no lugar | idem |
| `table.clone(t)` | OpenResty `617f1183` | cópia rasa, **sem** metatabela, valor de tabela na parte hash preservado | etapa 14, sonda `refprobe/table_clone.lua` |
| `table.nkeys(t)` | OpenResty | número de chaves (array + hash); **não** é `#` | etapa 15, sonda `refprobe/table_count.lua` |
| `table.isempty(t)` | OpenResty | `nkeys(t) == 0`, com guarda no traço | etapa 15, mesma sonda |
| `table.isarray(t)` | OpenResty | "array puro": toda chave da parte node é número inteiro (buraco, zero e negativo passam) | etapa 16, sonda `refprobe/table_isarray.lua` |
| `string.buffer` | OpenResty | buffer de string com API própria | presente desde a camada legada |
| `jit.prngstate([t])` | OpenResty `8b510167` | lê o estado do PRNG do compilador como 8 inteiros e, com argumento (inteiro ou tabela de até 8), troca o estado devolvendo o anterior | etapa 18, sonda `refprobe/jit_prngstate.lua` |
| `thread.exdata([ptr])` | OpenResty `c844a613` | lê o ponteiro de contexto da thread como `cdata<void *>`; com argumento, grava o ponteiro que está no conteúdo de um cdata e não devolve nada | etapa 20, sonda C `refprobe/thread_exdata.c` |
| `thread.exdata2([ptr])` | OpenResty `341aded9` | idem, para um segundo ponteiro independente por thread | etapa 20, mesma sonda |

`lua_hashstring`, que está na fila do inventário, entra na mesma categoria
quando chegar.

### Ferramenta (fora da matriz)

Opções e funções de depuração que também não medem conformidade com o Lua de
referência, mas que **não** são biblioteca: ficam no binário e nos módulos de
`src/jit/`. O registro é aqui e na etapa de [`03-state.md`](03-state.md); a
prova é a sonda diferencial contra a origem compilada.

| ferramenta | origem | contrato | estado |
|------------|--------|----------|--------|
| `luajit -bl` com KGC/KN | OpenResty `9f6ec7f4` | a lista de bytecode imprime as constantes de GC (`KGC`) e de número (`KN`) antes das instruções | etapa 17, sonda `refprobe/bclist.lua` |
| `luajit -bL` | OpenResty `608553a7` | `-L` implica `-l` e põe a linha de origem de cada instrução entre colchetes | etapa 17, mesma sonda |
| `jit.util.funcbc(fn, pc, lineinfo)` | OpenResty `608553a7` | com o terceiro argumento verdadeiro devolve também a linha; sem ele, dois valores | etapa 17, caso `ext_bclist.lua` |
| `luajit-gdb.py` (extensão de gdb) | tarantool `7396a120` | lê o estado da VM de dentro do processo parado: `lj-arch`, `lj-state`, `lj-gc`, `lj-stack`, `lj-tv`, `lj-str`, `lj-tab`, mais o `lj-exdata` do fork (os dois ponteiros por thread e a pilha de `<close>`) | etapa 22, sonda `test/tools/gdb/` (`make gdbtest`, job `gdb` do CI) |

**Divergência declarada:** a lista `KN` desta árvore numera a partir de 0 (a
origem começa em 1 e omite a constante de índice 0) — ADR-047.

**Divergência declarada (depurador):** o `luajit-gdb.py` entra **adaptado** a
esta árvore, não como cópia — mapa de estados do interpretador (`LJ_VMST_*`),
`LJ_TRACE_RECORD_1ST`, a máscara da tabela de strings em `g->str.mask` e o comando
novo `lj-exdata`; o script da origem imprime `LFUNC` onde o estado é `C` e morre
em `lj-gc` com `no member named strmask`. As quatro adaptações e a prova estão na
ADR-050.

## Desvios encontrados durante o inventário

São comportamentos que **parecem** certos mas não são, e que ficaram
registrados na suíte de regressão como `BEHAVIOUR-PIN` até a etapa que os
resolve:

1. ~~`string.format("%q", 1/0)` produz `"inf"`~~ — **corrigido na Etapa 1**:
   agora emite `1e9999`, `-1e9999`, `(0/0)` e literais numéricos para valores
   finitos, todos recarregáveis como número.
2. `select(-1, "a", "b")` devolve `"b"` em vez de erro (5.1 permite, 5.2+
   rejeita). Mantido por decisão (ADR-004).
3. `#t` ignora `__len` em tabelas; `__gc` de tabela nunca roda; `pairs` ignora
   `__pairs` — três heranças 5.1 que a 5.2 corrigiu.
4. Operadores bit a bit truncam em 32 bits e silenciosamente aceitam floats com
   parte fracionária (`3 & 1.5` = `2`, onde 5.3 erra).
5. Cadeia de `__call` quebra em 7 níveis neste build (5.5 documenta 15).
6. `coroutine.wrap` sobre corrotina morta só erra na *segunda* chamada
   posterior à morte.

## Etapa 4 — linguagem e números da 5.3

O que entrou e o que ficou de fora, com o motivo:

| item | situação | observação |
|------|----------|------------|
| `//` (divisão inteira) | **OK** | novo bytecode `BC_IDIV*`, metamétodo `__idiv`, gravado pelo JIT como `DIV`+`FLOOR` (ADR-016) |
| `__idiv` | **OK** | entra na lista `MMDEF`; cdata **não** tem `//` (ver pendências) |
| `math.type` | **PARTIAL** | número inteiro dentro da faixa de 64 bits → `"integer"`; não existe subtipo inteiro, então `2^60` também é `"integer"` (a referência diz `"float"`) |
| `math.tointeger` | **OK** | aceita strings numéricas, devolve `nil` para fração/infinito/fora de 64 bits |
| `math.ult` | **OK** | comparação sem sinal de 64 bits, com o erro da referência para operando sem representação inteira |
| `//` com zero | **PARTIAL** | só a forma float é alcançável: `1 // 0` dá `inf`; a referência levanta `attempt to perform 'n//0'` |
| `ipairs` honrando `__index` | **ausente** | tentado nesta etapa e revertido: o handler em assembly da VM não consegue distinguir nil real de valor vindo de `__index`, e a rota pelo fallback em C corrompe o frame (ver `05-pending.md`) |

## Etapa 5 — biblioteca 5.4

| item | situação | observação |
|------|----------|------------|
| `warn` | **OK** | `@on`/`@off`, concatenação sem separador, validação de argumento, começa desligado |
| `coroutine.close` | **OK** | suspensa/nunca iniciada → `true`; morta por erro → `false, erro`; recusa `running` e `normal` com as mensagens da 5.4 |
| `debug.setcstacklimit` | **OK** | stub fiel: valida o argumento e responde sempre `200`, como a 5.4.3+ |
| `__name` em `tostring` | **OK** | `__name` não-string ignorado, `__tostring` com prioridade; vale também para `string.format("%s")` |
| `collectgarbage("generational")` | **PARTIAL** | aceito, mas o coletor é único e incremental; a resposta é sempre `"incremental"` |
| `error(nil)` | **OK** | a referência mantém `nil` (o plano supunha string; corrigido) |
| `debug.getinfo().istailcall` | **ausente** | fica para a etapa 8/9 (C API/debug), junto com `getinfo` completo |

## Superfície legada (5.1) — regra permanente

**Diretriz do projeto:** nenhum recurso de versões antigas é removido, a menos
que crie incompatibilidade concreta com uma versão nova. Quando nome antigo e
nome novo coexistem sem conflito, **os dois ficam** (ADR-012). O inventário
passou a ter uma seção própria para isso, com quatro sondas `LEGACY-51-*`, e o
teste `test/cases/legacy_surface.lua` é a versão executável da regra: ele falha
no instante em que uma etapa derrubar um nome antigo.

Estado atual (tudo conforme):

| item | situação |
|------|----------|
| `math.mod` | restaurado na Etapa 3b; valor de função distinto de `math.fmod`, como em 5.1 |
| `string.gfind` | restaurado na Etapa 3b; **mesma** função de `string.gmatch`, como em 5.1 |
| `table.setn` | restaurado na Etapa 3b; só levanta `'setn' is obsolete`, como em 5.1 |
| `math.atan2/log10/pow/ldexp/frexp/cosh/sinh/tanh`, `table.getn/foreach/foreachi/maxn`, `string.len`, `loadstring`, `unpack`, `setfenv/getfenv`, `debug.get/setfenv`, `newproxy`, `module`, `bit`, `jit` | já existiam e continuam existindo |

Conflitos reais encontrados até agora: **nenhum**. O caso de `package.searchers`
(5.2) e `package.loaders` (5.1) é o exemplo de coexistência sem conflito: são a
mesma tabela, então código antigo e novo concordam.

## O que não será feito (e por quê)

* **Subtipo `integer` de 64 bits com aritmética inteira nativa.** Isso é a
  mudança central da 5.3 e exigiria trocar a representação de `TValue`,
  reescrever o trace compiler inteiro e invalidar todo o ecossistema FFI do
  LuaJIT. Custo/benefício não fecha para um fork que precisa manter 5.1 e
  desempenho. Alternativa adotada: emulação em `double` (53 bits exatos) com
  `math.maxinteger = 2^53 - 1`, documentada como `PARTIAL`.
* **`_ENV` léxico por padrão ou sincronizado com `setfenv`.** A versão opt-in com
  `E` já existe (ADR-034), mas ativá-la para todos os chunks quebraria a
  compatibilidade 5.1. A upvalue lexical não é sincronizada automaticamente com
  `setfenv`/`getfenv`; qualquer mudança nesse contrato exige uma nova ADR.
