# 03 — Estado atual

Atualizado ao fim de cada etapa, junto com o commit correspondente.

## Resumo

| item | valor |
|------|-------|
| etapas concluídas | 0 a 3b; 4 — `//`, `__idiv`, `math.type`/`tointeger`/`ult`; 5 — `warn`, `coroutine.close`, `debug.setcstacklimit`, `__name`, modos de `collectgarbage`; 6 — `<const>`, `<close>`; 6b — build e validação em `arm`, `arm64` e `ppc`; 6c — auditoria de débitos e documentação de continuidade; 6d — `BCDUMP_VERSION` e gate de CI (x86-64, matriz, ppc visível, clone limpo); 7 — linguagem 5.5 (`global`, `table.create`, flag `LUAJIT_ENABLE_LUA55COMPAT` com o `for` somente leitura); 8 — **DEBT-053 corrigido** e nomenclatura de release em três blocos; 13 — fila do inventário de forks (`DEBT-054`, `lua_resetthread`, limite de upvalues 120); 14 — `table.clone`; 15 — `table.nkeys` e `table.isempty`; 16 — `table.isarray`; 17 — `-bl` com constantes e `-bL`; 18 — `jit.prngstate`; 19 — `lua_hashstring`/`lua_hash` (ADR-048); 20 — `thread.exdata`/`thread.exdata2` (ADR-049); 21 — estimativa dos portes e do `luajit-gdb.py` (só documentação); 22 — `luajit-gdb.py` adaptado (ADR-050); 23 — triagem das issues do upstream, quatro correções e `make upstream` (ADR-051/052); 24 — **item 12a**: o porte de RISC-V 64 importado, com suíte e `ffiabi` no CI (ADR-054); 25 — **item 12b**: o porte de s390x, o único alvo big-endian, com suíte e `ffiabi` no CI, callbacks do FFI declarados ausentes (ADR-055) e duas divergências do alvo no catálogo (DEBT-065/066); 26 — DEBT-060 fechado como desvio aceito (ADR-056); 27 — rodada de medição das sondas do upstream (leitor de IR e desmontagem em `test/tools/upstream/irshape.lua`, anotação do traço que reprova no CI); 28 — **DEBT-062 corrigido**: o gerador de constante do arm64 deixou de derivar de um registrador que a instrução escreve (ADR-057), e as sondas já corrigidas viraram gate (`make upstream-gate`); 29 — **release 0.0.26** da correção do #1564, fora do ciclo, e **DEBT-061 corrigido**: a guarda de tipo da carga no arm64 deixa de codificar registrador de FPR em campo de GPR (ADR-058), com a raiz em DEBT-067; 30 — **DEBT-063 corrigido**: a cópia de struct que a ABI passa por referência é ancorada na pilha da chamada (ADR-059), com as três medições antes do código e a sonda de duas cópias vivas no gate; 31 — **item 12c**: o porte de LoongArch64 importado do PR #875 (só os 20 commits do porte, ADR-060), construção cruzada e VM do alvo montada no host (`make la64vm`), entrada própria na matriz em `debian:trixie`, e **DEBT-068 corrigido**: a marcação de `for` read-only do 5.5 escrevia no vstack já realocado; 34 — **DEBT-067 corrigido**: o `loop_unroll()` revalida o tipo do operando substituído e emite o `CONV` que falta, com a varredura por estágio provando que o gravador estava fora de causa e a sonda `1562ir` vazia nos cinco alvos com JIT (gate); **o LoongArch64 fecha verde no caminho padrão de unwind** com **DEBT-069 a DEBT-072** corrigidos na causa (a conversão `int32`, o `vm_ffi_call`, o CFA do `.eh_frame` e o `#if LJ_52` da superfície de 5.2), e a **release `0.0.28`** publica o porte; 39 — `_ENV` léxico opt-in com `E` (ADR-034/DEBT-032) |
| etapa em andamento | nenhuma frente nova: a **etapa 39** teve validação normal concluída — `_ENV` léxico opt-in com `E` (ADR-034/DEBT-032), com `52_env.lua` 26/26 e suíte normal 870/860/0/10; dumps `E` são recusados e as lacunas de assert/multiarch estão declaradas na seção da etapa; a etapa 38 foi concluída — a suíte Windows x86-64 passou nos dois toolchains (MSVC e MinGW/UCRT64), nos 50 arquivos e nos modos JIT on+off, com `844/834/0/10` em cada um; os zips separados e atestados foram publicados junto com `SHA256SUMS-windows.txt`. Os runs Linux `52692468686` e Windows `52693903928` ficaram `success`; `gh release view` confirmou sete anexos na `0.0.32`, tag em `2ad5930`, e a `0.0.31` manteve seus quatro anexos. A falha de upload foi corrigida ao informar `GH_REPO` no job `publish`, que não faz checkout. A fila do dono segue com DEBT-051, DEBT-064, DEBT-065 e DEBT-066; DEBT-002 está reaberto para o desenho aprovado, e DEBT-037/DEBT-043 permanecem bloqueados |
| conformidade total (matriz) | **62/89 OK, 7 partial, 20 absent** (`LUA52-ENV` ABSENT → PARTIAL na etapa 39; `LUA52-GC-TABLE` ABSENT → OK na etapa 37; antes 62/6/21) |
| testes da suíte | **435 casos, 870 execuções** (JIT ligado + desligado), em 51 arquivos (inclui `test/cases/52_env.lua` e `test/cases/regression/23_tabgc_default.lua`) |
| suíte verde? | na etapa 39, a suíte normal x86-64 passou (870/860/0/10); as execuções em outras plataformas abaixo são da etapa 38 e não foram repetidas para E. Na etapa 38, sim, em **cinco** alvos POSIX (x86-64 nativo no job `x86-64`; arm64 nativo, arm 32 bits, **RISC-V 64** e **s390x** sob qemu no job `multiarch`, os dois últimos com o `make ffiabi` no gate), além do **Windows x86-64 com MSVC e MinGW/UCRT64** no run `52693903928` (50 arquivos, `844/834/0/10` em cada toolchain); o **LoongArch64** é outro alvo da matriz: constrói, monta a VM do alvo e tem job próprio em `debian:trixie` (execução sob `qemu-loongarch64` é o que fecha o item), a cada push, mais as três variantes `LUAJIT_DISABLE_*` (job `flags`, 52/54/34 pulos declarados), `LUAJIT_ENABLE_LUA55COMPAT` (2 pulos), GC64 e AddressSanitizer (job `asan`), mais o job `gdb` (extensão de depuração, sonda e guarda); **mips e mips64** também fecharam a suíte (842/834/0/8, DEBT-075) e mips64 entrou no gate do `make ffiabi`; ppc constrói e a ABI passa, mas a execução da suíte não termina no emulador (MIK-86) — a única testemunha big-endian que chega ao fim é o s390x |
| releases publicadas | `compat-3b`, `compat-4`, `compat-5`, `compat-6`, `compat-6b`, `compat-6d`, `compat-7`, `v2.1-compat55-0.0.8`…`v2.1-compat55-0.0.26` (tarballs + `.deb` + `SHA256SUMS.txt`, verificados pela ação `release.yml`); os títulos das sete primeiras foram renomeados para o formato de três blocos, sem mexer em tag nem em anexo. A **0.0.25** publicou o alvo big-endian: run `52512009269`, tag em `3bd5c75`. A **0.0.26** saiu **fora do ciclo**, sozinha, para entregar a correção do #1564: run `52537367304`, tag `v2.1-compat55-0.0.26` em `9bec3a6`. A **0.0.27** saiu pelo mesmo caminho para a correção do #1565: run `52542517743`, tag em `a6d156b`. A **0.0.28** publicou o **LoongArch64**, a terceira arquitetura nova do fork: run `52610944142`, tag em `6a62ca0`, quatro anexos. A **0.0.29** publicou a correção da raiz do #1562 em `loop_unroll`: run `52620237019`, tag `v2.1-compat55-0.0.29` em `dc64382`, quatro anexos. A **0.0.30** publicou DEBT-075/076/077 e o `__gc` em tabelas opt-in: run `52672688575`, tag `v2.1-compat55-0.0.30` em `e7fb993`, quatro anexos. A **0.0.31** liga `__gc` em tabelas por padrão (DEBT-033) e corrige os dois backends de 32 bits: run `52684634123`, tag `v2.1-compat55-0.0.31` em `ed8bed1`, quatro anexos. A **0.0.32** publicou os zips MSVC e MinGW atestados: runs `52692468686` e `52693903928`, tag em `2ad5930`, sete anexos, detalhes em [`../releases/README.md`](../releases/README.md) |
| defeito conhecido crítico | **nenhum aberto.** Os dois itens de criticidade crítica do catálogo estão fechados: DEBT-001 (na 6d) e DEBT-053 (na 8, `<close>` em laço quente com o JIT ligado) |
| apresentação e organização | front page [`../../README.md`](../../README.md) com o que o projeto é e não é, a matriz reconciliada por parse e o grau da última release (`make docscheck`, no `make compat` e no CI); época `1:` no pacote Debian a partir da `0.0.9` (ADR-030); branches em três blocos, com `v2.1-compat55` como referência pública (ADR-031) |
| dívida técnica | **8 débitos abertos** de 83 (75 fechados), contados por `make debtcheck`: **1 executável** (**DEBT-002**, reaberto com a contraprova permanente); **3 bloqueados** com prova de ambiente (**DEBT-037**, ppc; **DEBT-043**, digest; e **DEBT-084**, assert/GC preexistente ao `_ENV`); e **4 de decisão** (DEBT-051, DEBT-064, DEBT-065, DEBT-066; o **DEBT-033** fechou na etapa 37, depois de reaberto na etapa 35 com a arquitetura de `__gc` em tabela adotada como ponto de partida — vetores `finreg`/`finpend`, bit `0x80`, detecção na fase atômica depois de a interceptação no `gc_sweep` ser refutada — e dois pontos de semântica esperando o dono; desenho em [`../audit/gc54-estimate.md`](../audit/gc54-estimate.md) §8.8–§8.14). **Na etapa 36 fechou o DEBT-078** (integração de `__gc` em tabelas do patch de orientação inicialmente atrás de `LUAJIT_ENABLE_TABGC`, desligada por padrão — default invertido na etapa 37: vetor lateral único, `IRCALL_lj_gc_checkfin` no recorder, drenagem em ordem inversa, oráculos C `tabgc-close` 1000/1000 e `tabgc-close-ud` `0:ud-B 1:ud-A 2:tab-C 3:tab-B 4:tab-A`, ASAN, arm64 e custo de ~25 ns/iter medidos; [ADR-061](04-decisions.md)), **o DEBT-077** (alinhamento de FPR e GPR no o32 de mips em `lj_ccall.c`: o slot de FPR `nfpr` só é usado quando `ngpr == 2*nfpr`, porque o ponteiro oculto de retorno de struct ou um inteiro anterior desloca os pares `$a0/$a1`, `$a2/$a3`; sonda `make pairprobe` antes `p.x = 0`/`bytes: 0000000000000000000002003fffef38`, depois `verdict: PASS`/`3ff8000000000000c002000000000000`; `make ffiabi`, a suíte e o `pairprobe` viraram gate nos dois alvos mips) e **o DEBT-076** (marcação de `ud->uv` iterativa em `gc_mark`, sem pilha C crescente: `GCUV_CHAIN=3000000 make gcuvprobe` dá `verdict: PASS`, `make test` e `make asan` 842/834/0/8, e o passo do `gcuvprobe` virou gate em 250 mil e 3 milhões de elos) e **o DEBT-075**: com build `-g`, base PIE descontada e `addr2line`/`nm`/`objdump` no traço `-singlestep`, a linha do defeito foi nomeada (`src/vm_mips.dasc:4187` e `src/vm_mips64.dasc:4406`: `BC_TBC` restaurava `BASE` de `L->base` sem tê-lo gravado antes de chamar `lj_state_tbcopen`, ao contrário dos outros oito backends); a correção (`sw`/`sd BASE, L->base`) levou mips de 804/794/2/8 e mips64 de 805/794/3/8 a **842/834/0/8 nos dois alvos**, com `54_tbc` e `regression/11_close_jit` verdes, e a instrumentação ficou permanente no CI. Fecharam: DEBT-060 na 26 como desvio aceito ([ADR-056](04-decisions.md)), DEBT-062 na 28 ([ADR-057](04-decisions.md)), DEBT-061 na 29 ([ADR-058](04-decisions.md)) e **DEBT-063 na 30** ([ADR-059](04-decisions.md)) ; na etapa 38, DEBT-079 a DEBT-083 ficaram registrados como correções ou desvios declarados do Windows (ADR-063) — triagem completa em [`../audit/technical-debt.md`](../audit/technical-debt.md) |
| referências publicadas | `refs/heads/v2.1` = **`b82d612`** (intocada); `refs/heads/v2.1-compat55` = **`01bac0e`** (`default_branch`, ADR-062); `refs/tags/v2.1-compat55` = **`ed8bed1`**; `refs/tags/v2.1-compat55-0.0.31` = **`ed8bed1`**; `refs/tags/v2.1-compat55-0.0.32` = **`2ad5930`**. Todos conferidos por `git ls-remote`; nenhum movimento durante os runs da etapa 38 |
| próximo passo | continuar a fila aprovada de **DEBT-002**, reaberto com a contraprova permanente, sem promover experimento sem revisão de ADR; **DEBT-051, DEBT-064, DEBT-065 e DEBT-066** aguardam decisões de semântica do dono, e **DEBT-037/DEBT-043** permanecem bloqueados. A ferramenta de minificação espera liberação do dono. Conferir `git ls-remote --symref origin HEAD` e `gh api repos/mikhail-miguel/LuaJIT` para manter `v2.1-compat55` como default branch (ADR-062) |

## Etapa 39 — `_ENV` léxico opt-in com `E` (validação normal concluída)

A implementação preserva o caminho 5.1 sem `E` e ativa a upvalue lexical somente
quando o modo de carga contém `E` (`tE` ou `E`), independentemente de
`LUAJIT_ENABLE_LUA52COMPAT`. Closures capturam e reatribuem `_ENV`; `global`,
strict-globals, `<const>` e `<close>` continuam ativos. `setfenv`/`getfenv`
permanece independente da upvalue lexical, e `__gc` em tabelas continua ligado
por padrão, com coexistência testada, como decidido em
[ADR-034](04-decisions.md) e fechado em DEBT-032.

**Contrato de dumps.** `string.dump` não serializa protótipos originados com `E`,
inclusive closures filhas e dumps stripped, com `unable to dump given function`.
O marcador `LJ_GC_PROTO_ENV` fica nos metadados de `GCproto`, é preservado pelo
GC e não é serializado; não houve mudança de layout, opcode, recorder, assembly
ou `BCDUMP_VERSION` (`0x81`). Dumps legados
sem `E` continuam recarregando, inclusive closures com `_ENV` local explícito.
Bytecode carregado com `E`, inclusive `bE`, é recusado preventivamente. A
divergência com Lua 5.2–5.5, que inicializam a primeira upvalue ao recarregar
dumps com ambiente, está declarada na ADR; o fork não restaura `_ENV=nil` de
forma silenciosa.

**Prova local final:** `test/cases/52_env.lua` passou `26/26` execuções (JIT
on+off); o conjunto focado com `__gc`, `global`, dumps e `<close>` passou
`100/100`; a suíte normal completa passou `870 tests, 860 passed, 0 failed,
10 skipped` em 51 arquivos. Os 11 casos comuns de `_ENV` passaram em Lua
5.2.3, 5.3.6, 5.4.9, 5.5.1 e no fork (`58` execuções incluindo `close` nos
três oráculos que o suportam); os 11 casos de `global`/strict passaram nos
três modos comparados (`33/33`). A sonda C final imprimiu `C API ENV OK`. A
sonda quente isolada produziu `TRACE_STOP` e
`JIT_ENV_OK traced=true first=100 second=100 third=107`, confirmando trace e
leitura nova do ambiente. A build com
`LUAJIT_ENABLE_LUA52COMPAT` e a build sem ele passaram `100/100` no mesmo
conjunto focado. A matriz ficou em `62 OK`, `7 partial`, `20 absent` (89 checks), com
`LUA52-ENV` como **PARTIAL**; `make inventory`, `make debtcheck` e
`make docscheck` passaram após a reconciliação.

**Asserções e ASan.** A build com `XCFLAGS='-DLUA_USE_ASSERT
-DLUA_USE_APICHECK'` compilou; as 12 sondas diferenciais e a sonda de dump
passaram. O runner assert de `52_env.lua` aborta em `gc_mark: mark of
non-white object`, com e sem `E` (`rc=134`). O A/B controlado agora usou a
mesma sonda externa, o mesmo runner shell e os mesmos flags nas três árvores:
a upstream exata `b82d612` passou com `plain` e `E` (`rc=0`); o lado
pré-integração, com somente os oito trechos C de `_ENV` revertidos, e o HEAD
atual abortaram nos dois modos (`rc=134`). O abort é, portanto, preexistente
à integração do `_ENV` na fork e está registrado como **DEBT-084**; não é uma
regressão de `E` nem um defeito da upstream. A auditoria do marcador confirmou
que `0x08` fica fora dos bits de cor e é preservado pelas transições. A build
ASan compilou e passou `52_env.lua` `26/26`, as 12 sondas diferenciais e a sonda
de dump com `ASAN_OPTIONS=detect_leaks=1`.

**Multiarch nesta rodada.** Os nove alvos multiarch além do x86-64 nativo são
listados abaixo. O x86-64 nativo executou a suíte completa. A geração
da VM passou para `riscv64` (`make rv64vm`), `s390x` (`make s390xvm`) e
`loongarch64` (`make la64vm`); isso prova montagem, não execução no alvo.
| alvo | lacuna/prova desta rodada |
|------|---------------------------|
| x86-64 | suíte normal completa; JIT e interpretador |
| arm64 | sem execução local nesta rodada; prova runtime fica para o CI |
| arm | sem execução local nesta rodada; prova runtime fica para o CI |
| x86 | sem execução local nesta rodada; prova runtime fica para o CI |
| ppc | sem execução local nesta rodada; lacuna histórica DEBT-037 mantida |
| mips | sem execução local nesta rodada; prova runtime fica para o CI |
| mips64 | sem execução local nesta rodada; prova runtime fica para o CI |
| riscv64 | VM montada; execução sob qemu não realizada aqui |
| s390x | VM montada; execução sob qemu não realizada aqui |
| loongarch64 | VM montada; execução sob qemu não realizada aqui |

Nenhuma dessas lacunas é apresentada como conformidade runtime da etapa 39.

## Etapa 12 — dívida executável restante (concluída)

A etapa 9 fechou o que era barato e a 10/11 o que mudava comportamento. Esta
fecha os **cinco itens executáveis** que sobraram no catálogo, do mais fácil
para o mais difícil dentro das dependências, cada um com a condição de
encerramento cumprida e **provada por teste**, com contraprova quando o defeito
é reproduzível. Sem funcionalidade nova e sem refatoração por oportunidade;
item que revelar bloqueio real é reclassificado com evidência e a fila segue.

