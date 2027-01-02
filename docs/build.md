# Compilação: dependências, flags e arquiteturas

Tudo neste documento foi executado no commit `3a48f27` ou é o que
`.github/workflows/{ci,multiarch}.yml` executa a cada push.

## 1. Dependências

| dependência | versão mínima | para que | observação |
|-------------|---------------|----------|------------|
| GNU Make | 3.81 | build | `make` no topo da árvore e `src/Makefile` |
| compilador C | C89 + extensões GNU (testado com GCC 12/13 e Clang 16) | build | `-std=c99` efetivo; o código usa ponteiro aritmético e union *type punning* |
| Lua 5.1 ou LuaJIT | qualquer | roda `dynasm/dynasm.lua` e `test/*.lua` | **não** é dependência de build: o `buildvm` e o `minilua` são gerados e usados no próprio build |
| `git` | — | `RELVER` (`src/luajit_relver.txt`) e `make deb` | o tarball de fonte publicado não tem `.git`; ver DEBT-049 |
| Debian/Ubuntu | 12 / 22.04+ | empacotamento | `dpkg-deb`, `dpkg --print-architecture` |

Nada além da libc é ligado por padrão (`-lm -ldl` quando o sistema exige).
Para cross-build: `gcc-<tripla>` + `libc6-dev-<arch>-cross` (Debian/Ubuntu) ou
`zig cc -target <tripla>` (musl estático).

## 2. Build normal e alvos

```sh
make -j"$(nproc)"     # ./src/luajit e ./src/libluajit.a
make test             # 430 casos × 2 modos = 860 execuções
make inventory        # regenera docs/compat/matrix.md e baseline.txt
make bench            # micro-benchmarks (não roda em CI)
make compat           # test + inventory + docscheck + debtcheck + runnertest
make gdbtest          # src/luajit-gdb.py: sonda + contraprova (exige gdb e build com -g)
make upstream         # sondas das issues abertas do upstream (dentro do `make compat`)
make install DESTDIR=/tmp/root PREFIX=/usr
make deb TAG=compat-6b
make clean
```

`make` gera `src/lj_vm.S` e os `src/lj_*def.h` a partir de `src/vm_<arch>.dasc`
e das macros `LJLIB_*`; nada disso é versionado (`.gitignore`).

## 3. Flags de compilação que mudam comportamento

Passar flags: `XCFLAGS` chega **só** ao host (`buildvm`, `minilua`);
`TARGET_XCFLAGS`/`TARGET_LDFLAGS` chegam ao alvo. Erro comum: `XCFLAGS=…` e
achar que o binário mudou.

| flag | efeito | testado no CI? |
|------|--------|----------------|
| `XCFLAGS=-DLUAJIT_ENABLE_GC64` | `GCRef` de 64 bits, frames com `LJ_FR2` | **não** no CI; medido à mão: 450/450 na 6d, 460/460 com os cinco casos de conflito, 480/480 com os casos de `global`, 498/498 com `table.create`, 504/504 na `compat-7` e **524/524** na `compat55-0.0.8` e 528/528 na `0.0.9` |
| `-DLUAJIT_ENABLE_LUA52COMPAT` (`LJ_52`) | liga as mudanças de comportamento 5.2 (metatabela, `os.execute`, comparação) | não |
| `-DLUAJIT_DISABLE_LUA52LIB` | remove `rawlen`, `table.pack`/`unpack`, `package.searchers`, `coroutine.running` com 2 resultados, `debug.get/setuservalue` | sim, job `flags`: **86 pulados**, 0 falhas |
| `-DLUAJIT_DISABLE_LUA52META` | remove `__len`/`__pairs`/`__ipairs` em tabela | sim, job `flags`: **80 pulados**, 0 falhas |
| `-DLUAJIT_DISABLE_LUA54LIB` | remove `warn`, `coroutine.close`, `debug.setcstacklimit`, modos de `collectgarbage`, `__name` | sim, job `flags`: **60 pulados**, 0 falhas |
| `-DLUAJIT_ENABLE_LUA55COMPAT` (`LJ_55COMPAT`) | **acrescenta** uma restrição da 5.5: a variável de controle do `for` fica somente leitura (só a primeira), então `i = i + 2` no corpo deixa de compilar | sim, job `flags`: **28 pulados**, 0 falhas — o caso que atribui à variável de controle, nas duas passagens de JIT, mais os quatro do caso do arm64 (que pula em qualquer alvo que não seja arm64) |
| `-DLUAJIT_ENABLE_LUA53BITOPS` (`LJ_53BITOPS`, etapa 4a/4b) | regras 5.3 de bit a bit: fração e valor fora de int32 são erro, `__band` etc. despacham, o JIT grava com guardas; **só x64** (outra arquitetura dá `#error`) | sim, job `flags`: **10 pulados** (os 8 casos de `53_bitops.lua` rodam; os 10 pulados são os de arm64 e `__gc`), 0 falhas |
| `-DLUAJIT_DISABLE_JIT` | sem compilador de traço | não (a suíte testa `jit.off()` em tempo de execução, o que é diferente) |
| `-DLUAJIT_DISABLE_FFI` | sem FFI | não |
| `-DLUAJIT_NUMMODE=0/1/2` | `LJ_DUALNUM`/modelo de número | indiretamente: arm/arm64/ppc são `LJ_DUALNUM` e rodam no CI |

