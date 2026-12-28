# 05 — Fila de trabalho e riscos abertos

Documento curto por decisão da etapa 6c: aqui fica **o que fazer em seguida**,
na ordem. A lista completa de débitos — com localização, evidência, impacto,
alternativas e condição de encerramento — é
[`../audit/technical-debt.md`](../audit/technical-debt.md) (DEBT-*). O que já foi
entregue está em [`03-state.md`](03-state.md).

## Bloqueantes da etapa 7

Nenhum. A etapa 7 (linguagem 5.5: `global`, `for` com controle somente leitura,
`table.create`) pode começar.

## Antes da etapa 7 (baratos, protegem o que já existe)

| # | item | por quê agora |
|---|------|---------------|
| 1 | **DEBT-001** — `BCDUMP_VERSION` para ≥ `0x80` | um `.luac` gerado por qualquer build anterior é aceito e **derruba o processo** (crash reproduzido na 6c); é uma linha |
| 2 | **DEBT-039** — job x86-64 no CI por push | hoje a suíte só roda em x86-64 quando alguém publica uma tag |
| 3 | **DEBT-044** — checagem de `make inventory` no mesmo job | matriz defasada só é pega no release |
| 4 | **DEBT-040** — resumo (`GITHUB_STEP_SUMMARY`) do ppc | o verde do CI esconde a falha do ppc |

## Fila da etapa 7

1. `global` e `global <const>` (parser + reserva da palavra; matriz
   `LUA55-GLOBAL-KW`, `LUA55-GLOBAL-RESERVED`).
2. `for` com variável de controle somente leitura (mesmo passe do parser;
   matriz `LUA54-FOR-READONLY`).
3. `table.create` (biblioteca; matriz `LUA55-TABLE-CREATE`).
4. Medir com `make bench` e acrescentar carga de parser/laço (DEBT-038).

## Depois da etapa 7, por custo crescente

| ordem | item | nota |
|-------|------|------|
| 1 | **DEBT-024** — flags `LUAJIT_DISABLE_*` | hoje compilam e quebram a suíte (36/18/26 falhas); decidir entre suportar (`H.features` + job) ou remover |
| 2 | **DEBT-036 + DEBT-037** — x86 e mips/mips64 | x86 não monta com GCC 12; mips/mips64 sem comando registrado; o contêiner do CI já tem o que falta |
| 3 | **DEBT-002** — `<close>` desliga a gravação de traço | doze tentativas de traço abortadas com `NYI: bytecode UCLO` num laço quente |
| 4 | **DEBT-005** — `ipairs` com `__index` | tentativa da etapa 4 deu segfault; o diagnóstico está no catálogo |
| 5 | **DEBT-003** — `//` em cdata | completar a 5.3 no FFI |
| 6 | **DEBT-032** — `_ENV` léxico | hoje falha em silêncio (sandbox que não isola) |
| 7 | **DEBT-025 + DEBT-026** — alvo de ASan e harness com processo por arquivo | a receita de ASan já está em [`../build.md`](../build.md) §5 |

## Riscos abertos

| risco | impacto | mitigação atual |
|-------|---------|-----------------|
| ppc sem execução (emulador não decodifica `0xfc17048e`) | regressão de ppc invisível | job não bloqueante com traço `-d in_asm`; DEBT-040 |
| x86/mips/mips64 sem execução | handlers novos gerados e nunca rodados | catálogo DEBT-036/DEBT-037; geração verificável só para x64 |
| modelo de número aproximado (ADR-002/021) | `math.type(3.0)` responde `integer` | desvio declarado na matriz e testado |
| `_ENV` ausente | sandbox 5.2 não isola | documentado em [`../semantics.md`](../semantics.md) §6 e DEBT-032 |
| `string.dump` entre builds (DEBT-001) | crash | regra prática em [`../interfaces.md`](../interfaces.md) §3.5: não carregar `.luac` de outro build até a correção |
| suíte nova, sem cobertura medida | ponto cego | DEBT-027 (medir cobertura de C) |

## Itens verificados na etapa 6c que **não** são débito

Não repita a investigação: `#cdata` (herdado do upstream, sem impacto de
compatibilidade), `__gc` em tabela e `math.maxinteger` (decisões registradas,
ADR-010/ADR-017), "cadeia de `__call` limitada a 7" e "fast path do `UCLO` só em
x86/x64" (afirmações antigas **erradas**: o limite é 1 nível, e os sete
back-ends têm o atalho). Detalhe e comandos em
[`../audit/technical-debt.md`](../audit/technical-debt.md), última seção.
