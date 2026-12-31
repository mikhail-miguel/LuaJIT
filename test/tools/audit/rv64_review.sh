#!/bin/sh
# Run before each release. Only fetch into a disposable bare repository.
set -eu
base=2c509ee67e20772bce3a11ce8f53b6b14b4980bb
source=${1:-https://github.com/plctlab/LuaJIT.git}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git init -q --bare "$tmp"
git -C "$tmp" fetch --no-tags "$source" refs/heads/riscv64-v2.1-branch
tip=$(git -C "$tmp" rev-parse FETCH_HEAD)
printf 'reviewed=%s upstream=%s\n' "$base" "$tip"
if [ "$base" != "$tip" ]; then
  git -C "$tmp" merge-base --is-ancestor "$base" "$tip" || {
    echo 'Review upstream history before proceeding.' >&2
    exit 2
  }
  git -C "$tmp" log --oneline "$base..$tip"
  git -C "$tmp" diff --stat "$base" "$tip"
  echo 'Review changes and validate rv64vm, riscv64 suite and ffiabi before advancing the baseline.' >&2
  exit 1
fi
