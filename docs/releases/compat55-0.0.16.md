# LuaJIT 2.1 compat55-0.0.16: compatibilidade parcial com Lua 5.5

Décima sexta release de compatibilidade deste fork. **Uma mudança de
comportamento:** `table.nkeys()` e `table.isempty()` passam a existir. São
**extensões de fork** (nenhuma versão de referência do Lua as tem), então a
matriz **não** muda (ADR-046).

* Tag: `v2.1-compat55-0.0.16` — âncora dos artefatos desta página.
* **Commit exato da base herdada do LuaJIT: `b82d612`** (`v2.1`, intocada).
  Todo o trabalho está em `v2.1-compat55`; a diferença entre as duas é
  `git log b82d612..v2.1-compat55`.
* Binário: `luajit-2.1-compat55-0.0.16-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.16-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.16-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.16-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **330 casos, 660 execuções** (JIT ligado + desligado), verdes nos dois
  modos e em todas as arquiteturas do CI (x86-64, arm64 nativo, arm e ppc sob
  qemu). Matriz **89 verificações — 61 OK, 6 partial, 22 absent**, inalterada.
  Catálogo **54 itens — 4 abertos, 50 fechados**, nenhum P1 aberto, inalterado.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.

## O que muda comportamento

**`table.nkeys(t)` e `table.isempty(t)` (openresty, item 5 da fila do inventário
de forks).** As duas respondem à mesma pergunta — "quantas chaves esta tabela
tem?" — e por isso entram juntas:

* `nkeys(t)` conta chave da **parte array** e da **parte node**. Não é `#`:
  `#` devolve uma borda, e uma tabela com buraco tem mais borda do que chaves
  (`{1, 2, nil, 4}` tem 3 chaves e borda 4). Valor `false` é chave; `nil` não é.
* `isempty(t)` é `nkeys(t) == 0` parando na primeira chave encontrada.

*Prova diferencial:* `test/tools/refprobe/table_count.lua` roda **igual** sob o
fork do OpenResty compilado do `refs/remotes/fork/openresty_luajit2`
(LuaJIT 2.1.1796874287) e sob esta árvore — 15 linhas idênticas, cobrindo as
quatro formas de tabela, buracos contra `#`, tabela que perde chaves, valor
`false`, as mensagens de erro de argumento, o campo depois do `require` e um
laço quente.

**O traço trata as duas de forma diferente, e isso é o miolo do item.** `nkeys`
vira uma chamada de C dentro do traço (`IRCALL_lj_tab_nkeys`): o número pode
mudar a qualquer momento, então a resposta é sempre lida em tempo de execução.
`isempty` calcula a resposta **no momento da gravação** e mantém a chamada em
tempo de execução como **guarda** contra ela — um traço gravado com a tabela
vazia sai do traço assim que a tabela ganha uma chave, em vez de responder `true`
para sempre.

*Contraprova:* removendo a guarda do gravador, o caso
`test/cases/ext_table_count.lua` falha em "isempty leaves a trace recorded on an
empty table when it fills"; com a guarda, os 8 testes passam nos dois modos.

## O que entra sem mudar comportamento

* `test/cases/ext_table_count.lua` — 8 testes, dois modos: contrato das duas
  funções, as duas provas de traço (a guarda do `isempty` e a tabela que cresce
  sob `nkeys`) e as mensagens de erro.
* `test/cases/legacy_surface.lua` passa a exigir `table.nkeys` e `table.isempty`
  entre as extensões que nenhuma etapa pode remover.
* `docs/compat/01-inventory.md`: duas linhas novas na tabela das extensões do
  fork, com origem, contrato e a sonda que prova cada uma.

## Pendências declaradas

* As mensagens de erro de argumento saem com `'?'` no nome da função (DEBT-052,
  desvio declarado na etapa 10), igual na origem.
* Sem linha de matriz para as duas funções, e não haverá enquanto nenhuma versão
  de referência do Lua as adotar (ADR-046).
* `LUA54-ISTAILCALL` segue ABSENT (ADR-039); os 6 PARTIAL não mudaram.
* DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado com a próxima mudança de
  bytecode. Esta release não mexe no bytecode.
* O resto da fila do inventário (itens 6 a 12) **não** entrou aqui.
