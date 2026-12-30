# LuaJIT 2.1 compat55-0.0.31: compatibilidade parcial com Lua 5.5

Trigésima primeira release de compatibilidade deste fork. Fecha a **decisão do
dono DEBT-033**: `__gc` em tabelas passa a estar **ligado por padrão** em toda
build, mantendo `LUAJIT_DISABLE_TABGC` para quem precisar da semântica de 5.1
(somente userdata e cdata). É a primeira mudança de semântica padrão de coletor
desde o início do fork e o primeiro degrau novo da matriz de compatibilidade
Lua 5.2 desde a `0.0.28`.

* **Commit exato da base herdada do LuaJIT: `b82d612`** (branch `v2.1`,
  intocada). A diferença entre as duas é `git log b82d612..refs/tags/v2.1-compat55-0.0.31`.
* Esta página **não repete o próprio SHA**: o corpo da release nasce do arquivo
  do commit tagueado, e um número que só existe depois desse commit entraria
  como marcador (a armadilha da `0.0.24`, em
  [`../operations.md`](../operations.md) §4). O commit desta tag, o id do run e
  o estado medido das referências ficam no índice, [`README.md`](README.md)
  §"Estado da publicação", conferidos com `git ls-remote` depois do run verde.
* Anexos: **quatro** — `luajit-2.1-compat55-0.0.31-linux-x86_64.tar.gz`,
  `luajit-2.1-compat55-0.0.31-src.tar.gz`,
  `luajit_2.1+compat55-0.0.31-1_amd64.deb` e `SHA256SUMS.txt`, com atestação de
  proveniência do GitHub (ADR-037). O workflow baixa os quatro de volta, roda
  `sha256sum -c`, recompila o tarball de fonte com a suíte e instala o `.deb`
  rodando a suíte.
* **Referências antes desta release, medidas por `git ls-remote`:

  | ref | valor | avança nesta release? |
  |-----|-------|-----------------------|
  | `refs/heads/v2.1` | `b82d612` | **não**, e não deve |
  | `refs/heads/v2.1-compat55` | `1ef0c0d` | **sim**: autorizada a subir até o commit final desta rodada; é a branch padrão do repositório (`git ls-remote --symref origin HEAD`) |
  | `refs/tags/v2.1-compat55` | `6a62ca0` (a `0.0.28`) | **sim, depois do run verde** com `--force-with-lease`: `LUA52-GC-TABLE` saiu de `ABSENT` para `OK` (61 → 62 OK), degrau de compatibilidade, mesmo precedente das `0.0.24`, `0.0.25` e `0.0.28` |
  | `refs/tags/v2.1-compat55-0.0.30` | `e7fb993` | não: tag de release não se move |

* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.
* Suíte: **422 casos, 844 execuções** (JIT ligado + desligado) no x86-64, em 50
  arquivos: **844 testes, 834 passam, 0 falham, 10 pulos** (2 do pin de 5.1 e
  8 de alvos ausentes neste host). Matriz **89 verificações — 62 OK, 6 partial,
  21 absent** (`LUA52-GC-TABLE` ABSENT → OK). Catálogo **77 itens — 5 abertos,
  72 fechados**, nenhum executável aberto: 1 bloqueado (DEBT-037, no ppc) e 4
  de decisão (DEBT-051, DEBT-064, DEBT-065, DEBT-066).

## O que muda comportamento

**`__gc` em tabelas ligado por padrão (DEBT-033, [ADR-061](../compat/04-decisions.md),
mecanismo entregue pelo DEBT-078 na `0.0.30`).** `LJ_TABGC` em
`src/lj_arch.h` passa de `#ifdef LUAJIT_ENABLE_TABGC` para `#if
defined(LUAJIT_DISABLE_TABGC) ... 0 ... #else ... 1`: `setmetatable({},
{__gc = ...})` agenda finalização em toda build, com registro fraco em alocação
única, bit `LJ_GC_TABREG = 0x80`, convergência de chaves fracas, drenagem em
ordem inversa no `GCSfinalize` e no `lua_close`, e `IRCALL_lj_gc_checkfin` no
recorder de `setmetatable`. Quem quiser o comportamento anterior compila com
`XCFLAGS=-DLUAJIT_DISABLE_TABGC`; `LUAJIT_ENABLE_TABGC` continua aceito como
sinônimo explícito de ligação. O pin de 5.1
(`test/cases/regression/02_metamethods.lua`) passa a ser pulado no build padrão
com motivo nomeado e continua ativo no build `LUAJIT_DISABLE_TABGC`.

**Custo medido, declarado sem esconder.** O `IRCALL_lj_gc_checkfin` é emitido
sem guarda de `nomm` no recorder porque a metatabela pode ganhar `__gc` a meio
de um laço tracejado (prova: 50 de 100 finalizações nesse caso). Em
2 000 000 de `setmetatable({}, mt)` com `mt` sem `__gc`, o build padrão mediu
**0,056 s / 0,057 s (28–29 ns/iter)** contra **0,001 s × 2** com
`LUAJIT_DISABLE_TABGC`. Esse é o custo aceite por traced `setmetatable` mesmo
quando nenhuma metatabela tem `__gc`; a alternativa com guarda de `nomm` foi
descartada porque registra só 2 de 100 finalizações no laço quente e quebra o
caso dinâmico.