| ordem | item | o que mudou | prova |
|-------|------|-------------|-------|
| 1 | DEBT-017 | o `buildvm` consulta `libdef_macros[]` em vez de comparar o texto de três `#if`; nome de flag do fork fora da tabela **falha o build** | os quatro arquivos gerados saem byte a byte idênticos em quatro builds; as três variantes de flag compilam e rodam a suíte (570/590/588); `#if LJ_52LBI` e `#if LJ_55LIB` passam de silêncio a erro nomeado (ADR-040) |
| 2 | DEBT-026 | `test/run.lua` roda **um processo por arquivo de caso**: arquivo que aborta vira uma linha que o nomeia e a execução segue; `--timeout=N` por arquivo via `timeout(1)` | `test/tools/runner-selftest.lua` (`make runnertest`, dentro do `make compat`): segfault, laço infinito, `os.exit` e asserção que falha, com um arquivo saudável depois dos quatro; suíte 622/622 (ADR-041) |
| 3 | DEBT-041 | a release nasce da tag: `git tag` + push, e o workflow confere o commit da tag contra o remoto, cria a release (`gh release create --verify-tag`, nunca `--target`) e anexa | **duas** releases verificadas, sem comando de release digitado: `0.0.11` (run `52370046918`, tag `79cccb3`) e `0.0.12` (run `52370316934`, tag `c51c667`), 14 passos verdes em cada, anexos conferidos pelo próprio run e tag no mesmo commit antes e depois (ADR-042) |
| 4 | DEBT-045 | o log de cada job vai como artifact (`x86-64-logs`, `flags-<FLAG>-logs`, `asan-logs`, `clean-clone-logs`, `<arch>-logs`, `release-verify-logs`) e a anotação passou a ter **uma linha** com o nome do artifact, no lugar do escape manual de `%`/quebra de linha | falha reproduzível: commit temporário `eeae7e02` com um caso que falha → run `52388311232` vermelho, seis artifacts com tamanho e digest, dois passos de prova baixando o artifact de volta e comparando com `cmp` (byte a byte); probe removido no commit seguinte, suíte 622/622 (ADR-043) |
| 5 | DEBT-046 | `docs/operations.md` §4 é o procedimento inteiro, numerado, com o resultado esperado de cada passo e a regra "se não bater, pare ali"; a recuperação de um run vermelho virou passo e o que o workflow faz por dentro saiu para o fim da seção | `v2.1-compat55-0.0.13` publicada seguindo **só** essa página, de árvore limpa: run `52388766602`, tag `2da41b5` igual antes e depois, título de três blocos, quatro anexos, `Version: 1:2.1+compat55-0.0.13-1` (ADR-044) |

**Fora da fila, e por quê.** DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado
com a próxima mudança de bytecode, sem bump isolado, levando o DEBT-031 junto
somente se ela tocar a moldura. Os outros três abertos dependem de ambiente ou
de terceiro (emulador ppc, decisão do dono sobre a branch padrão, hospedagem que
este sandbox alcança) e não têm trabalho executável enquanto isso não mudar.

**Fim da etapa:** cinco itens fechados, cada um com a condição de encerramento
provada — três deles com contraprova de defeito reproduzido (o `libdef` que
entrava no registro sem corpo, a suíte que perdia vinte e nove arquivos quando um
morria, a anotação truncada de um run vermelho) e dois com prova de processo (duas
releases nascendo da tag, e uma release publicada só com a página do
procedimento). Nenhuma linha de runtime mudou: a matriz continua 60 OK / 6 partial
/ 22 absent e a suíte 311 casos / 622 execuções.

## Etapa 11 — uservalor e `istailcall` (concluída)

Duas dívidas de decisão da etapa 9, retiradas na ordem aprovada. Uma virou
código, a outra virou desvio declarado com custo medido — e as duas têm sonda
diferencial escrita **antes** da mudança, contra a referência.

| # | item | resultado |
|---|------|-----------|
| 1 | DEBT-029 | **código**: o uservalor da 5.2 virou um `TValue` próprio em `GCudata` (`uv`), separado do ambiente da 5.1; aceita qualquer valor, lê `nil` num userdata novo e é rastreado pelo coletor com barreira (ADR-038) |
| 2 | DEBT-031 | **desvio declarado**: `istailcall` exigiria formato de moldura novo — a moldura não tem bit livre — e a opção continua recusada, em vez de responder um `false` silenciosamente errado (ADR-039) |

**Evidência diferencial, escrita antes da mudança.**

* `test/tools/refprobe/uservalue.lua` — 18 casos. No Lua 5.3.6: valor qualquer
  aceito, identidade de objetos preservada, `nil` como valor, userdata novo lê
  `nil`, erros de argumento com o texto da referência. No fork **antes**: 9
  linhas divergentes (`table expected`, `_G` como uservalor inicial, `nil`
  recusado). **Depois: saída idêntica, linha por linha** (`diff` vazio).
* `test/tools/refprobe/istailcall.lua` — 13 casos. A referência (5.3.6 e 5.4.8)
  responde `true`/`false` por moldura, inclusive dentro de `pcall`, de corrotina
  e de cadeia de três *tail calls*; o fork recusa a opção `'t'` em todos, hoje
  como antes — a diferença é o desvio medido, não uma regressão.

**Números.** Suíte **311 casos / 622 execuções**, verdes (eram 306/612: quatro
casos de uservalor e um de `getinfo`); `LUAJIT_DISABLE_LUA52LIB` 570 (52 pulos),
`LUAJIT_DISABLE_LUA52META` 590 (32), `LUAJIT_DISABLE_LUA54LIB` 588 (34),
`LUAJIT_ENABLE_LUA55COMPAT` 620 (2), GC64 622/622 e ASan 622/622 sem relato.
Matriz: **88 verificações — 60 OK, 6 partial, 22 absent** (`LUA52-USERVALUE-ANY`
passou de PARTIAL para OK; `LUA54-ISTAILCALL` continua ABSENT, agora com ADR).
Catálogo: **9 abertos** de 53 (44 fechados).

**Custo do slot novo, medido.** `sizeof(GCudata)` foi de 48 para **56** com
`GCRef` de 8 bytes e de 24 para **40** com `GCRef` de 4 bytes; o payload segue
alinhado a 8 nos dois modos, agora provado por `LJ_STATIC_ASSERT` em `lj_obj.h` e
não só pela presença do campo de enchimento. O `env` e o `metatable` não mudaram
de offset (são compartilhados com `GCfunc` e `GCtab`).

**Mudança de comportamento declarada.** `debug.setuservalue` grava no uservalor e
**não** no ambiente: depois dele, `debug.getfenv` continua devolvendo o ambiente
(que é o que a 5.1 define) e `debug.getuservalue` devolve o valor. O
`BEHAVIOUR-PIN(5.2)` que fixava a recusa de `nil` saiu de `cases/52_base.lua`;
o que o substitui é o comportamento da referência, com teste para cada tipo de
valor e duas propriedades de coletor (o valor sobrevive a ciclo completo e a
barreira; é liberado quando o userdata morre).

**Fora do x86-64.** Como a etapa mexeu no layout de userdata, a prova
multi-arquitetura é obrigatória: `multiarch` roda arm64 nativo e arm 32 bits sob
qemu (as duas formas de ponteiro, `GCRef` de 8 e de 4 bytes) e é o que valida o
alinhamento do payload fora do x86-64. Release `v2.1-compat55-0.0.10` **publicada**
(tag em `8c6a76f`, run `52352182928` verde): pacote com
`Version: 1:2.1+compat55-0.0.10-1` e anexo sem época no nome, notas declarando a
época, a ordenação, a base `b82d612` e as válvulas de comportamento da etapa.

## Etapa 10 — linguagem (concluída)

A única etapa do projeto que **acrescenta funcionalidade de compatibilidade**.
Cinco itens, um commit por item, na ordem aprovada:

| ordem | item | resultado |
|-------|------|-----------|
| 1 | DEBT-003 | `//` entre cdata em `lj_carith.c` (`divi64`/`divu64` próprios, truncando para menos infinito) e `MM_idiv` na resolução de metamétodo |
| 2 | DEBT-028 | `table.unpack` com implementação própria honrando `__index`; `unpack` global continua cru (ADR-012) |
| 3 | DEBT-030 | **sem código**: a evidência do catálogo lia `-1` como "o último vararg"; o índice negativo conta do primeiro e o fork já estava certo |
| 4 | `LUA55-CALL-CHAIN` | `lj_meta_call()` segue a cadeia de `__call` até 15 níveis, `LJ_MAX_CALLCHAIN`, 16º recusado |
| 5 | DEBT-005 | `ipairs` honra `__index`: desvio para o corpo C nos sete `vm_*.dasc`, iterador em C, guarda de metatabela no gravador |

**Números.** Suíte **306 casos / 612 execuções**, verdes; `LUAJIT_DISABLE_LUA52LIB`
568 (44 pulos), `LUA52META` 580 (32), `LUA54LIB` 578 (34),
`LUAJIT_ENABLE_LUA55COMPAT` 610 (2), GC64 612/612 e ASan 612/612 sem relato.
Matriz: **88 verificações — 59 OK, 7 partial, 22 absent** (uma sonda nova,
`LUA53-IDIV-CDATA`, e quatro que mudaram de estado). Catálogo: **17 abertos** de
53.

**Fora do x86-64.** O job `multiarch` roda arm64 nativo e arm 32 bits sob qemu a
cada push — é a prova de não segfault que o DEBT-005 exigia, porque este ambiente
não tem compilador cruzado. ppc constrói e a execução sob emulador segue
bloqueada (DEBT-037/040).

**Desvios novos**, todos pinados por teste e listados no catálogo: fim default do
`table.unpack` é `#t` cru; a cadeia de `__call` passa só o objeto chamado (um slot
de metamétodo no VM); `debug.getlocal` negativo com tail call que tem parâmetros
fixos responde `nil` (herdado do `b82d612`); `ipairs` com `__index` fica no
interpretador (o gravador de fast function não pós-processa metamétodo).

**Duas armadilhas iguais:** `lj_tab_getstr` e `lj_tab_getint` devolvem `NULL`, não
um `TValue` em `nil` — as duas primeiras versões que testaram `tvisnil` no
resultado segfaultaram.

**Fechamento da etapa, em dois passos de documentação e um de publicação:**

* **ADR-032 a ADR-036** registram os cinco desvios aceitos (DEBT-004, 015, 032,
  035, 052), cada um com o comportamento pinado por teste quando é pinável —
  quatro testes novos em `regression/12_deviations.lua` — e a condição de
  reabertura;
* **ADR-037** e o `release.yml` trocam assinatura própria por **atestação de
  proveniência** do GitHub (DEBT-042), com o upload sem `--clobber`; o que ela
  cobre e o que não cobre está em [`../releases/README.md`](../releases/README.md);
* **desempenho medido** contra o commit imediatamente anterior à etapa: 10
  rodadas intercaladas em ordem aleatória, processos presos ao mesmo núcleo,
  mediana. Nenhuma carga saiu da faixa de ruído (a mesma máquina varia até ±7%
  em `pairs` medindo duas vezes o mesmo binário). `ipairs` sem metatabela ficou
  em +0,3%; `ipairs` seguindo `__index` custa 111 ns/op porque passou a fazer o
  laço — a base parava no primeiro buraco. Duas cargas novas no `bench.lua`
  cobrem esse caminho;
* **release `v2.1-compat55-0.0.9` publicada** (tag em `206c06b`, run
  `52335140069` verde): a primeira com época Debian `1:` no campo `Version:`
  (`1:2.1+compat55-0.0.9-1`, anexo sem época no nome) e a primeira com
  proveniência — notas em
  [`../releases/compat55-0.0.9.md`](../releases/compat55-0.0.9.md). `v2.1`
  continua em `b82d612` e `v2.1-compat55` está no mesmo commit desta branch.

## Etapa 9 — dívida executável (concluída)

Etapa sem funcionalidade nova: classificar os 42 itens abertos do catálogo em
executável / bloqueado / decisão e resolver os executáveis, da mais fácil para a
mais difícil, com teste e contraprova. Nenhum comportamento de runtime mudou,
então **não houve release** — e a época `1:` do pacote (ADR-030) segue esperando
a primeira release que mude comportamento.

**O que existe agora.**

* **Triagem completa** dos 42 itens, item por item, na linha
  `**Triagem (etapa 9):**` do próprio catálogo, mais as quatro tabelas de
  resumo em [`../audit/technical-debt.md`](../audit/technical-debt.md).
* **21 itens fechados.** Seis com código ou ferramenta: assert estático dos
  metamétodos (DEBT-019, com contraprova de build quebrada), fecho da corrotina
  movido para `lj_state.c` (DEBT-020), formas de sonda do inventário com guarda
  mecânica (DEBT-022), `make coverage` + [`../audit/coverage.md`](../audit/coverage.md)
  (DEBT-027), `make deb` sem `.git` (DEBT-049) e a documentação da suíte
  (DEBT-050). Quatro com teste novo (`12_deviations.lua`: DEBT-006 e DEBT-007) ou
  teste existente. Onze por **prova de que a decisão e o teste já existiam** e o
  catálogo estava desatualizado: DEBT-002, 008, 009, 010, 011, 012, 013, 014,
  016, 018, 033, 034, 038.
* **21 itens abertos, classificados:** 5 executáveis adiados (DEBT-017, 026,
  041, 045, 046), 3 bloqueados com prova de ambiente (DEBT-036, 037, 043) e 13
  dependentes de decisão do dono (DEBT-003, 004, 005, 015, 028, 029, 030, 031,
  032, 035, 042, 051, 052).
* **Contagem reconciliada por parse:** `tools/docs/debt.lua` (`make debtcheck`,
  dentro do `make compat`) deriva as contagens do catálogo, exige triagem em
  todo item aberto e falha se o número citado aqui divergir.

**Números.** Suíte 264 casos / 528 execuções, verdes; `LUAJIT_DISABLE_LUA52LIB`
490 (38 pulos), `LUA52META` 496 (32), `LUA54LIB` 494 (34),
`LUAJIT_ENABLE_LUA55COMPAT` 526 (2). Matriz **inalterada**: 87 verificações
(54 OK, 8 partial, 25 absent). Cobertura de C medida pela primeira vez: 56,3 %
do conjunto, 22 arquivos abaixo de 50 %.

## Apresentação e organização (concluída depois da etapa 8)

Não é etapa de compatibilidade: não muda bytecode, não muda a matriz (87
verificações, 54/8/25) e não gera release. Ela conserta a *porta de entrada* do
projeto, que estava dizendo menos do que o projeto faz e mais do que ele faz.

**O que existe agora.**

* **`README.md` na raiz** — a página inicial. Abre com o que o trabalho **é**
  (camada aditiva sobre a VM do LuaJIT 2.1, base 5.1, entrega incremental até
  5.5, medida contra a referência de cada versão e registrada na matriz, sem
  quebrar 5.1 e sem remover recurso obsoleto salvo incompatibilidade provada) e
  com o que ele **não é** (não é Lua 5.5 completo, não é uma VM nova: modelo
  numérico de 64 bits e coletor geracional aparecem como `partial`/`absent` com
  o desvio declarado; o que restringe código válido fica atrás de flag
  desligada). Traz a matriz vigente, o grau declarado no título da última
  release, como compilar e testar, e o caminho para a documentação de
  continuidade. O `README` sem extensão continua sendo o do upstream.
* **`tools/docs/readme.lua` + `make docscheck`** — os números do front page são
  **reconciliados por parse**, não digitados: o script lê
  `docs/compat/matrix.md` por três caminhos independentes (cabeçalho de cada
  versão, coluna de status de cada linha, linha de totais) e recusa renderizar
  se os três não concordarem; o grau vem do título do arquivo de notas da
  release mais recente. Falha se o `README.md` divergir. Entrou no
  `make compat` e em dois passos do CI (`x86-64` e clone limpo).
* **Época `1:` no pacote Debian, a partir da `0.0.9`** (ADR-030): fecha o buraco
  de ordenação medido na etapa 8 (`2.1.compat7-1` era maior que
  `2.1+compat55-0.0.8-1`, então instalar o pacote novo sobre o antigo era
  *downgrade*). A época fica no campo `Version:`, não no nome do anexo — o
  GitHub reescreve `:` em nome de anexo e o `SHA256SUMS.txt` deixaria de fechar.
  `make-deb.sh` só aplica a partir do piso (`0.0.9`), então tags antigas
  reconstroem exatamente o que foi publicado; `check-deb-versions.sh` prova a
  ordem com `dpkg --compare-versions`.
* **Branches em três blocos** (ADR-031): `v2.1` intocada, `arena/021ad84a-luajit`
  como área de trabalho e `v2.1-compat55` como referência pública, no mesmo
  commit, atualizada a cada etapa ou correção publicada.

**Pendência declarada (fora do escopo do agente).** Marcar `v2.1-compat55` como
branch padrão do repositório é ação do dono nas configurações do GitHub. Até
lá, a página inicial do repositório mostra o `README` do upstream.

## Etapa 0 — fundação (concluída)

**O que existe agora.**

* `test/harness.lua` — mini-framework sem dependências: `test`, `ok`, `eq`,
  `neq`, `near`, `err`, `noerr`, com mensagens que mostram valor esperado e
  obtido no formato de origem.
* `test/run.lua` — runner TAP-like; roda cada caso com JIT ligado e desligado,
  aceita `--filter`, `--list`, `--jit-only`, `--no-jit`, e descobre casos
  recursivamente.
* `test/tools/inventory.lua` — sonda o binário em 78 pontos de conformidade e
  gera `matrix.md` + `baseline.txt`.
* `test/cases/regression/` — 146 testes fixando o comportamento atual:
  núcleo (`01`), metatabelas (`02`), corrotinas (`03`), erros (`04`),
  biblioteca padrão (`05`), JIT (`06`), lexer/parser (`07`).
* `make test`, `make inventory`, `make compat`.

**Desvios descobertos (e fixados como teste).** Ver a seção "Desvios
encontrados durante o inventário" em [`01-inventory.md`](01-inventory.md).
Os principais: `%q` de inf/nan não faz round-trip numérico, `select(-1)` aceito,
`__len`/`__gc`/`__pairs` de tabela não honrados, bit a bit truncando em 32 bits,
cadeia de `__call` quebrando em 7 níveis.

**Nada foi alterado no runtime nesta etapa.** O binário é idêntico em
comportamento ao snapshot base; a etapa só adiciona rede de segurança.

## Etapa 1 — aditivos da 5.2 (concluída)

**Achado que mudou o plano.** O snapshot base já continha boa parte da 5.2,
mas atrás do flag histórico `LUAJIT_ENABLE_LUA52COMPAT` (`LJ_52`), que empacota
tudo junto: superfície aditiva **e** mudanças de comportamento
(`os.execute()` devolvendo `(ok, "exit", code)`, `__len` em tabelas, ...).
Ligar o flag inteiro quebraria código 5.1.

**Decisão.** Em vez de reescrever as funções (duplicando código já existente e
testado), o flag foi **fatiado**:

