# Test suite

LuaJIT distributes no tests of its own, so this fork carries a suite that both
pins existing behaviour and measures progress towards Lua 5.2-5.5 compatibility.

```sh
make test        # everything, with the JIT enabled and disabled
make inventory   # regenerate docs/compat/matrix.md
make runnertest  # prove the runner itself (files that abort on purpose)
make compat      # test + inventory + docscheck + debtcheck + runnertest
```

## Layout

| path | purpose |
|------|---------|
| `harness.lua` | assertions and test registration (no dependencies) |
| `run.lua` | runner: discovery, both JIT modes, TAP-like output, one process per case file |
| `tools/runner-selftest.lua` | generates files that die (segfault, hung loop, `os.exit`) and checks the runner's report |
| `cases/regression/` | behaviour that must never change (Lua 5.1 contract) |
| `cases/52_*.lua`, `53_*`, `54_*`, `55_*` | one file per compatibility stage |
| `tools/inventory.lua` | probes the binary, writes the compatibility matrix (probe forms: file header) |
| `tools/refprobe/` | probes that must be a C program: compiled against a reference Lua and against this tree, the outputs are diffed (`resetthread.c`) |

## What happens when a case aborts

`run.lua` executes every case file in its own process (`--child`), so a file
that segfaults, calls `os.exit()` or loops forever costs one line, not the run:

```
not ok 5 - cases/02_crash.lua: the case file did not finish
  # the process died on signal 11
ok 7 - [on] cases/04_exit.lua:passes before the exit
```

The line names the file and the cause (signal, exit status, or `--timeout=N`,
default 60 s per file, enforced with `timeout(1)` when the system has it).
Everything the dying file reported before it died is kept. A build instrumented
with AddressSanitizer catches the fault itself and exits 1, so there the cause is
`the process died in AddressSanitizer: SEGV` with the report quoted below it.
Two consequences for whoever writes a case:

* a dying file loses the `[on]`/`[off]` label of its last execution — the
  process is gone, so the runner will not invent the mode;
* each file starts in a fresh VM, so a case must not depend on state left
  behind by another file. Nothing needs to today; do not start.

`make runnertest` is the proof that the report keeps this shape, and it runs
inside `make compat`.

The child is started with `arg[-1]`, the interpreter that ran `run.lua` — which
is wrong under an emulator, where that "binary" is the guest binary the host
cannot execute. A cross-architecture run sets `LUAJIT_TEST_INTERPRETER` to the
whole invocation:

```sh
LUAJIT_TEST_INTERPRETER="qemu-arm-static -L /usr/arm-linux-gnueabihf src/luajit" \
  qemu-arm-static -L /usr/arm-linux-gnueabihf src/luajit test/run.lua
```

Without it every file fails with `cannot run the case file: … did not start
(status 127); set LUAJIT_TEST_INTERPRETER …`, which names the cause instead of
looking like thirty broken cases. `multiarch.yml` passes it to the emulated jobs.

## Conventions

* A case file is plain Lua: `local H = require "harness"` then `H.test(name, fn)`.
* Every assertion runs twice: `jit.on()` and `jit.off()`.
* Behaviour that intentionally deviates from a newer Lua is pinned with a
  `BEHAVIOUR-PIN(<version>)` comment naming the deviation and the document that
  tracks it (`docs/compat/01-inventory.md`).
* Compatibility tests are named after the behaviour, not the implementation, so
  they keep working if the implementation is replaced.
* A case whose surface a build flag can remove declares the dependency instead of
  failing: `H.needs("rawlen")`, or `H.needs({"coroutine_close", "running_extra"})`
  when the body reads more than one surface, before the cases that need it;
  `H.needs()` clears. The feature names are a closed list — `FEATURE_FLAG` in
  `harness.lua`, one entry per `LUAJIT_DISABLE_*` flag — so a typo bails the run
  out instead of skipping silently. `run.lua` prints every skip with the flag
  that caused it, and `Makefile`/`ci.yml` pin the expected count per flag
  (44/32/34): a build that removes a group runs the rest of the suite and fails
  on anything that is not an expected skip (ADR-026).
* The opposite case — a build that **adds** a restriction — is handled by a
  probe instead of a feature request: `run.lua` compiles
  `for i = 1, 2 do i = 1 end` and exposes the answer as
  `H.features.for_readonly`, so a case can assert the rule the build actually
  ships. `cases/regression/10_for_assign.lua` uses it: the 5.1 assignment
  idioms live in source strings compiled at run time, and the case that runs
  them is skipped — with `LUAJIT_ENABLE_LUA55COMPAT` named in the reason — only
  when the build refuses them. That is the entire skip budget of the flag: 1
  case, 2 executions, pinned as `skipped: 2` in `ci.yml` (ADR-029).
* A case that needs an artifact of another build (a bytecode dump, for instance)
  carries it as hex inside the case file, not as a binary file in the tree:
  `cases/regression/08_bcdump.lua` is the example, and the header of that case
  says which commit produced each fixture.

## Differential validation against the reference

Behaviour that claims to match Lua 5.2–5.5 is measured against the reference
interpreter of that version, not against the manual alone. The reference is
built from the PUC-Rio mirror on GitHub (see
[`../docs/audit/7-evidence.md`](../docs/audit/7-evidence.md) for provenance):

```sh
git clone --depth 1 --branch v5.5.1 https://github.com/lua/lua /tmp/lua551
cd /tmp/lua551 && make all          # produces ./lua
```

The probes that produced the numbers in that document live in
`test/tools/refprobe/` (`scope.lua` for `global`, `table_create.lua` for
`table.create`, `for_readonly.lua` for the read-only control variable of a
`for`); they run unchanged under both binaries and the diff of the two outputs
is the evidence. `for_readonly.lua` has to be run against a fork **built with**
`LUAJIT_ENABLE_LUA55COMPAT`, because the rule is off by default: that is the
diff that proves the two implementations agree.

A case file that depends only on the harness can be loaded by both binaries:

```sh
/tmp/lua551/lua test/run.lua --filter=<name>     # reference
./src/luajit   test/run.lua --filter=<name>      # fork
```

Where the two disagree, the disagreement is the finding: it goes into the ADR
or the evidence log with the exact input, and the suite pins whichever side the
fork chose. A case whose *syntax* the reference rejects (the read-only control
variable of a `for`) cannot be loaded there at all, so the snippets that the
reference refuses are kept as strings compiled at run time — that is what makes
`cases/regression/10_for_assign.lua` runnable in all three builds: the fork by
default, the fork with `LUAJIT_ENABLE_LUA55COMPAT` and the reference itself.

## Useful invocations

```sh
src/luajit test/run.lua --filter=coroutine    # run a subset
src/luajit test/run.lua --list                # list test ids
src/luajit test/run.lua --jit-only -v         # verbose, JIT only
```
