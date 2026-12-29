#!/bin/sh
# FFI calling-convention probe: compila a metade C e roda a metade Lua.
#
#   sh test/tools/ffi/run.sh [compilador] [caminho-do-luajit]
#
# O compilador padrão é `cc`; num build cruzado o CI passa o mesmo compilador do
# build (riscv64-linux-gnu-gcc, arm-linux-gnueabihf-gcc, ...), e a biblioteca sai
# para o alvo. Sob emulador, `LUAJIT_TEST_INTERPRETER` (a mesma variável que o
# test/run.lua usa) traz o comando completo — emulador e sysroot incluídos —
# terminando no binário; aqui ele é reaproveitado como prefixo.
#
# Sai com 1 quando alguma verificação reprova, com 2 quando não há como montar a
# sonda (sem compilador, sem binário). Só há FAIL quando a ABI entregou um valor
# diferente do que a constante esperada — o oráculo é o próprio C.

set -e

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
top=$(CDPATH= cd -- "$here/../../.." && pwd)
CC=${1:-cc}
LUAJIT=${2:-src/luajit}

cd "$top"

if [ ! -x "$LUAJIT" ]; then
  echo "run.sh: sem binário em $LUAJIT (construa a árvore antes)" >&2
  exit 2
fi

run_luajit() {
  if [ -n "${LUAJIT_TEST_INTERPRETER:-}" ]; then
    prefix=${LUAJIT_TEST_INTERPRETER% *}
    $prefix "$LUAJIT" "$@"
  else
    "$LUAJIT" "$@"
  fi
}

if ! command -v "$CC" >/dev/null 2>&1; then
  echo "verdict: SKIP  compilador $CC nao encontrado" >&2
  exit 2
fi

tmp=${TMPDIR:-/tmp}/luajit-ffi-probe.$$
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
mkdir -p "$tmp"

so=$tmp/libabi_probe.so
# -fPIC e -shared em todos os alvos: a sonda é carregada com ffi.load, não
# ligada ao binário. -O2 para que o compilador não decida manter os argumentos
# em registradores de um jeito só dele (a sonda mede a convenção, não o otimizador).
if ! "$CC" -O2 -shared -fPIC -o "$so" "$here/abi.c" 2>"$tmp/cc.err"; then
  echo "verdict: SKIP  $CC nao conseguiu compilar a sonda" >&2
  sed -n 1,5p "$tmp/cc.err" >&2
  exit 2
fi

echo "== sonda de ABI do FFI ($(run_luajit -e 'io.write(jit.version .. " " .. jit.arch)'))"
set +e
run_luajit "$here/abi.lua" "$so"
status=$?
set -e
exit "$status"
