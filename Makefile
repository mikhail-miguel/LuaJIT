##############################################################################
# LuaJIT top level Makefile for installation. Requires GNU Make.
#
# Please read doc/install.html before changing any variables!
#
# Suitable for POSIX platforms (Linux, *BSD, OSX etc.).
# Note: src/Makefile has many more configurable options.
#
# ##### This Makefile is NOT useful for Windows! #####
# For MSVC, please follow the instructions given in src/msvcbuild.bat.
# For MinGW and Cygwin, cd to src and run make with the Makefile there.
#
# Copyright (C) 2005-2026 Mike Pall. See Copyright Notice in luajit.h
##############################################################################

MAJVER=  2
MINVER=  1
ABIVER=  5.1

# LuaJIT uses rolling releases. The release version is based on the time of
# the latest git commit. The 'git' command must be available during the build.
RELVER= $(shell cat src/luajit_relver.txt 2>/dev/null || : )
# Note: setting it with := doesn't work, since it will change during the build.

MMVERSION= $(MAJVER).$(MINVER)
VERSION= $(MMVERSION).$(RELVER)

##############################################################################
#
# Change the installation path as needed. This automatically adjusts
# the paths in src/luaconf.h, too. Note: PREFIX must be an absolute path!
#
export PREFIX= /usr/local
export MULTILIB= lib
##############################################################################

DPREFIX= $(DESTDIR)$(PREFIX)
INSTALL_BIN=   $(DPREFIX)/bin
INSTALL_LIB=   $(DPREFIX)/$(MULTILIB)
INSTALL_SHARE_= $(PREFIX)/share
INSTALL_SHARE= $(DESTDIR)$(INSTALL_SHARE_)
INSTALL_DEFINC= $(DPREFIX)/include/luajit-$(MMVERSION)
INSTALL_INC=   $(INSTALL_DEFINC)

export INSTALL_LJLIBD= $(INSTALL_SHARE_)/luajit-$(MMVERSION)
INSTALL_JITLIB= $(DESTDIR)$(INSTALL_LJLIBD)/jit
INSTALL_LMODD= $(INSTALL_SHARE)/lua
INSTALL_LMOD= $(INSTALL_LMODD)/$(ABIVER)
INSTALL_CMODD= $(INSTALL_LIB)/lua
INSTALL_CMOD= $(INSTALL_CMODD)/$(ABIVER)
INSTALL_MAN= $(INSTALL_SHARE)/man/man1
INSTALL_PKGCONFIG= $(INSTALL_LIB)/pkgconfig

INSTALL_TNAME= luajit-$(VERSION)
INSTALL_TSYMNAME= luajit
INSTALL_ANAME= libluajit-$(ABIVER).a
INSTALL_SOSHORT1= libluajit-$(ABIVER).so
INSTALL_SOSHORT2= libluajit-$(ABIVER).so.$(MAJVER)
INSTALL_SONAME= libluajit-$(ABIVER).so.$(VERSION)
INSTALL_DYLIBSHORT1= libluajit-$(ABIVER).dylib
INSTALL_DYLIBSHORT2= libluajit-$(ABIVER).$(MAJVER).dylib
INSTALL_DYLIBNAME= libluajit-$(ABIVER).$(VERSION).dylib
INSTALL_PCNAME= luajit.pc

INSTALL_STATIC= $(INSTALL_LIB)/$(INSTALL_ANAME)
INSTALL_DYN= $(INSTALL_LIB)/$(INSTALL_SONAME)
INSTALL_SHORT1= $(INSTALL_LIB)/$(INSTALL_SOSHORT1)
INSTALL_SHORT2= $(INSTALL_LIB)/$(INSTALL_SOSHORT2)
INSTALL_T= $(INSTALL_BIN)/$(INSTALL_TNAME)
INSTALL_TSYM= $(INSTALL_BIN)/$(INSTALL_TSYMNAME)
INSTALL_PC= $(INSTALL_PKGCONFIG)/$(INSTALL_PCNAME)

INSTALL_DIRS= $(INSTALL_BIN) $(INSTALL_LIB) $(INSTALL_INC) $(INSTALL_MAN) \
  $(INSTALL_PKGCONFIG) $(INSTALL_JITLIB) $(INSTALL_LMOD) $(INSTALL_CMOD)
