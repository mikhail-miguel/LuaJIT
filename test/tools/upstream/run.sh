#!/bin/sh
# Sondas das issues abertas do upstream (docs/compat/08-upstream-triage.md).
#
#   sh test/tools/upstream/run.sh [caminho-do-luajit]
#
# Cada sonda imprime uma linha `verdict: PASS|FAIL|SKIP` e sai com 1 só quando
# reprova. Este roteiro roda todas e resume; ele não decide nada — a
# classificação de cada issue está no documento e nas entradas do catálogo.
#
# As sondas de arquitetura (1560 no arm/ppc, 1562/1564/1565 no arm64) pulam
# sozinhas nas outras. Rodar em CI: os jobs `arm64-native` e `qemu` do
# multiarch.yml chamam `make upstream` e publicam o resumo no run; no x86-64 as
# de arm64 pulam por construção.
#
# Sob emulador, `LUAJIT_TEST_INTERPRETER` (a mesma variável que o test/run.lua
# usa) traz o comando completo, emulador e sysroot incluídos, terminando no
# binário. Aqui ele é reaproveitado como prefixo, para que a sonda rode o
# convidado do mesmo jeito que a suíte.

set -e

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
top=$(CDPATH= cd -- "$here/../../.." && pwd)
LUAJIT=${1:-src/luajit}

cd "$top"

if [ ! -x "$LUAJIT" ]; then
  echo "run.sh: sem binário em $LUAJIT (construa a árvore antes)" >&2
  exit 2
fi

# Sob qemu o binário do convidado não roda direto: o prefixo vem do mesmo
# `LUAJIT_TEST_INTERPRETER` que o runner da suíte usa.
run_luajit() {
  if [ -n "${LUAJIT_TEST_INTERPRETER:-}" ]; then
    prefix=${LUAJIT_TEST_INTERPRETER% *}
    $prefix "$LUAJIT" "$@"
  else
    "$LUAJIT" "$@"
  fi
}

tmp=${TMPDIR:-/tmp}/luajit-upstream-probes.$$
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
mkdir -p "$tmp"

# A sonda 1565 precisa de uma biblioteca compartilhada; só vale a pena compilar
# onde a ABI afetada existe (arm64) e há compilador.
so=""
if [ "$(run_luajit -e 'io.write(jit.arch)')" = "arm64" ] && command -v cc >/dev/null 2>&1; then
  if cc -O2 -shared -fPIC -o "$tmp/lib1565.so" "$here/1565_struct_ref.c" 2>"$tmp/cc.err"; then
    so="$tmp/lib1565.so"
  else
    echo "1565: cc falhou; a sonda vai declarar o que falta" >&2
    sed -n 1,3p "$tmp/cc.err" >&2
  fi
fi

fail=0
# As linhas `diag:` viajam com o número da sonda, porque o CI só copia para as
# anotações as linhas que começam com ele (`.github/workflows/multiarch.yml`).
# São limitadas a seis por sonda: uma anotação é um resumo, não um log.
run() {
  name=$1; shift
  out=$("$@" 2>&1) || fail=1
  printf '%-6s %s\n' "$name" "$(printf '%s' "$out" | grep -m 1 '^verdict:' || printf 'verdict: FAIL  (sem verdict)')"
  printf '%s\n' "$out" | grep '^diag:' | head -n 6 | while IFS= read -r line; do
    printf '%-6s %s\n' "$name" "$line"
  done
  # O que não cabe numa linha (o IR de um traço e a desmontagem dele) sai nas
  # linhas `pack:` e vai inteiro, sem indentação: o log do job e o artefato
  # ficam num armazenamento que o ambiente de publicação não alcança, e a
  # anotação é o único caminho de volta (ver `.github/workflows/multiarch.yml`).
  printf '%s\n' "$out" | grep '^pack:' | head -n 200
  printf '%s\n' "$out" | grep -v '^verdict:' | grep -v '^diag:' | grep -v '^pack:' \
    | sed 's/^/       /'
}

echo "== sondas ($(run_luajit -v 2>&1 | head -n 1 | sed 's/,.*//'), $(run_luajit -e 'io.write(jit.arch)'))"

run 1551 run_luajit "$here/1551_pow2.lua"
run 1560 run_luajit "$here/1560_shift_mask.lua"
run 1561 run_luajit "$here/1561_tobit_gap.lua"
run 1562 run_luajit "$here/1562_arm64_sigill.lua"
run 1563 run_luajit "$here/1563_union_byte_store.lua"
run 1564 run_luajit "$here/1564_arm64_loop_int.lua"
if [ -n "$so" ]; then
  run 1565 run_luajit "$here/1565_struct_ref.lua" "$so"
else
  run 1565 run_luajit "$here/1565_struct_ref.lua"
fi
run 1567 run_luajit "$here/1567_xload_fusion.lua"

echo
if [ "$fail" -eq 0 ]; then
  echo "todas as sondas passaram ou pularam"
else
  echo "ha sonda reprovando: ver docs/compat/08-upstream-triage.md" >&2
fi
exit "$fail"
