# LuaJIT 2.1 compat55-0.0.25: compatibilidade parcial com Lua 5.5

Vigésima quinta release de compatibilidade deste fork, e a segunda que
acrescenta **uma arquitetura**: o **s390x** (64 bits, **big-endian**, GC64,
dual-number, **sem compilador de traço**) passa a rodar a suíte inteira e a
metade L→C da ABI do FFI sob `qemu-s390x` no CI, como job bloqueante. O porte
entra pelo item 12b da fila do inventário de forks, do jeito que a fila mandou:
**só os commits do porte** (14, de nove autores, autoria preservada), e o que o
porte não sabia deste fork foi escrito aqui, com o defeito nomeado em cada
commit — o registro completo é [`../compat/10-s390x-port.md`](../compat/10-s390x-port.md).

É a primeira release deste projeto em que **um alvo big-endian termina a suíte**.
O `ppc` constrói e passa a ABI, mas a execução da suíte morre dentro do emulador
(MIK-86) — então até hoje o caminho big-endian era compilado, nunca medido. O que
ele mediu, e o que ele obrigou a consertar, está na §O que muda comportamento.

* Tag da release: **`v2.1-compat55-0.0.25`** → commit **`3bd5c75`** (medido com
  `git ls-remote` antes e depois do run da release, `52512009269`; os commits de
  documento que vierem depois não a movem).
* **Commit exato da base herdada do LuaJIT: `b82d612`** (branch `v2.1`,
  intocada). A diferença entre as duas é `git log b82d612..refs/tags/v2.1-compat55`.
* Referências no fechamento, medidas com `git ls-remote` (ADR-053):

  | ref | valor | avançou nesta sessão? |
  |-----|-------|-----------------------|
  | `refs/tags/v2.1-compat55` | `71b99d8` → **`3bd5c75`** | **sim** (`--force-with-lease`, a cada release) |
  | `refs/tags/v2.1-compat55-0.0.25` | **`3bd5c75`** | criada nesta release, imóvel depois |
  | `refs/heads/v2.1-compat55` | `1ef0c0d` | **não** — sessão de trabalho só escreve na própria branch |
  | `refs/heads/v2.1` | `b82d612` | não, e não deve |

  O nome `v2.1-compat55` existe como **tag** e como **branch**, e as duas não
  andam juntas: a referência publicada é a **tag**, a branch é histórico. Sempre
  que esta página citar `v2.1-compat55` sem qualificar, leia a tag.
* Binário: `luajit-2.1-compat55-0.0.25-linux-x86_64.tar.gz` (721 809 B).
* Código-fonte: `luajit-2.1-compat55-0.0.25-src.tar.gz` (1 765 167 B).
* Pacote Debian: `luajit_2.1+compat55-0.0.25-1_amd64.deb` (437 116 B), com o campo
  `Version:` em **`1:2.1+compat55-0.0.25-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **413 casos, 826 execuções** (JIT ligado + desligado) no x86-64, em 46
  arquivos, verdes. Em **cinco** alvos: x86-64 nativo, arm64 nativo, arm 32 bits,
  RISC-V 64 e **s390x** sob qemu — os dois últimos com o `make ffiabi` no gate.
  O convidado do s390x roda **um** modo (não há compilador) e conta **413
  testes, 400 verdes, 0 falhas, 13 pulados** — os 13 são 8 de `LJ_ARCH_NOJIT` e 5
  de callback do FFI, publicados por motivo no resumo do job. Matriz **89
  verificações — 61 OK, 6 partial, 22 absent**, inalterada. Catálogo **65 itens —
  11 abertos, 54 fechados**, nenhum P1 aberto.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.

## O que muda comportamento

Nada muda no x86-64: as 826 execuções nativas continuam idênticas. O que muda é
**onde** o mesmo comportamento existe (as arquiteturas que rodam a suíte passam
de quatro para cinco), e três coisas que passam a valer em **qualquer** alvo
big-endian:

**1. Rotas de metatabela no VM do s390x (`439ea5b`).** Quatro handlers que fazem
a semântica de `LJ_52META` visível estavam com o portão da flag errada no VM
importado: `#if LJ_52` (compat 5.2 completa, desligada) onde esta árvore usa
`#if LJ_52META` (só metatabela de tabelas, ADR-009). Como `LJ_52` é 0 por
padrão, as quatro ficavam compiladas fora: `BC_LEN` sem `lj_meta_len`, o retry do
`vmeta_len`, a fast function `pairs` e o ramo de `__len` do `BC_LEN`. Medido no
convidado: `#setmetatable({}, {__len = …})` valia 0 e **16 testes** de
`52_meta.lua` eram pulados porque a sonda `f.meta52` respondia falso. Depois:
`__len`, `__pairs` e `__ipairs` respondem como no x86-64.