| flag | conteúdo | default |
|------|----------|---------|
| `LJ_52LIB` | superfície aditiva: `rawlen`, `table.pack/unpack`, `package.searchers`, `coroutine.running` com dois resultados, `debug.get/setuservalue` | **ligado** |
| `LJ_52` | mudanças de comportamento (metatabela, `os.execute`, ...) | desligado, opt-in |

`LUAJIT_DISABLE_LUA52LIB` desliga a superfície aditiva para quem precisa do
binário estritamente 5.1.

**Entregue.**
* `rawlen()` (com gravação de IR: `IR_FLOAD`/`IR_ALEN`, sem cair no interpretador).
* `table.pack` (com `n`) e `table.unpack` (alias da `unpack` 5.1).
* `package.searchers` como alias da **mesma** tabela de `package.loaders`.
* `coroutine.running()` devolvendo `(co, ismain)`.
* `debug.getuservalue`/`debug.setuservalue`.
* `string.format("%q", x)` para **qualquer** número emite literal numérico
  (`1e9999`, `-1e9999`, `(0/0)`, `3`), em vez de string citada — antes o
  resultado de `%q` de um número recarregava como *string*.

**Desvios documentados nesta etapa** (marcados `PARTIAL` na matriz):
`table.unpack` não honra `__index`; `debug.setuservalue` só aceita tabela.

**Matriz.** 25 → **33 OK** (81 checks). Suíte 146 → **198 testes**, verde com
JIT ligado e desligado.

## Etapa 2 — metatabela da 5.2 (concluída)

**Escopo entregue.**
* `__len` para tabelas: `#t` chama o metamétodo quando existe; `rawlen` continua
  cru; `#` em string não muda.
* `__pairs` e `__ipairs`: `pairs()`/`ipairs()` passam pela metatabela quando ela
  está presente.
* Novo flag `LJ_52META` (ligado por padrão, `LUAJIT_DISABLE_LUA52META` desliga),
  separado do `LJ_52` de mudanças de comportamento (ADR-009).

**Como foi feito.** O código já existia no fork, atrás de `#if LJ_52`, incluindo
o caminho de VM em **todos os sete back-ends** (`vm_*.dasc`). O trabalho foi
classificar os 43 sites `#if LJ_52` no `dynasm` (todos eram BC_LEN, `pairs` ou
`ipairs`) e trocá-los por `LJ_52META`, mais os sites em `lj_meta.c`,
`lj_record.c`, `lj_ffrecord.c`, `lj_obj.h` e `lib_base.c`.

**Desempenho.** O caminho rápido foi preservado: o teste de VM é
`metatable != NULL` seguido do flag `nomm` ("sem `__len`") na metatabela, que o
próprio `lj_meta_len` popula depois da primeira falha de lookup. Medido com
`make bench`, melhor de 5 execuções, JIT ligado:

| workload | base `b82d612` | após Etapa 2 |
|----------|----------------|--------------|
| loop numérico (5M) | 14,33 ms | 14,40 ms |
| `#t` tabela simples (1M) | 0,69 ms | 0,70 ms |
| `#t` com metatabela sem `__len` (1M) | 0,69 ms | 0,71 ms |
| `#s` string (1M) | 0,69 ms | 0,70 ms |
| `pairs` tabela simples (200k) | 3,72 ms | 3,16 ms |
| chamadas de função (2M) | 1,40 ms | 1,41 ms |
| `string.format("%d")` (200k) | 19,96 ms | 20,17 ms |
| `rawlen` (1M) | 0,70 ms | 0,70 ms |

Tudo dentro do ruído (< 3%), e `pairs` ficou mais rápido. **Nenhuma regressão
de desempenho.**

**Desvios que permanecem** (matriz `PARTIAL`/`ABSENT`):
* `ipairs()` não honra `__index` (é item da 5.3 e exige mexer no fast function
  do iterador em 7 back-ends).
* `__gc` para tabelas continua não suportado (item de risco alto; ver
  ADR-010 e pendências).
* `#cdata` (VLA incluído) já falhava antes desta etapa; registrado como
  pendência `PENDING-CDATA-LEN`, não como regressão.

## Etapa 3 — biblioteca `utf8` (5.3, concluída)

**Escopo entregue.** `src/lib_utf8.c` com `utf8.char`, `codepoint`, `len`,
`offset`, `codes` e `charpattern`, registrada em `lib_init.c`, `lualib.h`,
`LUA_UTFLIBNAME`, `Makefile` (`LJLIB_O`) e `Makefile.dep`.

**Fidelidade à referência.** O arquivo é um porte de `lutf8lib.c` do Lua 5.4.9,
portanto cobre 5.3 **e** 5.4 (argumento `lax`), incluindo checagem estrita de
sequências sobrelongas e surrogates. As adaptações são só de API 5.1:
`luaL_register`, `lua_pushnil` no lugar de `luaL_pushfail`, codificação UTF-8
inline no lugar do formato `%U` de `lua_pushfstring`.

**Teste diferencial.** `test/cases/53_utf8.lua` (20 testes) foi escrito para
rodar tanto no LuaJIT quanto no Lua 5.4 de referência
(`lua5.4 test/run.lua test/cases/53_utf8.lua`), e as expectativas foram
corrigidas até ficarem **verdes nos dois** — inclusive as esquisitices da
referência, como `utf8.codepoint(s, i, j)` ter `j = i` por padrão e
`utf8.len(s, #s + 1)` valer `0` em vez de erro.

**Desvio conhecido.** `utf8.charpattern` é `"[\1-\127\194-\253][\128-\191]*"`
em vez do `"[\0-..."` da referência, porque o motor de padrões herdado da 5.1
percorre o padrão como string C e não consegue expressar NUL dentro de um
conjunto. Consequência: `gmatch(utf8.charpattern)` não casa bytes NUL; as
funções da biblioteca (`len`, `codepoint`, `codes`) usam comprimento e tratam
NUL corretamente. Registrado como `LUA53-UTF8-CHARPTN` = PARTIAL.

## Etapa 3b — `string.pack`, `math.random` e superfície legada (concluída)

### `string.pack` / `string.unpack` / `string.packsize`

Implementados em `src/lib_strpack.c` (+ `lib_strpack.h`), registrados como
funções C comuns a partir de `luaopen_string`. Motivo de ficarem em arquivo
próprio e fora da tabela de fast functions: são um interpretador de formato de
algumas centenas de linhas, nunca quente, e mantê-los separados deixa
`lib_string.c` (find/gsub/format) intocado.

Fidelidade verificada **byte a byte** contra o Lua 5.4.9 de referência: 34
testes em `test/cases/53_strpack.lua`, todos comparando o resultado em
hexadecimal, rodando nos dois interpretadores. Cobrem tamanho e endianness de
cada opção (`b B h H l L j J T i[n] I[n] f d n c[n] s[n] z x X`), alinhamento
(`!`, `X`), *overflow* com sinal e sem sinal, inteiros de 16 bytes com extensão
de sinal, posições de `unpack` (inclusive negativas) e todas as mensagens de
erro.

**Modelo de inteiros (ADR-013).** O formato fala inteiros de 64 bits de
complemento de dois, o que faz os bytes serem idênticos aos de um Lua de 64
bits; do lado LuaJIT o número é `double`. Consequências, explícitas:

* `j`/`J` têm **8 bytes em qualquer plataforma** (não depende do ponteiro);
* argumento fracionário é **erro**, não truncamento — truncar corromperia dado
  serializado em silêncio;
* valores até `2^53` (todo o intervalo realista de um `double`) fazem
  *round-trip* exato; acima disso o valor é arredondado, e é por isso que
  `LUA53-STRING-PACK` é **PARTIAL** na matriz. Curiosidade registrada no
  inventário: comparar números não detecta a perda (`2^53 + 1 == 2^53` já é
  verdade em `double`), então a sonda compara **bytes**.

### `math.random` com semântica inteira

* `math.random(0)` → inteiro com todos os bits aleatórios (5.3, mantido na 5.4
  como obsoleto). Antes devolvia sempre `1`.
* Intervalo vazio (`math.random(5,1)`, `math.random(-3)`) → erro
  `interval is empty`. Antes devolvia um valor qualquer.
* Argumento fracionário → erro `number has no integer representation` (5.3).
  Antes era arredondado.
* `math.randomseed(x, y)` (forma da 5.4) aceito; a dupla é dobrada na semente
  única deste gerador.

### Bug real encontrado no gravador de traços

`recff_math_random` (o gravador de `lj_ffrecord.c`) só conhecia as formas
`[0,1)`, `[1,m]` e `[m,n]`. Com `m == 0` ele emitia `floor(d*0)+1`, que é
**sempre 1** — o teste o pegou como divergência entre JIT ligado (50 valores
distintos → 11, com 40 cópias de `1`) e desligado. Antes da 3b isso passava
despercebido porque o interpretador também devolvia 1.

Correção (ADR-014): o gravador agora emite *guardas* para as pré-condições da
5.3 (`m` inteiro, `m >= 1` na forma de um argumento, `m <= n` na de dois,
inteireza de `n`). Quando a guarda falha a trace sai e o interpretador faz o
certo: levanta o erro da referência ou desenha todos os bits. Quando os
argumentos são constantes, a validação acontece em tempo de gravação e nenhuma
guarda é emitida.

Verificado: `math.random(1, n)` em laço quente continua compilado e na mesma
velocidade de antes (`make bench`, 3,90 ms contra 3,94 ms da base); intervalo
vazio e `random(0)` dentro de laço agora se comportam igual com JIT ligado e
desligado.

### Superfície legada restaurada (ADR-012)

`math.mod`, `string.gfind` e `table.setn` voltaram, com a mesma forma que têm
no Lua 5.1 (valor distinto de `math.fmod`, mesma função de `gmatch`, erro
obsoleto). `test/cases/legacy_surface.lua` (9 testes) é a trava permanente: se
uma etapa derrubar um nome antigo, a suíte fica vermelha.

## Etapa 4 — divisão inteira e números 5.3 (concluída)

### `//` como opcode de verdade (ADR-016)

`a // b` compila para `BC_IDIVVN/NV/VV`, no mesmo cluster aritmético de
`+ - * / %`. Três decisões sustentam isso:

1. **Ordem dos enums.** `OPR_IDIV` entra entre `OPR_DIV` e `OPR_MOD`, e o
   mesmo acontece no grupo de bytecodes, então o mapeamento linear
   `BC_ADDVV + (opr - OPR_ADD)` continua valendo. Como isso quebrou a
   correspondência com a ordem das IR (que `lj_vm_foldarith` usa como índice),
   o fold de constantes passou a ter um mapa explícito (`foldarith_index`).
2. **Semântica.** Sem subtipo inteiro, `//` é `floor(a/b)` — que é exatamente o
   que a referência faz para floats, então a operação é fiel; a única forma
   inalcançável é o erro de divisão inteira por zero (`1 // 0` dá `inf`).
3. **Metamétodo.** `MM_idiv` foi anexado ao fim de `MMDEF`, fora do bloco
   `ORDER ARITH`, para não deslocar `(MM - MM_add)`; `lj_meta_arith` trata o
   caso numericamente por `lj_vm_idiv` e o resto por `__idiv`.

O interpretador sempre executa o caminho lento (`lj_meta_arith`) nos sete
backends — implementar `divsd` + piso em assembly x86/ARM/MIPS/PPC dobraria a
lógica do metamétodo em cada um sem ganho relevante, já que o JIT cobre os
laços quentes. O gravador grava `IR_DIV` seguido de `IR_FPMATH` `FLOOR`, sem
opcode de IR novo: `make bench` mede `//` em laço de 1M em **1,41 ms** contra
**1,40 ms** da divisão normal, isto é, o laço está compilado.

### `math.type`, `math.tointeger`, `math.ult` (ADR-017)

* `math.tointeger` aceita número e string numérica, devolve `nil` para fração,
  `inf`, `NaN` ou valor fora da faixa de 64 bits;
* `math.type` responde `"integer"` para inteiro da faixa e `"float"` para o
  resto, `nil` para não-números (não converte strings, como na referência);
* `math.ult` compara como `uint64_t`, então negativos ficam acima dos
  positivos, e usa a mensagem de erro da referência para operando fracionário.

### O que foi tentado e revertido: `ipairs` honrando `__index`

`ipairs_aux` é uma fast function em assembly nos sete backends, que faz a busca
crua e devolve nil sem consultar metatabela. A tentativa foi mandar para o
fallback em C quando a tabela tem metatabela; o resultado foram falhas
reproduzíveis (segfault) no caminho do `__index`, sem conseguir isolar a causa
com o ferramental disponível aqui (sem gdb). **Revertido**: o código voltou ao
original e o item continua pendente, agora com o diagnóstico registrado em
`05-pending.md`. Preferir um build verde e um desvio declarado a um
`ipairs` que às vezes derruba o processo é a política do projeto.

## Etapa 5 — biblioteca 5.4 (concluída)

### O que entrou (ADR-019)

| item | comportamento agora |
|------|---------------------|
| `warn(...)` | escreve `Lua warning: <args concatenados>` em stderr; `@on`/`@off` controlam; começa **desligado** (igual ao interpretador de referência, que só imprime depois de `@on` ou com `-W`); qualquer `@...` desconhecido é engolido; argumento que não é string nem número levanta erro mesmo com avisos desligados |
| `coroutine.close(co)` | `true` para coroutine suspensa ou nunca iniciada (e ela vira `dead`); `false, erro` para coroutine morta por erro (uma vez só); erro `cannot close a running coroutine` e `cannot close a normal coroutine` nos dois casos em que a referência recusa |
| `debug.setcstacklimit(n)` | valida o argumento e responde sempre `200`, sem armazenar nada: é o que a 5.4.3+ faz (limite menor de pilha C é primitiva de crash) |
| `__name` | `tostring` passa a usar o `__name` da metatabela (`MyType: 0x...`); `__name` que não é string é ignorado; `__tostring` continua tendo prioridade |
| `collectgarbage("generational"/"incremental")` | aceitos, respondem `"incremental"` sempre (LuaJIT tem um coletor só) — PARTIAL declarado |
| `error(nil)` | nada a fazer: a referência mantém `nil` como objeto de erro, e o fork já se comportava assim; o item do plano supunha string e foi corrigido na matriz |

### O detalhe que quase virou bug

`__name` é lido de dentro de `lj_strfmt_obj()`, que também serve `lj_strfmt_pushvf()`
(mensagens de erro e `string.format`). Duas armadilhas, registradas em
`05-pending.md` e no log de erros: (1) não se pode usar o buffer temporário
(`G(L)->tmpbuf`), porque `lj_strfmt_pushvf` já o está segurando — a montagem usa um
`SBuf` próprio; (2) `lj_tab.h` precisa estar incluído, senão `lj_tab_getstr` é
declarada implicitamente, o ponteiro devolvido é truncado para `int` e o processo
morre ao ler o valor. O segundo custou uma sessão de depuração sem gdb.

### Medição

Bench comparado no mesmo minuto com o binário da `compat-4` (mesma máquina, 3
execuções cada): numérico 13,55–13,63 ms contra 13,55–13,59 ms, `#t` 1,19–1,20
contra 1,19–1,20, chamadas 2,40–2,41 contra 2,40–2,43. Sem regressão. Os números
absolutos mudaram em relação à etapa 4 (lá: 14,36 / 0,69 / 1,41) porque o sandbox
foi recriado entre as medições — por isso a comparação válida é lado a lado, não
entre turnos.

## Etapa 6 — variáveis to-be-closed (concluída)

### O que entrou (ADR-020)

| item | comportamento agora |
|------|---------------------|
| `local x <close> = v` | registra o slot no novo opcode `BC_TBC`; `nil` e `false` são aceitos sem `__close` |
| `__close(o, err)` | chamado na saída do bloco: fim normal (`err = nil`), `break`, `goto`/`continue`, `return` e unwinding de erro (`err` = erro pendente), sempre em ordem inversa de declaração |
| erro dentro de `__close` | substitui o erro pendente e é o que sai do `pcall`/do processo; não derruba o interpretador |
| valor sem `__close` | `variable 'x' got a non-closable value`, com a posição da declaração, na hora da declaração |
| `coroutine.close(co)` | fecha o que a coroutine suspensa deixou pendente; `false, erro` se um `__close` falhar |
| `local x <const> = v` / `<close>` | constantes: atribuir é erro de compilação |
| `return f()` em escopo com `<close>` | não é tail call (a referência fecha depois do retorno do chamado) |

### Como foi validado

* `test/cases/54_tbc.lua` — 22 testes, e o **mesmo arquivo passa no binário de
  referência** (Lua 5.4.9): `lua54 test/run.lua cases/54_tbc.lua`.
* Sondas diferenciais (`/tmp/dev1..3.lua`, `s6b.lua`) comparadas linha a linha
  com a 5.4: saída idêntica, exceto os dois desvios declarados abaixo.
* `make test`: **216 casos (432 execuções), todos passando**, JIT ligado e
  desligado. (O número subiu para 217 casos na etapa 6b, com o caso de `size_t`
  separado; ver o resumo no topo.)
* `make bench` contra o binário da `compat-5`: laço numérico 13,55 ms (lá
  13,55), `#t` 1,19 (1,19), chamadas 2,39 (2,39), `pairs` 3,24 (3,21) — sem
  regressão; o fast path do `UCLO` pula a chamada C quando não há upvalue nem
  variável pendente.

### Dois bugs que só a comparação com a referência pegou

1. **`repeat` não fechava por iteração.** Sem upvalues, o parser fechava o
   escopo interno só no caminho de saída; o `JMP` de volta ao topo do laço
   pulava o `UCLO`, e as duas iterações acabavam fechando *o mesmo slot* no fim
   (`f1/nil f1/nil` em vez de `f0/nil f1/nil`). Correção: `repeat` usa o
   caminho ramificado quando o escopo tem `FSCOPE_CLOSE` (upvalue **ou** TBC).
2. **`return f()` virava tail call** e fechava as variáveis antes da hora
   (`c/nil d/nil` em vez de `d/nil c/nil`). Correção: `parse_return` recusa a
   tail call quando `fs_hastbc(fs)`.

### Desvios declarados (medidos, não supostos)

| caso | referência 5.4 | este fork |
|------|----------------|-----------|
| `coroutine.running()` dentro de `__close` chamado por `coroutine.close` | roda na coroutine (`false` para "é a main") | roda na thread corrente (`true`) |
| `coroutine.yield` dentro de `__close` no fim normal de escopo | permitido | `attempt to yield across C-call boundary` |

Os dois vêm de o fechamento entrar na VM por uma chamada C (`lj_state_close`) e
de `coroutine.close` reaproveitar a thread corrente; corrigir exige um caminho
de retomada próprio para `__close`. Ficam registrados em `05-pending.md`.

### Cobertura de arquiteturas

`BC_TBC` e o novo `BC_UCLO` foram escritos nas seis dasc (`x64`, `x86`, `arm`,
`arm64`, `mips`, `mips64`, `ppc`). Nesta etapa só **x86-64** foi construído e
testado; a construção e a execução das demais arquiteturas é o assunto da etapa
6b, logo abaixo.

## Etapa 6b — arquiteturas `arm`, `arm64` e `ppc` (concluída)

