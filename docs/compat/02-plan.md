# 02 — Plano de desenvolvimento

Este plano cobre a manutenção e evolução contínuas do compat55. A base continua
sendo LuaJIT 2.1 (`b82d612`); a superfície legada Lua 5.1 deve permanecer
compatível, e a matriz acompanha os contratos das referências Lua 5.2, 5.3, 5.4
e 5.5. Compatibilidade é medida por recurso e por versão: não se promete
paridade completa quando o modelo de valores ou a arquitetura do LuaJIT não
representa fielmente um recurso.

O roteiro das etapas abaixo preserva o histórico e as decisões de implementação.
Quando o texto histórico indicar trabalho pendente, prevalecem os estados da
tabela e o plano contínuo desta página.

Cada mudança deve ser pequena, reproduzível e revisável. O commit que a entrega
inclui testes e atualiza a documentação técnica afetada; uma alteração de
compatibilidade também regenera `matrix.md` e `baseline.txt`.

## Visão geral

| # | etapa | versão | uso | risco | escopo | estado |
|---|-------|--------|-----|-------|--------|--------|
| 0 | fundação | — | 5 | 1 | suíte de testes, inventário executável, documentação | concluída |
| 1 | aditivos da 5.2 | 5.2 | 5 | 1 | `rawlen`, `table.pack/unpack`, `package.searchers`, `coroutine.running`, `debug.getuservalue`, `%q` numérico | **concluída** |
| 2 | metatabela da 5.2 | 5.2 | 4 | 3 | `__len` em tabelas, `__pairs`/`__ipairs`, `__gc` em tabelas | **concluída** |
| 3 | bibliotecas 5.3 isoladas | 5.3 | 5 | 2 | `utf8`, `string.pack/unpack/packsize`, `math.random` inteiro | **concluída** |
| 4 | aritmética 5.3 | 5.3 | 5 | 4 | `//`, `__idiv`, `math.type/tointeger/ult`, aritmética bit a bit | **concluída**, com limites de representação registrados |
| 5 | biblioteca 5.4 | 5.4 | 3 | 2 | `warn`, `coroutine.close`, `debug.setcstacklimit`, modos do coletor, `__name` | **concluída** |
| 6 | linguagem 5.4 | 5.4 | 3 | 5 | `<const>`, `<close>` + `__close`, variável de controle de `for` read-only | **concluída**; a restrição do `for` é opt-in |
| 7 | linguagem 5.5 | 5.5 | 2 | 4 | `global`, `table.create`, `collectgarbage("param")`, cadeia `__call` | **concluída**, com suporte parcial declarado |
| 8 | C API 5.2+ | 5.2–5.4 | 2 | 2 | `lua_rotate`, `lua_isinteger`, `lua_geti/seti`, auxiliares `luaL_*` e superfícies correlatas | **concluída** na 0.0.35, conforme a matriz |
| 9 | C API 5.4+ | 5.4 | 1 | 4 | `lua_newuserdatauv`, `lua_getiuservalue/setiuservalue` | **concluída** na 0.0.35, com semântica parcial documentada |
| 10 | ciclo contínuo de qualidade | 5.1–5.5 | 5 | variável | bugs, lacunas de compatibilidade, desempenho, qualidade e documentação | **ativo**; critérios abaixo |

Estimativas de uso: 5 = praticamente todo código moderno; 4 = bibliotecas;
3 = código de aplicação com recursos avançados; 2 = embedders e tooling;
1 = casos raros.

## Plano atual — ciclo contínuo de qualidade e compatibilidade

**Estado de referência:** release 0.0.35; inventário de 89 verificações:
Lua 5.1 — 4/4 OK; Lua 5.2 — 43 OK, 1 parcial, 1 ausente; Lua 5.3 — 13 OK,
3 parciais, 5 ausentes; Lua 5.4 — 10 OK, 3 parciais, 1 ausente; Lua 5.5 —
3 OK, 2 parciais. Totais: **73 OK, 9 parciais e 7 ausentes**. O estado por
recurso e a evidência executável estão em [`matrix.md`](matrix.md),
[`baseline.txt`](baseline.txt) e [`../audit/technical-debt.md`](../audit/technical-debt.md).
A última rodada validada, após a release 0.0.35, está registrada em
[`12-ciclo-continuo-0.0.35.md`](12-ciclo-continuo-0.0.35.md): 73 OK, 9 parciais,
7 ausentes, sem débito executável aberto e sem otimização aceita sem ganho
reprodutível.

### 1. Encontrar, reproduzir e corrigir bugs

1. Priorizar falhas reproduzíveis por gravidade e alcance: corrupção/crash,
  resultado incorreto, regressão de compatibilidade, falha de build e, por
  último, problemas de diagnóstico ou manutenção.
