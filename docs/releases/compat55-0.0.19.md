# LuaJIT 2.1 compat55-0.0.19: compatibilidade parcial com Lua 5.5

Décima nona release de compatibilidade deste fork. **Uma mudança de
comportamento:** `jit.prngstate()` passa a existir — leitura e escrita do estado
do PRNG do compilador. É **extensão de fork** (o Lua de referência não tem
`jit`), então a matriz **não** muda (ADR-046).

* Tag: `v2.1-compat55-0.0.19` — âncora dos artefatos desta página.
* **Commit exato da base herdada do LuaJIT: `b82d612`** (`v2.1`, intocada).
  Todo o trabalho está em `v2.1-compat55`; a diferença entre as duas é
  `git log b82d612..v2.1-compat55`.
* Binário: `luajit-2.1-compat55-0.0.19-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.19-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.19-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.19-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **351 casos, 702 execuções** (JIT ligado + desligado), verdes nos dois
  modos e em todas as arquiteturas do CI (x86-64, arm64 nativo, arm e ppc sob
  qemu). Matriz **89 verificações — 61 OK, 6 partial, 22 absent**, inalterada.
  Catálogo **54 itens — 4 abertos, 50 fechados**, nenhum P1 aberto, inalterado.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.

## O que muda comportamento

**`jit.prngstate([estado])` (openresty, item 8 da fila do inventário de forks).**
Sem argumento, lê o estado do PRNG do compilador como uma tabela de 8 inteiros:
as quatro palavras de 32 bits do `PRNGState`, cada uma partida em metade baixa e
metade alta. Com argumento — um inteiro ou uma tabela de até oito elementos —
troca o estado **antes** de devolver o anterior, na mesma tabela.

O contrato da origem **não** é o commit de 11 linhas que o inventário registra
(`8b510167`, que devolvia um inteiro): hoje ela devolve a tabela e aceita os dois
tipos de argumento. Foi esse contrato que a sonda mediu antes de escrever o
código, e é ele que o caso fixa.

O que entra na árvore para isso funcionar: o campo `PRNGState prng` no
`jit_State`, semeado de `g->prng` em `lj_trace_initstate`; a penalização de
bytecode passando a consumir `J->prng` (o PRNG do compilador, que é o que a
função controla); a mensagem `LJ_ERR_PRNGSTATE`; e a função em `src/lib_jit.c`,
com o ramo de build sem JIT devolvendo oito zeros.

*Prova diferencial:* `test/tools/refprobe/jit_prngstate.lua` roda **igual** sob
o fork do OpenResty compilado do `refs/remotes/fork/openresty_luajit2`
(LuaJIT 2.1.1796874287) e sob esta árvore — **21 linhas idênticas**: forma do
retorno, troca por inteiro, por par e por oito elementos, tabela vazia, `nil`
(que só lê), o limite de 32 bits, as sete mensagens de erro e o estado depois
dos erros. Como o estado inicial é semeado do sistema, a sonda só imprime
valores depois de fixar um estado conhecido.

*Contraprovas (duas):* (a) sem `J->prng = g->prng` no `lj_trace_initstate`, o
estado nasce zerado e o caso falha em "o estado nasce semeado do global_State";
(b) sem `J->prng = prng` no `lib_jit.c`, a escrita deixa de acontecer e o caso
falha em 8 execuções. Com as duas no lugar, os 10 testes (20 execuções) passam.

## O que entra sem mudar comportamento

* `test/cases/ext_jit_prngstate.lua` — 10 testes, dois modos: leitura, troca por
  inteiro/par/oito elementos, tabela vazia, `nil`, semente inicial não zerada,
  estado que sobrevive a compilações, as sete mensagens de erro e o estado
  depois de um erro recusado.
* `test/cases/legacy_surface.lua` passa a exigir `jit.prngstate` entre as
  extensões que nenhuma etapa pode remover.
* `test/tools/refprobe/jit_prngstate.lua` — a sonda, com a receita de execução
  nas duas árvores.
* `docs/compat/01-inventory.md`: linha nova na tabela das extensões do fork.
* A troca do PRNG da penalização para `J->prng` muda **qual** fluxo aleatório o
  compilador consome, não o resultado de programa nenhum: continua sendo um
  sorteio, agora do PRNG que a função controla.

## Pendências declaradas

* O ramo de build sem JIT (`LUAJIT_DISABLE_JIT`) devolve oito zeros e ignora o
  argumento; ele **não** é exercitado pelo CI, porque o runner chama `jit.on()`
  e essa construção recusa o comando. O caso tolera os dois mundos e a sonda
  mede só o mundo com JIT.
* A mensagem de erro de argumento sai com `'?'` no nome da função (DEBT-052,
  desvio declarado na etapa 10), igual na origem.
* Sem linha de matriz para a função, e não haverá enquanto nenhuma versão de
  referência do Lua a adotar (ADR-046).
* `LUA54-ISTAILCALL` segue ABSENT (ADR-039); os 6 PARTIAL não mudaram.
* DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado com a próxima mudança de
  bytecode. Esta release não mexe no bytecode.
* O resto da fila do inventário (itens 9 a 12) **não** entrou aqui.
