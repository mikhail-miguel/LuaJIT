#!/bin/sh
# Prove the Debian version ordering of this fork with `dpkg --compare-versions`.
#
# WHY THIS EXISTS
#   The .deb version string is the only thing Debian compares when deciding
#   whether an install is an upgrade or a downgrade, so "the fork replaces the
#   distro package" is a claim about string ordering, not about intent. This
#   script turns that claim into an executable check that can be re-run on any
#   machine with dpkg available:
#
#     sh tools/packaging/check-deb-versions.sh
#
#   It is also the check that the release notes quote, so the recorded result
#   and the code cannot drift apart.
#
# THE STRINGS
#   upstream base        2.1                     (what a distro ships)
#   legacy fork scheme   2.1.compat3b-1 ... 2.1.compat7-1   (up to compat-7)
#   current, no epoch    2.1+compat55-0.0.1 ... 2.1+compat55-0.0.8-1
#   current, epoch       1:2.1+compat55-0.0.9-1 ...           (from 0.0.9 on)
#
#   `2.1+compat55-0.0.8-1` reads as: upstream 2.1, `+` private modification,
#   `compat55` the *target* Lua version, `0.0.8` this project's version, and
#   `-1` the Debian revision. No tilde: a tilde sorts *below* the string it
#   precedes, which would make the fork lose to the package it replaces.
#
#   The `1:` epoch, adopted for 0.0.9 and kept for every later version (ADR-030),
#   is what closes the ordering hole below: an epoch outranks every version that
#   has none, so a current package now upgrades from the legacy family instead of
#   being refused as a downgrade. The epoch lives in the control file only; the
#   file name does not carry it (a ':' cannot survive as a release asset name).
#
# WHAT IT PROVES, AND WHAT IT CANNOT
#   It proves the order of the strings. It cannot prove that a given machine
#   has not pinned `luajit` from the distro; that is a packaging policy matter,
#   documented in docs/releases/README.md.

set -eu

if ! command -v dpkg >/dev/null 2>&1; then
  echo "check-deb-versions: dpkg is not installed; cannot check Debian versions" >&2
  exit 2
fi

fail=0
# lt A B: A sorts strictly below B.
lt() {
  if dpkg --compare-versions "$1" lt "$2"; then
    printf 'ok   %-26s <  %s\n' "$1" "$2"
  else
    printf 'FAIL %-26s !< %s\n' "$1" "$2"
    fail=1
  fi
}
gt() {
  if dpkg --compare-versions "$1" gt "$2"; then
    printf 'ok   %-26s >  %s\n' "$1" "$2"
  else
    printf 'FAIL %-26s !> %s\n' "$1" "$2"
    fail=1
  fi
}

echo "== base to fork: the distro package must be below both fork schemes"
lt "2.1" "2.1.compat3b-1"
lt "2.1" "2.1+compat55-0.0.1"

echo
echo "== current scheme ascends with the project version"
prev="2.1"
for v in 0.0.1 0.0.2 0.0.3 0.0.4 0.0.5 0.0.6 0.0.7 0.0.8; do
  cur="2.1+compat55-$v"
  lt "$prev" "$cur"
  prev="$cur"
done

echo
echo "== the Debian revision sits above the bare project version"
lt "2.1+compat55-0.0.8" "2.1+compat55-0.0.8-1"
lt "2.1+compat55-0.0.7" "2.1+compat55-0.0.8-1"

echo
echo "== historical record: the legacy scheme sorts *above* the epoch-less current one"
# '.' (0x2e) > '+' (0x2b), so 2.1.compat7-1 wins against 2.1+compat55-0.0.8-1:
# before the epoch, installing a current package over a legacy one was a
# downgrade for dpkg. Kept as the measurement the decision rests on.
gt "2.1.compat7-1" "2.1+compat55-0.0.8-1"
lt "2.1" "2.1.compat7-1"

echo
echo "== from 0.0.9 on the epoch lifts the current scheme above the legacy one"
# The point of ADR-030: the measured deviation above stops applying to new
# packages, and no --force-downgrade is needed to install over 2.1.compat7-1.
lt "2.1.compat7-1" "1:2.1+compat55-0.0.9-1"
lt "2.1.compat7-1" "1:2.1+compat55-0.0.10-1"
lt "2.1+compat55-0.0.8-1" "1:2.1+compat55-0.0.9-1"
lt "2.1" "1:2.1+compat55-0.0.9-1"

echo
echo "== inside the epoch the project version still decides"
prev="1:2.1+compat55-0.0.8-1"
for v in 0.0.9 0.0.10 0.0.11 0.0.12 0.0.13 0.0.14 0.1.0 1.0.0; do
  cur="1:2.1+compat55-$v-1"
  lt "$prev" "$cur"
  prev="$cur"
done
lt "1:2.1+compat55-0.0.9" "1:2.1+compat55-0.0.9-1"

echo
echo "== the epoch is not retroactive: 0.0.1-0.0.8 keep the strings they shipped with"
gt "2.1+compat55-0.0.8-1" "2.1+compat55-0.0.1"
lt "2.1+compat55-0.0.8-1" "1:2.1+compat55-0.0.8-1"

echo
if [ "$fail" -ne 0 ]; then
  echo "check-deb-versions: FAILED" >&2
  exit 1
fi
echo "check-deb-versions: all comparisons hold"