## Provas do comportamento ligado

* **Suíte completa e gates:** `make -s compat` no build padrão (844/834/0/10),
  `make tabgcprobe` no gate de `compat` (2/2), job `flags` com
  `LUAJIT_DISABLE_TABGC` (844/834/0/10, os 2 pulos nomeando a flag removida),
  job `asan` (`make asan`, incluindo os dois oráculos C instrumentados).
* **Caso novo na suíte:** `test/cases/regression/23_tabgc_default.lua` verifica
  em toda arquitetura da suíte a ordem inversa e o laço quente com trace
  compilado — o `__gc` em tabelas deixa de ser exercitado só no probe de
  x86-64/arm64.
* **Laço quente, ordem global e `lua_close`:** `make tabgcprobe` passa no caso
  Lua (ordem inversa com ciclos `312`, `__gc` tardio, tabelas fracas,
  ressurreição sem segunda finalização, erro sem corromper, laço quente
  100/100, `TNEW` sem stores, metatabela dinâmica e 10 000 passos incrementais)
  e nos dois oráculos C: `PASS lua_close 1000` e
  `0:ud-B 1:ud-A 2:tab-C 3:tab-B 4:tab-A` (userdata primeiro, tabelas depois
  em ordem inversa).
* **AddressSanitizer:** `make asan` 844/834/0/10, com `tabgcprobe` 2/2 sob
  `-fsanitize=address` nos oráculos C também.
* **Matriz multiarch:** `ci.yml` (x86-64, `flags`, `asan`, `gdb`) e
  `multiarch.yml` (arm64 nativo, qemu, LoongArch64) rodam com o comportamento
  ligado; o passo de arm64 do DEBT-078 passa a usar o build padrão sem flag.

## Correções de backend desta tag

Ligar `LJ_TABGC` por padrão mudou o tamanho de `GCState`/`global_State` e expôs
dois defeitos que só aparecem nos alvos de 32 bits — a suíte de x86-64, que era
o único alvo executado, nunca os executa:

* **x86 de 32 bits — SIGSEGV no fallback C de `setmetatable`.** No fast path de
  `src/vm_x86.dasc` a metatabela era carregada em `RC` (`eax`), que no x86 de 32
  bits é também `RD`/NARGS, o valor que `lj_fff_fallback` usa para montar
  `L->top`. O teste novo de `nomm` (`1<<MM_gc`) desvia para o fallback *depois*
  desse `mov`: `L->top` recebia o ponteiro da metatabela, o primeiro
  `lj_lib_checktab` via uma pilha corrompida e a formatação do erro
  (`lj_strfmt_pushvf`) estourava em `setstrV(L, L->top, str)`. A metatabela passa
  a ir em `RA` (`ecx`), como no x64, e `RC` só é tocado depois do último desvío.
  Provas no build 32-bit nativo: `setmetatable({}, {__len = ...})` devolve `7`,
  `__gc` + `collectgarbage` imprime `gc ok`, `tbcprobe` passo 4 devolve `1/nil`,
 `a suíte completa `make test` termina com rc=0 e `make tbcprobe` nos modos
  jit/nojit/nogc termina com `verdict: PASS  13 passos`. Com
  `LUAJIT_DISABLE_TABGC` o mesmo build já passava: o defeito era do caminho
  novo, não do backend.
* **ARM — `DASM error` por imediatos fora de alcance.** Com `GG_State` maior,
  `-DISPATCH_GL(strempty)`, `-DISPATCH_GL(tmpbuf)` e `-DISPATCH_GL(tmptv)` deixa-
  ram de ser imediatos ARM modificados de 8 bits rotacionáveis. Os pontos
  `fff_emptystr`, `ffstring_op` e os dois de `tmptv` (`vmeta_tgets` e
  `vmeta_tsets`) passam a somar o imediato em dois `sub` (`& ~0xff` + `& 0xff`),
  o mesmo valor, sem immediate único grande. O buildvm de 32 bits do CI deixa de
  emitir `DASM error 11000890` e `DASM error 110001ce`, e o cross build do ARM
  termina sem nenhuma falha de imediato.

## Branch padrão do repositório

O repositório já tem `default_branch = v2.1-compat55` nas configurações do
GitHub (confirmado por `gh api repos/mikhail-miguel/LuaJIT` e
`git ls-remote --symref origin HEAD` → `refs/heads/v2.1-compat55`), mas a
branch estava parada em `1ef0c0d` desde a `0.0.22` por ADR-053. Nesta rodada
`refs/heads/v2.1-compat55` avança até o commit final, sem tocar em
`refs/heads/v2.1` (`b82d612`). Caso a configuração de default branch precise
ser re aplicada, o passo manual no GitHub é **Settings → General → Default
branch → `v2.1-compat55` → Update**, ou via API com permissão de admin:
`gh api -X PATCH repos/mikhail-miguel/LuaJIT -f default_branch=v2.1-compat55`.

## O que fica declarado em aberto

* **ppc sem terminar a suíte** (DEBT-037, bloqueado no emulador) e os quatro
  itens de decisão que restam (DEBT-051, DEBT-064, DEBT-065, DEBT-066).
* **Windows x64** continua sem runner no CI.
