#!/bin/sh
# Gera a VM do LoongArch64 na máquina de trabalho, sem cross compiler.
#
#   sh test/tools/loongarch64/vmcheck.sh [caminho-do-minilua] [compilador]
#
# O que isto prova: que todos os handlers de `src/vm_loongarch64.dasc` são
# montados pelo DynASM para o alvo e que o `buildvm` consegue emitir o
# `lj_vm.S` — ou seja, que nenhuma instrução do alvo ficou sem codificação,
# nenhum macro ficou com parâmetro a mais e nenhum salto relativo saiu do
# alcance. Sem isto, um erro de encoding do dasc só apareceria no CI, dentro de
# um container trixie, misturado com o ruído do cross compiler.
#
# O que isto **não** prova: que o código gerado está certo. Isso só a suíte sob
# qemu-loongarch64 diz (`make test` com LUAJIT_TEST_INTERPRETER, no CI).
#
# Sai com 2 quando não há como montar (sem minilua, sem compilador).

set -e

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
top=$(CDPATH= cd -- "$here/../../.." && pwd)
MINILUA=${1:-$top/src/host/minilua}
CC=${2:-cc}

cd "$top/src"

if [ ! -x "$MINILUA" ]; then
  echo "vmcheck.sh: sem minilua em $MINILUA (rode make antes)" >&2
  exit 2
fi
if ! command -v "$CC" >/dev/null 2>&1; then
  echo "vmcheck.sh: compilador $CC nao encontrado" >&2
  exit 2
fi

tmp=${TMPDIR:-/tmp}/luajit-la64-vm.$$
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
mkdir -p "$tmp"

# As mesmas flags que o src/Makefile passa ao DynASM para este alvo.
"$MINILUA" ../dynasm/dynasm.lua \
  -D LOONGARCH64 -D ENDIAN_LE -D P64 -D JIT -D FFI -D DUALNUM -D FPU -D HFABI \
  -D VER= -o "$tmp/buildvm_arch.h" vm_loongarch64.dasc

# Um buildvm de host que codifica para o alvo: as fontes vão para o diretório
# temporário porque `#include "buildvm_arch.h"` procura primeiro ao lado do
# arquivo que inclui, e o `src/host/buildvm_arch.h` já gerado é o do host.
cp host/buildvm.c host/buildvm_asm.c host/buildvm_peobj.c host/buildvm_lib.c \
  host/buildvm_fold.c host/buildvm.h host/buildvm_libbc.h "$tmp/"
cp ../dynasm/dasm_loongarch64.h "$tmp/"
if ! "$CC" -O2 -I"$tmp" -I. -DLUAJIT_TARGET=LUAJIT_ARCH_LOONGARCH64 \
    -DLUAJIT_OS=LUAJIT_OS_LINUX -DLJ_ARCH_HASFPU=1 -DLJ_ABI_SOFTFP=0 \
    -o "$tmp/buildvm" "$tmp"/buildvm.c "$tmp"/buildvm_asm.c \
    "$tmp"/buildvm_peobj.c "$tmp"/buildvm_lib.c "$tmp"/buildvm_fold.c \
    2>"$tmp/cc.err"; then
  sed -n 1,5p "$tmp/cc.err" >&2
  exit 2
fi

"$tmp/buildvm" -m elfasm -o "$tmp/lj_vm.S" vm_loongarch64.dasc
"$tmp/buildvm" -m vmdef -o "$tmp/vmdef.lua" "$tmp/lj_vm.S"

grep -q 'lj_vm_asm_begin' "$tmp/lj_vm.S" || {
  echo "vmcheck.sh: lj_vm.S sem o ponto de entrada" >&2
  exit 1
}

echo "vmcheck.sh: VM do loongarch64 montada ($(grep -c '' "$tmp/lj_vm.S") linhas de lj_vm.S, $(grep -c '' "$tmp/vmdef.lua") de vmdef.lua)"
