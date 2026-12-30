# LuaJIT 2.1 compat55-0.0.20: compatibilidade parcial com Lua 5.5

Vigésima release de compatibilidade deste fork. **Uma mudança de
comportamento:** duas funções de API C passam a existir — `lua_hashstring()` e
`lua_hash()`. É **extensão de fork** (o Lua de referência não as tem), então a
matriz **não** muda (ADR-046). Quem só escreve Lua não vê diferença nenhuma.

* Tag: `v2.1-compat55-0.0.20` — âncora dos artefatos desta página.
* **Commit exato da base herdada do LuaJIT: `b82d612`** (`v2.1`, intocada).
  Todo o trabalho está em `v2.1-compat55`; a diferença entre as duas é
  `git log b82d612..v2.1-compat55`.
* Binário: `luajit-2.1-compat55-0.0.20-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.20-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.20-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.20-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **359 casos, 718 execuções** (JIT ligado + desligado), verdes nos dois
  modos e em todas as arquiteturas do CI (x86-64, arm64 nativo, arm e ppc sob
  qemu). Matriz **89 verificações — 61 OK, 6 partial, 22 absent**, inalterada.
  Catálogo **54 itens — 4 abertos, 50 fechados**, nenhum P1 aberto, inalterado.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.
  O formato do bytecode não é tocado.

## O que muda comportamento

**`lua_hashstring(L, idx)` (tarantool/luajit `b8587faf`, item 9 da fila do
inventário de forks).** Devolve o hash que **esta** árvore usa para a string no
slot `idx` da pilha — o mesmo valor que a tabela de strings usa para internar e
procurar. Existe para código C que precisa procurar um nome numa tabela própria
sem recalcular o hash: é para isso que o Tarantool a introduziu.

**`lua_hash(str, len)`.** É o algoritmo **sem semente** da origem (o lookup3 de
Bob Jenkins), o mesmo que alimenta a tabela de strings lá. Aqui ele **não** é o
hash da tabela: esta árvore chaveia o hash com `LUAJIT_SECURITY_STRHASH` e a
semente do `global_State`, e o caminho para obter esse valor é
`lua_hashstring()`. A distinção está na ADR-048, no comentário do código e no
cabeçalho do caso.

*Prova diferencial:* `test/tools/refprobe/lua_hashstring.c` é um programa
compilado contra o `libluajit.a` das duas árvores (a origem é o
`tarantool/luajit` `tarantool/master`, que sai com `make -f Makefile.original`).
A seção 1 (`lua_hash`, 24 entradas — vazia, curtas, de 4 bytes, longas, com NUL
embutido e com byte alto) sai **idêntica**, e a seção 2 (propriedades de
`lua_hashstring`) também. A seção 3 sai diferente, e é a divergência declarada:
na origem `lua_hashstring(s) == lua_hash(s)` porque a tabela de lá não tem
semente; aqui o valor muda de `lua_State` para `lua_State`. Com
`-DLUAJIT_SECURITY_PRNG=0` a seção 3 fica reprodutível, e é assim que a sonda é
rodada desta árvore.

*Contraprovas (duas, de estado):* (a) fazendo `lua_hashstring` devolver
`lua_hash(...)`, o caso falha em 4 execuções ("o hash é chaveado" e "não é
`lua_hash` nesta árvore"); (b) zerando a semente em `lj_str_init`, falham as
mesmas 4. Com o código no lugar, os 8 testes (16 execuções) passam.

## O que entra sem mudar comportamento

* `src/lua.h` e `src/lj_api.c` — as duas declarações e as duas funções, com o
  comentário que separa "hash da tabela" de "algoritmo sem semente".
* `test/cases/ext_lua_hashstring.lua` — 8 testes, dois modos, pela API C via
  FFI num `lua_State` novo por teste: os 24 valores de `lua_hash` da origem,
  vazio igual a zero, independência do endereço, estabilidade de
  `lua_hashstring` (inclusive por índice negativo), string vazia, strings
  diferentes com hashes diferentes, hash chaveado entre dois estados e a
  separação entre `lua_hashstring` e `lua_hash`.
* `test/tools/refprobe/lua_hashstring.c` — a sonda, com as linhas de compilação
  nas duas árvores no cabeçalho.
* `docs/compat/01-inventory.md`: a seção de C API passa a registrar as duas
  funções; `docs/compat/04-decisions.md` ganha a ADR-048.

## Pendências declaradas

* A seção 3 da sonda não é comparável entre árvores — é o que a ADR-048 declara.
  A seção 1 é a prova de que o algoritmo portado é o da origem.
* `lua_hashstring` não checa o tipo do slot em build de release
  (`lj_checkapi` só existe com `LUA_USE_APICHECK`), igual na origem: passar algo
  que não é string é erro do chamador, não exceção Lua.
* O caso pula quando a construção não exporta os símbolos da API C
  (`H.test_if`), como o `54_resetthread.lua`; no CI os símbolos estão lá.
* `LUA54-ISTAILCALL` segue ABSENT (ADR-039); os 6 PARTIAL não mudaram.
* DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado com a próxima mudança de
  bytecode. Esta release não mexe no bytecode.
* O resto da fila do inventário (itens 10 a 12) **não** entrou aqui.
