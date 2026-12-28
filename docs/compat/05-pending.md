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
