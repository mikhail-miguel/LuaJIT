# Registro do lote Construtor (12 pedidos)

Branch: `arena/021ad84a-luajit`. Base do lote: `d37c01ae`.
Formato: pedido · estado · causa · arquivo:linha · commit · comando de prova.
Estados: **fechado** (critério do pedido comprovado), **parcial** (parte comprovada, resto bloqueado), **limitação de ferramenta** (impossível neste ambiente, sem erro de código).

| # | Pedido (alvo) | Estado | Causa | Arquivo:linha | Commit | Prova |
|---|---|---|---|---|---|---|
| 001 | armv7 gnueabihf/musleabihf: `__floatdidf/…` ausentes | fechado | Zig compiler-rt exporta `__aeabi_l2d/ul2d/l2f/ul2f` em ARM EABI | `src/lj_ircall.h` (ramo `LJ_TARGET_ARM && __ARM_EABI__`) | `803a7b5` (reemitido; original `e2054e9` perdido no reboot) | cruzado `arm-linux-musleabihf` BUILD_RC=0; QEMU `test/run.lua` 854/818/0/36 |
| 002 | PPC64 le/be: `#error` | fechado (alternativa b: suporte declarado inexistente) | árvore sem back-end PPC64 | `src/lj_arch.h:381-382` | `c15e401` | `zig cc -target powerpc64le-linux-musl -c` e `powerpc64-linux-musl` → RC=2 com mensagem declarada; contraprova `powerpc-linux-musleabi -c` de `lj_arch.h` → RC=0, `LJ_TARGET_PPC` ativo |
| 003 | linux-mips o32: `string.h` ausente | limitação de ferramenta | Zig 0.17.1 sem libc/headers para `mips-linux-gnu`; sysroot o32 não existe no inventário Dropbox (busca `mips`/`sysroot`) | — (sem alteração de fonte) | registro do lote (último commit, sem fonte) | `zig cc -target mips-linux-gnu -c hello.c` → `unable to provide libc` |
| 004 | macOS x86_64/aarch64: `TargetConditionals.h` | limitação de ferramenta | SDK Darwin ausente no Zig e no inventário | — | registro do lote (último commit, sem fonte) | build `x86_64-macos-gnu` → `TargetConditionals.h` não encontrado (log em `/Projects/luajit/compiling/`) |
| 005 | riscv32 | fechado (declaração formal de não-suporte) | sem back-end riscv32 (riscv64 existe) | `src/lj_arch.h:81` | registro do lote (último commit, sem fonte) | `zig cc -target riscv32-linux-musl -c` → RC=1, `lj_arch.h:81` "Architecture not supported"; contraprova `riscv64-linux-musl` RC=0 |
| 006 | sparc64 | fechado (declaração formal de não-suporte) | sem back-end sparc64 | `src/lj_arch.h:81` | registro do lote (último commit, sem fonte) | `zig cc -target sparc64-linux-gnu -c` → RC=1, `lj_arch.h:81` |
| 007 | wasm32 (wasi) | fechado (declaração formal de não-suporte) | sem back-end wasm32 | `src/lj_arch.h:81` | registro do lote (último commit, sem fonte) | `zig cc -target wasm32-wasi -c` → RC=1, `lj_arch.h:81` |
| 008 | arm-soft musleabi: `__aeabi_cdcmple/cdcmpeq` ausentes e APSR | fechado | Zig não exporta os helpers; VM lê APSR após `bl` sem `msr` | `src/lj_aeabi.S` (novo), `src/lj_ircall.h`, `src/vm_arm.dasc:1721,2847,3033,4600`, `src/Makefile:526` | `5eaeeea` | cruzado `arm-linux-musleabi` BUILD_RC=0; QEMU `test/run.lua` 854/818/0/36 (antes 711/107); nativo `make test` 866/856/0/10 |
| 009 | s390x/mips64/mips64el: `__clear_cache` não declarado | fechado (compilação sem wrapper) | libc do Zig não declara `__clear_cache` | `src/lj_mcode.c:80` | `1473fb2` | `zig cc -target s390x-linux-musl`, `mips64-linux-muslabi64`, `mips64el-linux-muslabi64` com `make` → RC=0 (s390x só após #010); nativo 866/856/0/10 |
| 010 | s390x: segfault ao desenrolar erro sob QEMU | parcial | (1) `.hword` GNU-only no `lj_vm.S` gerado: corrigido em `src/host/buildvm_asm.c:99` → `18e3e40`; (2) segfault de runtime **não verificado**: `qemu-s390x-static` não está no sandbox e não pode ser baixado (host de download do Dropbox fora da allowlist) | `src/host/buildvm_asm.c:99` | `18e3e40` | `make` cruzado `s390x-linux-musl` RC=0, `readelf -h` ELF64 Machine IBM S/390; execução: bloqueada por ferramenta |
| 011 | mips64/mips64el: PANIC no `error()` sob QEMU | parcial | build corrigido por #009; runtime **não verificado** (QEMU mips64 bloqueado, como #010) | `src/lj_mcode.c:80` | registro do lote (último commit, sem fonte) | build RC=0 nos dois alvos; execução: bloqueada por ferramenta |
| 012 | smoke: `Symbol not found: isdigit` (aarch64, riscv64, loongarch64) | parcial | libc estática: `ffi.C` não resolve símbolos da libc (medido: `strlen`, `strcmp`, `isdigit` falham); teste passava a falhar antes de testar | `test/tools/smoke.lua:194-205` | `bf02ff4` | `qemu-arm-static ./src/luajit test/tools/smoke.lua` → EXIT=0 com SKIP nomeado; nativo EXIT=0. aarch64/riscv64/loongarch64: QEMU não disponível no sandbox → não rodado |

## Contagem
- Fechados: **7** (001, 002, 005, 006, 007, 008, 009).
- Parciais: **3** (010, 011, 012).
- Limitação de ferramenta: **2** (003, 004).

## Suíte
- Nativa: `make test` → `866 tests, 856 passed, 0 failed, 10 skipped (on+off)` (`make` nativo, EXIT=0).
- ARM musleabi sob QEMU: `854 tests, 818 passed, 0 failed, 36 skipped (on+off)` (EXIT=0).
- Smoke nativo: EXIT=0; smoke ARM musleabi: EXIT=0 (com SKIP nomeado do ffi libc).

## Limitações de ferramenta (declaradas)
- `/Projects` não montado no sandbox: pedidos lidos por `get_temporary_link` do conector Dropbox e leitura do link.
- Download direto do Dropbox bloqueado pela allowlist do sandbox: QEMU `s390x`, `mips64`, `mips64el`, `aarch64`, `riscv64`, `loongarch64` não executáveis aqui.
- Zig 0.17.1 sem libc/SDK para `mips-linux-gnu` (o32) e `*-macos-gnu`.
- Execução de s390x/mips64 e dos smokes aarch64/riscv64/loongarch64 fica pendente para o Compilador.

## Arquivo de commits deste lote
`803a7b5` (001), `c15e401` (002), `5eaeeea` (008), `1473fb2` (009), `18e3e40` (010 build), `bf02ff4` (012), registro do lote (último commit; 003–007 e 011 sem fonte).