**O que estava quebrado.** As três `.dasc` fora do x86 não geravam assembly desde
a etapa 4: a linha `|  ||vk = ((int)op - BC_ADDVN) / (BC_ADDNV-BC_ADDVN);` levava
dois *swallows* (`|  `) antes do `||`, então o DynASM via `||vk = …` como uma
instrução e abortava a geração com `unknown statement`. O `||` dentro de corpo
de macro é suportado — `doline` do `dynasm.lua` testa o segundo `|` antes de
qualquer `echo`/strip —, de modo que a correção foi apagar o *swallow*: uma
linha em cada arquivo. `mips`/`mips64` já geravam e continuam gerando.

**O que a compilação cruzada encontrou.** Sete defeitos que o x86-64 escondia,
todos em código deste fork:

1. `lj_ffrecord.c` chamava `lj_vm_floor` sem `#include <math.h>`; em ppc/arm64
   (e mips soft-float) `lj_vm.h` mapeia esse nome para a `floor` da libc, então
   o arquivo só compilava em x86, onde existe o ajudante em assembly.
2. `BC_IDIV` do `arm64` e do `ppc` saltava para o caminho de metamétodo com
   `RB`/`RC` ainda não decodificados (`arm64`) ou ainda em bytes de deslocamento
   (`ppc`): todo `//` morria com endereço inválido.
3. `BC_TBC` das três arquiteturas chamava `lj_state_tbcopen()` sem gravar
   `BASE` em `L->base`; o ajudante levanta erro e reconstrói `L->top` a partir
   de `L->base`, que o interpretador não mantém atualizado.
4. `math.type`, `math.tointeger` e `string.format("%q", n)` decidiam por
   `tvisnum()`, que é **falso** para o subtipo inteiro de 32 bits
   (`LJ_DUALNUM`): em arm64 `math.type(3)` respondia `nil`, `math.ult(1, 2)`
   recusava os próprios argumentos e `%q` de um número saía entre aspas.
   O build x86-64 deste fork é *single-number* e escondia isso — ver ADR-021.
5. `utf8.char` estreitava o argumento para `lua_Integer` (largura de ponteiro)
   antes de checar a faixa: em 32 bits, `utf8.char(0x80000000)` virava `0` e era
   aceito.
6. `string.pack("<s4", s)` calculava o limite com `(size_t)1 << 32`: deslocamento
   indefinido quando `size_t` tem 32 bits, que rejeitava qualquer string.
7. Dois testes presumiam plataforma de 64 bits (`size_t` de 8 bytes) e um
   helper de `warn` tratava um interpretador filho que não consegue iniciar
   como "sem saída" em vez de "sem interpretador".

**Como foi validado.**

| alvo | build | suíte (medida na 6b, 434 execuções) | onde |
|------|-------|-------|------|
| x86-64 | nativo | 434/434 (JIT ligado e desligado) | `make test` local |
| arm64 | nativo (`ubuntu-24.04-arm`) | 434/434 | job `arm64-native` |
| arm (32 bits) | cruzado `gcc-arm-linux-gnueabihf` | 434/434 sob `qemu-arm-static` | job `qemu (arm)` |
| ppc (32 bits) | cruzado `gcc-powerpc-linux-gnu` | **bloqueada**: o emulador aborta com instrução que não decodifica (`0xfc17048e`), com e sem JIT, no código do próprio sysroot | job `qemu (ppc)`, pendência em [`05-pending.md`](05-pending.md) |

Além da suíte, a geração e a montagem foram verificadas arquivo a arquivo: as
seis `.dasc` geram `lj_vm.S`, cada uma expõe os **108** `lj_BC_*` do `BCDEF`, e
`arm64`, `arm` e `ppc` ligam o binário completo (asm + C) com o `zig cc` como
compilador cruzado local. O ppc fica com a validação de *build* e de
interpretador pendente de execução.

**O que mudou no CI.** `.github/workflows/multiarch.yml` passa a construir e
rodar a suíte em arm64 nativo e, num contêiner Debian (que ainda tem `gcc` cruzado
para ppc 32 bits, ausente no Ubuntu), em `arm` e `ppc` sob `qemu-user-static`. O
compilador de 32 bits para o `buildvm` do host vem de `gcc-i686-linux-gnu`: pedir
`gcc-multilib` conflita com todo compilador cruzado arm hard-float do arquivo.

## Etapa 6c — auditoria de débitos e documentação de continuidade (concluída)

**O que existe agora.** Nenhuma funcionalidade nova: a etapa catalogou o que
está improvisado, provisório ou incompleto, com evidência reproduzível, e
produziu a documentação que permite continuar o projeto sem histórico de
conversa.

* [`../audit/technical-debt.md`](../audit/technical-debt.md) — 50 débitos com
  identificador estável, localização (`arquivo:linha` no commit `e50b019`),
  origem, categoria, evidência, impacto, alternativas com custo/risco,
  recomendação e condição de encerramento; mais 5 hipóteses marcadas e uma
  tabela de verificações que **não** confirmaram débito.
* [`../README.md`](../README.md) — porta de entrada única, com o mapa de "que
  documento responde o quê".
* [`../architecture.md`](../architecture.md), [`../semantics.md`](../semantics.md),
  [`../interfaces.md`](../interfaces.md), [`../build.md`](../build.md),
  [`../operations.md`](../operations.md) — arquitetura e fluxos, regras de
  semântica entre versões, contratos e invariantes, compilação por arquitetura,
  operação e recuperação de falhas.
* [`../audit/6c-report.md`](../audit/6c-report.md) — relatório da etapa:
  contagens por origem/categoria/criticidade, os dez itens mais importantes,
  o que foi confirmado, o que ficou como hipótese e o que foi corrigido.

**Três defeitos de medição/documentação encontrados e corrigidos** (os únicos
commits de código da etapa, porque a contagem reconciliada era critério de
aceite):

1. `test/tools/inventory.lua` registrava quatro verificações duplicadas desde a
   etapa 4 (`LUA53-IDIV`, `LUA53-TABLE-MOVE`, `LUA53-MATH-RANDOM`,
   `LUA53-MATH-TYPE`). A matriz contava 91 linhas para 87 verificações, e o
   "55 OK" publicado nas etapas 5, 6 e 6b estava inflado. Agora: 87/52/6/29.
2. Os documentos chamavam 434 **execuções** de "434 casos"; são 217 casos
   rodados nos dois modos.
3. Quatro textos descreviam o código errado: o cabeçalho do `multiarch.yml`
   (dizia `gcc-multilib`/`HOST_CC="gcc -m32"`, hoje é `gcc-i686-linux-gnu`), o
   comentário de `compat_coroutine_reset` (dizia que `<close>` não existia), e
   duas afirmações de `05-pending.md` (limite de 7 na cadeia de `__call`, fast
   path do `UCLO` só em x86/x64) que o código desmente.

**Validação feita na etapa.** Clone limpo seguindo só a documentação: `make` +
`make test` (434/434) + `make inventory` sem diferença. Builds extras: GC64
(434/434), ASan (434/434, sem relatório), e as três flags `LUAJIT_DISABLE_*`
(compilam, suíte falha — DEBT-024). Um dump de bytecode gerado pelo binário da
base `b82d612` foi carregado pelo binário atual e **derrubou o processo** —
DEBT-001, o item crítico do catálogo.

## Etapa 6d — fila do catálogo: bytecode e gate de CI (concluída)

**O que existe agora.** Os quatro primeiros itens da fila recomendada pelo
catálogo, cada um fechado pela condição de encerramento dele:

1. **DEBT-001 (crítica)** — `BCDUMP_VERSION` de `2` para `0x80`
   (`src/lj_bcdump.h:47`) e cinco casos em `test/cases/regression/08_bcdump.lua`
   que fixam o formato: dois dumps reais de antes do bump (fork `e50b019` e
   upstream `b82d612`) embutidos em hex precisam ser recusados com
   `cannot load incompatible bytecode`; um dump atual com o byte de versão
   forçado de volta a `2` também; e duas idas e voltas (com e sem `strip`).
   Controle negativo: com a versão de volta em `2`, três dos cinco casos falham.
2. **DEBT-039 e DEBT-044** — `.github/workflows/ci.yml`, job `x86-64`: build,
   `make compat` e comparação da matriz regerada com a commitada, a cada push.
3. **DEBT-040** — o ppc continua não bloqueante, mas o estado dele vai para
   `$GITHUB_STEP_SUMMARY`, com `::warning::` e `suite.out`/`trace.txt` como
   artifact; o arm64 publica a própria linha. Registro mantido: **pendente e não
   resolvido**.
4. **DEBT-048** — job `clean-clone`, que clona o commit e roda os três comandos
   de [`../operations.md`](../operations.md) §7, falhando se a árvore não ficar
   limpa.

5. **DEBT-024** — as três flags `LUAJIT_DISABLE_*` ficam e a suíte aprende a
   pular o que o build desligou (ADR-026): `H.needs(feature|{features})` marca os
   casos, `test/run.lua` sonda as doze superfícies e imprime cada pulo como
   `# SKIP LUAJIT_DISABLE_<X> removes <feature>`; job `flags` do `ci.yml` roda
   um build por flag (`make clean && make XCFLAGS=-D<FLAG>`) e reprova em
   falha, contagem fora do documentado ou pulo sem motivo. Medido: 52LIB **38**
   pulos, 52META **32**, 54LIB **32**, zero falhas; `test/cases/00_flags.lua`
   fixa que cada flag remove o grupo inteiro ou nada.
6. **DEBT-025** — `make asan` (receita de [`../build.md`](../build.md) §5 como
   alvo, com `make clean` embutido) e job `asan` no `ci.yml`: 450/450, exit 0,
   sem relatório.

**Números** (no commit de fechamento da 6d; hoje a suíte tem 230 casos / 460
execuções por causa dos cinco casos da etapa 7). 225 casos, 450 execuções (JIT
ligado e desligado), verdes; matriz
inalterada em 87 verificações (52 OK, 6 partial, 29 absent) — nem o bump de
bytecode nem os portões mudam comportamento observável por sonda. GC64 450/450,
ASan 450/450 e as três flags 412/418/418 com 38/32/32 pulos, zero falhas.
Runs `52270939247` (ci: `x86-64`, `flags` ×3, `asan`, `clean-clone`) e
`52270939185` (multiarch: arm64, arm, ppc) verdes.

**Detalhe que o formato obriga.** Qualquer mudança futura na tabela de opcodes
ou no layout do dump tem de subir o último byte da versão outra vez: os fixtures
de `08_bcdump.lua` passam a ser "dump de duas gerações atrás" e continuam
válidos, porque o teste exige recusa, não aceitação (ADR-024).

## Etapa 7 — linguagem 5.5 (em andamento)

**Feito até aqui.** A etapa exige, antes de qualquer mudança no parser, teste
contra código antigo. A evidência está em
[`../audit/7-evidence.md`](../audit/7-evidence.md), medida contra a **Lua 5.5.1**
de referência (tag `v5.5.1` do espelho `github.com/lua/lua`, commit `7579fc9`,
`make all`, `-v` = `Lua 5.5.1`):

1. **`global` não é palavra reservada.** Em 5.5, `local global = 1`, `global = 1`,
   `t.global`, `f(global)`, `t:global()` e `for global = 1, 2` continuam válidos.
   O que muda é o comando `global Nome…` / `global *` (hoje erro de sintaxe) e,
   em chunks que usam uma declaração, o modo "todos os globais declarados".
   Cinco casos novos em `test/cases/regression/09_ident_global.lua` fixam a
   parte que não pode quebrar; três deles também rodam e passam sob a 5.5.1.
2. **A variável de controle do `for` é a única quebra real.** A referência
   recusa **compilar** `for i = 1, 3 do i = i + 10 end` com `attempt to assign to
   const variable 'i'`, e recusa o arquivo de teste inteiro do fork. Decisão em
   ADR-027: a regra entra atrás de `LUAJIT_ENABLE_LUA55COMPAT`, desligada por
   padrão.
3. **`table.create(n [, m])`** medido: inteiro ≥ 0, segundo argumento opcional,
   um resultado, `#` = 0; `2.5` → `number has no integer representation`,
   `-1` → `out of range`.

**Parte 1 entregue: `global` no parser.** Comando contextual (`global Nome…`,
`global *`, `<const>`), modo estrito por protótipo que começa na declaração e
vale para os protótipos aninhados compilados depois, e três mensagens com o texto
da referência. O bytecode de `global a, b = e1, e2` é o de `a, b = e1, e2`, então
não há rastro no dump nem no gravador de traços (`test/cases/55_global.lua`,
20 execuções; `test/tools/refprobe/scope.lua` para o diferencial). Dois desvios
declarados: sem checagem de runtime de "já definido" (DEBT-051) e declaração
duplicada no chunk falhando em compilação em vez de execução. `setfenv`,
`string.dump` e JIT medidos (§5.1 de [`../audit/7-evidence.md`](../audit/7-evidence.md)).

**Números da parte 1.** 240 casos, 480 execuções, verdes (20 execuções novas);
matriz em 87 verificações (53 OK, 7 partial, 27 absent) — `LUA55-GLOBAL-KW`
passou a PARTIAL e `LUA55-GLOBAL-RESERVED` saiu: a 5.5 não reserva a palavra,
então a lacuna que ela descrevia não existia; no lugar entrou
`LUA55-GLOBAL-CONST`. Catálogo em 51 itens (41 abertos, 10 fechados) com
DEBT-051.

**Parte 2 entregue: `table.create`.** `src/lib_table.c` ganhou
`table_create_checkint` (as duas condições de `tcreate` do `ltablib.c`:
representação inteira de 64 bits e teto `INT_MAX`) e `LJLIB_CF(table_create)`
registrado pelo `libdef` comum; `src/lj_errmsg.h` ganhou `AOUTRANGE`
(`"out of range"`), porque nenhuma mensagem existente tem o texto da referência.
O probe `test/tools/refprobe/table_create.lua` tem 28 casos e a saída é **byte a
byte idêntica** nos dois binários; o único ajuste é o nome da função na
mensagem, que sai `'?'` quando a chamada passa por um frame Lua — desvio
anterior à etapa, medido no commit base, registrado como DEBT-052 (chamada
direta imprime `'create'`, com o texto da referência). A pré-alocação foi medida
(781,3 KB no fork, 879,0 KB na referência, para 100000 slots) e fixada na suíte
com limiar folgado. Casos em `test/cases/55_table_create.lua` (9 casos, 18
execuções); decisão em ADR-028.

**Números da parte 2.** 249 casos, 498 execuções, verdes (18 execuções novas);
matriz em 87 verificações (54 OK, 7 partial, 26 absent) — `LUA55-TABLE-CREATE`
passou de ABSENT a OK com sonda de contrato. Catálogo em 52 itens (42 abertos,
10 fechados) com DEBT-052. Builds medidos: nativo 498/498, GC64 498/498,
`LUAJIT_DISABLE_LUA52LIB` 460 (38 pulos), `52META` 466 (32), `54LIB` 466 (32),
zero falhas em todos.

**Parte 3 entregue: a flag e o `for` somente leitura.** `LUAJIT_ENABLE_LUA55COMPAT`
→ `LJ_55COMPAT` em `src/lj_arch.h`, desligada por padrão; o parser marca
`VSTACK_RO` na variável visível do `for` numérico e na primeira do genérico, e o
erro sai do `var_assign` que já existia, com o texto da referência
(`attempt to assign to const variable 'i'`). **Nenhum bytecode muda**: o dump de
um laço é idêntico entre as duas builds. Os casos de atribuição saíram de
`regression/09_ident_global.lua` para `regression/10_for_assign.lua` (o 09 não
carregaria com a flag), com os trechos em strings compiladas em tempo de
execução: o arquivo roda nos três runtimes — fork padrão 8/8, fork com a flag e
5.5.1 com 6 passando e **os mesmos 2 pulos**, um por modo de JIT, com a flag
nomeada no motivo. O job `flags` do CI ganhou o item com `skipped: 2` pinado.
Matriz: `LUA54-FOR-READONLY` passou a PARTIAL (a superfície existe atrás da
flag; com a flag a sonda devolve OK). Decisão e medições: ADR-029 e
[`../audit/7-evidence.md`](../audit/7-evidence.md) §5.3.

**DEBT-051 avaliado e mantido.** A checagem de execução de `global 'x' already
defined` exigiria um opcode novo — a própria PUC-Rio criou `OP_ERRNNIL` para
isso —, e o último opcode deste fork custou 29 arquivos/+1051 linhas com os sete
back-ends, sem execução em x86/mips/mips64. Fora da regra de "checagem local
barata": desvio mantido, `LUA55-GLOBAL-KW` continua PARTIAL, item aberto com
custo medido (§5.4).

**`make bench` antes/depois.** Quatro cargas novas (parser, laço interpretado,
`//` e `<close>` protegidas por string para o arquivo rodar em builds antigas):
parte 1 custa ~2 % na compilação e nada na VM; parte 3 fica no ruído (§5.5).

**Números do fechamento.** 252 casos, 504 execuções, verdes; build com
`LUAJIT_ENABLE_LUA55COMPAT` 502 passando e 2 pulos declarados; as três
`LUAJIT_DISABLE_*` em 466 (38 pulos), 472 (32) e 472 (32); GC64 504/504;
`make asan` 504/504. Matriz 87 verificações (54 OK, 8 partial, 25 absent);
catálogo 53 itens (43 abertos, 10 fechados), com **DEBT-053** crítico aberto.

**O que falta.** Publicar a release `compat-7` e atacar o DEBT-053. Ficam para
depois, por decisão: `collectgarbage("param")` e o limite de cadeia `__call`
(itens da 5.5 que a etapa não cobriu, ainda ABSENT na matriz).

## Medições

`make bench` (`test/tools/bench.lua`), mediana de 5 execuções, cada uma já o
melhor de 5, sandbox x86-64, JIT ligado. A tabela completa, com as cargas novas
e a leitura, está em [`../audit/7-evidence.md`](../audit/7-evidence.md) §5.5:

| carga | `b82d612` | `79284c6` | `compat-7` | razão |
|-------|-----------|-----------|------------|-------|
| compile small chunk | 6,443 ms | 6,562 ms | 6,592 ms | 1,023 |
| numeric loop | 13,630 ms | 13,745 ms | 13,619 ms | 0,999 |
| numeric for, interpreter | 1,176 ms | 1,178 ms | 1,180 ms | 1,003 |
| function calls | 2,400 ms | 2,472 ms | 2,399 ms | 1,000 |
| close per iteration (JIT off, DEBT-053) | — | — | 0,51 ms | — |

Leitura: a única carga que se moveu foi a de compilação (+2 %, custo da
checagem contextual de `global` da parte 1); nenhum caminho de VM mudou, e a
parte 3 não moveu nada fora do ruído. Números absolutos são deste sandbox.

## Etapa 8 — DEBT-053 e nomenclatura (concluída)

**O que existe agora.**

* `src/lj_bc.h` — `BC_TBC` saiu do fim da tabela e ficou **antes** dos
  cabeçalhos de função (`BC_TBC` 107 → 99; `BC_FUNCF..BC_FUNCCW` 99..106 →
  100..107; `BC__MAX` continua 108), com
  `LJ_STATIC_ASSERT((int)BC_TBC < (int)BC_FUNCF)` guardando a regra. Era a
  causa do DEBT-053: o despachante só dá casa na tabela estática a opcodes
  abaixo de `BC_FUNCF`, e durante a gravação o `BC_TBC` era redespachado como
  chamada, corrompendo a moldura viva.