**2. `ipairs` honra `__index` no s390x (`4c741bb`).** O `ipairs_aux` do alvo só
respondia pela parte array e o `ipairs` não checava metatabela; sete testes de
`53_ipairs.lua` falhavam. O conserto é o mesmo do riscv64: tabela com metatabela
cai no corpo em C, que resolve cada índice por `__index` e para no primeiro nil.

**3. `lua_hash()` passa a carregar as palavras em little-endian por contrato
(`4c741bb`).** Ele usava `lj_getu32()`, que é **nativo**: em big-endian, o mesmo
byte string dava outro valor, e a função existe nesta árvore justamente para
reproduzir os valores da origem (ADR-048). Em alvo little-endian **nada muda**;
em alvo big-endian os valores passam a ser os da origem — que é o que
`test/cases/ext_lua_hashstring.lua` compara. É mudança de comportamento
observável, e é de propósito.

**4. O cast de função Lua para ponteiro de função C falha com erro próprio no
s390x (`f362f52`, ADR-055).** Antes: `too many callbacks`, que descreve uma
tabela cheia que nunca foi construída. Agora: *"no support for callbacks on this
architecture"*. O alvo **não tem** trampolim de callback (o `vm_ffi_callback` do
porte é stub) e a lacuna está declarada — ver §O que fica declarado em aberto.

**5. Duas correções de teste que eram suposições de little-endian.** Em
`53_strpack.lua`, as expectativas de formato **nativo** (`'='` e sem prefixo)
estavam cravadas em little-endian e reprovavam um alvo BE por estar certo; as
duas ordens passaram a estar escritas e o alvo escolhe (a ordem nativa é
derivada de `<` e `>`, então um `'='` que não seja nenhuma das duas reprova em
vez de escolher no escuro). E o motivo de cada pulo passou a sair no resumo do
job, com a frase deixando de culpar uma flag que ninguém passou (`6e8c0e7`,
`7cd2c2b`).

## O que entra sem mudar comportamento

* O **porte em si**: 14 commits importados (`e978a61e..ad4bba9f`, 2019-04-17 a
  2026-09-14), **19 arquivos, +8 937/−1**, nove autores preservados, licença MIT
  (a mesma do `COPYRIGHT` desta árvore). `src/vm_s390x.dasc` (4 435 linhas),
  `src/lj_target_s390x.h`, `dynasm/dasm_s390x.lua`, `src/jit/dis_s390x.lua`,
  `dynasm/Examples/{run.sh,test_z_inst.c}` e os encaixes em `lj_arch.h`,
  `lj_ccall.c`/`.h`, `lj_ccallback.c`, `lj_err.c`, `lj_frame.h`, `lj_target.h`,
  `lj_asm.c`, `lib_jit.c`, `host/buildvm*.c`, `src/Makefile`.
* **`make s390xvm`**, dentro do `make compat`: monta a VM do alvo **sem cross
  compiler** (DynASM com as flags do alvo mais um `buildvm` de host), sai
  `lj_vm.S` com 3 301 linhas e `vmdef.lua` com os 108 opcodes.
* `test/tools/diag/s390x.lua` e a bancada do `diag.yml` para o convidado (a saída
  volta como anotação do job, que é o único canal que este ambiente alcança).
* `test/cases/regression/20_meta52_vm.lua`: pina as quatro superfícies de
  metatabela do VM uma por uma, para o próximo porte reprovar em vez de pular em
  silêncio.
* O job do CI passou a publicar **por que** cada teste não contou, com a contagem
  por motivo.

## O que fica declarado em aberto

* **Nível de confiança do s390x: "compila e roda a suíte inteira sob emulador,
  sem compilador de traço".** Não há hardware, não há runner hospedado da
  arquitetura, e nenhum número de desempenho foi medido.
* **Callbacks do FFI não existem no alvo** (DEBT-065, P2, ADR-055). O `make
  ffiabi` do s390x imprime **14 PASS e 2 SKIP**, e o caso de ABI da suíte roda a
  metade que chama C e pula a que chama Lua. O que se declara: **a direção C→Lua
  da ABI não foi verificada neste alvo**; a direção L→C foi, em 14 verificações.
* **Sinal do zero em `math.floor`/`math.ceil`** (DEBT-066, P3): `1/math.floor(-0.0)`
  dá `+inf` no s390x e `-inf` na referência, com os modos de arredondamento
  certos. A sonda roda no `diag.yml` a cada push; o conserto depende da PoP do
  z/Architecture antes de qualquer código.
* **A comparação com o `ppc` termina onde ele termina**: build e `ffiabi`
  verdes e bloqueantes, suíte **não** (emulador). As 13 falhas de semântica que
  esta rodada consertou **não** teriam sido encontradas pela outra testemunha
  big-endian — [`../compat/10-s390x-port.md`](../compat/10-s390x-port.md) §5.
* **Manutenção**: a árvore passa a ter **nove** VMs para conferir a cada mudança
  de bytecode, e o back-end importado não acompanha o upstream sozinho
  (DEBT-064).
