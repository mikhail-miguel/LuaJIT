# 05 — Fila de trabalho e riscos abertos

Documento curto por decisão da etapa 6c: aqui fica **o que fazer em seguida**,
na ordem. A lista completa de débitos — com localização, evidência, impacto,
alternativas e condição de encerramento — é
[`../audit/technical-debt.md`](../audit/technical-debt.md) (DEBT-*). O que já foi
entregue está em [`03-state.md`](03-state.md).

## Bloqueantes da etapa 7

Nenhum. A fila recomendada pela 6c foi executada na 6d (DEBT-001, DEBT-039,
DEBT-044, DEBT-040, DEBT-048): o gate de CI cobre x86-64, a matriz, o ppc como
pendente declarado e a documentação. A etapa 7 depende só de aprovação.

## Antes da etapa 7 (o que sobrou de barato)

| # | item | por quê | decisão necessária |
|---|------|---------|--------------------|
| 1 | **DEBT-024** — flags `LUAJIT_DISABLE_LUA52LIB/52META/54LIB` | compilam e quebram a suíte (36/18/26 falhas de 444); a documentação promete um build que não existe | governar os casos por `H.features` e criar job por flag, **ou** remover as flags com ADR |
| 2 | **DEBT-025** — alvo de sanitizador | a receita existe em [`../build.md`](../build.md) §5 e roda 444/444 sob ASan; falta virar `make asan` e job | nenhuma |

## Fila da etapa 7

1. `global` e `global <const>` (parser + reserva da palavra; matriz
   `LUA55-GLOBAL-KW`, `LUA55-GLOBAL-RESERVED`), com teste de quebra para código
   que hoje usa `global` como identificador comum.
2. `for` com variável de controle somente leitura (mesmo passe do parser;
   matriz `LUA54-FOR-READONLY`), com o mesmo teste contra código que atribui à
   variável de controle.
3. `table.create` (biblioteca; matriz `LUA55-TABLE-CREATE`).
4. Medir com `make bench` e acrescentar carga de parser/laço (DEBT-038).

## Depois da etapa 7, por custo crescente

| ordem | item | nota |
|-------|------|------|
| 1 | **DEBT-036 + DEBT-037** — x86 e mips/mips64 | x86 não monta com GCC 12; mips/mips64 sem execução; o contêiner do CI já tem o que falta |
| 2 | **DEBT-002** — `<close>` desliga a gravação de traço | doze tentativas de traço abortadas com `NYI: bytecode UCLO` num laço quente |
| 3 | **DEBT-005** — `ipairs` com `__index` | tentativa da etapa 4 deu segfault; o diagnóstico está no catálogo |
| 4 | **DEBT-003** — `//` em cdata | completar a 5.3 no FFI |
| 5 | **DEBT-032** — `_ENV` léxico | hoje falha em silêncio (sandbox que não isola) |
| 6 | **DEBT-026** — harness com processo por arquivo e *timeout* | a suíte roda em menos de 1 s, então só importa com carga hostil |
| 7 | **DEBT-041/042/043/045/046/049** — publicação | tag presa ao commit, proveniência dos artefatos, actions fixadas por SHA |

## Riscos abertos

| risco | impacto | mitigação atual |
|-------|---------|-----------------|
| ppc sem execução (emulador não decodifica `0xfc17048e`) | regressão de ppc invisível | job não bloqueante, estado no resumo do run e artefato com o traço `-d in_asm` (DEBT-040, fechado); execução segue pendente em DEBT-037/MIK-93 |
| x86/mips/mips64 sem execução | handlers novos gerados e nunca rodados | catálogo DEBT-036/DEBT-037 |
| modelo de número aproximado (ADR-002/021) | `math.type(3.0)` responde `integer` | desvio declarado na matriz e testado |
| `_ENV` ausente | sandbox 5.2 não isola | documentado em [`../semantics.md`](../semantics.md) §6 e DEBT-032 |
| suíte nova, sem cobertura medida | ponto cego | DEBT-027 (medir cobertura de C) |

## Itens verificados na etapa 6c que **não** são débito

Não repita a investigação: `#cdata` (herdado do upstream, sem impacto de
compatibilidade), `__gc` em tabela e `math.maxinteger` (decisões registradas,
ADR-010/ADR-017), "cadeia de `__call` limitada a 7" e "fast path do `UCLO` só em
x86/x64" (afirmações antigas **erradas**: o limite é 1 nível, e os sete
back-ends têm o atalho). Detalhe e comandos em
[`../audit/technical-debt.md`](../audit/technical-debt.md), última seção.
