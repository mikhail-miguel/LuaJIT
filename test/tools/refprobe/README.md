# Differential probes that have to be a program

A case in `test/cases/` checks this tree against itself. Some contracts need a
second implementation to compare with, and for those the probe lives here: the
same program is built twice — or run twice — and the outputs are diffed.

| probe | reference | how to build and run it |
|-------|-----------|-------------------------|
| `resetthread.c` | Lua 5.4.9 | the header of the file has the two `gcc` lines, one against `/tmp/lua549/liblua.a` and one against `src/libluajit.a` |
| `table_clone.lua` | the OpenResty fork (`refs/remotes/fork/openresty_luajit2`) | the header of the file has the `git archive`/`make` lines for `/tmp/lj2` and the two invocations to diff |
| `table_count.lua` | the OpenResty fork (`refs/remotes/fork/openresty_luajit2`) | same recipe as `table_clone.lua`: build `/tmp/lj2`, run with `LUA_PATH="src/?.lua;;"` in each tree, `diff` the two outputs |
| `table_isarray.lua` | the OpenResty fork (`refs/remotes/fork/openresty_luajit2`) | idem |
| `bclist.lua` | the OpenResty fork (`refs/remotes/fork/openresty_luajit2`, LuaJIT 2.1.1796874287) | idem; the diff has exactly three `KN 0 …` lines, the declared divergence of ADR-047, and nothing else |
| `lua_hashstring.c` | tarantool/luajit `tarantool/master` (`b8587faf`) | the header of the file has the two `cc` lines; the fork's tree is built with `-DLUAJIT_SECURITY_PRNG=0` for a reproducible section 3, and the origin is built with `make -f Makefile.original` |
| `jit_prngstate.lua` | the OpenResty fork (`refs/remotes/fork/openresty_luajit2`, LuaJIT 2.1.1796874287) | idem; 21 lines, identical (the initial state is seeded, so it only prints values after a state is set) |
| `thread_exdata.c` | the OpenResty fork, `6c78faaa` (which carries `c844a613` and `341aded9`) | the header of the file has the two `cc` lines, one against each `src/libluajit.a`; the program compares only pointer identity (`lua_pushlightuserdata` of fixed anchors), never an address, so the two outputs are byte-identical |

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
