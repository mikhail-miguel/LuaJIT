#!/bin/sh
# Sonda do `src/luajit-gdb.py` (item 10 da fila do inventário de forks): roda o
# gdb de verdade sobre a árvore nativa e compara a saída com `expected.txt`.
#
#   sh test/tools/gdb/run.sh [caminho-do-luajit] [caminho-do-gdb]
#
# Pré-requisito: a árvore construída **com informação de depuração**, porque o
# script lê `lua_State`, `TValue`, `global_State` e companhia por DWARF e não
# por offset fixo:
#
#   make clean && make CCDEBUG=-g
#
# O programa (`program.lua`) para numa função C chamada com o estado todo
# montado: os dois ponteiros de `thread.exdata` gravados e uma variável
# `<close>` pendente. A partir daí a sonda emite `lj-arch`, `lj-state`,
# `lj-exdata`, `lj-gc`, `lj-stack`, `lj-tv`, `lj-str` e `lj-tab`.
#
# A saída passa por `normalize.py` antes de ser comparada: endereços viram
# `ADDR` e os números do alocador viram `N`, porque mudam de run para run. O que
# sobra é o que a sonda promete — tipos, valores, frames, estados e os dois
# ponteiros. É essa parte que a contraprova consegue quebrar.

set -e

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
top=$(CDPATH= cd -- "$here/../../.." && pwd)

LUAJIT=${1:-src/luajit}
GDB=${2:-gdb}

# Roda a partir da raiz da árvore e com caminho **relativo**: o nome do chunk
# que aparece em `lj-stack` vem do caminho com que o programa foi carregado, e
# um caminho absoluto faria a saída depender de onde a árvore está clonada.
cd "$top"

if [ ! -x "$LUAJIT" ]; then
  echo "run.sh: sem binário em $LUAJIT (construa a árvore antes)" >&2
  exit 2
fi

# `-nx` ignora o gdbinit do usuário: a saída não pode depender da máquina.
# `set confirm off` evita pergunta em prompt quando algo é ambíguo.
"$GDB" --batch -nx \
  -iex "set pagination off" \
  -iex "set confirm off" \
  -iex "set print frame-arguments none" \
  "$LUAJIT" \
  -ex "source src/luajit-gdb.py" \
  -ex "break lj_cf_os_clock" \
  -ex "run test/tools/gdb/program.lua" \
  -ex "lj-arch" \
  -ex "lj-state" \
  -ex "lj-exdata" \
  -ex "lj-gc" \
  -ex "lj-stack" \
  -ex "lj-tv L->base" \
  -ex "lj-str &((global_State*)(L->glref.ptr64))->strempty" \
  -ex "lj-tab (GCtab*)(((global_State*)(L->glref.ptr64))->registrytv.gcr.gcptr64 & 0x7fffffffffff)" \
  2>&1 | python3 "$here/normalize.py"
