# 09 — O porte de RISC-V 64 (item 12a da fila)

Documento de **obra concluída**: o que foi importado, de onde, sob que regra; o
que teve de ser escrito aqui porque o porte é mais velho que esta árvore; o que
prova que ele funciona; e o que fica declarado em aberto. A estimativa que
autorizou o trabalho está em [`07-estimate-ports.md`](07-estimate-ports.md) §2 e
a comparação entre as duas (o que ela acertou e o que ela errou) está na §6
abaixo. A decisão de importar do jeito que se importou é a **ADR-054**.

## 1. O que entrou, de onde e com que licença

| item | valor |
|------|-------|
| origem | `plctlab/LuaJIT`, branch `riscv64-v2.1-branch`, série `riscv(...)` |
| série | **22 commits**, `1edc3e52..2c509ee6` (último: 2026-08-11) |
| autoria | todos os 22 são de `gns <wangbingzhen.riscv@isrc.iscas.ac.cn>` (ISRC/ISCAS); a autoria foi preservada no cherry-pick |
| importados | **21**; o 22º (`2c509ee6`, o README do porte) **não** entrou — o README deste projeto é a porta de entrada dele, e um README alheio no lugar seria mentira sobre o que esta árvore é (ADR-054) |
| tamanho | **30 arquivos, +11 292/−8** |
| licença | **MIT**, o mesmo `COPYRIGHT` da base (2 935 B, texto do LuaJIT, conferido no fork); não há arquivo de licença separado a importar, e o `COPYRIGHT` desta árvore não muda |
| o que **não** entrou | os outros ~76 commits da branch acima de `v2.1`: sincronização com o upstream (`Merge branch 'master' into v2.1`, correções de x64, FFI, docs) — não é porte e não temos de importar |

Arquivos novos: `src/vm_riscv64.dasc` (4 931 linhas), `src/lj_asm_riscv64.h`,
`src/lj_emit_riscv.h`, `src/lj_target_riscv.h`, `dynasm/dasm_riscv.lua`,
`dynasm/dasm_riscv.h`, `dynasm/dasm_riscv32.lua`, `dynasm/dasm_riscv64.lua`,
`src/jit/dis_riscv.lua`, `src/jit/dis_riscv64.lua`.

Encaixes em arquivo existente: `lj_arch.h` (alvo `LUAJIT_ARCH_RISCV64`,
`LJ_TARGET_RISCV64`, GC64, `EHRETREG 10`/`EHRAREG 1`, `JUMPRANGE 30`),
`lj_ccall.c` (+400: a convenção de chamada da ABI), `lj_ccallback.c`,
`lj_ccall.h`, `lib_jit.c`, `lj_jit.h`, `lj_mcode.c`, `lj_asm.c`, `lj_frame.h`,
`lj_target.h`, `lj_vm.h`, `lj_vmmath.c`, `lj_gdbjit.c`, `lj_trace.c`,
`lj_alloc.c`, `host/buildvm.c`, `host/buildvm_asm.c`, `src/Makefile`,
`jit/bcsave.lua`, `Makefile`.

O alvo é **RV64GC (`I`+`M`+`A`+`F`+`D`+`C`), LP64D**, 64 bits, GC64 e
little-endian. O `lj_arch.h` recusa qualquer coisa que não seja double-float
(`__riscv_float_abi_double`), e o próprio arquivo diz "Forget about BE for now":
RISC-V big-endian não é suportado — e não é o caso de ninguém.

## 2. O que foi escrito aqui, e por quê

O porte partiu de um `v2.1` **anterior às etapas 1–9** desta árvore. Compilar
não bastava: o VM importado não conhece os opcodes que este fork acrescentou nem
as semânticas de compatibilidade que ele liga por padrão. Cinco defeitos, todos
vistos no convidado, e o conserto de cada um:

| commit | sintoma no riscv64 | causa |
|--------|--------------------|-------|
| `87a50fde` | o `buildvm -m vmdef` recusa o alvo com "undefined opcode" | o VM importado cobre **104 dos 108** opcodes: faltavam `BC_IDIVVN/NV/VV` (`//` da 5.5) e `BC_TBC` (`<close>`) |
| `f262ad11` | `1/math.floor(-0.0)` divergia entre frio e quente (`regression/13`) | `LJ_FPRND_NARROW` listava só o arm64, e a `math_round` do RISC-V devolve **número** (`->fff_resn`), como a do arm64: o traço estreitava onde o interpretador não estreita |
| `fdebe062` | `ipairs` com `__index` parava no primeiro elemento; `<close>` só rodava no caminho de erro | o VM usava `LJ_52` onde esta árvore usa `LJ_52META` (são flags diferentes); faltava a checagem de metatabela do `ipairs_aux`; o `BC_UCLO` chamava `lj_func_closeuv` em vez de `lj_state_close` com `L->ntbc` |
| `0be0b192` | `DASM error 150005e3` — o build nem saía | um `bnez` para `->fff_fallback` estourava o branch tipo B (±4 KB); virou `beqz` + `j` |
| `5684c5d8` | `local x <close> = setmetatable({}, {})` levantava "variable '(<lixo>' got a non-closable value" e **matava o processo** com SIGSEGV | o índice do nome no `BC_TBC` saía dos bits 13–20 em vez do campo C (bits 16–23): o `13` é o deslocamento do `decode_RC8a`, que depois **escala** por 8 |