`-DLUAJIT_ENABLE_GC64` é o caso mais importante: muda `LJ_FR2`, o layout de
frame e o caminho de `lj_state.c` para `<close>` (`if (LJ_FR2) setnilV(base+1)`);
até a etapa 6c nenhum job o compilava.

### 3.1 As três flags de compatibilidade (comportamento esperado)

A quarta flag do job `flags`, `LUAJIT_ENABLE_LUA55COMPAT`, é o contrário das
outras: ela **acrescenta** uma restrição em vez de remover superfície, e por
isso é a única que não pode ser ligada por padrão (ADR-029). Com ela o parser
recusa atribuição à primeira variável de um `for` (numérico ou genérico), com o
texto da referência 5.5; nenhum bytecode muda — o dump de um laço é idêntico ao
da build padrão — e o único teste pulado é o que atribui à variável de controle
(`test/cases/regression/10_for_assign.lua`), justamente o que prova o conflito.

As flags `LUAJIT_DISABLE_LUA52LIB`, `LUAJIT_DISABLE_LUA52META` e
`LUAJIT_DISABLE_LUA54LIB` **ficam**: são a válvula de escape de quem precisa de
um binário menor ou de uma superfície mais próxima de 5.1 (ADR-026). O que foi
corrigido é o contrato com a suíte — um build com a flag não é mais "suíte
quebrada": ele roda os casos aplicáveis, pula os que dependem do que foi
desligado (dizendo qual flag desligou o quê) e falha em qualquer outra coisa.

O contrato é o mesmo nas três: **tudo ou nada por grupo**. A flag remove o grupo
inteiro de nomes/construções da linha "superfície desligada" ou não remove nada
— `test/cases/00_flags.lua` verifica isso primeiro, porque um build meio-desligado
(metade do grupo presente) seria pior que qualquer uma das duas pontas.

| flag | superfície desligada | o que continua valendo | esperado na suíte |
|------|----------------------|------------------------|-------------------|
| `LUAJIT_DISABLE_LUA52LIB` | `rawlen`, `table.pack`, `table.unpack`, `package.searchers`, `debug.getuservalue`/`setuservalue`, o 2º resultado de `coroutine.running()` | todo o resto de 5.1, 5.3 e 5.4 e o `package.loaders` de 5.1 | 64 pulos, 0 falhas |
| `LUAJIT_DISABLE_LUA52META` | `__len`, `__pairs`, `__ipairs` em tabela (`#` volta a ser `rawlen`) | `__index`, `__newindex`, `__eq`, `__call`, `__tostring`, `__gc`, `__mode` | 62 pulos, 0 falhas |
| `LUAJIT_DISABLE_LUA54LIB` | `warn`, `coroutine.close`, `debug.setcstacklimit`, os modos `incremental`/`generational`/`param` de `collectgarbage`, `__name` em `tostring` | toda a superfície 5.1/5.2/5.3 | 42 pulos, 0 falhas |
| `LUAJIT_ENABLE_LUA55COMPAT` (**liga** uma restrição) | atribuição à primeira variável de controle do `for` | tudo o mais, inclusive atribuir às demais variáveis do `for` genérico e sombrear com `local` | 10 pulos, 0 falhas |

Três regras valem para qualquer build com flag:

1. **`make clean` primeiro, e a flag em `XCFLAGS`**: `make clean && make
   XCFLAGS=-D<FLAG>`. `XCFLAGS` entra em `CCOPTIONS`, que está nos dois lados do
   build (host e alvo), então o `buildvm` que gera as tabelas de biblioteca e os
   objetos do alvo veem a mesma macro — medido numa árvore limpa: 60/62/42 pulos
   nas três flags que removem superfície e 10 na que liga a restrição do `for`,
   zero falhas, um build por flag. `TARGET_CFLAGS` sozinho é a forma quebrada
   (o `buildvm` mantém a superfície cheia e o alvo não: para em `lj_err.c:502
   #error "Broken build system"`). E o `make clean` não é opcional: o `make` não
   acompanha mudança de flag, então uma árvore já construída sem ela mantém os
   objetos antigos e a execução reporta **0 pulos** (medido: 450/450). Foi essa
   armadilha que fez a primeira tentativa de medir as flags parecer "meio
   desligada".
2. **Pulo só com motivo**: a saída tem de dizer `# SKIP LUAJIT_DISABLE_<X>
   removes <feature>`. Pulo sem motivo, ou motivo sem a flag, é falha do job.
3. **Qualquer outra falha reprova o build.** O número de pulos é fixo por flag
   (60/62/42); um caso novo que dependa da superfície sem portão aparece como
   falha, não como diferença de contagem.

`test/cases/00_flags.lua` fixa o contrato no nível da linguagem: cada flag tem
de remover o grupo inteiro ou nada — um build meio-desligado (metade de um grupo
presente) reprova antes de qualquer outro caso rodar.

## 4. Cross-build e as sete arquiteturas

O `buildvm` **recusa** rodar quando o tamanho de ponteiro do host difere do
alvo (`Error: pointer size mismatch in cross-build`). Para alvos de 32 bits é
obrigatório um `HOST_CC` de 32 bits.

### 4.1 O que o CI faz (reproduzível)

Dois workflows, ambos a cada push: `ci.yml` (x86-64, o gate da arquitetura de
desenvolvimento; as três variantes `LUAJIT_DISABLE_*`; AddressSanitizer; clone
limpo; a extensão de gdb; as sondas do upstream) e `multiarch.yml` (arm64
nativo, arm e ppc sob qemu, onde as mesmas sondas rodam fora do gate).

```sh
# ci.yml, job flags — uma variante por execução
make clean && make -j"$(nproc)" XCFLAGS=-D<FLAG>
./src/luajit test/run.lua          # 0 falhas e o número de pulos documentado
# ci.yml, job asan
make asan                          # build com ASan + suíte
```

```sh
# ci.yml, job gdb — duas vezes, um build por vez (seção 6)
make clean && make -j"$(nproc)" CCDEBUG=-g && make gdbtest   # sonda + contraprova
make clean && make -j"$(nproc)"            && make gdbtest   # só a guarda
```

```sh
# ci.yml, job x86-64
make -j"$(nproc)" && make compat
git diff --exit-code -- docs/compat/matrix.md docs/compat/baseline.txt
```

`ci.yml` tem um segundo job, `clean-clone`, que segue exatamente esta receita:

```sh
git clone <repo> "$RUNNER_TEMP/clean" && cd "$RUNNER_TEMP/clean"
make -j"$(nproc)" && make test && make inventory && git status --porcelain   # vazio
```

Se qualquer passo exigir informação que não esteja em `docs/`, o job falha: é o
teste da própria documentação (`operations.md` §7, DEBT-048).

Multi-arch:

Contêiner `debian:bookworm` (tem `gcc` cruzado de ppc 32 bits, que o Ubuntu não
tem mais) com `qemu-user-static`:

```sh
apt-get install build-essential git qemu-user-static gcc-i686-linux-gnu \
    libc6-dev-i386-cross gcc-arm-linux-gnueabihf libc6-dev-armhf-cross
make -j"$(nproc)" CC=arm-linux-gnueabihf-gcc HOST_CC="i686-linux-gnu-gcc -static" \
     TARGET_SYS=Linux TARGET_STRIP=:
qemu-arm-static -L /usr/arm-linux-gnueabihf ./src/luajit test/run.lua
```

`gcc-multilib` **não** serve: conflita com todo compilador cruzado arm
hard-float do arquivo (foi o que motivou `gcc-i686-linux-gnu`).

