# Arquitetura do sistema e do código-fonte

Este documento descreve **o que existe** na árvore e como as partes se ligam.
Regras de comportamento ficam em [`semantics.md`](semantics.md); contratos e
invariantes em [`interfaces.md`](interfaces.md). Linhas citadas: commit
`e50b019`, a menos de indicação em contrário.

## 1. Mapa de diretórios

| caminho | responsabilidade |
|---------|------------------|
| `src/` | o interpretador: VM, compilador de bytecode, gravador de traços, GC, bibliotecas e API C (73 arquivos `.c`, ~43 500 linhas) |
| `src/vm_*.dasc` | o interpretador escrito em DynASM, um arquivo por arquitetura (`x86`, `x64`, `arm`, `arm64`, `mips`, `mips64`, `ppc`, `riscv64`); geram `src/lj_vm.S` |
| `src/lj_*.c` | núcleo: `lj_obj.h` (modelo de valor), `lj_gc.c` (coletor), `lj_parse.c` (parser e geração de bytecode), `lj_record.c` + `lj_ffrecord.c` (gravador de traços), `lj_asm.c` (alocação de registradores e emissão de máquina), `lj_meta.c` (metamétodos), `lj_state.c` (pilha, frames, threads) |
| `src/lib_*.c` | bibliotecas padrão: `base`, `string`, `table`, `math`, `bit`, `io`, `os`, `package`, `debug`, `jit`, `ffi`, `buffer`, mais as portadas pelo fork (`utf8`, `strpack`) |
| `src/host/` | ferramentas que rodam no host durante o build: `buildvm` (gera `lj_vm.S`, `lj_bcdef.h`, `lj_ffdef.h`, `lj_libdef.h`, `lj_recdef.h`, `lj_folddef.h`) e `minilua` |
| `dynasm/` | `dynasm.lua`, o pré-processador de assembly usado pelos `.dasc` |
| `src/jit/*.lua` | módulos Lua instalados com o binário: `bc`, `bcsave`, `dump`, `p`, `v`, `zone`, `vmdef` e os desmontadores `dis_*.lua` |
| `test/` | suíte de compatibilidade e regressão (ver §7) |
| `tools/packaging/` | `make-deb.sh`, o único lugar que conhece o layout do pacote Debian |
| `doc/` | manuais HTML do upstream (linguagem, FFI, API C, extensões) |
| `etc/` | `luajit.1` (man page) e `luajit.pc` (pkg-config) |
| `.github/workflows/` | `multiarch.yml` (por push: arm64 nativo + arm/ppc/riscv64 sob qemu) e `release.yml` (por tag `compat-*`: empacota, anexa e verifica) |
| `docs/` | este diretório |

## 2. Fluxo de execução

```
fonte .lua
  │  lj_lex.c        tokens (inclui TK_idiv = "//", ADR-016)
  │  lj_parse.c      AST implícita → bytecode BCINS por função (GCproto)
  ▼
chunk (GCproto) ──► lj_bcread.c (para string.dump/load, BCDUMP_VERSION)
  │
  │  lj_dispatch.c   escolhe interpretador ou máquina compilada por traço
  ▼
interpretador (lj_vm.S, gerado de vm_<arch>.dasc)
  │  laço quente: contador de execuções → hotcount → hotcall
  ▼
gravador: lj_record.c (bytecode → IR), lj_ffrecord.c (fast functions),
         lj_crecord.c (FFI), lj_snap.c (snapshots para saída de traço)
  ▼
lj_asm.c (alocação de registradores, seleção de instruções por arquitetura)
  ▼
máquina compilada por traço (mcode, GCtrace) + tabela de traços por proto
```

Pontos de entrada e de retorno entre interpretador e código compilado são
`lj_vm_call`, `lj_vm_pcall`, `lj_vm_resume` e a pilha de frames C
(`cframe`/`LJ_FR2`); qualquer coisa que atravesse essa fronteira não pode dar
`yield` (é a razão de DEBT-006).

### Coletor de lixo

`lj_gc.c` é incremental, com duas gerações internas e passos controlados por
`lj_dispatch.c`. Só `GCudata` (userdata/cdata) passa por finalização (`__gc`);
tabelas não (ADR-010, DEBT-033). Strings são internadas em `lj_str.c`; a
verificação de ponto negro, o *write barrier* e os `GCRef` de 32 bits (ou 64 com
`LJ_GC64`) estão em `lj_obj.h`/`lj_gc.c`.

### Bibliotecas e o fork

As bibliotecas são registradas por `LJLIB_*` em `lib_*.c` e o `buildvm` gera
`lj_libdef.h`/`lj_ffdef.h` a partir dessas macros (`src/host/buildvm_lib.c`).
O fork acrescentou superfície condicional (`LJ_52LIB`, `LJ_52META`, `LJ_54LIB`,
`src/lj_arch.h:750-777`). O gerador não compara mais o texto de cada `#if`
contra uma macro específica: ele consulta **uma tabela** (`libdef_macros[]` em
`src/host/buildvm_lib.c`), e um nome no namespace das flags do fork que não
esteja nela **falha o build** com mensagem clara, em vez de gerar um `libdef`
que discorda do que o compilador C manteve (DEBT-017, ADR-040). Macros de outra
natureza (`LJ_HAS*`, `LJ_TARGET_*`, expressões) continuam não avaliadas aqui,
como antes.

## 3. Modelos de dados centrais