* `src/lj_bcdump.h` — `BCDUMP_VERSION` 0x80 → **0x81** (a tabela de opcodes
  mudou; dumps de `compat-3b`..`compat-7` com `<close>` passam a ser
  recusados).
* `test/cases/regression/11_close_jit.lua` — 8 testes novos, nos dois modos:
  `nil`, `false`, objeto reutilizado, objeto novo por iteração, `<close>` na
  função chamada, ordem de fechamento, erro pendente no laço quente e o
  gravador depois do traço abortado. Contraprova: o mesmo arquivo derruba o
  runner por SIGSEGV na árvore anterior.
* `test/cases/regression/08_bcdump.lua` — fixture nova (dump 0x80 de 94 bytes
  com `<close>`) que precisa continuar sendo recusada, e o caso "dump atual com
  o byte de versão antigo".
* `test/tools/bench.lua` — a carga de `<close>` voltou a rodar com o JIT no
  modo escolhido pelo chamador.
* Nomenclatura: títulos das sete releases anteriores renomeados no formato de
  três blocos (tag e anexos intactos), `tools/packaging/make-deb.sh` e
  `.github/workflows/release.yml` com os dois esquemas de tag,
  `tools/packaging/check-deb-versions.sh` provando a ordem no dpkg, e a tabela
  de correspondência em [`../releases/README.md`](../releases/README.md).

**Números do fechamento.** 262 casos, 524 execuções, verdes; builds de flag em
486 (38 pulos), 492 (32) e 492 (32); `LUAJIT_ENABLE_LUA55COMPAT` com 522 (2
pulos); GC64 524/524; `make asan` 524/524. Matriz 87 verificações (54 OK, 8
partial, 25 absent), **inalterada**. Catálogo 53 itens (42 abertos, 11
fechados), **nenhum item crítico aberto**. Bench: nenhuma carga se moveu fora
do ruído (0,99–1,02 contra a `compat-7`). Evidência completa em
[`../audit/8-evidence.md`](../audit/8-evidence.md).

**Desvios declarados.** Dumps de versão 0x80 são recusados (não há migração:
regravar com a build nova); a ordem Debian do esquema antigo (`2.1.compat7-1`)
é **maior** que a do esquema novo, então instalar por cima de um pacote antigo
é *downgrade* para o dpkg; nada foi medido em arm/arm64/ppc nesta etapa.

## Etapa 13 — fila do inventário de forks, itens 1 a 3 (concluída)

A etapa executou os três primeiros itens da fila recomendada em
[`../inventory/forks.md`](../inventory/forks.md) §8, na ordem em que ela os
coloca, **um por vez**: cada um fechou com a própria prova e contraprova e
nenhum dependeu do seguinte. Nada foi importado além do que estes três itens
pedem, e a `v2.1` continua no `b82d612`.

**1. DEBT-054 — `math.floor`/`math.ceil` mudavam o sinal do zero dentro de um
traço.** Era a única alegação de **defeito** do inventário ainda não decidida
(MAD, `aecfd466`). O caso `test/cases/regression/13_math_round_sign.lua` foi o
que decidiu: rodando no job `arm64-native` ele reproduziu a alegação **e** achou
uma segunda divergência, independente, no job `qemu (arm)`.

* `arm64`: `floor(-0): interpreter -0 (1/r = -inf), trace 0 (1/r = inf)` — o
  gravador estreitava para inteiro onde a função rápida da arquitetura devolve
  número.
* `arm`: `interpreter sum inf (1/s = 0), trace sum nan (1/s = nan)` — o `NaN` é
  a assinatura de uma soma que misturou `+inf` e `-inf`. Causa: o atalho
  `num(int(x)) ==> x` de `lj_opt_fold.c`, válido para todo inteiro **menos**
  `-0.0`, apagava o sinal que o estreitamento tinha posto.

Correção em duas partes (`LJ_FPRND_NARROW` em `src/lj_arch.h` e a guarda do
atalho em `src/lj_opt_fold.c`), sem tocar nas funções rápidas de nenhuma
arquitetura. Contraprova: os dois jobs ficam vermelhos no `52d30b7c6` e verdes
aqui; localmente, no x86-64 em modo dual
(`XCFLAGS="-DLUAJIT_NUMMODE=2"`), o laço alternado sai `inf`/`inf` depois e
`inf`/`nan` antes. Custo: **binário idêntico** (613.976 bytes) e nenhuma
mudança no build padrão x86-64, onde `LJ_DUALNUM` é falso.

**2. `lua_resetthread` (API C da 5.4, item 2).** 54 linhas em `src/lj_api.c`,
uma mensagem e uma declaração; `coroutine.close()` não mudou. Prova diferencial
em [`../../test/tools/refprobe/resetthread.c`](../../test/tools/refprobe/resetthread.c),
compilado contra o Lua 5.4.9 e contra esta árvore: as saídas coincidem nas cinco
primeiras linhas de resultado e o caso 6 (recusa de resetar a thread corrente,
fork-only) prova a divergência declarada. O caso `test/cases/54_resetthread.lua`
leva o mesmo contrato para todas as arquiteturas do CI, pela API C do próprio
binário. Duas divergências deliberadas, em ADR-045 e na linha
`LUA54API-RESETTHREAD` da matriz: `__close` roda na thread chamadora (como
`coroutine.close`, DEBT-007) e resetar a thread corrente é recusado.

**3. Limite de upvalues 60 → 120 (item 3).** Uma linha em `src/lj_def.h`,
abaixo do teto de 127 que o gravador impõe na prática. Custo medido: binário
idêntico; nada muda para quem usa menos de 60 upvalues (o limite é do parser, não
aloca nada); um `string.dump` com 120 upvalues mede 4.675 bytes contra 2.310 com
60. Caso `test/cases/regression/14_upvalue_limit.lua` (4 testes, dois modos):
no limite compila, carrega 120 upvalues e roda em traço; um acima é recusado com
o número na mensagem; o limite viaja no bytecode.

**Números do fechamento.** 321 casos, 642 execuções, verdes nos dois modos.
Matriz 89 verificações (61 OK, 6 partial, 22 absent), uma linha nova. Catálogo
54 itens (4 abertos, 50 fechados), **nenhum P1 aberto**. `make compat` verde
(`test`, `inventory`, `docscheck`, `debtcheck`, `runnertest`).

**Desvios declarados.** O *tipo* do resultado de `math.floor` em `arm64`
continua divergente por desenho do modelo de número (lá o interpretador devolve
número onde os outros alvos devolvem inteiro); o caso fixa valor e sinal do
zero, não o tipo. `mips`/`mips64` não são executados por nenhum job
(DEBT-036/037). A leitura de bytecode continua sem checar o limite de upvalues,
como antes: um dump feito à mão pode carregar mais de 120. `LUA54-ISTAILCALL`
segue ABSENT e os 6 PARTIAL não mudaram.

## Etapa 14 — fila do inventário de forks, item 4: `table.clone` (concluída)

Item 4 da §8 do inventário, isolado como os anteriores: uma função nova, um
caso, uma sonda. É a primeira **extensão de fork** da fila — `table.clone` não
existe em nenhuma versão de referência do Lua —, então ela não entra na matriz e
o registro é o da ADR-046.

**O que entrou.** `src/lj_tab.c` ganhou `lj_tab_clone()`, que compartilha o
duplicador com `lj_tab_dup()` (o do `BC_TDUP`) por um parâmetro: a cópia de
template marca valor de tabela na parte hash como chave morta, a cópia de
execução tem de preservar o valor. `src/lib_table.c` registra a função como
submódulo pré-carregado (`require "table.clone"` devolve a função e o campo
aparece em `table` depois), igual a `table.new`/`table.clear` e à origem.
`src/lj_ffrecord.c` + `src/lj_ircall.h` gravam a chamada dentro do traço
(`IRCALL_lj_tab_clone`, com `L` no argumento porque a cópia aloca).

**Prova diferencial.** `test/tools/refprobe/table_clone.lua` roda **igual** sob o
fork do OpenResty compilado do `refs/remotes/fork/openresty_luajit2`
(`617f1183`, LuaJIT 2.1.1796874287) e sob esta árvore: 13 linhas idênticas,
cobrindo cópia rasa, metatabela **não** copiada, conteúdo de parte array e hash,
tabela vazia, valor de tabela na parte hash, independência da cópia, mensagens de
erro de argumento, o campo `table.clone` depois do `require` e um laço quente.
O caso `test/cases/ext_table_clone.lua` fixa os mesmos pontos na suíte (8
testes, dois modos, todas as arquiteturas do CI), incluindo "o traço compila e o
resultado é o mesmo com o JIT ligado e desligado".

**Números do fechamento.** 329 casos, 658 execuções, verdes nos dois modos.
Matriz **inalterada** (89 verificações: 61 OK, 6 partial, 22 absent — extensão de
fork não vira linha, ADR-046). Catálogo **inalterado** (54 itens, 4 abertos,
nenhum P1). `make compat` verde.

**Desvios declarados.** Nenhum em relação à origem: as 13 linhas da sonda batem.
A mensagem de erro de argumento sai com `'?'` no nome da função, que é o
DEBT-052 (desvio declarado na etapa 10) e vale igual na origem. `table.clone`
não copia a metatabela — é o comportamento da origem, medido, não um esquecimento.

## Etapa 15 — fila do inventário de forks, item 5: `table.nkeys` e `table.isempty` (concluída)

Item 5 da §8, a segunda extensão de fork da fila, nos mesmos arquivos do item 4
(ADR-046: biblioteca, caso e sonda; sem linha de matriz).

**O que entrou.** `lj_tab_nkeys()` conta chave da parte array e da parte node
(buraco não é chave, então não é `#`) e `lj_tab_isempty()` é a mesma pergunta
parando na primeira chave; as duas em `src/lj_tab.c`, com as declarações no
cabeçalho. A gravação em traço tem uma diferença entre elas que importa:
`nkeys` é uma chamada de C no traço (`IRCALL_lj_tab_nkeys`), porque o número pode
mudar a qualquer momento; `isempty` **calcula a resposta no momento da gravação**
e mantém a chamada em tempo de execução como guarda contra ela, então um traço
gravado com a tabela vazia sai do traço assim que a tabela ganha uma chave.

**Prova diferencial.** `test/tools/refprobe/table_count.lua` roda **igual** sob o
fork do OpenResty compilado (`refs/remotes/fork/openresty_luajit2`,
LuaJIT 2.1.1796874287) e sob esta árvore: 15 linhas idênticas — buracos × `#`,
as quatro formas de tabela (vazia, só array, só hash, mista), tabela que perde
chaves, valor `false` que conta como chave, mensagens de erro de argumento, o
campo depois do `require` e um laço quente.

**Contraprova da guarda.** O caso `test/cases/ext_table_count.lua` (8 testes,
dois modos) fixa o contrato e mais dois casos de traço: "isempty sai do traço
gravado numa tabela vazia quando ela ganha chave" e "nkeys acompanha a tabela que
cresce". Sem a guarda no gravador (`emitir(IRTGI(IR_NE/IR_EQ), trres, 0)`
removido), o primeiro **falha** (`not ok 7`) — a prova de que o caso exercita a
guarda e não só o caminho interpretado.

**Números do fechamento.** 330 casos, 660 execuções, verdes nos dois modos.
Matriz **inalterada** (89: 61 OK, 6 partial, 22 absent). Catálogo **inalterado**
(54 itens, 4 abertos, nenhum P1). `make compat` verde.

**Desvios declarados.** Nenhum em relação à origem: as 15 linhas da sonda batem,
inclusive as mensagens de erro (com o `'?'` do DEBT-052, igual na origem).

## Etapa 16 — fila do inventário de forks, item 6: `table.isarray` (concluída)

Item 6 da §8, a última das quatro `table.*` do OpenResty e a maior delas
(ADR-046: extensão de fork não vira linha de matriz).

**O que a sonda teve de decidir antes do código.** O nome sugere contiguidade, e
a origem **não** verifica contiguidade: como a parte array é indexada por
inteiro por construção, só a parte node é examinada, e a chave ali precisa ser
número inteiro. Consequências medidas no fork compilado e fixadas no caso:

* buraco não importa — `{[3]=3, [5]=5}` e `{"a", nil, true}` são arrays;
* chave zero e chave negativa inteira **também** não importam — `{[0]=0}` e
  `{[-1]=1}` são arrays (é regra sobre o tipo da chave, não sobre a posição);
* chave fracionária, string, booleana ou tabela derruba;
* tabela vazia é array, inclusive criada com capacidade de hash
  (`table.new(0, 20)`).

**O que entrou.** `lj_tab_isarray()` em `src/lj_tab.c` (o único ponto que exige
`<math.h>`, por `rint`), declaração no cabeçalho, `IRCALL_lj_tab_isarray`, o
gravador `recff_table_isarray` com a **mesma guarda** do `isempty`
(resposta calculada na gravação, chamada em tempo de execução como guarda) e o
registro como submódulo pré-carregado.

**Prova diferencial.** `test/tools/refprobe/table_isarray.lua` roda **igual** sob
o fork do OpenResty compilado (`refs/remotes/fork/openresty_luajit2`,
LuaJIT 2.1.1796874287) e sob esta árvore: **22 linhas idênticas**, cobrindo os
três exemplos da documentação da origem, buracos, chaves float integrais e
fracionárias, zero e negativas, as quatro famílias de chave não numérica, tabela
vazia com capacidade e a mensagem de erro de argumento.

**Contraprova da guarda.** Removendo o `emitir(IRTGI(IR_NE/IR_EQ), trres, 0)` do
gravador, `test/cases/ext_table_isarray.lua` (10 testes, dois modos) falha em
"a trace recorded on an array leaves it when a string key appears" (`not ok 10`);
com a guarda, os 20 testes passam.

**Números do fechamento.** 331 casos, 662 execuções, verdes nos dois modos.
Matriz **inalterada** (89: 61 OK, 6 partial, 22 absent). Catálogo **inalterado**
(54 itens, 4 abertos, nenhum P1). `make compat` verde.

**Desvios declarados.** Nenhum em relação à origem: as 22 linhas batem. O
comportamento de chave negativa/zero sendo "array" está **medido e fixado**, não
corrigido — mudá-lo seria divergir da origem sem motivo.

## Etapa 17 — fila do inventário de forks, item 7: `-bl` com constantes e `-bL` (concluída)

Item 7 da §8, o primeiro item da fila que é **só ferramenta**: nada em `src/*.c`
do núcleo, nada de comportamento de linguagem, nada na matriz (ADR-046).

**O que entrou.** Três superfícies, todas de depuração:

* `src/lib_jit.c` — `jit.util.funcbc(fn, pc [, lineinfo])` devolve um terceiro
  valor, a linha de origem de `lj_debug_line(pt, pc)`, quando o terceiro
  argumento é verdadeiro; sem ele (ou com 0 explícito) continua devolvendo dois;
* `src/jit/bc.lua` — `bckgc()` imprime as constantes de GC (`KGC`: string,
  proto e tabela) e as de número (`KN`) antes das instruções, e `bcline`/
  `bcdump` aceitam `lineinfo`, que prefixa cada instrução com `[linha]`;
* `src/jit/bcsave.lua` — a opção `-L` implica `-l` e repassa `lineinfo` para a
  lista; o uso anuncia a opção.

**Prova diferencial.** `test/tools/refprobe/bclist.lua` roda nas duas árvores
(fork compilado do OpenResty, `refs/remotes/fork/openresty_luajit2`, LuaJIT
2.1.1796874287) e compara nome de opcode, partes do modo, linha e aridade — não
a codificação numérica, que este fork renumerou na etapa 8. Resultado: **130
linhas no fork contra 127 na origem, com diferença só nas três linhas `KN 0 …`
da ADR-047**; `-bl` e `-bL` sobre `test/tools/refprobe/bclist_input.lua` saem
**idênticos** (25 linhas cada).

**Divergência declarada.** O laço das constantes de número da origem começa em
1, mas a tabela de números de um proto é indexada a partir de 0 — `funck(fn, 0)`
é válido e uma instrução `KNUM 0` o referencia. A origem omite essa constante da
lista (medido: `return 2^40, 1e300` imprime só a de índice 1, embora `KNUM 0 0`
resolva `2^40` na linha da instrução). Aqui o laço começa em 0: **ADR-047**, com
o caso fixando o contrato e a sonda mostrando a linha correspondente.

**Contraprova.** Tirando a chamada de `bckgc` e o `lineinfo and 1 or 0` do
`bcline`, `test/cases/ext_bclist.lua` (10 testes, dois modos) falha em **8
execuções** — as de KGC/KN e as de linha; restaurado, os 20 passam.

**Números do fechamento.** 341 casos, 682 execuções, verdes nos dois modos.
Matriz **inalterada** (89: 61 OK, 6 partial, 22 absent). Catálogo **inalterado**
(54 itens, 4 abertos, nenhum P1). `make compat` verde.

**Desvios declarados.** Um, o da ADR-047 (lista `KN` a partir do índice 0). O
resto da saída bate com a origem, inclusive o truncamento das strings longas em
40 caracteres com `~` e o escape de controle.

## Etapa 18 — fila do inventário de forks, item 8: `jit.prngstate` (concluída)

Item 8 da §8. Extensão de fork no namespace do `jit` (ADR-046: nada de matriz),
mas com uma diferença em relação aos itens 4 a 6: o contrato da origem **não** é
o commit de 11 linhas do inventário. O `8b510167` apenas devolvia um inteiro;
hoje a origem devolve a **tabela** com as quatro palavras de 32 bits do
`PRNGState`, partidas em metade baixa e metade alta, e aceita um inteiro ou uma
tabela de até oito elementos para trocar o estado. Foi esse contrato que a
sonda mediu e que a implementação copia.

**O que entrou.** O campo `PRNGState prng` no `jit_State` (`src/lj_jit.h`),
semeado de `g->prng` em `lj_trace_initstate` (`src/lj_trace.c`), a penalização
de bytecode passando a consumir `J->prng` (é o PRNG do compilador, não o
global), a mensagem `LJ_ERR_PRNGSTATE` em `src/lj_errmsg.h` e
`jit_prngstate` em `src/lib_jit.c`, com o ramo `#else` que devolve oito zeros
quando o build não tem JIT.

**Prova diferencial.** `test/tools/refprobe/jit_prngstate.lua` roda igual nas
duas árvores (fork do OpenResty compilado, LuaJIT 2.1.1796874287): **21 linhas
idênticas**, cobrindo a forma do retorno, a troca por inteiro, por par e por
oito elementos, tabela vazia, `nil`, o limite de 32 bits, as sete mensagens de
erro e o estado depois dos erros. Como o estado inicial é semeado do sistema, a
sonda só imprime valores depois de fixar um estado conhecido.

