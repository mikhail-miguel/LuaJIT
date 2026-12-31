# 07 — Catálogo de débitos técnicos (etapa 6c)

Auditoria de código e de processo do fork, feita **sem alterar comportamento**:
os únicos commits de código desta etapa corrigem o que impedia a própria
contagem (dois itens, marcados `[corrigido na 6c]`).

Commit auditado: `e50b019` (head da branch no início da auditoria). Todas as
linhas citadas são desse commit. Reprodução de qualquer evidência:

```sh
git checkout e50b019
make -j"$(nproc)" && make test        # 217 casos, 434 execuções
```

Relatório da etapa, com contagens e mapa débito → issue do Linear:
[`6c-report.md`](6c-report.md). Cada item abaixo é auto-suficiente: linha
exata no commit auditado, evidência, impacto, critério, alternativa, custo,
recomendação e condição de encerramento.

## Como classificar

Criticidade (o que acontece se ninguém mexer):

| nível | critério |
|-------|----------|
| **crítica** | corrompe execução ou derruba o processo com entrada plausível, ou invalida o resultado de uma etapa já entregue |
| **alta** | divergência de semântica que quebra código de usuário, ou lacuna que impede o CI de ver uma regressão em caminho declarado suportado |
| **média** | limitação declarada com impacto mensurável (desempenho, manutenção, fragilidade de ferramenta) ou processo que atrasa a detecção |
| **baixa** | cosmético, manutenção local, documentação de detalhe |

Prioridade (quando resolver):

| nível | critério |
|-------|----------|
| **P1** | antes da etapa 7: é barato e protege o que já foi entregue |
| **P2** | junto da etapa que toca o subsistema; ou quando o custo de carregar o item passa a crescer |
| **P3** | quando houver hardware, ferramenta ou oportunidade; o desvio está declarado e testado |

Origem: **fork** (introduzido por este projeto), **upstream** (herdado, com
impacto demonstrado neste fork) e **processo** (compilação, CI, publicação,
documentação). Desenho intencional do upstream só entra se houver impacto
concreto: os casos verificados e descartados estão na última seção.

## Resumo

63 itens: `DEBT-001` a `DEBT-054` e `DEBT-056` a `DEBT-064`, contados por leitura mecânica do próprio
catálogo (o script de contagem está no relatório da etapa,
[`6c-report.md`](6c-report.md)).

| origem | itens | crítica | alta | média | baixa |
|--------|-------|---------|------|-------|-------|
| fork | 38 | 2 | 5 | 13 | 18 |
| upstream (com impacto demonstrado) | 4 | 0 | 3 | 0 | 1 |
| processo, CI e publicação | 12 | 0 | 2 | 6 | 4 |
| **total** | **54** | **2** | **10** | **19** | **23** |

| categoria | itens |
|-----------|-------|
| linguagem (inclui ABI) | 22 |
| cobertura de teste | 7 |
| CI | 6 |
| publicação | 4 |
| manutenção/robustez | 4 |
| build | 3 |
| desempenho | 3 |
| documentação | 3 |
| formato/integridade | 1 |
| escopo (etapas 7/8) | 1 |

Prioridade: **P1** 11 itens, **P2** 19, **P3** 24.

Estado: **4 abertos, 50 fechados**, contados por `tools/docs/debt.lua`
(`make debtcheck`), que lê o marcador do título e exige a linha de triagem em
todo item aberto. Fechados na **6c**: DEBT-021, DEBT-023, DEBT-047. Na **6d**:
DEBT-001, DEBT-024, DEBT-025, DEBT-039, DEBT-040, DEBT-044, DEBT-048. Na **8**:
DEBT-053. Na **9**: DEBT-002, 006, 007, 008, 009, 010, 011, 012, 013, 014, 016,
018, 019, 020, 022, 027, 033, 034, 038, 049, 050. Na **10**: DEBT-003, 005, 028 e
030 por código e teste, DEBT-004, 015, 032, 035 e 052 por **decisão registrada**
(ADR-032 a ADR-036) e DEBT-042 por código e decisão (ADR-037) — o marcador do
título diz qual dos dois foi. Na **11**: DEBT-029 por código (ADR-038) e
DEBT-031 por decisão declarada (ADR-039). Na **13**: DEBT-054 por código e
contraprova em duas arquiteturas de CI.
Item fechado não sai da lista: ele guarda o registro do defeito, da evidência e
do que o encerrou, como as notas de release históricas.

Os dois itens de criticidade **crítica** do catálogo são o DEBT-001 (fechado na
6d) e o DEBT-053 (fechado na 8): **nenhum item crítico aberto**. Nenhum dos **onze** itens
**P1** está aberto: os quatro abertos são todos **P2**.

---

# Itens conhecidos da ordem da etapa, re-verificados

Os quinze desvios que a ordem da etapa mandou re-checar, um a um, no código do
commit auditado. Veredicto: **confirmado** (o desvio existe e foi medido),
**resolvido** (existiu e não existe mais), **não reproduzido** (a leitura de
código e o teste dizem que a afirmação não vale). Nenhum item ficou sem
veredicto.

| # | item da ordem | veredicto | débito | evidência |
|---|---------------|-----------|--------|-----------|
| 1 | `ipairs` honrando `__index` foi revertido após segfault | confirmado | DEBT-005 | `lib_base.c:115` sem consulta a metatabela; sonda: `ipairs` sobre tabela com `__index` → **0 iterações** |
| 2 | `utf8.charpattern` sem NUL | confirmado | DEBT-013 | `lib_string.c` (padrão sem `\0`); `gsub` não casa o NUL final. A hipótese de o padrão casar NUL por acidente **não se reproduziu** |
| 3 | inteiros acima de 2^53 em `string.pack` | confirmado | DEBT-012 | `lib_string.c` converte por `double`; sonda: `string.unpack("i16", string.pack("i16", 2^53+1))` -> `9007199254740992`, um a menos |
| 4 | `math.randomseed` sem valores de retorno | confirmado | DEBT-014 | `math.randomseed(1,2)` devolve **0** valores; a referência devolve semente inicial e final |
| 5 | `math.random(0)` limitado a 53 bits | confirmado | DEBT-014 | mesma função; `math.random(0)` nunca produz bit 54..64 (`math.maxinteger` é `nil` no fork) |
| 6 | `collectgarbage("generational")` e `"incremental"` | confirmado | DEBT-009 | ambos são aceitos e caem no mesmo coletor; `collectgarbage("count")` devolve 1 valor onde a referência devolve 2 |
| 7 | `debug.setcstacklimit` como stub | confirmado | DEBT-010 | `lib_debug.c` devolve `true` sem efeito, não há limite de pilha C configurável |
| 8 | `__gc` em tabelas recusado | confirmado | DEBT-033 | `setmetatable` com `__gc` em tabela é aceito, mas o finalizador nunca roda (só `cdata` é finalizado) |
| 9 | `yield` dentro de `__close` | confirmado | DEBT-006 | `lj_meta.c` chama `__close` fora de contexto de corrotina yieldable; tentativa levanta erro |
| 10 | `coroutine.close` roda `__close` na thread corrente | confirmado | DEBT-007 | `lib_base.c` (`coroutine_close` -> `lj_state_closetbcthread`); sonda: dentro do `__close` chamado por `coroutine.close(co)` a partir do thread principal, `coroutine.running() == co` e **false** |
| 11 | `BC_TBC` é NYI no gravador de traço | confirmado | DEBT-002 | `lj_record.c:2785-2790`; sonda com `-jv`: **12 tentativas, todas `NYI: bytecode UCLO`**, nenhum traço gravado |
| 12 | bloco de execução ppc com `continue-on-error` condicional | confirmado | DEBT-040 | `multiarch.yml:123`; run `52260368202` é `success` e contém `::error::` do ppc |
| 13 | release criada à mão porque o workflow só anexa artefatos | confirmado | DEBT-041 | `release.yml` só faz upload de *assets*; a release de `compat-6b` foi criada por comando manual |
| 14 | `gh release create --target` põe a tag no head do branch | confirmado | DEBT-041 | aconteceu na `compat-6b`; a tag teve de ser conferida contra o commit `99ee53e` |
| 15 | áreas onde o guia de estilo/documentação não está aplicado | confirmado | DEBT-050 | `test/README.md` descreve contagem antiga; documentos de etapa divergem do código em três pontos (ver DEBT-050) |

Contagem: **15 confirmados, 0 resolvidos, 0 não reproduzidos**. A única
hipótese derrubada é a sub-afirmação do item 2 (casamento acidental de NUL), que
está registrada em "Verificações que não confirmaram débito".

# Débitos introduzidos pelo fork

## Triagem da etapa 9

A etapa 9 não acrescenta compatibilidade: ela classifica a dívida aberta e
resolve o que é executável. Cada item aberto recebeu um dos três grupos abaixo,
na linha **Triagem (etapa 9)** do próprio item, com a justificativa e — quando
existe — a prova reproduzível.

| grupo | significado | itens |
|-------|-------------|-------|
| **executável** | fecha neste ambiente, com teste e contraprova | resolvidos nesta etapa ou adiados com o motivo escrito |
| **bloqueado** | limitação técnica do ambiente, com comando e erro registrados | não fecha aqui de jeito nenhum |
| **decisão** | mexer seria decidir a postura de compatibilidade do projeto | não foi resolvido nem contornado |

<!-- debitos:start -->
| medida | valor |
|--------|-------|
| itens no catálogo | 81 |
| fechados (marcador no título) | 78 |
| **abertos** | **3** |
| abertos: executáveis | 0 |
| abertos: bloqueados | 0 |
| abertos: dependem de decisão | 3 |

| criticidade | abertos |
|-------------|---------|
| crítica | 0 |
| alta | 0 |
| média | 2 |
| baixa | 1 |
<!-- debitos:end -->

As duas tabelas acima são **derivadas do catálogo**, não digitadas:
`tools/docs/debt.lua` (`make debtcheck`, dentro do `make compat`) conta os itens
pelo marcador do título, exige a linha de triagem em todo item aberto e falha se
o número citado em [`../compat/03-state.md`](../compat/03-state.md) divergir.

### Fechados nesta etapa (21)

Vinte e um itens fecharam, e a maioria não por código novo: o catálogo estava
desatualizado em relação a decisões que já existiam (ADR) e a testes que já
fixavam o comportamento. Fechar exigiu **provar** a condição de encerramento,
não reescrevê-la.

| item | como fechou | evidência |
|------|-------------|-----------|
| DEBT-002 | desvio declarado: a função com `<close>` roda no interpretador, e a ADR diz por quê | ADR-020; carga `close per iteration` no `make bench`; `54_tbc.lua` e `11_close_jit.lua` |
| DEBT-006 | `yield` em `__close` recusado, fixado por teste | ADR-020(b); `regression/12_deviations.lua` (novo) |
| DEBT-007 | `__close` do `coroutine.close` roda na thread corrente, fixado por teste | ADR-020(a); `regression/12_deviations.lua` (novo), com `H.needs("coroutine_close")` |
| DEBT-008 | interruptor de avisos por processo, declarado | ADR-019 (último parágrafo); testes de `warn` em `54_lib.lua` |
| DEBT-009 | `collectgarbage("generational")` aceito e respondendo a verdade | ADR-019; `54_lib.lua` |
| DEBT-010 | `debug.setcstacklimit` é stub fiel à referência | ADR-019; `54_lib.lua` |
| DEBT-011 | modelo numérico em `double`, declarado | ADR-002 e ADR-021; `53_math_type.lua` |
| DEBT-012 | `i16`/`I16` acima de 2^53, declarado | ADR-013; teste de fronteira em `53_strpack.lua` |
| DEBT-013 | `utf8.charpattern` sem NUL, com a alternativa documentada | ADR-011; linha nova em [`../semantics.md`](../semantics.md); `53_utf8.lua` |
| DEBT-014 | `math.random(0)` em 53 bits e `randomseed` sem retorno | ADR-014; `53_math.lua` |
| DEBT-016 | truque de sinal do operando D documentado dos dois lados, sem uso novo | comentários em `lj_parse.c` e `lj_state.c`; um único produtor (`lj_parse.c:1666`) e um único consumidor (`lj_state.c:238`) |
| DEBT-018 | `//` no lexer atrás de macro de texto, nenhum token novo | `IDIV_TOKEN_TEXT` só em `lj_lex.h:21` e `lj_lex.c:38` |
| DEBT-019 | invariante dos metamétodos verificada pelo compilador | cinco `LJ_STATIC_ASSERT` em `lj_obj.h`; **contraprova**: inserir um metamétodo no meio da sequência faz a build falhar com `STATIC_ASSERTION_FAILED` |
| DEBT-020 | fecho da corrotina em `lj_state.c` | `lj_state_coreset()`/`lj_state_coclose()`; nenhum `co->status` no caminho de fecho de `lib_base.c`; suíte verde |
| DEBT-022 | regra das formas de sonda no cabeçalho, com guarda mecânica | `test/tools/inventory.lua` (formas 1–3 e `subprocess_probes`); matriz idêntica byte a byte |
| DEBT-027 | cobertura de C medida e publicada | `make coverage`; [`coverage.md`](coverage.md) (22 301 linhas, 56,3 %, 22 arquivos abaixo de 50 %) |
| DEBT-033 | `__gc` de tabela fora de escopo, com a alternativa | ADR-010 (`ffi.gc`, `newproxy`); tabela de [`../semantics.md`](../semantics.md) |
| DEBT-034 | `select(-1)` mantém a semântica 5.1 | ADR-004; `regression/01_core.lua` |
| DEBT-038 | o `bench` cobre os caminhos que o fork mudou | cargas de `//`, `<close>`, parser e laço interpretado; números em `03-state.md` |
| DEBT-049 | `make deb TAG=…` em árvore sem `.git` | construído e verificado em cópia exportada com `git archive`; sem `TAG`, mensagem clara em vez do erro do `git describe` |
| DEBT-050 | documentação da suíte alinhada ao código | `test/README.md` (gate com `docscheck`, formas de sonda, 38/32/34) |

### Bloqueados (3) — prova reproduzível

| item | comando executado | resultado |
|------|-------------------|-----------|
| DEBT-036 | `make TARGET_LJARCH=x86 -j4` | `cc1: error: CPU you selected does not support x86-64 instruction set` (sem multilib; `i686-linux-gnu-gcc` e `qemu-i386` ausentes) |
| DEBT-037 | `command -v qemu-i386 qemu-arm qemu-ppc qemu-mips qemu-mipsel arm-linux-gnueabihf-gcc gcc-powerpc-linux-gnu mips-linux-gnu-gcc i686-linux-gnu-gcc` | todos MISSING: só x86-64 roda aqui; a execução por arquitetura existe apenas nos jobs `multiarch` |
| DEBT-043 | `curl -sS -m 8 https://registry-1.docker.io/v2/` | `OpenSSL SSL_connect: SSL_ERROR_SYSCALL` (000): o digest do `debian:bookworm` não pode ser resolvido deste ambiente |

### Dependem de decisão do dono (13) — o que falta decidir