2. Antes da correção, registrar entrada mínima, resultado esperado e observado,
  versão de Lua de referência, modo JIT e arquitetura afetada. Usar comparação
  diferencial quando o comportamento tiver oráculo definido.
3. Corrigir a causa raiz e adicionar uma regressão que falhe antes da mudança.
  Rodar o caso com JIT ligado e desligado e, se a mudança depender de backend,
  ABI, FFI, GC ou assembly, adicionar/usar uma sonda e exigir validação no alvo
  correspondente ou declarar explicitamente o que não foi executado.
4. Não fechar uma falha com uma alteração apenas de teste, documentação ou
  mensagem: o resultado deve ser explicado pela causa corrigida ou por uma
  decisão de desvio aceita e documentada.

### 2. Ampliar compatibilidade sem quebrar a base

Tratar Lua 5.1 como contrato de compatibilidade retroativa e Lua 5.2–5.5 como
referências versionadas. Atualizar os oráculos para a última versão de patch
suportada em cada linha e preservar a versão exata usada em cada evidência.
Uma futura versão de Lua só entra no escopo suportado depois de haver referência
reproduzível, inventário próprio e testes; não se infere suporte apenas por
semelhança de sintaxe.

Ordem de trabalho para a matriz vigente:

1. Resolver divergências **PARTIAL** reproduzíveis, sem remover interfaces
  legadas nem mudar silenciosamente a semântica 5.1. Prioridades atuais incluem
  o contrato de `_ENV` (5.2), limites de `string.pack`, `math.type` e
  `lua_isinteger` (5.3), a restrição opt-in do controle de `for`, coletor
  generacional e uservalues da API C (5.4), e `global`/`collectgarbage("param")`
  (5.5).
2. Triar itens **ABSENT** por impacto e viabilidade: `select` com índice fora
  de faixa (5.2); subtipo inteiro e operações bit a bit associadas (5.3);
  `istailcall` (5.4); regras estritas de `global` e parâmetros de GC ainda não
  representados (5.5). Para cada item, escolher implementar, manter como
  parcial/ausente ou recusar explicitamente; registrar dependências de VM,
  bytecode, GC e ABI antes de alterar essas camadas.
3. Não fingir equivalência quando a representação atual impede fidelidade
  (por exemplo, inteiro nativo de 64 bits sobre o modelo numérico `double`).
  Nesses casos, manter o estado honesto da matriz e documentar consequências,
  alternativas e condição para reabrir a decisão.
4. Após cada mudança de compatibilidade, executar `make inventory`, revisar o
  diff da matriz/baseline e provar que o caso novo não reduz a superfície 5.1.

### 3. Medir desempenho, eficiência e qualidade

1. Para qualquer mudança em parser, VM, JIT, GC, tabela, FFI ou caminho quente,
  medir uma linha de base antes/depois com `make bench` e cargas específicas
  representativas. Registrar alvo, compilador, flags, mediana/amostras e ruído
  em `03-state.md`; não aceitar uma otimização sem demonstrar ganho, nem
  regressão material sem decisão explícita.
2. Preferir otimizações localizadas, legíveis e sustentadas por perfil/sonda.
  Preservar fast paths sem feature e conferir custo adicional em memória,
  tempo de compilação, código gerado e tamanho do executável quando pertinente.
3. Em alterações de baixo nível, validar compiladores e configurações relevantes
  (GCC/Clang, flags de build, GC64/32-bit, sanitizadores e arquiteturas afetadas).
  Resolver avisos novos e erros de análise/build introduzidos pela mudança;
  não ampliar a tarefa para refatorações sem relação direta.
4. Melhorar manutenção sem mudar comportamento por acidente: explicitar
  invariantes, reduzir duplicação local e manter testes/gates pequenos e
  diagnósticos claros. Refatoração que toca VM segue os mesmos critérios de
  benchmark e compatibilidade de uma mudança funcional.

### 4. Manter documentação técnica sincronizada

No mesmo conjunto de mudanças, atualizar o que a alteração torna necessário:

* `matrix.md` e `baseline.txt` para comportamento medido;
* `01-inventory.md`, `03-state.md` e `05-pending.md` para escopo, evidência,
  decisões e pendências;
* ADR e catálogo de dívida quando houver desvio, risco, dependência ou decisão;
* README, guias, documentação de API/build e notas/índice de release quando
  interfaces, comandos, compatibilidade ou comportamento público mudarem.

Remover afirmações desatualizadas no ponto em que forem encontradas e manter
contagens, versões, nomes de flags e limitações coerentes. `make docscheck`,
`make debtcheck` e o verificador do manifesto devem passar; documentação de
release deve descrever apenas o conteúdo efetivamente incluído e validado.