| estrutura | onde | o que é |
|-----------|------|---------|
| `TValue` | `src/lj_obj.h` | valor de 8/16 bytes: tag + payload; inteiros de 32 bits existem só em alvos `LJ_DUALNUM` |
| `GCobj`/`GCstr`/`GCtab`/`GCfunc`/`GCproto` | `src/lj_obj.h` | objetos gerenciados; `GCtab` tem parte array, hash e metatabela |
| `lua_State` | `src/lj_obj.h:700-720` | pilha de valores, frames, `env`, e — desde a etapa 6 — `tbcvec`/`ntbc`/`sizetbc` (offsets de variáveis `<close>` pendentes) |
| `global_State` | `src/lj_obj.h` | estado compartilhado: tabela de strings, metatabelas, `GCRef` para os registros, PRNG |
| `BCIns` | `src/lj_bc.h` | instrução de 32 bits; formato A/B/C/D descrito em `doc/` e em `lj_bc.h` |
| `IRIns`/`GCtrace` | `src/lj_ir.h`, `src/lj_jit.h` | representação intermediária do gravador e traço compilado |
| `CType`/`GCcdata` | `src/lj_ctype.h`, `src/lj_cdata.h` | modelo de tipos e valores do FFI |

## 4. Fluxo de dados da compatibilidade

O fork inteiro é uma camada **aditiva**: nada do comportamento 5.1 é removido
(princípio 1 de [`compat/README.md`](compat/README.md)). Concretamente:

```
programa Lua 5.2/5.3/5.4/5.5
  │  parser: // (etapa 4), <const>/<close> (etapa 6), sem mudanças para 5.2/5.3 fora dessas
  │  biblioteca: rawlen/table.pack/utf8/string.pack/math.random/warn/coroutine.close...
  ▼
bibliotecas do fork (lib_math.c, lib_strpack.c, lib_utf8.c, lib_base.c, lib_debug.c)
  │  invariante transversal: ler número com tvisnumber(), nunca só tvisnum() (ADR-021)
  ▼
VM (novos opcodes BC_IDIV*, BC_TBC; BC_UCLO passa a fechar TBC)
```

## 5. Fronteiras que o projeto trata como contrato

1. **Pilha e frames**: `L->base`/`L->top`/`L->cframe`; o interpretador não mantém
   `L->top` corrente (só o código C o atualiza). Chamar `lj_state_tbcopen` sem
   gravar `BASE` em `L->base` **antes** é o defeito que a etapa 6b corrigiu nas
   três arquiteturas novas.
2. **Registro de fast functions**: `FF_NUM_ASMFUNC`, `lj_ffdef.h`, `LJLIB_ASM`
   vs `LJLIB_CF`; trocar de um para o outro exige acompanhar `lj_dispatch.h`.
3. **Gravador**: cada opcode tratado precisa manter `J->base`/`J->pc` e emitir
   *snapshot* onde há saída de traço (ver `lj_record.c:2785-2790` para os que o
   fork declara NYI).
4. **Bytecode**: números de opcode e `BCDUMP_VERSION` (DEBT-001).

## 6. O que é assembly gerado

`src/lj_vm.S` **não** é versionado: é gerado pelo `buildvm` a partir de
`vm_<arch>.dasc` no build (`.gitignore` cobre `src/lj_vm.S` e `src/lj_*def.h`).
Consequência prática: um handler que ninguém montou é um handler que ninguém
compilou — foi exatamente o defeito da etapa 4 (MIK-82: `arm`, `arm64` e `ppc`
não geravam assembly).

## 7. A suíte de testes

| caminho | o que faz |
|---------|-----------|
| `test/harness.lua` | asserções (`H.test`, `H.eq`, `H.err`, …) sem dependências |
| `test/run.lua` | descobre `test/cases/**.lua` e roda **um processo por arquivo**; cada arquivo roda duas vezes (JIT ligado e desligado), saída TAP-like, e arquivo que aborta vira uma linha que o nomeia em vez de levar a execução (DEBT-026, ADR-041) |
| `test/cases/regression/` | comportamento que nunca pode mudar (contrato 5.1); `08_bcdump.lua` guarda os dumps de antes do bump de `BCDUMP_VERSION` em hex |
| `test/cases/{52,53,54}_*.lua` | um arquivo por etapa de compatibilidade |
| `test/tools/inventory.lua` | sonda o binário em 87 pontos e **gera** `docs/compat/matrix.md` e `baseline.txt` |
| `test/tools/runner-selftest.lua` | prova o runner: gera arquivos que morrem (segfault, laço, `os.exit`) e confere o relatório (`make runnertest`) |
| `test/tools/bench.lua` | micro-benchmarks (`make bench`), números em `docs/compat/03-state.md` |
| `test/tools/upstream/` | sonda de cada issue aberta do upstream triada (uma linha `verdict:` por issue, `make upstream`), com os reprodutores adaptados e a origem declarada |
| `test/tools/riscv64/vmcheck.sh` | monta a VM do alvo RISC-V 64 **sem cross compiler** (DynASM do alvo + `buildvm` de host): 3959 linhas de `lj_vm.S`, 174 de `vmdef.lua`; alvo `make rv64vm`, dentro do `make compat` |
| `test/tools/diag/riscv64.lua` | bancada do convidado sem runner: roda um script sob qemu e publica a saída numa anotação (`diag.yml`, não é gate). Foi o que separou, um por um, os cinco defeitos do porte |
| `test/tools/ffi/` | a sonda da ABI do FFI: biblioteca C compilada na hora e 16 verificações (`make ffiabi`, no gate do `qemu (riscv64)`) |
| `test/tools/gdb/` | prova da extensão de gdb `src/luajit-gdb.py`: programa determinístico, roteiro `--batch`, normalizador, régua de 71 linhas e contraprova (`make gdbtest`, job `gdb`) |
| `test/README.md` | visão da suíte para quem só mexe em teste |

Números de referência: 402 casos, 804 execuções, 45 arquivos de caso. A matriz
tem 89 verificações com identificador único (DEBT-021 corrigiu quatro
identificadores duplicados que a inflavam para 91).