### 4.2 Zig (build local sem toolchain cruzado)

`zig cc -target <tripla>` gera binário estático musl; funcionou na etapa 6b para
`arm`, `arm64` e `ppc` (binários de 4,3 MB, 6,3 MB e 4,9 MB). Detalhe: o
`src/Makefile` detecta a arquitetura **pelo nome do `CC`**, então é preciso um
*shim* com nome de tripla (`arm-linux-gnueabihf-gcc` → `zig cc -target …`).

### 4.3 Estado real de cada arquitetura

| arquitetura | build | execução da suíte | onde |
|-------------|-------|-------------------|------|
| x86-64 (`vm_x64.dasc`) | sim | **sim**, 622/622 | job `x86-64` de `ci.yml`, a cada push |
| x86-64 + GC64 | sim | sim, 450/450 (medido à mão na 6d; +10 execuções desde então) | nenhum job (lacuna declarada em DEBT-037) |
| arm64 (`vm_arm64.dasc`) | sim | sim, 444/444 nativo (6d; o run da suíte de 450 foi verde, contagem não legível fora do runner) | job `arm64-native` |
| arm 32 bits (`vm_arm.dasc`) | sim | sim, 444/444 sob `qemu-arm-static` (6d; idem) | job `qemu (arm)` |
| ppc 32 bits (`vm_ppc.dasc`) | sim | **não**: `Illegal instruction` (`exit 132`, `fold_kfold_fpcall1`) no emulador | job `qemu (ppc)`, não bloqueante mas publicado no resumo do run (DEBT-040/037) |
| x86 (`vm_x86.dasc`) | **não neste ambiente**: `-Warray-bounds` no `buildvm` (DEBT-036) | não | nenhum |
| mips / mips64 | geração de `lj_vm.S` afirmada na 6b, **sem comando registrado** (DEBT-037) | não | nenhum |
| **RISC-V 64** (`vm_riscv64.dasc`, RV64GC/LP64D, GC64) | sim, cruzado com `riscv64-linux-gnu-gcc`; **e a VM do alvo monta nesta máquina** com `make rv64vm`, sem toolchain | **sim**, 804/804 (as mesmas 804 do x86-64) e `make ffiabi` 16/16 sob `qemu-riscv64-static` | job `qemu (riscv64)` do `multiarch.yml`, **bloqueante** (etapa 24, [`compat/09-riscv64-port.md`](compat/09-riscv64-port.md)) |

Verificação barata e reprodutível de geração, para x64:

```sh
make -C src TARGET_LJARCH=x64 lj_vm.S && grep -c '^lj_BC_' src/lj_vm.S   # 108
```

Para as demais, `TARGET_LJARCH=<arch>` só funciona com `HOST_CC` do tamanho de
ponteiro certo. A exceção é o RISC-V 64, que ganhou um alvo próprio porque não
há toolchain dele nesta máquina:

```sh
make rv64vm    # DynASM com as flags do alvo + buildvm de host; 3959 linhas de
               # lj_vm.S e 174 de vmdef.lua, e falha se um opcode não fechar
```

Ele está dentro do `make compat`, então um opcode novo sem handler no VM do
RISC-V 64 quebra a rodada local — não o CI, uma rodada depois.

## 5. Sanitizadores

O alvo `make asan` automatiza a receita abaixo, derivada da auditoria 6c:

```sh
make clean
make -j"$(nproc)" \
  TARGET_XCFLAGS="-DLUAJIT_UNWIND_EXTERNAL -fsanitize=address -fno-omit-frame-pointer" \
  TARGET_LDFLAGS="-Wl,-E -fsanitize=address"
ASAN_OPTIONS=detect_leaks=1 make gdeclprobe GDECL_ORACLE_LDFLAGS="-fsanitize=address"
ASAN_OPTIONS=detect_leaks=0 ./src/luajit test/run.lua
```

Resultado no commit `e50b019`: build ok, **434/434 verdes**, nenhum relatório. Repetido na 6d (commit `69f81a9`, depois do bump de bytecode): **444/444 verdes**, nenhum relatório; com `make asan` e os portões de flag: **450/450**, exit 0 — confira com `ldd src/luajit | grep asan` antes de acreditar, porque copiar a árvore já construída não produz um build ASan.

Três detalhes que custam tempo se descobertos na marra:

