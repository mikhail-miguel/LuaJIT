#!/bin/sh
# Sondas das issues abertas do upstream (docs/compat/08-upstream-triage.md).
#
#   sh test/tools/upstream/run.sh [caminho-do-luajit]
#   sh test/tools/upstream/run.sh --gate [caminho-do-luajit]
#
# Cada sonda imprime uma linha `verdict: PASS|FAIL|SKIP` e sai com 1 só quando
# reprova. Este roteiro roda todas e resume; ele não decide nada — a
# classificação de cada issue está no documento e nas entradas do catálogo.
#
# `--gate` roda só as sondas cujo defeito já está corrigido nesta árvore
# (`GATE` abaixo): para elas uma reprovação é regressão, não dívida herdada, e é
# o modo que o CI chama sem `|| true`. As outras continuam informativas — o
# defeito que elas reproduzem está aberto no upstream.
#
# As sondas de arquitetura (1560 no arm/ppc, 1562/1564/1565 no arm64) pulam
# sozinhas nas outras; a 1562ir (a causa do 1562, lida no IR) roda em qualquer
# alvo com JIT e é a única que acusa em mais de uma arquitetura. Rodar em CI: os jobs `arm64-native` e `qemu` do
# multiarch.yml chamam `make upstream` (que só publica) e `make upstream-gate`
# (que reprova o job se uma das já corrigidas voltar); no x86-64 as de arm64
# pulam por construção. Sonda que precisa de compilador declara o pulo em vez de
# morrer: num alvo sem JIT, `jit.opt.start` derruba o processo e o `verdict:`
# vira `FAIL (sem verdict)`.
#
# Sob emulador, `LUAJIT_TEST_INTERPRETER` (a mesma variável que o test/run.lua
# usa) traz o comando completo, emulador e sysroot incluídos, terminando no
# binário. Aqui ele é reaproveitado como prefixo, para que a sonda rode o
# convidado do mesmo jeito que a suíte.

set -e

# Sondas que já são gate. Entra aqui quem tem o defeito corrigido nesta árvore e
# coberto por um caso da suíte (test/cases/regression/), de modo que a sonda
# serve para provar que a correção vale também no alvo do relato:
#   1551  potência de dois em ponto flutuante no arm64 (corrigida na etapa 23)
#   1560  deslocamento sem máscara no arm/ppc (corrigida na etapa 23)
#   1563  byte de union em int32 no arm64 (corrigida na etapa 25)
#   1564  aritmética inteira em laço no arm64 (corrigida na etapa 28, DEBT-062)
#   1562  instrução inválida no arm64 (corrigida na etapa 29, DEBT-061)
#   1562ir  a causa do 1562 no IR: instrução `num` lendo `int ALOAD` sem CONV
#           (corrigida na etapa 34, DEBT-067 -- `loop_unroll` não revalidava o
#           tipo do operando substituído). É a sonda que fecha o item: um `num`
#           sobre um `int` cru é o que manda um ALOAD inteiro para registrador
#           de ponto flutuante no arm64.
#   1565  struct por referência sem âncora (corrigida na etapa 30, DEBT-063)
#   1565n o caso com duas cópias vivas ao mesmo tempo (idem)
GATE="1551 1560 1562 1562ir 1563 1564 1565 1565n"

gate_only=0
if [ "$1" = "--gate" ]; then
  gate_only=1
  shift
fi

in_gate() {
  case " $GATE " in
    *" $1 "*) return 0 ;;
  esac
  return 1
}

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
if [ "$(run_luajit -e 'io.write(jit.arch)')" = "arm64" ] &&
   command -v cc >/dev/null 2>&1; then
  if cc -O2 -shared -fPIC -o "$tmp/lib1565.so" "$here/1565_struct_ref.c" 2>"$tmp/cc.err"; then
    so="$tmp/lib1565.so"
  else
    echo "1565: cc falhou; a sonda vai declarar o que falta" >&2
    sed -n 1,3p "$tmp/cc.err" >&2
  fi
fi

fail=0
# O `verdict:` de cada sonda é uma anotação própria (uma linha, é o que as notas
# de release citam). As linhas `diag:` e `pack:` -- a contagem de IR, o traço que
# reprovou, o IR inteiro e a desmontagem -- também levam o número da sonda, mas
# o CI as junta numa anotação só: o limite é de dez anotações por passo e as oito
# sondas já ocupam oito. Sem isso a 1565 e a 1567 ficavam sem verdict publicado.
run() {
  name=$1; shift
  if [ "$gate_only" -eq 1 ] && ! in_gate "$name"; then
    return 0
  fi
  out=$("$@" 2>&1) || fail=1
  printf '%-6s %s\n' "$name" "$(printf '%s' "$out" | grep -m 1 '^verdict:' || printf 'verdict: FAIL  (sem verdict)')"
  printf '%s\n' "$out" | grep -E '^(diag:|pack:)' | head -n 300 | sed "s/^/$name   /"
  printf '%s\n' "$out" | grep -vE '^(verdict:|diag:|pack:)' | sed 's/^/       /'
}

if [ "$gate_only" -eq 1 ]; then
  echo "== sondas de gate ($GATE) — $(run_luajit -v 2>&1 | head -n 1 | sed 's/,.*//'), $(run_luajit -e 'io.write(jit.arch)')"
else
  echo "== sondas ($(run_luajit -v 2>&1 | head -n 1 | sed 's/,.*//'), $(run_luajit -e 'io.write(jit.arch)'))"
fi

run 1551 run_luajit "$here/1551_pow2.lua"
run 1560 run_luajit "$here/1560_shift_mask.lua"
run 1561 run_luajit "$here/1561_tobit_gap.lua"
run 1562 run_luajit "$here/1562_arm64_sigill.lua"
# A causa do 1562 (DEBT-067), não o sintoma: o IR, que é portátil, então a
# sonda roda em todo alvo com JIT e diz no verdict o que encontrou.
run 1562ir run_luajit "$here/1562_ir_conv.lua"
run 1563 run_luajit "$here/1563_union_byte_store.lua"
run 1564 run_luajit "$here/1564_arm64_loop_int.lua"
if [ -n "$so" ]; then
  run 1565 run_luajit "$here/1565_struct_ref.lua" "$so"
else
  run 1565 run_luajit "$here/1565_struct_ref.lua"
fi
if [ -n "$so" ]; then
  run 1565n run_luajit "$here/1565_nested_ref.lua" "$so"
else
  run 1565n run_luajit "$here/1565_nested_ref.lua"
fi
run 1567 run_luajit "$here/1567_xload_fusion.lua"

echo
if [ "$fail" -eq 0 ]; then
  if [ "$gate_only" -eq 1 ]; then
    echo "todas as sondas de gate passaram ou pularam"
  else
    echo "todas as sondas passaram ou pularam"
  fi
else
  if [ "$gate_only" -eq 1 ]; then
    echo "ha sonda de gate reprovando: e regressao de correcao ja feita, ver docs/compat/08-upstream-triage.md" >&2
  else
    echo "ha sonda reprovando: ver docs/compat/08-upstream-triage.md" >&2
  fi
fi
exit "$fail"