**Contraprovas (duas).** (a) Tirando `J->prng = g->prng` de
`lj_trace_initstate`, o estado nasce zerado e o caso falha em "o estado nasce
semeado do global_State" (`not ok 2`). (b) Trocando `J->prng = prng` por
`(void)prng` no `lib_jit.c`, a escrita deixa de acontecer e o caso falha em 8
execuções (as quatro de troca de estado, nos dois modos). Com as duas no lugar,
os 10 testes (20 execuções) passam.

**Números do fechamento.** 351 casos, 702 execuções, verdes nos dois modos.
Matriz **inalterada** (89: 61 OK, 6 partial, 22 absent). Catálogo **inalterado**
(54 itens, 4 abertos, nenhum P1). `make compat` verde.

**Desvios declarados.** Nenhum em relação à origem: as 21 linhas batem. A troca
do PRNG da penalização para `J->prng` muda **qual** fluxo aleatório o compilador
consome, não o resultado de programa nenhum — é consequência necessária da
função, e é o que a origem faz.

## Etapa 19 — fila do inventário de forks, item 9: `lua_hashstring` (concluída)

Item 9 da §8, a primeira entrada da fila que é **API C**: nada de comportamento
de programa Lua, nada na matriz (ADR-046). O contrato vem de
`tarantool/luajit` `b8587faf`, e a sonda mostrou que ele não atravessa as duas
árvores do mesmo jeito — daí a ADR-048.

**O que a sonda mediu antes do código.** `test/tools/refprobe/lua_hashstring.c`
é um programa compilado contra o `libluajit.a` de cada árvore (o
`tarantool/luajit` sai com `make -f Makefile.original`, porque a árvore usa
CMake). Ela tem três seções: `lua_hash` (sem semente), propriedades de
`lua_hashstring` e os valores de `lua_hashstring`. Seções 1 e 2 saem
**idênticas** nas duas árvores — 24 entradas, inclusive vazia, NUL embutido e
byte alto —, e a seção 3 **não**: na origem `lua_hashstring(s) == lua_hash(s)`
porque a tabela de strings de lá não tem semente; aqui a tabela é chaveada
(`LUAJIT_SECURITY_STRHASH` mais a semente do `global_State`), então o valor muda
de `lua_State` para `lua_State`. Com `-DLUAJIT_SECURITY_PRNG=0` a seção 3 fica
reproduzível; sem isso, muda a cada run.

**O que entrou.** `lua_hashstring()` em `src/lj_api.c` devolvendo `s->hash` — o
hash que a tabela desta árvore realmente usa — e `lua_hash()` como o algoritmo
sem semente da origem, com as duas declarações em `src/lua.h` (mais
`<stdint.h>`). O comentário de `lua_hash` diz, com essas palavras, que ele **não**
é o hash da tabela aqui.

**Prova diferencial.** Seções 1 e 2 da sonda: **idênticas** à origem
(tarantool/luajit `tarantool/master`), com a mesma tabela de 24 entradas usada
no caso. Seção 3: divergente por construção, declarada na ADR-048.

**Contraprovas (duas, ambas de estado).** (a) Fazendo `lua_hashstring` devolver
`lua_hash(...)` em vez de `s->hash`, o caso falha em 4 execuções — "o hash é
chaveado: dois estados dão hashes diferentes" e "`lua_hashstring` não é
`lua_hash` nesta árvore". (b) Zerando a semente em `lj_str_init`
(`g->str.seed = 0`), falham exatamente as mesmas 4. Com o código no lugar, os 8
testes (16 execuções) passam.

**Números do fechamento.** 359 casos, 718 execuções, verdes nos dois modos.
Matriz **inalterada** (89: 61 OK, 6 partial, 22 absent). Catálogo **inalterado**
(54 itens, 4 abertos, nenhum P1). `make compat` verde.

**Desvios declarados.** Um, o da ADR-048: `lua_hashstring` e `lua_hash` não
coincidem nesta árvore, ao contrário da origem. O resto do contrato é o da
origem, valor por valor.

## Etapa 20 — fila do inventário de forks, item 11: `thread.exdata` e `thread.exdata2` (concluída)

Item 11 da §8. É o maior dos itens da fila em superfície: dois campos novos no
objeto thread, duas funções de biblioteca, quatro funções de API C e dois campos
de IR. O contrato vem de `openresty/luajit2` — `c844a613` para `thread.exdata`,
`lua_setexdata` e `lua_getexdata`, e `341aded9` para `thread.exdata2`,
`lua_setexdata2` e `lua_getexdata2` —, e as duas metades exigem as mesmas três
coisas: guarda de `#if LJ_HASFFI` na gravação em traço (`5c78ddfd`) e aviso
próprio quando o `ffi` não está carregado.

**O que a sonda mediu antes do código.** Duas frentes, as duas contra a origem
compilada: `test/tools/refprobe/thread_exdata.c` (API C, ligado contra o
`libluajit.a` de cada árvore) e dois scripts que exercitam a biblioteca pelo
lado Lua. A saída do programa é **idêntica** nas duas árvores — nove linhas da
API C mais quatro da biblioteca —, e a dos scripts também, inclusive o texto do
erro de argumento (`bad argument #1 to '?' (cdata expected, got number)`) e o
do `ffi` não carregado (`ffi module not loaded (yet)`). A origem usada foi a
árvore em `6c78faaa`: o commit seguinte ao `341aded9`, que já traz as duas
metades e o conserto de `lua_resetthread`.

**O contrato, como ficou.** `require "thread.exdata"` (e `"thread.exdata2"`)
devolve uma função; sem argumento ela lê o ponteiro da thread corrente como
`cdata<void *>`, com argumento ela grava o ponteiro que estiver no **conteúdo**
de um cdata — por isso `ffi.new("uintptr_t", 0x...)` serve e um `char[8]` não —
e não devolve nada. Estado novo nasce com os dois nulos; a corrotina filha
**copia** os dois ponteiros da thread que a criou (`lj_state_new`), de modo que
gravar de um lado não muda o outro. Ler é compilável no traço
(`IR_LREF IRT_THREAD` → `IR_FLOAD IRFL_THREAD_EXDATA` → `IR_CNEWI`); gravar cai
em `recff_nyiu`. Sem o `ffi` carregado a biblioteca **carrega** (quem cria o
`CTState` é o `require "ffi"`) e a leitura falha com `ffi module not loaded
(yet)`; numa construção sem FFI (`-DLUAJIT_DISABLE_FFI`) a biblioteca não é
registrada, e o `require` diz que o módulo não existe — igual à origem.

**O que entrou.** `void *exdata` e `void *exdata2` no fim de `lua_State`
(`src/lj_obj.h`), inicializados em `lua_newstate` e herdados em `lj_state_new`
(`src/lj_state.c`); as quatro funções de API C em `src/lj_api.c` com as
declarações em `src/lua.h` (elas existem mesmo sem FFI, como na origem);
`IRFL_THREAD_EXDATA`/`IRFL_THREAD_EXDATA2` em `src/lj_ir.h`; os dois gravadores
em `src/lj_ffrecord.c`, dentro de `#if LJ_HASFFI`; `LJ_ERR_FFI_NOTLOAD` em
`src/lj_errmsg.h`; `lj_lib_checkcdata` em `src/lj_lib.c`/`.h`; `LUA_THRLIBNAME`
em `src/lualib.h`; e, em `src/lib_base.c`, as duas funções
`LJLIB_NOREG LJLIB_CF(...) LJLIB_REC(.)` com os dois `lj_lib_prereg` em
`luaopen_base`. `src/lj_ffdef.h` e `src/lj_libdef.h` são gerados pelo
`buildvm`, como as outras entradas.

**Prova diferencial.** Programa e scripts: saída **idêntica** à da origem
(`6c78faaa`), linha por linha, nos dois lados — biblioteca pelo Lua e API C,
com herança, independência dos dois campos e as sete mensagens de erro.

**Contraprovas (duas).** (a) **Estado**: tirando `L1->exdata = L->exdata` de
`lj_state_new`, o caso falha em 2 execuções — "a corrotina herda o ponteiro da
thread que a criou". (b) **Traço**: trocando o `IR_FLOAD IRFL_THREAD_EXDATA` por
`lj_ir_kptr(J, NULL)`, o teste "sob JIT a leitura compilada vê o valor atual"
falha em 2 execuções — o interpretador continua certo e só o código compilado
mente, que é exatamente o que a sonda do traço tem de pegar. Com o código no
lugar, os 10 testes (20 execuções) passam.

**Números do fechamento.** 369 casos, 738 execuções, verdes nos dois modos — a
contagem se revelou **velha** na etapa 22 (hoje: 385 casos, 770 execuções; o
número vinha sendo copiado de etapa para etapa em vez de remedido).
Matriz **inalterada** (89: 61 OK, 6 partial, 22 absent). Catálogo **inalterado**
(54 itens, 4 abertos, nenhum P1). `make compat` verde, e a construção sem FFI
(`-DLUAJIT_DISABLE_FFI`) compila e roda a suíte sem o caso (o arquivo exige
`ffi`, como todos os `ext_*`).

**Desvios declarados.** Dois, ambos na ADR-049: aqui `exdata2` entra junto de
`exdata` (na origem são dois commits, `c844a613` e `341aded9`), e
`lua_resetthread` é a forma da 5.4 (`lua_resetthread(L)`, que reinicia a própria
thread e portanto não copia ponteiro nenhum), enquanto a origem tem a forma da
5.3 de dois argumentos, que copia `L->exdata` para `th`.

## Etapa 21 — estimativa dos portes e do `luajit-gdb.py` (concluída, só documentação)

Rodada de **decisão**, sem código: o item 12 da fila (portes RISC-V 64, s390x e
LoongArch64) e a retomada do item 10 (`luajit-gdb.py`) ganharam estimativa
versionada em [`07-estimate-ports.md`](07-estimate-ports.md), para o dono
aprovar ou recusar. **Nada foi portado** e **não há release** desta rodada: a
regra da fila é que porte só começa com estimativa aprovada, e mudança só de
documentação não vira tag — o registro é este parágrafo.

**O que a estimativa mediu, em vez de repetir.** Os números do inventário foram
refeitos contra os repositórios: o porte de RISC-V são **22 commits**
(`1edc3e52..2c509ee6`, 2026-08-11, 31 arquivos, +11 336/−8) e não a branch
inteira (99 commits, dos quais ~76 são sincronização com o upstream); o de
s390x são **13 commits** (2019-04-17 a 2026-09-14) em **5 arquivos** de 239 KB;
o de LoongArch são **12 commits** (`3ab86b44^..204f6235`, **2022-07-27**,
25 arquivos, +9 624/−23). Os três forks carregam o `COPYRIGHT` da base
(2 935 B, MIT), sem licença própria.

**O que o ambiente não permite.** Medido: não há `qemu-*`, nem cross compiler,
nem `apt` utilizável neste sandbox (Debian 12, saída restrita a
GitHub/PyPI/npm), e os runners hospedados do GitHub só existem em `x86_64` e
`arm64`. Portanto **nenhum dos três portes pode ser provado localmente** — a
prova é job de CI sob emulador, reaproveitando a receita de
`LUAJIT_TEST_INTERPRETER` que o `multiarch.yml` já usa para `arm` e `ppc`.

**Custo estimado, por arquitetura e com o motivo.** RISC-V **4–5 rodadas**
(patchset recente sobre a `v2.1` corrente, valor alto, encaixe concentrado na
ABI do FFI em `lj_ccall.c` +400); s390x **3–4** (o menor em superfície — 16
arquivos com hunks pequenos — e o maior em confiança, porque é o único alvo
big-endian e a única testemunha BE do repositório, o `ppc`, não termina a suíte
sob emulador); LoongArch **5–7** (+2 se a toolchain tiver de ser construída),
porque os hunks são de 2022 e caem em código compartilhado
(`lj_ccall.c`, `lj_ccallback.c`, `lj_trace.c`, `lj_mcode.c`) — o custo é o
rebase, não o back-end. `luajit-gdb.py`: **2–3 rodadas**, risco zero no runtime,
com a adaptação aos offsets de `lua_State` desta árvore (`tbcvec`/`ntbc`/
`sizetbc`, `exdata`/`exdata2`) e aos opcodes renumerados na etapa 8 como o
trabalho real. Total **14–19 rodadas**.

**Recomendação registrada.** Fazer o item 10 **antes** do primeiro porte
(barato, sem risco de runtime, e é a ferramenta que se usa quando o porte
emperra no emulador) e, entre os portes, **RISC-V → s390x → LoongArch** por
valor ÷ (risco × custo). A decisão é do dono; a fila continua parada até ela.

**O que esta rodada mudou no repositório.** Um documento novo
(`07-estimate-ports.md`), a entrada dele no índice de `docs/compat/README.md` e
os dois itens da fila em `05-pending.md` com o custo e o ponteiro. Nenhuma linha
de `src/`, nenhum arquivo em `test/`: suíte e matriz **intocadas** (369 casos,
738 execuções na contagem que circulava então — ver a correção na §Etapa 22; 89
verificações — 61 OK, 6 partial, 22 absent; catálogo 54 com 4 abertos).

## Etapa 22 — fila do inventário de forks, item 10: `luajit-gdb.py` (concluída, só ferramenta)

O item 10 é a extensão de gdb da origem — a ferramenta que transforma um processo
parado em estado de VM legível. Entra **adaptada**, não copiada: o arquivo da
origem (`tarantool/luajit` `7396a120`, 884 linhas) roda nesta árvore, mas mente.
**Nada no comportamento do Lua muda**: nenhuma linha de `src/*.c`, nenhum arquivo
em `test/cases/`, suíte e matriz intocadas. A release desta etapa declara isso
nas notas (ADR-015, "só ferramenta e documentação").

### O que o arquivo da origem fazia de errado, medido antes de mexer

Rodando `7396a120` sem tocar numa vírgula contra um build desta árvore com
`CCDEBUG=-g`, três defeitos, todos reproduzidos:

| comando | o que saía | a causa |
|---|---|---|
| `lj-state` | `VM state: LFUNC` para um estado que é **C** | mapa velho: aqui `LJ_VMST_*` é 0 INTERP, 1 C, 2 GC, 3 EXIT, 4 RECORD, 5 OPT, 6 ASM |
| `lj-state` | estado de traço em hexadecimal sem nome | falta `LJ_TRACE_RECORD_1ST` = 0x12 entre RECORD e START |
| `lj-gc` | `Python Exception: There is no member named strmask` — o comando morria | a máscara da tabela de strings mora em `g->str.mask` (`StrInternState`) |

A renumeração de opcodes da etapa 8 **não** afeta o script: ele não decodifica
opcode, lê só o campo `A` da última instrução da moldura (`bc_a`), que está no
mesmo lugar com qualquer numeração. A estimativa supunha o contrário e está
corrigida em [`07-estimate-ports.md`](07-estimate-ports.md) §6.

### O que entrou

* `src/luajit-gdb.py` — **955 linhas**: a base de `7396a120`, cabeçalho novo
  (origem, licença do `COPYRIGHT`, uso, as quatro adaptações) e as adaptações:
  mapa de estados do interpretador, mapa de estados de traço, `g['str']['mask']`
  em vez de `g['strmask']`, e o **comando novo** `lj-exdata`;
* `test/tools/gdb/program.lua` — programa determinístico: grava `exdata` e
  `exdata2`, monta uma tabela mista, deixa um `<close>` pendente e para em
  `os.clock` (função C, com a pilha toda montada);
* `test/tools/gdb/run.sh` — o roteiro: `gdb --batch -nx`, oito comandos,
  caminho **relativo** (o nome do chunk em `lj-stack` não pode depender de onde a
  árvore foi clonada);
* `test/tools/gdb/normalize.py` — endereços viram `ADDR`, os quatro contadores do
  alocador viram `N`, as linhas de nó de hash são ordenadas (a ordem depende da
  semente de `LUAJIT_SECURITY_STRHASH`) e o elo `next` vira `NEXT`. **Nada
  mais** é normalizado;
* `test/tools/gdb/expected.txt` — a régua, **71 linhas**;
* `test/tools/gdb/check.sh` e o alvo `make gdbtest` — a sonda, a contraprova e a
  guarda;
* job `gdb` no `ci.yml` — o mesmo alvo em dois builds, com `-g` e sem `-g`.

### Como foi validado

O gdb do ambiente de trabalho **não existe** (medido: `gdb`, `lldb`,
`gdb-multiarch` ausentes) e compilar do fonte é impossível aqui (sem `m4`,
`autoconf`, `makeinfo`, sem cabeçalhos de gmp/mpfr). A saída foi um **gdb 17.2
estático com Python embutido**, binário de um `.deb` publicado no GitHub, rodado
de `/tmp` — o mesmo formato que o job do CI instala por `apt`. Com ele:

```
LJ_64: True, LJ_GC64: True, LJ_DUALNUM: False
VM state: C | GC state: PAUSE | JIT state: IDLE
exdata:  0x1234        exdata2: 0x5678
tbc:     1 pending of 4 slots     tbc slots: 18     stacksize: 105 slots
FRAME: [LP] delta=3, fast function #144
FRAME: [LP] delta=8, Lua function @ …, 0 upvalues, "@test/tools/gdb/program.lua":23
```

Quatro execuções seguidas da sonda deram saída **idêntica** byte a byte depois do
normalizador — é o que permite a régua ser comparada com `diff`.

**Contraprova.** O `check.sh` troca `exdata` por `exdata2` numa cópia do script e
exige que a comparação **falhe**: com campos trocados, `0x1234`/`0x5678` aparecem
invertidos. Sem isso, a régua provaria que o script imprime *alguma coisa*, não
que lê o campo que promete.

**Guarda.** Num build sem `-g`, a única saída aceita é
`luajit-gdb.py failed to load: no debugging symbols found for libluajit`. Um
script que carrega pela metade responde com lixo, o que é pior do que não
responder — e é o modo de falha mais provável de quem usar a ferramenta sem ler o
`docs/build.md` §6.

### O que não mudou

Suíte **385 casos, 770 execuções**; matriz **89 verificações — 61 OK, 6 partial,
22 absent**; catálogo **54 itens — 4 abertos**. A contagem anterior que circulava
nas notas (369/738) estava **velha** e é corrigida aqui: a suíte medida hoje tem
385 casos por modo. `*VERSION`, `jit.version` e
`BCDUMP_VERSION` intocados; o binário de release não muda um byte (a extensão é
um arquivo Python ao lado dele, carregado só sob demanda).

## Etapa 23 — triagem das issues do upstream, quatro correções (concluída)

Frente aberta pelo dono **em paralelo à fila decidida**, sem atrasá-la: o item 12
(RISC-V → s390x → toolchain do LoongArch) continua sendo o próximo passo. O alvo
foram os **64 relatos abertos** do `LuaJIT/LuaJIT` (77 itens abertos contando PRs),
com foco nos **oito de dezembro de 2026**: #1551, #1560, #1561, #1562, #1563,
#1564, #1565 e #1567. O documento da frente é
[`08-upstream-triage.md`](08-upstream-triage.md); a política está na ADR-051 e as
correções na ADR-052.

### O que a execução disse, e não a leitura