* `-Wl,-E` precisa continuar no `TARGET_LDFLAGS` (ele é o padrão do
  `src/Makefile:344-346`) e `-DLUAJIT_UNWIND_EXTERNAL` precisa ser forçado: com
  flags de sanitizador a detecção automática de tabelas de *unwind* não dispara,
  e `lj_err.c:502` aborta com `#error "Broken build system"`.
* `detect_leaks=0` para o runner, que termina com `os.exit(0)` sem fechar o
  estado. A sonda C `gdeclprobe` (DEBT-080) fecha explicitamente cada VM
  e usa `detect_leaks=1` e, quando compatível com a arquitetura, um
  alocador que contabiliza as alocações e liberações individuais.
* O interpretador gerado (`.S`) não é instrumentado; o que se procura são
  estouros nas partes C. UBSan (`-fsanitize=undefined`) nunca foi rodado.

O mesmo build, com a mesma receita, é o alvo `make asan` (que também roda a
suíte) e o job `asan` do `.github/workflows/ci.yml` — DEBT-025, fechado na 6d.
`make asan` mede **450/450** no commit `185313f` (o do fechamento de DEBT-024/025).

## 6. Depurador: `src/luajit-gdb.py`

A extensão de gdb do fork (item 10 da fila do inventário de forks, ADR-050)
transforma um `gdb src/luajit` em inspeção do estado da VM: pilha com molduras,
valores, tabelas de strings, coletor, estados do interpretador e do compilador de
traço, e os dois ponteiros por thread.

```sh
make clean && make -j"$(nproc)" CCDEBUG=-g      # a extensão lê DWARF, não offsets
gdb -ex 'source src/luajit-gdb.py' -ex 'break lj_cf_os_clock' -ex run \
    -ex 'lj-stack' -ex 'lj-state' --args src/luajit -e 'os.clock()'
make gdbtest                                    # a sonda do CI, aqui mesmo
```

Comandos: `lj-arch`, `lj-state`, `lj-gc`, `lj-stack`, `lj-tv`, `lj-str`,
`lj-tab` e `lj-exdata`. Os sete primeiros vêm da origem
(`tarantool/luajit`, `7396a120`); `lj-exdata` é do fork e mostra `exdata`,
`exdata2`, `ntbc`/`sizetbc`, os deslocamentos de `tbcvec` e o `stacksize` da
thread.

Três coisas que a árvore exige e a origem não:

* **`-g` não é opcional.** Sem informação de depuração o script não carrega e
  diz por quê: `luajit-gdb.py failed to load: no debugging symbols found for
  libluajit`. É a guarda, e ela é testada.
* **`make CCDEBUG=-g`, depois `make clean` antes de voltar ao normal**: o make
  não acompanha mudança de `CCDEBUG`, então um build com `-g` sobrevive a um
  `make` sem `-g` e a sonda passa a medir o build antigo.
* **`source src/luajit-gdb.py` explícito em `--batch`.** O auto-load do gdb
  procura `<binário>-gdb.py` ao lado do executável — que é exatamente
  `src/luajit-gdb.py` —, mas fora de sessão interativa ele é recusado pela
  política de caminho seguro. Em sessão interativa, `add-auto-load-safe-path
  $PWD/src` libera.

`make gdbtest` é o alvo do job `gdb` do CI, e ele muda de comportamento conforme o
build:

| build | o que `make gdbtest` faz |
|-------|--------------------------|
| `CCDEBUG=-g` | roda a sonda de `test/tools/gdb/` e compara com `expected.txt` (71 linhas, endereços como `ADDR`); depois troca `exdata` por `exdata2` numa cópia do script e exige que a comparação **falhe** |
| `make` normal | exige a recusa declarada — e mais nada |

Por que uma contraprova: a régua sozinha não distingue "o script lê o campo
certo" de "o script lê um campo qualquer e o valor por acaso coincide". Trocando
os dois campos, `exdata: 0x1234` e `exdata2: 0x5678` viram `0x5678` e `0x1234` e
o diff acusa — o campo lido é o que o comando promete.

O roteiro roda gdb a partir da raiz da árvore e com caminho **relativo** de
propósito: o nome do chunk que aparece em `lj-stack` vem do caminho com que o
programa foi carregado, e um caminho absoluto faria a régua depender de onde a
árvore está clonada. Ele também usa `-nx`: a saída não pode depender do
`.gdbinit` da máquina.
