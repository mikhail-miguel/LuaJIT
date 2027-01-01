# Registro do lote Construtor (12 pedidos)

Branch: `arena/021ad84a-luajit`. Base do lote: `d37c01ae`.
Formato: pedido · estado · causa · arquivo:linha · commit · comando de prova.

| # | Pedido | Estado | Causa | Arquivo:linha | Commit | Prova |
|---|--------|--------|-------|---------------|--------|-------|
| 001 | gnueabihf/musleabihf: `__floatdidf/…` ausentes | fechado | Zig compiler-rt exporta `__aeabi_l2d/ul2d/l2f/ul2f` em ARM EABI | `src/lj_ircall.h` (ramo `LJ_TARGET_ARM && __ARM_EABI__`) | `803a7b5` | `make` cruzado `arm-linux-musleabihf` BUILD_RC=0; QEMU `test/run.lua` 854/818/0/36 |
| 008 | musleabi: `__aeabi_cdcmple/cdcmpeq` ausentes e APSR | fechado | Zig não exporta os helpers; VM lê APSR após `bl` sem `msr` | `src/lj_aeabi.S` (novo), `src/lj_ircall.h`, `src/vm_arm.dasc:1721,2847,3033,4600`, `src/Makefile:526` | `5eaeeea` | `make` cruzado `arm-linux-musleabi` BUILD_RC=0; QEMU `test/run.lua` 854/818/0/36 (antes 711/107); nativo `make test` 866/856/0/10 |
| 002 | PPC64 (le/be) declarado como `#error` enganoso | fechado (alternativa b) | Árvore não tem back-end PPC64; `qemu-ppc64*` ausente do inventário | `src/lj_arch.h:381-382` | (este commit) | `zig cc -target powerpc64le-linux-musl -c` e `powerpc64-linux-musl` → RC=2 com mensagem declarada; contraprova `powerpc-linux-musleabi -c` de `#include "lj_arch.h"` → RC=0, `LJ_TARGET_PPC` ativo; nativo `make test` 866/856/0/10 |

Pendentes (não iniciados neste registro): 003, 004, 005, 006, 007, 009, 010, 011, 012.

Limitação de ferramenta (declarada): `/Projects` não montado no sandbox; leitura dos pedidos via conector Dropbox
(`get_temporary_link` + leitura do link); `qemu-ppc64*`, `qemu-s390x`, `qemu-mips64*` não inventariados no Dropbox para execução.
