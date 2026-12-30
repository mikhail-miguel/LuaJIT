# LuaJIT 2.1 compat55-0.0.22: compatibilidade parcial com Lua 5.5

Vigésima segunda release de compatibilidade deste fork. **Só ferramenta e
documentação: nenhuma mudança de comportamento.** O que entra é a extensão de
depuração `src/luajit-gdb.py` (item 10 da fila do inventário de forks), adaptada
a esta árvore, com sonda própria no CI. Nenhuma linha de `src/*.c` mudou, nenhum
caso de teste novo, o bytecode e a biblioteca estão como na 0.0.21.

* Tag: `v2.1-compat55-0.0.22` — âncora dos artefatos desta página.
* **Commit exato da base herdada do LuaJIT: `b82d612`** (`v2.1`, intocada).
  Todo o trabalho está em `v2.1-compat55`; a diferença entre as duas é
  `git log b82d612..v2.1-compat55`.
* Binário: `luajit-2.1-compat55-0.0.22-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.22-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.22-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.22-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **385 casos, 770 execuções** (JIT ligado + desligado), verdes nos dois
  modos e em todas as arquiteturas do CI (x86-64, arm64 nativo, arm e ppc sob
  qemu). Matriz **89 verificações — 61 OK, 6 partial, 22 absent**, inalterada.
  Catálogo **54 itens — 4 abertos, 50 fechados**, nenhum P1 aberto, inalterado.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.
  O binário é o mesmo da 0.0.21.

**Correção de contagem, declarada.** As notas anteriores (0.0.19 a 0.0.21)
repetiam "369 casos, 738 execuções". A medição desta release, com `make test`
sobre a árvore limpa, dá **385 casos, 770 execuções** — 40 arquivos de caso, 385
asserções por modo. O número antigo estava **velho** (vinha sendo copiado de
etapa para etapa) e não é possível dizer por qual etapa ele deixou de valer; o
que vale daqui em diante é o medido, e `docs/architecture.md`, `docs/build.md`,
`docs/README.md` e `docs/compat/03-state.md` foram corrigidos junto. Nenhum teste
foi acrescentado ou removido nesta release: a contagem mudou porque a medição
mudou, não a suíte.

## O que muda comportamento

**Nada.** Esta é a primeira release do fork cuja mudança inteira está **fora do
processo**: um arquivo Python ao lado do binário, carregado pelo gdb de quem
depurar. Quem só usa o `luajit` não é afetado; o `.deb` e o tarball de binário
continuam com o mesmo conteúdo de antes.

## O que entra sem mudar comportamento

* `src/luajit-gdb.py` — a extensão de gdb do fork, **955 linhas**. Base:
  `tarantool/luajit` `7396a120` (884 linhas, Python 3), a última revisão do
  arquivo na origem; o commit seguinte de lá o substitui por outro script
  (`luajit_dbg.py`), que não é este porte. Comandos: `lj-arch`, `lj-state`,
  `lj-gc`, `lj-stack`, `lj-tv`, `lj-str`, `lj-tab` e o novo `lj-exdata`.
* `test/tools/gdb/` — a prova: `program.lua` (programa determinístico: grava os
  dois ponteiros por thread, monta tabela mista, deixa um `<close>` pendente e
  para numa função C), `run.sh` (`gdb --batch`, oito comandos), `normalize.py`,
  `expected.txt` (a régua, 71 linhas) e `check.sh` (sonda + contraprova +
  guarda).
* `make gdbtest` e o job `gdb` do `ci.yml`, que roda o alvo **duas vezes**: num
  build com `CCDEBUG=-g`, onde a sonda tem de bater linha por linha com a régua e
  a contraprova tem de falhar; e num build sem `-g`, onde a única saída aceita é
  a recusa declarada.
* `docs/build.md` §6 (como usar), ADR-050 (as quatro adaptações), `F7` do
  inventário de forks e a §Etapa 22 de `docs/compat/03-state.md`.

## Por que "adaptada", e não "copiada"

O arquivo da origem **roda** nesta árvore — e mente em três pontos, medidos antes
de qualquer alteração, com um gdb de verdade sobre um build `-g`:

| comando | o que saía | a causa |
|---|---|---|
| `lj-state` | `VM state: LFUNC` para um estado que é **C** | mapa velho: aqui `LJ_VMST_*` é 0 INTERP, 1 C, 2 GC, 3 EXIT, 4 RECORD, 5 OPT, 6 ASM |
| `lj-state` | estado de traço em hexadecimal, sem nome | falta `LJ_TRACE_RECORD_1ST` = 0x12 entre RECORD e START |
| `lj-gc` | `Python Exception: There is no member named strmask` | a máscara da tabela de strings mora em `g->str.mask` (`StrInternState`) |

A renumeração de opcodes da etapa 8 **não** afeta o script: ele não decodifica
opcode, lê o campo `A` da última instrução da moldura, que está no mesmo lugar
com qualquer numeração. A estimativa da etapa 21 supunha o contrário e está
corrigida em `docs/compat/07-estimate-ports.md` §6.

O quarto ponto não é conserto, é acréscimo: **`lj-exdata`** mostra o que a origem
não tinha como mostrar — `exdata`, `exdata2`, `ntbc`/`sizetbc`, os deslocamentos
de `tbcvec` e o `stacksize` da thread. Foi o item 11 (ADR-049) e o `<close>`
(ADR-020) que criaram esses campos; um depurador cego para eles não serve
justamente onde eles importam.

## Como usar

```sh
make clean && make -j"$(nproc)" CCDEBUG=-g     # a extensão lê DWARF, não offsets
gdb -ex 'source src/luajit-gdb.py' -ex 'break lj_cf_os_clock' -ex run \
    -ex 'lj-stack' -ex 'lj-state' --args src/luajit -e 'os.clock()'