UNINSTALL_DIRS= $(INSTALL_JITLIB) $(DESTDIR)$(INSTALL_LJLIBD) $(INSTALL_INC) \
  $(INSTALL_LMOD) $(INSTALL_LMODD) $(INSTALL_CMOD) $(INSTALL_CMODD)

RM= rm -f
MKDIR= mkdir -p
RMDIR= rmdir 2>/dev/null
SYMLINK= ln -sf
INSTALL_X= install -m 0755
INSTALL_F= install -m 0644
UNINSTALL= $(RM)
LDCONFIG= ldconfig -n 2>/dev/null
SED_PC= sed -e "s|^prefix=.*|prefix=$(PREFIX)|" \
	    -e "s|^multilib=.*|multilib=$(MULTILIB)|" \
	    -e "s|^relver=.*|relver=$(RELVER)|"
ifneq ($(INSTALL_DEFINC),$(INSTALL_INC))
  SED_PC+= -e "s|^includedir=.*|includedir=$(INSTALL_INC)|"
endif

FILE_T= luajit
FILE_A= libluajit.a
FILE_SO= libluajit.so
FILE_MAN= luajit.1
FILE_PC= luajit.pc
FILES_INC= lua.h lualib.h lauxlib.h luaconf.h lua.hpp luajit.h
FILES_JITLIB= bc.lua bcsave.lua dump.lua p.lua v.lua zone.lua \
	      dis_x86.lua dis_x64.lua dis_arm.lua dis_arm64.lua \
	      dis_arm64be.lua dis_ppc.lua dis_mips.lua dis_mipsel.lua \
	      dis_mips64.lua dis_mips64el.lua \
	      dis_mips64r6.lua dis_mips64r6el.lua \
	      dis_riscv.lua dis_riscv64.lua \
	      dis_loongarch64.lua \
	      vmdef.lua

ifeq (,$(findstring Windows,$(OS)))
  HOST_SYS:= $(shell uname -s)
else
  HOST_SYS= Windows
endif
TARGET_SYS?= $(HOST_SYS)

ifneq (,$(filter $(TARGET_SYS),Darwin iOS))
  INSTALL_SONAME= $(INSTALL_DYLIBNAME)
  INSTALL_SOSHORT1= $(INSTALL_DYLIBSHORT1)
  INSTALL_SOSHORT2= $(INSTALL_DYLIBSHORT2)
  LDCONFIG= :
  SED_PC+= -e "s| -Wl,-E||"
endif

##############################################################################

INSTALL_DEP= src/luajit

default all $(INSTALL_DEP):
	@echo "==== Building LuaJIT $(MMVERSION) ===="
	$(MAKE) -C src
	@echo "==== Successfully built LuaJIT $(MMVERSION) ===="

install: $(INSTALL_DEP)
	@echo "==== Installing LuaJIT $(VERSION) to $(PREFIX) ===="
	$(MKDIR) $(INSTALL_DIRS)
	cd src && $(INSTALL_X) $(FILE_T) $(INSTALL_T)
	cd src && test -f $(FILE_A) && $(INSTALL_F) $(FILE_A) $(INSTALL_STATIC) || :
	$(RM) $(INSTALL_DYN) $(INSTALL_SHORT1) $(INSTALL_SHORT2)
	cd src && test -f $(FILE_SO) && \
	  $(INSTALL_X) $(FILE_SO) $(INSTALL_DYN) && \
	  ( $(LDCONFIG) $(INSTALL_LIB) || : ) && \
	  $(SYMLINK) $(INSTALL_SONAME) $(INSTALL_SHORT1) && \
	  $(SYMLINK) $(INSTALL_SONAME) $(INSTALL_SHORT2) || :
	cd etc && $(INSTALL_F) $(FILE_MAN) $(INSTALL_MAN)
	cd etc && $(SED_PC) $(FILE_PC) > $(FILE_PC).tmp && \
	  $(INSTALL_F) $(FILE_PC).tmp $(INSTALL_PC) && \
	  $(RM) $(FILE_PC).tmp
	cd src && $(INSTALL_F) $(FILES_INC) $(INSTALL_INC)
	cd src/jit && $(INSTALL_F) $(FILES_JITLIB) $(INSTALL_JITLIB)
	$(SYMLINK) $(INSTALL_TNAME) $(INSTALL_TSYM)
	@echo "==== Successfully installed LuaJIT $(VERSION) to $(PREFIX) ===="

