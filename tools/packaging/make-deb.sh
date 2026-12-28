#!/bin/sh
# Build a Debian package (.deb) for a validated compatibility release.
#
# WHY THIS EXISTS
#   The project's release policy (docs/releases/README.md, ADR-015) requires
#   every validated stage to ship binaries and source. A tarball is enough for
#   someone who knows where to put the files; a .deb is what makes the release
#   installable on Debian/Ubuntu with `dpkg -i` or `apt install ./file.deb`.
#   This script is the only place that knows the layout, so the release
#   workflow (`.github/workflows/release.yml`) and a human running it locally
#   produce byte-similar packages.
#
# INPUTS
#   $1 (optional)  release tag. Two schemes are accepted, because the naming
#                  convention changed in stage 8 (see docs/releases/README.md):
#                    * `compat-*`            legacy, e.g. `compat-5` -> 2.1.compat5-1
#                    * `v2.1-compat55-X.Y.Z` current, e.g.
#                      `v2.1-compat55-0.0.8` -> 2.1+compat55-0.0.8-1
#                  From 0.0.9 on the current scheme also carries the Debian
#                  epoch, `1:2.1+compat55-0.0.9-1`, which lifts every new
#                  package above the legacy `2.1.compat*-1` family (ADR-030).
#                  Defaults to the most recent tag of either scheme reachable
#                  from HEAD.
#   Environment:   OUT (output directory, default `dist`), JOBS (make -j).
#
# OUTPUTS
#   $OUT/luajit_<version>_<arch>.deb — the package itself.
#   exit status 0 only when the package was built *and* its contents were
#   executed successfully out of an extraction directory.
#
# WHAT GOES IN
#   Whatever `make install DESTDIR=… PREFIX=/usr` produces: the `luajit`
#   binary, the static and shared libraries, the headers, the `jit/*.lua`
#   modules, the man page and the pkg-config file. Plus the licence and the
#   release notes, so an installed machine can tell which compatibility stage
#   it runs without going online.
#
# WHAT THIS SCRIPT DOES NOT DO
#   It does not sign the package (no key lives in the repository) and it does
#   not upload it (the workflow does that with the release token).

set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
# The tag may be passed explicitly, which is the only form that works in a tree
# without .git (a release tarball, an unpacked source archive, a CI checkout
# exported with `git archive`): DEBT-049. Without an argument the most recent
# tag reachable from HEAD is used, and that does need the repository -- so say
# so plainly instead of letting `git describe` fail underneath the script.
if [ "$#" -ge 1 ] && [ -n "$1" ]; then
  tag=$1
elif git -C "$repo_root" rev-parse --git-dir >/dev/null 2>&1; then
  tag=$(git -C "$repo_root" describe --tags --abbrev=0 \
    --match 'compat-*' --match 'v2.1-compat55-*')
else
  echo "make-deb: no .git here, so there is no default tag; pass one explicitly:" >&2
  echo "          make deb TAG=v2.1-compat55-0.0.8   (or tools/packaging/make-deb.sh <tag>)" >&2
  exit 2
fi
out=${OUT:-$repo_root/dist}
jobs=${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)}

# The staging directory must be absolute: LuaJIT's install rules `cd src` and
# then write to $(DESTDIR)$(PREFIX)..., so a relative DESTDIR would silently
# point inside src/ and the install step would fail with a missing directory.
mkdir -p "$out"
out=$(CDPATH= cd -- "$out" && pwd)

# Two tag schemes, one Debian version each:
#
#   compat-4            -> 2.1.compat4-1                (legacy, up to compat-7)
#   v2.1-compat55-0.0.8 -> 2.1+compat55-0.0.8-1         (current, no epoch)
#   v2.1-compat55-0.0.9 -> 1:2.1+compat55-0.0.9-1       (current, with epoch)
#
# The epoch is the fix for the ordering hole of the two schemes above: '.' sorts
# above '+', so 2.1.compat7-1 came out *greater* than 2.1+compat55-0.0.8-1 and
# installing a current package over a legacy one was a downgrade for dpkg. An
# epoch outranks every version without one, so from 0.0.9 on the current family
# is above the legacy family and stays above it forever (ADR-030). It is applied
# from 0.0.9 and not retroactively, so re-running this script on the published
# tags below that floor reproduces exactly the packages that were published.
#
# Both keep a leading digit and sort above the plain upstream version, which is
# what a user expects from `dpkg -i` over a distro package. The hyphen after
# `compat55` separates the *target* Lua version from this project's version;
# the last hyphen introduces the Debian revision. No tilde is used anywhere: a
# tilde sorts *below* what it precedes, which would make the fork lose to the
# upstream package it is meant to replace. tools/packaging/check-deb-versions.sh
# proves the order with `dpkg --compare-versions`.
epoch_floor=0.0.9
case "$tag" in
  v2.1-compat55-*)
    proj_version=${tag#v2.1-compat55-}
    deb_version="2.1+compat55-${proj_version}-1"
    if dpkg --compare-versions "$proj_version" ge "$epoch_floor"; then
      deb_version="1:${deb_version}"
    fi
    notes_stem="compat55-${proj_version}"
    ;;
  compat-*)
    stage=${tag#compat-}
    deb_version="2.1.compat${stage}-1"
    notes_stem="$tag"
    ;;
  *)
    echo "make-deb: '$tag' is neither compat-* nor v2.1-compat55-*; pass one explicitly" >&2
    exit 2
    ;;
