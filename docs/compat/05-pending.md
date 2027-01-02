# 05 — Fila de trabalho e riscos abertos

Documento curto por decisão da etapa 6c: aqui fica **o que fazer em seguida**,
na ordem. A lista completa de débitos — com localização, evidência, impacto,
alternativas e condição de encerramento — é
[`../audit/technical-debt.md`](../audit/technical-debt.md) (DEBT-*). O que já foi
entregue está em [`03-state.md`](03-state.md).

## Bloqueantes da etapa 7

Nenhum. A fila recomendada pela 6c foi executada na 6d: DEBT-001, DEBT-039,
DEBT-044, DEBT-040, DEBT-048 (gate de CI: x86-64, matriz, ppc como pendente
declarado, clone limpo) e, no fechamento da etapa, DEBT-024 (flags com pulo
declarado e job `flags`, ADR-026) e DEBT-025 (`make asan` e job `asan`). A etapa
7 está autorizada.

## Antes da etapa 7 (o que sobrou de barato)

Vazio. Os dois últimos itens baratos fecharam junto com a 6d; o que sobra no
catálogo é P2/P3 e depende de etapa ou de hardware (lista abaixo).

## Fila da etapa 7

0. **Feito antes de tocar no parser** (evidência em
   [`../audit/7-evidence.md`](../audit/7-evidence.md), decisão em ADR-027):
   `test/cases/regression/09_ident_global.lua` fixa que `global` é identificador
   comum em todas as posições que a 5.5 também aceita, e que atribuir à variável
   de controle do `for` compila hoje. A referência (Lua 5.5.1) passa os casos de
   `global` e **recusa compilar** o arquivo por causa da atribuição à variável de
   controle: a quebra está provada e localizada.
1. ~~`global` e `global <const>`~~ — **feito** (comando contextual, modo estrito
   por protótipo, `<const>`/`<close>`, matriz `LUA55-GLOBAL-KW` PARTIAL por causa
   de DEBT-051 e `LUA55-GLOBAL-CONST` OK; casos em `test/cases/55_global.lua`).
2. ~~`for` com variável de controle somente leitura atrás de
   `LUAJIT_ENABLE_LUA55COMPAT`~~ — **feito** (só a primeira variável, texto da
   referência, nenhum bytecode; matriz `LUA54-FOR-READONLY` PARTIAL com a flag no
   título, job `flags` com 2 pulos pinados; ADR-029).
3. ~~`table.create`~~ — **feito** (checagem de argumento da 5.5, mensagem nova
   `out of range`, matriz `LUA55-TABLE-CREATE` OK com sonda de contrato; casos
   em `test/cases/55_table_create.lua`, ADR-028).
4. ~~Medir com `make bench` e acrescentar carga de parser/laço~~ — **feito**
   (cargas de parser, laço interpretado, `//` e `<close>`; comparação em
   `7-evidence.md` §5.5), excepto rodar `make bench` no CI, que fica em DEBT-038.

## Fila da etapa 8 (executada)

A etapa 8 fez exatamente estes dois itens e nada mais, na ordem definida para
ela: o defeito crítico primeiro, a nomenclatura depois, nenhuma funcionalidade
nova.

| ordem | item | estado |
|-------|------|--------|
| 1 | **DEBT-053** — `<close>` em laço quente com o JIT ligado | **fechado.** Causa raiz: `BC_TBC` acima de `BC_FUNCF` na tabela de opcodes, sem casa na tabela de despacho estática; corrigido movendo o opcode, com regressão nos dois modos e `BCDUMP_VERSION` 0x81. Evidência em [`../audit/8-evidence.md`](../audit/8-evidence.md) |
| 2 | Nomenclatura de release em três blocos, título e pacote | **feito.** Títulos das sete releases anteriores renomeados (tag e anexos intactos), `make-deb.sh` e `release.yml` com os dois esquemas, `tools/packaging/check-deb-versions.sh` provando a ordem no dpkg |