uninstall:
	@echo "==== Uninstalling LuaJIT $(VERSION) from $(PREFIX) ===="
	$(UNINSTALL) $(INSTALL_TSYM) $(INSTALL_T) $(INSTALL_STATIC) $(INSTALL_DYN) $(INSTALL_SHORT1) $(INSTALL_SHORT2) $(INSTALL_MAN)/$(FILE_MAN) $(INSTALL_PC)
	for file in $(FILES_JITLIB); do \
	  $(UNINSTALL) $(INSTALL_JITLIB)/$$file; \
	  done
	for file in $(FILES_INC); do \
	  $(UNINSTALL) $(INSTALL_INC)/$$file; \
	  done
	$(LDCONFIG) $(INSTALL_LIB)
	$(RMDIR) $(UNINSTALL_DIRS) || :
	@echo "==== Successfully uninstalled LuaJIT $(VERSION) from $(PREFIX) ===="

##############################################################################

amalg:
	@echo "==== Building LuaJIT $(MMVERSION) (amalgamation) ===="
	$(MAKE) -C src amalg
	@echo "==== Successfully built LuaJIT $(MMVERSION) (amalgamation) ===="

##############################################################################
# Compatibility suite and tooling.

LUAJIT_TEST= src/luajit

test: $(INSTALL_DEP)
	@echo "==== Running the compatibility test suite ===="
	$(LUAJIT_TEST) test/run.lua

bench: $(INSTALL_DEP)
	$(LUAJIT_TEST) test/tools/bench.lua

inventory: $(INSTALL_DEP)
	$(LUAJIT_TEST) test/tools/inventory.lua

# The front page states the counts of the matrix and the degree of the latest
# release; both are outputs. tools/docs/readme.lua parses docs/compat/matrix.md
# three ways (section headers, status column, totals line) and refuses to
# render a README it cannot reconcile, so a stage that changes the matrix and
# forgets the README fails here instead of advertising a stale number.
docscheck: $(INSTALL_DEP)
	$(LUAJIT_TEST) tools/docs/readme.lua
	$(LUAJIT_TEST) tools/docs/releases.lua
	python3 -B tools/docs/divergence.py

# The debt catalogue counts itself: every open item must carry its stage-9
# triage line, and the number quoted in docs/compat/03-state.md must match the
# catalogue (tools/docs/debt.lua).
debtcheck: $(INSTALL_DEP)
	$(LUAJIT_TEST) tools/docs/debt.lua

# The runner is part of the gate (DEBT-026, ADR-041): every case file runs in
# its own process, so a file that aborts costs one line of output instead of the
# whole run. This generates a crash, a hung loop, an os.exit and a plain failing
# assertion in a temporary directory and checks that each is named in the report
# and that the run goes on to the healthy file after them.
runnertest: $(INSTALL_DEP)
	$(LUAJIT_TEST) test/tools/runner-selftest.lua

# The debugger extension, src/luajit-gdb.py (item 10 of the fork inventory):
# needs a tree built **with debug information** and a gdb that has Python
# (`make clean && make CCDEBUG=-g`, then `make gdbtest`). The target also runs
# the swap contraproof and, on a build without -g, the guard that refuses to
# load with a named message -- which is why the same target serves both builds
# and the `gdb` job of ci.yml calls it twice, once per build. Not in `compat`:
# that gate runs on every push, in a tree built without -g and on machines that
# may have no gdb.
GDB ?= gdb
gdbtest:
	sh test/tools/gdb/check.sh src/luajit "$(GDB)"

