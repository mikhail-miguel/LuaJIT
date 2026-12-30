#!/bin/sh
# Gera a VM do RISC-V 64 na máquina de trabalho, sem cross compiler.
#
#   sh test/tools/riscv64/vmcheck.sh [caminho-do-minilua] [compilador]
#
# O que isto prova: que todos os handlers de `src/vm_riscv64.dasc` são
# montados pelo DynASM para o alvo e que o `buildvm` consegue emitir o
# `lj_vm.S` — ou seja, que nenhuma instrução do alvo ficou sem codificação,
# nenhum macro ficou com parâmetro a mais e nenhum salto relativo saiu do
# alcance (o erro que este roteiro pegou primeiro: `DASM error 150005e3`, um
# branch tipo B a mais de 4 KB de distância).
#
# O que isto **não** prova: que o código gerado está certo. Isso só a suíte sob
# emulador diz (`make test` com LUAJIT_TEST_INTERPRETER, no CI). O buildvm
# gerado aqui é um binário de host que codifica para o alvo: nenhum compilador
# RISC-V é necessário para montar, só para ligar o LuaJIT inteiro.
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

tmp=${TMPDIR:-/tmp}/luajit-rv64-vm.$$
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
mkdir -p "$tmp"

# As mesmas flags que o src/Makefile passa ao DynASM para este alvo.
"$MINILUA" ../dynasm/dynasm.lua \
  -D RISCV64 -D ENDIAN_LE -D P64 -D JIT -D FFI -D DUALNUM -D FPU -D HFABI \
  -D VER= -o "$tmp/buildvm_arch.h" vm_riscv64.dasc

# Um buildvm de host que codifica para o alvo: é o que o build cruzado faz, só
# que sem precisar do compilador do alvo, porque o buildvm não é ligado a ele.
# As fontes do buildvm vão para o diretório temporário: `#include
# "buildvm_arch.h"` procura primeiro ao lado do arquivo que inclui, e o
# `src/host/buildvm_arch.h` que a construção de host já gerou é o do alvo do
# host (x64), não o do RISC-V.
cp host/buildvm.c host/buildvm_asm.c host/buildvm_peobj.c host/buildvm_lib.c \
  host/buildvm_fold.c host/buildvm.h host/buildvm_libbc.h "$tmp/"
cp ../dynasm/dasm_riscv.h "$tmp/"
if ! "$CC" -O2 -I"$tmp" -I. -DLUAJIT_TARGET=LUAJIT_ARCH_RISCV64 \
    -DLUAJIT_OS=LUAJIT_OS_LINUX -DLJ_ARCH_HASFPU=1 -DLJ_ABI_SOFTFP=0 \
    -o "$tmp/buildvm" "$tmp"/buildvm.c "$tmp"/buildvm_asm.c \
    "$tmp"/buildvm_peobj.c "$tmp"/buildvm_lib.c "$tmp"/buildvm_fold.c \
    2>"$tmp/cc.err"; then
  sed -n 1,5p "$tmp/cc.err" >&2
  exit 2
fi

"$tmp/buildvm" -m elfasm -o "$tmp/lj_vm.S" vm_riscv64.dasc
"$tmp/buildvm" -m vmdef -o "$tmp/vmdef.lua" "$tmp/lj_vm.S"

grep -q 'lj_vm_asm_begin' "$tmp/lj_vm.S" || {
  echo "vmcheck.sh: lj_vm.S sem o ponto de entrada" >&2
  exit 1
}

echo "vmcheck.sh: VM do riscv64 montada ($(grep -c '' "$tmp/lj_vm.S") linhas de lj_vm.S, $(grep -c '' "$tmp/vmdef.lua") de vmdef.lua)"
