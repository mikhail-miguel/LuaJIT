# LuaJIT 2.1 compat55-0.0.30: compatibilidade parcial com Lua 5.5

Trigésima release de compatibilidade deste fork, e a primeira que fecha a
**família do `<close>` no mips/mips64** e a **ABI de retorno de struct de dois
dobros no mips O32/FPXX**, dois defeitos que viviam atrás da barreira do
emulador e só foram isolados com traço `-singlestep`, desmontagem do GCC cruzado
e sonda mínima com bytes crus. Fecha também a cadeia de `user value` do coletor
e integra `__gc` em tabelas **atrás de flag desligada por padrão**, sem mudar o
comportamento padrão de nenhuma build de release.

* **Commit exato da base herdada do LuaJIT: `b82d612`** (branch `v2.1`,
  intocada). A diferença entre as duas é `git log b82d612..refs/tags/v2.1-compat55-0.0.30`.
* Esta página **não repete o próprio SHA**: o corpo da release nasce do arquivo
  do commit tagueado, e um número que só existe depois desse commit entraria
  como marcador (a armadilha da `0.0.24`, em
  [`../operations.md`](../operations.md) §4). O commit desta tag, o id do run e
  o estado das referências ficam no índice, [`README.md`](README.md)
  §"Estado da publicação", medidos com `git ls-remote` depois do run verde.
* Anexos: **quatro** — `luajit-2.1-compat55-0.0.30-linux-x86_64.tar.gz`,
  `luajit-2.1-compat55-0.0.30-src.tar.gz`,
  `luajit_2.1+compat55-0.0.30-1_amd64.deb` e `SHA256SUMS.txt`, com atestação de
  proveniência do GitHub (ADR-037). O workflow baixa os quatro de volta, roda
  `sha256sum -c`, recompila o tarball de fonte com a suíte e instala o `.deb`
  rodando a suíte.
* Referências antes desta release, medidas por `git ls-remote`:

  | ref | valor | avança nesta release? |
  |-----|-------|-----------------------|
  | `refs/heads/v2.1` | `b82d612` | **não**, e não deve |
  | `refs/heads/v2.1-compat55` | `1ef0c0d` | **não** — sessão de trabalho só escreve na própria branch (ADR-053) |
  | `refs/tags/v2.1-compat55` | `6a62ca0` (a `0.0.28`) | **não**: correções e flag opt-in não são degrau de compatibilidade, como na `0.0.26`, `0.0.27` e `0.0.29` |
  | `refs/tags/v2.1-compat55-0.0.29` | `dc64382` | não: tag de release não se move |

* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.
* Suíte: **421 casos, 842 execuções** (JIT ligado + desligado) no x86-64, em 49
  arquivos: **842 testes, 834 passam, 0 falham, 8 pulos**. Matriz **89
  verificações — 61 OK, 6 partial, 22 absent**, inalterada. Catálogo **77 itens —
  6 abertos, 71 fechados**, nenhum executável aberto: 1 bloqueado (DEBT-037, no
  ppc) e 5 de decisão (DEBT-033, DEBT-051, DEBT-064, DEBT-065, DEBT-066).

## O que muda comportamento

**1. `<close>` nos dois alvos mips (DEBT-075).** Com build `-g`, base PIE
descontada e `addr2line`/`nm`/`objdump` sobre o traço `-singlestep`, o defeito
foi nomeado em `src/vm_mips.dasc:4187` e `src/vm_mips64.dasc:4406`: `BC_TBC`
restaurava `BASE` a partir de `L->base` sem tê-lo gravado antes de chamar
`lj_state_tbcopen`, ao contrário dos outros oito backends. `L->base` obsoleto
40 bytes acima do frame fazia `BC_UGET` ler `uvptr=0x20206d61` e dar Bus error.
A correção (`sw`/`sd BASE, L->base`) levou mips de **804/794/2/8** e mips64 de
**805/794/3/8** a **842/834/0/8 nos dois**, com `54_tbc` e
`regression/11_close_jit` verdes; os 13 passos isolados do `tbcprobe` saem
`[1:0]`…`[13:0]` e o traço permanece no CI.

**2. Cadeia de `user value` sem pilha C crescente (DEBT-076).** `gc_mark()`
em `src/lj_gc.c:59` passou a iterar sobre `ud->uv` em vez de recursar um quadro
por elo. Antes: `GCUV_CHAIN=3000000 make gcuvprobe` morria com `exit 139` já em
300 000 elos; depois: `verdict: PASS 3000000`. O passo `gcuvprobe` do job
`ci.yml` passou a exigir `PASS` em 250 000 e 3 000 000 de elos.