# The probes of the open upstream issues triaged in docs/compat/08-upstream-triage.md
# (test/tools/upstream/). Each probe prints `verdict: PASS|FAIL|SKIP` and only the
# ones for the architecture at hand do anything: on x86-64 the arm64 and arm/ppc
# probes skip. In `compat`, so the three fixes of stage 23 cannot regress; the
# arm64 and qemu jobs run it too, non-blocking, while the inherited defects they
# reproduce are still open.
upstream: $(INSTALL_DEP)
	sh test/tools/upstream/run.sh src/luajit

# As sondas cujo defeito já foi corrigido nesta árvore (`GATE`, em
# test/tools/upstream/run.sh): 1551, 1560, 1563 e 1564. Para elas uma reprovação
# é regressão de correção feita, não dívida herdada, então este alvo não leva
# `|| true` em lugar nenhum -- é o que o CI chama como gate. As demais (1562,
# 1565, 1567 onde o alvo não tem FFI, 1561 na 55) seguem no alvo `upstream`, que
# só publica.
upstream-gate: $(INSTALL_DEP)
	sh test/tools/upstream/run.sh --gate src/luajit

# The FFI calling convention, including the half that needs a C compiler and a
# struct by value (test/tools/ffi/). The suite case 19 covers the scalar half in
# every architecture it is built for; this probe is the ABI proof of a port and
# takes the same compiler as the build, so a cross build checks the target ABI.
ffiabi: $(INSTALL_DEP)
	sh test/tools/ffi/run.sh "$(CC)" src/luajit

# The RISC-V 64 VM assembled on the host: DynASM for the target plus a host
# buildvm that encodes for it (test/tools/riscv64/vmcheck.sh). Catches an
# instruction with no encoding, a macro arity mistake and a relative branch out
# of range without needing a cross compiler; what it does not catch is whether
# the code is right, and that only the suite under qemu-riscv64 says.
rv64vm: $(INSTALL_DEP)
	sh test/tools/riscv64/vmcheck.sh "$(CURDIR)/src/host/minilua" "$(CC)"

# The same for the s390x VM: no cross compiler on this machine either, and the
# target is interpreter-only, so what it proves is that all 108 handlers of
# vm_s390x.dasc assemble for the target and that buildvm emits lj_vm.S.
s390xvm: $(INSTALL_DEP)
	sh test/tools/s390x/vmcheck.sh "$(CURDIR)/src/host/minilua" "$(CC)"

# E o mesmo para a VM do LoongArch64. Aqui o alvo tem JIT, então além de provar
# que os handlers montam, é o único lugar em que o dasc é exercitado sem o
# cross compiler do container trixie: o erro de encoding aparece na máquina de
# trabalho, não no CI.
la64vm: $(INSTALL_DEP)
	sh test/tools/loongarch64/vmcheck.sh "$(CURDIR)/src/host/minilua" "$(CC)"

# A sonda de fumaca de um alvo (test/tools/smoke.lua): a menor sequencia que
# diz onde um binario recem-portado morre, com uma linha `step:` antes de cada
# etapa. Nasceu do LoongArch64, que morria entre o `arg` e o `require` do
# harness: sem isso, cada rodada de CI respondia uma pergunta.
smoke: $(INSTALL_DEP)
	$(LUAJIT_TEST) test/tools/smoke.lua

# A sonda do DEBT-068: o parse nao pode corromper o vstack quando ele cresce.
# O defeito so aparece com `LUAJIT_ENABLE_LUA55COMPAT` (a marcacao VSTACK_RO do
# `for` generico), mas a sonda roda em qualquer build: sem a flag ela mede que
# as 2000 cargas passam, com a flag mede que a correcao vale (antes dela, 388 de
# 2000 falhavam com "undefined label").
vstackro: $(INSTALL_DEP)
	$(LUAJIT_TEST) test/tools/parse/vstack_ro.lua

# A sonda mínima do DEBT-075: cada operação de `//` em cdata imprime um `check:`
# e descarrega o stdout, então o último impresso num alvo que morre diz qual
# operação derrubou o convidado. Cabe em qualquer alvo; nos de mips e mips64 é
# onde ela responde (o caso `53_cdata_idiv` da suíte morre com `signal 11` lá).
idivprobe: $(INSTALL_DEP)
	$(LUAJIT_TEST) test/tools/mips/idivprobe.lua

