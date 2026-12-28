#!/bin/sh
# Measure C line coverage of the suite and write docs/audit/coverage.md.
#
# WHY THIS EXISTS
#   DEBT-027: the project had no measured coverage at all. Every claim about
#   "this path is exercised by the suite" rested on reading the tests. `gcov`
#   turns that into a number, and the number is only useful if it is produced by
#   one command that anybody can re-run -- otherwise it is a screenshot in a
#   chat, not evidence.
#
# WHAT IT DOES
#   1. rebuilds the tree with --coverage (host and target, because buildvm and
#      the interpreter are compiled separately);
#   2. runs the full suite, which is what produces the .gcda counters;
#   3. asks gcov for the line coverage of every src/*.c that has counters;
#   4. writes docs/audit/coverage.md (table + the files under 50%) and prints
#      the summary;
#   5. cleans up: the tree is left uninstrumented and rebuilt normally, so a
#      coverage run never leaks into the next `make test`.
#
# WHAT IT IS NOT
#   * It is not a gate. Coverage numbers move with the compiler version and with
#     which library functions the platform pulls in; the CI gate stays the suite.
#   * It does not measure the JIT-compiled paths as such: the suite runs with the
#     JIT on and off, so both are counted, but a line inside a machine-code
#     generator that only the trace compiler reaches shows up as covered only
#     when a trace is recorded.
#
# USAGE
#   make coverage            # or: sh tools/docs/coverage.sh
#   COVERAGE_MIN=40 make coverage   # change the "low coverage" cut-off

set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$repo_root"

min=${COVERAGE_MIN:-50}
out=docs/audit/coverage.md
jobs=${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)}

if ! command -v gcov >/dev/null 2>&1; then
  echo "coverage: gcov is not installed; cannot measure coverage" >&2
  exit 2
fi
if ! command -v gcc >/dev/null 2>&1; then
  echo "coverage: gcc is not installed" >&2
  exit 2
fi

compiler=$(gcc --version | head -1)
gcov_version=$(gcov --version | head -1)

echo "==> rebuilding with --coverage"
make clean >/dev/null 2>&1 || true
make -j"$jobs" \
  TARGET_CFLAGS="--coverage -O1" TARGET_LDFLAGS="-Wl,-E --coverage" \
  HOST_CFLAGS="--coverage -O1" HOST_LDFLAGS="--coverage" >/dev/null

echo "==> running the suite (this is what produces the counters)"
suite=$(./src/luajit test/run.lua 2>&1 | tail -1)
echo "    $suite"

echo "==> collecting gcov numbers"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
files=""
for gcda in src/*.gcda; do
  [ -e "$gcda" ] || continue
  base=$(basename "$gcda" .gcda)
  [ -f "src/$base.c" ] || continue
  files="$files $base"
done
if [ -z "$files" ]; then
  echo "coverage: no .gcda files produced; is the tree instrumented?" >&2
  exit 1
fi

# One gcov run per translation unit, from src/, keeping only the line for the
# file itself (gcov also reports the headers it pulls in).
# gcov -n prints, per source file:
#   File 'lib_base.c'
#   Lines executed:65.57% of 395
# so the percentage is field 2 of the second line (without the prefix/suffix) and
# the number of instrumented lines is field 4.
( cd src && for base in $files; do
    gcov -n -o . "$base.c" 2>/dev/null | awk -v f="$base.c" '
      $0 == "File '"'"'" f "'"'"'" {
        getline
        if ($1 == "Lines") {
          p = $2
          sub(/^executed:/, "", p); sub(/%$/, "", p)
          printf "%s %s %s\n", f, p, $4
        }
      }'
  done ) >"$tmp/raw.txt"

low=""
table=""
while read -r file pct lines; do
  [ -n "$lines" ] || lines=0
  # Rounded for display; the sums below use the printed percentages, which is
  # stated in the report.
  table="$table| \`$file\` | $(printf '%.1f' "$pct") | $lines |
"
  if awk -v p="$pct" -v m="$min" 'BEGIN { exit !(p < m) }'; then
    low="$low| \`$file\` | $(printf '%.1f' "$pct") | $lines |
"
  fi
done <"$tmp/raw.txt"

# Weighted with the per-file line counts. Done in awk because the percentages
# are fractional and POSIX shell arithmetic is integer-only.
totals=$(awk '{ t += $3; c += $3 * $2 / 100 }
  END { printf "%d %.1f", t, (t > 0 ? 100 * c / t : 0) }' "$tmp/raw.txt")
total_lines=${totals% *}
overall=${totals#* }

count_low=$(printf '%s' "$low" | grep -c '^| `' || true)

{
  echo "# Cobertura das linhas de C medidas pela suíte"
  echo
  echo "Gerado por \`make coverage\` (\`tools/docs/coverage.sh\`). **Não é portão de"
  echo "CI**: o portão continua sendo a suíte; este arquivo é a medida de"
  echo "DEBT-027, reproduzível por um comando."
  echo
  echo "* Compilador: \`$compiler\`"
  echo "* gcov: \`$gcov_version\`"
  echo "* Suíte: \`$suite\`"
  echo "* Instrumentação: \`TARGET_CFLAGS=\"--coverage -O1\"\` e \`HOST_CFLAGS=\"--coverage -O1\"\`"
  echo
  echo "## Resumo"
  echo
  echo "| medida | valor |"
  echo "|--------|-------|"
  echo "| arquivos com contadores | $(printf '%s' "$table" | grep -c '^| `') |"
  echo "| linhas instrumentadas | $total_lines |"
  echo "| cobertura de linhas do conjunto | **$overall %** |"
  echo "| arquivos abaixo de $min % | $count_low |"
  echo
  echo "A soma é a média ponderada pelo número de linhas de cada arquivo, com as"
  echo "porcentagens que o gcov imprime (uma casa decimal); é uma leitura de"
  echo "ordem de grandeza, não um número de precisão artificial."
  echo
  echo "## Arquivos abaixo de $min % ($count_low)"
  echo
  if [ "$count_low" -eq 0 ]; then
    echo "Nenhum."
  else
    echo "| arquivo | linhas (%) | linhas |"
    echo "|---------|------------|--------|"
    printf '%s' "$low"
  fi
  echo
  echo "## Todos os arquivos medidos"
  echo
  echo "| arquivo | linhas (%) | linhas |"
  echo "|---------|------------|--------|"
  printf '%s' "$table" | sort -t'|' -k3 -n
} >"$out"

echo "==> wrote $out (conjunto: $overall %, $count_low arquivo(s) abaixo de $min %)"

echo "==> cleaning up the instrumented tree"
make clean >/dev/null 2>&1 || true
make -j"$jobs" >/dev/null
echo "==> tree rebuilt without instrumentation"