| issue | onde mediu | antes | depois |
|-------|-----------|-------|--------|
| #1551 `x ^ 2` | x86-64 e arm64 | `compiled=0x1.b13114b9c51dcp+53 interpreted=…51ddp+53` | os quatro valores iguais ao interpretador |
| #1560 `<<`, `>>`, `~>>` | arm 32 e ppc (CI) | `x << 32: got 00000000, expected 12345678` (e as cinco seguintes) | `agree with bit.* for counts 31..33` |
| #1563 union int32/byte | x86-64, arm 32 e arm64 | `FAIL 58 2 65536 0` | `10000 idas e voltas entre int32 e bytes` |
| #1567 XLOAD × chamada C | x86-64 | `soma 1797872, esperado 690000` | `soma 690000` |
| #1562 SIGILL no arm64 | arm64 (CI) | `1 palavra(s) invalida(s)`, entre as rodadas 105 e 224 | **em aberto** (DEBT-061) |
| #1564 laço inteiro no arm64 | arm64 (CI) | `compilado 1360457 ~= interpretado 2042242` | **em aberto** (DEBT-062) |
| #1565 struct por referência | arm64 (CI) | `100 de 100 chamadas viram o argumento mudar` | **em aberto** (DEBT-063) |
| #1561 TOBIT fora de int32 | quatro alvos | razão big/small **1,1× / 3,2–3,4× / 1,5–3,9× / 10,1–11,4×** | sem oráculo: mede tempo, não resultado (DEBT-060) |

### As quatro correções

1. `src/lj_opt_fold.c` — sai a dobra `x ^ 2 ==> x * x`; `x ^ 0` e `x ^ 1` ficam.
2. `src/lj_opt_mem.c` — dois acessos **inteiros** de larguras diferentes só se
   descartam quando `aa_cnew()` prova alocações distintas.
3. `src/lj_asm_x86.h` — `IR_CALLXS` entra na barreira de fusão, e a fusão de
   `XLOAD` passa a pedir essa verificação.
4. `src/lj_record.c` — o gravador mascara a contagem do deslocamento onde o
   hardware não mascara (`LJ_TARGET_MASKSHIFT == 0`, arm 32 e ppc).

### Como foi validado

* **Contraprova com a árvore revertida:** `git stash` nas quatro correções, build,
  sondas — 1551, 1563, 1567 e 1560 reprovam (no arm e no ppc pelo CI); com as
  correções, passam. Nos casos da suíte: **5 de 12** asserções falham sem as
  correções, **12 de 12** passam com elas.
* **Sonda versionada:** `test/tools/upstream/` (oito arquivos + `run.sh`),
  `make upstream`, dentro do `make compat`. Cada sonda imprime
  `verdict: PASS|FAIL|SKIP` e só falha quando reprova.
* **Arquitetura no CI:** os jobs `arm64-native` e `qemu` rodam o mesmo alvo
  **fora do gate** e publicam o veredito no resumo do run e numa anotação por
  issue — defeito herdado não pinta CI de vermelho, mas não fica invisível. Foi
  assim que #1560 foi de `FAIL` (arm e ppc) a `PASS` no run
  `52495735202`, e é assim que #1562/#1564/#1565 ficam visíveis até a correção.
* **Sem regressão de desempenho:** `make bench` antes e depois, sem diferença
  fora do ruído.

### O que não mudou

Matriz **89 verificações — 61 OK, 6 partial, 22 absent**, inalterada (nenhuma
issue tocava conformidade com o Lua 5.1–5.5). Bytecode e `*VERSION` intocados.
A fila do inventário de forks segue parada no item 12, como decidido.

## Etapa 25 — fila do inventário de forks, item 12b: o porte de s390x (concluída)

O único alvo **big-endian** desta árvore entra no gate: 14 commits importados do
`openresty/luajit2` (série `e978a61e..ad4bba9f`, nove autores, autoria
preservada, MIT), **19 arquivos e +8 937/−1**, com suíte e `make ffiabi` no CI
sob `qemu-s390x-static`. O alvo é 64 bits, BE, GC64, dual-number e **sem
compilador de traço** (`LJ_ARCH_NOJIT 1`, do próprio porte), então a suíte roda
**um** modo e diz isso na saída. Documento da obra:
[`10-s390x-port.md`](10-s390x-port.md) (a etapa 24 não tem seção aqui: o
registro dela é o [`09-riscv64-port.md`](09-riscv64-port.md)); a declaração dos callbacks é a
**ADR-055**; as duas divergências do alvo são o **DEBT-065** e o **DEBT-066**.

### O que a execução disse, e não a leitura

| rodada | o que o convidado mostrou | conserto |
|--------|---------------------------|----------|
| 1 | `buildvm -m vmdef` recusa o alvo: 104 de 108 opcodes | `BC_IDIVVN/NV/VV`, `BC_TBC` e o `lj_state_close` do `BC_UCLO` no VM do alvo (`8d4e2459`) |
| 2 | a suíte aborta 45 arquivos com "JIT compiler permanently disabled" | um modo só, com nota, e `H.needs("compiler")` nos oito casos que comparam compilado com interpretador (`cd31515`) |
| 3 | `make ffiabi` sai com código 2 **sem** `verdict: FAIL` | bancada de anotações do `diag.yml` para o convidado: a causa era `ffi.cast` de função Lua morrendo em "too many callbacks" (`d05a2965`, `f362f52`) |
| 4 | suíte: **402 testes, 13 falhas, 29 pulados** | 7 falhas de `ipairs` (o `ipairs_aux` do alvo), 4 de `strpack` (expectativa LE do próprio teste), 1 de `lua_hash` (`lj_getu32` nativo) e 16 pulos de metatabela (`LJ_52` onde a árvore usa `LJ_52META`) — `4c741bb`, `439ea5b` |
| 5 | suíte: **413 testes, 400 verdes, 0 falhas, 13 pulados** | os 13 são 8 de `LJ_ARCH_NOJIT` e 5 de callback, publicados por motivo no resumo do job (`6e8c0e7`, `7cd2c2b`) |

### O que fica declarado

* **Callbacks do FFI não existem no alvo** (DEBT-065, ADR-055): o cast falha com
  erro nomeado, o `ffiabi` conta **2 `SKIP`** e o caso da suíte roda só a metade
  L→C. O nível declarado é "a direção C→Lua não foi verificada neste alvo".
* **Sinal do zero** em `math.floor`/`math.ceil` (DEBT-066): `1/math.floor(-0.0)`
  dá `+inf` no alvo e `-inf` no x86-64; os modos de arredondamento estão certos e
  a sonda roda a cada push do `diag.yml`.
* **Comparação com o `ppc`**: build e `ffiabi` verdes e bloqueantes, suíte
  **não termina** (emulador, MIK-86) — logo as 13 falhas de semântica acima
  **não** teriam sido encontradas pela outra testemunha BE
  ([`10-s390x-port.md`](10-s390x-port.md) §5).

## Etapa 31 — item 12c: o porte de LoongArch64, e o defeito que o CI dele achou (concluída)

O terceiro porte do item 12 entra com a mesma regra dos outros dois (**ADR-054**,
declarada de novo na **ADR-060**): só a série do porte, nada do resto da árvore
de onde ele veio. A origem é o pull request **LuaJIT#875** ("Add support for
LoongArch64", **Xiaolin Zhao**, 20 commits, 24 arquivos, +9 602/−17, contra
`e1339aed`, fechado sem merge em 2022-09-03). Documento da obra:
[`11-loongarch64-port.md`](11-loongarch64-port.md).

Medido antes de portar: 7 arquivos novos aplicam direto, 12 dos 17 modificados
aplicam limpos e **5 conflitavam** (`Makefile`, `lj_ccall.c`, `lj_jit.h`,
`lj_target.h`, `lj_trace.c`) — o upstream andou quatro anos em cima da mesma
base. Cada conflito foi resolvido preservando o que existe e acrescentando o
caso LoongArch: as 26 linhas removidas do `HEAD` no porte são todas guardas
`#if` reescritas, e o detector foi `git diff --cached HEAD --numstat`.

O que o dente de 2022 não podia saber, e esta árvore escreveu (o sintoma medido
de cada item está no §2 do documento): os oito opcodes que o `buildvm` de hoje
exige (`BC_BNOT`, `BC_BAND`, `BC_BOR`, `BC_BXOR`, `BC_BSHL`, `BC_BSHR`,
`BC_BSAR`, `BC_TBC`), os três `BC_IDIV*`, as quatro funções de conversão de
número do VM, as duas assinaturas de hoje do assembler, a posição de
`ccall_classify_struct()`, o `__builtin___clear_cache` do `lj_mcode_sync`, a
guarda do ABI `lp64d` aceitando GCC e clang, e `LUAJIT_ARCH_LOONGARCH64` = **10**
(o 8 e o 9 já eram RISC-V e s390x).

### O que está provado, e onde

| prova | resultado |
|---|---|
| construção cruzada (`zig cc -target loongarch64-linux-musl`, estática) | ELF64 LE `Machine: LoongArch`, 6 785 312 B |
| VM do alvo montada no x86-64 (`make la64vm`, novo alvo do `compat`) | **3 338 linhas** de `lj_vm.S`, 174 de `vmdef.lua` |
| regressão nativa | **834 testes, 826 verdes, 0 falhas, 8 pulos**; `make ffiabi` 16/16; `make compat` inteiro |
| CI | a entrada `loongarch64` da matriz constrói, roda a suíte e a sonda de ABI sob `qemu-loongarch64`; a **primeira corrida verde** é a condição de encerramento declarada |

### O defeito que o CI achou, e que não é do porte

O job `flags` (`LUAJIT_ENABLE_LUA55COMPAT`) passou a falhar de forma
**intermitente** ao carregar `22_arm64_int_aload_fp.lua`, com
`undefined label '_'` numa linha que não tem `goto`. Reproduzido localmente: com
GC forçado, **4117 de 20000** cargas do arquivo falhavam; sem a flag, **0**.
A causa é de uma linha só, do `parse_for_iter()`: a marcação de `for` read-only
do 5.5 era escrita como `ls->vstack[var_new(...)].info |= VSTACK_RO`, e
`var_new()` pode **realocar** o vetor — a ordem entre o operando do array e a
expressão do índice não é especificada em C, o GCC avalia o operando primeiro e a
marcação caía no bloco já liberado. O `gola_fixup()` depois lia o lixo como um
`goto` pendente. Prova do mecanismo com `LUAJIT_USE_SYSMALLOC` + AddressSanitizer
(`heap-buffer-overflow READ of size 1`, 111 bytes à esquerda de uma região de
768 = 32 `VarInfo` de 24). Correção: ler o índice antes, nas duas funções.
Sonda: `test/tools/parse/vstack_ro.lua` (`make vstackro`, no `compat`, e no job
das flags do CI), **388 de 2000** antes e **0 de 2000** depois. Catálogo:
**DEBT-068**, fechado nesta etapa.

## Etapa 34 — o convidado loongarch64 fecha verde (concluída, com o DEBT-070 em aberto)

1. **O defeito que derrubava o convidado loongarch64 está encontrado e
   corrigido: o `lj_vm_num2int_check` devolvia o valor de falha sem a metade
   baixa.** O caso mínimo é uma linha — `local x = 1.5` — e o `loadstring` do
   mesmo texto também travava, o que põe o defeito no parser. A cadeia, medida
   com o parser instrumentado no próprio convidado (`-DLUAJIT_PARSE_TRACE`):
   `const_num` → `lj_tab_set` → `lj_tab_newkey` com a tabela cheia
   (`NK:occ=2`, `NK:top=2`) → `rehashtab` → `countint` trata `1.5` como o
   inteiro `0` (`CI:ok=1`, `CI:i64=8000000000000000`) → `bestasize` desconta
   uma chave que não existe → `RH:total=2` com `hmask=1` escolhe `hsize=2`, o
   tamanho que já existia → `NK:rehash` para sempre. Contraprova no mesmo
   binário: `NV:2.0=2` e `NV:0.5=8000000000000000` corretos; só a falha
   perdia o bit 31. Registro em DEBT-069 e na §7 do documento do porte.
2. **Sonda que fica:** `test/tools/tab/num2int.lua` (`make num2int`, dentro do
   `compat`) mede o efeito e não o registrador — tabela cheia de chaves
   fracionárias, constante fracionária compilada, índice fracionário que não
   pode cair no slot 0. `num2int: 3 ok` no x86.
3. **Ferramenta que fica:** `-DLUAJIT_PARSE_TRACE` no parser e na inserção de
   tabela. Escreve direto no descritor 2 porque um trace buferizado não
   sobrevive ao SIGKILL do convidado, e foi o único jeito de ver onde a queda
   acontecia: o `qemu` perde o log de `-d in_asm` e o `gdb` do host não entende
   a arquitetura.
4. **O diagnóstico do CI agora é confiável:** uma anotação só (o GitHub guarda
   dez por nível por passo, e as peças soltas eram a décima primeira), com
   `timeout` por execução, orçamento de 7 min e o relógio do parser publicado
   junto. Sem isso a rodada anterior ficou 25 min pendurada e não publicou nada.
5. **O convidado fechou verde, e no CI também: 834 testes, 772 passam, 0
   falham, 62 pulados** no run `52599084295` (commit `8c0fc26`,
   `qemu-loongarch64` 10.0.13, gcc cruzado, glibc, `-DLUAJIT_NO_UNWIND`), com o
   job do alvo em `success`. No banco de provas local (QEMU 11.1.4 sem
   compressão, musl estático) são 822/734/0/88; host `make compat` 834/826/0/8.
   A caminhada foi 675 → 713 → 719 → 723 → 724 → 734 → 772, cada degrau com a
   causa medida e não com o sintoma escondido.
6. **Duas causas independentes do arredondamento, uma delas já catalogada:** o
   `ceil`/`floor` do traço perdia o sinal do zero (`regression/13`) porque o
   `LJ_FPRND_NARROW` de `src/lj_arch.h` não listava o loongarch64 — o macro
   `math_round` do `.dasc` termina em `b ->fff_resn` e devolve número, como
   arm64 e riscv64. Uma reescrita do `vm_round_hf` foi tentada antes e
   **descartada**: nenhuma saída mudou, o arquivo foi restaurado, e o defeito
   era só o flag. DEBT-054 (reaberto e fechado no alvo novo).
7. **O SIGSEGV da FFI era um deslocamento a mais:** `cc->nsp` está em bytes e o
   `->vm_ffi_call` do loongarch64 fazia `slli.w CARG2, CARG2, 3` antes do laço
   de cópia, então um argumento de pilha copiava 64 bytes para uma área de 32 e
   o estouro caía em cima do `CCState`/`r23`/`ra` do próprio frame. Com o `ra`
   trocado, o epílogo "voltava" para o meio de outra função e morria no primeiro
   `st.d`. Caso mínimo: `ffi.cast("int (*)(int x9)")` chamado com 9 argumentos;
   oito funcionavam, nove não. DEBT-071.
8. **Um caso da suíte era do banco de provas, não do alvo:** `ext_thread_exdata`
   cria um segundo `lua_State` a partir do C do binário, e um binário
   totalmente estático não exporta os próprios símbolos. Entrou a sonda
   `exe_symbols` no `run.lua` com a razão no `harness.lua`; o caso é pulado
   nesse build e roda nos compartilhados. Fecha o padrão de skip com razão do
   DEBT-024 em vez de esconder a falha atrás de um `H.skip` mudo.
9. **O `PANIC` do unwind externo caiu, e a causa não era a suspeitada:** o
   `.eh_frame` da VM saía sem `DW_CFA_def_cfa_offset` — o CFA ficava `sp + 0`
   em vez de `sp + CFRAME_SIZE` — e o desenrolador lia `ra`/`fp`/`r23`-`r31`/
   `f24`-`f31` 200 bytes abaixo do lugar certo, então o
   `lj_err_unwind_dwarf` fazia `cframe_L(CFA)` num endereço que não é
   `CFrame`. O `.debug_frame` sempre esteve certo; o porte perdeu a linha no
   bloco do `.eh_frame`. Junto foi o FDE de `lj_vm_ffi_call`, que usava as
   regras do frame da VM. DEBT-070 fechado, a flag `-DLUAJIT_NO_UNWIND` saiu do
   workflow e o run `52606406279` fecha **834/772/0/62 no caminho padrão** — que
   é a condição da fila para a release do porte. O contrato fica pinado por
   `regression/23_c_pcall_unwind.lua`.
10. **Os 54 pulos do alvo não eram da flag:** o `.dasc` importado guardava a
    superfície de 5.2 com `#if LJ_52` — que neste fork é 0 no build padrão,
    porque o interruptor do upstream foi partido em `LJ_52LIB`/`LJ_52META`/
    `LJ_52` —, então `__len`/`__pairs`/`__ipairs` estavam compilados fora e a
    sonda do `harness` mandava 27 testes × dois modos para o pulo, num job que
    não passava flag nenhuma. Os sete sítios viraram `LJ_52META` (o `lj_BC_LEN`
    do alvo cresce de 100 para 124 bytes) e os jobs sem flag passaram a falhar
    quando um pulo cita `LUAJIT_DISABLE_*` (DEBT-072). O run `52610244518`
    prova: o job do loongarch64 passa de `842/780/0/62` para **842/834/0/8**, o
    mesmo placar do build nativo.
11. **A release `0.0.28` publicou o porte:** run `52610944142` **verde** (18
    passos, 17 verdes e o *Upload the verification log* pulado de propósito num
    run verde — DEBT-045), tag `v2.1-compat55-0.0.28` em `6a62ca0`
    conferida por `git ls-remote` antes e depois do run, **quatro** anexos
    (`linux-x86_64.tar.gz` 723 509 B, `src.tar.gz` 1 941 405 B, `.deb`
    439 984 B, `SHA256SUMS.txt` 328 B), `make deb` dando
    `Version: 1:2.1+compat55-0.0.28-1`. A referência móvel
    `refs/tags/v2.1-compat55` avançou de `3bd5c75` para `6a62ca0` **depois** do
    run verde (`--force-with-lease=refs/tags/v2.1-compat55:3bd5c75`);
    `refs/heads/v2.1` segue em `b82d612` **intocada** e `refs/heads/v2.1-compat55`
    em `1ef0c0d`.
12. **O alvo está pronto para a release do porte:** verde no build padrão, sem
    contorno, e com as três causas desta rodada catalogadas (DEBT-054 reaberto e
    fechado no alvo novo, DEBT-070 e DEBT-071 fechados, DEBT-069 na rodada
    anterior). Registro completo em `11-loongarch64-port.md` §9.

## Etapa 33

1. **A hipótese do emulador está eliminada, com medida.** O `qemu-loongarch64`
   7.2 da biblioteca foi descomprimido com o `upx` 5.3.1 da mesma biblioteca
   (1 483 544 B → 10 115 216 B) e as duas formas dão saídas **byte a byte
   idênticas** nas quatro sondas: C trivial exit 42, C com `printf` SIGILL,
   LuaJIT do porte SIGILL, `loadfile` de `smoke.lua` SIGILL. O emulador que
   reproduz a queda é o do `apt` no `debian:trixie`, sem UPX no caminho; o
   diagnóstico agora publica pacote e versão do emulador em cada run. Registro
   em `docs/compat/11-loongarch64-port.md` §6.
