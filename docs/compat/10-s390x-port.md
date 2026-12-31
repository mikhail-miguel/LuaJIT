# 10 — O porte de s390x (item 12b da fila)

Documento de **obra concluída**: o que foi importado, de onde, sob que regra; o
que a suíte do convidado obrigou a escrever aqui; o que prova que roda; e o que
fica declarado em aberto — incluindo a comparação com o `ppc`, que é a outra
testemunha big-endian do repositório e **não termina a suíte**. A estimativa que
autorizou o trabalho está em [`07-estimate-ports.md`](07-estimate-ports.md) §3, e
a comparação com o que ela previu está na §6 abaixo. A decisão de declarar a
lacuna dos callbacks em vez de escrever um trampolim é a **ADR-055**; a de
importar só a série do porte é a **ADR-054**, que vale igual para este alvo.

## 1. O que entrou, de onde e com que licença

| item | valor |
|------|-------|
| origem | `openresty/luajit2`, branch `v2.1-agentzh`, série `s390x(...)` |
| série | **14 commits**, `e978a61e..ad4bba9f` (o primeiro de 2019-04-17, o último de 2026-09-14) |
| autoria | **nove autores**, todos preservados no cherry-pick: abhaysingh1722 (o commit inicial), Ilya Leoshkevich (3), Ulrich Weigand (2), Artiom Vaskov (2), Aditya Bisht (2), Andreas Arnez, J. Neuschäfer, Aleksei Nikiforov, lijunlong |
| importados | **14 de 14** — este porte não tem README próprio nem arquivo de licença, então não houve commit a recusar (diferente do riscv64, `09-riscv64-port.md` §1) |
| tamanho | **19 arquivos, +8 937/−1** |
| licença | **MIT**, o mesmo `COPYRIGHT` da base; nada novo a importar, o `COPYRIGHT` desta árvore não muda |
| o que **não** entrou | o resto da branch acima de `v2.1`: sincronização com o upstream (`Merge branch 'master'`), correções de x64/FFI/docs — não é porte (ADR-054 vale aqui sem alteração) |

Arquivos novos: `src/vm_s390x.dasc` (4 435 linhas), `src/lj_target_s390x.h`,
`dynasm/dasm_s390x.lua` (1 647), `dynasm/dasm_s390x.h`, `src/jit/dis_s390x.lua`
(1 593), `dynasm/Examples/{run.sh,test_z_inst.c}`.

Encaixes em arquivo existente: `lj_arch.h` (alvo `LUAJIT_ARCH_S390X`,
`LJ_TARGET_S390X`, `LJ_TARGET_EHRETREG 7`), `lj_ccall.c`/`lj_ccall.h` (a
convenção de chamada), `lj_ccallback.c`, `lj_err.c`, `lj_frame.h`, `lj_target.h`,
`lj_asm.c`, `lib_jit.c`, `host/buildvm.c`, `host/buildvm_asm.c`, `src/Makefile`.

O alvo é **64 bits, big-endian, GC64 e dual-number**, com acesso desalinhado
permitido, **sem compilador de traço**: `lj_arch.h` define `LJ_ARCH_NOJIT 1` e o
`buildvm -m vmdef` gera a VM inteira sem `-D JIT`. Isso não é detalhe de rodapé:
muda o que a suíte mede (§3) e é a razão de existir o modo de execução única
descrito na §2.

É o **único alvo big-endian que termina a suíte** neste repositório — e é por
isso que o item foi aprovado com "atenção declarada", não pelo valor da
arquitetura (§5).

## 2. O que foi escrito aqui, e por quê

O porte partiu de um `v2.1` anterior às etapas 1–9 desta árvore. Compilar não
bastava: o VM importado não conhece os opcodes que este fork acrescentou nem as
semânticas que ele liga por padrão — e, ao contrário do riscv64, aqui as
divergências **não apareceram como falha de teste**: apareceram como *pulo*
(16 testes) e como *morte do processo* (a sonda de ABI). Oito commits nossos,
cada um com o sintoma medido:

| commit | sintoma no s390x | causa |
|--------|------------------|-------|
| `8d4e2459` | o `buildvm -m vmdef` recusa o alvo ("undefined opcode") | o VM importado cobria **104 dos 108** opcodes: faltavam `BC_IDIVVN/NV/VV` (`//`) e `BC_TBC` (`<close>`); o `BC_UCLO` chamava `lj_func_closeuv` sem consultar `L->ntbc` |
| `cd31515` | a suíte abortava 45 arquivos com "JIT compiler permanently disabled" | a suíte rodava os dois modos num build sem compilador; passou a rodar **um** modo, com nota, e `H.needs("compiler")` nos oito casos que comparam compilado com interpretador |
| `f362f52` | `ffi.cast` de função Lua morria com "too many callbacks" | não existe trampolim de callback para o alvo: a tabela de slots nasce vazia. O erro passou a ser nomeado, a sonda conta `SKIP` e o caso da suíte se declara pulado (DEBT-065, ADR-055) |
| `4c741bb` | 7 falhas de `53_ipairs` e 1 de `ext_lua_hashstring` | o `ipairs_aux` do alvo respondia só pela parte array e o portão de metatabela estava sob `LJ_52`, não `LJ_52META`; e `lua_hash()` carregava palavras com `lj_getu32()`, que é nativo — em BE dava outro valor para os mesmos bytes |
| `4c741bb` | 4 falhas de `53_strpack` | não era defeito do port: as expectativas do arquivo estavam cravadas em little-endian para formatos **nativos** (`'='`). As duas ordens passaram a estar escritas, e o alvo escolhe |
| `6e8c0e7`, `7cd2c2b` | — | o motivo de cada pulo passou a sair no resumo do job, e a frase deixou de culpar uma flag que ninguém passou |
| `439ea5b` | 16 testes de `52_meta.lua` **pulados** (não falhando) | `#define LJ_52` é 0 por padrão: as quatro rotas de metatabela do VM (`BC_LEN` por `lj_meta_len`, o retry do `vmeta_len`, as fast functions `pairs`/`ipairs` e o `ipairs_aux`) ficavam compiladas fora. As quatro passaram a `LJ_52META` |

Infraestrutura que fica:

* `test/tools/s390x/vmcheck.sh` e o alvo **`make s390xvm`** (dentro do
  `make compat`): montam a VM do alvo **sem cross compiler** — DynASM com as
  flags do alvo (`-D S390X -D ENDIAN_BE -D P64 -D FFI -D DUALNUM -D FPU -D HFABI
  -D VER=`, **sem** `-D JIT`) mais um `buildvm` de host que codifica para ele.
  Sai `lj_vm.S` com **3 301 linhas** e `vmdef.lua` com 15 (108 opcodes);
* `test/tools/diag/s390x.lua` e a bancada do `diag.yml`: o convidado roda uma
  sonda de cada vez e a saída volta como **anotação**, porque o log do job e os
  artefatos vivem num host que este ambiente não alcança. Foi assim que o
  "too many callbacks" virou causa, e não hipótese;
* `test/cases/regression/20_meta52_vm.lua`: pina as quatro superfícies de
  metatabela uma por uma (fora e dentro de laço, erro propagado, tabela sem
  metatabela, `__index` e `__len` na mesma tabela). É o caso que o **próximo**
  porte vai reprovar em vez de pular em silêncio;
* o `make ffiabi` do alvo deixou de ser um gate tudo-ou-nada: as duas
  verificações de callback são `SKIP` **contadas** e nomeadas, e o resumo
  imprime os pulados.

## 3. O que prova

**Job bloqueante.** A matriz `qemu` do `.github/workflows/multiarch.yml` ganhou a
entrada `s390x` (`gcc-s390x-linux-gnu`, `qemu-s390x-static`, sysroot
`/usr/s390x-linux-gnu`, `host32: false`), com a suíte e o `make ffiabi` no gate.
Verde no run `52511046588` (commit `439ea5b`):