## Fila imediata (depois da release `compat55-0.0.8`)

| ordem | item | por quê |
|-------|------|---------|
| 1 | **DEBT-051** — checagem de execução de `global` já definido | depende de opcode novo; entra junto da próxima mudança que mexer em bytecode (a etapa 8 mexeu, mas o escopo era o defeito) |
| 1b | **Notas da próxima release declaram a época `1:`** | o esquema Debian muda na `0.0.9` (`Version: 1:2.1+compat55-0.0.9-1`); as notas têm de declarar a troca e o motivo, com o número da ADR-030 e a ordem provada por `check-deb-versions.sh` |
| 2 | **DEBT-038** — `make bench` no CI | as cargas existem; falta o job informativo |
| 3 | **DEBT-002** — `<close>` desliga a gravação de traço na função | o custo continua, agora sem corrupção; mede-se com o bench que voltou a rodar com o JIT ligado |
| 4 | `collectgarbage("param")` e limite de cadeia `__call` | itens da 5.5 que a etapa 7 não cobriu (ainda ABSENT na matriz) |

## Organização do repositório

| item | estado |
|------|--------|
| front page `README.md` (o que é / o que não é / matriz reconciliada / compilar e testar / continuidade) | **feito**, com `make docscheck` no `make compat` e no CI |
| época `1:` no pacote Debian | **feito** no empacotador a partir da `0.0.9` (ADR-030); falta **declarar nas notas** da próxima release (item 1b acima) |
| branches em três blocos (ADR-031) | `v2.1` intocada; `v2.1-compat55` como referência pública no mesmo commit da área de trabalho; procedimento em [`../operations.md`](../operations.md#8-branches) |
| **pendência do dono:** branch padrão do repositório → `v2.1-compat55` | fora do escopo do agente (configuração do GitHub). Até lá a página inicial mostra o `README` do upstream em vez do `README.md` |
| triagem e contagem da dívida | **feita na etapa 9**: 21 abertos (5 executáveis adiados, 3 bloqueados com prova, 13 dependendo de decisão), 32 fechados, conferidos por `make debtcheck` |

## Fila da etapa 10 (compatibilidade, linguagem) — **executada**

A fila abaixo foi aprovada pelo dono e executada na etapa 10, menos os itens que
dependem de decisão e ficaram para depois (DEBT-051 e o par
DEBT-029/DEBT-031). Estado final em [`03-state.md`](03-state.md#etapa-10--linguagem-concluída)
e no [`../audit/technical-debt.md`](../audit/technical-debt.md#etapa-10--linguagem-concluída).

Ordenada por **valor para quem executa código das versões novas**, com custo e
risco para a base 5.1. As duas primeiras mudam o resultado de um programa real
(as demais mudam mensagem ou superfície de depuração); as que a VM do LuaJIT não
consegue representar sem ser reescrita não estão aqui — ficam `absent` com desvio
declarado (inteiros de 64 bits, coletor geracional, `_ENV`).

| ordem | item | valor para quem usa 5.2–5.5 | custo | risco para a base 5.1 |
|-------|------|------------------------------|-------|------------------------|
| 1 | ~~**DEBT-003** — `//` em cdata (`7LL // 2LL`)~~ **feito** | hoje é **erro**: quem usa FFI com inteiro de 64 bits perde o operador da 5.3 | baixo (~60 linhas em `lj_carith.c`, reaproveitando `lj_carith_divi64`) | baixo: caminho novo, nada existente muda |
| 2 | ~~**DEBT-005** — `ipairs` honrando `__index`~~ **feito** | divergência **silenciosa** da 5.2: o laço termina antes; é o pior tipo de quebra | médio (base lib + os sete `vm_*.dasc`; a tentativa anterior deu segfault) | médio: toca o caminho quente do `pairs`/`ipairs`; escrever os quatro casos **antes** |
| 3 | **DEBT-051** — checagem em execução de `global` já definido (**não entrou**: decisão do dono) | `LUA55-GLOBAL-KW` sai de PARTIAL: é a metade que falta da 5.5 | alto (opcode novo + `BCDUMP_VERSION`, 29 arquivos na etapa 6) | médio: camada de bytecode inteira |
| 4 | ~~**DEBT-028** — `table.unpack` honrando `__index`~~ **feito** | pequeno, mas 5.2+ conta com isso em tabelas esparsas | baixo | baixo |
| 5 | ~~**DEBT-030** — `debug.getlocal(level, -n)`~~ **feito, sem código** | depuradores e bibliotecas de teste usam | baixo | baixo |
| 6 | **DEBT-031** — `istailcall` | idem, e hoje o campo nem existe | médio (moldura do JIT) | médio (ABI de moldura) |
| 7 | **DEBT-029** — `debug.setuservalue` com valor não-tabela | raro, mas 5.2+ permite | médio (slot por userdata) | médio (ABI do `GCudata`) |
| 8 | ~~`LUA55-CALL-CHAIN` — cadeia de 15 `__call`~~ **feito** | raro | baixo | baixo |

**Dívida que acompanha a etapa 10** (não é compatibilidade, mas entra se a etapa
tocar o subsistema): DEBT-017 (`buildvm_lib.c`), DEBT-026 (harness), DEBT-041,
DEBT-045, DEBT-046 (publicação e log) — os cinco executáveis adiados na triagem
da etapa 9, com a condição de encerramento no catálogo.

**Fora de escopo por decisão registrada:** inteiros de 64 bits, coletor
geracional e os demais itens da coluna "decisão" da triagem. `_ENV` foi
reaberto pelo ADR-063. O suporte é parcial e limitado ao código-fonte com `E`.

## Depois da etapa 7, por custo crescente

| ordem | item | nota |
|-------|------|------|
| 1 | **DEBT-036 + DEBT-037** — x86 e mips/mips64 | x86 não monta com GCC 12; mips/mips64 sem execução; o contêiner do CI já tem o que falta |
| 2 | **DEBT-002** — `<close>` desliga a gravação de traço | doze tentativas de traço abortadas com `NYI: bytecode UCLO` num laço quente |
| 3 | **DEBT-005** — `ipairs` com `__index` | tentativa da etapa 4 deu segfault; o diagnóstico está no catálogo |
| 4 | **DEBT-003** — `//` em cdata | completar a 5.3 no FFI |
| 5 | **DEBT-032** — `_ENV` léxico | PR #3 adiciona modo `tE`; dump lexical e bytecode com `E` recusados |
| 6 | **DEBT-026** — harness com processo por arquivo e *timeout* | a suíte roda em menos de 1 s, então só importa com carga hostil |
| 7 | **DEBT-041/042/043/045/046/049** — publicação | tag presa ao commit, proveniência dos artefatos, actions fixadas por SHA |

## Fila depois da etapa 10

1. ~~**ADRs dos desvios aceitos**~~ — **feito**: ADR-032 (DEBT-004), ADR-033
   (DEBT-015), ADR-034 (DEBT-032; decisão de escopo parcialmente supersedida
   por ADR-063), ADR-035 (DEBT-035) e ADR-036 (DEBT-052),
   cada um com o comportamento pinado por teste quando é pinável e a condição de
   reabertura. Os quatro testes novos estão em
   `test/cases/regression/12_deviations.lua`.
2. ~~**DEBT-042**~~ — **feito**: ADR-037 e `release.yml` com atestação de
   proveniência (`actions/attest-build-provenance`) e sem `--clobber`; o que ela
   cobre e o que não cobre está em `docs/releases/README.md`. Primeira release a
   exercitar: `v2.1-compat55-0.0.9`.
3. ~~**Release `v2.1-compat55-0.0.9`**~~ — **publicada** (tag `206c06b`, run
   `52335140069`): pacote com `Version: 1:2.1+compat55-0.0.9-1` e anexo sem
   época no nome, notas declarando a época, a ordenação acima do pacote da
   distribuição, o commit da base `b82d612` e as cinco mudanças de comportamento
   da etapa 10, com atestação de proveniência no lugar de assinatura própria.
4. ~~**DEBT-029 e DEBT-031**~~ — **feito na etapa 11**: o uservalor da 5.2 virou
   um `TValue` próprio em `GCudata` e aceita qualquer valor (ADR-038), e
   `istailcall` ficou como desvio declarado com custo medido (ADR-039). Release
   `v2.1-compat55-0.0.10`.
5. **DEBT-051** agrupado com a próxima mudança de bytecode (nunca um bump
   isolado de `BCDUMP_VERSION`); ele **leva o DEBT-031 junto** se essa mudança
   mexer no formato de moldura.
6. O que sobra no catálogo são 5 executáveis adiados (DEBT-017, 026, 041, 045,
   046) e 3 bloqueados com prova de ambiente (DEBT-036, 037, 043).

## Fila imediata aprovada pelo dono (depois do item 12c)

1. **`gc` em tabelas**: rodada inicial de **medição**, com a flag **desligada** —
   ordem aprovada: tarefas de menor complexidade primeiro, `gc` em tabelas
   depois. Nada de comportamento muda nessa rodada.
2. ~~**Item 12c (LoongArch64)**~~ — **feito na etapa 31**: os 20 commits do PR
   #875 (ADR-060), construção cruzada, `make la64vm` e entrada própria na matriz
   em `debian:trixie`; o toolchain previsto na estimativa (§4.1 de
   [`07-estimate-ports.md`](07-estimate-ports.md)) é o que a entrada usa. O que
   resta é a primeira corrida verde da suíte sob `qemu-loongarch64`, que é a
   condição de encerramento declarada em
   [`11-loongarch64-port.md`](11-loongarch64-port.md) §4.
3. **DEBT-067 com sonda** (a raiz do #1562: a cópia de slot que atravessa o LOOP
   sem o `CONV` do tipo do uso), o próximo item aprovado.
4. **Em paralelo, P2/P3 e sem consumir a fila**: DEBT-060 (oráculo de IR),
   DEBT-065 e DEBT-066 (s390x). O **DEBT-068** nasceu e fechou na etapa 31.

## Riscos abertos

| risco | impacto | mitigação atual |
|-------|---------|-----------------|
| ppc sem execução (emulador não decodifica `0xfc17048e`) | regressão de ppc invisível; e **nenhuma semântica big-endian medida** por essa via | job não bloqueante, estado no resumo do run e artefato com o traço `-d in_asm` (DEBT-040, fechado); execução segue pendente em DEBT-037/MIK-93. Desde o item 12b a testemunha BE que **termina** a suíte é o **s390x**, e é dela que sai a medida ([`10-s390x-port.md`](10-s390x-port.md) §5) |
| s390x sem callbacks do FFI | a direção C→Lua da ABI não é verificada no único alvo BE que roda a suíte | erro nomeado, `SKIP` contado no `make ffiabi` e `H.needs("ffi_callbacks")` no caso da suíte; lacuna no **DEBT-065** (P2), com decisão na ADR-055 |
| sinal do zero em `math.floor`/`math.ceil` no s390x | `1/math.floor(-0.0)` dá `+inf` no alvo e `-inf` na referência | sonda do `diag.yml` a cada push; **DEBT-066** (P3) depende da PoP do z/Architecture antes de qualquer código |
| x86/mips/mips64 sem execução | handlers novos gerados e nunca rodados | catálogo DEBT-036/DEBT-037 |
| modelo de número aproximado (ADR-002/021) | `math.type(3.0)` responde `integer` | desvio declarado na matriz e testado |
| `_ENV` sem `E` | `local _ENV` não isola globais no modo padrão | documentado em [`../semantics.md`](../semantics.md) §6 e DEBT-032 |
| suíte nova, sem cobertura medida | ponto cego | DEBT-027 (medir cobertura de C) |

## Itens verificados na etapa 6c que **não** são débito

Não repita a investigação: `#cdata` (herdado do upstream, sem impacto de
compatibilidade), `__gc` em tabela e `math.maxinteger` (decisões registradas,
ADR-010/ADR-017), "cadeia de `__call` limitada a 7" e "fast path do `UCLO` só em
x86/x64" (afirmações antigas **erradas**: o limite era **1 nível** até a etapa
10, e agora são 15, o da 5.5 — ver DEBT-005 vizinho, `LUA55-CALL-CHAIN`; e os
sete back-ends têm o atalho). Detalhe e comandos em
[`../audit/technical-debt.md`](../audit/technical-debt.md), última seção.

## Etapa 13 — fila do inventário de forks, itens 1 a 9 (executada)

O inventário foi entregue em [`../inventory/forks.md`](../inventory/forks.md),
**sem importar código**, e a etapa 13 executou os três primeiros itens da fila da
§8, um por vez, cada um com prova e contraprova próprias (registro em
[`03-state.md`](03-state.md) §Etapa 13):

| # | item | estado |
|---|------|--------|
| 1 | defeito do sinal do zero em `math.floor`/`math.ceil` (MAD `aecfd466`) | **DEBT-054**, reproduzido no `arm64` **e** uma segunda divergência no `arm`, as duas corrigidas; caso `13_math_round_sign.lua` |
| 2 | `lua_resetthread` (openresty `dd18e26b`) | **feito**; ADR-045 (duas divergências deliberadas), sonda diferencial contra o Lua 5.4.9 e caso `54_resetthread.lua`; linha `LUA54API-RESETTHREAD` na matriz |
| 3 | limite de upvalues 60 → 120 (openresty `b6f2c457`) | **feito**; caso `14_upvalue_limit.lua`, custo medido (binário idêntico) |
| 4 | `table.clone` (openresty `617f1183`) | **feito** (etapa 14); sonda diferencial contra a origem (13 linhas idênticas), caso `ext_table_clone.lua`, ADR-046 (extensão de fork não vira linha de matriz) |
| 5 | `table.nkeys` + `table.isempty` (openresty) | **feito** (etapa 15); sonda `refprobe/table_count.lua` (15 linhas idênticas), caso `ext_table_count.lua`, com contraprova da guarda do `isempty` no traço |
| 6 | `table.isarray` (openresty) | **feito** (etapa 16); sonda `refprobe/table_isarray.lua` (22 linhas idênticas), caso `ext_table_isarray.lua`, contraprova da guarda no traço |
| 7 | `-bl` com constantes + opção `L` (openresty `9f6ec7f4` e `608553a7`) | **feito** (etapa 17); só ferramenta — sonda `refprobe/bclist.lua`, caso `ext_bclist.lua`, contraprova do repasse da linha; ADR-047 declara a divergência da lista `KN` (aqui começa no índice 0) |
| 8 | `jit.prngstate` (openresty `8b510167`) | **feito** (etapa 18); sonda `refprobe/jit_prngstate.lua` (21 linhas idênticas), caso `ext_jit_prngstate.lua`, duas contraprovas (semente de `g->prng` e escrita do estado) |
| 9 | `lua_hashstring` (tarantool `b8587faf`) | **feito** (etapa 19); sonda C `refprobe/lua_hashstring.c` (seções 1 e 2 idênticas), caso `ext_lua_hashstring.lua` pela API C, duas contraprovas de estado; ADR-048 declara que o hash é chaveado aqui |
| 10 | `luajit-gdb.py` (F7, tarantool `7396a120`) | **feito** (etapa 22); só ferramenta — a extensão entra **adaptada** (estados do interpretador, `LJ_TRACE_RECORD_1ST`, `g->str.mask`, comando novo `lj-exdata`), com sonda `gdb --batch` de 71 linhas contra a árvore nativa, contraprova de campo trocado e guarda de build sem `-g` (`test/tools/gdb/`, `make gdbtest`, job `gdb`); ADR-050 declara as quatro adaptações |
| 11 | `thread.exdata` + `thread.exdata2` (F8, openresty `c844a613` e `341aded9`) | **feito** (etapa 20); sonda C `refprobe/thread_exdata.c` e dois scripts, saída idêntica à origem, caso `ext_thread_exdata.lua`, duas contraprovas (herança e traço); ADR-049 declara a entrega conjunta dos dois campos e o `lua_resetthread` sem cópia |

A fila que resta, na ordem da §8 do inventário, sem mudança de critério:

10. ~~`luajit-gdb.py` (F7)~~ — **feito** na etapa 22, com `gdb` de verdade: a
    prova local usa um gdb 17.2 estático baixado do GitHub, e o CI repete o
    roteiro no job `gdb`. O custo real ficou dentro da estimativa: **2 rodadas**
    de 2–3 ([`07-estimate-ports.md`](07-estimate-ports.md) §6).
11. ~~`thread.exdata` + `thread.exdata2` (F8)~~ — **feito** na etapa 20.
12. portes RISC-V → s390x → LoongArch (F9) — etapa própria, com CI e
    hardware; **só começa com estimativa aprovada**. A estimativa está em
    [`07-estimate-ports.md`](07-estimate-ports.md): **RISC-V 4–5 rodadas**
    (valor alto), **s390x 3–4** (barato, mas é o único alvo big-endian),
    **LoongArch 5–7** (+2 se a toolchain tiver de ser construída). Total
    **12–16 rodadas** (o item 10 já saiu da conta), e cada porte é uma etapa
    com release própria.
    * ~~**12a — RISC-V 64**~~ — **feito** na etapa 24 (release `0.0.24`):
        21 commits importados com autoria preservada, cinco defeitos do delta
        contra esta árvore consertados, suíte de **804 execuções** e `make
        ffiabi` **16/16** no convidado, como job **bloqueante** (ADR-054,
        [`09-riscv64-port.md`](09-riscv64-port.md)). Custo real: mais rodadas
        que as 4–5 estimadas, porque a estimativa apontou o lugar errado (a ABI
        do FFI passou de primeira; o que mordeu foi semântica de compatibilidade
        e um offset de campo no `BC_TBC`).
    * **12b — s390x** — **próximo**. Risco declarado: é o único alvo
        big-endian, e a única testemunha BE do repositório (o ppc) não termina a
        suíte sob emulador (DEBT-037/MIK-86).
    * **12c — LoongArch** — só depois da rodada de toolchain (o cross compiler
        não está no `debian:bookworm`).
Fica **fora**, declarado na §6 do inventário: módulos internos do Tarantool
(`memprof`, `sysprof`, métricas), CMake do WohlSoft, multithreading do
`LuaJITMT`, redesenho do RaptorJIT, `moonjit` (arquivado), ofuscador, a sintaxe
própria do MAD e os espelhos sem patch (`corsix`, `fsfod`, `linux-on-ibm-z`).

## Etapa 4a: bit a bit 5.3 atrás de `LUAJIT_ENABLE_LUA53BITOPS`

* **Só x64.** Os dez `vm_*.dasc` restantes ainda truncam em silêncio; a flag em
  outra arquitetura para com `#error` em `lj_arch.h`. Cada arquitetura entra
  com o mesmo padrão do `ins_bitop` do x64 e fica marcada como "não verificada
  em hardware" até ter prova.
* **Não é 64 bits (4c).** Os valores continuam em int32; fora dessa faixa há
  erro explícito.
* **Gravação no JIT (4b, entregue).** O gravador emite guardas de fração e de
  faixa int32 e deixa o side-exit levar ao erro do interpretador. Constante com
  fração ou fora de int32 aborta o trace.
* Nenhum item desta etapa é alterado na matriz padrão (ela sonda o build sem
  flag).
