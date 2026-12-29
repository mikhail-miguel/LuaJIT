# LuaJIT 2.1 compat55-0.0.18: compatibilidade parcial com Lua 5.5

Décima oitava release de compatibilidade deste fork. **Nenhuma mudança de
comportamento:** esta é uma release **só de ferramenta**, declarada como tal. O
que muda é a saída do `luajit -bl`, que passa a listar as constantes, a nova
opção `-bL`, que põe a linha de origem de cada instrução na listagem, e o
terceiro argumento de `jit.util.funcbc`. Nada em `src/*.c` do núcleo, nada na
semântica da linguagem, nada na matriz de conformidade (ADR-046).

* Tag: `v2.1-compat55-0.0.18` — âncora dos artefatos desta página.
* **Commit exato da base herdada do LuaJIT: `b82d612`** (`v2.1`, intocada).
  Todo o trabalho está em `v2.1-compat55`; a diferença entre as duas é
  `git log b82d612..v2.1-compat55`.
* Binário: `luajit-2.1-compat55-0.0.18-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.18-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.18-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.18-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **341 casos, 682 execuções** (JIT ligado + desligado), verdes nos dois
  modos e em todas as arquiteturas do CI (x86-64, arm64 nativo, arm e ppc sob
  qemu). Matriz **89 verificações — 61 OK, 6 partial, 22 absent**, inalterada.
  Catálogo **54 itens — 4 abertos, 50 fechados**, nenhum P1 aberto, inalterado.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam:
  a listagem não entra no bytecode nem no formato dele.

## O que muda comportamento

**Nada.** `-bl`/`-bL` são ferramenta de depuração e `jit.util.funcbc` é a
introspecção de `jit.util`; nenhum programa Lua muda de resultado por causa
desta release, e o bytecode gerado por `-b` é o mesmo de antes. As três
superfícies foram **medidas contra a origem compilada**, não inventadas:

**`jit.util.funcbc(fn, pc [, lineinfo])`** devolve um terceiro valor — a linha de
origem da instrução, por `lj_debug_line` — quando o terceiro argumento é
verdadeiro. Sem ele, ou com `0` explícito, continua devolvendo dois valores, e
fora do proto continua devolvendo nenhum. É o que a origem faz (`608553a7`).

**`luajit -bl` passa a listar as constantes** antes das instruções: `KGC` para as
de GC (string entre aspas, truncada em 40 caracteres com `~` e com controle
escapado; proto como `fonte:linha`; tabela como `table`) e `KN` para as de
número (`9f6ec7f4`). O resto da linha de instrução não muda.

**`luajit -bL`** implica `-l` e prefixa cada instrução com `[linha]`
(`608553a7`); `-bl` continua sem a linha.

*Prova diferencial:* `test/tools/refprobe/bclist.lua` roda nas duas árvores
(fork do OpenResty compilado do `refs/remotes/fork/openresty_luajit2`, LuaJIT
2.1.1796874287) e compara nome de opcode, partes do modo, linha e aridade — não
a codificação numérica, que este fork renumerou na etapa 8. As **127 linhas da
origem** e as **130 desta árvore** diferem em exatamente três linhas, todas
`KN 0 …`, pela divergência abaixo; `-bl` e `-bL` sobre
`test/tools/refprobe/bclist_input.lua` saem **idênticos**, 25 linhas cada.

**Divergência declarada (ADR-047).** A lista `KN` da origem começa no índice 1,
mas a tabela de números de um proto é indexada a partir de 0 — `funck(fn, 0)` é
válido e uma instrução `KNUM 0` o referencia. A origem imprime o valor na linha
da instrução e omite a constante da lista (`return 2^40, 1e300` lista só a de
índice 1); aqui a lista começa em 0. Quem sincronizar com a origem mexe nessa
linha de `src/jit/bc.lua`.

*Contraprova:* tirando a chamada de `bckgc` e o repasse de `lineinfo` no
`bcline`, `test/cases/ext_bclist.lua` falha em **8 execuções** — as de KGC/KN e
as de linha; com os dois no lugar, os 10 testes (20 execuções) passam.

## O que entra sem mudar comportamento

* `src/lib_jit.c` — `jit.util.funcbc` com o terceiro argumento opcional.
* `src/jit/bc.lua` — `bckgc()` com as constantes e `lineinfo` em
  `bcline`/`bcdump`.
* `src/jit/bcsave.lua` — a opção `-L`, o uso atualizado e `bclist` repassando
  `lineinfo`.
* `test/cases/ext_bclist.lua` — 10 testes, dois modos: constantes antes das
  instruções, os três tipos de `KGC`, truncamento e escape, `KN` a partir do
  índice 0, lista sem e com linha, aridade de `funcbc`, `pc` fora do proto e a
  linha de comando (`-bl`, `-bL`, uso).
* `test/tools/refprobe/bclist.lua` e `bclist_input.lua` — a sonda e a entrada que
  ela lista.
* `docs/compat/01-inventory.md` ganha a seção "Ferramenta (fora da matriz)";
  `docs/compat/04-decisions.md` ganha a ADR-047.

## Pendências declaradas

* A lista `KN` difere da origem por decisão (ADR-047), não por acidente: a
  sonda mostra a linha, e é a única diferença dela.
* `-bl`/`-bL` não entram na matriz e não vão entrar: são ferramenta, e a matriz
  mede o que o Lua de referência tem (ADR-046).
* O caso da linha de comando só roda o que o processo filho devolve; num alvo
  cruzado sem emulador (o `arm` do CI roda sob qemu, então roda) ele se cala em
  vez de falhar.
* `LUA54-ISTAILCALL` segue ABSENT (ADR-039); os 6 PARTIAL não mudaram.
* DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado com a próxima mudança de
  bytecode. Esta release não mexe no bytecode.
* O resto da fila do inventário (itens 8 a 12) **não** entrou aqui.