| verificação | resultado |
|-------------|-----------|
| suíte (um modo: o alvo não tem compilador) | **413 testes, 400 verdes, 0 falhas, 13 pulados** |
| os 13 pulados | 8 porque `LJ_ARCH_NOJIT` remove o compilador de traço; 5 porque o alvo não tem trampolim de callback (DEBT-065). Nenhum outro — o job publica a contagem por motivo desde `6e8c0e7` |
| `make ffiabi` | **14 verificações PASS, 2 SKIP** (as de callback), 0 falhas |
| `make s390xvm` | `lj_vm.S` 3 301 linhas, `vmdef.lua` 108 opcodes — igual à árvore |
| `arm64-native`, `qemu (arm)`, `qemu (riscv64)`, `qemu (ppc)` | inalterados; nenhuma arquitetura existente mudou de comportamento |
| `ci` (matriz nativa, inclui o job `flags`) | verde, com o pulo esperado de `LUAJIT_DISABLE_LUA52META` refixado em **54** (era 32: o caso novo acrescenta 22 execuções à superfície da flag) |

O caminho até esse verde está medido, e é o argumento deste documento: **29
pulados → 13**, e **13 falhas → 0**. A primeira suíte que rodou no convidado
(commit `4c741bb^`, run `52507656935`) deu `402 testes, 360 verdes, 13 falhas,
29 pulados`; cada uma das 13 está na tabela da §2 com a causa ao lado.

**Prova local, sem toolchain nem emulador.** `make compat` roda o `s390xvm`, a
matriz e a dívida; é o que se pode provar nesta máquina. A semântica é do
convidado.

## 4. O que fica declarado

* **Nível de confiança: "compila e roda a suíte inteira sob emulador, sem
  compilador de traço".** Não há hardware s390x nosso, não há runner hospedado
  da arquitetura, e nenhum número de desempenho foi medido — `make bench` sob
  emulador não é número de máquina.
* **O alvo é interpretador puro.** `LJ_ARCH_NOJIT 1` vem do porte (o
  `lj_asm_s390x.h` nunca existiu). Não é uma escolha desta rodada, e a suíte diz
  isso em cada execução: 8 testes pulam com o motivo escrito.
* **Callbacks do FFI não existem no alvo** (DEBT-065, ADR-055): o
  `vm_ffi_callback` do porte é stub ("NYI On big-endian") e o
  `callback_mcode_init` não tem gerador para a arquitetura. O cast de função Lua
  para ponteiro de função C falha com **"no support for callbacks on this
  architecture"**, a sonda de ABI conta 2 `SKIP`, e o caso de ABI da suíte roda
  a metade que chama C (struct por valor, varargs, `ldexp`) e pula a que chama
  Lua. **O que se declara é exatamente isso**: a direção C→Lua não foi verificada
  neste alvo; a direção L→C foi, em 14 verificações.
* **Sinal do zero em `math.floor`/`math.ceil`** (DEBT-066): `floor(-0.0)` e
  `ceil(-0.5)` devolvem zero **positivo** no alvo, como nas versões 5.3.6, 5.4.9 e 5.5.0.
  Lua 5.2.4 e o fork x86-64 devolvem `-0.0`; os modos de arredondamento estão certos (`floor(-1.5) = -2`,
  `ceil(-0.5) = 0`, `floor(0.5) = 0`). A mesma forma aparece num caminho
  aritmético (`1/(0*-1)` dá `+inf` no alvo e `-inf` no x86-64), e **não** está
  provado que seja a mesma causa. O caso `regression/13_math_round_sign.lua`
  continua verde porque ele pina *traço = interpretador*, não um valor absoluto.
* **O `lua_hash()` passou a ser little-endian por contrato** (`4c741bb`): em BE o
  mesmo byte string dava outro valor, e a função existe nesta árvore para
  reproduzir os valores da origem (ADR-048). É mudança de comportamento
  observável em alvo big-endian, e está na nota da release.

## 5. A comparação com o `ppc`, onde ele termina e onde não

O `ppc` (`powerpc-linux-gnu`, BE, 32 bits) é a outra testemunha big-endian do
repositório, e é **anterior** a este item. O que ele prova e o que ele não prova:

| | `ppc` | `s390x` |
|---|---|---|
| build cruzado | **verde**, bloqueante | **verde**, bloqueante |
| `make ffiabi` | **verde**, bloqueante | **verde**, com 2 `SKIP` declaradas |
| suíte | **não termina**: o convidado aborta dentro do emulador numa instrução que ele não decodifica, com e sem JIT, em código do próprio sysroot. O passo é `continue-on-error` e a substituição do emulador é o **MIK-86** | **termina**, 413/400/0/13 |
| o que isso significa | BE **compila** e a ABI **passa**; o que ele não faz é medir semântica | é a **única** execução BE de referência do repositório |

Consequência prática, e é o que o item 12b tinha de declarar: **as 13 falhas de
semântica da primeira suíte do s390x não teriam sido encontradas pelo `ppc`** —
elas exigem uma suíte que chegue ao fim. Duas delas são BE de verdade (as
expectativas nativas do `53_strpack` e o `lua_hash`), e as outras são o fork
mais novo que o VM importado. Se o `ppc` voltar a terminar (MIK-86), ele vira a
segunda testemunha; enquanto não voltar, um defeito de endianness que só apareça
sob emulação tem **um** lugar para aparecer, e é este job.

## 6. O que a estimativa acertou e o que ela errou

**Acertou o risco.** A [`07`](07-estimate-ports.md) §3 disse: "o maior em
confiança: é o único porte que exercita o caminho big-endian, e a única
testemunha BE hoje é o `ppc`, que não completa a suíte. Ou seja: um defeito de
endianness pode aparecer como 'o emulador morreu' e não como falha de teste". Foi
quase isso: o defeito apareceu como **processo morto sem veredito** (a sonda de
ABI saía com código 2 sem imprimir `verdict: FAIL`), e separar "erro nosso" de
"erro do emulador" custou a bancada de anotações.

**Acertou o tamanho do patchset** (19 arquivos, +8 937; a estimativa dizia 18
arquivos e 7 202 inserções para o commit inicial, e os outros 13 commits de 1 a
67 linhas) e **errou o número de commits** (13 na estimativa, 14 importados).

**Errou o custo por um fator de dois**: previu 3–4 rodadas, foram **sete**. E
errou **onde** estava o trabalho, do mesmo jeito que no riscv64: a estimativa
apontava a ABI do FFI, e a ABI do FFI passou de primeira — o que mordeu foi (a)
semântica de compatibilidade que o VM importado não tem, agora na forma de
*quatro* rotas de metatabela compiladas fora por `LJ_52`, e (b) um teste que
estava errado para BE (`53_strpack`), que é o tipo de defeito que nenhuma
estimativa de porte prevê.

## 7. Como rodar

```sh
# o que se prova nesta máquina, sem toolchain cruzado
make s390xvm                # monta a VM do alvo: lj_vm.S + vmdef.lua
make compat                 # suíte + matriz + documentação + dívida, com o s390xvm dentro

# build cruzado completo (host x86-64, alvo s390x)
make CC=s390x-linux-gnu-gcc HOST_CC=gcc TARGET_SYS=Linux TARGET_STRIP=:
qemu-s390x-static -L /usr/s390x-linux-gnu src/luajit test/run.lua
make ffiabi                 # a ABI do FFI: 14 PASS e 2 SKIP neste alvo
```

O `buildvm` de host **não** pode ser compilado dentro de `src/host/` (o
`#include "buildvm_arch.h"` resolve ao lado da fonte e pega o do host); o
`vmcheck.sh` copia as fontes para um diretório temporário junto do
`buildvm_arch.h` gerado para o alvo — mesma armadilha do riscv64
([`09`](09-riscv64-port.md) §5).

## 8. O que vem depois

A fila decidida segue para **12c (LoongArch64)**, e esta rodada muda o que se
espera dele: o custo real não está no back-end (vem pronto), está em (a) a
toolchain, que **não** existe no `debian:bookworm`, e (b) rebasar hunks de 2022
em código compartilhado (`lj_ccall.c`, `lj_ccallback.c`, `lj_trace.c`,
`lj_mcode.c`). O que este item deixa de graça para o próximo é o método: suíte
sob emulador como gate, bancada de anotação para o que o gate não explica, e a
lição de que **`LJ_52` e `LJ_52META` não são a mesma flag** — a diferença entre
elas foi metade das falhas daqui.
