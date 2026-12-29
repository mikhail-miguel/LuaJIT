# LuaJIT 2.1 compat55-0.0.24: compatibilidade parcial com Lua 5.5

Vigésima quarta release de compatibilidade deste fork, e a primeira que
acrescenta **uma arquitetura**: o **RISC-V 64** (RV64GC, LP64D, GC64) passa a
rodar a suíte inteira e a ABI do FFI sob `qemu-riscv64` no CI, como job
bloqueante. O porte entra pelo item 12a da fila do inventário de forks, do jeito
que a fila mandou: **só os commits do porte**, com autoria preservada — e o que
o porte não sabia deste fork foi escrito aqui, com o defeito nomeado em cada
commit (ADR-054, `docs/compat/09-riscv64-port.md`).

* Tag da release: **`v2.1-compat55-0.0.24`** → commit **`4b8c9d6`** (o commit da
  release; os commits de documento que vierem depois não a movem — a tag foi
  medida com `git ls-remote` depois de publicada).
* **Commit exato da base herdada do LuaJIT: `b82d612`** (branch `v2.1`,
  intocada). A diferença entre as duas é `git log b82d612..refs/tags/v2.1-compat55`.
* Referências no fechamento, medidas com `git ls-remote` (ADR-053):

  | ref | valor | avançou nesta sessão? |
  |-----|-------|-----------------------|
  | `refs/tags/v2.1-compat55` | `71b99d8` → commit `4b8c9d6` | **sim** (`--force-with-lease`, a cada release) |
  | `refs/tags/v2.1-compat55-0.0.24` | `59e4b92` → commit `4b8c9d6` | criada nesta release, imóvel depois |
  | `refs/heads/v2.1-compat55` | `1ef0c0d` | **não** — sessão de trabalho só escreve na própria branch |
  | `refs/heads/v2.1` | `b82d612` | não, e não deve |

  O nome `v2.1-compat55` existe como **tag** e como **branch**, e as duas não
  andam juntas: a referência publicada é a **tag**, a branch é histórico. Sempre
  que esta página citar `v2.1-compat55` sem qualificar, leia a tag.
* Binário: `luajit-2.1-compat55-0.0.24-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.24-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.24-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.24-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **402 casos, 804 execuções** (JIT ligado + desligado), verdes nos dois
  modos e em **quatro** alvos: x86-64 nativo, arm64 nativo, arm 32 bits e
  RISC-V 64 sob qemu. O convidado do RISC-V 64 conta as **mesmas 804** do
  x86-64. Matriz **89 verificações — 61 OK, 6 partial, 22 absent**, inalterada.
  Catálogo **63 itens — 9 abertos, 54 fechados**, nenhum P1 aberto.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.
  O formato do bytecode não é tocado — a arquitetura nova é mais um back-end
  para o mesmo bytecode, não um bytecode novo.

## O que muda comportamento

Nada muda no x86-64. O que muda é **onde** o mesmo comportamento existe: as
arquiteturas que rodam a suíte passam de três para quatro. Para o alvo novo, as
cinco correções abaixo são o que separa "compila" de "roda" — todas com o
sintoma medido no convidado, nenhuma delas visível fora do RISC-V 64:

**1. `BC_IDIV*` e `BC_TBC` no VM importado.** O VM do porte cobria **104 dos
108** opcodes desta árvore e o `buildvm -m vmdef` recusava o alvo com "undefined
opcode" — o build nem saía. Faltavam a divisão inteira da 5.5 (`//`) e a
barreira de tabela do `<close>`.

**2. `1/math.floor(-0.0)` divergindo entre frio e quente (`regression/13`).** A
macro `LJ_FPRND_NARROW` listava só o arm64, e a `math_round` do RISC-V devolve
**número**, não inteiro: o traço estreitava onde o interpretador não estreita.
É o mesmo defeito que o DEBT-054 fechou no arm64; a regra do arquivo passou a
ser explícita — arquitetura nova lê a sua macro `math_round` antes de escolher o
lado.

**3. `ipairs` com `__index` parando no primeiro elemento e `<close>` só rodando
no caminho de erro.** O porte é anterior às mudanças de compatibilidade desta
árvore: usava `LJ_52` onde aqui se usa `LJ_52META` (são flags diferentes),
faltava a checagem de metatabela do `ipairs_aux` e o `BC_UCLO` chamava
`lj_func_closeuv` em vez de `lj_state_close` com `L->ntbc`.

