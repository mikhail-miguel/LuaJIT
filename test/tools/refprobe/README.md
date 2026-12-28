# Differential probes that have to be a program

A case in `test/cases/` checks this tree against itself. Some contracts need a
second implementation to compare with, and for those the probe lives here: the
same program is built twice — or run twice — and the outputs are diffed.

| probe | reference | how to build and run it |
|-------|-----------|-------------------------|
| `resetthread.c` | Lua 5.4.9 | the header of the file has the two `gcc` lines, one against `/tmp/lua549/liblua.a` and one against `src/libluajit.a` |
| `table_clone.lua` | the OpenResty fork (`refs/remotes/fork/openresty_luajit2`) | the header of the file has the `git archive`/`make` lines for `/tmp/lj2` and the two invocations to diff |

Rules for adding one here:

* the reference is named in the header, with the exact version or commit, and
  the commands that build it;
* the probe prints facts, one per line, and nothing that depends on addresses,
  timing or file paths (`tostring(table)` is out: it prints an address);
* a difference in the diff is either a declared divergence (then it is in an
  ADR and in the case header) or a defect (then it is a DEBT-* entry);
* the contract it pins also exists as a case in `test/cases/`, because the
  suite is what runs on every push, on every architecture. The probe is the
  evidence, not the gate.