# A sonda do `<close>` (a outra frente do DEBT-075): um passo por linha, para o
# último impresso nomear o que morreu.
tbcprobe: $(INSTALL_DEP)
	$(LUAJIT_TEST) test/tools/mips/tbcprobe.lua

# DEBT-077: struct de dois dobros devolvida por valor (mips O32). Compila a
# metade C com o compilador cruzado e roda a metade Lua no mesmo convidado.
pairprobe: $(INSTALL_DEP)
	@tmp=$$(mktemp -d); 	trap 'rm -rf "$$tmp"' EXIT HUP INT TERM; 	$(CC) $(PAIRPROBE_CFLAGS) -O2 -shared -fPIC -o "$$tmp/pairprobe.so" test/tools/mips/pairprobe.c && 	$(LUAJIT_TEST) test/tools/mips/pairprobe.lua "$$tmp/pairprobe.so"

# DEBT-076: a cadeia de userdata pelo user value (`ud->uv`) e' marcada por
# recursao em gc_mark, um quadro de pilha C por elo. GCUV_CHAIN escolhe o
# tamanho da cadeia; acima do limite da pilha o processo morre por SIGSEGV.
gcuvprobe: $(INSTALL_DEP)
	$(LUAJIT_TEST) test/tools/gcuvprobe.lua

# DEBT-078: prova integral do __gc em tabelas (padrao; pulada quando
# LUAJIT_DISABLE_TABGC) e oraculo C de lua_close finalizando alcancaveis.
tabgcprobe: $(INSTALL_DEP)
	$(LUAJIT_TEST) test/run.lua test/tabgc/tabgc.lua
	$(CC) -I src -O2 -o tabgc-close test/tabgc/tabgc-close.c src/libluajit.a $(TABGC_ORACLE_LDFLAGS) -lm -ldl
	$(TABGC_ORACLE_TEST) ./tabgc-close
	$(CC) -I src -O2 -o tabgc-close-ud test/tabgc/tabgc-close-ud.c src/libluajit.a $(TABGC_ORACLE_LDFLAGS) -lm -ldl
	$(TABGC_ORACLE_TEST) ./tabgc-close-ud

copyprobe: $(INSTALL_DEP)
	@tmp=$$(mktemp -d); trap 'rm -rf "$$tmp"' EXIT HUP INT TERM; \
	$(CC) $(XCFLAGS) -I src -O2 -o "$$tmp/copy" test/tools/audit/api_copy.c src/libluajit.a -lm -ldl && \
	"$$tmp/copy"

rawlenprobe: $(INSTALL_DEP)
	@tmp=$$(mktemp -d); trap 'rm -rf "$$tmp"' EXIT HUP INT TERM; \
	$(CC) $(XCFLAGS) -I src -O2 -o "$$tmp/rawlen" test/tools/audit/api_rawlen.c src/libluajit.a -lm -ldl && \
	"$$tmp/rawlen"

integerprobe: $(INSTALL_DEP)
	@tmp=$$(mktemp -d); trap 'rm -rf "$$tmp"' EXIT HUP INT TERM; \
	$(CC) $(XCFLAGS) -I src -O2 -o "$$tmp/integer" test/tools/audit/api_integer.c src/libluajit.a -lm -ldl && \
	"$$tmp/integer"

api52probe: $(INSTALL_DEP)
	@tmp=$$(mktemp -d); trap 'rm -rf "$$tmp"' EXIT HUP INT TERM; \
	$(CC) $(XCFLAGS) -I src -O2 -o "$$tmp/api52" test/tools/audit/api_52extras.c src/libluajit.a -lm -ldl && \
	"$$tmp/api52"

aux52probe: $(INSTALL_DEP)
	@tmp=$$(mktemp -d); trap 'rm -rf "$$tmp"' EXIT HUP INT TERM; \
	$(CC) $(XCFLAGS) -I src -O2 -o "$$tmp/aux52" test/tools/audit/api_aux52.c src/libluajit.a -lm -ldl && \
	"$$tmp/aux52"