Estas treze linhas são o registro da triagem da etapa 9. Quatro delas foram
consumidas pela etapa 10 (DEBT-003, 005, 028 e 030, fechadas na seção
[`## Etapa 10`](#etapa-10--linguagem-concluída)); as nove restantes continuam
abertas e são as mesmas da tabela do topo.

| item | decisão que falta |
|------|-------------------|
| DEBT-003 | autorizar a etapa que implementa `//` em cdata (`lj_carith.c`): é funcionalidade nova |
| DEBT-004 | aceitar o desvio por ADR (não há build "antes" com `//` para medir) ou autorizar o caminho rápido |
| DEBT-005 | autorizar `ipairs` com `__index`, com os quatro casos escritos antes (a tentativa anterior deu segfault) |
| DEBT-015 | aceitar `out of memory` no teto do vetor de `<close>` ou autorizar a mensagem própria |
| DEBT-028 | autorizar `table.unpack` honrando `__index` (a matriz passaria a refletir outro status) |
| DEBT-029 | aceitar o desvio de `debug.setuservalue` ou autorizar o slot novo por userdata (ABI) |
| DEBT-030 | autorizar `debug.getlocal(level, -n)` como entrega da 5.2 |
| DEBT-031 | aceitar o desvio de `istailcall` ou autorizar a mudança de moldura (`lj_frame.h`, JIT) |
| DEBT-032 | PR #3 implementa `_ENV` lexical opt-in `tE`; dump lexical e bytecode com `E` recusados |
| DEBT-035 | encerrar o item como escopo (aponta `02-plan.md`) ou destrinchá-lo em itens verificáveis |
| DEBT-042 | criar a chave de assinatura, ou declarar que a proveniência do GitHub substitui a assinatura do `.deb` |
| DEBT-051 | autorizar a etapa que mexe em bytecode (opcode `ERRNNIL` + `BCDUMP_VERSION`) |
| DEBT-052 | aceitar o texto do upstream (`'?'`, medido igual na base `b82d612`) ou autorizar a divergência |

### Executáveis, adiados (5)

Não fecharam nesta etapa por custo ou por dependerem de algo que só uma release
produz. A condição de encerramento de cada um continua no item.

| item | por que ficou para depois |
|------|---------------------------|
| DEBT-017 | gerador de `libdef` sem `strcmp` de macro: mexe em `buildvm_lib.c` e nas três variantes de build |
| DEBT-026 | harness com timeout, isolamento e falha esperada: mexe no runner que todo o CI usa |
| DEBT-041 | automatizar a criação da release: fecha em **duas** releases verificadas, e esta etapa não gera release |
| DEBT-045 | log de job como artifact: precisa de uma falha reproduzível para provar |
| DEBT-046 | publicação sem passo manual: depende de DEBT-041 e da mesma prova |

## Etapa 10 — linguagem (concluída)

A etapa 10 é a única até aqui que **acrescenta funcionalidade de
compatibilidade**: cinco mudanças de linguagem, uma por vez, na ordem aprovada
pelo dono. Cada item tem commit próprio, teste diferencial contra a referência
quando ela existe, suíte completa, as variantes de flag, GC64, ASan e a matriz
reconciliada.

| ordem | item | o que mudou | onde está a prova |
|-------|------|-------------|-------------------|
| 1 | DEBT-003 | `//` entre cdata: `CCHARITH(idiv)` em `lj_carith.c`, divisão de 64 bits com sinal e sem sinal, truncando para menos infinito, mais `MM_idiv` na resolução de metamétodo | `53_cdata_idiv.lua` (on+off), diferencial contra lua5.3.6, sonda `LUA53-IDIV-CDATA` (nova) em OK |
| 2 | DEBT-028 | `table.unpack` deixou de ser o alias do `unpack` da 5.1: `LJLIB_CF(table_unpack)` com `lua_gettable` quando há `__index`, e `recff_table_unpack` que recusa gravar traço nesse caso | `52_table.lua` 18/18, diferencial contra lua5.3.6, sonda `LUA52-UNPACK-INDEX` PARTIAL→OK |
| 3 | DEBT-030 | **nada de código**: a evidência do catálogo estava errada — o índice negativo conta do **primeiro** vararg, e o fork já respondia igual a lua5.3.6 | cinco casos em `52_base.lua`, sonda `LUA52-GETLOCAL-VARARG` corrigida, ABSENT→OK |
| 4 | `LUA55-CALL-CHAIN` | `lj_meta_call()` segue a cadeia de `__call` até 15 níveis (antes: um só), com `LJ_MAX_CALLCHAIN` e recusa no 16º | `55_callchain.lua` (on+off), lua5.4.8 como referência de forma de argumentos, sonda ABSENT→OK |
| 5 | DEBT-005 | `ipairs` honra `__index`: desvio para o corpo C nos sete `vm_*.dasc`, iterador em C com `lua_gettable` e guarda de metatabela no gravador de traço | os quatro casos de encerramento escritos **antes** da implementação em `53_ipairs.lua`, diferencial contra lua5.3.6/5.4.8, sonda ABSENT→OK, suíte verde em x86-64, arm64 e arm 32 bits |

**Matriz.** Uma verificação nova (a de `//` em cdata) e quatro que mudaram de
estado: `LUA52-UNPACK-INDEX` PARTIAL→OK; `LUA52-GETLOCAL-VARARG`,
`LUA53-IPARIS-INDEX` e `LUA55-CALL-CHAIN` ABSENT→OK. Fim da etapa: **88
verificações — 59 OK, 7 PARTIAL, 22 ABSENT** (início: 87 — 54/8/25).

**Suíte.** De 264 casos / 528 execuções para **306 casos / 612 execuções**, com
as variantes de flag em 568+44, 580+32, 578+34 e 610+2. O pulo extra de
`LUAJIT_DISABLE_LUA52LIB` (38→44) obrigou a corrigir a contagem cravada no job
`flags` e nos documentos que a citam — o CI reprovou por isso antes de a etapa
fechar, que é o comportamento desejado.

**Desvios novos, pinados por teste em vez de escondidos:**

* `table.unpack` usa `#t` cru como fim default (a 5.3 respeita `__len`) e exige
  tabela no primeiro argumento (a 5.3 aceita qualquer valor com comprimento);
* a cadeia de `__call` passa só o objeto chamado como argumento extra, onde a
  referência passa cada intermediário (`f(t, ...)` contra `f(a, t, ...)`), porque
  o VM reserva um único slot para o desvio de metamétodo;
* `debug.getlocal` com índice negativo e tail call que também tem parâmetros
  fixos responde `nil`, igual ao commit base `b82d612` (herdado do upstream);
* `ipairs` sobre tabela cujo valor falta com `__index` fica no interpretador: o
  protocolo de gravação de fast function não consegue pós-processar o resultado
  de um metamétodo.

**Duas armadilhas iguais, documentadas no código:** `lj_tab_getstr` e
`lj_tab_getint` devolvem `NULL`, não um `TValue` em `nil`; testar `tvisnil` no
resultado dereferencia o NULL. As duas versões que caíram nisso (em
`table.unpack` e no gravador de `ipairs_aux`) segfaultaram na primeira execução.

## DEBT-001 — Dump de bytecode é aceito entre versões incompatíveis e derruba o processo `[resolvido na 6d]`

- **Origem:** fork (etapa 4) · **Categoria:** formato ·
  **Criticidade:** crítica · **Prioridade:** P1
- **Local:** `src/lj_bc.h:103-125` (três opcodes `IDIV*` inseridos **no meio** do
  bloco aritmético), `src/lj_bc.h:206-215` (`TBC` no fim), `src/lj_bcdump.h:39`
  (`BCDUMP_VERSION` continua `2`).
- **Problema:** inserir opcodes no meio renumera todos os seguintes. O
  `BCDUMP_VERSION` não mudou, e é o único campo que o carregador compara
  (`lj_bcread.c`, `bcread_header`): um dump gerado por qualquer build anterior
  à etapa 4 — inclusive o upstream 2.1 puro — passa na checagem de versão e é
  interpretado com a numeração errada.
- **Contexto:** a etapa 4 precisava de três opcodes aritméticos novos e os
  colocou junto dos irmãos (`ADDVN/SUBVN/...`), o que é o lugar legível. O
  comentário de `BC_TBC` mostra que a consequência foi percebida depois: aquele
  opcode foi anexado ao fim "on purpose" para não renumerar nada. O item ficou
  registrado como risco em `docs/compat/05-pending.md` ("Riscos abertos"), sem
  correção.
- **Evidência:** dump produzido pelo binário da base `b82d612`
  (`/tmp/upstream.dump`, 170 bytes) carregado pelo binário deste commit:

  ```
  $ ./src/luajit /tmp/loadchunk.lua
  LOADED (dump accepted)
  Segmentation fault (exit 139)
  $ /tmp/base/src/luajit /tmp/loadchunk.lua
  LOADED (dump accepted)
  run: true 22 3 xx
  ```

  Script em `/tmp/loadchunk.lua` (reproduzível: `loadfile` + `pcall`). O mesmo
  vale para dumps de `compat-3b`/`compat-4` carregados por `compat-6b`.
- **Relacionados:** DEBT-019 (`MM_idiv` fora da ordem aritmética, mesma etapa),
  `docs/compat/05-pending.md` seção "Riscos abertos".
- **Impacto:** funcional (crash), segurança (um `.luac` de terceiro executa
  bytecode reinterpretado), compatibilidade (`string.dump` entre versões do
  próprio fork).
- **Alternativas:** (a) `BCDUMP_VERSION = 0x80` — uma linha, dumps antigos
  passam a ser recusados com "bad byte-code format", custo ~0, risco ~0; (b)
  mover `IDIV*` para o fim do `BCDEF`, mantendo a numeração da base — custo
  pequeno, mas não resolve dumps já gerados por `compat-4/5/6`; (c) campo de
  versão próprio por opcode — custo alto, sem ganho sobre (a).
- **Recomendação:** (a), agora. A decisão está em ADR-024.
- **Encerramento:** `BCDUMP_VERSION` diferente de `2`; teste na suíte que
  carrega um dump embutido (base64) e exige recusa; `compat-6b` → próximo
  release recusando dumps antigos com mensagem, documentado nas notas.
- **Resolução (6d):** `BCDUMP_VERSION` passou a `0x80` em
  `src/lj_bcdump.h:47`, com o motivo e a regra do próximo bump escritos ao lado
  (ADR-024, `compat/04-decisions.md`). Cinco casos em
  `test/cases/regression/08_bcdump.lua`: os dois dumps reais de antes do bump
  (fork `e50b019` e upstream `b82d612`) embutidos em hex, ambos recusados com
  `cannot load incompatible bytecode` e o nome do chunk na mensagem; um dump
  atual com o byte de versão forçado de volta a `2`, recusado pelo mesmo motivo
  (para a garantia não depender dos fixtures); ida e volta de dump novo
  (resultados e nome de origem preservados); ida e volta de dump *stripped*
  (resultados preservados, sem nome de origem). Controle negativo: com a versão
  de volta em `2`, três dos cinco casos falham. Suíte em 222 casos / 444
  execuções, verdes. Commit `69f81a9`.
## DEBT-002 — gravação de BC_TBC [desvio declarado na 9, implementação pendente]

Experimentos revertidos. A linha 36 compilou sem fecháveis ativos. Restaram dez abortos TBC. Ver a saída bruta em `contracts.md`.

- **Experimento revertido.** Em 6e11e70d, snapshots ao redor de TBC
  para nil/false deslocaram quatro abortos para UCLO. Dez abortos TBC
  permaneceram. Sem prova de restauração para slots ativos. Saída bruta
  em docs/audit/contracts.md. A implementação permanece pendente.


- **Revalidação em 9eddf7d9:** a sonda ampliada de contracts.md reproduz
  ordem, reentrada e substituição do erro em 12.848 bytes, com 14 abortos
  TBC. Ainda falta executar as saídas laterais em torno da publicação.

- **Origem:** fork (etapa 6) · **Categoria:** desempenho · **Criticidade:**
  alta · **Prioridade:** P2
- **Local:** `src/lj_record.c:2785-2790` (`BC_UCLO`, `BC_FNEW`, `BC_TBC` →
  `LJ_TRERR_NYIBC`).
- **Problema:** qualquer função que declare uma variável `<close>` aborta a
  gravação do traço, então o corpo dela roda sempre no interpretador — inclusive
  laços quentes que nada têm a ver com o fechamento.
- **Contexto:** os três opcodes exigem cooperação do gravador (estado do
  `ntbc`, fechamento de upvalues) que não foi implementada; abortar é correto e
  seguro, e está registrado em ADR-020.
- **Evidência:** mesmo laço, com e sem `<close>` (`/tmp/t1.lua`, `/tmp/t2.lua`):

  ```
  $ LUA_PATH="./src/?.lua;;" ./src/luajit -jv /tmp/t1.lua 2>&1 | grep -c '^\[TRACE'
  2
  $ LUA_PATH="./src/?.lua;;" ./src/luajit -jv /tmp/t2.lua 2>&1 | grep -c '^\[TRACE'
  12
  $ ... | head -2
  [TRACE --- (1/3) t2.lua:3 -- NYI: bytecode UCLO
  ```

  Doze tentativas, nenhuma compilada; a versão sem `<close>` compila.
- **Relacionados:** DEBT-005 (`__close` não pode dar `yield` — mesma família de
  limitação), ADR-020.
- **Impacto:** desempenho (função inteira interpretada), manutenção (o
  gravador precisa aprender dois opcodes).
- **Alternativas:** (a) ensinar o gravador a tratar `TBC` com pendência
  (`IR_` novo ou *snapshot* no fechamento) — custo alto, risco médio;
  (b) não abortar quando a variável já foi fechada na mesma gravação — custo
  médio, ganho parcial; (c) manter e medir com `make bench` — custo zero.
- **Recomendação:** (c) até existir carga real com `<close>` em laço quente;
  depois (b). Se a etapa 7 tocar o gravador por outro motivo, reavaliar (a).
- **Encerramento:** teste de desempenho com `<close>` em laço quente dentro de
  ±5 % da versão sem `<close>`, ou ADR declarando que a função com `<close>`
  roda interpretada e por quê.

## DEBT-003 — `//` não existe para cdata (FFI) [resolvido na 10]

- **Origem:** fork (etapa 4) · **Categoria:** linguagem ·
  **Criticidade:** alta · **Prioridade:** P2
- **Local:** `src/lj_carith.c` (tabela `cid_*`/`CCHARITH` sem divisão inteira),
  `src/lj_meta.c:230` (só o caminho numérico conhece `MM_idiv`).
- **Problema:** `7LL // 2LL` levanta "attempt to perform arithmetic on a cdata
  value": o operador existe na linguagem, mas não no suporte a inteiros de 64
  bits do FFI.
- **Contexto:** a etapa 4 implementou `//` para números e para metamétodos;
  cdata exige uma operação nova em `lj_carith.c` (divisão com sinal e sem
  sinal, 64 bits, com detecção de divisão por zero).
- **Evidência:** `./src/luajit -e 'print(pcall(function() return 7LL // 2LL end))'`
  → `false  attempt to perform arithmetic on a cdata value`.
- **Relacionados:** DEBT-004, matriz `LUA53-IDIV`.
- **Impacto:** funcional (quem usa FFI para inteiros de 64 bits perde o
  operador), compatibilidade parcial com 5.3.
- **Alternativas:** (a) `CCHARITH(idiv, ...)` em `lj_carith.c` reaproveitando
  `lj_carith_divi64` — custo médio, risco baixo, ~60 linhas; (b) deixar como
  está e declarar na matriz — custo zero.
- **Recomendação:** (a) na etapa que tocar FFI/aritmética; até lá manter a
  linha da matriz e o texto de erro.
- **Encerramento:** `7LL // 2LL == 3LL`, `-7LL // 2LL == -4LL`, divisão por zero
  com a mensagem da referência, e casos na suíte (JIT ligado e desligado).
- **Triagem (etapa 9):** decisao — implementar `//` para cdata é funcionalidade **nova** de compatibilidade (CCHARITH em `lj_carith.c`), proibida nesta etapa. Decisão que falta: autorizar a etapa de linguagem que toca `lj_carith.c`/FFI.
- **Fechamento (etapa 10):** `CCHARITH(idiv)` em `src/lj_carith.c` para as quatro
  combinações de sinal (`divi64`/`divu64` novos, truncando em direção a menos
  infinito, não `lj_carith_divi64`, que trunca em direção a zero), `MM_idiv` na
  resolução de metamétodo, e mesma resposta no interpretador e no JIT.
  Evidência: `7LL // 2LL == 3LL`, `-7LL // 2LL == -4LL`, `-7LL // -2LL == 3LL`,
  `7LL // 0LL` com a mensagem da referência e `math.mininteger // -1LL`
  saturando; diferencial contra lua5.3.6; `test/cases/53_cdata_idiv.lua`
  (on+off); sonda `LUA53-IDIV` em OK; ASan sem relato.

## DEBT-004 — `//` não tem caminho rápido no interpretador [desvio declarado na 10]

- **Origem:** fork (etapa 4) · **Categoria:** desempenho · **Criticidade:**
  média · **Prioridade:** P3
- **Local:** `src/vm_x64.dasc:3457-3475` (`ins_idiv` salta para
  `->vmeta_arith_*`), equivalente nos demais backends.
- **Problema:** todo `BC_IDIV*` faz uma chamada C a `lj_meta_arith`, mesmo com
  dois números; as outras operações aritméticas têm caminho em máquina.
- **Contexto:** decisão explícita, escrita no próprio arquivo: duplicar a lógica
  de metamétodo em sete backends não se pagava porque o JIT compila o laço
  quente (e no laço compilado o `//` vira `IR_DIV`+`FPMATH FLOOR`).
- **Evidência:** leitura de `src/vm_x64.dasc:3457-3475`; `make bench` não tem
  carga com `//` (lacuna de medição, DEBT-038).
- **Relacionados:** DEBT-002, DEBT-038, matriz `LUA53-IDIV`.
- **Impacto:** desempenho apenas em carga interpretada (JIT desligado, função
  não compilável, `LUAJIT_DISABLE_JIT`).
- **Alternativas:** (a) `ins_arith divsd` + piso (`roundsd`/`vm_floor`) por
  backend — custo médio-alto em sete arquivos, risco médio (divisão por zero,
  sinais); (b) fatorar o corpo C para um `lj_vm_idiv` e chamar do backend —
  custo baixo, ganho pequeno; (c) manter.
- **Recomendação:** (c) com medição: só implementar se `make bench` mostrar
  regressão relevante numa carga real (a suíte já roda com JIT desligado, então
  correção não está em jogo).
- **Encerramento:** carga de benchmark com `//` em laço, número antes/depois
  registrado em `03-state.md`, ou ADR mantendo o desvio.
- **Triagem (etapa 9):** decisao — a condição pede número antes/depois, e não existe build anterior com `//` (o operador nasceu na etapa 4), então a medição proposta é insatisfazível; o caminho alternativo é um ADR mantendo o desvio. Decisão que falta: aceitar o desvio por ADR ou autorizar o caminho rápido no interpretador.
- **Fechamento (etapa 10):** desvio aceito por **ADR-032**, sem implementação. O
  custo é só de desempenho interpretado; o resultado é idêntico ao caminho rápido
  e a suíte roda inteira com JIT ligado e desligado (`53_idiv.lua`,
  `53_cdata_idiv.lua`). A condição de reabertura é uma carga interpretada em que
  `//` domine o tempo — não a medição impossível que o item pedia.

## DEBT-005 — `ipairs` não honra `__index` (tentativa revertida após segfault) [resolvido na 10]

- **Origem:** fork (etapas 2 e 4) · **Categoria:** linguagem · **Criticidade:** alta · **Prioridade:** P2
- **Local:** `src/lib_base.c:115` (`LJLIB_ASM(ipairs_aux)`), os sete
  `|.ffunc_2 ipairs_aux` (`vm_x64.dasc:1447`, `vm_x86.dasc:1766`,
  `vm_arm.dasc:1164`, `vm_arm64.dasc:1210`, `vm_mips.dasc:1327`,
  `vm_mips64.dasc:1379`, `vm_ppc.dasc:1634`).
- **Problema:** o iterador 5.1 lê a parte array e devolve `nil` ao primeiro
  buraco; a 5.3 continua a busca por `__index`. A matriz registra
  `LUA53-IPARIS-INDEX` como ABSENT.
- **Contexto:** a tentativa da etapa 4 desviava para o corpo C quando havia
  metatabela e produzia segfault em qualquer tabela com metatabela; foi
  revertida (`git log -S ipairs_aux`) e o diagnóstico está em
  `docs/compat/05-pending.md`.
- **Evidência:** `for i,v in ipairs(setmetatable({}, {__index=...}))` não itera
  (contagem 0); JIT ligado e desligado.
- **Relacionados:** DEBT-020 (`lj_ffrecord.c` tem guarda própria para
  `ipairs_aux`), matriz `LUA53-IPARIS-INDEX`.
- **Impacto:** funcional (5.3 não conforme), compatibilidade.
- **Alternativas:** (a) desvio no próprio assembly, mantendo o contrato de
  resultados `->fff_res` (é o caminho apontado no diagnóstico) — custo alto,
  risco médio; (b) corpo C registrado como `LJLIB_CF` com `LJLIB_ASM` mantido —
  exige acertar `FF_NUM_ASMFUNC`; (c) manter ABSENT.
- **Recomendação:** (a) numa etapa própria, com o teste de regressão que pegou
  o segfault (`test/cases/52_base.lua`) ampliado antes de mexer.
- **Encerramento:** os quatro casos da referência (tabela com `__index`,
  metatabela vazia, `__index` que devolve `nil` no meio, tabela sem metatabela)
  verdes com JIT ligado e desligado, sem ASan; matriz com o item OK.
- **Triagem (etapa 9):** decisao — `ipairs` honrando `__index` é mudança de semântica da 5.2 (a tentativa anterior derrubou o processo) e a condição exige a linha da matriz em OK. Decisão que falta: autorizar a etapa que mexe em `lj_base.c` e nos sete `vm_*.dasc`, com os quatro casos escritos antes.
- **Fechamento (etapa 10):** os quatro casos de encerramento foram escritos
  **antes** da implementação, em `test/cases/53_ipairs.lua`, e falharam como
  esperado; depois vieram o desvio para o corpo C nos sete `vm_*.dasc` (uma
  comparação de ponteiro, no molde do desvio que o `ipairs` de fábrica já fazia
  sob `LJ_52META`), o iterador em C com `lua_gettable`, e a guarda de metatabela
  no gravador de traço (`recff_ipairs_aux`, que aborta com `LJ_TRERR_NOMM` se o
  índice falta e há `__index` — laço sobre tabela com `__index` fica no
  interpretador, decisão de desempenho). Segundo segfault da mesma família do de
  `table.unpack` encontrado no caminho: `tvisnil(lj_tab_getint(...))`
  dereferencia o NULL que a função pode devolver. Evidência: os quatro casos,
  mais `__index` com cadeia própria, erro propagado e metatabela instalada
  depois do laço quente, todos iguais a lua5.3.6/lua5.4.8, com JIT ligado e
  desligado; sonda `LUA53-IPARIS-INDEX` em OK; ASan sem relato; suíte verde em
  x86-64, **arm64 nativo** e **arm 32 bits sob qemu** (run `52329741164` do job
  `multiarch`).
## DEBT-006 — `yield` dentro de `__close` não é possível [resolvido na 9]

- **Origem:** fork (etapa 6) · **Categoria:** linguagem ·
  **Criticidade:** média · **Prioridade:** P2
- **Local:** `src/lj_state.c:272-300` (`lj_state_closetbc` chama
  `lj_meta_close` a partir do caminho C).
- **Problema:** `__close` que chama `coroutine.yield` levanta "attempt to yield
  across C-call boundary"; a 5.4 permite no fechamento de fim de escopo normal.
- **Contexto:** o fechamento é chamado de dentro do interpretador por
  `lj_state_close`, sem frame Lua retomável; permitir `yield` exige um
  caminho de retomada para o fechamento (como o de `__close` durante o
  *unwinding*, que nem a 5.4 permite).
- **Evidência:** `coroutine.resume` do caso
  `test/cases/54_tbc.lua` → `false  attempt to yield across C-call boundary`
  (verificado no probe `/tmp/probe.lua`).
- **Relacionados:** DEBT-002, DEBT-007, ADR-020, matriz `LUA54-CLOSE`.
- **Impacto:** funcional (desvio declarado), compatibilidade.
- **Alternativas:** (a) transformar o fechamento em chamada de VM
  (`lj_vm_pcall` com frame Lua) — custo alto, risco alto; (b) manter o desvio.
- **Recomendação:** (b) declarado no release notes e na matriz; reavaliar se
  aparecer código real que dependa disso.
- **Encerramento:** ADR com a decisão final e teste que fixa a mensagem atual,
  ou implementação com teste de `yield` dentro de `__close` nos dois motores.
## DEBT-007 — `coroutine.close` roda `__close` na thread corrente [resolvido na 9]

- **Origem:** fork (etapa 6) · **Categoria:** linguagem ·
  **Criticidade:** média · **Prioridade:** P2
- **Local:** `src/lj_state.c:340-380` (`lj_state_closetbcthread`), comentário em
  `src/lj_state.c:334-339`; chamada em `src/lib_base.c:775`.
- **Problema:** dentro do `__close` chamado por `coroutine.close(co)`,
  `coroutine.running()` responde a thread principal, não `co`; a 5.4 executa na
  thread da corrotina.
- **Contexto:** trocar de thread exige um `resume` interno
  (`lj_vm_resume`) no caminho de `coroutine.close`, com o custo e o risco
  associados; o desvio foi medido contra a 5.4.9 e aceito na etapa 6.
- **Evidência:** `coroutine.running()` dentro do metamétodo devolve a main
  (probe `/tmp/probe.lua`, caso "close runs on which thread" → `main`).
- **Relacionados:** DEBT-006, `test/cases/54_lib.lua`.
- **Impacto:** funcional (desvio declarado), manutenção.
- **Alternativas:** (a) `lj_vm_resume` interno sobre `co` com tratamento de
  erro — custo médio-alto, risco médio; (b) manter.
- **Recomendação:** (b) até existir dependência real; se houver, (a) na etapa
  que tocar corrotinas.
- **Encerramento:** teste que fixa o comportamento atual (feito em
  `54_lib.lua`) **e** ADR declarando o desvio, ou implementação com o teste
  invertido.
## DEBT-008 — Interruptor do `warn` é global do processo [resolvido na 9]

- **Origem:** fork (etapa 5) · **Categoria:** linguagem/ABI ·
  **Criticidade:** média · **Prioridade:** P2
- **Local:** `src/lib_base.c:543` (`static int compat_warn_enabled`), uso em
  `:554-568`.
- **Problema:** `warn("@on")` num `lua_State` liga avisos para todos; a 5.4 tem
  o interruptor por estado.
- **Contexto:** o estado por `lua_State` exigiria um campo novo em
  `global_State` (ou `lua_State`) — mudança de ABI interna, adiada de propósito.
- **Evidência:** leitura de `src/lib_base.c:543-568`; dois estados no mesmo
  processo compartilham o flag (`static`).
- **Relacionados:** DEBT-020 (`lua_State` já ganhou campos na etapa 6),
  `docs/compat/05-pending.md`.
- **Impacto:** funcional só para embedders com vários estados (o `luajit`
  standalone tem um); manutenção.
- **Alternativas:** (a) `uint8_t warnon` em `global_State` — custo baixo
  (mexe em `lj_obj.h`), risco baixo, ABI interna já alterada na 6; (b) manter.
- **Recomendação:** (a) junto de qualquer outra mudança em `lj_obj.h`, com teste
  de dois estados em `test/cases/54_lib.lua`.
- **Encerramento:** teste com dois `lua_State` em que `@off` num não silencia o
  outro; matriz sem o PARTIAL de `warn` se ele existir.
## DEBT-009 — `collectgarbage("generational")` aceito mas inexistente [resolvido na 9]

- **Origem:** fork (etapa 5) · **Categoria:** linguagem ·
  **Criticidade:** baixa · **Prioridade:** P3
- **Local:** `src/lib_base.c:483-497` (`compat_gc_mode_option`), resposta fixa em
  `:502-505`.
- **Problema:** o modo é aceito e a resposta é sempre `"incremental"`; não há
  coletor geracional para escolher.
- **Contexto:** o GC do LuaJIT é incremental de duas gerações internas; integrar
  uma escolha de modo significaria reescrever a política de coleta.
- **Evidência:** `collectgarbage("generational")` → `incremental` (probe);
  matriz `LUA54-GC-GENERATIONAL` PARTIAL.
- **Relacionados:** ADR-019.
- **Impacto:** compatibilidade (código que lê a resposta recebe a verdade, não o
  que pediu — é o comportamento honesto).
- **Alternativas:** (a) erro em vez de aceitar — pior, quebra código 5.4;
  (b) manter.
- **Recomendação:** (b), com a linha da matriz.
- **Encerramento:** ADR explicitando que "aceitar e responder a verdade" é a
  decisão final.
## DEBT-010 — `debug.setcstacklimit` é stub [resolvido na 9]

- **Origem:** fork (etapa 5) · **Categoria:** linguagem ·
  **Criticidade:** baixa · **Prioridade:** P3
- **Local:** `src/lib_debug.c:174-179`.
- **Problema:** valida o argumento e responde `200`, sem efeito.
- **Contexto:** é o que a 5.4.3+ faz (a função virou obsoleta); um limite real
  exigiria contabilidade nova em `lj_state.c`.
- **Evidência:** `debug.setcstacklimit(100)` → `200` (probe).
- **Relacionados:** ADR-019.
- **Impacto:** nenhum funcional em código moderno; compatibilidade de fachada.
- **Alternativas:** (a) limite real — custo alto, risco alto; (b) manter.
- **Recomendação:** (b).
- **Encerramento:** ADR de decisão (a referência também ignora).
## DEBT-011 — Modelo de número aproximado (`math.type` e companhia) [resolvido na 9]

- **Origem:** fork (desenho) · **Categoria:** linguagem ·
  **Criticidade:** média · **Prioridade:** P3
- **Local:** `src/lib_math.c:266-300` (`math_number_value`,
  `MATH_INT_LIMIT`), `src/lj_strfmt.c:456-470` (`%q`), ADR-002 e ADR-021.
- **Problema:** não existe subtipo inteiro; `math.type(3)` responde `"integer"`
  e `math.type(3.0)` também. `math.maxinteger`/`mininteger` estão ausentes de
  propósito (ADR-017).
- **Contexto:** introduzir inteiros de 64 bits mudaria o modelo de valor do
  LuaJIT (registro, JIT, FFI, GC) — desproporcional.
- **Evidência:** `math.type(3)`/`math.type(3.0)` → `integer`/`integer`; matriz
  `LUA53-MATH-TYPE` PARTIAL.
- **Relacionados:** DEBT-012, ADR-013, ADR-017, ADR-021.
- **Impacto:** compatibilidade (código que distingue `3` de `3.0` se confunde).
- **Alternativas:** (a) subtipo inteiro — custo muito alto, risco muito alto;
  (b) manter a aproximação declarada.
- **Recomendação:** (b); a matriz e o release notes já dizem isso em cada etapa.
- **Encerramento:** ADR final (existe) + nenhum item da matriz sem explicação.
## DEBT-012 — `string.pack`/`unpack` de `i16`/`I16` perde precisão acima de 2^53 [resolvido na 9]

- **Origem:** fork (etapa 3b) · **Categoria:** linguagem ·
  **Criticidade:** média · **Prioridade:** P3
- **Local:** `src/lib_strpack.c:16-30` (nota de modelo de inteiro), ADR-013.
- **Problema:** valores acima de 2^53 não são representáveis em `double` e são
  arredondados; a referência (inteiros de 64 bits) não perde.
- **Contexto:** consequência direta de DEBT-011.
- **Evidência:** matriz `LUA53-STRING-PACK` PARTIAL; `test/cases/53_strpack.lua`
  cobre o limite.
- **Relacionados:** DEBT-011.
- **Impacto:** compatibilidade em faixa estreita (dados binários com inteiros
  grandes).
- **Alternativas:** (a) recusar em vez de arredondar — custo baixo, mas muda
  comportamento testado; (b) manter.
- **Recomendação:** (b) com a nota no release notes (já feito).
- **Encerramento:** ADR (existe) e teste de fronteira (existe).
## DEBT-013 — `utf8.charpattern` não casa byte NUL [resolvido na 9]

- **Correção posterior (e4f68f0b, ADR-064).** %z resolve NUL sem mexer
  no motor de padrões. Antes, quatro falhas em 40 execuções do teste
  ampliado. Depois, 40/40 no fork e 20/20 em Lua 5.4.9. Histórico abaixo.


- **Origem:** fork (etapa 3) · **Categoria:** linguagem ·
  **Criticidade:** baixa · **Prioridade:** P3
- **Local:** `src/lib_utf8.c:320-341`.
- **Problema:** o motor de padrões é o da 5.1, terminado por NUL; o padrão
  público `[\0-\x7F...]` não pode descrever o NUL, então dados binários são
  lidos a menos.
- **Contexto:** tornar o motor "length aware" é o trabalho da 5.2 e mexe no
  coração do `lj_str.c`/`lj_vm`; desproporcional para uma constante.
- **Evidência:** `("a\0b"):gmatch(utf8.charpattern)` → 2 itens; `utf8.len("a\0b")`
  → 3 (correto); matriz `LUA53-UTF8-CHARPTN` PARTIAL.
- **Relacionados:** ADR-012.
- **Impacto:** compatibilidade (quem usa `charpattern` para iterar bytes
  binários perde NULs).
- **Alternativas:** (a) motor ciente de tamanho — custo alto; (b) manter, com
  `utf8.codes`/`utf8.len` recomendados na doc.
- **Recomendação:** (b) + nota em `docs/interfaces.md` (feito nesta etapa).
- **Encerramento:** ADR (existe) e documentação apontando a alternativa.
## DEBT-014 — `math.random(0)` limitado a 53 bits e `math.randomseed` sem retorno [resolvido na 9]

- **Origem:** fork (etapa 3b) · **Categoria:** linguagem ·
  **Criticidade:** baixa · **Prioridade:** P3
- **Local:** `src/lib_math.c:176-232` (`random(0)` em `:201-206`), `:243-263`
  (`math_randomseed` termina em `return 0`).
- **Problema:** a 5.4 devolve dois inteiros de 64 bits de `randomseed` e usa
  64 bits em `random(0)`; aqui o primeiro sai de `double` (53 bits) e o segundo
  não devolve nada.
- **Contexto:** sem subtipo inteiro, 64 bits não sobrevivem ao retorno;
  devolver algo truncado seria pior que não devolver.
- **Evidência:** `select("#", math.randomseed(1,2))` → 0; 199 de 200 valores de
  `random(0)` ≥ 2^53 (probe); matriz `LUA53-MATH-RANDOM` PARTIAL.
- **Relacionados:** DEBT-011.
- **Impacto:** compatibilidade (quem usa as duas sementes para reprodutibilidade
  ou os 64 bits de `random(0)`).
- **Alternativas:** (a) devolver a semente como `double` — semanticamente pior;
  (b) manter.
- **Recomendação:** (b).
- **Encerramento:** ADR (existe, ADR-013/019) e teste que fixa os números.

## DEBT-015 — Vetor de `<close>` com teto fixo e sem encolhimento [desvio declarado na 10]

- **Origem:** fork (etapa 6) · **Categoria:** manutenção · **Criticidade:**
  baixa · **Prioridade:** P3
- **Local:** `src/lj_state.c:222` (`LJ_MAX_TBC 0x400000`), `:249-268` (cresce
  em potências de dois, nunca encolhe; erro é `lj_err_mem`), liberação em
  `:390-395`.
- **Problema:** uma função com mais de 4 194 304 `<close>` pendentes recebe
  "not enough memory" em vez de um erro específico; o vetor fica no tamanho de
  pico até o estado morrer.
- **Contexto:** o vetor guarda **offsets** (não ponteiros) porque a pilha é
  realocada; crescer dobrando é o padrão do resto da árvore.
- **Evidência:** leitura das linhas citadas; `test/cases/54_tbc.lua` não cobre o
  teto.
- **Relacionados:** DEBT-016.
- **Impacto:** robustez (mensagem), memória (pico por estado).
- **Alternativas:** (a) erro dedicado (`too many to-be-closed`) — custo baixo;
  (b) encolher no fechamento — custo baixo, ganho pequeno.
- **Recomendação:** (a) se alguém reclamar; (b) não.
- **Encerramento:** teste do teto com mensagem específica, ou ADR dizendo que
  `lj_err_mem` é aceitável.
- **Triagem (etapa 9):** decisao — a condição aceita um ADR dizendo que `lj_err_mem` no teto do vetor de `<close>` é aceitável, ou um teste com mensagem específica; as duas alternativas mudam a mensagem de erro que o usuário vê. Decisão que falta: aceitar `out of memory` ou autorizar a mensagem própria.
- **Fechamento (etapa 10):** desvio aceito por **ADR-033**, sem implementação. O
  teto é inalcançável pelo parser (250 slots por escopo × 200 níveis de
  aninhamento), então `out of memory` é a resposta correta e **não há teste
  possível** — um teste pela C API mediria o alocador. Reabrir só com relato de
  embedder.
## DEBT-016 — Operando D de `BC_TBC` usa truque de sinal [resolvido na 9]

- **Origem:** fork (etapa 6) · **Categoria:** manutenção ·
  **Criticidade:** baixa · **Prioridade:** P3
- **Local:** `src/lj_parse.c:2682` (`const_str(fs, &name)`), `:1586-1605`
  (convenção `~kidx`), `src/lj_state.c:236-243` (`~(ptrdiff_t)kidx`).
- **Problema:** o índice do nome da variável viaja negado (`~`) para se
  distinguir de um índice comum; quem ler só um dos lados erra o sinal.
- **Contexto:** reaproveita o campo D do opcode sem gastar um bit de modo.
- **Evidência:** as três linhas acima; `test/cases/54_tbc.lua` fixa a mensagem
  "variable 'x' got a non-closable value".
- **Relacionados:** DEBT-015.
- **Impacto:** manutenção.
- **Alternativas:** (a) campo de modo próprio no opcode — custo baixo, muda
  bytecode (ver DEBT-001); (b) manter com comentário (existe).
- **Recomendação:** (b) até um segundo uso precisar da mesma convenção.
- **Encerramento:** comentário nos dois lados (feito) e nenhum uso novo.

## DEBT-017 — Gerador de `libdef` casa macros por texto [resolvido na 12]

- **Origem:** fork (etapas 2/5) · **Categoria:** build ·
  **Criticidade:** média · **Prioridade:** P2
- **Local:** `src/host/buildvm_lib.c` (diff da etapa 2/5 em relação a
  `b82d612`): `else if (!strcmp(buf, "#if LJ_52LIB"))`.
- **Problema:** o `buildvm` decide se uma função entra no `libdef` comparando o
  **texto** da linha `#if`; um espaço a mais, um `#if defined(...)` ou uma macro
  nova com o mesmo papel deixam a função fora do registro (ou dentro, sem
  corpo) e o erro aparece só no link.
- **Contexto:** é o mecanismo mínimo para que `LJLIB_CF` condicional funcione
  sem reescrever o gerador.
- **Evidência:** `src/host/buildvm_lib.c` recebe três nomes de macro literais;
  construir com `XCFLAGS=-DLUAJIT_DISABLE_LUA54LIB` compila (prova que o
  caminho funciona hoje) e o teste correspondente falha por outro motivo
  (DEBT-025).
- **Relacionados:** DEBT-025, ADR-008.
- **Impacto:** manutenção (qualquer macro nova exige editar o gerador),
  fragilidade.
- **Alternativas:** (a) tabela de macros conhecidas com prefixo comum
  (`#if LJ_LIBF_...`) e uma varredura única — custo baixo; (b) manter.
- **Recomendação:** (a) na próxima macro nova.
- **Encerramento:** gerador sem `strcmp` de macro específica, e as três
  variantes de build compilando.
- **Triagem (etapa 9):** execucao — gerador de `libdef` sem `strcmp` de macro específica: mexer em `src/host/buildvm_lib.c` e provar as três variantes de build. Executável aqui, adiado nesta etapa (custo médio, e é ferramenta de build, não runtime).
- **Fechamento (etapa 12):** o `strcmp` de macro específica saiu; o gerador
  consulta `libdef_macros[]` e nomeia o que não conhece. Contraprova: `#if
  LJ_52LBI` (typo) e `#if LJ_55LIB` (flag inexistente) **falhavam em silêncio**
  antes — a função entrava no `libdef` mesmo com o corpo compilado fora — e
  agora param o build com `unknown library flag '…'. Register it in
  libdef_macros[]`. Prova de que nada mudou no que já funcionava: os arquivos
  gerados (`lj_libdef.h`, `lj_ffdef.h`, `lj_recdef.h`, `lj_bcdef.h`) saem
  **byte a byte idênticos** aos do gerador antigo, no build padrão e nas três
  variantes (`LUAJIT_DISABLE_LUA52LIB`, `LJ_52META`, `LJ_54LIB`), e as três
  variantes compilam e rodam a suíte com os mesmos pulos (570/590/588).
  Macros fora do namespace do fork (`LJ_TARGET_POSIX`, `LJ_64 && !LJ_GC64`)
  continuam não avaliadas, como antes. Decisão em ADR-040.
## DEBT-018 — `//` no lexer exige macro de texto [resolvido na 9]

- **Origem:** fork (etapa 4) · **Categoria:** build ·
  **Criticidade:** baixa · **Prioridade:** P3
- **Local:** `src/lj_lex.c:38` (`IDIV_TOKEN_TEXT`), `src/lj_lex.h:21`.
- **Problema:** `//` dentro de argumento de macro em C vira comentário; o texto
  do token precisa de macro própria para não desaparecer. Quem acrescentar um
  token com `//` no `TKDEF` cai na mesma armadilha sem aviso.
- **Contexto:** o `TKDEF` é uma macro X geradora de tabela e de enum.
- **Evidência:** as duas linhas acima; comentário em `src/lj_lex.c:36-38`.
- **Relacionados:** ADR-016.
- **Impacto:** manutenção.
- **Alternativas:** (a) `TKDEF` receber o texto como string separada — custo
  baixo, mexe na macro; (b) manter.
- **Recomendação:** (b).
- **Encerramento:** comentário (feito) e nenhum token novo com `//`.
## DEBT-019 — `MM_idiv`/`MM_close` fora da sequência aritmética [resolvido na 9]

- **Origem:** fork (etapas 4/6) · **Categoria:** manutenção ·
  **Criticidade:** baixa · **Prioridade:** P3
- **Local:** `src/lj_obj.h:561-575`, `src/lj_meta.c:226-234`.
- **Problema:** `MM_idiv` foi anexado depois dos metamétodos de biblioteca e
  `lj_meta_arith` precisa desviá-lo explicitamente porque
  `lj_vm_foldarith(mm - MM_add)` não vale para ele; `MM_close` foi anexado no
  fim pelo mesmo motivo. Um `MM_` novo no meio quebra a correspondência com as
  IRs silenciosamente.
- **Contexto:** manter `(MM - MM_add)` mapeando 1:1 nas IRs é o que permite
  `lj_vm_foldarith` indexar a tabela; a alternativa é uma tabela de conversão.
- **Evidência:** as linhas acima; `LJ_STATIC_ASSERT` em `src/lj_meta.c` cobre a
  ordem aritmética, não a dos novos.
- **Relacionados:** DEBT-001, DEBT-021.
- **Impacto:** manutenção.
- **Alternativas:** (a) tabela `mm → IR op` explícita — custo baixo; (b) manter
  o desvio documentado.
- **Recomendação:** (a) se um quarto metamétodo aritmético aparecer.
- **Encerramento:** assert estático cobrindo os metamétodos novos, ou tabela.
## DEBT-020 — `compat_coroutine_reset()` remexe o interior da corrotina [resolvido na 9]

- **Origem:** fork (etapa 5) · **Categoria:** manutenção ·
  **Criticidade:** média · **Prioridade:** P2
- **Local:** `src/lib_base.c:713-741` (função), chamada em `:772-790`.
- **Problema:** para "matar" a corrotina depois de `coroutine.close`, a função
  fecha upvalues, zera `status`, reposiciona `base`/`top`, descarta a função
  inicial e encolhe a pilha — cinco invariantes reimplementados fora de
  `lj_state.c`. O comentário dela ainda diz que `<close>` não existe ("this fork
  does not have `<close>` yet (stage 6)"), o que é falso desde a etapa 6.
- **Contexto:** é o caminho mais curto para o comportamento da 5.4; a
  alternativa era um `lj_state_*` novo.
- **Evidência:** leitura das linhas citadas; `test/cases/54_lib.lua` cobre o
  resultado observável (dead, não retomável, `true`).
- **Relacionados:** DEBT-007.
- **Impacto:** manutenção (dois lugares com a mesma invariante), documentação
  (comentário obsoleto — corrigido nesta etapa).
- **Alternativas:** (a) mover para `lj_state.c` como `lj_state_reset_coroutine`
  e chamar de lá — custo baixo; (b) manter.
- **Recomendação:** (a) junto de qualquer outra mudança em corrotinas.
- **Encerramento:** função em `lj_state.c`, sem acesso direto a `co->status` em
  `lib_base.c`, teste atual verde.

## DEBT-021 — Inventário tinha verificações duplicadas `[corrigido na 6c]`

- **Origem:** fork (etapa 4) · **Categoria:** cobertura de teste ·
  **Criticidade:** média · **Prioridade:** P1 · **Status:** corrigido
- **Local:** `test/tools/inventory.lua` (antes do commit desta etapa:
  `LUA53-TABLE-MOVE` nas linhas 294 e 329, `LUA53-MATH-RANDOM` em 297 e 332,
  `LUA53-MATH-TYPE` em 312 e 347, `LUA53-IDIV` em 242 e 364).
- **Problema:** a etapa 4 anexou um segundo bloco de sondas 5.3 reaproveitando
  quatro identificadores, um deles com implementação diferente da primeira.
  A matriz contava 91 verificações para 87 distintas, e o número "55 OK"
  publicado nas etapas 5, 6 e 6b estava inflado em três OK e um PARTIAL.
- **Contexto:** as duas versões de `LUA53-IDIV` mediam de formas diferentes
  (subprocesso `run()` vs. in-process), o que também escondia a inconsistência
  de metodologia (DEBT-022).
- **Evidência:** `grep -c '^add(' ` vs. linhas da matriz; após a remoção dos
  quatro blocos duplicados, `make inventory`:

  ```
  wrote ./docs/compat/matrix.md (87 checks: 52 OK, 6 partial, 29 absent)
  ```

- **Relacionados:** DEBT-022, DEBT-023, `docs/compat/01-inventory.md`.
- **Impacto:** medição (contagem), documentação (números publicados).
- **Alternativas:** corrigir os identificadores (sufixo `-2`) em vez de
  remover — custaria duas medições concorrentes para o mesmo fato.
- **Recomendação:** feito: blocos duplicados removidos (a segunda versão de
  `LUA53-IDIV` não acrescentava nada: `LUA53-IDIV-MM` já cobre o metamétodo).
  Foi a única mudança de código desta etapa, porque a contagem reconciliada é
  critério de aceite da auditoria.
- **Encerramento:** feito; a suíte continua 217/217 nos dois modos e a matriz
  tem 87 linhas com identificadores únicos (verificado por `sort | uniq -d`).
## DEBT-022 — Metodologia das sondas do inventário é mista [resolvido na 9]

- **Origem:** fork (etapa 1 em diante) · **Categoria:** cobertura de teste ·
  **Criticidade:** baixa · **Prioridade:** P3
- **Local:** `test/tools/inventory.lua` — `compiles()`/`run()` (subprocesso) vs.
  sondas in-process; exemplo em `:242-250` contra `:294-300`.
- **Problema:** parte das verificações compila/roda um pedaço num processo
  filho (isolando erro de sintaxe) e parte roda direto no processo do
  inventário. O critério de escolha não está escrito, então uma sonda nova
  segue o vizinho.
- **Contexto:** `compiles()` existe porque `load()` não distingue sintaxe de
  execução em todos os casos, e o subprocesso também protege o inventário de
  uma sonda que derruba o processo.
- **Evidência:** leitura; `LUA53-IDIV` (duplicado, hoje removido) era o exemplo
  mais claro.
- **Relacionados:** DEBT-021.
- **Impacto:** medição (comparabilidade), manutenção.
- **Alternativas:** (a) regra escrita no cabeçalho ("sonda que pode morrer ou
  que precisa de sintaxe usa `compiles`/`run`") — custo baixo; (b) unificar
  tudo em subprocesso — custo médio, deixa o inventário mais lento.
- **Recomendação:** (a).
- **Encerramento:** regra no cabeçalho do arquivo e nenhuma sonda nova fora
  dela.

## DEBT-023 — "434 testes" são 217 casos rodados duas vezes `[corrigido na 6c]`

- **Origem:** fork (etapa 0) · **Categoria:** documentação ·
  **Criticidade:** baixa · **Prioridade:** P1 · **Status:** corrigido
- **Local:** `test/run.lua:56,202-216` (roda cada caso nos dois modos e soma),
  `docs/compat/03-state.md`, notas de release de `compat-6` e `compat-6b`.
- **Problema:** a saída diz "434 tests" e os documentos passaram a chamar isso
  de "434 casos". São 217 casos × 2 modos; comparar com o número de verificações
  da matriz (87) ou com o número de casos de arquivo (19) fica errado.
- **Contexto:** somar os dois modos é o que dá a garantia "interpretador e JIT
  concordam"; o rótulo é que estava impreciso.
- **Evidência:** `./src/luajit test/run.lua --jit-only` → `217 tests, 217 passed`;
  `grep -rho 'H\.test(' test/cases | wc -l` → 217 (222 desde a 6d, que
  acrescentou cinco casos; a regra de contagem não mudou).
- **Relacionados:** DEBT-021.
- **Impacto:** documentação.
- **Alternativas:** mudar a linha de saída do runner para "434 execuções (217
  casos × 2 modos)" — custo baixo, mas mexe em código e em todos os parsers de
  saída (o CI não parseia).
- **Recomendação:** feito na documentação; o runner fica como está até haver um
  consumidor de saída.
- **Encerramento:** feito em `03-state.md`, `docs/README.md`,
  `docs/operations.md`; as notas de release antigas ficam como registro
  histórico e não são reescritas.

## DEBT-024 — Flags `LUAJIT_DISABLE_*` compilam mas quebram a suíte `[resolvido na 6d]`

- **Origem:** fork (etapas 2/5) · **Categoria:** cobertura de teste ·
  **Criticidade:** alta · **Prioridade:** P2
- **Local:** `src/lj_arch.h:750-777` (`LJ_52LIB`, `LJ_52META`, `LJ_54LIB` e as
  macros de desligamento), `src/host/buildvm_lib.c` (registro condicional).
- **Problema:** as três flags são documentadas como suportadas, mas com
  qualquer uma delas a suíte falha — os casos de regressão assumem a superfície
  aditiva. Na prática o build "sem 5.2" não é utilizável, e a flag não é
  testada em CI nenhum.
- **Contexto:** os testes de `regression/` fixam o comportamento do fork
  (que inclui a superfície aditiva por padrão); feature-gating neles nunca foi
  feito.
- **Evidência:** três builds e execuções desta auditoria:

  ```
  XCFLAGS=-DLUAJIT_DISABLE_LUA54LIB  -> 434 tests, 408 passed, 26 failed
  XCFLAGS=-DLUAJIT_DISABLE_LUA52META -> 434 tests, 416 passed, 18 failed
  XCFLAGS=-DLUAJIT_DISABLE_LUA52LIB  -> 434 tests, 398 passed, 36 failed

  (Medido na 6c, com 434 execuções. Refeito no encerramento, com 450: zero
  falhas e 38/32/32 pulos declarados — ver "Resolução (6d)" abaixo.)
  ```

- **Relacionados:** DEBT-017, ADR-008, ADR-009.
- **Impacto:** CI (matriz de flags ausente), compatibilidade (promessa de build
  configurável), manutenção.
- **Alternativas:** (a) `H.features` (já existe em `test/harness.lua`) passar a
  governar os casos afetados e adicionar um job de CI por flag — custo médio;
  (b) declarar as flags como "não suportadas" e removê-las — custo baixo,
  reduz a promessa; (c) não fazer nada.
- **Recomendação:** (a) para `LUA52LIB`, que é a que um embedder usaria; as
  outras duas podem seguir (b) se ninguém as pedir.
- **Encerramento:** `make test` verde com cada flag, num job de CI, ou flags
  removidas com ADR.
- **Resolução (6d):** as flags **não** foram removidas — a decisão e o motivo
  estão em ADR-026. A suíte passou a declarar a dependência em vez de falhar:
  `H.needs(feature|{features})` em `test/harness.lua`, alimentado pela tabela
  fechada `FEATURE_FLAG` (doze features → flag + nome humano), e `test/run.lua`
  sonda cada superfície e imprime cada pulo como `# SKIP LUAJIT_DISABLE_<X>
  removes <feature>`. Nome de feature fora da tabela é `Bail out!`, não pulo.
  `test/cases/00_flags.lua` fixa o contrato de tudo-ou-nada por grupo (cada flag
  remove a superfície inteira ou nada). Job `flags` do `ci.yml` roda as três
  variantes — `make clean && make XCFLAGS=-D<FLAG>`, medido em árvore limpa — e
  reprova se houver falha,
  se a contagem de pulos divergir ou se o motivo não citar a flag. Medido
  (450 execuções): 52LIB **38 pulados**, 52META **32**, 54LIB **32**, zero
  falhas nas três. Custo: três builds a mais por push (≈1 min somado).

## DEBT-025 — Sem alvo de sanitizador nem comando reproduzível `[resolvido na 6d]`

- **Origem:** fork · **Categoria:** cobertura de teste · **Criticidade:** média
  · **Prioridade:** P2
- **Local:** `Makefile:176-196` (alvos `test`, `bench`, `inventory`, `deb`,
  `compat`), ausência de `asan`/`ubsan`.
- **Problema:** a verificação com ASan existe apenas como prosa na nota de
  `compat-6` ("ASan nas sondas de `<close>`"), sem comando, sem alvo e sem CI.
  Na prática ninguém repete; o mesmo vale para UBSan, que nunca foi rodado.
- **Contexto:** o LuaJIT é assembly + C com ponteiro aritmético pesado; ASan
  exige `-fsanitize=address` em C e a exceção conhecida para o interpretador
  gerado (que não é instrumentado).
- **Evidência:** `grep -rn "sanitize" Makefile src/Makefile .github/` não
  retorna nada; a única menção é `docs/releases/compat-6.md:72`.
- **Relacionados:** DEBT-026, DEBT-024.
- **Impacto:** detecção de erro de memória (a suíte é a rede de proteção do
  fork), manutenção.
- **Alternativas:** (a) alvo `make asan` com `TARGET_XCFLAGS` +
  `TARGET_LDFLAGS` e um job de CI semanal — custo baixo; (b) documentar o
  comando em `docs/operations.md` e rodar manualmente — custo ~0.
- **Recomendação:** (b) nesta etapa (feito) e (a) depois do DEBT-001.
- **Encerramento:** `make asan` roda a suíte inteira sem relatório, e o comando
  está em `docs/operations.md`.
- **Resolução (6d):** alvo `asan` no `Makefile` (entra em `.PHONY`), com a
  receita que já estava validada em `docs/build.md` §5: `make clean` →
  `TARGET_CFLAGS="-DLUAJIT_UNWIND_EXTERNAL -fsanitize=address
  -fno-omit-frame-pointer" TARGET_LDFLAGS="-Wl,-E -fsanitize=address"` →
  `ASAN_OPTIONS=detect_leaks=0 ./src/luajit test/run.lua`. Medido: 450
  execuções, 450 passaram, exit 0, sem relatório do sanitizador. Job `asan` no
  `ci.yml` roda o mesmo alvo por push e põe o resultado no resumo do run. O
  `ldd` do binário mostra `libasan`, então o alvo não pode "passar" por não ter
  instrumentado nada.

## DEBT-051 — `global` não checa em execução se o global já existia

Decisão pendente. Alternativas e diferencial com Lua 5.3.6, 5.4.9 e 5.5.1 na ADR-065.

- **Origem:** fork (etapa 7) · **Categoria:** linguagem · **Criticidade:** baixa
  · **Prioridade:** P2
- **Local:** `src/lj_parse.c` (`parse_gdecl`, `gdecl_add`).
- **Problema:** a 5.5 recusa, **em execução**, declarar um global que já existe —
  `global print = 1` levanta `global 'print' already defined`, e o mesmo vale
  para `_G` e para qualquer nome vindo do ambiente. Este fork aceita e
  sobrescreve. Medido nos dois binários: referência `rt  global 'print' already
  defined`, fork `ok 1` (`test/tools/refprobe/scope.lua`, caso "decl of a name
  present in _G"; tabela em [`7-evidence.md`](7-evidence.md) §5).
- **Contexto:** a checagem da 5.5 é de execução porque depende do conteúdo da
  tabela de globais, que só existe em tempo de execução. Reproduzi-la exige
  emitir, antes do `GSET` de cada nome declarado, uma leitura do global e um
  salto condicional para um erro — ou seja, bytecode novo para um caso de uso
  raro (declarar de novo um nome que já existe é quase sempre erro do autor).
- **Evidência:** ver o parágrafo acima; também `test/cases/55_global.lua`
  (caso "global <close>, unknown attributes and duplicate declarations") fixa o
  comportamento atual do lado da duplicata **dentro** do chunk, que já é erro.
- **Relacionados:** ADR-027, DEBT-027 (mensagens de erro), `7-evidence.md` §5.
- **Impacto:** divergência de semântica em código que usa `global` de forma
  errada; código correto não é afetado.
- **Alternativas:** (a) emitir a checagem em bytecode (custo médio, mexe no
  gerador e no dump); (b) deixar como está e documentar (custo ~0); (c) fazer a
  checagem só quando o nome já é constante do protótipo (não cobre `_G`).
- **Recomendação:** (b) agora, (a) se aparecer código real que dependa do erro.
- **Encerramento:** `global print = 1` levanta `global 'print' already defined`
  em execução, como na referência, com caso na suíte comparado no diferencial.
- **Avaliação de custo (etapa 7, parte 3).** Regra aplicada: corrigir só se for
  checagem em execução no ponto da declaração, sem mudar o bytecode de código
  sem declaração e sem custo para quem não usa `global`; se exigir mudança
  estrutural, manter o desvio declarado com justificativa medida.
  * A referência **acrescentou um opcode** para essa checagem: não existe
    instrução na 5.5 capaz de levantar `global 'x' already defined`
    (`lparser.c:checkglobal` → `lcode.c:luaK_codecheckglobal` emite
    `OP_ERRNNIL`; a mensagem sai de `ldebug.c:luaG_errnnil`).
  * Custo medido aqui: o último opcode do fork, `BC_TBC` (etapa 6, `c8c166c`),
    custou `29 arquivos, +1051 −45`, com os **sete** `vm_*.dasc`, `lj_record.c`,
    `lj_snap.c` e `lj_state.c`; um `BC_ERRNNIL` teria a mesma forma e entraria
    sem execução de suíte em `x86`/`mips`/`mips64` (DEBT-036, DEBT-037).
  * As condições (a) e (b) seriam cumpridas, mas o preço é mudança estrutural na
    camada de bytecode (opcode novo, sete back-ends, gravador e contrato de
    dump), não uma checagem local barata.
  * **Veredicto: manter o desvio**, com o custo medido acima; `LUA55-GLOBAL-KW`
    continua PARTIAL. Alcance delimitado: só um chunk que declara um nome que já
    existe na tabela de globais em tempo de execução.
  * **Encerramento revisado:** a checagem entra junto da próxima mudança que já
    tiver de mexer em bytecode (ADR-024 exige bump de `BCDUMP_VERSION` e nota de
    release), com teste dos dois lados do diferencial e ASan limpo.
- **Triagem (etapa 9):** decisao — fechar exige opcode novo (`ERRNNIL` na PUC-Rio) e `BCDUMP_VERSION` novo: é mudança de bytecode, o oposto do que esta etapa permite. Decisão que falta: autorizar a etapa que mexe em bytecode (a condição foi reavaliada na etapa 7 e mantida).

## DEBT-052 — erro de argumento de função rápida não nomeia a função (`'?'`) [desvio declarado na 10]

- **Origem:** fork (anterior à etapa 7; medido no commit base `b82d612`)
  · **Categoria:** linguagem · **Criticidade:** baixa · **Prioridade:** P3
- **Local:** nenhum ponto novo — o caminho é `src/lj_err.c` (`err_argmsg` →
  `lj_debug_funcname` → `lj_debug_slotname`), comum a toda função de biblioteca.
- **Problema:** a mensagem de argumento de uma função rápida chamada **de dentro
  de uma função Lua** sai com o nome `'?'` no lugar do nome da função:
  `pcall(function() return math.floor("x") end)` →
  `bad argument #1 to '?' (number expected, got string)`. A 5.5 sempre resolve o
  nome (`to 'floor'`), e a própria chamada direta no fork resolve
  (`luajit -e 'math.floor("x")'` → `to 'floor'`), então o texto é o da
  referência fora do caminho de `pcall`/função Lua.
- **Contexto:** a etapa 7 parte 2 (`table.create`) topou com isso ao comparar o
  probe: as 28 linhas do diferencial ficaram idênticas só depois de normalizar
  `to '<nome>'`. Não é regressão da parte 2 — `math.floor` e `table.insert`
  mostram o mesmo na base —, e o custo de consertar não é do `table.create`.
- **Evidência:** `test/tools/refprobe/table_create.lua` (normalização no
  comentário do topo), `docs/audit/7-evidence.md` §5.2; build da base
  `b82d612` em `/tmp/basechk` produzindo a mesma saída.
- **Relacionados:** DEBT-027, ADR-028, `7-evidence.md` §5.2.
- **Impacto:** texto de mensagem de erro (ferramentas que casam `to 'nome'`);
  nenhum efeito de execução.
- **Alternativas:** (a) investigar por que `lj_debug_slotname` não acha o slot no
  frame chamador sob `pcall` e corrigir no `lj_debug.c` — custo médio, mexe em
  caminho comum de erro; (b) manter e documentar — custo ~0.
- **Recomendação:** (b) agora; (a) se aparecer ferramenta real que dependa do
  nome, ou junto de DEBT-027 (cobertura de C em `lj_debug.c`).
- **Encerramento:** `pcall(function() return math.floor("x") end)` devolve
  `bad argument #1 to 'floor' (...)`, com caso na suíte comparado no diferencial
  contra a 5.5.1.
- **Triagem (etapa 9):** decisao — medido nesta etapa: o upstream **também** devolve `'?'` (build de `b82d612` em `/tmp/upstream`: `bad argument #1 to '?' (number expected, got string)`), então não é regressão do fork. Corrigir é divergir do upstream no texto de erro. Decisão que falta: aceitar o texto do upstream como declarado ou autorizar a mudança (moldura de função rápida precisaria carregar o slot).
- **Fechamento (etapa 10):** desvio aceito por **ADR-036**, sem implementação. O
  texto fica pinado por dois testes novos em `regression/12_deviations.lua`
  (`pcall` com chamador Lua, inclusive `pcall(math.floor, "x")`, e a mesma forma
  em `table.insert(nil, 1)`); a metade que **nomeia** a função aparece só quando o
  erro escapa para o topo (`luajit -e 'math.floor("x")'` → `to 'floor'`) e não é
  observável de dentro da suíte. Reabrir com ferramenta real que dependa do nome,
  ou junto de DEBT-027.

## DEBT-053 — `<close>` em laço quente com o JIT ligado corrompe a moldura e derruba o processo `[resolvido na 8]`

- **Origem:** fork (etapa 6; medido nesta árvore, em `79284c6` e em `c8c166c`)
  · **Categoria:** linguagem · **Criticidade:** crítica · **Prioridade:** P1
- **Local:** o caminho de aborto de traço com variáveis pendentes —
  `src/lj_record.c:2785-2790` (`BC_TBC`/`BC_UCLO` → `LJ_TRERR_NYIBC`),
  `src/lj_snap.c:299` (slot de `BC_TBC`), `src/lj_err.c` (`lj_err_throw` →
  `err_unwind` → `unwindstack` → `lj_state_closetbc_protected`) e
  `src/lj_trace.c:38-43` (`lj_trace_err` usa `lj_err_throw(L, LUA_ERRRUN)`).
- **Problema:** com o JIT ligado, um `<close>` declarado dentro de um laço que
  esquenta corrompe a moldura. Reproduções (x86-64, JIT ligado):
  * `for i = 1, 100 do local x <close> = nil end` → **SIGSEGV** (rc 139);
  * objeto reutilizado com `__close` que conta: devolve `s = 14` e
    `closes = 100` onde o correto é `100`/`100`;
  * objeto novo por iteração: o laço executa **266** iterações em vez de 100.
  Com `jit.off()` os três dão o resultado certo; com `hotloop=1000` (o laço não
  esquenta) também. Ou seja: o defeito está no caminho de gravação/aborto de
  traço, não no interpretador.
- **Contexto:** a etapa 6 fez `BC_TBC` ser NYI no gravador (isto é, o traço é
  abortado) e ligou o fechamento de variáveis pendentes ao *unwinding* de erro.
  A hipótese registrada na etapa 7 era que o aborto de traço (`lj_err_throw`)
  fizesse o *unwinding* fechar variáveis pendentes no meio de uma moldura que
  **continua** viva. A etapa 8 mediu e **descartou** essa hipótese: o
  *unwinding* não fecha nada de errado; quem estava corrompido era o estado da
  pilha **antes** do aborto, porque `BC_TBC` era despachado como uma chamada
  (ver "Causa raiz" abaixo).
- **Evidência:** os três programas acima, executados nesta árvore, em
  `79284c6` (fim da parte 1) e em `c8c166c` (etapa 6): mesma saída nos três.
  `test/cases/54_tbc.lua` passou a fixar o caminho interpretado (contagem
  correta em laço de 200 iterações) e `test/tools/bench.lua` mede a carga de
  `<close>` com o JIT desligado, com o motivo escrito no arquivo.
- **Relacionados:** DEBT-002 (traço abortado por `<close>`), DEBT-006,
  `docs/audit/7-evidence.md` §5.5 e §6.
- **Impacto:** crítico — derruba o processo com entrada plausível (um laço com
  `local x <close> = nil`) e devolve resultado errado em silêncio nos outros
  casos, e é silencioso: a suíte não pegou porque nenhum caso tinha `<close>`
  dentro de laço quente.
- **Alternativas:** (a) investigar e corrigir o aborto de traço para não passar
  pelo fechamento de TBC da moldura viva (custo médio, risco médio, mexe em
  `lj_trace.c`/`lj_err.c`); (b) desligar a gravação de traço nas funções com
  TBC — já acontece e não basta; (c) documentar e conviver (inaceitável para
  crítica).
- **Recomendação:** (a), imediatamente após a etapa 7, com ASan e a suíte nos
  dois modos; a etapa 7 fecha sem esperar por este item porque o defeito é
  anterior a ela (regra do DEBT-051).
- **Causa raiz, medida na etapa 8 (não é a hipótese da etapa 7):** `BC_TBC` foi
  acrescentado **no fim** da tabela `BCDEF` (`src/lj_bc.h`), isto é, acima de
  `BC_FUNCF`. O despachante trata todo opcode a partir de `BC_FUNCF` como
  entrada de *chamada* (`GG_LEN_SDISP == BC_FUNCF`, `src/lj_dispatch.h`): esses
  opcodes não têm casa própria na tabela estática, e durante a gravação de um
  traço `->vm_record` redespacha por `disp[GG_LEN_DDISP + op]`, que para
  `BC_TBC` caía **fora** de `global_State.dispatch`. O que estava lá em memória
  se comportava como um despacho de chamada: montava `L->top = L->base - 1`,
  o gravador abortava o traço, e o objeto de erro empilhado por
  `lj_trace_err_info` (`setintV(J->L->top++, e)`) era escrito **em cima da
  palavra de moldura** (`base-1` guarda o PC da moldura sob `LJ_FR2`). O
  `err_unwind` então andava por uma moldura corrompida (`frame_prevl` lê
  `frame_pc(frame)[-1]`) e lia endereço inválido — o SIGSEGV do ASan, com
  `_Unwind_RaiseException` na pilha.
  Prova: instrumentação temporária desta árvore mostrou `HOT base=10 top=15` na
  entrada do laço quente, depois `DCALL base=10 top=9` no lugar do `TBCopen`
  esperado, e `ERRINFO e=7 base=10 top=9`; os endereços do *backtrace*
  resolveram para `lj_record_ins` → `lj_trace_err_info` → `lj_err_throw` →
  `err_unwind` → `frame_prevl`.
- **Correção:** `BC_TBC` passou para **antes** dos cabeçalhos de função em
  `BCDEF` (é a única faixa em que um opcode de instrução tem casa na tabela
  estática), com `LJ_STATIC_ASSERT((int)BC_TBC < (int)BC_FUNCF)` em
  `src/lj_bc.h` para que a regra não se perca. Renumeração: `BC_TBC` 107 → 99 e
  `BC_FUNCF..BC_FUNCCW` 99..106 → 100..107; `BC__MAX` continua 108. Como a
  tabela de opcodes mudou, `BCDUMP_VERSION` foi de 0x80 para 0x81 (regra do
  próprio cabeçalho, precedente do DEBT-001) e o dump 0x80 com `<close>` virou
  *fixture* que precisa continuar sendo recusado em
  `test/cases/regression/08_bcdump.lua`. Nada do caminho interpretado mudou:
  a semântica de `<close>`, `__close` e a ordem de fechamento são as mesmas.
- **Encerramento (cumprido na etapa 8):** `for i = 1, 100 do local x <close> =
  nil end` completa sem crash; objeto reutilizado dá `100` iterações e `100`
  fechamentos; objeto novo por iteração dá `100`/`100` (era 266). Caso novo
  `test/cases/regression/11_close_jit.lua` (8 testes) roda nos dois modos e
  falha por SIGSEGV no binário anterior; `make asan` limpo; suíte 524/524 no
  padrão e nas *flags*; `test/tools/bench.lua` voltou a medir a carga de
  `<close>` com o JIT ligado. Evidência em
  [`8-evidence.md`](8-evidence.md).

## DEBT-054 — `math.floor`/`math.ceil` mudam o sinal do zero dentro de um traço `[resolvido na 13]`

- **Origem:** fork (MAD, `aecfd466`, alegação de defeito; verificada e ampliada
  nesta árvore) · **Categoria:** linguagem (modelo de número) ·
  **Criticidade:** alta · **Prioridade:** P1
- **Local:** `src/lj_ffrecord.c` (`recff_math_round`, o estreitamento para
  inteiro), `src/lj_opt_fold.c` (`shortcut_conv_num_int`, o atalho de conversão
  de ida e volta) e `src/lj_arch.h` (`LJ_FPRND_NARROW`, derivado de quem
  estreita). As funções rápidas de cada arquitetura foram **lidas**, não
  alteradas: `vm_arm.dasc` e `vm_x86.dasc`/`vm_x64.dasc`/`vm_ppc.dasc`/
  `vm_mips.dasc`/`vm_mips64.dasc` devolvem o *tag* de inteiro (`->fff_resi`, e o
  `math_round` de `vm_arm.dasc` monta o inteiro à mão), `vm_arm64.dasc` termina
  em `b ->fff_resn` e devolve número.
- **Problema:** `-0.0` é um inteiro exato (`lj_num2int_ok(-0.0)` é verdade, e o
  comentário de `lj_obj.h` diz isso: "-0 is OK, too"), então o gravador
  estreitava o resultado de `math.floor`/`math.ceil` para inteiro e a conversão
  de volta para número, feita pelo otimizador, era substituída pelo próprio
  valor original — o atalho `num(int(x)) ==> x` de `lj_opt_fold.c` é a
  identidade para todo valor inteiro **menos** `-0.0`. Resultado: dentro de um
  traço `1/math.floor(-0.0)` dava `-inf` e no interpretador dava `+inf`. Havia
  uma segunda divergência, independente: onde a função rápida da arquitetura
  devolve **número** (`arm64`), o interpretador preserva `-0.0` e o traço
  devolvia o inteiro `0`.
- **Evidência (antes):** CI do `52d30b7c6`, job `arm64-native`: `floor(-0):
  interpreter -0 (1/r = -inf), trace 0 (1/r = inf)`; job `qemu (arm)`:
  `interpreter sum inf (1/s = 0), trace sum nan (1/s = nan)` — o `NaN` é a
  assinatura de uma soma que misturou `+inf` e `-inf`, isto é, os dois caminhos
  dentro do mesmo laço gravado. Local, x86-64 em modo dual
  (`XCFLAGS="-DLUAJIT_NUMMODE=2"`), laço de 200 iterações alternando `-0.0` e
  `-0.5`: interpretado `inf`, traçado `nan`; por termo, no traço, `inf` em 28
  iterações e `-inf` em 72 onde o interpretado dava `inf` nas 100 do slot.
- **Correção (duas partes, uma por divergência):**
  1. `recff_math_round` só estreita onde a função rápida da arquitetura
     estreita (`LJ_FPRND_NARROW`, falso só em `arm64`), então o traço devolve
     `-0.0` onde o interpretador devolve `-0.0`;
  2. `shortcut_conv_num_int` não troca mais a ida e volta por `x` quando a
     conversão vigiada vem de um `IR_FPMATH`: `floor`, `ceil`, `trunc` e `sqrt`
     devolvem `-0.0` para `-0.0`, e nesse caso a conversão explícita
     `num(int(x))` (que produz `+0`) é o que o interpretador faz.
- **Custo:** nulo no build padrão x86-64: `LJ_DUALNUM` é falso, o bloco de
  estreitamento não é compilado e o atalho do otimizador não tem esse padrão
  para casar. Nos alvos dual, o atalho deixa de valer para resultados de
  `math.floor`/`math.ceil`/`trunc`/`sqrt` convertidos de volta para número —
  uma instrução `cvtsi2sd` a mais por conversão, com o mesmo valor numérico para
  todo `x` diferente de zero. Tamanho do binário medido no build dual: idêntico
  (613.976 bytes em `libluajit.so` antes e depois).
- **Encerramento (cumprido na etapa 13):** `test/cases/regression/13_math_round_sign.lua`
  (4 testes, dois modos) fixa o contrato "o traço devolve o que o interpretador
  devolve, por entrada" para `floor` e `ceil` com `-0.0`, `0.0`, `±0.5`, `±3.5`
  e `±1e10`, mais o laço que alterna `-0.0`/`-0.5` por uma tabela. Contraprova:
  o mesmo arquivo falha em `arm64-native` e em `qemu (arm)` no commit anterior
  (`52d30b7c6`) e passa nos dois depois desta correção; no x86-64 dual
  reproduzido aqui, o laço alternado sai `inf`/`inf` depois e `inf`/`nan` antes.
- **Relacionados:** DEBT-002 (traço abortado), DEBT-011 e ADR-002/ADR-021
  (modelo de número), `docs/inventory/forks.md` F10 e item 1 da §8.
- **Reaberto e fechado de novo na etapa 34, no loongarch64:** o mesmo contrato
  apareceu no alvo novo, com a forma do DEBT-054 (`regression/13` falhava só no
  traço: `ceil(-0.5)` dava `-0.0` no interpretador e `+0.0` no traço). A causa
  não era o `vm_round_hf` do `.dasc` — uma reescrita dele não mudou nenhuma
  saída, e o arquivo foi restaurado —, e sim o `LJ_FPRND_NARROW` de
  `src/lj_arch.h` listando só `arm64` e `riscv64` como alvos que **não**
  estreitam. O macro `math_round` do loongarch64 (`vm_loongarch64.dasc:1520`)
  termina em `b ->fff_resn`, isto é, devolve **número**: o alvo é do lado 0,
  como arm64 e riscv64. Medido no convidado (QEMU 11.1.4 sem compressão):
  `regression/13_math_round_sign.lua` sai de `1 failed` para **4 de 4**, e
  `1/ceil(-0.5)` passa a dar `-inf` nos quatro caminhos (interpretador e traço,
  com e sem `g`), idêntico ao host.
- **Fora do escopo, declarado:** o *tipo* do resultado em `arm64` continua
  divergente por desenho do modelo (lá o interpretador devolve número onde os
  outros alvos devolvem inteiro); o caso fixa valor e sinal do zero, não o
  tipo. `mips`/`mips64` não são executados por nenhum job (DEBT-036/037): a
  leitura do `.dasc` diz que estreitam como x86 e ppc, e ficam cobertos pela
  mesma correção, mas sem execução.

## DEBT-026 — Harness sem *timeout*, sem isolamento e sem caso de falha esperada [resolvido na 12]

- **Origem:** fork (etapa 0) · **Categoria:** cobertura de teste ·
  **Criticidade:** média · **Prioridade:** P2
- **Local:** `test/harness.lua` (169 linhas), `test/run.lua:120-200` (execução).
- **Problema:** um caso que entra em laço infinito trava o CI até o
  `timeout-minutes`; um caso que derruba o processo (segfault) leva a suíte
  inteira e a saída TAP fica pela metade, sem dizer qual caso morreu; não há
  noção de "falha esperada" (o ppc precisou de `continue-on-error` no CI) nem de
  *skip* condicional além do `H.skip` atual.
- **Contexto:** framework-free por decisão (ADR-018): nenhuma dependência
  externa, roda em qualquer build.
- **Evidência:** leitura; a suíte roda 434 execuções em menos de 1 s hoje, então
  o risco é latente, não atual.
- **Relacionados:** DEBT-025, DEBT-027.
- **Impacto:** diagnóstico (qual caso derrubou), manutenção.
- **Alternativas:** (a) rodar cada arquivo de caso num processo filho, com
  `timeout` e relatório por arquivo — custo médio, mantém zero dependências;
  (b) manter.
- **Recomendação:** (a) quando a etapa 7 acrescentar casos de parser (onde um
  laço infinito é plausível).
- **Encerramento:** `make test` continua produzindo TAP completo com um caso
  que aborta, apontando o arquivo.
- **Triagem (etapa 9):** execucao — harness com timeout, isolamento e caso de falha esperada: `test/harness.lua` + `test/run.lua`. Executável aqui, adiado nesta etapa (mexe no runner que todo o CI usa; precisa de caso que aborta para provar).
- **Fechamento (etapa 12):** `test/run.lua` passou a rodar **um processo por
  arquivo de caso**. O filho é `luajit test/run.lua --child <arquivo>`, escreve
  TAP sem buffer e é renumerado pelo pai, que continua a execução quando ele
  morre: segfault, `os.exit` e laço infinito viram **uma linha** que nomeia o
  arquivo (`not ok N - cases/x.lua: the case file did not finish` seguida da
  causa: sinal 11, status 9, limite de 60 s). O limite é `--timeout=N` por
  arquivo, imposto por `timeout(1)` — um *hook* cortaria o laço por dentro mas
  desligaria o JIT, que é metade do que a suíte mede — e, sem a ferramenta, a
  execução declara que o limite não pode ser imposto. Contraprova: um arquivo
  com `ffi.cast("int *", 0)[0] = 1` levava a suíte inteira e o TAP ficava pela
  metade, sem o nome do arquivo. Prova: `test/tools/runner-selftest.lua`
  (`make runnertest`, entrou no `make compat` e portanto no CI) gera cinco
  arquivos — asserção que falha, ponteiro nulo, laço infinito, `os.exit(9)` e um
  saudável, nesta ordem alfabética — e confere cada relato, que o arquivo
  saudável roda nos dois modos e que contador e resumo fecham. Suíte 622/622,
  `--list` 311, `--filter`/`--jit-only`/`--no-jit`/arquivo único inalterados.
  **Escopo reduzido, com evidência:** o terceiro furo do item (falha esperada)
  **não** foi implementado — o caso que o motivou é o ppc, cujo defeito é o
  emulador morrendo dentro do sysroot, não uma asserção falhando; um `xfail`
  esconderia justamente o que o isolamento agora publica, e o
  `continue-on-error` do ppc segue à vista no resumo do run (MIK-86). Decisão em
  ADR-041.
## DEBT-027 — Cobertura medida não existe [resolvido na 9]

- **Origem:** fork · **Categoria:** cobertura de teste · **Criticidade:** baixa ·
  **Prioridade:** P3
- **Local:** repositório (nenhum alvo de `gcov`/`llvm-cov`).
- **Problema:** não se sabe qual fração de `src/lib_*.c` e das partes C do
  interpretador a suíte exercita; decisões de "onde escrever teste" são por
  intuição.
- **Contexto:** o LuaJIT é majoritariamente assembly gerado, e a cobertura do
  `.S` não é informativa; a cobertura útil é a de C.
- **Evidência:** nenhum artefato de cobertura em `dist/`, `Makefile` ou CI.
- **Relacionados:** DEBT-025.
- **Impacto:** manutenção (priorização de testes).
- **Alternativas:** (a) `gcov` em build separado, relatório fora do repositório —
  custo baixo; (b) nenhum.
- **Recomendação:** (a) uma vez, para publicar a linha de base em
  `docs/audit/`.
- **Encerramento:** relatório de cobertura de C anexado a uma issue, com os
  arquivos < 50 % listados.

## DEBT-028 — `table.unpack` não honra `__index` [resolvido na 10]

- **Origem:** fork (etapa 1) · **Categoria:** linguagem ·
  **Criticidade:** baixa · **Prioridade:** P3
- **Local:** `src/lib_table.c:327-338` (alias de `unpack`).
- **Problema:** `table.unpack` é o mesmo objeto que `unpack` (5.1, acesso
  direto); a 5.2.4 usa `lua_rawgeti`. A 5.3 usa `lua_geti`, honrando `__index`.
- **Contexto:** honrar o metamétodo tira o laço do trace compiler; decisão
  registrada como PARTIAL.
- **Evidência:** `table.unpack(setmetatable({1,2,3},{__index=function(_,k) return 100+k end}), 1, 5)`
  → `1 2 3 nil nil`; matriz `LUA52-UNPACK-INDEX` PARTIAL.
- **Relacionados:** DEBT-029.
- **Impacto:** compatibilidade (baixo uso).
- **Alternativas:** (a) implementação própria em C com `lua_geti` — custo
  baixo, mas perde a gravação de traço; (b) manter alias.
- **Recomendação:** (b), declarado.
- **Encerramento:** ADR (existe) e linha da matriz (existe).
- **Triagem (etapa 9):** decisao — `table.unpack` honrando `__index` é semântica da 5.3 (hoje é o `unpack` da 5.1). Decisão que falta: autorizar a mudança, que a matriz teria de refletir em `LUA52-UNPACK-INDEX`.
- **Fechamento (etapa 10):** `table.unpack` deixou de ser o alias do `unpack` da
  5.1 e ganhou implementação própria (`LJLIB_CF(table_unpack)`), com leitura crua
  quando não há `__index` e `lua_gettable` quando há; `recff_table_unpack` no
  gravador aborta com `LJ_TRERR_BADTYPE` se a tabela tem `__index`, para os dois
  motores concordarem. O `unpack` global continua cru (ADR-012). Evidência:
  `table.unpack(setmetatable({1,2,3},{__index=...}), 1, 5)` → `1 2 3 104 105`,
  `__index` como tabela, buraco no meio com 4 resultados, erro do `__index`
  propagado; desvios pinados (fim default é `#t` cru; o primeiro argumento tem
  de ser tabela; a mensagem usa o nome interno `'?'`); diferencial contra
  lua5.3.6; `test/cases/52_table.lua` 18/18; sonda `LUA52-UNPACK-INDEX` em OK.

## DEBT-029 — `debug.setuservalue` só aceita tabela (PARTIAL) [resolvido na 11]

- **Origem:** fork (etapa 1) · **Categoria:** linguagem ·
  **Criticidade:** baixa · **Prioridade:** P3
- **Local:** `src/lib_debug.c:286-303` (valida `LUA_TTABLE`, guarda em
  `lua_setfenv`).
- **Problema:** a 5.3 guarda qualquer valor. A 5.2.4 aceita tabela ou nil. Aqui só tabela, e o valor é o
  ambiente do userdata.
- **Contexto:** o LuaJIT guarda um único `GCRef env` por userdata; guardar
  qualquer valor exigiria um slot novo (ABI de `GCudata`).
- **Evidência:** `debug.setuservalue(newproxy(), 42)` → erro; matriz
  `LUA52-USERVALUE-ANY` PARTIAL.
- **Relacionados:** DEBT-008 (mesma natureza: ABI).
- **Impacto:** compatibilidade (embedder raro).
- **Alternativas:** (a) slot novo em `GCudata` — custo médio, risco médio;
  (b) manter.
- **Recomendação:** (b).
- **Encerramento:** ADR e linha da matriz.
- **Triagem (etapa 9):** decisao — `debug.setuservalue` aceitar valor não-tabela exige um slot novo por userdata (ABI do `GCudata`). Decisão que falta: aceitar o desvio (como está na matriz) ou autorizar a mudança de ABI.
- **Fechamento (etapa 11):** decisão em **ADR-038**, implementada: o uservalor
  virou um `TValue` próprio em `GCudata` (`uv`), separado do ambiente da 5.1. O
  slot aceita qualquer valor (número, texto, booleano, `nil`, função, thread,
  outro userdata), lê `nil` num userdata recém-criado e é rastreado pelo
  coletor com barreira de escrita. `sizeof(GCudata)` cresceu 8 bytes e o payload
  continua alinhado a 8 nas duas formas de ponteiro. O
  `test/tools/refprobe/uservalue.lua` roda no Lua 5.3.6 e no fork com saída
  **idêntica** (18 casos), e a matriz passou a **OK**.
- **Ratificação do proprietário (2026-12-30):** `LUA52-USERVALUE-ANY` é um desvio deliberado da Lua 5.2.4 (`ldblib.c:64-72`) para preservar a extensão de Lua 5.3+ prevista na ADR-038. Preservados o slot `TValue`, a API e os testes; nenhuma alteração semântica.

## DEBT-030 — `debug.getlocal(level, -n)` (varargs) ausente [resolvido na 10]

- **Origem:** fork (etapa 1) · **Categoria:** linguagem ·
  **Criticidade:** baixa · **Prioridade:** P3
- **Local:** `src/lib_debug.c:183-206`; `lua_getlocal` não trata índice negativo.
- **Problema:** a 5.2 permite `-1` para o primeiro vararg; aqui devolve `nil`.
- **Contexto:** exigiria entender o layout de varargs no frame
  (`debug_localname`), risco desproporcional ao uso.
- **Evidência:** `debug.getlocal(1, -1)` → `nil`; matriz
  `LUA52-GETLOCAL-VARARG` ABSENT.
- **Relacionados:** DEBT-031.
- **Impacto:** compatibilidade (baixo uso).
- **Alternativas:** (a) implementar sobre `lj_debug.c` — custo médio; (b) manter.
- **Recomendação:** (b).
- **Encerramento:** ADR.
- **Triagem (etapa 9):** decisao — `debug.getlocal(level, -n)` é superfície nova da 5.2, não um defeito de implementação. Decisão que falta: autorizar a entrega e o item correspondente na matriz.
- **Fechamento (etapa 10):** **não houve mudança de código** — a evidência
  original estava errada. Ela lia `-1` como "o último vararg", e o índice
  negativo conta a partir do **primeiro**; com a leitura certa o fork responde
  igual a lua5.3.6 em todos os casos comuns. Medido antes de mexer: `f(...)` com
  `debug.getlocal(1,-1)`/`(1,-2)`/`(1,-3)` → `(*vararg) x`, `(*vararg) y`, `nil`;
  vale também para `g(a, ...)`, para laço quente compilado e para a forma com
  thread. Evidência: cinco casos em `test/cases/52_base.lua` (nomes e valores,
  função sem varargs, thread, laço quente e o canto de tail call), sonda
  `LUA52-GETLOCAL-VARARG` corrigida e em OK, matriz 88 = 59 OK. **Desvio pinado:**
  quando a função vararg é alcançada por tail call e tem parâmetros fixos, o fork
  e o commit base `b82d612` respondem `nil` e a 5.3.6 responde `(*vararg)` —
  herdado do upstream, medido na base, não regressão do fork.

## DEBT-031 — `debug.getinfo().istailcall` ausente [desvio declarado na 11]

- **Origem:** fork · **Categoria:** linguagem ·
  **Criticidade:** baixa · **Prioridade:** P3
- **Local:** `src/lib_debug.c` (`db_getinfo` sem o campo), `src/lj_debug.c`
  (o frame não rastreia tail call).
- **Problema:** `debug.getinfo(1, "t")` responde "invalid option"; a 5.2+
  preenche `istailcall`.
- **Contexto:** rastrear tail call custa um bit no frame e um caminho novo no
  unwinder; é escopo da etapa 8/9 (C API e depurador).
- **Evidência:** `debug.getinfo(1,"t")` → erro `invalid option`; matriz
  `LUA54-ISTAILCALL` ABSENT.
- **Relacionados:** DEBT-030.
- **Impacto:** compatibilidade (ferramentas de depuração).
- **Alternativas:** (a) implementar junto da etapa 8; (b) manter.
- **Recomendação:** (a) na etapa 8.
- **Encerramento:** `jit.util`/`debug.getinfo` com `istailcall` correto em três
  casos (tail call, chamada normal, retorno).
- **Triagem (etapa 9):** decisao — `istailcall` exige que a moldura registre *tail call*, o que toca `lj_frame.h`/`lj_debug.c` e a ABI de moldura do JIT. Decisão que falta: aceitar o desvio ou autorizar a mudança de moldura.
- **Fechamento (etapa 11):** decisão em **ADR-039**, mantendo o desvio e
  declarando o custo medido. A moldura do LuaJIT não tem bit livre (o slot gasta
  2 bits no tipo e o resto no PC, e em modo não-`FR2` o objeto de função é um
  ponteiro sem tag), então `istailcall` exigiria formato de moldura novo: 7
  back-ends com 10 a 13 pontos de `BC_CALLT`/`ins_callt`, 9 arquivos C lendo o
  layout, o contrato de `lj_snap` e a varredura de pilha do GC — o `BC_TBC`
  custou 29 arquivos e `+1051 −45`. O upstream nunca implementou o campo. A
  opção continua sendo **recusada** com o erro padrão, e não respondida com um
  `false` silenciosamente errado. O comportamento está pinado em
  `test/cases/regression/12_deviations.lua`, e a sonda diferencial
  (`test/tools/refprobe/istailcall.lua`) registra o que a referência responde em
  cada caso. A linha `LUA54-ISTAILCALL` continua ABSENT, agora com ADR.

## DEBT-032 — `_ENV` léxico parcial por chunk [desvio declarado na 10]

Situação original até o ADR-034. A atualização vigente consta ao fim da ficha.

- **Origem:** upstream (parser 5.1) · **Categoria:** linguagem · **Criticidade:** alta · **Prioridade:** P2
- **Local:** `src/lj_parse.c` (nenhum tratamento de `_ENV`), `src/lib_base.c`
  (`load` **aceita** o quarto argumento e o aplica — verificado).
- **Problema:** `local _ENV = {...}` é só uma variável local: as leituras de
  global continuam indo para o ambiente da função. Código 5.2 que isola o
  ambiente assim **parece** funcionar (compila, roda) e vaza globais.
- **Contexto:** `_ENV` é açúcar sintático que exige reescrever todo acesso a
  global no parser (`singlevar`), com efeito no bytecode e no gravador.
  `load(chunk, name, mode, env)` já funciona, o que cobre o caso mais comum.
- **Evidência:** `local _ENV = {x=1} return x` → `nil` (o `x` global também não
  existe); `load("return x", "c", "t", {x=1})` → `1`; matriz `LUA52-ENV`
  ABSENT (high).
- **Relacionados:** ADR-006, etapa 2.
- **Impacto:** compatibilidade (qualquer código que use `_ENV` para sandbox ou
  injeção de ambiente), segurança (sandbox que não isola).
- **Alternativas:** (a) implementar `_ENV` no parser — custo alto, risco alto
  (todo acesso a global passa por ele, incluindo o JIT); (b) recusar `_ENV`
  como nome local com erro claro — custo baixo, honesto, quebra código que usa
  `_ENV` como nome comum; (c) manter e documentar.
- **Recomendação:** (c) agora, com a nota de segurança em
  `docs/interfaces.md` (feito); (a) se houver demanda real.
- **Encerramento:** ADR com a decisão e teste que fixa o comportamento atual.
- **Triagem (etapa 9):** decisao — `_ENV` é a decisão de compatibilidade grande da 5.2 (semântica léxica de ambiente) e hoje o `load` aceita o quarto argumento e o aplica como `setfenv`, em silêncio. Decisão que falta: declarar `_ENV` fora de escopo por ADR (com o teste que fixa o silêncio) ou autorizar a implementação.
- **Fechamento histórico (etapa 10):** fora de escopo por **ADR-034**, com o
  silêncio pinado por testes em `regression/12_deviations.lua`.
- **Reabertura (ADR-063):** o proprietário autorizou `_ENV` lexical opt-in por
  chunk (`tE`), preservando o default 5.1. O PR #3 implementa o caminho-fonte;
  a matriz permanece `PARTIAL`. A recusa explícita de dumps lexicais abrange
  closures filhas e dumps sem depuração. O modo `E` rejeita entrada binária.
  [Provas e limitações](env-per-chunk.md).

## DEBT-033 — `__gc` para tabelas é recusado [resolvido na 37]

- **Origem:** fork (decisão, ADR-010) · **Categoria:** linguagem · **Criticidade:** média · **Prioridade:** P3
- **Local:** `src/lj_gc.c:145-160,565-585` (só `GCudata` é finalizado),
  `src/lj_api.c` (`lua_setmetatable` não aceita `__gc` em tabela).
- **Problema:** `setmetatable({}, {__gc = ...})` não agenda finalização; a 5.2+
  agenda.
- **Contexto:** finalizar tabelas exige transformar a tabela em objeto
  finalizável no GC (fila, ressuscitação, ordem) — risco alto no coletor.
- **Evidência:** o metamétodo nunca roda (probe: `false` após dois
  `collectgarbage()`); matriz `LUA52-GC-TABLE` ABSENT (med).
- **Desenho para reabrir (etapa 34):** o dono pediu estimativa de desenho
  antes de implementar. Ela está em `docs/audit/gc54-estimate.md` §8, com os
  três fatos medidos na §7 (o `setmetatable` é *fast function* com caminho em
  cada `vm_*.dasc`; a lista do GC é única, sem `finobj`; a `mmudata` é
  compartilhada e marcada inteira) e uma resposta para cada um: lista própria
  de tabelas a finalizar encadeada pelo `nextgc` que todo objeto já tem,
  interceptação no `gc_sweep` (onde a tabela morre, nos dois modos),
  `gc_mark_tabfin()` própria e ramo por `gct` em `gc_finalize` — **0 byte por
  tabela** e nenhum arquivo de assembly tocado. O desenho **não fecha com
  prova** sem a rodada de implementação (modo generacional e interação com o
  traço são os dois pontos que reprovaram a primeira tentativa), então o item
  segue **fechado pela ADR-010** e o plano fica registrado com as cinco
  obrigações de prova da §8.5.
- **Reaberto na etapa 35 (decisão do dono, com desenho revisado):** o dono
  levou o desenho da §8 a três modelos (ChatGPT, Claude e Grok) e adotou uma
  arquitetura como ponto de partida — o registro está em
  [`gc54-estimate.md`](gc54-estimate.md) §8.8–§8.14. A revisão **derrubou três
  afirmações** desta estimativa e uma do desenho: a interceptação no `gc_sweep`
  foi **refutada** (as strings são liberadas em `GCSsweepstring` antes da
  varredura da lista principal, que anda do mais novo ao mais velho, então o
  conteúdo, a metatabela ou o finalizador da tabela já podem estar liberados e
  as tabelas fracas já limpas — a detecção é na **fase atômica**); a
  elegibilidade é decidida **em `setmetatable`** (e `__gc` acrescentado depois
  não registra; a ordem de finalização é a inversa da de marcação); e o bit não
  pode ser `LJ_GC_FINALIZED`, que é o **mesmo** `0x08` de `LJ_GC_WEAKKEY`
  (`lj_gc.h:20-21`) — o candidato é `0x80`, livre no `marked` de tabela. Também
  ficou claro que o fork **não tem** coleta generacional (`lj_gc.h` idêntico ao
  público, `lj_gc.c` diferindo só na marcação de `ud->uv`, e
  `collectgarbage("generational")` aceito com `"incremental"` de resposta,
  `lib_base.c:497-526`): generacional é etapa de desenho no fim, não integração.
  A arquitetura adotada são **vetores laterais** (`finreg` fraco, `finpend`
  forte em bloco único), bit `0x80`, tabela **na lista principal** (sem
  `nextgc`, sem `mmudata`), registro antes da gravação da metatabela em
  `setmetatable`, `lua_setmetatable` e na decodificação de `string.buffer`,
  teste de `nomm` no assembly, `CALLS` no recorder quando o caminho de gc está
  presente e *sinking* preservado quando não está (o controle negativo sem JIT
  finalizou 57 de 100 justamente por eliminação de `TNEW`/`FSTORE`), fase
  atômica depois de `grayagain` (marca pendentes, limpa valores fracos brancos,
  separa userdata e tabelas no mesmo retrato, marca os separados, limpa as
  fracas restantes) e finalização sem `makewhite`. As etapas (§8.11) são cinco,
  com a flag desligada e o JIT forçado desligado até a 3; a 4 confere os sete ou
  oito `vm_*.dasc`; a 5 é o modo generacional.
- **Triagem (etapa 9):** decisao — a arquitetura está adotada como ponto de
  partida, mas **dois pontos de semântica** seguem sem aplicação e a etapa 2 não
  pode decidi-los sozinha: valor fraco de userdata moribundo (apagar ou
  preservar até o ciclo da liberação) e ordem entre filas e efêmeros (mesma fila
  ou item separado). O defeito separado que a revisão achou — recursão da
  cadeia de userdata por `uv` em `gc_mark` — virou **DEBT-076**, com sonda e
  prioridade próprias.
- **Relacionados:** ADR-010, DEBT-076.
- **Impacto:** compatibilidade; código que usa `__gc` em tabela para liberar
  recursos não libera.
- **Alternativas:** (a) implementar no GC — custo alto, risco alto;
  (b) manter, documentando que só userdata/cdata finalizam.
- **Recomendação:** (b).
- **Encerramento (etapa 37, decisão do dono):** `__gc` em tabelas passou a ser o
  **default** em `src/lj_arch.h` (`LJ_TABGC = 1` salvo `LUAJIT_DISABLE_TABGC`,
  ADR-061 reescrita); `LUA52-GC-TABLE` saiu de `ABSENT` para `OK` na matriz
  (62 OK, 6 partial, 21 absent), suíte **844/834/0/10** (2 skips são o pin de
  5.1), `make tabgcprobe` 2/2 (laço quente 100/100, ordem global
  `0:ud-B 1:ud-A 2:tab-C 3:tab-B 4:tab-A`, `lua_close` 1000/1000), `make asan` e
  `make -s compat` verdes, casos novos `test/cases/regression/23_tabgc_default.lua`
  e gates `flags` (`LUAJIT_DISABLE_TABGC`), `compat` e `multiarch.yml` no default
  ligado. Custo medido e aceite: 2 000 000 `setmetatable({}, mt)` traced sem
  `__gc` em 0,056–0,057 s (28–29 ns/iter) contra 0,001 s com
  `LUAJIT_DISABLE_TABGC`, declarado nas notas da `0.0.31`. A saída para 5.1 é
  compilar com `XCFLAGS=-DLUAJIT_DISABLE_TABGC`.
## DEBT-034 — `select(-1)` aceito (semântica 5.1) [resolvido na 9]

- **Origem:** upstream · **Categoria:** linguagem ·
  **Criticidade:** baixa · **Prioridade:** P3
- **Local:** `src/lib_base.c` (`LJLIB_CF(select)` — índice negativo relativo).
- **Problema:** a 5.2 passou a recusar índice negativo; aqui `select(-1, "a","b")`
  devolve `"b"` (e `-3` já dá erro por estar fora da faixa).
- **Contexto:** é o comportamento do 5.1, que o fork se comprometeu a não
  quebrar (princípio 1).
- **Evidência:** `select(-1,"a","b")` → `b`; `select(-3,...)` → erro; matriz
  `LUA52-SELECT-NEG` ABSENT.
- **Relacionados:** princípio em `docs/compat/README.md`.
- **Impacto:** compatibilidade (código 5.2+ que espera erro).
- **Alternativas:** (a) mudar para erro — quebra 5.1, contra o princípio 1;
  (b) manter.
- **Recomendação:** (b).
- **Encerramento:** ADR declarando que este item fica como está (falta o ADR).

## DEBT-035 — Etapas 7 e 8: `global`, `for` somente leitura, C API 5.2+ [encerrado como escopo na 10]

- **Origem:** fork (escopo planejado) · **Categoria:** escopo · **Criticidade:** média · **Prioridade:** P1 (é a etapa seguinte)
- **Local:** matriz, linhas `LUA55-GLOBAL-KW`, `LUA55-GLOBAL-RESERVED`,
  `LUA54-FOR-READONLY`, `LUA5*API-*`; plano em `docs/compat/02-plan.md`.
- **Problema:** a matriz registra 29 verificações ABSENT, das quais 13 são de
  C API (etapa 8), 2 de linguagem 5.5 e 1 de 5.4 — nada disso é débito oculto,
  é escopo.
- **Contexto:** a ordem das etapas é por uso × risco.
- **Evidência:** [`../compat/matrix.md`](../compat/matrix.md) e a contagem
  52/6/29.
- **Relacionados:** DEBT-032, DEBT-033.
- **Impacto:** compatibilidade (declarada).
- **Alternativas:** —
- **Recomendação:** seguir a ordem do plano; a lista por prioridade está no fim
  deste documento.
- **Encerramento:** cada item vira OK ou PARTIAL com teste, e sai da matriz.
- **Fechamento (etapa 10):** encerrado **como escopo** por **ADR-035**, sem
  destrinchar em itens. A fonte da verdade é `02-plan.md` + a matriz gerada +
  este catálogo, mantidos em acordo por `make inventory`, `make docscheck` e
  `make debtcheck`. O que era "29 ABSENT" hoje é **22**, e cada linha restante
  tem etapa dona ou ADR. Reabrir se uma linha ABSENT ficar sem dono por mais de
  uma etapa.

---

# Débitos herdados do upstream com impacto demonstrado
- **Triagem (etapa 9):** decisao — não é defeito: é o roteiro das etapas 7/8 descrito como item. Decisão que falta: encerrá-lo como item de escopo (apontando `02-plan.md`) ou destrinchá-lo em itens verificáveis.

## DEBT-036 — Backend `x86` não monta com GCC atual [resolvido na 34]

- **Origem:** upstream · **Categoria:** build · **Criticidade:**
  alta · **Prioridade:** P2
- **Local:** `src/vm_x64.dasc:2880-2922` (região de `vm_ffi_call`, incluída pelo
  `buildvm` em ambos os backends), `src/Makefile:460` (`DASM_ARCH = x86`).
- **Problema:** montar o backend `x86` a partir deste commit falha no `buildvm`:

  ```
  $ make -C src TARGET_LJARCH=x86 lj_vm.S
  vm_x64.dasc:2922:3: warning: index 7 denotes an offset greater than size of
  'FPRArg[1]' [-Warray-bounds]
  make: *** [Makefile:734: host/buildvm.o] Error 1
  ```

  O aviso vem de código idêntico ao da base `b82d612` (comparado linha a linha),
  e o `-Warray-bounds` do GCC 12 vira erro no `buildvm`. Consequência: a
  afirmação "sete back-ends" tem um backend que não pode ser compilado nem
  testado neste ambiente.
- **Correção do diagnóstico (etapa 34, medido neste sandbox):** o comando que
  a entrada trazia **não é uma prova de que o backend não monta** — ele é
  inconsistente por construção. `TARGET_LJARCH=x86` só troca o *nome* do
  backend; os `-D` que o DynASM recebe saem de `TARGET_TESTARCH`, que o
  Makefile calcula com o **compilador do host** (`src/Makefile:238`), e num host
  x86-64 ele diz `LJ_TARGET_X64` + `LJ_ARCH_BITS 64`, o que define `P64` e, por
  consequência, `X64` dentro do `.dasc`. Resultado medido: o ramo x64 do
  `BC_AD` de `vm_x86.dasc` é emitido dentro da VM de 32 bits e o `host/buildvm`
  morre em **`'RDd' undeclared`** (`vm_x86.dasc:4487`, `dasm_put(... RDd ...)`
  no `host/buildvm_arch.h`), e o `-Warray-bounds` de `FPRArg[1]` que a entrada
  registrava é o caminho de FFI do **x64**, pelo mesmo motivo. O comando
  correto usa compilador de alvo de 32 bits — `TARGET_CC="gcc -m32"` ou
  `i686-linux-gnu-gcc`, com `HOST_CC` também de 32 bits, como as linhas `arm` e
  `ppc` do `multiarch.yml` já fazem. Este sandbox não tem libc de 32 bits
  (`bits/libc-header-start.h` ausente com `-m32`), então a prova roda no CI: a
  matriz ganhou a linha **`x86`** (PR em andamento desta rodada).
- **Resolução (cumprida na 34):** o backend monta e **executa**. A linha `x86`
  da matriz do `multiarch.yml` (compilador de alvo de 32 bits,
  `i686-linux-gnu-gcc`, com `HOST_CC` de 32 bits, como `arm` e `ppc`) ficou
  verde com **842 testes, 834 passam, 0 falham, 8 pulos** — o mesmo placar do
  nativo — em `qemu-i386-static`, e o passo da suíte passou a **bloquear**
  (run `52622275641`). No caminho, a linha encontrou dois defeitos reais: a
  declaração de `lj_meta_close` sem `LJ_FASTCALL` (DEBT-073, quebrava o build de
  32 bits) e a lista de alvos de 32 bits do caso `53_strpack`, que não citava o
  `x86` (a biblioteca estava certa).
- **Contexto:** o `host/buildvm` é compilado com o compilador do host e inclui
  o `.dasc` do alvo para gerar o interpretador; warnings do alvo vazam para o
  build do host.
- **Evidência:** o comando acima. `TARGET_LJARCH=x64` compila (a mesma linha não
  dispara o aviso com ponteiro de 64 bits).
- **Relacionados:** DEBT-037.
- **Impacto:** CI (nenhum job de 32 bits x86), compatibilidade (arquitetura
  declarada mas não verificada), manutenção.
- **Alternativas:** (a) silenciar `-Warray-bounds` só no `buildvm` — custo
  baixo, esconde o sintoma; (b) corrigir o índice do `FPRArg` no `.dasc` —
  custo médio, mexe em código de upstream que ninguém entendeu; (c) buildar o
  `buildvm` com `-Wno-error` — custo ~0 e mantém o aviso visível.
- **Recomendação:** (c) como paliativo explícito + job de CI x86 no contêiner
  que já tem `gcc-i686-linux-gnu` (barato, ver DEBT-037).
- **Encerramento:** `make TARGET_LJARCH=x86` compila e a suíte roda em qemu-i386
  (ou nativo com libc multilib) num job de CI.
- **Triagem (etapa 9):** bloqueio — `make TARGET_LJARCH=x86` nesta árvore morre em `cc1: error: CPU you selected does not support x86-64 instruction set` (sem multilib e sem `i686-linux-gnu-gcc`; `command -v qemu-i386` → MISSING). A condição de encerramento pede execução em qemu-i386 num job de CI: o build nem chega a existir aqui. Precisa de runner com toolchain i686 + qemu (o CI tem), não deste ambiente.

## DEBT-037 — Cobertura de arquitetura: mips e mips64 sem execução em lugar nenhum [resolvido com a execução de PPC em Trixie]

- **Origem:** upstream + processo · **Categoria:** cobertura de teste ·
  **Criticidade:** alta · **Prioridade:** P2
- **Local:** `.github/workflows/multiarch.yml` (matriz `arm`, `ppc` + job
  `arm64-native`), `src/vm_x86.dasc`, `src/vm_mips.dasc`, `src/vm_mips64.dasc`.
- **Problema:** três dos sete back-ends nunca foram executados por este projeto.
  A etapa 6b registrou "geração de `lj_vm.S` nas seis arquiteturas, cada uma com
  os 108 `BC_*`", mas **não deixou o comando** que produziu isso, e nesta
  auditoria a geração para `arm`/`arm64`/`mips`/`mips64`/`ppc` só é possível
  com `HOST_CC` de 32 bits (que o sandbox não tem). Fato verificável hoje:
  `lj_vm.S` do `x64` tem 108 `lj_BC_*`; as demais arquiteturas são evidência de
  CI (arm, arm64, ppc) ou documentação sem comando reproduzível (mips,
  mips64, x86).
- **Progresso (etapa 34, medido):** o **x86** saiu da lista — verde inteiro — e
  **mips e mips64 passaram a executar**: montam com `i686` de host, rodam a
  suíte sob `qemu-*` e o resultado é medido e registrado (8 e 9 falhas, o
  **DEBT-075** é o que falta para fecharem). O **ppc** segue sendo o único sem
  execução: o convidado morre dentro do emulador antes do interpretador. A
  condição de encerramento do item ("cada um dos sete back-ends com um comando
  registrado e uma execução da suíte, com a saída no CI") só é cumprida quando o
  ppc executar.
 A linha `x86` da matriz
  compila com `i686-linux-gnu-gcc` e roda a suíte inteira sob `qemu-i386-static`
  com **842/834/0/8** — mesmo placar do nativo — e o passo é bloqueante
  (run `52622275641`). Restam **mips** e **mips64**, e a receita é a mesma das
  outras linhas: `gcc-mips-linux-gnu`/`gcc-mips64-linux-gnuabi64` com
  `qemu-mips-static`/`qemu-mips64-static`, `host32: true` no mips (alvo de 32
  bits) e a linha inteira bloqueante desde a primeira execução, como o x86 fez.
- **Contexto:** qemu-user cobre arm/ppc; mips/mips64 também têm `qemu-*-static`
  no Debian, então a lacuna é de configuração, não de ferramenta.
- **Evidência:** `make -C src TARGET_LJARCH=mips lj_vm.S` →
  `Error: pointer size mismatch in cross-build`; ausência de job x86/mips em
  `.github/workflows/`.
- **Relacionados:** DEBT-036, DEBT-024.
- **Impacto:** CI, compatibilidade (handlers novos em 3 de 7 backends gerados
  mas nunca executados).
- **Alternativas:** (a) acrescentar `x86`, `mips`, `mips64` à matriz `qemu` do
  `multiarch.yml` (mesmo padrão do `arm`/`ppc`, com `HOST_CC` 32 bits) — custo
  médio, risco baixo; (b) registrar em `docs/build.md` o comando exato usado na
  6b e repetir manualmente — custo baixo.
- **Recomendação:** (a) depois de DEBT-036 (o x86 não compila hoje); para mips,
  (b) já nesta etapa (documentado em `docs/build.md`).
- **Encerramento:** cada um dos sete back-ends com um comando registrado e uma
  execução da suíte (nativa ou emulada), com a saída no CI.
- **Atualização (6d):** o estado do ppc passou a ser publicado no resumo do run
  (DEBT-040), mas a execução continua pendente e não resolvida: nada aqui mudou
  de veredicto.
- **Triagem (etapa 9):** bloqueio — dos sete back-ends só x86-64 roda aqui: `command -v` devolve MISSING para `qemu-i386`, `qemu-arm`, `qemu-ppc`, `qemu-mips`, `qemu-mipsel` e para os cross compilers `arm-linux-gnueabihf-gcc`, `gcc-powerpc-linux-gnu`, `mips-linux-gnu-gcc`, `i686-linux-gnu-gcc`. A execução por arquitetura só existe nos jobs `multiarch` (arm64 nativo, arm e ppc em qemu); mips/mips64/x86 seguem sem job.
- **PPC, histórico (run `52848733707`, job `163600717848`):** `877 tests, 852 passed, 15 failed, 10 skipped`; comparação nome a nome com o job `163568421885`: 15 iguais, zero falhas novas e zero removidas. Quatro falhas em `53_cdata_idiv.lua` (uint64 e tipos mistos); oito em `53_idiv.lua` (coerção, `__idiv`, sinais e laços, reproduzidas com JIT ligado e desligado); uma em `regression/05_stdlib.lua` (`SIGILL` no processo após `probe: ffi_callbacks`); duas em `regression/08_bcdump.lua` (`expected nan, got nan`). Causas de implementação ainda não isoladas, sem correção segura nesta rodada. O `continue-on-error` não converte a suíte PPC em aprovação.
- **Revalidação em 9eddf7d9:** c1682bd4 eliminou 14 falhas segundo os
  jobs 163699993797 e 163705131456. O SIGILL restante ocorreu em sin(0)
  também em C puro, na instrução mffscrni da libm. Com o mesmo ELF,
  QEMU 7.2 registrou 877/866/1/10 e 10.0.13 registrou 892/882/0/10.
  O workflow usa Trixie no PPC, mantém o passo não bloqueante e testa
  test/tools/ppc_sin.c. O job 163863956893 confirmou 892/882/0/10.
  Ver contracts.md e a lista nominal em pending.md.

## DEBT-038 — `make bench` não cobre os caminhos que o fork mudou [resolvido na 9]

- **Origem:** fork (etapa 3b) · **Categoria:** desempenho · **Criticidade:**
  baixa · **Prioridade:** P3
- **Local:** `test/tools/bench.lua` (187 linhas), números em
  `docs/compat/03-state.md`.
- **Problema:** os micro-benchmarks medem chamadas de biblioteca; não há carga
  com `//`, `<close>`, `math.random` em laço, `string.pack`/`utf8` — justamente
  o que o fork acrescentou. E o `bench` não roda em CI, então regressão de
  desempenho não é detectada.
- **Contexto:** o requisito de desempenho do plano ("quando a mudança toca a
  VM, a etapa inclui medição") foi cumprido por medição manual nas etapas 4/6.
- **Evidência:** leitura do arquivo; `grep -c` das cargas; nenhum job de CI o
  invoca.
- **Relacionados:** DEBT-002, DEBT-004.
- **Impacto:** desempenho (invisível), manutenção.
- **Alternativas:** (a) acrescentar 4 cargas e rodar `make bench` num job
  informativo — custo baixo.
- **Recomendação:** (a) junto da etapa 7.
- **Encerramento:** `make bench` com carga de `//`/`<close>` e saída comparada
  entre dois commits.
- **Atualização (etapa 7, parte 3):** as cargas de `//` e `<close>` existem, e o
  arquivo ganhou *parser* e laço interpretado; a comparação entre três commits
  (base, fim da parte 1, agora) está em `docs/audit/7-evidence.md` §5.5. O
  arquivo passou a rodar também em builds antigas (`//`, `rawlen` e `<close>`
  ficam em strings protegidas), que é o que permite a comparação. Falta o que
  fecha o item: um job de CI que rode `make bench` (informativo).

---

# Débitos de processo, compilação, CI e publicação

## DEBT-039 — Não existe suíte x86-64 a cada commit `[resolvido na 6d]`

- **Origem:** processo · **Categoria:** CI · **Criticidade:** alta ·
  **Prioridade:** P1
- **Local:** `.github/workflows/multiarch.yml:29-45` (job `arm64-native`),
  `.github/workflows/release.yml` (único lugar que roda a suíte em x86-64).
- **Problema:** o CI por push roda a suíte em **arm64** (nativo) e em arm/ppc
  (emulados); o alvo x86-64 — a arquitetura de desenvolvimento e de release —
  só roda a suíte quando alguém publica uma tag. Um erro que só aparece no x64
  (registro `xmm`, `vm_x64.dasc`, `lj_ffrecord.c` com caminho x86) passa por
  todos os commits e aparece na hora do release.
- **Contexto:** o `multiarch.yml` foi criado para as arquiteturas que a máquina
  local não cobre; o job x86-64 ficou de fora porque `make test` local já
  rodava — o que deixou de valer quando o CI passou a ser a única verificação
  registrada.
- **Evidência:** `ls .github/workflows/` (dois arquivos); `grep -n "runs-on"`
  → `ubuntu-24.04-arm` e `ubuntu-22.04` (contêiner, só arm/ppc); nenhum job
  roda `make test` em x86-64.
- **Relacionados:** DEBT-040, DEBT-042.
- **Impacto:** CI (regressão escapa), confiança nas etapas entregues.
- **Alternativas:** (a) um job `x86-64-native` de três linhas no
  `multiarch.yml` (build + test + checagem de inventário) — custo baixo, risco
  zero; (b) nada.
- **Recomendação:** (a) agora; é o item mais barato do catálogo com maior
  efeito.
- **Encerramento:** job presente, verde, e visível no check de qualquer push.
- **Resolução (6d):** job `x86-64` em `.github/workflows/ci.yml:28`: build,
  `make compat` (suíte com JIT ligado e desligado mais `make inventory`) e
  comparação da matriz regerada com a commitada; o resumo do run repete os dois
  números medidos. Verde no run `52266162724` (commit `1d67512`) e em todos os
  pushes seguintes.

## DEBT-040 — `ppc` roda com `continue-on-error` e a falha fica invisível `[resolvido na 6d]`

- **Origem:** processo · **Categoria:** CI · **Criticidade:** alta ·
  **Prioridade:** P1
- **Local:** `.github/workflows/multiarch.yml:123`
  (`continue-on-error: ${{ matrix.arch == 'ppc' }}`), comentário em `:118-122`.
- **Problema:** o resumo do push fica verde mesmo com a suíte do ppc abortando;
  só quem abre o run vê o `::error::`. Uma regressão real de ppc (build verde,
  execução falhando por código do repositório) não muda nenhum sinal visível.
- **Contexto:** o aborto atual é do emulador (`Illegal instruction` em
  `0xfc17048e`, dentro do sysroot, com e sem JIT — ver
  `docs/compat/05-pending.md`), então mascarar era a alternativa a silenciar
  tudo com um `continue-on-error` global.
- **Evidência:** run `52260368202` (verde) contém o `::error::` do ppc; o
  `gh run list` mostra `success`.
- **Relacionados:** DEBT-037, `05-pending.md`.
- **Impacto:** CI (regressão invisível), risco de falso verde.
- **Alternativas:** (a) um passo que publique a saída do ppc como *artifact* e
  um *summary* com `$GITHUB_STEP_SUMMARY` — custo baixo, visível sem abrir log;
  (b) rodar o ppc só no `workflow_dispatch` — custo baixo, perde o sinal
  contínuo; (c) manter.
- **Recomendação:** (a) agora (o `::error::` já existe; falta o resumo), e
  reverter o `continue-on-error` quando o emulador for trocado.
- **Encerramento:** `GITHUB_STEP_SUMMARY` do run com o estado do ppc em texto, e
  issue aberta acompanhando a troca de emulador.
- **Resolução (6d):** o passo do ppc continua não bloqueante, mas deixou de ser
  silencioso: publica `$GITHUB_STEP_SUMMARY` com o resultado do passo, as últimas
  linhas da suíte e a frase "pending and unresolved", emite `::warning::` quando
  o passo falha e anexa `suite.out`/`trace.txt` como artifact
  (`.github/workflows/multiarch.yml:59`). O job `arm64-native` publica a própria
  linha, então o resumo do run lê como tabela de arquiteturas. Run
  `52266288659`: anotação `ppc: the suite did not finish, the architecture stays
  pending and unresolved (DEBT-037)`, trace do emulador e run verde — o registro
  de pendente e não resolvido está preservado. Commit `e71b3d7`. A troca do
  emulador continua acompanhada em MIK-86; a execução em ppc segue em DEBT-037,
  aberto.

## DEBT-041 — Release exige `gh release create` manual e a tag cai no head [resolvido na 12]

- **Origem:** processo · **Categoria:** publicação · **Criticidade:** média ·
  **Prioridade:** P2
- **Local:** `.github/workflows/release.yml:131-134` (`gh release upload`),
  `:14-20` (`push` de tag `compat-*` + `workflow_dispatch`).
- **Problema:** `gh release upload` falha se a release não existir, então o
  fluxo exige criar a release antes — e `gh release create --target <branch>`
  cria a tag **no head da branch**, não no SHA tagueado localmente. Aconteceu na
  `compat-6b`: a tag publicada é `99ee53e`, não `06af530` (registrado em MIK-83).
- **Contexto:** o `release.yml` foi escrito para anexar a artefatos de uma
  release existente; criar a release ficou como passo humano.
- **Evidência:** histórico do repositório: tags `compat-3b`…`compat-6b` criadas
  por `gh release create`; `git ls-remote --tags origin compat-6b` → `99ee53e`.
- **Relacionados:** DEBT-042.
- **Impacto:** publicação (tag aponta para um commit que já contém a própria
  lista de releases), rastreabilidade.
- **Alternativas:** (a) usar `gh api` para criar a tag no SHA exato antes de
  criar a release; (b) deixar o workflow criar a release
  (`gh release create --verify-tag`) quando ela não existir; (c) manter e
  documentar.
- **Recomendação:** (b): o workflow passa a criar a release se `gh release view`
  falhar, e a tag continua sendo criada por `git tag` + `git push origin <tag>`
  (que é o que dispara o build).
- **Encerramento:** procedimento em `docs/operations.md` produzindo a release sem
  passo manual e tag no SHA tagueado (verificado em duas releases).
- **Triagem (etapa 9):** execucao — automatizar a criação da release no `release.yml` (`gh release view || gh release create`). Executável aqui, adiado: a condição de encerramento exige **duas releases** verificadas, e esta etapa não gera release (nenhum comportamento mudou).
- **Fechamento (etapa 12):** o `release.yml` ganhou dois passos e o procedimento
  perdeu o passo manual. (1) *Check that the tag is the commit being built*:
  antes de construir, compara o commit em que o run fez check-out com o commit
  que a tag aponta **no remoto** (`git ls-remote --tags`, com *peel* `^{}` para
  tag anotada) e falha se discordarem — o par vai para o resumo do run. (2)
  *Create the release if the tag has none*: se `gh release view` falhar, cria a
  release com `gh release create "$TAG" --verify-tag --title <três blocos>
  --notes-file docs/releases/<versão>.md`; `--verify-tag` **falha** se a tag não
  existir, que é o que impede a repetição do acidente da `compat-6b`
  (`--target <branch>` movia a tag para o head, MIK-83). `--target` saiu do
  procedimento. Título de três blocos derivado do nome da tag; notas
  obrigatórias no commit da tag, e a falta delas falha o run com anotação.
  **Contraprova do defeito:** a `compat-6b` foi publicada com a tag em `99ee53e`
  e o commit real em `06af530` (§ Evidência acima), e antes desta mudança o run
  só publicava se um humano já tivesse criado a release. **Prova em duas
  releases**, sem nenhum comando de release digitado: `v2.1-compat55-0.0.11`
  (tag `79cccb3`, run `52370046918`) e `v2.1-compat55-0.0.12` (tag `c51c667`,
  run `52370316934`), as duas com os 14 passos verdes (incluindo a atestação e a
  verificação do publicado), quatro anexos, release com autoria
  `github-actions[bot]` e título no formato de três blocos, e a tag no **mesmo
  commit** antes e depois do run, conferido por `git ls-remote`. Registro em
  `docs/releases/README.md` §"Estado da publicação"; decisão em ADR-042;
  procedimento em `docs/operations.md` §4.

## DEBT-042 — Artefatos sem assinatura, com `--clobber` e sem proveniência [resolvido na 10]

- **Origem:** processo · **Categoria:** publicação · **Criticidade:** média ·
  **Prioridade:** P2
- **Local:** `.github/workflows/release.yml:133` (`--clobber`),
  `tools/packaging/make-deb.sh` (documenta que não assina).
- **Problema:** `--clobber` sobrescreve artefato publicado; não há assinatura GPG
  nem *attestation*; o `SHA256SUMS.txt` é gerado no mesmo run, então não protege
  contra uma republicação. Quem baixa tem integridade contra corrupção, não
  contra troca.
- **Contexto:** não há chave no repositório (decisão consciente, escrita no
  script).
- **Evidência:** as linhas acima; `gh release view compat-6b --json assets`
  lista quatro arquivos sem assinatura.
- **Relacionados:** DEBT-041.
- **Impacto:** segurança da cadeia de suprimento.
- **Alternativas:** (a) `actions/attest-build-provenance` no run — custo baixo,
  sem chave; (b) remover `--clobber` depois do primeiro upload — custo ~0;
  (c) assinar com chave offline — custo alto.
- **Recomendação:** (a)+(b).
- **Encerramento:** release nova com atestação de proveniência e sem
  sobrescrita (segundo upload falha).
- **Triagem (etapa 9):** decisao — assinatura exige chave e identidade, que não existem no ambiente (`command -v gpg` → MISSING, nenhum chaveiro) nem no repositório por decisão de projeto. Decisão que falta: criar/passar a chave de assinatura, ou declarar que a atestação de proveniência do GitHub substitui a assinatura do `.deb` — e aí o `--clobber` sai junto.
- **Fechamento (etapa 10):** decisão em **ADR-037**, implementada no
  `release.yml`: o passo *Attest the provenance of the artifacts*
  (`actions/attest-build-provenance`) emite atestação Sigstore/OIDC para os dois
  tarballs e para o `.deb`, e o upload perdeu o `--clobber` — cada arquivo sobe
  sozinho e, se já existir, o run falha avisando que aquele nome é contrato. O
  que a atestação cobre e **o que ela não cobre** (não é assinatura de pacote,
  não atesta qualidade, não sobrevive a conta comprometida, não verifica offline
  sem o bundle) está escrito em `docs/releases/README.md`, seção "Proveniência",
  e a primeira release a exercitar isso é a `v2.1-compat55-0.0.9`.

## DEBT-043 — Actions por tag e imagens flutuantes [resolvido no PR #13]

- **Origem:** processo · **Categoria:** CI · **Criticidade:** média ·
  **Prioridade:** P2
- **Local:** `.github/workflows/multiarch.yml:36,75` (`actions/checkout@v4`),
  `:52` (`container: debian:bookworm`), `release.yml:32,54,175`
  (`upload-artifact@v4`).
- **Problema:** `@v4` é uma tag móvel e `debian:bookworm` é uma tag móvel: o
  build pode mudar sem commit no repositório. O `debian:bookworm` é
  especialmente relevante porque o compilador cruzado de ppc vem dele.
- **Contexto:** simplicidade; nenhuma política de pinagem foi decidida.
- **Evidência:** as linhas acima.
- **Relacionados:** DEBT-042.
- **Impacto:** reprodutibilidade do CI.
- **Alternativas:** (a) pinar por SHA (renovate/dependabot depois) — custo
  baixo; (b) pinar a imagem por digest — custo baixo, manutenção periódica.
- **Recomendação:** (a)+(b) ao criar o job x86-64 (DEBT-039), num commit único.
- **Encerramento:** workflow sem tag móvel de action; imagem por digest.
- **Atualização (6d):** `actions/checkout@v4` e `actions/upload-artifact@v4`
  já emitem aviso de depreciação do Node 20 nos runs; é a mesma classe deste
  item (referência por tag móvel, sem SHA), não um defeito novo.
- **Triagem (etapa 9):** bloqueio — a metade do digest não fecha daqui: `curl -sS -m 8 https://registry-1.docker.io/v2/` devolve `OpenSSL SSL_connect: SSL_ERROR_SYSCALL` (código 000), então o digest do `debian:bookworm` não pode ser resolvido neste ambiente. Travar as actions por SHA é possível (api.github.com responde), mas a condição de encerramento é o workflow inteiro sem tag móvel nem imagem flutuante.
- **Fechamento no PR #13.** Sete workflows com 37 usos de seis actions por
  SHA de commit e 11 imagens por digest. Os jobs 163872584658 e 163872584675
  do run 52930719453 registraram os digests de Bookworm e Trixie.
  Para checkout, upload, MSVC e MSYS2 foram preservados os commits dos jobs
  Linux e Windows. Para download e atestação, usamos os commits das tags
  v4 e v2, respectivamente (`git ls-remote`, com desreferenciamento de v2).
  `python3 test/tools/audit/workflow_pins.py` rejeitou 48 referências em
  9c76d188 e aceitou as sete definições atualizadas. A verificação cobre
  os campos em bloco usados no projeto. Pacotes instalados via apt e
  imagens dos runners hospedados ainda podem mudar.

## DEBT-044 — Matriz de conformidade e benchmarks não são verificados por push `[resolvido na 6d]`

- **Origem:** processo · **Categoria:** CI · **Criticidade:** média ·
  **Prioridade:** P1
- **Local:** `release.yml:51-62` (checagem de inventário), ausência da mesma
  checagem em `multiarch.yml`.
- **Problema:** `make inventory` só roda no release: um commit que muda o
  comportamento e não regenera `matrix.md` fica verde em todos os pushes e
  falha (ou pior, é publicado com número errado) na tag. O `bench` não roda em
  lugar nenhum.
- **Contexto:** a checagem foi escrita para o release porque era ali que o
  número aparecia nas notas.
- **Evidência:** `grep -n "inventory" .github/workflows/*.yml` → só
  `release.yml:51-62`.
- **Relacionados:** DEBT-039.
- **Impacto:** documentação (matriz defasada), confiança nos números.
- **Alternativas:** (a) acrescentar `make inventory` + `git diff --exit-code
  docs/compat/` ao job x86-64 do DEBT-039 — custo ~0.
- **Recomendação:** (a).
- **Encerramento:** push com matriz defasada fica vermelho.
- **Resolução (6d):** a mesma etapa do job `x86-64` termina com
  `git diff --exit-code -- docs/compat/matrix.md docs/compat/baseline.txt`: um
  push que mude comportamento sem regerar a matriz falha o check
  (`.github/workflows/ci.yml:48`). Run `52266162724`, commit `1d67512`.

## DEBT-045 — Log de job ilegível e anotação por escape manual [resolvido na 12]

- **Origem:** processo · **Categoria:** CI · **Criticidade:** baixa ·
  **Prioridade:** P3
- **Local:** `multiarch.yml:41-50,92-100,125-139` (`sed 's/%/%25/g'`,
  `tr '\n' '\v'`, `sed 's/\v/%0A/g'`), `release.yml:146-160` (`::error title=...`
  com 700 bytes).
- **Problema:** a única forma de ver a falha no resumo é a anotação, montada com
  escape manual de `%` e de quebra de linha; qualquer caractere novo (ou 700
  bytes excedidos) trunca a mensagem. O log completo do job continua
  inacessível.
- **Contexto:** limitação do ambiente em que estes releases são publicados.
- **Evidência:** as linhas acima; anotações truncadas observadas nas etapas 6/6b.
- **Relacionados:** DEBT-040.
- **Impacto:** diagnóstico.
- **Alternativas:** (a) `upload-artifact` do log + anotação com só a primeira
  linha — custo baixo; (b) manter.
- **Recomendação:** (a) quando o diagnóstico voltar a doer.
- **Encerramento:** falha reproduzível com log completo acessível por artifact.
- **Triagem (etapa 9):** execucao — log do job como artifact (`actions/upload-artifact` com `if: failure()`) no lugar do escape manual. Executável aqui, adiado: a condição exige uma falha reproduzível com o artifact baixado.
- **Fechamento (etapa 12):** os três workflows deixaram de montar a anotação
  com escape manual e passaram a **entregar o log como artifact**. Cada job tem
  o seu, com tudo o que ele escreveu: `x86-64-logs` (`compat.out`),
  `flags-<FLAG>-logs` (`suite.out`), `asan-logs` (`asan.out`),
  `clean-clone-logs` (`clean.out`, que vivia em `$RUNNER_TEMP` e morria com o
  runner), `<arch>-logs` (`apt.out`, `build.out`, `suite.out`, `trace.txt`) e
  `release-verify-logs` (`verify.out`, que cada check do passo de verificação
  agora anexa, mais `dist/SHA256SUMS.txt`). Nenhum `%0A` sobrou nos três
  arquivos. A anotação passou a ser **uma linha** que diz o que falhou e onde
  está o log — `::error::make compat failed; the whole log is the artifact
  x86-64-logs. First failure: not ok 623 - …` — em vez do log inteiro escapado,
  que truncava nos 700 bytes do `release.yml` e em qualquer quebra de linha.
  **Falha reproduzível (a prova exigida):** um commit temporário (`eeae7e02`)
  com um caso que falha de propósito pôs o run `52388311232` vermelho e, junto
  com ele, dois passos de prova no job `x86-64` que **baixam o artifact de volta**
  e comparam com o arquivo do runner (`cmp`): os dois passos terminaram verdes,
  isto é, o artifact é **byte a byte** o `compat.out` que o job escreveu. A
  listagem pela API mostra seis artifacts naquele run — `x86-64-logs` (445 B),
  `asan-logs` (1 258 B), `flags-LUAJIT_DISABLE_LUA52LIB-logs` (1 279 B),
  `flags-LUAJIT_DISABLE_LUA52META-logs` (912 B),
  `flags-LUAJIT_DISABLE_LUA54LIB-logs` (1 052 B) e
  `flags-LUAJIT_ENABLE_LUA55COMPAT-logs` (517 B), todos com digest —; o job
  `clean-clone` passou e por isso não subiu nada, que é o desenho (`if: failure()`
  no `ci.yml`, `always()` no `multiarch.yml` porque ali o `suite.out` do ppc é
  diagnóstico mesmo verde). As anotações daquele run foram lidas pela API de
  check-runs: uma linha cada, nomeando o artifact e a primeira falha. O probe e
  os dois passos de prova foram **removidos no commit seguinte**: a árvore fica
  com a suíte em 622/622 e nenhum caso quebrado. **Limite declarado:** baixar o
  `.zip` do artifact neste ambiente falha como as releases (`gh api
  …/artifacts/<id>/zip` redireciona para
  `productionresultssa9.blob.core.windows.net`, fora da allowlist → `EOF`), então
  a conferência do conteúdo aqui é a que o próprio run fez com `cmp`; a leitura
  humana do artifact é pela interface do run ou por um runner.

## DEBT-046 — Publicação depende de um passo manual não versionado [resolvido na 12]

- **Origem:** processo · **Categoria:** publicação · **Criticidade:** média ·
  **Prioridade:** P2
- **Local:** `docs/releases/README.md` (tabela de estado de publicação).
- **Problema:** a tabela registra "publicado e verificado à mão" para
  `compat-3b`/`compat-4`, e o fluxo normal ainda depende de o autor lembrar de
  criar a release antes do workflow (DEBT-041) e de conferir os anexos depois.
  Não há checklist executável.
- **Contexto:** o processo nasceu manual e foi melhorando a cada etapa.
- **Evidência:** `docs/releases/README.md` linhas da tabela de publicação.
- **Relacionados:** DEBT-041, DEBT-042.
- **Impacto:** publicação (esquecimento), rastreabilidade.
- **Alternativas:** (a) um script `tools/packaging/release.sh` que faz tag,
  push, espera o run e confere os anexos — custo médio; (b) checklist em
  `docs/operations.md` — custo ~0.
- **Recomendação:** (b) nesta etapa (feito), (a) depois do DEBT-041.
- **Encerramento:** release feita seguindo só `docs/operations.md`, sem consultar
  histórico.
- **Triagem (etapa 9):** execucao — publicação sem passo manual; depende de DEBT-041 e da mesma prova de duas releases. Adiado junto.
- **Fechamento (etapa 12):** `docs/operations.md` §4 deixou de ser um resumo com
  pré-requisitos espalhados e virou o **procedimento inteiro**, numerado: passos
  1–6 antes de taguear (árvore limpa, `make compat`, notas com o título de três
  blocos, `readme.lua --write`, commit das notas, `check-deb-versions.sh`),
  7–8 criar a tag e disparar, 9–14 conferir o que foi publicado (run verde, todos
  os passos verdes, título, quatro anexos, tag no **mesmo** commit antes e
  depois, `Version:` do pacote, corpo igual às notas) e 15–17 registrar. Cada
  passo traz o comando e o **resultado esperado**, com a regra "se não bater,
  pare ali"; o que o workflow faz por dentro ficou no fim da seção como
  conferência, e a recuperação de um run vermelho é passo, não rodapé. Decisão
  em ADR-044, que também registra por que **não** é um
  `tools/packaging/release.sh` (o script reimplementaria conferências do `gh`, e
  a diferença entre o que o doc diz e o que o script faz é o defeito que o item
  ataca). **Prova:** a `v2.1-compat55-0.0.13` foi publicada seguindo apenas essa
  lista, de uma árvore limpa, sem consultar ADR nem run anterior — run
  `52388766602` verde, tag `2da41b5` igual no passo 7 e no passo 12, título de
  três blocos, quatro anexos, corpo igual às notas, `Version:
  1:2.1+compat55-0.0.13-1` no `make deb` do passo 13, e
  `check-deb-versions.sh` estendido para listar `0.0.11`, `0.0.12` e `0.0.13` na
  escada da época (antes ele ia de `0.0.10` direto para `0.1.0`, e as três
  versões publicadas no meio não apareciam na prova).

## DEBT-047 — Documentação duplicada e sem porta de entrada única `[corrigido na 6c]`

- **Origem:** processo · **Categoria:** documentação · **Criticidade:** média ·
  **Prioridade:** P1 · **Status:** corrigido
- **Local:** `docs/compat/05-pending.md` (234 linhas, com itens resolvidos e
  "dívidas conhecidas do snapshot base"), `03-state.md` (417 linhas com o mesmo
  conteúdo histórico), `docs/releases/compat-*.md` repetindo tabelas.
- **Problema:** três documentos descreviam o mesmo conjunto de pendências, cada
  um com uma cópia que envelhecia em ritmo próprio — e não havia índice em
  `docs/`, só em `docs/compat/README.md`. Exemplo concreto do custo: a lista de
  "dívidas técnicas conhecidas" da 05 dizia que a cadeia de `__call` era
  limitada a 7 (o limite real é 1 nível) e que o fast path do `UCLO` só existia
  em x86/x64 (existe nos sete back-ends).
- **Contexto:** cada etapa anexava uma seção ao documento da anterior.
- **Evidência:** as duas afirmações acima, verificadas no código e em execução
  (ver "Verificações que não confirmaram débito").
- **Relacionados:** DEBT-023, DEBT-035.
- **Impacto:** manutenção (fonte de verdade ambígua), documentação.
- **Alternativas:** consolidar em um catálogo + um índice, deixando a 05 como
  fila da próxima etapa — feito.
- **Recomendação:** feito (`docs/README.md`, `docs/audit/technical-debt.md`,
  `05-pending.md` reduzido).
- **Encerramento:** feito; cada item aberto tem **um** lugar, e os documentos
  antigos apontam para ele.

## DEBT-048 — Nenhuma verificação automatizada de *clone limpo* `[resolvido na 6d]`

- **Origem:** processo · **Categoria:** CI · **Criticidade:** baixa ·
  **Prioridade:** P3
- **Local:** `.github/workflows/release.yml` (verifica o tarball de fonte
  publicado), nada no CI por push.
- **Problema:** o release já recompila o tarball de fonte e roda a suíte com o
  `.deb` instalado, o que cobre o caminho de publicação. O que não existe é uma
  verificação de que a documentação basta para um clone limpo (o critério desta
  etapa foi cumprido à mão; ver `docs/audit/6c-report.md`).
- **Contexto:** o release é o único ponto onde "fonte publicada" é testada.
- **Evidência:** o passo "Verify the published artifacts" em `release.yml`.
- **Relacionados:** DEBT-044.
- **Impacto:** documentação (deriva entre doc e árvore).
- **Alternativas:** (a) script `tools/ci/clean-clone.sh` que segue só
  `docs/operations.md` numa cópia temporária — custo baixo.
- **Recomendação:** (a) quando a doc de build mudar de novo.
- **Encerramento:** script no CI que falha se a doc não bastar.
- **Resolução (6d):** job `clean-clone` em `.github/workflows/ci.yml:64`: clona
  o commit em diretório vazio, roda exatamente os três comandos de
  `docs/operations.md` §7 (`make`, `make test`, `make inventory`) e falha se a
  árvore não ficar limpa. O transcrito é escrito fora do clone, senão o próprio
  log sujaria a árvore. Run `52266573883` (commit `3a48f27`), `x86-64` e
  `clean-clone` verdes. A verificação manual da etapa 6c continua sendo o
  registro histórico dela (`audit/6c-report.md` §7).
## DEBT-049 — `make deb` depende de tag existente [resolvido na 9]

- **Origem:** processo · **Categoria:** publicação · **Criticidade:** baixa ·
  **Prioridade:** P3
- **Local:** `tools/packaging/make-deb.sh:38`
  (`git describe --tags --abbrev=0 --match 'compat-*'`).
- **Problema:** sem tag, `make deb` falha com mensagem do `git describe`; um
  clone novo (ou um *tarball* de fonte sem `.git`) não consegue empacotar.
- **Contexto:** a versão do pacote vem da tag, que é o que garante
  `2.1.compat6b-1`.
- **Evidência:** `make deb` num clone sem tags → erro do `git describe`.
- **Relacionados:** DEBT-041.
- **Impacto:** manutenção (empacotar sem tag exige argumento).
- **Alternativas:** (a) aceitar `TAG=` obrigatório com mensagem clara — custo ~0.
- **Recomendação:** (a).
- **Encerramento:** `make deb TAG=compat-6b` funciona em árvore sem `.git`.
## DEBT-050 — `test/README.md` e os documentos de etapa divergem do código [resolvido na 9]

- **Origem:** processo · **Categoria:** documentação · **Criticidade:** baixa ·
  **Prioridade:** P1
- **Local:** `test/README.md`, `docs/compat/03-state.md`,
  `docs/compat/05-pending.md`, comentário de cabeçalho de
  `.github/workflows/multiarch.yml:1-20`, comentário de
  `src/lib_base.c:713-724`.
- **Problema:** quatro documentos/comentários descreviam coisas que o código não
  faz mais: o cabeçalho do `multiarch.yml` diz que os dois alvos de 32 bits usam
  `gcc-multilib` com `HOST_CC="gcc -m32"` (hoje é `gcc-i686-linux-gnu`); o
  comentário de `compat_coroutine_reset` diz que `<close>` não existe;
  `05-pending.md` afirma o limite de 7 na cadeia de `__call` e o fast path do
  `UCLO` só em x86/x64.
- **Contexto:** cada etapa mudou o código e atualizou o documento da etapa, não
  os vizinhos.
- **Evidência:** ver as correções no commit desta etapa (lista completa em
  `docs/audit/6c-report.md`).
- **Relacionados:** DEBT-047.
- **Impacto:** documentação (quem confia no texto se engana).
- **Alternativas:** corrigir nesta etapa — feito.
- **Recomendação:** feito.
- **Encerramento:** feito; a verificação de clone limpo (§6 da etapa) passa a
  ser o teste de deriva.

---

# Hipóteses marcadas para investigação

Não entraram na contagem acima; precisam de evidência antes de virar item.

- **H1 — `string.rep` com contagem negativa.** Devolve `""` silenciosamente
  (`string.rep("x",-1)` → `""`). Não foi possível comparar com a 5.4.9 neste
  ambiente (sem interpretador de referência instalado). Se a referência levantar
  erro, vira débito de compatibilidade baixo.
- **H2 — `lj_state_closetbcthread` lê `co->tbcvec` e chama com `L`.** A
  combinação é intencional (o metamétodo roda na thread corrente, DEBT-007), mas
  o caso em que o `__close` da corrotina mexe na pilha de `L` e o laço continua
  lendo offsets de `co` nunca foi exercitado sob ASan.
- **H3 — Causa raiz do SIGILL no ppc.** `0xfc17048e` não é instrução FPU válida
  para o `qemu-ppc` do `debian:bookworm`; a hipótese registrada é limitação do
  emulador (o programa C do sysroot roda), mas não foi provado que o binário
  gerado não contém a palavra por bug de DynASM/backend.
- **H4 — Cobertura de `mips`/`mips64`/`x86`.** Não há comando registrado que
  reproduza a geração de `lj_vm.S` nessas três arquiteturas (DEBT-037); até
  existir, as afirmações da etapa 6b sobre elas são "não verificadas nesta
  auditoria".
- **H5 — `tbc_nonclosable` com `kidx` grande.** O índice do nome usa
  `~(ptrdiff_t)kidx` (DEBT-016); com mais de 2^31 constantes o sinal muda. Não
  reproduzível na prática (limite de constantes por proto é menor), mas não há
  assert.

## DEBT-056 — `x ^ 2` no traço diverge do interpretador `[resolvido na 23]`

- **Origem:** upstream (#1551, relato de 2026-12-07; verificado nesta árvore) ·
  **Categoria:** linguagem (modelo de número) · **Criticidade:** alta ·
  **Prioridade:** P2
- **Local:** `src/lj_opt_fold.c` (`simplify_numpow_k`, o caso `knumright == 2.0`).
- **Problema:** a dobra trocava `x ^ 2` por `IR_MUL`. `pow(x, 2)` e `x * x` não
  são a mesma função: diferem no último bit da mantissa para alguns `x`
  (`123456789` é o do relato), e o interpretador sempre chamou `pow()`. Um laço
  que cruzava o limiar de traço devolvia um valor e a mesma expressão num ponto
  frio devolvia outro.
- **Evidência (antes):** `luajit -Ohotloop=1` com quatro iterações de
  `x ^ 2`: as três primeiras `0x1.b13114b9c51ddp+53`, a quarta (já no traço)
  `0x1.b13114b9c51dcp+53`; o interpretador dá `...51ddp+53` nas quatro. Pela
  sonda: `compiled=0x1.b13114b9c51dcp+53 interpreted=0x1.b13114b9c51ddp+53`.
- **Correção:** a dobra sai. `x ^ 0` e `x ^ 1` ficam, porque são exatas em todo
  `x`, inclusive `NaN` e `inf`.
- **Custo:** `x ^ 2` dentro de traço passa a ser chamada de `pow()`: a mesma
  escolha da etapa 13 para `floor`/`ceil` — o JIT não muda o resultado. `make
  bench` sem regressão fora do ruído (nenhum benchmark do `test/tools/bench.lua`
  usa `^` em laço quente).
- **Encerramento (cumprido na etapa 23):**
  `test/cases/regression/15_pow2_consistency.lua` (4 execuções) fixa o contrato
  "o traço devolve o mesmo bit que o interpretador" para seis entradas, nos dois
  modos de JIT. Contraprova: com a dobra de volta, o caso falha em 2 das 4
  execuções e a sonda imprime o par divergente.
- **Relacionados:** ADR-052, DEBT-054 (mesmo contrato, para `floor`/`ceil`),
  `docs/compat/08-upstream-triage.md` §3.

## DEBT-057 — `int32_t` obsoleto depois de escrita em byte do mesmo union `[resolvido na 23]`

- **Origem:** upstream (#1563, relato de 2026-12-21; reproduzido aqui na
  iteração 58, com o mesmo programa) · **Categoria:** FFI (aliasing) ·
  **Criticidade:** crítica · **Prioridade:** P1
- **Local:** `src/lj_opt_mem.c` (`aa_xref`, a regra de tipos depois da análise
  de deslocamento).
- **Problema:** a análise de aliasing só deixava aliasar **pares de sinalidade
  oposta** (`i8/u8`, `i16/u16`, `int/u32`, `i64/u64`). `int` e `u8` eram
  declarados disjuntos, então depois de `u.word = 0` uma escrita em
  `u.bytes[o]` não invalidava a carga de `u.word`, que era encaminhada do zero
  anterior. O próprio comentário do arquivo dizia que punning por union é
  permitido e força recarga, mas a regra de tipo era aplicada antes de qualquer
  análise de alocação.
- **Evidência (antes):** `FAIL 58 2 65536 0` — iteração 58, deslocamento 2,
  esperado `0x00010000`, obtido `0`; com `-joff`, `PASS`.
- **Correção:** dois acessos **inteiros** de larguras diferentes só são
  descartados quando `aa_cnew()` prova que as alocações diferem; o resto força
  recarga. O par fp/inteiro continua disjunto como antes, e essa metade fica
  declarada em aberto (ver "Fora do escopo", abaixo).
- **Custo:** nenhum no caminho comum (dois acessos do mesmo tipo caem na mesma
  análise de antes). O que muda é o caso de larguras diferentes sobre a mesma
  base não provada: recarga em vez de reuso. `make bench` sem regressão.
- **Encerramento (cumprido na etapa 23):**
  `test/cases/regression/16_union_punning.lua` (4 execuções): o laço do relato
  com 400 iterações e o par `uint64_t`/`uint16_t` na mesma union. Contraprova:
  com a regra antiga, 2 das 4 execuções falham.
- **Fora do escopo, declarado:** punning entre **fp e inteiro** na mesma união
  (`union { double d; int64_t i; }`) continua declarado disjunto quando as bases
  não são a mesma referência — é a mesma família de defeito e o próximo passo
  natural desta análise, não uma correção esquecida.
- **Relacionados:** ADR-052, `docs/compat/08-upstream-triage.md` §3.

## DEBT-058 — fusão de `XLOAD` atravessa chamada C que escreve o mesmo buffer `[resolvido na 23]`

- **Origem:** upstream (#1567, relato de 2026-12-27; reproduzido aqui com
  `modf` da libm, mesmo `1797872` do relato) · **Categoria:** JIT (assembler) ·
  **Criticidade:** crítica · **Prioridade:** P1
- **Local:** `src/lj_asm_x86.h` (`noconflict`, e a fusão de `IR_XLOAD`).
- **Problema:** o assembler funde a carga `IR_XLOAD` no operando da instrução
  que a consome, o que **move a carga para o ponto de uso**. A varredura de
  conflito tratava `IR_CALLS` e `IR_NEWREF` como barreira, mas não `IR_CALLXS`:
  três `modf()` escrevendo no mesmo ponteiro e a soma lia o último valor três
  vezes — `690000` virava `1797872`.
- **Evidência (antes):** `soma 1797872, esperado 690000`; com `-O-fuse` e `-joff`,
  `690000`.
- **Correção:** `IR_CALLXS` entra na barreira de todas as fusões que já tratavam
  chamada Lua, e a fusão de `XLOAD` passa a pedir essa verificação. É mais ampla
  que a sugestão do relator, que mexia só no par `XSTORE`/`CALLXS`.
- **Custo:** uma carga por chamada C deixa de ser fundida quando há chamada
  entre a carga e o uso. `make bench` sem regressão fora do ruído; o caso de
  `modf` é o único do bench tocado, e ele não está lá.
- **Encerramento (cumprido na etapa 23):**
  `test/cases/regression/17_xload_call_fusion.lua` (6 execuções): o programa do
  relato, mais o buffer relido após cada uma de 3000 chamadas. Contraprova: sem
  a correção, 1 das 6 execuções falha (`690000` contra `1797872`).
- **Relacionados:** ADR-052, `docs/compat/08-upstream-triage.md` §3.

## DEBT-059 — `<<`, `>>` e `~>>` não mascaram a contagem no arm e no ppc `[resolvido na 23]`

- **Origem:** upstream (#1560, relato de 2026-12-20; reproduzido no CI do fork
  no `qemu (arm)` e no `qemu (ppc)`) · **Categoria:** JIT (gravador) ·
  **Criticidade:** alta · **Prioridade:** P1
- **Local:** `src/lj_record.c`, o caso `BC_BSHL`/`BC_BSHR`/`BC_BSAR`.
- **Problema:** o VM mascara a contagem com 31 onde o hardware não mascara
  (`LJ_TARGET_MASKSHIFT` é 0 no arm 32 e no ppc, e `vm_arm.dasc` emite
  `and CARG3, CARG3, #31`); `recff_bit_shift()` acrescenta o mesmo BAND para
  `bit.lshift()`; o gravador do bytecode ia direto ao IR shift. O código
  compilado deslocava o valor para fora em contagens de 32 a 63 e discordava do
  interpretador.
- **Evidência (antes, CI):** `qemu (arm)` e `qemu (ppc)`, sonda 1560:
  `x << 32: got 00000000, expected 12345678; x >> 32: ...; x ~>> 32: ...` e as
  três de novo em 33.
- **Correção:** o caminho do bytecode passa pelo mesmo BAND nos alvos onde
  `LJ_TARGET_MASKSHIFT` é 0; nos que mascaram em hardware o folder o remove.
- **Custo:** nenhum nos alvos que mascaram (o BAND é dobrado); nos outros, uma
  instrução `and` por deslocamento não constante — a mesma que o `bit.*` já
  pagava.
- **Encerramento (cumprido na etapa 23):**
  `test/cases/regression/18_shift_mask.lua` (4 execuções): os três operadores
  contra `bit.*` em 0, 1, 7, 31, 32, 33, 63, 64 e -1, mais a contagem constante.
  Contraprova: no CI, a sonda sai `FAIL` no `qemu (arm)` e no `qemu (ppc)` antes
  da correção e `PASS` nos dois depois; no x86-64 o caso é uma verificação vazia.
- **Relacionados:** ADR-052, `docs/compat/08-upstream-triage.md` §3.

## DEBT-060 — estreitamento em modo TOBIT perde constantes fora de int32 [desvio declarado na 26]

- **Origem:** upstream (#1561, relato de 2026-12-20) · **Categoria:**
  desempenho (JIT) · **Criticidade:** média · **Prioridade:** P3
- **Local:** `src/lj_opt_narrow.c` (`narrow_conv_backprop`, o teste
  `lj_num2int_check`), desde `f80b349` (#1411).
- **Problema:** uma constante só é estreitada em modo TOBIT se couber em int32;
  antes qualquer constante inteira que coubesse em int64 era truncada para 32
  bits. Consequência: `bit.tobit(a + 0xd76aa478)` compila para `CONV` + `num
  ADD` + `TOBIT` em vez de um `ADD` inteiro. **Não muda resultado nenhum** — é
  custo.
- **Evidência:** razão entre a versão com constante pequena e a com constante
  grande, medido pela sonda em quatro alvos e em runs repetidos: x86-64
  **1,1×**, arm64 **3,2–3,4×**, arm 32 **1,5–3,9×**, ppc 32 **10,1–11,4×**. A
  variação no arm 32 (2,5×) é aquecimento, não código: o que a medição sustenta
  é a ordem de grandeza e a direção. Nos alvos sem narrowing de número em
  chamada (ppc soft-float do relato) o custo é maior, como o relato dizia.
- **O que falta:** a **decisão** do dono, não a medida. O oráculo de forma de IR
  que esta entrada pedia foi escrito em 2026-12-29 dentro da sonda
  `test/tools/upstream/1561_tobit_gap.lua`: `jit.util.traceir` (nesta árvore
  devolve `m, ot, op1, op2, prev`; opcode em `ot >> 8`, tipo no byte baixo) mais
  os nomes de `jit.vmdef.irnames` (`jit.util.irnames` é `nil` aqui), contando as
  `CONV` da cadeia que alimenta cada `TOBIT`.
- **Medido (2026-12-29, x86-64):** as duas formas **coincidem** — 1 `CONV` em
  cada, 40 × 39 instruções —, o que combina com o 1,1× da tabela de evidência.
  Contraprova em build de rascunho, com o teste anterior ao `f80b349` forçado de
  volta no `lj_opt_narrow.c` (estreitar qualquer constante inteira que caiba em
  int64, truncando para 32 bits): razão de **1,2× para 1,0×**, caso grande de
  **39 para 40 instruções** e o **mesmo resultado** (`-57032416`). Logo, no
  x86-64 a diferença é **custo**, não forma, e a sonda devolve `SKIP` ali.
- **Medido no CI (run `52516502896`):** nos quatro alvos com JIT a forma separa
  os dois casos com os mesmos números — caso pequeno **0 `CONV` / 0 `TOBIT` /
  39 instruções** (a constante é dobrada no `ADD` inteiro) contra caso grande
  **2 `CONV` / 2 `TOBIT` / 40 instruções** em arm64, arm, ppc e riscv64; `SKIP`
  no x86-64 (formas coincidem) e no s390x (alvo sem JIT, sem
  `jit.util.traceir`). Isto é o oráculo que esta entrada pedia, medindo em CI.
- **Encerramento:** o oráculo sai `PASS` nos quatro alvos com JIT e a
  contraprova está feita.
- **Fechamento (etapa 26):** **desvio aceito por ADR-056**, sem implementação. O
  teste que dá o caminho rápido trunca constantes inteiras de int64 para 32 bits:
  invisível no formato da sonda (o `tobit` envolve), mas é a razão de o `f80b349`
  existir. Trocar um custo medido em laço sintético por um risco de resultado
  errado num caminho compartilhado por todo `bit.tobit` não se paga. A sonda fica
  versionada e o `PASS` nos alvos com JIT passa a significar "custo presente,
  aceito". **Reabertura:** caso de resultado errado com constante fora de int32
  numa cadeia de TOBIT, ou custo medido relevante em carga real, com número antes
  e depois e o alvo nomeado.
- **Triagem (etapa 9):** decisao — a correção é de desempenho, mexe no
  estreitamento de todo `bit.tobit`, e o dono ainda não decidiu se o fork paga
  esse risco por um ganho que só aparece em código com constantes de hash. Em
  2026-12-29 a medida ficou pronta (oráculo na sonda + contraprova em rascunho);
  o que falta é só a decisão.
- **Relacionados:** ADR-052, `docs/compat/08-upstream-triage.md` §4.

## DEBT-061 — instrução inválida em traço de laço no arm64 (SIGILL), do upstream #1562 [resolvido na 29]

- **Origem:** upstream (#1562, relato de 2026-12-20; **reproduzido** no job
  `arm64-native` do fork) · **Categoria:** JIT (alocador de registradores,
  arm64) · **Criticidade:** alta · **Prioridade:** P2
- **Local:** `src/lj_asm_arm64.h` — a cópia de `num MUL`/`num ULT` depois de
  LOOP pega o `ALOAD` inteiro do mesmo slot sem `CONV`; o uso em FP põe esse
  ALOAD num FPR (RID 43) e a instrução inteira é codificada com o número 43 num
  campo de 5 bits: `cmp x19, x11, lsr #32` com o bit 21 ligado é codificação
  não alocada, e `mov w11, w11` vira `mvn w11, w11`.
- **Evidência (CI, antes de qualquer correção):** sonda 1562 no `arm64-native`:
  `1 palavra(s) invalida(s)`, entre as rodadas 105 e 224 em três runs (o relato
  diz "6 de 6 execuções, dentro de 250 rodadas"; a nossa cai na mesma faixa).
- **O que falta:** a correção em si. O caminho de investigação que o relato
  deixa pronto é comparar o `ALOAD`/`CONV` antes e depois de LOOP; a sonda
  (varredura de `tracemc` procurando o padrão de instrução não alocada) já está
  versionada e roda no CI a cada push.
- **Medição (etapa 27):** a sonda passou a anotar, no CI, o traço que reprovou e
  a palavra inválida. No `arm64-native` de `c369b590`: `primeira palavra
  0xeb6b827f no traço 2, +1132 de 1580 bytes`, num traço de **170 ins**
  (`ABC 18, ALOAD 19, AREF 19, CONV 14, FLOAD 21, HLOAD 1, HREFK 1, HSTORE 2,
  MUL 6, MULOV 4, TNEW 2, UGT 2, ULT 2`; 42 NUM contra 74 INT) — o `MULOV`/`ULT`
  do relato, com o `ALOAD` inteiro e o `CONV` no meio. A rodada da primeira
  palavra varia entre os runs (24, 29, 77), como o relato previa: as penalidades
  de aborto do `jit` são aleatórias, então o traço que sai errado muda de forma.
- **Instrumentação (etapa 27):** `test/tools/upstream/irshape.lua` lê o IR
  (`jit.util.traceir` + `jit.vmdef.irnames`) e desmonta o `mcode` com o
  decodificador de `src/jit/dis_<arch>.lua`; o `run.sh` e o `multiarch.yml`
  levam esse bloco para uma anotação do check, que é o único caminho de volta
  deste ambiente (o log do job e os artefatos voltam `EOF` daqui).
- **Medição (etapa 28) — o que este defeito *não* é.** Com o arm64 local sob
  qemu-aarch64 (build musl estático), a sonda reprova igual ao CI: `primeira
  palavra 0xeb6b827f`, `+1132 de 1580 bytes`, traço 2 ou 4, com a rodada da
  primeira falha variando de 18 a 213 em oito execuções — e numa delas as 400
  rodadas passaram, o que confirma que o traço culpado depende do hashing do
  processo (ASLR), não de um caminho fixo. A correção do #1564 (ADR-057) **não**
  muda nada aqui: com e sem ela a sonda reprova nas mesmas rodadas e com a mesma
  palavra. São dois furos, no mesmo arquivo.
- **Decodificação da palavra (etapa 28):** `0xeb6b827f` cai na classe
  *add/subtract (shifted register)* com `sf=1`, `op=SUB`, `S=0`, `Rm=11`,
  `imm6=32`, `Rn=19`, `Rd=31` e o **bit 21 ligado** — campo que essa classe exige
  zero, logo instrução não alocada. É a assinatura da hipótese já registrada
  acima (um número de registrador de 5 bits escrito num campo que não é dele):
  com `Rd=31` o destino é `xzr`, o que não existe no IR.
- **Onde não está (etapa 28):** um build com varredura da palavra inválida depois
  de **cada** `asm_ir()` e do bloco inteiro ao fim do laço não a encontra. Sobram
  as regiões que não passam por `asm_ir()`: a cabeça e a cauda do traço
  (`asm_tail_*`) e os remendos de fim de assemblagem (`asm_mcode`/`patchtgt`).
  É a alça da próxima rodada, e ela é curta: basta estender a varredura para o
  bloco já remendado e descer até a instrução de origem.
- **A alça da etapa 28 estava errada (etapa 29):** a palavra **é** emitida por
  um `asm_ir()`, só que a faixa que a instrumentação registrava por IR ficava num
  dos dois passes do `lj_asm_trace()` (o traço é remontado quando o IR cresce) e
  a varredura do passe final apontava para o mapa do passe anterior. Estendida a
  varredura ao bloco já remendado (`T->mcode .. T->mcode + T->szmcode`, depois de
  `asm_tail_fixup()` e `asm_mcode_fixup()`) **e** anotando o IR no ponto da
  emissão (`emit_nm()` com `as->curins`), a palavra sai com dono:
  `EMITNM curins=105 op=66 ai=eb40801f rn=19 rm=43 w=eb6b827f`. `op=66` é
  `IR_ALOAD`, `ai=eb40801f` é `A64I_CMPx | A64F_SH(A64SH_LSR, 32)` — a guarda de
  tipo de `asm_ahuvload()` — e `rm=43` é `d11`, um registrador de FPR.
- **Mecanismo (etapa 29):** depois do LOOP a cópia de um `num MUL`/`num ULT` cita
  o `ALOAD` inteiro do mesmo slot sem `CONV` (o defeito de origem, DEBT-067). O
  uso em FP aloca esse ALOAD em `d11` (RID 43) e `asm_ahuvload()` recebe
  `dest = 43` com tipo `IRT_INT`: a carga e a guarda de tipo, que são de GPR,
  saem com o número 43 nos campos de 5 bits. `A64F_M(m)` é `(m << 16)` sem
  máscara, então o sexto bit do 43 cai no **bit 21** da palavra, que separa a
  forma estendida da forma com deslocamento — daí `cmp x19, x11, lsr #32` com o
  bit 21 ligado, e o `mov w11, w11` que vira `mvn w11, w11`.
- **Correção (etapa 29):** `asm_ahuvload()` reconhece que a carga está num
  registrador de FP e emite o caminho que faltava — carga em GPR de rascunho e
  `FCVT_F64_S32` para a FPR, que é a conversão que o IR não trouxe — ADR-058.
  Para tipo que exige GPR e não é inteiro (`addr`, `nil`, `pri`), o traço é
  abortado com `LJ_TRERR_BADRA` em vez de emitir palavra não alocada.
- **Prova (etapa 29):** build arm64 local (musl estático) sob qemu-aarch64. Antes
  da correção o caso novo reprova com `1 palavra inválida` (binário de `b2f0e11`,
  guardado para a contraprova); depois, sonda 1562 **`PASS` em 400 rodadas** em
  quatro execuções e o caso
  `test/cases/regression/22_arm64_int_aload_fp.lua` verde nas duas variantes do
  runner (`on`/`off`; a varredura só roda com o compilador ligado). O caso tem
  dois oráculos: varredura de todas as traces formadas e comparação do programa
  do relato compilado contra interpretado, 14 chamadas × 200 rodadas.
- **Raiz ainda aberta:** o `CONV` que falta na cópia de slot depois do LOOP é do
  gravador de traço, não do back-end, e fica no DEBT-067 com sonda. A correção
  acima faz o valor sair certo (a conversão é a que o IR pedia); o DEBT-067 é
  sobre o IR sair mal tipado, que é o que produz o `ALOAD` em FPR.
- **Encerramento (cumprido na 29):** a sonda 1562 sai `PASS` — no arm64 local
  agora, e no `arm64-native` do CI a partir do push desta etapa; o caso está em
  `test/cases/regression/` e a sonda já está no `GATE` de
  `test/tools/upstream/run.sh` (`make upstream-gate`).
- **Triagem (etapa 9):** bloqueio — reproduz, mas a verificação depende do
  runner arm64; não há arm64 neste ambiente de trabalho.
- **Relacionados:** ADR-052, DEBT-062 (mesmo arquivo), `08-upstream-triage.md` §4.

## DEBT-062 — aritmética inteira errada em laço no arm64, do upstream #1564 [resolvido na 28]

- **Origem:** upstream (#1564, relato de 2026-12-22; **reproduzido** com os
  mesmos números) · **Categoria:** JIT (alocador de registradores, arm64) ·
  **Criticidade:** alta · **Prioridade:** P2
- **Local:** `src/lj_asm_arm64.h`, alocação de registradores de um laço com 14
  locais inteiros em pressão.
- **Problema:** a função do relato devolve `1360457` compilada e `2042242`
  interpretada; comentar `v14` (o local que cria a pressão) faz a diferença
  desaparecer, o que aponta para a alocação, não para a aritmética.
- **Evidência (CI):** sonda 1564 no `arm64-native`:
  `compilado 1360457 ~= interpretado 2042242` — os números exatos do relato.
- **O que falta:** a correção — feita na etapa 28, ver o fecho deste item.
- **Medição (etapa 27):** o IR do traço que reprova é **diferente do x86-64**, e
  é isso que explica por que o defeito só aparece lá. No x86-64 o traço começa
  no corpo do laço, com os catorze locais já como `num` (49 NUM, nenhum
  `ADDOV`): 63 ins. No arm64 ele começa na entrada do laço, com os locais ainda
  inteiros, e o estreitamento dispara: **70 ins** com `ADDOV 18, SUBOV 10,
  PHI 14, RENAME 13` e 55 INT — o caminho inteiro, com verificação de estouro,
  que o x86-64 nem constrói. mcode de 564 bytes, laço a partir de +324.
- **Achado da desmontagem (etapa 27) — a instrução, com a conta fechada:** no
  alto do laço o arm64 materializa a constante 681854 em `w28` (`mov w28, #26494`
  + `movk w28, #10, lsl #16`) e deriva as outras treze dela, cada uma no seu
  registrador (`sub w27, w28, #2058` = 679796, `add w26, w28, #9` = 681863, ...).
  O corpo depois escreve valores por cima desses registradores. Duas instruções,
  com oito bytes entre elas:

  ```
  subs  w27, w27, w23      ; IR[34]: v12 = 679796 - v7, destino w27
  add   w23, w27, #1676    ; IR[35] precisa da constante 681472: 679796 + 1676
  ```

  A segunda é `emit_kdelta()` (`src/lj_emit_arm64.h`) materializando 681472 a
  partir de um registrador que ela acredita ainda valer 679796 — e que a
  primeira acabou de trocar por v12. A conta fecha: com v12 = −1989 na última
  iteração, o adendo vira `−1989 + 1676 = −313` em vez de `681472`, e
  `v9 = v8 + adendo` sai `1360457` em vez de `2042242`, que é exatamente a
  diferença medida (`−681785`).
- **Localizador (etapa 27), a mesma medida por variável:** compilado contra
  interpretado no mesmo processo, três variáveis divergem e as outras dez
  concordam — `v5: 1541` contra `−680244` (`+681785`), `v6: −174` contra
  `−680749` (`+680575`), `v9: 1360457` contra `2042242` (`−681785`). `v5` e `v6`
  são jusante do `v9` errado (`v6 = 681828 − v9`, `v5 = v6 + 680170`); a raiz é
  o `v9`.
- **Onde está o furo (etapa 27, a corrigir):** `emit_kdelta()` cria um **uso
  implícito** do registrador da constante — uma leitura que não existe no IR e
  que o alocador não vê. A alocação caminha do fim para o começo (a emissão
  prepõe instruções), então quando IR[35] é emitida a constante 679796 ainda
  está viva, e quando IR[34] é emitida o destino dela é o próprio registrador da
  constante (reuso de operando que morre — correto em si, `subs` lê e depois
  escreve). O que fica errado é o que já foi emitido: a leitura implícita cai
  *depois* da escrita, em ordem de execução. É a mesma família do #1562.
- **Medida seguinte (etapa 27):** o registrador de constante já foi localizado;
  falta o ponto em que o alocador o entrega como destino. A alça existe e é
  conhecida: `-DLUAJIT_DEBUG_RA` (`ra_dprintf` em `src/lj_asm.c`) imprime
  `alloc`/`rename`/`spill` por instrução, e um build do runner arm64 com essa
  macro, rodando a sonda 1564, mostra a ordem exata. O localizador que a sonda
  ganhou (a mesma função devolvendo os catorze valores) continua sendo lido
  quando o oráculo reprova: ele não substitui o oráculo, porque outra forma de
  saída pode mudar o traço.
- **Causa (etapa 28) — o furo, com o alocador no circuito.** O registrador de
  destino de IR[34] é tomado primeiro (`ra_dest`, em `asm_intop()`), com o
  registrador de constante do laço recém-liberado; a constante 679796 é então
  alocada **no mesmo** registrador, como operando da mesma instrução — legítimo
  para uma instrução de três operandos, que lê antes de escrever. O que sobra
  errado é a leitura **implícita** de `emit_kdelta()` para IR[35], que é emitida
  antes e executa depois. A instrumentação de um build arm64 local
  (`-DLUAJIT_DEBUG_RA` + um `fprintf` em `emit_kdelta()`) mostra os dois lados:
  `alloc K013 x27`, `remat K019 x23` e `KDELTA rd=23 k=681472 base=27 ref=32755
  iskref=0 kx=679796`. Um primeiro remédio — gravar o custo do destino em
  `ra_dest()` — **não** resolve, porque a alocação da constante vem depois e
  sobrescreve o custo: o que falta não é o custo, é o aviso de que o registrador
  vai ser escrito.
- **Correção (etapa 28):** `ASMState.hazard` guarda o registrador que a instrução
  em assemblagem escreve (posto em `ra_dest()`, zerado por instrução em
  `lj_asm_trace()`) e `emit_kdelta()` recusa essa base — ADR-057. Sem ela, a
  derivação cai na materialização completa, que é sempre correta.
- **Prova (etapa 28):** sonda 1564 sob qemu-aarch64 com build local: antes
  `compilado 1360457 ~= interpretado 2042242` (idêntico ao CI e ao relato, em
  0,23 s), depois `compilado 2042242 == interpretado 2042242`; mcode do traço
  **564 bytes, laço a partir de +324**, o mesmo tamanho de antes. O caso
  `test/cases/regression/21_arm64_kdelta_dest.lua` falha sem a correção com
  `expected 2042242, got 1360457` e passa com ela (4/4 no arm64, 4 pulos no
  x86-64). Suíte x86-64: **830 execuções, 826 verdes, 4 pulos**.
- **Upstream:** o defeito **não é do fork**. `src/lj_emit_arm64.h` é idêntico ao
  `v2.1` (`b82d612`), `src/lj_asm.c` difere em onze linhas que não tocam a
  alocação (o encaixe dos back-ends de RISC-V e s390x) e o `ra_dest()` é o do
  upstream: o `v2.1` em arm64 tem o mesmo furo. A correção é deste fork.
- **Fechamento (etapa 28):** sonda verde e promovida a **gate**
  (`make upstream-gate`, sem `|| true` nos jobs arm64 e qemu do
  `multiarch.yml`), caso na suíte e correção versionada. Sem release: é correção
  de defeito de runtime, entra no próximo ciclo de release.
- **Triagem (etapa 9):** bloqueio — precisa do runner arm64.
- **Relacionados:** ADR-057, DEBT-061, `08-upstream-triage.md` §4.

## DEBT-063 — cópia de struct por referência não fica ancorada durante a chamada, do upstream #1565 [resolvido na 30]

- **Origem:** upstream (#1565, relato de 2026-12-23; **reproduzido** no arm64
  Linux do CI) · **Categoria:** FFI (ABI, ancoragem) · **Criticidade:** alta ·
  **Prioridade:** P2
- **Local:** `src/lj_ccall.c` (`ccall_set_args`, a cópia que a ABI de arm64 e
  Windows x64 passa por referência).
- **Problema:** a cópia não tem referência de lugar nenhum; se a função C chamar
  de volta o Lua e o GC rodar, a cópia é coletada enquanto o chamado ainda a
  usa. No arm64 SysV e no Windows x64 structs grandes vão por referência, então
  a ABI é o gatilho.
- **Evidência (CI):** sonda 1565 no `arm64-native`:
  `100 de 100 chamadas viram o argumento mudar` (a sonda compila
  `1565_struct_ref.c` e passa o `.so` para o Lua).
- **O que falta:** ancorar a cópia pelo tempo da chamada. O desenho não está
  decidido: um campo novo em `lua_State` (caro e com barreira de GC) contra uma
  âncora no frame do próprio C (por exemplo empurrar a cópia para a stack do
  intérprete enquanto a chamada durar). É decisão de desenho, não de digitação.
- **Estimativa (etapa 29):** [`debt063-estimate.md`](debt063-estimate.md) mede as
  duas. A âncora no `lua_State` custa **+8 B por thread** (`sizeof(lua_State)` de
  128 para 136 B), 3 escritas por argumento por referência, toca quatro arquivos
  e **não** atende chamada aninhada nem o erro no meio sem virar pilha (campo
  único é sobrescrito pela chamada de dentro; no `longjmp` a âncora vaza até a
  próxima chamada). A âncora na pilha da chamada custa **0 B fixos**, 2 escritas
  por argumento, atende os dois de graça e reaproveita o que a struct de retorno
  já faz (`setcdataV(L, L->top++, cd)`); os pontos de integração são o índice do
  retorno em `ccall_get_results()` (`L->top-1`), a margem de `LJ_STACK_EXTRA`
  (8 slots) e a reserva dos slots antes do laço. A variante de copiar para o
  `CCallState` (o caminho que o x64 SysV já usa) elimina o objeto do GC mas
  impõe um teto de tamanho — regressão que só se aceita com medição. Falta
  medir: margem real de pilha, tempo e chamada aninhada.
- **Correção (etapa 30):** a cópia é ancorada na pilha de valores do Lua, com o
  mesmo `setcdataV(L, L->top++, cd)` que a struct de resultado já usava —
  `ccall_refcopy()` em `src/lj_ccall.c`, chamada pelas oito ocorrências de
  `rp = cdataptr(lj_cdata_new(cts, did, sz))` nas cinco convenções.
  `ccall_set_args()` reserva `nargs + 1` slots com `lj_state_checkstack()` antes
  de capturar `top`; `lj_ccall_func()` guarda `otop` e restaura
  `L->top = otop + (pushed ? 1 : 0)`; `ccall_get_results()` recebe o slot do
  resultado em vez de usar `L->top-1` — ADR-059.
- **Prova (etapa 30):** no arm64 local (musl estático sob qemu, com as funções da
  sonda linkadas no binário, porque o build estático não carrega `.so`), a sonda
  1565 foi de **100 de 100** chamadas com o argumento mudado para **0 de 100**; a
  sonda nova `1565_nested_ref.lua` foi de **100 de 100 externas** (e 0 internas)
  para **0 e 0** — é o caso com duas cópias vivas, que a opção de âncora única
  não cobriria. As duas entraram no `GATE` do `run.sh`, junto com a 1562, que
  faltava lá desde a etapa 29, e o gate passou a compilar a biblioteca da 1565
  no modo `--gate` (antes pulava por não compilar). Suíte x86-64: **834
  execuções, 826 verdes, 8 pulos**; arm64 local: 803 testes, 775 verdes, 25
  pulos, 3 falhas de ambiente declaradas.
- **Custo medido:** margem de pilha no ponto da chamada — mínimo **25 slots**
  (x86-64, 10 frames Lua) contra a garantia de projeto de 8, e 53 no arm64 com
  uma struct por referência; tempo — **782–784 ns** por chamada antes e
  **792–799 ns** depois (arm64 sob qemu, melhor de 5 execuções de 200 000), ou
  ~1,3%, dentro do ruído. A primeira versão media +68 ns e o custo era
  `ctype_rawchild()` no caminho quente, não o mecanismo: virou parâmetro de saída
  de `ccall_set_args()`.
- **Encerramento (cumprido na 30):** sonda verde no arm64 e no gate do CI; no
  Windows x64 fica declarado sem verificação (não há runner), como previsto.
- **Triagem (etapa 9):** bloqueio — reproduz no arm64 do CI, mas a correção
  depende de decisão de desenho.
- **Relacionados:** ADR-052, DEBT-058 (outro caso de memória que a chamada
  toca), `08-upstream-triage.md` §4.

---

## DEBT-064 — o back-end de RISC-V 64 é código importado e não acompanha o upstream sozinho [rotina de revisão na ADR-065]

Revisão por release implementada em `test/tools/audit/rv64_review.sh`. Critérios e teste negativo na ADR-065.

- **Origem:** fork (entra com o item 12a, ADR-054) · **Categoria:** manutenção de
  porte · **Criticidade:** baixa · **Prioridade:** P3
- **Local:** `src/vm_riscv64.dasc`, `src/lj_asm_riscv64.h`,
  `src/lj_emit_riscv.h`, `src/lj_target_riscv.h`, `dynasm/dasm_riscv.lua`,
  `src/jit/dis_riscv*.lua` e os encaixes em `lj_ccall.c`/`lj_ccallback.c`.
- **Problema:** o porte veio do `plctlab/LuaJIT` por cherry-pick (21 commits,
  autoria preservada) e não tem sincronização automática com esta árvore nem
  com a origem. Toda mudança de bytecode, de moldura ou de ABI passa a ter
  **nove** VMs para conferir em vez de oito, e o alvo novo é o único que a
  suíte exercita apenas sob emulação.
- **Evidência:** verde de referência do alvo: run `52502715603` (suíte
  804/804 e `make ffiabi` 16/16 no convidado). O que **não** existe: hardware,
  runner hospedado, número de desempenho, e qualquer prova de que o back-end
  acompanha o upstream da origem a partir de `2c509ee6`.
- **O que falta:** não é correção — é procedimento. Uma rodada por mudança de
  bytecode confere o `make rv64vm` (que falha se o `vmdef` não fechar os 108
  opcodes) e a suíte no `qemu-riscv64` do CI, que já é bloqueante; o que falta é
  alguém decidir se, e quando, sincronizar com a origem.
- **Encerramento (proposto):** uma das duas: (a) o dono decide que o porte
  **não** acompanha a origem, e aí este item fecha como decisão registrada; ou
  (b) existe uma rotina de sincronização (mesmo manual, uma vez por release)
  com o critério de aceite da 12a — suíte e `ffiabi` verdes no convidado.
- **Triagem (etapa 9):** decisao — não há defeito reproduzível; o custo é de
  manutenção e a escolha é do dono.
- **Relacionados:** ADR-054, `09-riscv64-port.md` §4, DEBT-040 (o outro job de
  arquitetura que não é gate cheio).

---

## DEBT-065 — o s390x não tem callbacks do FFI e a metade C→Lua da ABI não é verificada

Decisão pendente. Alternativas e diferencial com Lua 5.3.6, 5.4.9 e 5.5.1 na ADR-065.

- **Origem:** fork (entra com o item 12b, ADR-055) · **Categoria:** linguagem
  (ABI) · **Criticidade:** média · **Prioridade:** P2
- **Local:** `src/vm_s390x.dasc` (`->vm_ffi_callback`, stub "NYI On
  big-endian"), `src/lj_ccallback.c` (sem `CALLBACK_MCODE_HEAD` para o alvo, logo
  `CALLBACK_MAX_SLOT == 0`), `src/lj_errmsg.h` (mensagem própria desde
  `f362f52`), `test/tools/ffi/abi.lua` (dois `SKIP`), `test/harness.lua`
  (`ffi_callbacks`), `test/cases/regression/19_ffi_call_abi.lua`.
- **Problema:** `ffi.cast("long (*)(long, …)", function … end)` falha com "no
  support for callbacks on this architecture". A direção **L→C** da ABI funciona
  (14 verificações do `make ffiabi`, structs por valor incluídos); a direção
  **C→Lua** não existe no alvo, e portanto não é verificada — nem pelo gate nem
  pela suíte.
- **Evidência:** sonda do convidado, anotação do run `52511046588`
  (`test/tools/diag/s390x.lua`, arch=s390x): `ffi callbacks: ausentes neste alvo
  -- no support for callbacks on this architecture`; suíte do alvo: **5 pulados**
  com o motivo "this architecture has no FFI callback trampoline" (o job publica
  a contagem por motivo desde `6e8c0e7`). Antes de `f362f52` o mesmo caminho
  morria com "too many callbacks" e a sonda de ABI saía com código 2, sem
  `verdict: FAIL` — três rodadas de diagnóstico para chegar à causa.
- **Impacto:** um programa que passa uma função Lua para uma C library que
  guarda o ponteiro (qsort, callbacks de evento, `libuv`) **não roda** no s390x.
  Ele falha cedo e com mensagem clara, que é o mínimo; o que não existe é
  suporte.
- **O que falta:** o trampolim. No x86-64 ele é gerado copiando bytes de
  `lj_vm_ffi_callback` e remendando o slot; no arm64 montando três instruções.
  No s390x seria: moldura de `->vm_ffi_callback` (salvar voláteis, apontar
  `CTState`), o slot vindo num registrador, e a volta por `->cont_ffi_callback`.
  É assembler de verdade, verificável só sob emulação.
- **Encerramento (proposto):** uma das duas: (a) o trampolim existe, o `make
  ffiabi` do alvo imprime `16 checks, 0 failed, 0 skipped` e o
  `19_ffi_call_abi.lua` perde o portão `H.needs("ffi_callbacks")` (as 5 execuções
  voltam a contar no convidado); ou (b) o dono decide que o alvo **não** terá a
  direção C→Lua, e aí a ausência fica documentada como decisão e o `ffi.cast`
  continua recusando com a mensagem atual. Em nenhum dos dois casos o item fecha
  por "o tempo passou".
- **Triagem (etapa 9):** decisao — a lacuna está declarada, medida e com erro
  nomeado; o que falta é escolher entre escrever o trampolim e retirar o suporte.
- **Relacionados:** ADR-055, `10-s390x-port.md` §2 e §4, DEBT-066 (a outra
  divergência do mesmo alvo), DEBT-064 (manutenção do back-end importado).

---

## DEBT-066 — `math.floor`/`math.ceil` perdem o sinal do zero no s390x

Decisão pendente. Alternativas e diferencial com Lua 5.3.6, 5.4.9 e 5.5.1 na ADR-065.

- **Origem:** fork (medido no item 12b) · **Categoria:** linguagem ·
  **Criticidade:** média · **Prioridade:** P3
- **Local:** `src/vm_s390x.dasc`, macro `vm_round` (`fidbra f0, mask, f0, 0` com
  máscaras 7/6/5 para `floor`/`ceil`/`trunc`).
- **Problema:** o s390x difere do x86-64 do fork. A atribuição anterior
  de zero negativo à Lua 5.4/5.5 estava incorreta. Para reproduzir, execute
  `lua -e 'print(1/math.floor(-0.0), 1/math.ceil(-0.5))'`.
  Lua 5.2.4 e o fork x86-64 imprimem `-inf -inf`. Lua 5.3.6, 5.4.9 e 5.5.0
  imprimem `inf inf` e retornam zero inteiro nas duas operações. Na 5.4.9,
  `math_floor` e `math_ceil` usam `pushnumint` em `lmathlib.c`.
- **Evidência:** sonda do convidado, anotação do run `52511046588`
  (`test/tools/diag/s390x.lua`, arch=s390x):

  ```
  floor/ceil: 1/floor(-0.0)=inf 1/ceil(-0.5)=inf (x64: -inf -inf)
  floor: -1.5=-2 -0.5=-1 -0.0=0 0.0=0 0.5=0 1.5=1 2.0=2
  ceil:  -1.5=-1 -0.5=0 -0.0=0 0.0=0 0.5=1 1.5=2 2.0=2
  ```
- **Segundo sintoma, mesma forma, causa não provada:** `1/(0*-1)` dá `+inf` no
  alvo e `-inf` no x86-64, isto é, um resultado zero negativo também se perde num
  caminho aritmético. **Não** está provado que seja a mesma causa do `fidbra`;
  antes de juntar os dois é preciso uma sonda que separe "o valor virou `+0.0`"
  de "o valor virou o inteiro 0".
- **Impacto:** baixo em código real e alto em contrato: a diferença é invisível
  até alguém dividir por um arredondamento, que é justamente onde o sinal do zero
  importa. O caso `regression/13_math_round_sign.lua` continua verde porque ele
  pina *traço = interpretador* (o defeito do DEBT-054), não um valor absoluto —
  no s390x não há traço, e a comparação é trivialmente satisfeita.
- **Isolamento no PR #13:** em `math_round`, depois de `vm_round`, o
  `cfdbr` converte o resultado representável em inteiro e `fff_resi`
  aplica `setint`. Zero inteiro não distingue sinais. Uma mudança apenas
  no helper não preservaria o sinal através dessa conversão.
  `test/tools/round_zero.c` compara o retorno direto dos helpers com o
  valor e a tag interna após a chamada Lua. Inclui `floor(0.5)` como
  controle positivo. Em x86-64 os três resultados são doubles com sinais
  negativo, negativo e positivo. A sonda roda no job s390x do multiarch.
- **Triagem (etapa 9):** decisao — escolher entre uniformidade com x86-64
  e o zero inteiro das referências 5.3 a 5.5. A sonda não impõe política
  de sinal. Não extrapolar a medição de arredondamento para multiplicação.
- **Relacionados:** `10-s390x-port.md` §4, DEBT-065, DEBT-054 (o caso que pina
  traço = interpretador e que **não** pega este defeito).

---

---

# Verificações que não confirmaram débito

Registradas para não serem refeitas.

| item declarado | verificação | resultado |
|----------------|-------------|-----------|
| "fast path do `UCLO` só em x86/x64" (`05-pending.md`) | `grep -n "case BC_UCLO" -A12` nos sete `.dasc` | **falso**: os sete comparam `openupval \| ntbc` e pulam `lj_state_close` (`vm_arm.dasc:3637-3652`, `vm_arm64.dasc:3096-3112`, `vm_ppc.dasc:4692-4707`, `vm_mips.dasc:4152-4167`, `vm_mips64.dasc:4372-4387`, `vm_x86.dasc:4449-4464`, `vm_x64.dasc:3785-3800`) |
| "cadeia de `__call` limitada a 7" (`05-pending.md`) | 10 profundidades nos dois binários (fork e base) | **falso e herdado**: profundidade 1 funciona, ≥2 falha em ambos; é o desenho da 5.1/5.2, e a 5.5 pede 15 (matriz `LUA55-CALL-CHAIN` ABSENT está correta) |
| "`#cdata` falha neste snapshot, embora o upstream suporte VLA" | `#ffi.new("int[4]")` e `#ffi.new("int[?]",4)` com o binário da base e com o do fork | **herdado do upstream** (os dois falham): o FFI do LuaJIT 2.1 não define `__len` para cdata; `ffi.sizeof` funciona. Sem impacto de compatibilidade (a 5.4 não tem cdata) |
| "`debug.getuservalue` só aceita tabela" | `debug.setuservalue(newproxy(), 42)` | confirmado o PARTIAL (DEBT-029) |
| "`ipairs` com `__index` faz segfault" (etapa 4) | o código atual não tem o desvio: não há como reproduzir | **não reproduzido**: a tentativa foi revertida, o comportamento é o de 5.1 (DEBT-005) |
| `__gc` em tabela silencioso | `setmetatable({}, {__gc=…})` + `collectgarbage()` duas vezes | confirmado (DEBT-033) |
| `math.maxinteger` ausente por decisão | `math.maxinteger` → `nil`; ADR-017 | confirmado como decisão, não como débito |

---

# Ordem recomendada

Aberto na 7: **DEBT-053** (crítico, P1: `<close>` em laço quente com o JIT
ligado derruba o processo — primeira coisa depois da release), DEBT-051
(checagem de runtime de `global` já definido, ADR-027, mantida com custo
medido), DEBT-052 (nome da função nas mensagens de argumento, aberto na parte 2
de `table.create` mas anterior à etapa), DEBT-038 (falta `make bench` no CI).

Feito na 6c: DEBT-021/023/047/050 (contagens, catálogo, porta de entrada,
comentários). Feito na 6d: DEBT-001 (bytecode), DEBT-039/044 (suíte x86-64 e
matriz por push), DEBT-040 (ppc visível), DEBT-048 (clone limpo no CI),
DEBT-024 (flags com pulo declarado + job por flag), DEBT-025 (`make asan` + job).

Fila antes da etapa 7: **vazia** — os dois itens baratos e bloqueantes (DEBT-024,
DEBT-025) fecharam, e o P1 que restava era o DEBT-001. O que sobra é P2/P3 e
depende de etapa ou de hardware.

## DEBT-067 — o copy-substitution do laço reemite `num` sobre operando `int` sem o CONV, do upstream #1562 [resolvido na 34]

- **Resolução (cumprida na 34):** `loop_unroll()` (`src/lj_opt_loop.c`) reemite
  cada instrução com `ir->ot` — o tipo **original** — e os operandos
  **substituídos**, e só conserta instabilidade de tipo do *resultado* de
  dependência carregada pelo laço. Um operando que a substituição devolvia como
  `int` sob uma instrução `num` era emitido cru: o par que mente sobre si mesmo,
  e no arm64 o `int ALOAD` acabava num registrador de ponto flutuante — o
  `signal 11` do #1562. A correção revalida o tipo do operando na reemissão e
  emite o `CONV NUM_INT` que falta (`IR_CONV` fica de fora, é a única que recebe
  `int` e devolve `num` de propósito). **Medição:** a varredura por estágio
  mostrou o par inexistente no fim do registro e no `dce` e presente a partir do
  `lj_opt_loop`, com o gravador fora de causa (run `52619042891`); depois da
  correção a sonda `1562ir` fica **vazia nos cinco alvos com JIT** — arm64 266
  traços, arm 289, riscv64 295, ppc 285, loongarch64 293, s390x `SKIP` — e no
  x86-64 a suíte fecha 842/834/0/8, `test/tools/rounds.lua` dá 300 rodadas
  compilado×interpretado com 0 divergências e o `make bench` best-of-5 (mediana
  de 3 execuções) não piora: laço numérico 13,83 → 13,03 ms, divisão inteira
  1,36 → 1,32, `compile small chunk` 6,61 → 6,22. A sonda entrou no `GATE` do
  `test/tools/upstream/run.sh`, então é a primeira coisa que reprova o job se a
  forma voltar.
- **Nota de histórico (consulta do dono ao DeepWiki com Codemap sobre
  `LuaJIT/LuaJIT`, durante a investigação):** um `ALOAD` como operando de uma
  instrução `num` **sem `CONV` é legal** quando o TRef já carrega a tag
  `IRT_NUM` — quem decide é a tag embutida no TRef, não o opcode que produz o
  valor — e em `lj_record_idx` o tipo nasce do valor observado
  (`itype2irt(oldv)`). Isso é **compatível** com a causa medida aqui e a
  confirma: no registro a tag estava certa (é por isso que a checagem dentro de
  `lj_opt_narrow_arith` não dispara e a asserção de slot não pega nada); a
  divergência nasce **depois** do registro, no desenrolamento do laço, que
  reemite com o tipo da instrução e o operando substituído. A correção poderia
  preservar a tag; optou por materializar o `CONV`, que é equivalente em
  resultado e torna o IR legível pelo assembler de todos os alvos.
- **Origem:** upstream (#1562; a raiz que a correção do DEBT-061 contorna) ·
  **Categoria:** JIT (gravador de traço) · **Criticidade:** média ·
  **Prioridade:** P2
- **Local:** a cópia de slot que fecha a volta do laço (`lj_record.c`, o caminho
  de `LOOP`/`RENAME` que reaproveita o IR do início do laço) e o que o
  `lj_asm.c` faz com ela. Depois do LOOP, uma cópia de `num MUL`/`num ULT` passa
  a citar o `ALOAD` **inteiro** do mesmo slot, sem o `CONV` `num.int` que o uso
  em ponto flutuante pede. O dump do relato mostra a forma:

  ```
  0053 d1    >  num ALOAD  0052
  0056 x3    >  int ALOAD  0055
  0057 d2       num CONV   0056  num.int      <- antes do LOOP, o CONV existe
  0058 d2       num MUL    0057  0053
  ...
  0101 d11   >  int ALOAD  0100                  <- depois do LOOP, o uso em FP
  0119 d15      num MUL    ...   0101            <- cita o int ALOAD, sem CONV
  ```
- **Evidência (etapa 29):** no arm64, `EMITNM curins=105 op=66 ai=eb40801f rn=19
  rm=43` — o `IR_ALOAD` de `IRT_INT` que o uso em FP alocou em `d11` (RID 43). O
  back-end hoje converte (ADR-058) e a sonda 1562 passa, mas o IR continua mal
  tipado: quem lê esse IR esperando `num` recebe um valor inteiro.
- **Impacto:** no arm64 era SIGILL (DEBT-061). Nos outros alvos com JIT não há
  sintoma medido: 300 rodadas do programa do relato no x86-64, compilado contra
  interpretado, **0 divergências** — porque as conversões de lá saem de outro
  caminho. Fica a fragilidade: um back-end novo (LoongArch, por exemplo) herda o
  IR mal tipado e não tem a defesa que o arm64 ganhou.
- **O que falta:** achar o ponto da cópia em que o tipo do uso é conhecido e o
  `CONV` não é emitido, e decidir entre (a) emitir o `CONV` na cópia, que é o
  lugar certo, e (b) deixar o back-end converter, que é o que a ADR-058 faz.
  (a) muda o IR e portanto o que os back-ends recebem: exige rodada medida nos
  quatro alvos com JIT, não só no arm64.
- **Sonda (etapa 32):** `test/tools/upstream/1562_ir_conv.lua`, no `run.sh` como
  `1562ir` — a causa lida no **IR**, não o sintoma no código de máquina. Compila
  o mesmo programa do relato por 200 rodadas, lê o IR de cada traço com
  `irshape.lua` e conta uso `num` (`ADD`/`MUL`/`ULT`/`DIV`/`FPMMATH`…) cujo
  operando é `ALOAD` de tipo `int`; `CONV num.int` sobre `int ALOAD` é o **fix**
  e por isso não conta. `--self-test` alimenta o classificador com a forma
  montada à mão e exige exatamente 1 acusação: sonda que não saberia reprovar
  não prova nada quando passa. Duas leituras, as duas reais: **x86-64 PASS, 250
  traços, 0 acusações** (aqui o slot é `num` e a forma não aparece, como o item
  já dizia) e **arm64 FAIL, 10 usos em 292 traços**, o primeiro no traço 3, uso
  `[123] MUL NUM` lendo a carga `[105] ALOAD INT` — a mesma forma que o dump do
  relato mostra. É a primeira medição do item que separa alvo com JIT por
  *forma* e não por sintoma. Faltam arm e ppc para fechar os quatro.
- **Rodada de medição (etapa 34) — a sonda virou leitura de todos os alvos com
  JIT, e a janela de IR passou a viajar.** Duas mudanças de infraestrutura
  vieram antes da medição, e as duas estão commitadas: o `ir.format` saía
  indentado e o publicador do job só leva `diag:`/`pack:` da coluna zero, então
  a janela nunca chegava à anotação — agora são três janelas (`uso:`, `laco:`,
  `fim:`), cada linha com prefixo `diag:`; e a janela só vale em traço vivo (o
  traço do primeiro acerto já tinha levado `jit.flush()`), então uma segunda
  passada para no primeiro acerto. Leitura **antes** da correção, run
  `52614542686`, cinco alvos com JIT:

  | alvo | usos `num` sobre `int ALOAD` | traços |
  |------|------------------------------|--------|
  | arm64 (nativo) | 12 | 293 |
  | arm 32 (qemu) | 18 | 288 |
  | riscv64 (qemu) | 10 | 308 |
  | ppc (qemu) | 8 | 295 |
  | loongarch64 (qemu) | 2 | 292 |
  | s390x | `SKIP` | sem JIT neste alvo |
  | x86-64 (local, nativo) | **0** | 249 |

  A forma, lida do arm64 no mesmo run: um `num MUL` com **um operando
  convertido e o outro não**, logo depois do `LOOP`

  ```
  [100] AREF  P64  FLOAD#99  -6
  [101] ALOAD INT  AREF#100 BASE#0
  [102] LOOP  NIL
  [105] ALOAD INT  AREF#104 BASE#0        <- carga inteira
  [108] ALOAD INT  AREF#107 BASE#0        <- carga inteira
  [122] CONV  NUM  ALOAD#108 #467         <- esta ganhou CONV
  [123] MUL   NUM  CONV#122 ALOAD#105     <- esta usou o int ALOAD cru
  ```

  O que isso fecha: a carga sai inteira nos dois casos, então o defeito não está
  na carga; `lj_opt_narrow_arith()` só emite `CONV` quando `!tref_isnum(rb/rc)`,
  então o `MUL` recebeu para #105 um TRef que **diz** `num` e **aponta** para
  uma instrução `int`. Quem carrega essa crença é o slot, e `rec_check_slots()`
  já tem a invariante que a nomeia (`irt_t(ir->t) == tref_t(tr)`, "slot %d IR
  type mismatch") — ela só não roda em build de release.
- **Medição x86-64 (antes), o piso que não pode andar:** 300 rodadas do programa
  do relato, compilado contra interpretado, **0 divergências** (dígito por
  rodada, o mesmo número do item); `make bench` best-of-5 gravado como base para
  a comparação depois da correção.
- **Caminho morto declarado (não repetir):** uma checagem no ponto de emissão
  (`LJ_IR_CHECK_TYPES` em `lj_ir_set`, comparando o tipo do TRef com o da
  instrução) **derruba o convidado arm64** — `signal 11` em `52_base.lua`, na
  sonda `exe_symbols`, nas duas formas testadas (imprimindo no recorder e
  gravando cinco inteiros num vetor estático para despejo no `main`), enquanto o
  x86-64 com a mesma flag fecha a suíte inteira. Runs `52615172971` e
  `52615775339`. O código foi revertido; não vale insistir por esse caminho.
- **A crença não está em slot nenhum (medido):** com `-DLUA_USE_ASSERT` — as
  asserções do próprio upstream, sem código novo — o convidado arm64 roda a
  suíte **inteira verde** e a forma continua lá (`1562ir FAIL 4 usos em 280
  traços`, run `52616281995`). `rec_check_slots()` afirma, a cada instrução, que
  o tipo do TRef de um slot é o tipo da instrução que ele referencia; se ela não
  disparou, o TRef mal tipado **nunca entra num slot**, e um build de depuração
  não pega este defeito. O produtor está dentro do registro da própria
  instrução (os temporários que `lj_opt_narrow_arith()` recebe não vêm todos de
  slot) ou a forma é legal por convenção e o problema é só de alocação de
  registrador — no arm64 o `int ALOAD` foi alocado em FPR porque o uso `num`
  pediu FP, que é o que a ADR-058 defende.
- **O gravador está limpo: a forma nasce no `lj_opt_loop` (medido).** Duas
  sondas seguras responderam a pergunta da etapa 34. A primeira, dentro de
  `lj_opt_narrow_arith` (lê só `rb`/`rc`), **não dispara** no arm64 — nem uma
  linha `diag: narrow:`, embora a sonda externa acuse 6 usos (run
  `52618510067`, verde). A segunda varre o IR no fim de cada estágio do
  compilador e conta a mesma forma que a sonda externa (instrução `num` com
  operando `int ALOAD`, `CONV` excluída por ser legal). No arm64, run
  `52619042891`:

  | estágio | sítios |
  |---------|--------|
  | `rec` (fim do registro, antes do `dce`) | **0** |
  | `dce` | **0** |
  | `loop` (depois de `lj_opt_loop`) | **2** — `uso=[0123] op=43 (MUL)`, `carga=[0105] op=66 (ALOAD)` |
  | `split` | 2 (mesmo par) |
  | `sink` | 2 (mesmo par) |
  | `asm` (antes do assembler) | 2 (mesmo par) |

  1806 varreduras na sonda `1562ir`, 12 com sítio; a sonda `1562` repete o mesmo
  par. Ou seja: o par `MUL NUM`/`ALOAD INT` **não existe depois do registro**
  e aparece no estágio do `lj_opt_loop`, sem mudar dali em diante. **O gravador
  está fora de causa** — o pedido original do item ("emitir `CONV` no ponto em
  que o `conv`/`conv` converge") aponta para o lugar errado.

  O mecanismo está no código: `loop_unroll()` reemite cada instrução com
  `ir->ot` (o tipo **original**) e os operandos **substituídos**
  (`subst[op1]`/`subst[op2]`), e só conserta instabilidade de tipo do
  **resultado** de dependência carregada pelo laço (`irt_sametype(t, irr->t)` →
  `CONV`); o tipo dos **operandos** nunca é revalidado. Um operando cuja
  substituição cai num ref `int` reemite a instrução `num` com ele cru.
- **Piso medido, para a comparação depois e para a variabilidade:** o `make
  bench` já é best-of-5 interno e o que importa é ordem de grandeza, não o
  dígito. Floor x86-64 desta árvore: laço numérico 2,73 ns/op, acesso a vetor
  ~1,0 ns/op, divisão inteira `//` 1,41 ns/op, divisão `/` 1,40 ns/op, chamada
  de função 0,73–0,77 ns/op, `compile small chunk` ~3034 ns/op. **A contagem da
  sonda no arm64 varia entre execuções** (4, 6, 8 e 12 usos em 282–294 traços,
  conforme o conjunto de traços que o alvo forma no run), então o gate não pode
  ser "menos usos": tem de ser **zero sítios**, e o "antes" é a distribuição,
  não um número.
- **O conserto aponta para o `lj_opt_loop`, não para o gravador:** revalidar o
  tipo dos operandos substituídos no ponto de reemissão do copy-substitution e
  emitir o `CONV` que falta. A condição de fechamento passa a ser: sonda
  `1562ir` vazia nos cinco alvos com JIT (hoje 12/293 no arm64), floor x86-64
  de 300 rodadas compilado×interpretado mantendo 0 divergências e `make bench`
  best-of-5 dentro do ruído — **medição antes e depois**, com a sonda virando
  gate. As duas sondas de diagnóstico (a de `lj_opt_narrow_arith` e a varredura
  por estágio) ficam no código sob `LJ_IR_CHECK_TYPES`, que compila a nada.
- **Encerramento (proposto):** com (a) implementado, a sonda fica vazia nos
  quatro alvos e o caminho novo do `asm_ahuvload()` da ADR-058 vira defesa sem
  uso — a ADR diz quando reabrir. Enquanto a resposta for (b), a sonda acusa no
  alvo onde a forma existe e o `SKIP`/`PASS` dos outros fica registrado.
- **Triagem (etapa 9):** execução — fechou na 34, com a causa medida no estágio
  do `lj_opt_loop` e a sonda virando gate.
- **Relacionados:** ADR-058, DEBT-061, `08-upstream-triage.md` §4.

## DEBT-068 — a marcação de `for` read-only do 5.5 escrevia no vstack já realocado [resolvido na 31]

- **Origem:** achado pelo job `flags` do CI (`LUAJIT_ENABLE_LUA55COMPAT`) na
  primeira corrida do porte LoongArch64 — o job falhava de forma **intermitente**
  (2 falhas em 4 corridas) ao carregar `22_arm64_int_aload_fp.lua`, com
  `undefined label '_'` numa linha que não tem `goto` · **Categoria:** parser
  (`src/lj_parse.c`, ADR-029) · **Criticidade:** média · **Prioridade:** P2
  (não corrompe dados em produção: o efeito é um erro de sintaxe falso, mas o
  mecanismo é escrita em memória liberada)
- **Local:** `parse_for_iter()` — `ls->vstack[var_new(ls, nvars++, indexname)].info
  |= VSTACK_RO`, introduzido com o `LUAJIT_ENABLE_LUA55COMPAT` (ADR-029).
- **Problema:** `var_new()` pode crescer o vetor com `lj_mem_growvec()`, que
  **realoca e libera** o bloco anterior. Em C, a ordem entre o operando do array
  (`ls->vstack`) e a expressão do índice não é especificada; o GCC avalia o
  operando primeiro e o `|=` cai no vetor antigo, já liberado. O bloco é
  reutilizado pelo GC e o `gola_fixup()` lê o lixo como um `goto` pendente —
  daí `undefined label '<conteúdo reciclado>'` numa linha sem `goto`. O
  `parse_for_num()` tem a mesma forma, mas ali a marcação é aplicada a uma
  `var_new()` separada, depois das três `var_new_fixed()`: quando o vetor cresce
  ele já cresceu, e por isso só o `for` genérico manifestava.
- **Prova do mecanismo:** com `-DLUAJIT_USE_SYSMALLOC` (o alocador do sistema, que
  o AddressSanitizer enxerga; o alocador interno do LuaJIT esconde os blocos dele)
  a reprodução do arquivo do caso 22 aponta `heap-buffer-overflow READ of size 1`
  no `lj_parse.c`, com o endereço 111 bytes à esquerda de uma região de 768 bytes
  — 32 `VarInfo` de 24 bytes, o vetor **novo**.
- **Correção:** o índice é lido antes do acesso ao vetor, nas duas funções:
  `MSize vidx = var_new(...); ls->vstack[vidx].info |= VSTACK_RO;`.
- **Sonda:** `test/tools/parse/vstack_ro.lua` (`make vstackro`, no `compat`):
  2000 cargas do arquivo do caso 22 com `collectgarbage("step", 1)` antes de
  cada uma. Medido: **sem a correção e com a flag, 388 de 2000 falham** (19,4%;
  a taxa em 20 000 cargas é 20,6%, 4117 falhas); **com a correção, 0 de 2000**,
  e o ASan sem nenhum erro em três execuções.
- **Encerramento (cumprido na 31):** a sonda entra no `compat` e o job `flags` do
  CI a roda no build com a flag — que é a única configuração em que o defeito
  existia. Sem a flag a sonda também passa (mede a ausência do caminho).
- **Relacionados:** ADR-029, `11-loongarch64-port.md` §2 (o achado veio do CI
  desse porte, mas o defeito é do parser e existe em qualquer alvo).

## DEBT-069 — o `lj_vm_num2int_check` do LoongArch64 devolvia o valor de falha sem a metade baixa [resolvido na 33]

- **Origem:** o `parse` do convidado loongarch64 morria em `unmatched target
  signal 11` ou em laço infinito **ao carregar qualquer arquivo** da suíte
  (`smoke.lua`, `harness.lua`, `abi.lua`), desde a entrada do porte · **Categoria:**
  conversão numérica (`src/vm_loongarch64.dasc`, `lj_vm_num2int_check`) ·
  **Criticidade:** crítica · **Prioridade:** P1
- **Local:** `lj_vm_num2int_check`, a conversão `double -> int32_t` que
  `lj_obj.h` documenta como “devolve o `int32_t` convertido em caso de sucesso e
  `0x8000000080000000` em caso de falha”.
- **Problema:** o porte devolvia `0x8000000000000000` — o valor de falha **sem a
  metade baixa**. A metade baixa não é decorativa: `lj_num2int_cond()` decide a
  validade com `(uint32_t)i64 < LJ_MAX_ASIZE`, e com os 32 bits baixos zerados
  **toda chave não inteira “cabe na faixa”**. `countint()` passou a contar `1.5`
  como o índice `0`, `bestasize()` descontou uma chave que não existe,
  `rehashtab()` escolheu um tamanho **igual ao atual**, e `lj_tab_newkey()`
  girou para sempre.
- **Caso mínimo:** `local x = 1.5` (uma linha; `print(1.5)` passa porque a
  tabela de constantes ainda cresce). O `loadstring` do mesmo texto também
  travava, o que localiza o defeito no **parser**, não no interpretador.
- **Prova do mecanismo (parser instrumentado no convidado, `-DLUAJIT_PARSE_TRACE`):**
  `const_num` → `lj_tab_set` → `lj_tab_newkey` com `NK:hmask=1 NK:occ=2
  NK:keyed=2 NK:top=2` (tabela cheia, sem nó livre) → `rehashtab` com
  `CH:total=2` e `CI:ok=1`, `CI:i64=8000000000000000` → `RH:total=2`,
  `RH:hbits=1`, `RS:hsize=2` (o mesmo tamanho) → `NK:rehash` repetido até o
  timeout. `NV:1.5=8000000000000000` contra `NV:2.0=0000000000000002` no mesmo
  binário fecha o caso: a conversão de `1.5` **não reprova**.
- **Correção:** construir o valor documentado, como `arm64` e `mips` já fazem:
  `(1 << 63) | (1 << 31)`.
- **Sonda:** `test/tools/tab/num2int.lua` (`make num2int`, dentro do `compat`):
  tabela cheia de chaves fracionárias, constante fracionária compilada por
  `loadstring` e índice fracionário que não pode cair no slot 0. Três medições,
  `num2int: 3 ok` em x86.
- **Encerramento:** a sonda entra no `compat` (roda em todas as arquiteturas) e
  o job do loongarch64 passa a carregar `smoke.lua`, `harness.lua` e `abi.lua`
  — o efeito que o defeito produzia.
- **Relacionados:** `11-loongarch64-port.md` §7, DEBT-067 (o mesmo convidado,
  outro defeito).

## DEBT-070 — o unwind externo do LoongArch64 transforma erro em `PANIC` [resolvido na 34]

- **Origem:** medido no run `52591610840` depois do DEBT-069 · **Categoria:**
  tratamento de erro / ABI (`src/lj_err.c`, `LJ_TARGET_EHRETREG/EHRAREG`,
  `lj_vm_unwind_*` no `vm_loongarch64.dasc`) · **Criticidade:** alta ·
  **Prioridade:** P1
- **Sintoma:** um erro levantado dentro de função Lua chamada a partir de C
  **não é apanhado pelo `pcall`** — vira `PANIC: unprotected error in call to
  Lua API`. Reprodução mínima, medida no convidado:

  ```
  local t = setmetatable({}, {__index = function() error("boom") end})
  print(pcall(table.unpack, t, 1, 1))
  → PANIC: unprotected error in call to Lua API ((command line):1: boom)
  ```

  O mesmo texto com `t[1]` em vez de `table.unpack` funciona (`false  x`), o
  que põe a diferença no frame C entre o `pcall` e o erro.
- **Efeito medido:** a suíte do loongarch64 falha em 51 casos; `52_table.lua`
  não termina (`H.test` do `table.unpack` com `__index` que levanta erro).
- **Contorno medido:** com `XCFLAGS=-DLUAJIT_NO_UNWIND` (unwind interno, o
  mesmo caminho de iOS/PS4/PS5) o `PANIC` **desaparece**, `52_table.lua`
  termina e a suíte vai a **817 testes, 705 passam, 50 falham**. O job do
  loongarch64 compila assim enquanto este item estiver aberto.
- **Causa (medida na etapa 34):** o `.eh_frame` da VM — o FDE que o
  desenrolador do sistema lê, e não o `.debug_frame`, que só serve a depurador —
  saía **sem `DW_CFA_def_cfa_offset`**. O CFA ficava `sp + 0` em vez de
  `sp + CFRAME_SIZE` (200), e todas as regras de registro do mesmo FDE (`ra` em
  `2*5`, `fp` em `2*6`, `r23`-`r31` e `f24`-`f31`) contam a partir do CFA. O
  desenrolador lia os salvos 200 bytes abaixo do lugar certo, ou seja dentro do
  frame do chamador; o `lj_err_unwind_dwarf` faz `cf = _Unwind_GetCFA(ctx)`,
  `L = cframe_L(cf)` e o `SAVE_L` daquele endereço não é `lua_State nenhum`, o
  `err_unwind` não acha `CFrame`, o `->vm_unwind_c_eh` nunca é alcançável e o
  erro escapa como `PANIC`. O `.LSFDE0`, no `.debug_frame`, sempre teve a
  linha: o porte copiou o bloco e perdeu justamente a do `.eh_frame`.
  `LJ_TARGET_EHRETREG=4` ($a0) e `LJ_TARGET_EHRAREG=1` ($ra) estavam certos,
  como a suspeita anterior supunha — o defeito era o CFA.
- **Segundo defeito no mesmo lugar, achado junto:** o FDE de `lj_vm_ffi_call`
  (`.LSFDE3` no `.eh_frame` e `.LSFDE1` no `.debug_frame`) usava as regras do
  frame da VM, que ali não valem: aquela função não tem frame de VM, ela guarda
  o `sp` de entrada em `r23` e salva `ra` em `-8(r23)` e `r23` em `-16(r23)`.
  Passa a declarar `DW_CFA_def_cfa_register 23` com `ra` em `CFA-8` e `r23` em
  `CFA-16` — a mesma forma que o riscv64 usa com `x18`.
- **Correção:** `src/vm_loongarch64.dasc`, em `emit_asm_debug()`: a linha
  `\t.byte 0xe / .uleb128 CFRAME_SIZE` no `.LSFDE2` e as regras novas nos dois
  FDEs de `lj_vm_ffi_call`.
- **Prova na geração:** o `lj_vm.S` do alvo, emitido pelo `buildvm` de host
  (`test/tools/loongarch64/vmcheck.sh`), passa a trazer
  `.byte 0xe / .uleb128 200` no `.LSFDE2` e
  `.byte 0xd / .uleb128 23` + `2*1`/`2*2` no `.LSFDE3`; antes não trazia
  nenhuma das duas.
- **Contraprova no alvo:** com a correção, o job do loongarch64 roda **sem**
  `-DLUAJIT_NO_UNWIND`, no caminho padrão (unwind externo do `libgcc`), e o run
  `52606406279` fecha **verde**: `834 tests, 772 passed, 0 failed, 62 skipped`.
  O run anterior desse caminho, `52591610840`, era `PANIC` e 50 falhas.
- **Caso que fica:** `test/cases/regression/23_c_pcall_unwind.lua` — erro em
  função Lua chamada por C volta pelo `pcall` pelos três caminhos de C
  (`table.unpack` com `__index` que erra, o laço do `ipairs_aux` e o `__close`
  do `<close>`), e o estado continua usável depois de três desenrolares. O caso
  vale para os dois modos de unwind, então mede o contrato e não a flag.
- **Encerramento (cumprido):** a sonda de `pcall(table.unpack, …)` devolve
  `false, "…boom"` no build padrão do alvo e a flag saiu do workflow.
- **Relacionados:** DEBT-069 (o vizinho que aparecia primeiro),
  `11-loongarch64-port.md` §8 e §9.2.

## DEBT-071 — o `vm_ffi_call` do LoongArch64 copiava oito vezes demais os argumentos de pilha [resolvido na 34]

- **Origem:** o `test/cases/regression/19_ffi_call_abi.lua` morria em
  `signal 11` no convidado loongarch64 antes de rodar o primeiro teste (runs
  `52596939812` e anteriores) · **Categoria:** ABI de chamada FFI
  (`src/vm_loongarch64.dasc`, `->vm_ffi_call`) · **Criticidade:** alta ·
  **Prioridade:** P1
- **Sintoma:** toda chamada FFI a uma função C com **argumento na pilha** —
  isto é, o nono argumento inteiro de um protótipo, ou um argumento depois da
  oitava posição de registro — derrubava o processo com `Segmentation fault`
  do convidado. Oito argumentos inteiros funcionavam; nove não.
- **Caso mínimo (medido no convidado, QEMU 11.1.4):**

  ```lua
  local ffi = require "ffi"
  local f = ffi.cast("int (*)(int,int,int,int,int,int,int,int,int)",
    function(...) return select("#", ...) end)
  print(f(1,2,3,4,5,6,7,8,9))     -- SIGSEGV; com 8 argumentos, imprime 8
  ```

  O mesmo com dez argumentos (`19_ffi_call_abi.lua`, soma ponderada 385) e com
  `int64_t`. Não depende do tipo de retorno: `double (*)(int x9)` também
  morria, e `int (*)(double x9)` não, porque o nono `double` ainda cabe num
  GPR na convenção do alvo e não vai para a pilha.
- **Causa:** `ccall_set_args()` guarda `cc->nsp` **em bytes**
  (`(nsp + CTSIZE_PTR-1) & ~(CTSIZE_PTR-1)`, em `src/lj_ccall.c`), e
  `cc->spadj` reserva 32 bytes (`CCALL_SPS_FREE 1 + CCALL_SPS_EXTRA 3`). O
  `->vm_ffi_call` do loongarch64 copiava os argumentos com
  `slli.w CARG2, CARG2, 3`, tratando `nsp` como **contagem de slots**: com um
  argumento na pilha (`nsp = 8`) ele copiava **64 bytes** para dentro da área
  de 32. As 24 palavras de estouro caíam exatamente em cima das três palavras
  que o próprio `vm_ffi_call` grava alí — `CCSTATE` em `-24(sp)`, `r23` em
  `-16(sp)` e `ra` em `-8(sp)`.
- **Prova (instrumentação `fprintf` em `lj_ccallback_enter`/`lj_ccallback_leave`
  lendo `cts->cb.stack`, no convidado):** com 9 argumentos, o slot que devia
  conter o `CCallState` trazia `0x7f90490faa78` (um ponteiro para a página de
  mcode dos callbacks) e o slot do `ra` trazia `0x104ac7c` (`lj_tab_setinth+0x9c`)
  em vez de `lj_ccall_func+0x8d4`; com 8 argumentos os dois estavam certos
  (`[1] = CCallState`, `[3] = lj_ccall_func+0x8d4`). O epílogo do
  `vm_ffi_call` então "voltava" para `lj_tab_setinth+0x9c`, executava o
  epílogo daquela função como se fosse o seu, e morria no `st.d` seguinte,
  gravando no endereço 9. Repetir `st.d ra, -8(r23)` logo antes do `jirl` do
  salto restaurava o `ra` e mudava o sintoma (a chamada passava a devolver 1 em
  vez de 9, porque o `CCSTATE` continuava trocado), o que fecha a cadeia.
- **Correção:** copiar `nsp` bytes, como o `riscv64` vizinho já faz
  (`src/vm_riscv64.dasc:2734`: `add TMP3, TMP1, CARG2`, sem deslocamento). Saiu
  a linha `slli.w CARG2, CARG2, 3` e ficou o comentário dizendo que `nsp` está
  em bytes.
- **Contraprova:** `19_ffi_call_abi.lua` passa de "o processo morreu" para
  **10 de 10** no convidado, incluindo os dez `int`, os dez `int64_t`
  negativos, os `double` além do banco de registradores e as structs; o
  `f(1..9)` mínimo imprime 9 e o `f(1..10)` ponderado imprime 385. Suíte do
  convidado: **822 testes, 734 passam, 0 falham, 88 pulados**; host:
  **834/826/0/8**.
- **Encerramento (cumprido):** o caso que morria roda inteiro e a suíte do alvo
  fecha sem falha. O defeito não tem como aparecer em CI sem o convidado — é
  código de arquitetura.
- **Relacionados:** DEBT-069, DEBT-070, `11-loongarch64-port.md` §9, o mesmo
  `->vm_ffi_call` dos outros `.dasc` (é comparação direta: x64, arm64 e riscv64
  usam `nsp` em bytes).

## DEBT-072 — o `.dasc` do LoongArch64 guarda a superfície de 5.2 com `LJ_52`, e a suíte a pula [resolvido na 34]

- **Origem:** a anotação de pulos do job do loongarch64 no run `52607250182`
  (`162788081461`): *"54 skipped because `LUAJIT_DISABLE_LUA52META` removes
  `__len`/`__pairs`/`__ipairs` for tables (or this build does not implement
  it)"* — num job que **não passa flag nenhuma** · **Categoria:** VM /
  dispatch de metamétodo (`src/vm_loongarch64.dasc`) · **Criticidade:** alta ·
  **Prioridade:** P1
- **Problema:** o upstream tem um interruptor só — `LUAJIT_ENABLE_LUA52COMPAT`
  define `LJ_52` — e este fork o partiu em três (`src/lj_arch.h:832-864`):
  `LJ_52LIB` e `LJ_52META` (ligados por padrão, cada um desligável) e `LJ_52`
  para o resto (relaxamento de `__lt`/`__le`, `os.execute`, ...), que continua
  **opt-in**. O `.dasc` importado do PR #875 manteve os sete `#if LJ_52` do
  texto de origem, e aqui eles são **0 no build padrão**: `#t` com `__len`,
  `pairs` com `__pairs` e `ipairs` com `__ipairs` saem compilados fora do alvo.
  O `riscv64`, importado antes, usa `LJ_52META` nos sete sítios equivalentes —
  é comparação direta, não interpretação.
- **Efeito medido:** a sonda do `harness` (`#setmetatable({}, {__len = function()
  return 7 end}) == 7`, `test/run.lua:224-230`) devolve **falso** no convidado,
  então `H.needs("meta52")` transforma **27 testes × dois modos** em pulos: a
  suíte do alvo fecha "verde" com 62 pulos, e 54 deles são uma superfície
  inteira que nunca rodou. O motivo do pulo já trazia a ressalva — *"(or this
  build does not implement it)"* —, mas nada conferia a segunda metade: a
  superfície faltava e a corrida dizia `success`.
- **Prova na geração (sem cross compiler):** `sh test/tools/loongarch64/vmcheck.sh`,
  que monta o `.dasc` com o dynasm e emite o `lj_vm.S` pelo `buildvm` de alvo.
  Antes: `.size lj_BC_LEN, 100`. Depois: `.size lj_BC_LEN, 124` — as seis
  instruções que voltam são a leitura da metatabela, o teste de `nomm` com
  `1<<MM_len` e o protocolo de repetição do `lj_meta_len`.
- **Correção:** os sete `#if LJ_52` viram `#if LJ_52META` (linhas 976, 984,
  1272, 1327, 1332, 3034 e 3043 de `src/vm_loongarch64.dasc`), exatamente a
  forma do `vm_riscv64.dasc`.
- **Sonda que fica (o que impediria a repetição):** as suítes que **não**
  passam flag — os jobs do `multiarch` e o `x86-64` do `ci` — passam a falhar
  quando a saída traz um ` # SKIP ` citando um `LUAJIT_DISABLE_*`. O motivo do
  pulo foi escrito para distinguir "build com a flag" de "build sem a
  superfície"; faltava conferir a primeira metade.
- **Contraprova no alvo:** o run `52610244518` (job `162798301808`) fecha o
  job do loongarch64 em **842 testes, 834 passam, 0 falham, 8 pulos** — os oito
  do back-end arm64, e só eles. Os 54 pulos viraram 54 testes que rodam e passam
  no convidado, e o número agora é o mesmo do build nativo (834/0/8). O run
  anterior do mesmo job, `52607250182`, era `842/780/0/62`.
- **Encerramento (cumprido):** o job do alvo fecha com **8 pulos** e a suíte que
  não passa flag não tem mais nenhum ` # SKIP ` citando `LUAJIT_DISABLE_*` — o
  gate novo teria reprovado o estado anterior na primeira corrida.
- **Triagem (etapa 9):** execucao — a correção é de sete linhas e a prova
  estrutural já está medida (`lj_BC_LEN` de 100 para 124 bytes); o que falta é
  só a corrida do convidado, e ela roda no job já existente do `multiarch`.
  Não é bloqueio nem decisão: é trabalho com condição de encerramento escrita.
- **Relacionados:** DEBT-024 (o mecanismo de pulo por flag), DEBT-005
  (`ipairs`/`__index`, que roda pelo mesmo caminho rápido), DEBT-070 e
  DEBT-071 (os vizinhos do mesmo porte), `11-loongarch64-port.md` §9.3.

Depois da etapa 7, na ordem em que o custo cresce: DEBT-036 + DEBT-037
(x86/mips/ppc), DEBT-002 (`<close>` e traço), DEBT-005 (`ipairs`), DEBT-003
(`//` em cdata), DEBT-032 (`_ENV`), DEBT-026 (harness), DEBT-008/020 (ABI e
corrotina), DEBT-041/042/043/045/046/049 (publicação), o resto.

## DEBT-073 — a declaração de `lj_meta_close` sem `LJ_FASTCALL` quebra o build de 32 bits [resolvido na 34]

- **Origem:** encontrado pela linha `x86` da matriz do `multiarch.yml`, na
  etapa 34 (mesma rodada do DEBT-036) · **Categoria:** build (portabilidade) ·
  **Criticidade:** alta · **Prioridade:** P2
- **Local:** `src/lj_meta.h:38` (declaração) contra `src/lj_meta.c:561`
  (definição).
- **Problema:** o `<close>` do 5.5 declarou `lj_meta_close` com `LJ_FUNCA`
  (`LJ_NOAPI`, visibilidade) mas **sem** `LJ_FASTCALL`, enquanto a definição usa
  `LJ_FASTCALL`. Em x86-64 (SysV) `LJ_FASTCALL` expande para nada e as duas
  batem; em i386 ele expande para `__attribute__((fastcall))`, e o compilador
  recusa:
  `lj_meta.c:561:18: error: conflicting types for 'lj_meta_close'`.
  É o único ponto do arquivo sem o par — as outras quatro declarações de
  `lj_meta.h` têm `LJ_FUNCA ... LJ_FASTCALL`.
- **Evidência (CI):** run `52621656302`, job `qemu (x86)`, anotação
  `the cross build failed … First error: lj_meta.c:561:18: error: conflicting
  types for 'lj_meta_close'`.
- **Correção:** `LJ_FUNCA void LJ_FASTCALL lj_meta_close(...)` na declaração. No
  x86-64 é inócuo (a macro expande para nada), e a suíte segue `842/834/0/8`.
- **Sonda/gate:** a própria linha `x86` da matriz — o defeito é de compilação,
  então o gate é o `build` do job; enquanto a primeira execução da suíte lá não
  fechar, o passo é não bloqueante, mas o *build* continua sendo o que reprova.
- **Relacionados:** DEBT-036, DEBT-037, ADR-060 (o porte que trouxe o
  `<close>`), `src/lj_meta.c`.

## DEBT-074 — o `.dasc` do mips e do mips64 chamam dois símbolos que não estão na GOT [resolvido na 34]

- **Origem:** encontrado pela linha `mips64` da matriz, na etapa 34 (mesma rodada
  do DEBT-037) · **Categoria:** build (VM assembly) · **Criticidade:** alta ·
  **Prioridade:** P2
- **Local:** `src/lj_dispatch.h` (`GOTDEF`), `src/vm_mips.dasc:4162,4176`,
  `src/vm_mips64.dasc:4381,4395`.
- **Problema:** os dois back-ends de MIPS não chamam o `lj_state_close` e o
  `lj_state_tbcopen` por símbolo externo como todos os outros: usam
  `load_got`/`call_intern`, que dependem de uma entrada na GOT
  (`LJ_GOT_<nome>`). Nenhuma das duas estava no `GOTDEF`, então o
  `buildvm` recusa:
  `vm_mips64.dasc:320:62: error: 'LJ_GOT_lj_state_close' undeclared`.
  Os handlers do `<close>` do 5.5 nunca tinham sido **montados** nesses dois
  back-ends — a mesma classe do MIK-82 que o `multiarch.yml` cita no cabeçalho.
- **Evidência (CI):** run `52624519149`, job `qemu (mips64)`, anotação
  `the cross build failed … First error: vm_mips64.dasc:320:62: error:
  'LJ_GOT_lj_state_close' undeclared`.
- **Correção:** `_(lj_state_close)` e `_(lj_state_tbcopen)` no `GOTDEF`
  (`src/lj_dispatch.h`), com o comentário de por que só o MIPS precisa. A GOT
  ganha dois ponteiros; o x86-64 segue `842/834/0/8`.
- **Sonda/gate:** as linhas `mips` e `mips64` da matriz — o defeito é de
  compilação, então o gate é o passo `Build` do job.
- **Relacionados:** DEBT-037, DEBT-073, ADR-060 (o porte que trouxe o `<close>`).

## DEBT-075 — mips e mips64 montam e executam, mas a suíte não fecha: `<close>`, `//` em cdata, `bcdump` e o sinal de `math.round` [resolvido na 36]

- **Origem:** encontrado pelas linhas `mips` e `mips64` da matriz, na etapa 34
  (a primeira execução da suíte nos dois back-ends) · **Categoria:** VM
  assembly / FFI / ABI · **Criticidade:** alta · **Prioridade:** P2
- **Local:** `src/vm_mips.dasc`, `src/vm_mips64.dasc`, `src/lj_ccall.c` (ABI de
  mips), `src/lj_ir.c`/`src/lj_asm_mips*.h` (divisão inteira e arredondamento).
- **Problema (medido, run `52624904343`):**

  | alvo | falhas | primeira | o que é |
  |------|--------|----------|---------|
  | mips | 8 | `53_cdata_idiv` | `signal 11`: o convidado morre na divisão de cdata |
  | mips64 | 9 | `53_cdata_idiv` | o mesmo, mais `53_idiv` |

  Nos dois: `53_idiv`, `54_tbc` (`<close>`), `regression/11_close_jit`,
  `regression/08_bcdump` terminam o processo, e
  `regression/13_math_round_sign` devolve valor errado no `-0.0` alternado. No
  `mips`, o `make ffiabi` também reprova em **struct de dois dobros devolvida por
  valor** (`obtido 1.0869923418311e-311, esperado 1497.75`).

  O padrão é o da superfície nova do 5.5 (ADR-060 trouxe o `<close>`) e do `//`
  em cdata: os dois back-ends **montam** depois do DEBT-074, mas os handlers
  novos e a ABI de retorno por valor nunca foram exercitados.
- **Sondas:** as próprias linhas `mips`/`mips64` da matriz (suíte + `ffiabi`),
  hoje **não bloqueantes** por causa deste item; os passos publicam a lista de
  casos com falha e o artefato `mips-logs`/`mips64-logs` guarda o `trace.txt` da
  morte no emulador.
- **Triagem (etapa 9):** bloqueio — a causa não está localizada ainda; o que
  existe é o conjunto medido de falhas por alvo. Precisa de rodada dedicada,
  como a do DEBT-069 a DEBT-072 no LoongArch64.
- **Tamanho:** é uma rodada dedicada, do mesmo tipo que o LoongArch64 exigiu na
  `0.0.28` (lá foram cinco defeitos, um por vez, cada um com caso ou sonda);
  não é ajuste de uma linha.
- **Relacionados:** DEBT-037, DEBT-074, ADR-060.
- **Progresso (etapa 34, medido):** a sonda `test/tools/mips/idivprobe.lua`
  (`make idivprobe`, passo "Probe the cdata division of this architecture" da
  matriz, nas duas configurações — JIT ligado e `IDIV_NOJIT=1`) localizou o
  `signal 11`. O que morria era o `x // y` de **dois números em tempo de
  execução**, com ou sem JIT; `1 // 2` com as duas constantes passa porque o
  parser dobra constante em tempo de carregamento (`lj_parse.c` chama
  `lj_vm_idiv`), e por isso a primeira sonda — feita de constantes e de operações
  de cdata — dava `verdict: PASS` com o defeito intacto. A sonda passou a
  imprimir um passo por linha e a alimentar o operando por variável/tabela, que
  é o que o caso faz.
- **Mecanismo:** os handlers `BC_IDIVVN/NV/VV` dos **dois** dynasm do mips
  (`src/vm_mips.dasc` e `src/vm_mips64.dasc`, arquivos separados, `DASM_ARCH` =
  `mips` e `mips64`) desviavam para `->vmeta_arith` direto do `ins_arithpre`.
  Essa macro entrega RB e RC como **ponteiros** (`BASE+off`), mas deixa **RA como
  número de registrador** (`dst*8`); os outros handlers rebaseiam RA para
  `BASE+RA` no slot de atraso do próprio desvio, e este caso não tinha desvio
  próprio porque o desvio mora dentro da macro. `lj_meta_arith` grava o
  resultado em `ra` (`setnumV(ra, lj_vm_idiv(...))`), então o `setnumV` escrevia
  em `BASE+0`.
- **Correção:** `ins_arithpre none`, desvio próprio e `addu`/`daddu RA, BASE, RA`
  no slot de atraso, nos dois arquivos — a mesma forma que `vm_riscv64.dasc` e
  `vm_loongarch64.dasc` já usavam (`daddu` no mips64: `addu` sinal-extende o
  resultado de 32 bits e estragaria o ponteiro).
- **Placar depois da correção (run `52631164384`):** mips **804/791/5/8** e
  mips64 **805/791/6/8** (antes: 766/750/8/8 e 767/750/9/8). Fecharam
  `53_cdata_idiv`, `53_idiv`, `regression/08_bcdump` e o `make ffiabi` (struct de
  dois dobros devolvida por valor) nos dois alvos. Restam: `54_tbc`/`<close>`
  (morre nos dois; no mips64 o subteste `[on] "<close> closes at the end of the
  block, in reverse order"` reprova **antes** da morte) e `regression/11_close_jit`
  (morre nos dois). O `regression/13_math_round_sign` fechou junto: o
  `math_round` do VM de mips e mips64 devolve **número** (`b ->fff_resn`), mas
  `LJ_FPRND_NARROW` dizia que estreitava para inteiro, e o traço virava 0 onde o
  interpretador mantinha `-0.0`; a alça passou a listar mips e mips64 no lado que
  não estreita (run `52631596745`: mips **804/794/2/8**, mips64
  **805/794/3/8**, e os quatro testes do caso passando nos dois).
- **Lição de método:** mips e mips64 são dois dynasm independentes; corrigir um
  e ver o outro com o sintoma idêntico parecia código velho, e o que descartou
  isso foi o sha da fonte publicado pelo próprio job (`vm_mips.dasc` igual nos
  dois, `lj_vm.S` diferente).
- **Segunda frente, `<close>` (medido, ainda aberto):** a sonda
  `test/tools/mips/tbcprobe.lua` (`make tbcprobe`) caminha o fechamento de escopo
  em treze passos, e o resultado é o mesmo nos **dois** alvos e nas **três**
  configurações (JIT ligado, `IDIV_NOJIT=1`, e `TBC_NOGC=1` com o coletor
  parado):

  | passo | mips | mips64 |
  |-------|------|--------|
  | 1 — um ciclo completo do coletor com 2000 tabelas | passa | passa |
  | 2 — `do local x <close> = nil end` | **morre** entre a declaração e a marca seguinte | **morre** no mesmo ponto |

  Ou seja: **o coletor não tem culpa** (o ciclo do passo 1 passa) e a morte não
  está na saída do bloco (`BC_UCLO`), e sim na **declaração** (`BC_TBC`) — a
  marca `antes da declaração` sai, a `depois da declaração` não.
- **O que o traço do emulador já descartou:** `lj_state_tbcopen` **é chamada e
  volta** (a história de símbolos mostra `lj_BC_TBC` → `lj_state_tbcopen` ×6-9 →
  `lj_BC_TBC` ×12 → morte), o argumento `o` é `BASE+RA` válido e o `kidx` vem do
  campo D (`0x0003032a` = `BC_KSTR` a seguir, `a2 = 2` = o índice que o parser
  gravou com `bcemit_AD`, que é onde ele mora: `_(TBC, base, ___, str, ___)`
  declara o campo C, mas `lj_parse.c:2824` usa `bcemit_AD` — o mips lê D, que é
  o certo, e é o `kidx` usado só na mensagem de "não fechável"). O que morre é o
  **despacho imediatamente seguinte**: `jr at` com o slot de atraso já executado
  e registradores coerentes (`INS` = `BC_KSTR`, `DISPATCH` = tabela, `RA` = 16).
- **Terceira frente, `<close>` (diagnóstico com `-g` e `addr2line`, resolvido na
  etapa 36):** a linha `qemu` da matriz passou a construir com `XCFLAGS=-g
  TARGET_STRIP=:` e o passo permanente “Trace the fault of the to-be-closed
  probe” roda a sonda mínima `test/tools/mips/tbcprobe.lua` sob
  `-singlestep -d in_asm,cpu`. O ELF é PIE (primeiro `LOAD` em vaddr 0) e o qemu
  carrega o convidado em `0x40000000` (mips32) ou `0x4000000000` (mips64): sem
  descontar essa base o `addr2line` devolvia `?? ??:0` e o `nm` escolhia `_gp`.
  Com a subtração da base (run `52645950827`), os dois alvos deram o mesmo
  retrato: `at = lj_BC_UGET+0x0`, `ra = lj_BC_TBC+0x18`,
  `pc = lj_BC_UGET+0x18` (`lw t5,16(t0)` no mips; `ld a4,40(a6)` no mips64) com
  `t0 = 0x20206d61` (“  ma”, dado de string lido como ponteiro). O `addr2line`
  nomeia `lj_BC_TBC` e `lj_BC_UGET`, e o `objdump` cruzado situa a leitura da
  falha em `src/vm_mips.dasc:4057` / `src/vm_mips64.dasc:4283` (`BC_UGET`) e o
  retorno em **`src/vm_mips.dasc:4187` (`lw BASE, L->base`)** /
  **`src/vm_mips64.dasc:4406` (`ld BASE, L->base`)** — linhas **antes da
  correção** (o `lj_vm.S` gerado não tem `.loc`, então o número da linha `.dasc`
  vem da correspondência das instruções desmontadas).
- **Mecanismo:** `BC_TBC` restaurava `BASE` de `L->base` depois de chamar
  `lj_state_tbcopen`, mas **não gravava `BASE` em `L->base` antes da chamada**.
  Os outros oito backends (`arm`, `arm64`, `loongarch64`, `ppc`, `riscv64`,
  `s390x`, `x64`, `x86`) gravam. No mips o `CARG2 = BASE+RA = 3ecfebd8` e o
  `RA = 0x10` fixavam `BASE = 3ecfebc8`, enquanto o `L->base` obsoleto era
  `3ecfebf0` (40 bytes acima); `BC_UGET` lia `FRAME_FUNC(BASE)` no endereço
  errado, `uvptr` virava `0x20206d61` e a carga dava `Bus error` (135), sem
  JIT e sem coletor. Além disso, `lj_state_tbcopen` usa `L->base` para atualizar
  `L->top` quando o valor é fechável, então o `L->base` obsoleto também
  corrompia a semântica de `__close` nos passos que não morriam.
- **Correção:** `|   sw BASE, L->base` em `src/vm_mips.dasc:4183` e
  `|   sd BASE, L->base` em `src/vm_mips64.dasc:4402`, antes de `load_got
  lj_state_tbcopen`. A sonda isolada passou de `[2:135] [3:135] [5:139]
  [9:139] [10:135/139] [12:139]` para **`[1:0]`…`[13:0]` nos dois alvos**, e a
  contagem de chamadas a `lj_state_tbcopen` subiu de 9/6 para 82/77.
- **Placar antes e depois, por alvo** (antes: run `52645304202`; depois: run
  `52646417351`, com `54_tbc` e `regression/11_close_jit` verdes nos dois):

  | alvo | antes | depois | falhas antes |
  |------|-------|--------|--------------|
  | mips | 804 testes, 794 passam, **2 falham**, 8 pulos | **842 testes, 834 passam, 0 falham, 8 pulos** | `54_tbc`, `regression/11_close_jit` |
  | mips64 | 805 testes, 794 passam, **3 falham**, 8 pulos | **842 testes, 834 passam, 0 falham, 8 pulos** | `54_tbc` (2 asserções) e `regression/11_close_jit` |

  A diferença de denominador (804/805 → 842) vem dos casos acrescentados ao
  catálogo de teste entre as duas rodadas, não de pulos novos. O `make ffiabi`
  de mips64 ficou verde e a suíte e o `ffiabi` de mips64 passaram a ser gate;
  o `make ffiabi` de mips ainda reprova em struct de dois dobros por valor e
  virou o **DEBT-077**.
- **Instrumentação permanente:** o passo “Trace the fault of the to-be-closed
  probe” publica `tbcopen`/`tbc`, `at`/`ra`, o resultado do `addr2line`/`nm`
  deslocados pela base PIE, a linha do `BC_TBC` de cada alvo e os treze códigos
  de saída de `TBC_ONLY` — sem reprovar o job.

## DEBT-076 — a marcação de `ud->uv` recursa e estoura a pilha C numa cadeia de userdata [resolvido na 36]

- **Origem:** encontrado pela revisão de desenho da etapa 35 (consolidação de
  ChatGPT, Claude e Grok sobre `__gc` em tabelas) · **Categoria:** coletor ·
  **Criticidade:** alta · **Prioridade:** P1
- **Local:** `src/lj_gc.c:69` (`gc_marktv(g, &gco2ud(o)->uv)` dentro de
  `gc_mark`), `src/lj_obj.h:323-332` (`GCudata` com `TValue uv` em vez do
  `void *` do público), `src/lib_debug.c:298-311` (o setter).
- **Problema:** o fork guarda um **valor Lua** no user value do userdata e o
  marca com `gc_marktv()`, que chama `gc_mark()` de novo. Quando o valor é outro
  userdata, essa chamada recursa: `ud1.uv = ud2, ud2.uv = ud3, …` vira uma
  cadeia de quadros na **pilha C**, um por elo. Acima do tamanho da pilha o
  processo morre por `SIGSEGV` — não é erro de Lua, é estouro de pilha nativa, e
  portanto não é pegável com `pcall`.
- **Evidência (medida nesta árvore, x86-64, `ulimit -s` = 8192):** a sonda nova
  `test/tools/gcuvprobe.lua` (`make gcuvprobe`, `GCUV_CHAIN=<n>`) monta a cadeia
  com `newproxy(true)` e o setter real do fork (`debug.setuservalue`, que passa
  pela barreira) e coleta:

  | elos | resultado |
  |------|-----------|
  | 10 000 · 100 000 · 150 000 · 200 000 · 250 000 | `verdict: PASS` |
  | 300 000 · 1 000 000 · 3 000 000 | **`exit 139`** (SIGSEGV) |

  O ponto de virada fica entre 250 000 e 300 000 elos com 8 MB de pilha, o que
  dá ~28 bytes de quadro por elo. O protótipo **sem recursão** do dono passou com
  **3 000 000** de elos.
- **Sonda:** `make gcuvprobe` (padrão 1 000 000 de elos; `GCUV_CHAIN` muda). O
  passo "Probe the user value chain in the marker" do job x86-64 roda os dois
  tamanhos e publica os códigos de saída **sem reprovar o job** — o defeito é o
  registro, não a surpresa.
- **Correção proposta:** marcar a cadeia sem recursão (fila explícita de
  objetos a marcar, ou marcar `uv` pelo mesmo caminho cinza que o resto do
  coletor usa). Encerramento: `GCUV_CHAIN=3000000` termina em `verdict: PASS`,
  suíte e ASan verdes, e a conferência de que `uv` nasce **inicializado** (nil) e
  de que toda escrita nele passa pela barreira (`lj_gc_barrier`, que o setter do
  fork já chama).
- **Triagem (etapa 9):** execucao — a sonda reproduz em segundos nesta máquina,
  o protótipo do dono já passou com 3 milhões de elos e o caminho de correção
  não depende de outra arquitetura.
- **Correção e prova (etapa 36):** `gc_mark()` em `src/lj_gc.c:59` passou a
  percorrer a cadeia `ud->uv` **por iteração de cauda no mesmo quadro**: marca
  `mt`, `env` e as referências de `SBufExt` do userdata corrente, e se `uv` é
  outro userdata branco troca `o = gcV(uvp)` e repete o corpo; quando `uv` não
  é userdata ou não é branco, chama `gc_marktv(g, uvp)` e sai. A semântica de
  marcação é a mesma (os mesmos objetos ficam pretos na mesma ordem), mas o
  consumo de pilha C passou a ser constante. A inicialização conferida em
  `src/lj_udata.c:25` (`setnilV(&ud->uv)`) e a barreira em
  `src/lib_debug.c:308` (`lj_gc_barrier(L, ud, &ud->uv)`) estavam corretas e
  não mudaram. Com `GCUV_CHAIN=3000000 make gcuvprobe`: **`verdict: PASS
  3000000`** (antes: `exit 139` já em 300 000); `make test` **842/834/0/8** e
  `make asan` **842/834/0/8**. O passo “Probe the user value chain in the
  marker” do job x86-64 deixou de ser `continue-on-error`, passou a cobrir
  250 000 e 3 000 000 de elos e a exigir `verdict: PASS` nos dois.
- **Relacionados:** DEBT-033 (a rodada de `__gc` em tabela mexe no mesmo
  `gc_mark`/`gc_marktv`), DEBT-037.

## DEBT-077 — mips devolve struct de dois dobros por valor com bytes errados no `make ffiabi` [resolvido na 36]

- **Origem:** separado do DEBT-075 quando o `<close>` fechou nos dois alvos
  (etapa 36) · **Categoria:** FFI / ABI · **Criticidade:** alta · **Prioridade:** P2
- **Local:** `src/lj_ccall.c` e `src/lj_asm_mips.h` (convenção de chamada de
  retorno de struct por valor no mips O32).
- **Problema (medido no run `52646417351`, job `qemu (mips, …)`):** `make ffiabi`
  reprova com exit 2 em `struct de dois dobros devolvido por valor`:
  `obtido 1.0869923418311e-311, esperado 1497.75`. As outras verificações,
  incluindo struct de 32 bytes devolvido por valor e varargs com dez inteiros e
  oito dobros, passam; no mips64 o mesmo `make ffiabi` passa inteiro. A suíte
  de mips fecha **842/834/0/8** e o defeito é só da ABI de retorno.
- **Sonda:** `make ffiabi CC=mips-linux-gnu-gcc` sob
  `qemu-mips-static -L /usr/mips-linux-gnu src/luajit` — é o próprio passo
  “Check the FFI calling convention of this architecture” da matriz, que
  publica o `verdict:` e mantém mips não bloqueante só nesse passo até fechar.
- **Triagem (etapa 9):** execucao — a sonda reproduz no CI a cada push, sem
  dependência de hardware ou emulador novo; a causa (registradores de retorno
  `v0`/`v1` e o slot de atraso do `jalr` na chamada C) ainda não foi isolada.
- **Sonda mínima antes da correção (etapa 36):** `test/tools/mips/pairprobe.c`
  e `pairprobe.lua` (`make pairprobe`), com o oráculo C compilado pelo mesmo
  compilador cruzado, os argumentos `double` isolados e os **bytes crus** do
  resultado. Antes da correção (run `52653363897`): `p.x = 0`,
  `p.y = 1.0869923417994547e-311`, `bytes: 0000000000000000000002003fffef38`,
  `ffi.abi: fpu=true softfp=false`; o diagnóstico inline asm capturou
  `$a1=$a2=$a3=00000000`, `16sp=00000200 20sp=3fffef38` e `$f12=$f14=0`.
  A desmontagem `-S` do próprio GCC (`__mips_fpr 0`, `__mips_hard_float 1`,
  o32 FPXX) mostrou que `abi_pair_return` lê o primeiro `double` de
  `$a2/$a3` e o segundo de `16($sp)` quando há ponteiro oculto de retorno em
  `$a0`, ao passo que `abi_args(double,double)` sem retorno de struct usa
  `$f12`/`$f14`. Seis assinaturas adicionais (`abi_pdi`, `abi_pid`, `abi_pdd`,
  `abi_id`, `abi_di`, `abi_ddi`) fixaram a regra geral.
- **Mecanismo e correção:** no o32, o slot de FPR `nfpr` corresponde ao par de
  GPR `2*nfpr` (`$f12` ↔ `$a0/$a1`, `$f14` ↔ `$a2/$a3`). Quando um inteiro ou
  o ponteiro oculto de retorno de struct ocupa um desses GPRs, o GCC FPXX
  passa os `double` seguintes em GPRs/pilha, não em FPRs. `CCALL_HANDLE_REGARG`
  de mips hard-float em `src/lj_ccall.c:488` passou a exigir
  `ngpr == 2*nfpr` para usar a via de FPR, caindo em `CCALL_HANDLE_GPR`
  (com alinhamento de par de registradores) quando há deslocamento. O caminho
  de retorno em si (`CCALL_HANDLE_STRUCTRET` → `cc->retref = 1`, ponteiro em
  `gpr[0]`) estava correto e não mudou.
- **Prova e placar por alvo** (antes: run `52646417351`; depois: run
  `52656494737`):

  | alvo | antes | depois |
  |------|-------|--------|
  | mips | suíte 842/834/0/8; `make ffiabi` **FAIL** (`1.0869923418311e-311` contra `1497.75`); `make pairprobe` **FAIL** | **suíte 842/834/0/8, `make ffiabi` verde e `make pairprobe` PASS** (`bytes: 3ff8000000000000c002000000000000`, `verdict: PASS`) |
  | mips64 | suíte 842/834/0/8, `make ffiabi` e `make pairprobe` PASS | inalterado: **842/834/0/8, `ffiabi` e `pairprobe` PASS** |

  Os passos “Check the FFI calling convention” e “Probe the two-double struct
  return” deixaram de ser não bloqueantes, e a suíte de mips entrou no gate;
  o único `continue-on-error` da matriz que resta é o do ppc (MIK-86).
- **Relacionados:** DEBT-075 (de onde foi separado), DEBT-037.

## DEBT-078 — `__gc` em tabelas: integração do patch de orientação atrás de flag [resolvido na 36]

- **Origem:** integração autorizada do patch anexado `luajit-b82d612-tabgc.patch.txt`
  (652 linhas, escrito para `b82d612` do LuaJIT original, **não** para este
  fork) · **Categoria:** GC / compatibilidade Lua 5.2+ · **Criticidade:** alta ·
  **Prioridade:** P2
- **Local:** `src/lj_arch.h:895` (`LJ_TABGC`, ligada por padrão desde a etapa
  37; `LUAJIT_DISABLE_TABGC` para desligar), `src/lj_gc.c`, `src/lj_gc.h`, `src/lj_obj.h`, `src/lj_ircall.h`,
  `src/lj_ffrecord.c`, `src/lib_base.c`, `src/lj_api.c`, `src/lj_serialize.c`,
  `src/lj_state.c`, `src/vm_{arm,arm64,mips,mips64,ppc,x64,x86}.dasc`.
- **Problema:** neste fork, como no LuaJIT 2.1, `__gc` só roda para userdata e
  cdata (`test/cases/regression/02_metamethods.lua`, `BEHAVIOUR-PIN(5.2)`).
  A orientação anexada propõe o mecanismo para tabelas, com seis lacunas
  declaradas pelo próprio autor: apenas x86-64 validado, ordem global entre
  userdata e tabelas não demonstrada, custo do recorder sem `__gc` não medido,
  ausência de AddressSanitizer, e (não declarada mas crítica para este fork)
  o recorder JIT podia bypassar o registro.
- **Sonda e prova integral:** `make tabgcprobe` (default ligado)
  roda `test/tabgc/tabgc.lua` pelo harness e dois oráculos C:
  `test/tabgc/tabgc-close.c` (1 000 tabelas alcançáveis finalizadas em ordem
  inversa no `lua_close`) e `test/tabgc/tabgc-close-ud.c` (três tabelas e dois
  userdata intercalados: `0:ud-B 1:ud-A 2:tab-C 3:tab-B 4:tab-A`, ordem global
  userdata → tabelas em ordem inversa de registro). O caso Lua cobre ordem
  inversa com ciclos (`312`), `__gc` tardio sem registro, tabelas fracas
  (valor fraco removido antes, chave fraca preservada durante e removida
  depois), ressurreição sem segunda finalização, erro sem corromper a fila,
  laço quente 100/100 com trace compilado, `TNEW` sem stores, metatabela
  dinâmica adquirindo `__gc` a meio do laço e 10 000 passos incrementais.
- **Adaptações ao fork e divergências (ADR-061):** vetor lateral único em
  alocação única (registro fraco à frente, pilha forte pendente no fim), bit
  `LJ_GC_TABREG = 0x80`, registro antes da gravação da metatabela em
  `LJLIB_ASM(setmetatable)`, `lua_setmetatable` e `serialize_get`, separação
  conservativa na fase atômica, convergência de chaves fracas, drenagem em
  `GCSfinalize` e `lua_close`, `IRCALLDEF_TABGC` condicional em `lj_ircall.h`
  e `lj_ir_call(J, IRCALL_lj_gc_checkfin, tr, mt)` no recorder de
  `setmetatable`. Os `.dasc` de x64/x86 ganharam o teste de `nomm`/`MM_gc`
  e os outros oito backends caem no fallback C; todos os dez foram montados
  no CI. `test/run.lua`/`test/harness.lua` ganharam os features `tabgc` e
  `not_tabgc` para pular o pin de 5.1 somente no build com a flag.
- **Placar e lacunas fechadas:** na entrega da etapa 36 o build padrão era
  **842/834/0/8** e o opt-in **842/832/0/10**; depois da decisão do dono na
  etapa 37 (DEBT-033) o default passou a ser **844/834/0/10**, com
  `make tabgcprobe` 2/2 (PASS nos dois oráculos C e no caso integral) e
  `make -s compat` incluindo `tabgcprobe`; **AddressSanitizer** (`make asan`
  com oráculos instrumentados) sem erro em suíte e oráculos; **segunda
  arquitetura** arm64 nativa no `multiarch.yml` no default ligado e
  `IRCALL_lj_gc_checkfin` compilado; **custo do recorder sem `__gc` medido** em
  2 000 000 de `setmetatable({}, mt)` traced: 0,001 s × 2 com
  `LUAJIT_DISABLE_TABGC` contra 0,056–0,057 s (28–29 ns/iter) no default
  ligado, custo aceite do registro incondicional que mantém o caso de
  metatabela dinâmica correto. Gate no job `flags` de `ci.yml` com
  `LUAJIT_DISABLE_TABGC` (844/834/0/10, os 2 skips nomeando a flag removida).
- **Relacionados:** DEBT-033 (fechado na 37: default ligado), DEBT-076.

## DEBT-079 — gc_mark exigia branco duas vezes no primeiro userdata [resolvido]

- **Origem:** defeito preexistente no fork, introduzido no percurso iterativo
  de `ud->uv` por `46ba0ada` (DEBT-076). Em `7519458e:src/lj_gc.c`, a linha
  63 já tinha removido o branco quando a linha 71 o exigia de novo. Sem
  asserções, limpar os mesmos bits duas vezes mascarava o erro.
- **Anterioridade:** o [A/B do PR 3](https://github.com/mikhail-miguel/LuaJIT/blob/8422b6f1013ab655c8c960150fe375fc8dfb5271/docs/audit/env-per-chunk.md)
  registrou `gc_mark: mark of non-white object` e saída 134 em `7519458e`,
  `2693890d` e `8422b6f1`, em `t` e `tE`. A base e `8422b6f1` têm o mesmo
  blob de `src/lj_gc.c` (`448e67cb`). A sonda nova reproduziu 134 nas quatro
  combinações formadas por essas duas árvores sem correção e os dois modos.
- **Correção:** manter a transição da entrada e mover as duas verificações
  internas e `white2gray` para depois de `o = gcV(uvp)`. Só um sucessor
  userdata ainda branco passa por esse ponto. A cabeça e cada sucessor
  entram cinza no corpo do laço. O teste de branco interrompe ciclos.
  A ordem de visita e o uso constante da pilha C permanecem iguais.
- **Auditoria:** uma duplicação, na cabeça dessa cadeia. Em `gc_marktrace`
  há uma transição condicionada a branco. `gc_mark_mmudata` repõe branco
  antes de marcar. A fila de tabelas, as raízes, upvalues abertas,
  travessias e convergência de chaves fracas usam guardas de cor.
  `gc_propagate_gray` consome objetos cinza e `propagatemark` os torna
  pretos. As barreiras não antecipam `white2gray`. `gc_mark_str` limpa
  branco diretamente, sem entrar em `gc_mark`. No gerador de build,
  `reallymarkobject` de `src/host/minilua.c` tem uma transição e
  `marktmu` repõe branco antes da chamada. Nenhuma outra duplicação encontrada.

```sh
git log -S'chain of userdata' -- src/lj_gc.c
git grep -nE 'white2gray|~LJ_GC_WHITES|mark of non-white|reallymarkobject|gc_mark\(' 7519458e -- 'src/*.c' 'src/*.h'
git grep -nE 'gc_marktabs|gc_mark_mmudata|gc_converge|gc_propagate_gray|gc_marktrace|gc_mark_str\(|gc_marktv\(' 7519458e -- src/lj_gc.c
```

Prova em Linux x86-64 com `test/tools/gcmark.lua`. Para o controle lexical,
em cópia isolada de `8422b6f1`, copiar apenas a sonda e o `src/lj_gc.c`
corrigido e usar `GCMARK_LEXICAL=1`. Para reproduzir a falha, copiar só a
sonda sobre cada revisão anterior e executar o estresse com asserções.

```sh
export TZ=UTC
ulimit -c 0
make clean
make -j4 XCFLAGS='-DLUA_USE_ASSERT -g'
export GCMARK_LEXICAL="${GCMARK_LEXICAL:-0}"
export LUAJIT_TEST_INTERPRETER='src/luajit test/tools/gcmark.lua'
for mode in t tE
do
  export GCMARK_MODE="$mode"
  src/luajit test/tools/gcmark.lua test/run.lua || exit 1
  src/luajit test/tools/gcmark.lua || exit 1
done
unset LUAJIT_TEST_INTERPRETER
GCUV_CHAIN=3000000 src/luajit test/tools/gcuvprobe.lua
make clean
make -j4
src/luajit test/run.lua
make asan
```

A sonda carrega o runner pai e cada runner filho no modo pedido, valida a
primeira upvalue e preserva os modos escolhidos pelos casos individuais.
Na base, `tE` aceita o modificador sem criar `_ENV`. No controle do PR 3
a sonda exige `_ENV` em `tE`. Por modo, com JIT ligado e desligado juntos:

| Árvore corrigida | Execuções | Passaram | Falharam | Ignoradas |
|---|---:|---:|---:|---:|
| 7519458e com correção | 844 | 834 | 0 | 10 |
| 8422b6f1 com correção isolada | 866 | 856 | 0 | 10 |

Nos quatro ensaios de estresse, cada execução verificou 2.000 tabelas
finalizadas uma vez por identidade, 256.000 userdata, ciclos e retenção
durante coletas completas. A cadeia de 3.000.000 de elos passou com
asserções. A suíte normal da base corrigida teve 844 execuções, 834
aprovações, zero falhas e dez casos ignorados.
Com ASan, a suíte repetiu esse placar. Os dois casos adicionais de
`tabgcprobe`, ambos os oráculos C de fechamento e o estresse nos dois
modos com `ASAN_OPTIONS=detect_leaks=0` passaram.

## DEBT-080 — vetores de declaração global não liberados após erro do parser [resolvido]

- **Origem:** fork, defeito preexistente à implementação de `_ENV` lexical.
  O controle `7519458e` já tinha `gdecl` e `gdeclc` em `FuncState` e `names`
  e `attrs` locais de `parse_gdecl`. O controle mesclado `4c843755` apresentou
  o mesmo vazamento: a sonda C, compilada sem asserções, detectou saldo
  não nulo em 26 de 36 estados, inclusive em `t`, sem `_ENV` lexical.
  A fonte `global x; return missing` retorna erro de sintaxe e o fechamento
  com asserções aborta por vazamento de 72 bytes em x86-64.
- **Correção:** uma pilha de declarações de propriedade de `LexState`,
  liberada por `lj_lex_cleanup` após o retorno protegido de `cpparser` em
  `lua_loadx`, tanto em sucesso como em erro. Cada `FuncState` guarda seu
  índice inicial e o tamanho do prefixo visível. Os nomes pendentes só se
  tornam visíveis após a análise do inicializador. O término de função
  restaura o topo, sem liberar a memória compartilhada. Os nomes continuam
  ancorados nas tabelas de constantes; índices, não ponteiros para o vetor,
  sobrevivem a realocações causadas por funções aninhadas.
- **Auditoria:** `bcstack`, `vstack` e o buffer `sb` já pertenciam ao estado
  léxico e são liberados pela mesma rotina. Protótipos e tabelas de constantes
  são objetos do GC; não requerem liberação manual no parser. A busca abaixo
  inventaria as alocações explícitas do lexer e parser.

```sh
git grep -nE 'lj_mem_|lj_buf_|malloc|freevec' -- src/lj_parse.c src/lj_lex.c
git grep -nE 'lj_lex_setup|lj_lex_cleanup|cpparser' -- src/lj_load.c
make gdeclprobe
```

- **Prova:** `gdeclprobe` cria e fecha 36 estados independentes, abrangendo
  sintaxe inválida, rejeição semântica, duplicação, atributos, funções
  aninhadas, crescimento do vetor e fontes válidas nos modos `t` e `tE`.
  Além da mensagem de erro ou do resultado esperado, o alocador da sonda
  verifica saldo zero (exceto em arquitetura de 64 bits sem GC64, que usa o
  alocador próprio). A sonda integra `make compat`, o job de asserções e
  `make asan` com `detect_leaks=1`. O runner usa `os.exit(0)`; a cobertura
  de fechamento deve ser ampliada por etapa opt-in independente, preservando
  o comportamento do runner normal até medir efeitos de finalizadores e
  das plataformas. A sonda C não depende dessa mudança.

## DEBT-081 — contratos de %q e read em Lua 5.2.4 [resolvido]

- **Origem:** PR #8, base `16fdef06`. A matriz premiava literais numéricos
  para infinitos e NaN e aceitava `L` sem asterisco.
- **Correção:** `string.format` cita os não finitos com a conversão da
  biblioteca C. `io.read` e `file:read` rejeitam `L` antes de consumir
  a linha. Preservados finitos, `buffer:putf`, iteradores e `*L`.
- **Evidência:** `test/cases/52_string.lua`, `test/cases/52_base.lua` e
  `test/tools/audit/freshness_probe.lua` com `LUA52-FMT-Q-INF` e
  `LUA52-IO-READ-L`. O pacote oficial está identificado em
  `docs/audit/divergence-results.json`. Para validar, extraia os arquivos
  de `lua-5.2.4/src/` em `/tmp/lua-official/lua-5.2.4/`.

## DEBT-082 — cobertura e controles do PR 9 [resolvido no escopo local]

- **Origem:** a ponta `f3d3182a` importou hashes de commits ausentes do
  histórico, manteve o total Windows anterior e testou opções de GC sem
  consultar a disponibilidade da biblioteca 5.4.
- **Correção:** regenerar com histórico local, exigir 892 testes no Windows,
  respeitar gc_modes e executar sonda explícita na configuração 5.5.
- **Limites:** `docs/audit/contracts.md` registra as doze sondas e os riscos
  das quatro mudanças avaliadas. O oráculo FFI em PPC continua pendente
  no DEBT-003. A limitação do DEBT-002 permanece. O desenho não implementa
  gravação de BC_TBC. A validação remota permanece pendente.
