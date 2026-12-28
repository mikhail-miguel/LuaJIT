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
make test             # 222 casos × 2 modos = 444 execuções
make inventory        # regenera docs/compat/matrix.md e baseline.txt
make bench            # micro-benchmarks (não roda em CI)
make compat           # test + inventory (o gate de cada etapa)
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
| `XCFLAGS=-DLUAJIT_ENABLE_GC64` | `GCRef` de 64 bits, frames com `LJ_FR2` | **não** no CI; medido à mão: 444/444 verde na 6d (434/434 na 6c) |
| `-DLUAJIT_ENABLE_LUA52COMPAT` (`LJ_52`) | liga as mudanças de comportamento 5.2 (metatabela, `os.execute`, comparação) | não |
| `-DLUAJIT_DISABLE_LUA52LIB` | remove `rawlen`, `table.pack`, `package.searchers`, `coroutine.running` com 2 resultados, `debug.get/setuservalue` | **não**, e a suíte falha (36 falhas — DEBT-024) |
| `-DLUAJIT_DISABLE_LUA52META` | remove `__len`/`__pairs`/`__ipairs` em tabela | não, 18 falhas |
| `-DLUAJIT_DISABLE_LUA54LIB` | remove `warn`, `coroutine.close`, `debug.setcstacklimit`, modos de `collectgarbage`, `__name` | não, 26 falhas |
| `-DLUAJIT_DISABLE_JIT` | sem compilador de traço | não (a suíte testa `jit.off()` em tempo de execução, o que é diferente) |
| `-DLUAJIT_DISABLE_FFI` | sem FFI | não |
| `-DLUAJIT_NUMMODE=0/1/2` | `LJ_DUALNUM`/modelo de número | indiretamente: arm/arm64/ppc são `LJ_DUALNUM` e rodam no CI |

`-DLUAJIT_ENABLE_GC64` é o caso mais importante: muda `LJ_FR2`, o layout de
frame e o caminho de `lj_state.c` para `<close>` (`if (LJ_FR2) setnilV(base+1)`);
até a etapa 6c nenhum job o compilava.

## 4. Cross-build e as sete arquiteturas

O `buildvm` **recusa** rodar quando o tamanho de ponteiro do host difere do
alvo (`Error: pointer size mismatch in cross-build`). Para alvos de 32 bits é
obrigatório um `HOST_CC` de 32 bits.

### 4.1 O que o CI faz (reproduzível)

Dois workflows, ambos a cada push: `ci.yml` (x86-64, o gate da arquitetura de
desenvolvimento) e `multiarch.yml` (arm64 nativo, arm e ppc sob qemu).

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
| x86-64 (`vm_x64.dasc`) | sim | **sim**, 444/444 | job `x86-64` de `ci.yml`, a cada push |
| x86-64 + GC64 | sim | sim, 444/444 (6d) | nenhum job (lacuna declarada em DEBT-037) |
| arm64 (`vm_arm64.dasc`) | sim | sim, 444/444 nativo | job `arm64-native` |
| arm 32 bits (`vm_arm.dasc`) | sim | sim, 444/444 sob `qemu-arm-static` | job `qemu (arm)` |
| ppc 32 bits (`vm_ppc.dasc`) | sim | **não**: `Illegal instruction` (`exit 132`, `fold_kfold_fpcall1`) no emulador | job `qemu (ppc)`, não bloqueante mas publicado no resumo do run (DEBT-040/037) |
| x86 (`vm_x86.dasc`) | **não neste ambiente**: `-Warray-bounds` no `buildvm` (DEBT-036) | não | nenhum |
| mips / mips64 | geração de `lj_vm.S` afirmada na 6b, **sem comando registrado** (DEBT-037) | não | nenhum |

Verificação barata e reprodutível de geração, para x64:

```sh
make -C src TARGET_LJARCH=x64 lj_vm.S && grep -c '^lj_BC_' src/lj_vm.S   # 108
```

Para as demais, `TARGET_LJARCH=<arch>` só funciona com `HOST_CC` do tamanho de
ponteiro certo.

## 5. Sanitizadores

Não existe alvo no `Makefile`. O comando que a auditoria 6c executou (e que
funcionou) é:

```sh
make clean
make -j"$(nproc)" \
  TARGET_XCFLAGS="-DLUAJIT_UNWIND_EXTERNAL -fsanitize=address -fno-omit-frame-pointer" \
  TARGET_LDFLAGS="-Wl,-E -fsanitize=address"
ASAN_OPTIONS=detect_leaks=0 ./src/luajit test/run.lua
```

Resultado no commit `e50b019`: build ok, **434/434 verdes**, nenhum relatório. Repetido na 6d (commit `69f81a9`, depois do bump de bytecode): **444/444 verdes**, nenhum relatório — confira com `ldd src/luajit | grep asan` antes de acreditar, porque copiar a árvore já construída não produz um build ASan.

Três detalhes que custam tempo se descobertos na marra:

* `-Wl,-E` precisa continuar no `TARGET_LDFLAGS` (ele é o padrão do
  `src/Makefile:344-346`) e `-DLUAJIT_UNWIND_EXTERNAL` precisa ser forçado: com
  flags de sanitizador a detecção automática de tabelas de *unwind* não dispara,
  e `lj_err.c:502` aborta com `#error "Broken build system"`.
* `detect_leaks=0` porque o `luajit` standalone não libera o `global_State` no
  fim (o relatório de vazamento seria sempre ruidoso).
* O interpretador gerado (`.S`) não é instrumentado; o que se procura são
  estouros nas partes C. UBSan (`-fsanitize=undefined`) nunca foi rodado.

Transformar isso em `make asan` + job de CI é o DEBT-025.