Junto com isso, infraestrutura que fica:

* `test/tools/riscv64/vmcheck.sh` e o alvo **`make rv64vm`** (dentro do
  `make compat`): montam a VM do alvo **sem cross compiler** — DynASM com as
  flags do alvo mais um `buildvm` de host que codifica para ele. Sai
  `lj_vm.S` com **3 959 linhas** e `vmdef.lua` com 174. É o que teria pegado o
  `DASM error` e o "undefined opcode" antes de gastar um run de CI; o que ele
  **não** prova é que o código está certo — isso é a suíte no convidado.
* `test/tools/diag/riscv64.lua` e o workflow `diag.yml` (bancada, não gate). Sem
  runner de RISC-V, a única forma de ler o que o convidado faz é rodar um script
  sob qemu e publicar a saída numa anotação: o log do job e os artifacts moram
  num host que este ambiente não alcança. Foi essa bancada que separou um
  defeito do outro: modo numérico, `ipairs` com `__index` função e tabela,
  `<close>` na saída normal / no erro / em laço quente, `floor`/`ceil` frio ×
  quente, `//`, FFI, e uma declaração `<close>` não-closável **por tipo** (foi
  ela que isolou o `setmetatable({}, {})` do último defeito).
* `test/cases/regression/19_ffi_call_abi.lua`, `test/tools/ffi/` e o alvo
  **`make ffiabi`**: a ABI do FFI em 16 verificações (struct por valor de 8 e de
  32 bytes e misto, retorno por valor, varargs mistos, `__call`, callback,
  `struct` grande por referência, `long double`, `int64`/`uint64` na fronteira).
  É o caso de FFI exigido como condição de fechamento do item 12a.

## 3. O que prova

**Job bloqueante.** A matriz `qemu` do `.github/workflows/multiarch.yml` ganhou a
entrada `riscv64` (`gcc-riscv64-linux-gnu`, `qemu-riscv64-static`, sysroot
`/usr/riscv64-linux-gnu`), com a suíte e o `make ffiabi` no gate. Verde no run
`52502715603` (commit `5684c5d`):

| verificação | resultado |
|-------------|-----------|
| suíte, JIT ligado e desligado | **804 execuções, 804 verdes** — as mesmas 804 do x86-64 (anotação do job, run `52503168056`) |
| `make ffiabi` | **16/16** |
| sondas das issues do upstream | `#1551` PASS (o bit é o mesmo nos dois caminhos), `#1560` PASS, `#1563` PASS, `#1567` PASS; `#1561` SKIP (a sonda registra razão de tempo), `#1562`, `#1564` e `#1565` SKIP (o relato é do arm64) |
| `arm64-native`, `qemu (arm)`, `qemu (ppc)` | inalterados; nenhuma arquitetura existente mudou de comportamento |

As 804 do convidado **não** são as 788 que o run anterior (`52501535221`)
imprimia: um arquivo que aborta leva consigo os testes que não chegou a emitir,
e é por isso que a suíte contava 16 a menos. O conserto não acrescentou caso
nenhum — devolveu os que faltavam.

**Prova local, sem toolchain nem emulador.** `make compat` roda o `rv64vm` e
sai verde (804/804, readme 89 checks, debt, 16 checks da dívida). É o que se
pode provar nesta máquina; a semântica é do convidado.

## 4. O que fica declarado

* **Nível de confiança: "compila e roda a suíte inteira sob emulador".** Não há
  hardware RISC-V nosso, não há runner hospedado da arquitetura, e nenhum número
  de desempenho foi medido — `make bench` sob emulador não é número de máquina,
  então não é número.
* **O README do porte declara duas coisas em aberto** na origem: qualidade
  "beta" e "FFI struct passing partially broken". A segunda **não reproduz** nas
  16 verificações do `make ffiabi` (struct por valor de 8 e 32 bytes e misto,
  retorno por valor, varredura grande por referência) — o que se declara, com
  exatidão, é: *o que a sonda cobre passa; o que ela não cobre não é afirmado*.
  O README da origem não foi importado (ADR-054); o que ele afirma está aqui,
  com o resultado medido ao lado.