### Critérios para concluir uma entrega

* A causa/escopo está delimitado, com teste de regressão e revisão das chamadas
  afetadas.
* `make -s compat` passa; os testes diferenciais e alvos específicos exigidos
  pela alteração também passam, ou a limitação de execução fica registrada.
* Benchmark antes/depois foi feito para mudanças que podem afetar desempenho,
  e nenhuma regressão material ficou sem explicação e decisão.
* Matriz, estado, pendências e documentação pública estão alinhados; comandos de
  documentação e auditoria passam.
* A release mantém a base LuaJIT identificável e `v2.1` intocada; somente a
  branch pública `v2.1-compat55` recebe os commits do fork.

As prioridades mudam com novas falhas e evidências. A fila executável atual é
mantida em [`05-pending.md`](05-pending.md) e no catálogo de dívida, não por uma
lista estática de funcionalidades prometidas neste plano.

## Roteiro original por etapa (histórico)

As etapas seguintes preservam o escopo, as decisões e as provas da execução
inicial. O status vigente é o da tabela acima e da matriz; use o ciclo contínuo
para priorizar trabalho novo.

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

**Resultado posterior.** `ipairs` com `__index` foi implementado; `__gc` em
tabelas foi medido, integrado e ligado por padrão, com a flag
`LUAJIT_DISABLE_TABGC` para manter a alternativa. A decisão e os custos medidos
estão em ADR-061/062 e em `03-state.md`.

## Etapa 3 — Bibliotecas 5.3 isoladas (uso 5, risco 2) — concluída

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

## Etapa 4 — Aritmética 5.3 (uso 5, risco 4) — **concluída**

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

## Etapa 6 — Linguagem 5.4 (uso 3, risco 5) — concluída

**Escopo.** Atributos `<const>` e `<close>`, chamada de `__close` na saída do
escopo (normal, `break`, `goto` e erro).

**Risco.** `__close` exige registrar variáveis a fechar por escopo e chamá-las
nos quatro caminhos de saída, inclusive no unwinding de erro. É a mudança mais
invasiva do plano depois de `_ENV`.

**Resultado.** `<const>`, `<close>` e `__close` foram implementados e
validados nos caminhos de saída documentados; os limites do JIT e os desvios
restantes ficam na matriz e nas notas de estado.

## Etapa 7 — Linguagem 5.5 (uso 2, risco 4) — concluída

**Escopo original.** O comando contextual `global nome = ...` (a medição da ADR-027
mostrou que `global` **não** é palavra reservada na 5.5, e o fork segue a
referência), `table.create(narr, nrec)`, `collectgarbage("param")`, limite de
cadeia `__call` para 15.

**Entregue (etapa fechada na `compat-7`).** Parte 1: `global` (ADR-027,
`79284c6`). Parte 2: `table.create` (ADR-028). Parte 3:
`LUAJIT_ENABLE_LUA55COMPAT` com o `for` somente leitura, desligada por padrão
(ADR-029). A cadeia `__call` de até 15 objetos também foi concluída. A API
`collectgarbage("param")` recebeu suporte parcial na 0.0.35: `pause` e
`stepmul` podem ser lidos/escritos; parâmetros não representados pelo coletor
respondem `-1`. O estado medido permanece na matriz.

## Etapa 8 — C API 5.2+ (uso 2, risco 2) — concluída

**Escopo.** `lua_rawlen`, `lua_compare`, `lua_rotate`, `lua_absindex`,
`lua_pushglobaltable`, `luaL_requiref`, `luaL_tolstring`, `luaL_len`,
`luaL_getsubtable`, `lua_geti/seti`, `lua_isinteger` (emulado).

**Aceite.** Cada símbolo compilando e com teste em C (`test/api/`), além do
teste em Lua.

## Etapa 9 — C API 5.4+ (uso 1, risco 4) — concluída

`lua_newuserdatauv`, `lua_getiuservalue` e `lua_setiuservalue` foram
implementadas com sondas C e uma linha própria na matriz. A compatibilidade é
parcial enquanto o layout/contrato de uservalues não corresponder integralmente
à referência; consultar `LUA54API-UDUV` e as notas da release 0.0.35 antes de
ampliar a API.

## Riscos transversais

| risco | mitigação |
|-------|-----------|
| bytecode novo invalidar `string.dump` antigo | versionar o dump (`lj_bcdump.h`) e documentar que chunks pré-compilados precisam ser regerados |
| regressão de desempenho | `make bench` antes/depois em cada etapa que toca VM; números em `03-state.md` |
| divergência silenciosa | toda lacuna vira item `PARTIAL` na matriz, com explicação |
| arquitetura não testada | padrão copiado dos opcodes existentes + marcação explícita em `05-pending.md` |
