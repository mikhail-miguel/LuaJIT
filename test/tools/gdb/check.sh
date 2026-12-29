#!/bin/sh
# Verificação do `src/luajit-gdb.py` (item 10 da fila do inventário de forks):
# a sonda, uma contraprova de conteúdo e a guarda de "sem símbolos".
#
#   sh test/tools/gdb/check.sh [caminho-do-luajit] [caminho-do-gdb]
#
# Comporta-se de duas formas, conforme o binário tenha ou não informação de
# depuração — é o que deixa o mesmo script servir aos dois passos do job `gdb`:
#
# * **com** símbolos (`make CCDEBUG=-g`): roda a sonda e compara com
#   `expected.txt`; depois roda a contraprova, que troca `exdata` por `exdata2`
#   numa cópia do script e exige que a comparação **falhe**;
# * **sem** símbolos (`make`, o build normal): exige a recusa declarada,
#   `luajit-gdb.py failed to load: no debugging symbols found for libluajit`, e
#   nada mais. É a guarda: o script nunca inventa valores a partir de uma
#   estrutura que ele não conhece.
#
# A sonda roda só aqui e no CI, não no `make test`: ela precisa de `gdb` e de um
# build com `-g`, e a suíte roda em qualquer arquitetura a cada push.

set -e

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
top=$(CDPATH= cd -- "$here/../../.." && pwd)

LUAJIT=${1:-src/luajit}
GDB=${2:-gdb}
TMP=${TMPDIR:-/tmp}/luajit-gdb-check.$$

trap 'rm -rf "$TMP"' EXIT HUP INT TERM
mkdir -p "$TMP"

cd "$top"

if [ ! -x "$LUAJIT" ]; then
  echo "check.sh: sem binário em $LUAJIT (construa a árvore antes)" >&2
  exit 2
fi

# O build tem símbolos de tipo para as estruturas internas?
if "$GDB" --batch -nx "$LUAJIT" -ex "info types ^lua_State$" 2>/dev/null \
    | grep -q "struct lua_State" && \
   "$GDB" --batch -nx "$LUAJIT" -ex "info types ^GCstr$" 2>/dev/null \
    | grep -q "struct GCstr"; then
  have_debug=1
else
  have_debug=0
fi

if [ "$have_debug" -eq 0 ]; then
  echo "== sem informação de depuração: a guarda tem de recusar o build"
  "$GDB" --batch -nx "$top/$LUAJIT" \
    -ex "source src/luajit-gdb.py" > "$TMP/guard.out" 2>&1 || true
  if ! grep -q "no debugging symbols found for libluajit" "$TMP/guard.out"; then
    echo "FALHA: o script não recusou um build sem símbolos" >&2
    cat "$TMP/guard.out" >&2
    exit 1
  fi
  echo "ok: recusou com a mensagem declarada"
  exit 0
fi

echo "== sonda: gdb real sobre a árvore nativa"
sh "$here/run.sh" "$LUAJIT" "$GDB" > "$TMP/probe.out" 2>&1
if ! diff -u "$here/expected.txt" "$TMP/probe.out"; then
  echo "FALHA: a saída da sonda difere de expected.txt" >&2
  exit 1
fi
echo "ok: $(wc -l < "$TMP/probe.out") linhas iguais a expected.txt"

echo "== contraprova: trocar exdata por exdata2 tem de quebrar a sonda"
sed "s/strx64(l\['exdata'\])/strx64(l['exdata2'])/" src/luajit-gdb.py \
  > "$TMP/luajit-gdb-swapped.py"
if cmp -s src/luajit-gdb.py "$TMP/luajit-gdb-swapped.py"; then
  echo "FALHA: a contraprova não conseguiu alterar o script (sed não casou)" >&2
  exit 1
fi
cp src/luajit-gdb.py "$TMP/luajit-gdb-orig.py"
cp "$TMP/luajit-gdb-swapped.py" src/luajit-gdb.py
status=0
sh "$here/run.sh" "$LUAJIT" "$GDB" > "$TMP/swapped.out" 2>&1 || status=$?
cp "$TMP/luajit-gdb-orig.py" src/luajit-gdb.py
if [ "$status" -ne 0 ]; then
  echo "FALHA: a sonda tropeçou em vez de produzir saída errada" >&2
  cat "$TMP/swapped.out" >&2
  exit 1
fi
if diff -q "$here/expected.txt" "$TMP/swapped.out" > /dev/null; then
  echo "FALHA: com os campos trocados a sonda continuou igual" >&2
  diff -u "$here/expected.txt" "$TMP/swapped.out" >&2 || true
  exit 1
fi
echo "ok: a troca dos campos muda a saída (contraprova cumprida)"