esac
arch=$(dpkg --print-architecture)

# The file name drops the epoch on purpose. A ':' is legal in a POSIX file name
# but not safe in a URL path, and GitHub rewrites release-asset names that carry
# anything outside [A-Za-z0-9._+-], turning ':' into '.': uploading
# luajit_1:2.1+... would be stored as luajit_1.2.1+... and every SHA256SUMS.txt
# entry (written from the local name) would then fail `sha256sum -c` on the
# downloaded file. Debian itself writes the epoch as %3a in pool paths, which
# GitHub also rewrites. So the epoch lives where dpkg reads it -- the Version
# field of the control file -- and the asset keeps the name family used since
# 0.0.1 (docs/releases/README.md, "Ordem de instalação dos pacotes Debian").
asset_name="luajit_${deb_version#*:}_${arch}.deb"
case "$asset_name" in
  *[!A-Za-z0-9._+-]*)
    echo "make-deb: '$asset_name' has characters GitHub renames in release assets" >&2
    exit 1
    ;;
esac
package=$asset_name
root="$out/deb-root"
notes="$repo_root/docs/releases/${notes_stem}.md"

echo "==> staging file tree (PREFIX=/usr, DESTDIR=$root)"
rm -rf "$root"
if [ ! -x "$repo_root/src/luajit" ]; then
  echo "==> tree is not built yet; building first"
  make -C "$repo_root" -j"$jobs"
fi
make -C "$repo_root" install DESTDIR="$root" PREFIX=/usr >/dev/null

echo "==> stripping binaries"
# Strip every executable object in the package, including the version-stamped
# copy of the interpreter that `make install` creates next to the `luajit`
# symlink. Debug symbols are not shipped in a release package.
find "$root" -type f \( -name 'luajit*' -o -name 'libluajit*' \) -exec strip --strip-unneeded {} + 2>/dev/null || true

echo "==> adding licence, release notes and package metadata"
docdir="$root/usr/share/doc/luajit"
mkdir -p "$docdir"
cp "$repo_root/COPYRIGHT" "$docdir/copyright"
if [ -f "$notes" ]; then
  gzip -9n -c "$notes" >"$docdir/changelog.gz"
fi
# Debian requires the changelog to be compressed and named this way; when the
# release notes are missing, ship a one-line changelog instead of nothing.
if [ ! -f "$docdir/changelog.gz" ]; then
  printf '%s\n' "luajit ($deb_version) unstable; urgency=low" "" \
    "  * Compatibility build ${tag}." "" \
    " -- LuaJIT compat maintainers <noreply@example.invalid>  $(date -R)" |
    gzip -9n >"$docdir/changelog.gz"
fi

installed_size=$(du -sk "$root" | cut -f1)
mkdir -p "$root/DEBIAN"
cat >"$root/DEBIAN/control" <<EOF
Package: luajit
Version: $deb_version
Architecture: $arch
Maintainer: LuaJIT compat maintainers <noreply@example.invalid>
Installed-Size: $installed_size
Depends: libc6, libgcc-s1 | libgcc1
Section: interpreters
Priority: optional
Conflicts: luajit
Replaces: luajit
Provides: luajit, libluajit-5.1-2
Homepage: https://github.com/mikhail-miguel/LuaJIT
Description: LuaJIT 2.1 with Lua 5.1-5.5 compatibility work (${tag})
 LuaJIT is a Just-In-Time compiler for the Lua language. This build is the
 compatibility fork: it keeps the Lua 5.1 surface intact and adds the
 language and library features of Lua 5.2, 5.3, 5.4 and 5.5 stage by stage,
 with tests running both with the JIT enabled and disabled.
 .
 Compatibility stage: ${tag}. See /usr/share/doc/luajit/changelog.gz.
EOF

# md5sums is what `dpkg --verify` checks; it must list every packaged file
# relative to the package root, excluding the metadata directory itself.
( cd "$root" && find . -path ./DEBIAN -prune -o -type f -print | sed 's|^\./||' |
  while read -r file; do printf '%s  %s\n' "$(md5sum "$file" | cut -d' ' -f1)" "$file"; done ) \
  >"$root/DEBIAN/md5sums"

echo "==> building $package (Version: $deb_version)"
mkdir -p "$out"
dpkg-deb --root-owner-group -Zxz --build "$root" "$out/$package" >/dev/null
dpkg-deb --info "$out/$package" | sed -n '1,12p'

echo "==> verifying the package runs when extracted"
checkdir="$out/deb-check"
rm -rf "$checkdir"
dpkg-deb -x "$out/$package" "$checkdir"
# The extracted binary must answer the version request and compute a 5.3
# operator, which is the cheapest end-to-end proof that the package is not
# just a correctly shaped archive.
"$checkdir/usr/bin/luajit" -e 'io.write(string.format("%s | 7//2=%d | ", jit.version, 7//2))' >/dev/null
extracted_version=$("$checkdir/usr/bin/luajit" -e 'io.write(7//2)')
if [ "$extracted_version" != "3" ]; then
  echo "make-deb: extracted binary computed 7//2 as '$extracted_version', expected 3" >&2
  exit 1
fi
rm -rf "$checkdir" "$root"

echo "==> built $out/$package"