* **Duas esquisitices de plataforma** vieram do porte e ficam declaradas:
  `mremap()` não-móvel (`lj_alloc.c`, por causa do espaço de endereçamento do
  alvo) e a sincronização de icache por caminho Linux próprio
  (`lj_mcode.c`/`lj_vm_fence_rw_rw`). As duas estão dentro de
  `#if LJ_TARGET_RISCV64` e nenhuma toca os outros oito alvos.
* **Depuração:** o porte emite `.debug_frame` no `lj_vm.S` (FDE cobrindo toda a
  função da VM, com `CFRAME_SIZE` e o salvamento de `x18`–`x27`, `x9`, `x8`,
  `f18`–`f31`, `f8`, `f9`) para o `gdb` desenrolar a moldura da VM. Não é
  `.eh_frame` e não muda o caminho de erro interno do interpretador
  (`LJ_UNWIND_EXT` continua desligado no build padrão) — o `lj_err_run` do
  `<close>` não-closável funcionava **antes** do conserto do `BC_TBC`, e o que
  matava o processo era o nome lido do lugar errado da tabela de constantes.
* **Manutenção:** o back-end novo não acompanha o upstream sozinho; qualquer
  rodada que toque o bytecode agora tem **nove** VMs para conferir, e essa
  tarefa é o **DEBT-064** (P3), com a sonda que a sustenta (`make rv64vm`).

## 5. Como rodar

```sh
# o que se prova nesta máquina, sem toolchain cruzado
make rv64vm                 # monta a VM do alvo: lj_vm.S + vmdef.lua
make compat                 # suíte + matriz + documentação + dívida, com o rv64vm dentro

# build cruzado completo (host x86-64, alvo riscv64)
make CC=riscv64-linux-gnu-gcc HOST_CC=gcc TARGET_SYS=Linux TARGET_STRIP=:
qemu-riscv64-static -L /usr/riscv64-linux-gnu src/luajit test/run.lua --verbose
LUAJIT_TEST_INTERPRETER="qemu-riscv64-static -L /usr/riscv64-linux-gnu src/luajit" \
  ./src/luajit test/run.lua     # um processo por caso, os filhos no convidado
make ffiabi                      # a ABI do FFI, 16 verificações
```

Um detalhe que custa uma rodada se descoberto na marra: o `buildvm` de host
**não** pode ser compilado dentro de `src/host/` — o `#include
"buildvm_arch.h"` resolve ao lado da fonte e pega o do **host** (x64), e o
compilador reclama de `CCallState has no member nfpr`. O `vmcheck.sh` copia as
fontes para um diretório temporário junto do `buildvm_arch.h` gerado para o
alvo, e é por isso que ele funciona.

## 6. O que a estimativa acertou e o que ela errou

**Acertou** o tamanho do patchset (30 arquivos, +11 292 — a estimativa dizia 31
arquivos, +11 336, contando o README que não entrou) e o custo de "o que a suíte
achar" — foram **quatro rodadas de diagnóstico** antes do verde.

**Errou o lugar.** A [`07`](07-estimate-ports.md) §2 dizia: "o lugar provável é
a ABI do FFI, `lj_ccall.c`". A ABI do FFI passou **de primeira** (16/16 na
primeira vez que rodou). O que mordeu foi o que a estimativa não previu: as
**semânticas de compatibilidade** que esta árvore acrescentou (metatabela,
`<close>`) e um **erro de codificação de campo** no `BC_TBC` — um offset de 3
bits, que só aparece como SIGSEGV dentro da tabela de constantes do protótipo e
só em alguns valores (os primeiros casos passavam por sorte, porque o lixo caía
num índice válido).

Também não estava na estimativa: **não há como depurar o convidado aqui**. Ela
dizia que o item 10 (`luajit-gdb.py`, já feito) seria "a ferramenta que vai ser
usada quando o porte emperrar no emulador"; ele depura a árvore **nativa**, e
para o convidado seria preciso `gdb-multiarch` mais `qemu -g`. O que substituiu
o depurador foi a bancada de anotações do `diag.yml`: um teste por vez, com a
saída do convidado lida de fora.

## 7. O que vem depois

`12b` (s390x) é o próximo da fila decidida, e ele **não** reusa nada desta
rodada além da receita de "suíte sob emulador como job bloqueante" e do hábito
de bancada. A estimativa dele avisa que o risco não é superfície, é confiança:
é o único porte big-endian, e a única testemunha BE do repositório hoje (o ppc)
não termina a suíte. `12c` (LoongArch) só depois da rodada de toolchain.