**3. Struct de dois dobros devolvida por valor no mips (DEBT-077).** A sonda
mínima `make pairprobe` (`test/tools/mips/pairprobe.{c,lua}`), com o oráculo C
compilado pelo mesmo GCC cruzado e captura inline asm de GPR/FPR/pilha, mediu
antes da correção `p.x = 0`, `p.y = 1.0869923417994547e-311`,
`bytes: 0000000000000000000002003fffef38`, `ffi.abi: fpu=true softfp=false`.
A desmontagem `-S` provou que o descompasso **não** era soft-float vs hard-float
(ambos são hard-float, `__mips_hard_float 1`), mas o32/FPXX (`__mips_fpr 0`)
com ponteiro oculto de retorno em `$a0`: o slot de FPR `nfpr` corresponde ao
par de GPR `2*nfpr` (`$f12` ↔ `$a0/$a1`, `$f14` ↔ `$a2/$a3`), e quando o
ponteiro ou um inteiro ocupa um desses GPRs os `double` seguintes vão em
GPRs/pilha. `CCALL_HANDLE_REGARG` em `src/lj_ccall.c:488` agora exige
`ngpr == 2*nfpr` para usar a via de FPR. Depois: `verdict: PASS`,
`bytes: 3ff8000000000000c002000000000000`; `make ffiabi`, `make pairprobe` e a
suíte viraram gate nos dois alvos mips (antes só mips64 era gate).

## O que entra sem mudar comportamento

* **`__gc` em tabelas atrás de `LUAJIT_ENABLE_TABGC`, desligada por padrão
  (DEBT-078, [ADR-061](../compat/04-decisions.md)).** Trasladação adaptada do
  patch de orientação escrito para `b82d612` do LuaJIT original — **não**
  aplicado mecanicamente: vetor lateral único em alocação única (registro fraco
  à frente, pilha forte pendente no fim), bit `LJ_GC_TABREG = 0x80`, registro
  antes da gravação da metatabela, convergência de chaves fracas, separação na
  fase atômica, drenagem em ordem inversa no `GCSfinalize` e no `lua_close`, e
  `IRCALL_lj_gc_checkfin` no recorder de `setmetatable`. O pin de 5.1
  (`__gc` só para userdata/cdata) segue intacto no build padrão.
* **As quatro lacunas do patch de orientação fechadas por medição:**
  ordem global medida em `test/tabgc/tabgc-close-ud.c`
  (`0:ud-B 1:ud-A 2:tab-C 3:tab-B 4:tab-A`: userdata primeiro, tabelas em ordem
  inversa); `make tabgcprobe` passa no caso Lua (ordem inversa, `__gc` tardio,
  fraqueza, ressurreição sem segunda finalização, erro sem corromper, laço
  quente 100/100, `TNEW` sem stores, metatabela dinâmica e passos incrementais)
  e nos dois oráculos C (`PASS lua_close 1000` e a ordem global);
  AddressSanitizer estendido aos oráculos C; segunda arquitetura (arm64 nativo)
  no `multiarch.yml` com a flag ligada; custo do recorder sem `__gc` medido em
  2 000 000 iterações (0,001 s desligado contra 0,044–0,057 s ligado,
  ~22–28 ns/iter, custo aceite da chamada incondicional que mantém o caso de
  metatabela dinâmica correto). Job `flags` de `ci.yml` com
  `LUAJIT_ENABLE_TABGC` e `make tabgcprobe` no gate.
* **Gates e documentação:** `03-state.md`, catálogo (`debtcheck`), ADR-061,
  `docs/releases/README.md`. Os sete `.dasc` continuam montados no CI; x64 e
  x86 ganharam o teste de `nomm`/`MM_gc` em `setmetatable`, os outros cinco
  caem no fallback C somente quando a flag está ligada.

## O que fica declarado em aberto

* **DEBT-033** segue de decisão do dono: `__gc` em tabelas existe atrás de flag,
  mas ligá-lo por padrão é mudança de semântica e não foi autorizado.
* **ppc sem terminar a suíte** (DEBT-037, bloqueado no emulador) e os quatro
  itens de decisão que restam (DEBT-051, DEBT-064, DEBT-065, DEBT-066).
* **Windows x64** continua sem runner no CI.