```

O nome `src/luajit-gdb.py` é o que o gdb **auto-carrega** para um executável
chamado `luajit` (`<binário>-gdb.py` ao lado dele); em sessão interativa,
`add-auto-load-safe-path src` libera o auto-load. Em `--batch` ele é recusado
pela política de caminho seguro, e é por isso que a sonda usa `source` explícito.

Sem informação de depuração a extensão **recusa carregar**, com mensagem
própria: `luajit-gdb.py failed to load: no debugging symbols found for
libluajit`. Ela não tenta adivinhar estrutura por offset — um script que carrega
pela metade responde com lixo.

## Prova

*Régua.* Oito comandos sobre o programa determinístico, saída normalizada (só
endereços → `ADDR` e os quatro contadores do alocador → `N`; `0x1234`, `0x5678`,
`sweepstr: 0/512`, `tbc: 1 pending of 4 slots` e `delta=8` ficam **literais**),
71 linhas comparadas por `diff`. Quatro execuções seguidas deram saída idêntica;
o job `gdb` repete no runner a cada push.

*Contraprova.* O verificador troca `exdata` por `exdata2` numa cópia do script e
exige que a comparação **falhe** — sem isso, a régua provaria que o script
imprime alguma coisa, não que lê o campo que promete.

*Guarda.* Build sem `-g`: a única saída aceita é a recusa declarada.

*Duas versões de gdb.* A régua é comparada com o gdb da imagem do CI (15.x) e,
na árvore de desenvolvimento, com um gdb 17.2 estático. As linhas de cortesia que
uma versão diz e a outra não (`Using host libthread_db library`,
`[Thread debugging using libthread_db enabled]`, `Reading symbols from
<caminho>`, `Missing separate debuginfos`) são descartadas pelo normalizador, e o
resto continua literal. O primeiro run do job reprovou exatamente por uma dessas
linhas — o normalizador aprendeu a lista e o run seguinte passou.

*Ambiente.* Não há `gdb` no ambiente de trabalho deste fork (medido: `gdb`,
`lldb`, `gdb-multiarch` ausentes; compilar do fonte exige `m4`/`autoconf`/
`makeinfo`/cabeçalhos de gmp-mpfr, que também não existem). A prova local usou um
**gdb 17.2 estático com Python**, binário de um `.deb` publicado no GitHub, e o
job do CI instala o `gdb` da imagem por `apt` — dois gdb diferentes, mesma régua.

## Pendências declaradas

* A regra do item 10 está cumprida por inteiro — inclusive a parte que a
  estimativa dizia faltar (a prova fora do CI). O item sai da fila; o `F7` do
  inventário fica com o registro.
* `lj-bc` e `lj-trace`, citados na estimativa, **não existem** nesta versão da
  extensão: os comandos do arquivo portado são os oito listados acima. Corrigido
  na §6 de `docs/compat/07-estimate-ports.md`.
* DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado com a próxima mudança de
  bytecode. Esta release não mexe no bytecode.
* `LUA54-ISTAILCALL` segue ABSENT (ADR-039); os 6 PARTIAL não mudaram.
* O **item 12a** da fila (porte de RISC-V 64, 22 commits, suíte sob emulador no
  CI e caso de FFI cobrindo a ABI) é o próximo passo, aprovado; 12b s390x vem
  depois e 12c LoongArch só na rodada de toolchain.