userdatauvprobe: $(INSTALL_DEP)
	@tmp=$$(mktemp -d); trap 'rm -rf "$$tmp"' EXIT HUP INT TERM; \
	$(CC) $(XCFLAGS) -I src -O2 -o "$$tmp/userdatauv" test/tools/audit/api_userdatauv.c src/libluajit.a -lm -ldl && \
	"$$tmp/userdatauv"

# DEBT-080: close every VM after accepted and rejected source. The default
# allocator can hide leaks from LSan, so the C oracle counts allocations.
gdeclprobe: $(INSTALL_DEP)
	@tmp=$$(mktemp -d); trap 'rm -rf "$$tmp"' EXIT HUP INT TERM; \
	$(CC) $(XCFLAGS) -I src -O2 -o "$$tmp/gdecl-close" test/tools/parse/gdecl_close.c src/libluajit.a $(GDECL_ORACLE_LDFLAGS) -lm -ldl && \
	"$$tmp/gdecl-close"

# A sonda do DEBT-069: `lj_num2int_check()` tem de recusar toda conversao que
# nao seja inteira exata, e o valor de falha tem de ser `0x8000000080000000` --
# `lj_num2int_cond()` testa a metade baixa dele contra `LJ_MAX_ASIZE`. Um alvo
# que devolva os 32 bits baixos zerados faz 1.5 virar o indice 0 dentro de
# `countint()`, e o rehash da tabela de constantes gira para sempre: foi assim
# que `local x = 1.5` travou o parser no loongarch64.
num2int: $(INSTALL_DEP)
	$(LUAJIT_TEST) test/tools/tab/num2int.lua

# C line coverage of the suite (DEBT-027). Rebuilds with --coverage, runs the
# suite, writes docs/audit/coverage.md and leaves a clean, uninstrumented tree.
# Not part of `compat`: the numbers move with the compiler, so it is a report,
# not a gate.
coverage:
	sh tools/docs/coverage.sh

# Debian package for a validated release. The version, the file layout and the
# self-check of the resulting archive live in tools/packaging/make-deb.sh; here
# only the tag is passed through (`make deb TAG=compat-5`), defaulting to the
# most recent compat-* tag.
deb: $(INSTALL_DEP)
	tools/packaging/make-deb.sh $(TAG)

# AddressSanitizer build plus the suite. The flags have to reach the files that
# are compiled for the target, not only the host tools: `XCFLAGS` builds
# buildvm, `TARGET_CFLAGS` builds the interpreter and the libraries. The
# sanitizer flags break the Makefile's unwind-table probe, so
# LUAJIT_UNWIND_EXTERNAL is forced by hand -- without it lj_err.c stops with
# "Broken build system" (docs/build.md section 5). The C parser oracle closes
# every state and enables leak detection. The script runner does not close
# its states, so leak detection stays off for that suite.
asan:
	$(MAKE) clean
	$(MAKE) TARGET_CFLAGS="-DLUAJIT_UNWIND_EXTERNAL -fsanitize=address -fno-omit-frame-pointer" \
		TARGET_LDFLAGS="-Wl,-E -fsanitize=address"
	ASAN_OPTIONS=detect_leaks=1 $(MAKE) gdeclprobe GDECL_ORACLE_LDFLAGS="-fsanitize=address"
	ASAN_OPTIONS=detect_leaks=0 $(LUAJIT_TEST) test/run.lua
	ASAN_OPTIONS=detect_leaks=0 $(MAKE) tabgcprobe TABGC_ORACLE_LDFLAGS="-fsanitize=address"

# Full gate: behaviour must be correct, the matrix must be up to date *and* the
# front page must still agree with it.
compat: test inventory docscheck debtcheck runnertest upstream ffiabi smoke vstackro num2int rv64vm s390xvm la64vm tabgcprobe gdeclprobe copyprobe rawlenprobe integerprobe api52probe aux52probe userdatauvprobe

clean:
	$(MAKE) -C src clean

.PHONY: all install amalg clean test inventory docscheck debtcheck runnertest gdbtest upstream upstream-gate ffiabi smoke vstackro idivprobe tbcprobe pairprobe gcuvprobe num2int rv64vm s390xvm la64vm tabgcprobe gdeclprobe copyprobe rawlenprobe integerprobe api52probe aux52probe userdatauvprobe coverage bench compat deb asan

##############################################################################