2. **O 7.2 não é banco de provas do alvo:** não executa nem `printf` (musl),
   só código sem libc. A tabela de §6.1 é sólida como comparação de forma, e
   será repetida nas duas formas quando a loongarch64 da 11.1.4 chegar.
3. **Alvo local sem compilador cruzado:** `zig cc -target
   loongarch64-linux-musl -static` com `XCFLAGS=-DLUAJIT_NO_UNWIND` constrói o
   porte fora do contêiner trixie (§6.3). O `XCFLAGS` é obrigatório: sem ele o
   `ld.lld` para no `_Unwind_RaiseException`.
4. **Diagnóstico com relógio:** cada execução do convidado passou a ter
   `timeout 20`, e `exit 124` é reportado como `TIMEOUT` — o job do
   loongarch64 do run `52571744090` ficou `in_progress` por mais de 20 min sem
   publicar anotação, e um prefixo que trave o parser não pode pendurar o job
   até o limite de 60 min do runner.
5. **O emulador que reproduz a queda, nomeado:** `qemu-loongarch64 version
   10.0.13 (Debian 1:10.0.13+ds-0+deb13u1)`, pacote `qemu-user-static
   1:10.0.13+ds-0+deb13u1`, instalado pelo `apt` — **sem UPX no caminho**. É o
   segundo controle da §6.1 do documento do porte.
6. **A bisseção fina apontou a linha:** no run `52575154100`, o primeiro
   prefixo que derruba `test/tools/smoke.lua` é o de **65 linhas**, e o de 60
   passa. A linha 65 é `assert(("abc"):rep(3) == "abcabcabc")` — o primeiro
   construto com **literal de string entre parênteses seguido de chamada de
   método**, logo depois de `string.format("%d/%s/%.2f", …)`, que passa.
7. **O diagnóstico estava mentindo por omissão:** o GitHub guarda no máximo
   **dez anotações por nível por passo**, e as cinco peças soltas eram a
   décima primeira `notice` — elas nunca chegaram ao run, em duas rodadas
   seguidas. Agora o passo acumula tudo e publica **uma** anotação (com
   `%0A`) mais o `$GITHUB_STEP_SUMMARY`; medido no host: 32 linhas, 22 `ok:` e
   um `exit 1` esperado (o caso `erro`).
8. **Dois casos do diagnóstico eram falsos positivos:** `io.open` e
   `loadfile longo` liam `VERSION` e `test/tools/harness.lua`, que **não
   existem** na árvore (agora `test/tools/smoke.lua` e `test/harness.lua`);
   o `exit 1` deles não era defeito do alvo. O gabarito do host passa a ser
   publicado junto, para a próxima rodada comparar linha a linha.

## Etapa 32 — a fila do dono: a causa do #1562 virou sonda, e o `__gc` em tabela virou medição (concluída)

Três itens da fila, nenhum deles "implementado sem prova".

**A causa do #1562 tem sonda própria.** `test/tools/upstream/1562_ir_conv.lua`
(`1562ir` no `run.sh`) lê o **IR** de cada traço do programa do relato e conta
uso `num` cujo operando é `ALOAD` de tipo `int` sem `CONV`: é a causa que o
DEBT-067 descreve, e a irmã `1562` só via o sintoma no código de máquina do
arm64. `--self-test` alimenta o classificador com a forma montada à mão e exige
1 acusação — sonda que não saberia reprovar não prova nada quando passa. No
x86-64: `PASS`, 250 traços, 0 acusações (aqui o slot é `num`, como o item já
dizia). Falta a rodada nos quatro alvos com JIT; o arm64 é onde a forma deve
aparecer, e é lá que o `verdict` da sonda vira a leitura comparável.

**O `__gc` em tabela foi medido, implementado e revertido com números.** A
estimativa virou `docs/audit/gc54-estimate.md`, com uma correção que a
instrumentação obrigou: o laço de `lj_gc_separateudata()` **não percorre
tabelas** (8 chamadas, 32 objetos vistos, `tab=0`, porque só udata/cdata nascem
depois do `mainthread` na lista). A implementação experimental atrás da flag
`LUAJIT_ENABLE_LUA54GC` funciona nos casos simples (finaliza uma vez,
ressuscitação, metatable trocado) e **não** fica verde com a flag ligada:
530 testes, 499 verdes, **23 falhas**, dois SIGSEGV no modo generacional, e 43
de 100 tabelas perdidas quando o laço é compilado (com `jit.off()`: 100/100). O
§7 do documento guarda os três fatos de desenho que a estimativa não previa — o
fast path de `setmetatable` em cada `vm_*.dasc`, a lista única do coletor e a
`mmudata` compartilhada — e o que eles mudam no plano. Nada desse código entrou
na árvore: com a flag desligada a suíte é idêntica (834/826) e a árvore não tem
caminho novo no coletor.

**O CI do LoongArch64 continua sem fechar.** A sonda de fumaça acrescentada na
etapa anterior mostra que o convidado morre **antes da primeira linha
executável** (`step: boot` não sai), então o passo de diagnóstico do
`multiarch.yml` passou a rodar em falha e a publicar uma anotação por comando —
`hello`, versão, `loadfile` de quatro arquivos, string longa, `require "ffi"`,
`io.open`. O primeiro desenho desse passo falhava ele mesmo com `exit 2` (array
bash sob `sh`); agora é POSIX sh. O veredito do run que o exercita
(`multiarch 52567541749`, commit `8314f4b`) é `in_progress` no fecho desta
rodada, e é a próxima leitura.

## Etapa 30 — a âncora da cópia por referência, medida antes do código (concluída)

O DEBT-063 (upstream #1565) era corrupção de dados: a cópia de struct que a ABI
passa por referência não tinha referência de lugar nenhum, e o GC podia
coletá-la enquanto o C ainda a lia. O dono aprovou a âncora na pilha da chamada
**com as três medições antes da ADR** — e é isso que esta etapa fez, na ordem.

**O que foi feito.**

| passo | o que mudou | prova |
|-------|-------------|-------|
| 1 | **medição 1, margem real de pilha**: `maxstack - top` no ponto de `ccall_set_args()`, com 1 a 8 argumentos e com profundidade de 0 a 200 frames | mínimo **25 slots** (x86-64, `f3` com 3 structs de 64 B, 10 frames) contra a garantia de projeto de 8; 53 no arm64 com uma struct por referência |
| 2 | **medição 2, tempo**: chamada com struct por referência num laço, antes e depois, no arm64 sob qemu | 782–784 ns/chamada antes, 792–799 depois (~1,3%, dentro do ruído). A primeira versão media +68 ns por causa de um `ctype_rawchild()` no caminho quente, não do mecanismo |
| 3 | **medição 3, chamada aninhada**: sonda nova em que o callback faz outra chamada FFI com struct por referência, deixando duas cópias vivas | antes: **100 de 100** externas mudaram (0 internas); depois: **0 e 0**. É o caso que a âncora única no `lua_State` não cobriria |
| 4 | correção: `ccall_refcopy()` ancora a cópia com `setcdataV(L, L->top++, cd)`, as oito ocorrências nas cinco convenções passam a chamá-la, `ccall_set_args()` reserva `nargs + 1` slots antes de capturar `top`, `lj_ccall_func()` restaura `L->top = otop + (pushed ? 1 : 0)` e `ccall_get_results()` recebe o slot do resultado | sonda 1565 de 100 de 100 para **0 de 100**; sonda 1565n de 100 externas para **0** — ADR-059 |
| 5 | gate: `GATE="1551 1560 1562 1563 1564 1565 1565n"` e o `run.sh` passou a compilar a biblioteca da 1565 **também** no modo `--gate` (antes pulava por não compilar, e o gate não provava nada) | `make upstream-gate` verde no x86-64, com as sondas de arm64 pulando e nomeando o motivo |
| 6 | documentos | DEBT-063 fechado, ADR-059, `08-upstream-triage.md` §4 com a correção, §7 da [`../audit/debt063-estimate.md`](../audit/debt063-estimate.md) com as três medições |

**O defeito, em uma frase.** `ccall_set_args()` fazia
`rp = cdataptr(lj_cdata_new(cts, did, sz))` e passava esse ponteiro ao C: o
objeto não estava na pilha, em tabela nem em campo de outro objeto, então o GC o
coletava no primeiro callback que rodasse — a cópia passa a ser ancorada na
pilha de valores até o fim da chamada, que é o mesmo mecanismo da struct de
resultado.

**Como foi medido sem `.so`.** O build arm64 local é musl estático e não carrega
biblioteca compartilhada; as funções da sonda foram linkadas no próprio binário
(`-no-pie`, símbolos lidos por `nm`) e chamadas por `ffi.cast`. É instrumentação
de medição, não código de produto: o binário de prova só existe no sandbox, e o
que ficou versionado são as sondas que o CI compila.

**O que fica declarado em aberto.** O **DEBT-067** (P2), a raiz do #1562; o
**#1565 continua aberto no upstream** (issue de 2026-12-23), então a correção é
deste fork e é candidata a relato; e o **Windows x64** fica sem verificação por
falta de runner, como a estimativa já previa.

## Etapa 29 — a release da correção do #1564 e o #1562 (concluída)

A etapa 28 fechou o #1564 com correção provada, e correção de resultado merece
release própria, sem esperar o ciclo seguinte (decisão do dono). Esta etapa
publicou essa release e, em seguida, atacou o #1562 pela alça que a etapa 28
tinha deixado escrita.

**O que foi feito.**

| passo | o que mudou | prova |
|-------|-------------|-------|
| 1 | notas da `0.0.26` em `docs/releases/compat55-0.0.26.md`, com o título de três blocos e sem o próprio SHA (o corpo da release nasce do arquivo do commit tagueado, e um número que só existe depois entraria como marcador — a armadilha da `0.0.24`) | `tools/docs/releases.lua` e `tools/docs/readme.lua` verdes; o grau do README passou a ser o da `0.0.26` |
| 2 | tag `v2.1-compat55-0.0.26` em `9bec3a6` e `release.yml` | run `52537367304` **verde**; 4 anexos (`linux-x86_64.tar.gz` 721 408 B, `src.tar.gz` 1 800 111 B, `.deb` 436 160 B, `SHA256SUMS.txt` 328 B); `refs/heads/v2.1` conferida em `b82d612`, `refs/tags/v2.1-compat55` parada em `3bd5c75` de propósito |
| 3 | a alça do DEBT-061: varredura do bloco **já remendado** (`T->mcode .. T->mcode + T->szmcode`, depois de `asm_tail_fixup()` e `asm_mcode_fixup()`) e anotação do IR na emissão (`emit_nm()` com `as->curins`) | a etapa 28 não achava a palavra porque o mapa de faixas por IR ficava no passe anterior ao que emitiu o código final (`lj_asm_trace()` remonta o traço quando o IR cresce); agora: `EMITNM curins=105 op=66 ai=eb40801f rn=19 rm=43`, `AHUV ref=105 type=19 isint=1 dest=43` |
| 4 | correção em `asm_ahuvload()`: tipo que exige GPR com destino em FPR carrega num GPR de rascunho e converte com `FCVT_F64_S32`; `addr`/`nil`/`pri` nessa situação abortam o traço com `LJ_TRERR_BADRA`; `rset_clear()` com `dest & 31` no lugar do deslocamento indefinido | sonda 1562 `PASS` em 400 rodadas, quatro execuções; caso `test/cases/regression/22_arm64_int_aload_fp.lua` verde — ADR-058 |
| 5 | contraprova e alcance | o caso 22 **falha** no binário sem a correção (`1 palavra inválida` numa das traces formadas) e passa com ela; suíte arm64 local sob qemu: **803 testes, 775 verdes, 3 falhas de ambiente** (`ext_bclist` com o `vmdef.lua` do workspace e dois `ext_thread_exdata` por `Symbol not found: luaL_newstate` no build estático), 25 pulos; x86-64, o programa do relato compilado contra interpretado em 300 rodadas: **0 divergências** |
| 6 | documentos | DEBT-061 fechado e **DEBT-067** aberto (a raiz: a cópia de slot que atravessa o LOOP sem o `CONV` do tipo do uso), ADR-058, `08-upstream-triage.md` §4 com a correção e o issue do upstream **aberto**, `docs/releases/README.md` com as duas linhas da `0.0.26` |
| 7 | **DEBT-063 estimado antes de implementar** (`docs/audit/debt063-estimate.md`): âncora no `lua_State` contra âncora na pilha da chamada, com `sizeof` medido do próprio header | âncora no `lua_State`: +8 B por thread (128 → 136 B), 3 escritas por argumento, 4 arquivos, **não** atende chamada aninhada nem erro no meio sem virar pilha; âncora na pilha da chamada: 0 B fixos, 2 escritas, atende os dois e reaproveita o `setcdataV` que a struct de retorno já usa — recomendação B1, com o buffer no `CCallState` como passo 2 condicionado a medição |
| 8 | contagens de pulo remedidas por flag, com build limpo, depois do caso novo | `LUAJIT_DISABLE_LUA52LIB` **60**, `LUAJIT_DISABLE_LUA52META` **62**, `LUAJIT_DISABLE_LUA54LIB` **42**, `LUAJIT_ENABLE_LUA55COMPAT` **10** — atualizadas no `ci.yml` e em `docs/build.md` (o job `flags` reprovou o push anterior por isso) |

**Prova de CI.** O primeiro push desta etapa (commit `0dc6b91`) reprovou os
quatro jobs `flags`: as contagens fixas de pulo tinham envelhecido em quatro cada
(dois testes do caso novo × ligado/desligado), e é a armadilha já registrada no
`docs/build.md`. Remedidas com build limpo e atualizadas no `ci.yml` e no
`docs/build.md`, o push de `c01976e` fechou verde: run `52539243522` (`ci`) com
os oito jobs — `x86-64`, `clean-clone`, `gdb`, `asan` e as quatro flags com
**60/62/42/10** pulos — e run `52539243593` (`multiarch`) com os cinco alvos,
`arm64-native` incluído, que é onde a sonda 1562 roda no gate.

**O defeito, em uma frase.** Depois do LOOP, a cópia de um `num MUL`/`num ULT`
cita o `ALOAD` inteiro do mesmo slot sem `CONV`; o uso em ponto flutuante aloca
esse ALOAD em `d11` (RID 43) e a guarda de tipo, que é de GPR, sai com o número 43
no campo de 5 bits — `A64F_M(43)` sem máscara joga o sexto bit no **bit 21**, que
separa a forma estendida da forma com deslocamento, e a palavra
`0xeb6b827f` (`cmp x19, x11, lsr #32` com o bit 21 ligado) não é instrução.

**O que fica declarado em aberto.** O **DEBT-067** (P2), que é a origem do IR mal
tipado e não o sintoma; o **#1562 continua aberto no upstream** (issue de
2026-12-20, sem correção), então a correção é deste fork e é candidata a relato
junto com o DEBT-067; e o **DEBT-063**, estimado nesta etapa, ainda pede as três
medições do §7 da estimativa (margem de pilha, tempo e chamada aninhada) antes
de virar ADR e código.

## Etapa 28 — o laço de iteração no arm64 local e a correção do #1564 (concluída)

Até aqui o arm64 era o único alvo com defeito reproduzível que **não** tinha como
ser iterado: o relato e a sonda rodavam no `arm64-native` do CI, e o único caminho
de volta de lá eram as anotações do check. Esta etapa construiu o caminho local —
e, com ele, fechou o **DEBT-062** (upstream #1564).

**O que foi feito.**

| passo | o que mudou | prova |
|-------|-------------|-------|
| 1 | `qemu-aarch64-static` 7.2.22 (biblioteca central, SHA256 conferido) e Zig 0.17.1 rodam no sandbox; build arm64-musl estático por `zig cc -target aarch64-linux-musl`, com `-DLUAJIT_NO_UNWIND` (musl não linka o `_Unwind_*` do `lj_err.c`) | `src/luajit -v` = `LuaJIT 2.1.ROLLING`, `jit.arch` = `arm64`, JIT ligado; a sonda 1564 reproduz a CI **em 0,23 s** |
| 2 | `-DLUAJIT_DEBUG_RA` no mesmo build: o log do alocador por instrução, mais um `fprintf` temporário em `emit_kdelta()` | `alloc K013 x27`, `remat K019 x23`, `KDELTA rd=23 k=681472 base=27 ref=32755 kx=679796` |
| 3 | `ASMState.hazard`: o registrador que a instrução escreve (posto em `ra_dest()`, zerado por instrução) e a recusa dessa base em `emit_kdelta()` | sonda 1564 `PASS` (2042242 dos dois lados), traço do mesmo tamanho (564 B, laço +324) — ADR-057 |
| 4 | caso `test/cases/regression/21_arm64_kdelta_dest.lua` (pulado fora do arm64) e **sondas corrigidas promovidas a gate**: `make upstream-gate`, sem `|| true` nos jobs arm64 e qemu | sem a correção o caso reprova com `expected 2042242, got 1360457`; com ela 4/4 no arm64 e 4 pulos no x86-64 |

**O defeito, em uma frase.** No arm64 o alocador pode entregar o **mesmo**
registrador ao destino de uma instrução e à constante que ela usa como operando
(reuso legítimo: lê antes de escrever), e `emit_kdelta()` — que materializa uma
constante *derivando* de outro registrador — lê esse registrador para um valor
que executa **depois** da escrita. O `subs w27, w27, w23` de IR[34] era seguido de
`add w23, w27, #1676`, e o adendo de v9 virava o v12 da iteração.

**Isto não é do fork.** `src/lj_emit_arm64.h` é idêntico ao `v2.1` (`b82d612`),
`src/lj_asm.c` difere em onze linhas que não tocam a alocação (o encaixe dos
back-ends de RISC-V e s390x) e o `ra_dest()` do fork é o do upstream: o `v2.1` em
arm64 tem o mesmo furo. A correção é deste fork e é candidata a relato no #1564.

**Números.** Suíte **415 casos / 830 execuções**, 826 verdes e os 4 pulos novos
(o caso do arm64 fora do arm64); dívida **9 abertos de 65** (56 fechados), com o
DEBT-062 fora e o DEBT-061 — o #1562, outro furo no mesmo arquivo — dentro. Sem
release: correção de defeito de runtime, entra no próximo ciclo.

**O que ficou aberto, com a alça curta.** O #1562 (DEBT-061) não é este defeito:
com e sem a correção ele reprova nas mesmas rodadas, com a mesma palavra
(`0xeb6b827f`, classe *add/subtract shifted register* com o bit 21 ligado e
`Rd=xzr`). A varredura da palavra não a encontra no código que passa por
`asm_ir()`; sobram a cabeça e a cauda do traço e os remendos de `asm_mcode`/
`patchtgt` — por aí começa a próxima rodada.

## Como reproduzir

```sh
make -j$(nproc)     # build
make test           # suíte completa
make inventory      # regenera docs/compat/matrix.md
make gdbtest        # extensão de gdb: exige `gdb` e build com `CCDEBUG=-g`
make upstream       # sondas das issues do upstream (dentro do `make compat`)
make upstream-gate  # só as já corrigidas (1551, 1560, 1563, 1564): reprova em regressão
```