**4. `DASM error 150005e3`.** Um `bnez` para o `->fff_fallback` estava fora do
alcance de um branch tipo B (±4 KB) no `ipairs_aux`; virou `beqz` + `j`, como o
resto do arquivo alcança alvos distantes.

**5. SIGSEGV no `<close>` de valor não-closável.** `local x <close> =
setmetatable({}, {})` levantava "variable '(<lixo>' got a non-closable value" e
matava o processo: o índice do nome no `BC_TBC` saía dos bits 13–20 em vez do
campo C (bits 16–23, que o `decode_RC8a` só desloca por 13 porque depois escala
por 8). O lixo caía num índice válido da tabela de constantes na maioria dos
casos, e por isso os testes anteriores passavam.

## O que entra sem mudar comportamento

* `src/vm_riscv64.dasc`, `src/lj_asm_riscv64.h`, `src/lj_emit_riscv.h`,
  `src/lj_target_riscv.h`, `dynasm/dasm_riscv*.lua` e
  `src/jit/dis_riscv{,64}.lua` — o porte, com a autoria de `gns
  <wangbingzhen.riscv@isrc.iscas.ac.cn>` preservada nos 21 commits importados
  (MIT, o mesmo `COPYRIGHT` da base). O 22º commit da série, o README da
  origem, **não** entra: o README desta árvore é a porta de entrada dela.
* **`make rv64vm`** (dentro do `make compat`) — monta a VM do alvo **sem cross
  compiler**: DynASM com as flags do alvo mais um `buildvm` de host que codifica
  para ele. Sai `lj_vm.S` com 3 959 linhas e `vmdef.lua` com 174, e falha se um
  opcode não fechar. É o que teria pegado o `DASM error` e o "undefined opcode"
  antes de gastar um run de CI.
* **`make ffiabi`** — a ABI do FFI em **16 verificações** (struct por valor de
  8 e 32 bytes e misto, retorno por valor, varargs mistos, `__call`, callback,
  struct grande por referência, `long double`, `int64`/`uint64` na fronteira),
  com a biblioteca C compilada na hora. Entra no gate do `qemu (riscv64)`.
* `test/cases/regression/19_ffi_call_abi.lua` — o mesmo contrato pelo caminho
  Lua, 9 verificações.
* `test/tools/riscv64/vmcheck.sh` e `test/tools/diag/riscv64.lua` + o workflow
  `diag.yml` — bancada, não gate: sem runner de RISC-V, a leitura do convidado
  vem por anotação. Foi ela que isolou os cinco defeitos, um por um.
* O job `qemu (riscv64)` do `multiarch.yml` passa a publicar o **resumo da
  suíte** como anotação, verde ou vermelho: é o número que estas notas citam, e
  o log mora num host que este ambiente não alcança.
* `docs/compat/09-riscv64-port.md`, ADR-054 e o **DEBT-064** (o back-end
  importado não acompanha o upstream sozinho: 9 VMs para conferir em vez de 8).

## O que fica declarado em aberto

* **Nível do alvo novo: "compila e roda a suíte inteira sob emulador".** Não é
  "suportado": não há hardware RISC-V nosso, não há runner hospedado da
  arquitetura e nenhum número de desempenho foi medido — `make bench` sob
  emulador não é número de máquina.
* O README da origem declara qualidade "beta" e "FFI struct passing partially
  broken". A segunda **não reproduz** nas 16 verificações do `make ffiabi`; o
  que se afirma é exatamente isso — o que a sonda cobre passa, o que ela não
  cobre não é afirmado.
* Duas esquisitices de plataforma do porte ficam declaradas e isoladas em
  `#if LJ_TARGET_RISCV64`: `mremap()` não-móvel (`lj_alloc.c`) e a sincronização
  de icache por caminho Linux próprio (`lj_mcode.c`).
* **DEBT-064** (P3, decisão do dono): o back-end importado não acompanha o
  upstream da origem sozinho, e toda mudança de bytecode passa a ter **nove**
  VMs para conferir.
* O `ppc` continua **construindo e não executando**: o convidado morre dentro do
  emulador antes do interpretador começar (DEBT-037/MIK-86). O 12b (s390x), que
  é o próximo da fila, tem esse risco declarado na estimativa: é o único porte
  big-endian, e a única testemunha BE do repositório é justamente o ppc.
* DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado com a próxima mudança de
  bytecode. Esta release não mexe no bytecode.
* `LUA54-ISTAILCALL` segue ABSENT (ADR-039); os 6 PARTIAL não mudaram.
