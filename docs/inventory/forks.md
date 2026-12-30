# Inventário de forks do LuaJIT

Documento de decisão. Ele responde uma pergunta só: **o que existe em outros
forks do LuaJIT que valha a pena trazer para cá, em que ordem, e por quê** — sem
importar código nesta etapa. Nada aqui muda `src/`; a única coisa executável que
o documento acrescenta é a sonda [`../../test/tools/forkscan.lua`][forkscan], que
mede no binário desta árvore o que cada fork diz ter.

Base de comparação: **`b82d612`** (`v2.1` do upstream em 2026-11-28, "Reset
buf->L after __tostring metamethod call"), que é também o commit desta árvore
antes da camada de compatibilidade. O upstream hoje é
`git ls-remote https://github.com/LuaJIT/LuaJIT v2.1` → `b82d612f`: **a base já é
o topo do `v2.1`**, então "atualizar a base" não é uma melhoria disponível — o
ganho, se houver, está nos forks.

[forkscan]: ../../test/tools/forkscan.lua

## 1. Escopo

* **Entra**: fork mantido e adotado, com melhoria mensurável sobre a base —
  defeito que também nos atinge, recurso de linguagem, biblioteca ou API C,
  desempenho, portabilidade.
* **Não entra**: cópia parada sem alteração, árvore arquivada, desenho
  divergente (não é superconjunto), e o que é específico do projeto de origem
  (módulos internos, sistema de build próprio, sintaxe própria). Isso fica
  **declarado** na §6, com o motivo, para não voltar como pergunta.
* **Não é** uma promessa de importação: a fila da §8 é uma recomendação para o
  dono decidir, uma incorporação por vez, cada uma com prova.

## 2. Método e limites

Sinais usados, todos verificáveis com o comando ao lado:

| sinal | como foi medido |
|-------|-----------------|
| forks existentes | `gh api repos/LuaJIT/LuaJIT` → **1 226 forks**, 5 888 ★ |
| candidatos | `gh api 'repos/LuaJIT/LuaJIT/forks?sort=stargazers&per_page=40'`, mais os forks com papel funcional (portes, multithread, ferramenta) |
| distância para a base | `git fetch <fork> <branch>:refs/remotes/fork/X` e `git rev-list --count b82d612..X` / `X..b82d612` |
| patches realmente novos | `git cherry b82d612 X` (conta `+`) |
| licença | `git show <fork>:COPYRIGHT` |
| comportamento | `./src/luajit test/tools/forkscan.lua` (esta árvore) |

Três limites, declarados porque mudam a leitura dos números:

1. **Downloads por fork não são sinal.** O GitHub não expõe contagem de
   downloads por fork de forma confiável: a API só informa
   `assets[].download_count` de releases publicadas *no repositório do fork*
   (fork sem release não tem número), e não existe campo agregado por fork.
   Neste sandbox os anexos também não são baixáveis (`*.blob.core.windows.net`
   devolve `EOF`). Nenhuma linha deste documento usa download como critério.
2. **`git cherry` não prova ausência.** Ele compara *patch-id*: uma correção que
   o upstream aplicou de outra forma aparece como `+` mesmo já estando na base.
   Por isso todo candidato das §5 e §7 foi conferido **no comportamento**
   (forkscan) ou **no código** (leitura do arquivo apontado), e os números de
   "patches novos" são limite superior do que há para importar, não igualdade.
3. **`gh api .../compare/b82d612...<fork>:<branch>` devolve 404** para forks
   (não são base válida de comparação). A distância só sai pelo `git fetch`
   acima — foi o que se fez.

## 3. Classificação dos forks examinados

★ e último push vêm de `gh api repos/<fork>` em 2026-12-27; `base` é o commit do
fork que foi medido. Δ é `git diff --shortstat b82d612 <commit>`.

| fork | papel | ★ | push | base medida | à frente / atrás | patches novos | Δ (arquivos, +/−) |
|------|-------|---|------|-------------|------------------|---------------|-------------------|
| `openresty/luajit2` | **superconjunto estrito** | 1 465 | 2026-12-10 | `v2.1-agentzh` `c1abd73c` | 367 / **0** | 187 (151 em `src/`) | 85, +14 413 / −510 |
| `MethodicalAcceleratorDesign/LuaJIT` | correções identificadas (MAD) | 4 | 2026-12-10 | `mad-patch` `af8f2025` | 67 / 9 | 48 | 29, +390 / −68 |
| `loongson/LuaJIT` | porte LoongArch64 | 9 | 2026-11-27 | `v2.1-loongarch64` `dd54508a` | 93 / 69 | 92 | 80, +10 550 / −2 533 |
| `plctlab/LuaJIT` | porte RISC-V 64 | 35 | 2026-08-11 | `riscv64-v2.1-branch` `2c509ee6` | 22 / 54 | 22 | 61, +11 510 / −414 |
| `WohlSoft/LuaJIT` | build CMake/Windows | 52 | 2026-04-25 | `v2.1` `dfcb8651` | 93 / 91 | 68 | 101, +3 041 / −3 553 |
| `tarantool/luajit` | divergente + módulos próprios | 34 | 2026-12-28 | `tarantool/master` `cc16a97e` | 846 / 936 | 803 | 1 036, +83 013 / −13 708 |
| `RaptorJIT/RaptorJIT` | desenho divergente | 869 | 2026-11-17 | `master` `46ab1fc4` | 762 / 431 | 483 | 475, +31 653 / −74 759 |
| `moonjit/moonjit` | **arquivado** (2021) | 513 | 2021-02-17 | `master` `a2a39ea7` | 509 / 853 | 469 | 535, +209 005 / −16 082 |
| `TheLuaOSProject/LuaJITMT` | multithread | 6 | 2026-12-28 | `v2.1` `db229ca0` | 4 182 / 83 | 4 047 | 1 280, +489 108 / −16 770 |
| `fperrad/LuaJIT` | fork mínimo, parado | 24 | 2023-08-21 | `tiny_fork` `bfd8bd07` | 16 / 443 | 13 | 229, +5 354 / −7 806 |
| `Srlion/LuaJIT-Obfuscator` | ofuscador | 14 | 2026-08-05 | `v2.1` `521259f6` | 14 / 188 | 14 | 215, +3 847 / −5 729 |
| `corsix/LuaJIT` | **cópia parada** | 18 | 2026-12-24 | `v2.1` `b82d612f` | **0 / 0** | 0 | — |
| `fsfod/LuaJIT` | espelho atrasado | 20 | 2026-07-20 | `v2.1` `5f627e41` | 0 / 66 | 0 | — |
| `linux-on-ibm-z/LuaJIT` | espelho atrasado | 3 | 2026-02-26 | `master` `5db4b03a` | 0 / 1 221 | 0 | — |

Leituras que a tabela já resolve:

* **`corsix/LuaJIT` é descartado**: push recente (2026-12-24), mas o commit é
  `b82d612f` — *a própria base*, 0/0. É a "cópia parada sem alteração" que o
  pedido manda descartar; o push recente é espelho, não trabalho. O mesmo vale
  para `fsfod/LuaJIT` (0/66) e `linux-on-ibm-z/LuaJIT` (0/1 221 — apesar do
  nome, `master` não tem porte s390x; as branches do repositório são
  `master`, `v2.1`, `v2.1_backup`, todas espelho).
* **`openresty/luajit2` é o único superconjunto estrito** (atrás 0): tudo o que
  está na base está lá, e o que sobra são 367 commits, dos quais 187 são
  patches sem equivalente por patch-id. É a fonte mais segura de importação
  porque não exige rebase.
* **`tarantool/luajit` atrás 936**: a árvore é antiga com um conjunto pesado de
  patches por cima. Importar dali é *porte seletivo*, nunca merge; e 277 dos 803
  patches "novos" têm assunto idêntico a um commit que já está na base (34%) —
  é o efeito do limite 2 acima.
* **`RaptorJIT` apaga 74 759 linhas**: `src/vm_ppc.dasc`, `vm_x86.dasc`,
  `vm_mips.dasc`, `vm_mips64.dasc` desaparecem. É desenho divergente (só x64),
  não superconjunto: nada a importar sem reescrever.
* **`LuaJITMT` tem 4 182 commits à frente e 1 280 arquivos tocados** (mais de
  489 mil linhas): é outra árvore, com multithreading lockless no núcleo.
* **`moonjit` está arquivado desde 2021** e `fperrad` parado desde 2023: valem
  como histórico, não como fila.

## 4. O que já está coberto (verificado no binário)

Antes de listar o que falta, o que **não** falta. A sonda `forkscan.lua` faz 18
perguntas; 9 respondem `PRESENT` — o fork tem a correção e esta árvore também.
São justamente as correções que mais aparecem nos dois forks relevantes:

| sonda | o que ela pergunta | origem |
|-------|--------------------|--------|
| `issue-1532-floor` / `-ceil` | `math.floor()`/`math.ceil()` sem argumento **levantam erro** (`number expected, got no value`) em vez de devolver lixo da pilha | tarantool `c25b2d07`/`23cb0c51` (upstream 849bbbe, issue #1532) |
| `ceil-minus-zero` | `1/math.ceil(-0.9)` é `-inf` (o sinal do zero sobrevive) | tarantool `439a3a03` |
| `tonumber-nul` | `tonumber("1\0")` e `tonumber("1\0abc")` são `nil` | tarantool `c6330044` (gh-4773) |
| `string-arith-nul` | `"1\0" + 0` levanta erro em vez de converter | tarantool `c6330044` |
| `io-seek-string` | `f:seek("set", "10")` aceita a string (coerção de biblioteca 5.2) | tarantool `7042f99c` |
| `ffi-cdef-attribute` | `ffi.cdef` aceita `__attribute__((aligned(16)))` nas duas posições; `alignof` chega a 16 | openresty `2d339277` |
| `ffi-cdef-pragma` | `ffi.cdef` aceita `#pragma pack(1)` (`sizeof` = 5) | openresty `2d339277` |
| `ffi-ptr-diff-64` | diferença de ponteiros acima de 32 bits sai certa (2⁴⁰−4)/4 | tarantool `ab147784` (upstream b58b0718) |

Conferências de código, complementares:

* `ARM64: Fix getmetatable() for cleared __metatable field` (`ce8ec8dc`) e
  `ARM64: Fix BC_JFORI on empty FP range` (`2c9f5cf6`) estão na base — as
  correções ARM64 que o Tarantool carrega são cherry-picks do upstream.
* `upstream 27f169c` (pares saltando elementos, LuaJIT #1510) está na base; a
  correção equivalente do MAD (`b8c412bc0`) está coberta.
* `core: fix cdata decrementing` (tarantool `82932be3`) **não se aplica**: a
  árvore da base não tem mais `gc.cdatanum` (`grep -rn cdatanum src/` → nada;
  o campo existe só na árvore do fork). É o exemplo do limite 2: patch "novo"
  que não corresponde a defeito nosso.

Resultado da sonda nesta árvore em 2026-12-27:

```text
checks: 18  present: 9  absent: 9  inconclusive: 0
```

Os 9 `ABSENT` são todos **recurso novo**, nenhum é correção devida: a §5 os
descreve, a §8 os ordena.

## 5. Fichas: o que os forks têm e a base não

Licença de todas as fichas: **MIT**. O `COPYRIGHT` é o do LuaJIT em todos os
forks examinados (o OpenResty acrescenta a linha de copyright do Yichun Zhang,
também MIT); nenhum deles relicencia o núcleo, então incorporar trecho não muda
a licença deste repositório.

### F1 — `table.clone`, `table.isempty`, `table.nkeys`, `table.isarray`

* **Origem**: `openresty/luajit2` `617f1183` (clone), `b655c39a` (isempty),
  `0e646b54` (nkeys), `5e4cf2be` (isarray).
* **Arquivos tocados**: `src/lib_table.c`, `src/lj_ffrecord.c` (gravação em
  trace), `src/lj_ircall.h`, `src/lj_tab.c`, `src/lj_tab.h` — 5 a 8 arquivos por
  função.
* **Tamanho**: clone 32 linhas; isempty 172; nkeys 244; isarray 402.
* **Valor**: médio. É a superfície que o ecossistema OpenResty/nginx detecta
  por `if table.clone then`; ausente, bibliotecas caem no caminho lento. Não é
  item de compatibilidade Lua (nenhuma versão de referência tem essas funções) —
  é extensão de fork.
* **Risco para a base 5.1**: baixo no interpretador (nomes novos, nada
  existente muda), **médio na gravação de trace** (`lj_ffrecord.c` +
  `lj_ircall.h`): função rápida sem IR call correta pode gravar trace errado, que
  é exatamente a classe de defeito que a etapa 12 pagou caro para achar.
* **Custo**: S (clone), M (isempty/nkeys), M (isarray).

### F2 — `lua_resetthread` (API C)

* **Origem**: `openresty/luajit2` `dd18e26b`; é a função da API C do Lua 5.4.
* **Arquivos**: `src/lj_api.c`, `src/lua.h` (3 arquivos, 54 linhas).
* **Valor**: médio. Fecha a API C da 5.4 no mesmo ponto em que já implementamos
  `coroutine.close` em Lua; quem embarca LuaJIT e chama a API C espera a função.
* **Risco**: baixo — função aditiva, sem tocar em caminho existente.
* **Custo**: S.

### F3 — limite de upvalues 60 → 120

* **Origem**: `openresty/luajit2` `b6f2c457` (`src/lj_def.h`, 1 linha).
* **Valor**: médio **para nós mais do que para o upstream**: a camada de
  compatibilidade (`<close>`, `goto`, modo estrito por protótipo) consome
  upvalues extras, então código que fecha em 60 no LuaJIT puro pode estourar
  aqui. A mensagem (`function at line N has more than 60 upvalues`) é do parser.
* **Risco**: baixo-médio. Alarga o que compila (código antes inválido passa a
  valer) e o número aparece em `string.dump`/`-bl`; exige caso de regressão e
  nota de release pelo contrato de mudança de comportamento.
* **Custo**: S (a linha) + M (prova e nota).

### F4 — `jit.prngstate`

* **Origem**: `openresty/luajit2` `8b510167` (`src/lib_jit.c`, 11 linhas).
* **Valor**: baixo-médio (determinismo de trace para depuração e para comparar
  execuções; conversa com a sonda diferencial que já usamos).
* **Risco**: baixo (leitura/escrita de estado do PRNG do JIT, sem tocar IR).
* **Custo**: S.
* **Incorporado na etapa 18.** O contrato da origem hoje é mais largo que o
  commit do inventário: `jit.prngstate` devolve a tabela com as quatro palavras
  do `PRNGState` e aceita inteiro ou tabela de até oito elementos para trocar o
  estado. A implementação traz o campo `prng` para o `jit_State` e faz a
  penalização de bytecode consumir esse PRNG.

### F5 — `luajit -bl` com tabelas de constantes e opção `L` no `bcsave`

* **Origem**: `openresty/luajit2` `9f6ec7f4` (KGC/KN no listing) e `608553a7`
  (opção `L`, número de linha do fonte no bytecode salvo).
* **Arquivos**: `src/jit/bc.lua`, `src/jit/bcsave.lua`, `src/lib_jit.c` — só
  ferramenta, nada em `src/*.c` do núcleo além do repasse da opção.
* **Valor**: baixo-médio para depuração; hoje `luajit -bl` não mostra KGC/KN
  (`LUA_PATH=src/?.lua ./src/luajit -bl t.lua` imprime só o código).
* **Risco**: nulo no runtime; baixo no formato de bytecode salvo — a opção `L`
  implica `l` (lista), então ela muda a **listagem**, não o bytecode gravado.
* **Custo**: S.
* **Incorporado na etapa 17**, com uma divergência declarada: a lista `KN`
  começa no índice 0, e não no 1 como na origem (ADR-047).

### F6 — `lua_hashstring`

* **Origem**: `tarantool/luajit` `b8587faf` (`src/lj_api.c`, `src/lj_str.c`,
  `src/lua.h`; 42 linhas).
* **Valor**: baixo (quem precisa do hash para tabela própria em C).
* **Risco**: médio — vira contrato público e o hash depende de
  `LUAJIT_SECURITY_PRNG`; precisa ser documentado como não estável entre builds.
* **Custo**: S.
* **Incorporado na etapa 19**, com a divergência declarada na ADR-048: aqui o
  hash da tabela é chaveado, então `lua_hashstring` não coincide com `lua_hash`
  (na origem coincide). `lua_hash` entra como o algoritmo sem semente da origem.

### F7 — `luajit-gdb.py` (extensão GDB/LLDB)

* **Origem**: `tarantool/luajit` `58790750` (arquivo novo, 685 linhas) e a série
  `gdb:` que o ajusta (Python 2, GC64, `lj-stack`); a última revisão do arquivo
  é `7396a120` (884 linhas, Python 3), e o commit seguinte da origem o
  **substitui** por outro script (`luajit_dbg.py`, 1281 linhas, sem variante de
  gdb) — de `7396a120` é que este fork portou.
* **Valor**: médio para depurar JIT (mostra pilha Lua, traces, `lj-stack`),
  independente do Tarantool.
* **Risco**: nulo no runtime; custo é manutenção de um script Python que
  acompanha a estrutura interna.
* **Custo**: M (importar é S; manter é o custo).
* **Estado**: **incorporado na etapa 22**
  ([`../compat/03-state.md`](../compat/03-state.md) §Etapa 22), **adaptado** e
  não copiado: mapa de estados do interpretador, `LJ_TRACE_RECORD_1ST`, a
  máscara da tabela de strings em `g->str.mask` e o comando novo `lj-exdata`
  (ADR-050). A prova não é o CI sozinho — é um roteiro `gdb --batch` de 71
  linhas contra a árvore nativa, com contraprova e guarda (`test/tools/gdb/`,
  `make gdbtest`, job `gdb`).

### F8 — `thread.exdata` + `lua_getexdata`/`lua_setexdata` (+ variante `2`)

* **Origem**: `openresty/luajit2` `c844a613` (14 arquivos, 418 linhas); toca
  `src/lj_obj.h` (layout do objeto thread), `src/lj_state.c`, `src/lua.h`,
  `src/lualib.h`, `src/lj_ffrecord.c`.
* **Valor**: baixo para nós — é a API de contexto por corrotina do OpenResty
  (duas palavras por thread). Só interessa se formos alvo desse ecossistema.
* **Risco**: médio-alto — muda o layout de um objeto do GC e a API pública;
  erro de barreira aqui aparece como corrupção rara, não como falha de teste.
* **Custo**: M.
* **Estado**: **incorporado** na etapa 20
  ([`../compat/03-state.md`](../compat/03-state.md) §Etapa 20), com a ADR-049.
  A variante `2` veio junto (`341aded9`), porque é o mesmo campo e o mesmo
  código; medido com a sonda `test/tools/refprobe/thread_exdata.c` (saída
  idêntica à da origem) e o caso `test/cases/ext_thread_exdata.lua`. O risco de
  layout apareceu como esperado, e não como corrupção: o campo entrou no fim de
  `lua_State` e a única costura que precisou de cuidado foi a herança em
  `lj_state_new`, coberta por contraprova.

### F9 — portes de arquitetura

| porte | origem | tamanho | valor | risco | custo |
|-------|--------|---------|-------|-------|-------|
| RISC-V 64 | `plctlab/LuaJIT` (22 commits) | `src/vm_riscv64.dasc` 138 642 B, 61 arquivos, +11 510/−414 | médio (estratégico) | nulo em x86/arm64 (código atrás de `LJ_TARGET_*`), alto para manter | XL (exige CI + qemu + matriz de `build.md`) |
| s390x (big-endian) | `openresty/luajit2` (13 commits: bit ops, conversões, disassembler, `obj`) | `src/vm_s390x.dasc` 118 596 B + `dynasm/dasm_s390x.lua` 50 023 B | baixo (sem hardware nosso) | nulo em x86/arm64 | XL |
| LoongArch64 | `loongson/LuaJIT` (92 patches) | `src/vm_loongarch64.dasc` 132 783 B, 80 arquivos, +10 550/−2 533 | baixo | nulo em x86/arm64 | XL |

Nenhum dos três é "importar": são back-ends DynASM novos, cada um com
interpretador, assembler de IR, chamadas FFI e desassembler próprios. A base já
tem 8 alvos (`x86`, `x64`, `arm`, `arm64`, `mips`, `mips64`, `ppc`, `ppc64`) e o
CI exercita `x86_64` nativo, `arm64` nativo e `arm`/`ppc` sob qemu.

### F10 — correções do fork MAD (triagem, não importação)

`MethodicalAcceleratorDesign/LuaJIT` (`mad-patch`, 67 à frente / 9 atrás, 48
patches) é o único fork examinado que declara defeito com reprodução própria.
Triagem item a item:

| commit | alegação | situação na base | recomendação |
|--------|----------|------------------|--------------|
| `aecfd466` | `math.floor`/`math.ceil` em trace perdem o sinal do zero no modo dual-number (**arm64**) | x64 confirmado correto inclusive em laço quente (`1/math.ceil(-0.9)` = `-inf`, JIT ligado e `-O3`); arm64 não reproduzível aqui (o job `arm64` do CI roda em runner nativo, não há qemu-aarch64 neste sandbox) | **verificar antes de aceitar**: um caso em `test/cases/` rodado no job arm64 decide em uma execução |
| `af8f2025` | `x^y` diverge entre interpretado e compilado; passa a dobrar `x^2 = x*x` | base coerente entre JIT ligado/desligado; a divergência que sobra é a esperada (`pow(x,2)` ≠ `x*x` no último bit) | **recusar**: muda semântica de `^` para casar com `x*x` |
| `708f2877` | laço abandonado na gravação mantém a penalidade máxima e nunca é blacklistado | plausível, sem prova barata | medir antes; não entra na fila |
| `56780485` | macOS arm64: área de mcode sem cabeçalho Mach-O derruba `_Unwind_SetIP` | não testável aqui (sem macOS) | declarar; só volta com ambiente macOS |
| `b8c412bc` | `next()`/ITERN despecializado salta elementos | já coberto (`27f169c` na base) | nada a fazer |
| `3749bbe5`, `1220721b` | lambda `\x -> ...`, `:=`, `local in` | sintaxe do MAD | **fora** (linguagem própria do fork) |

## 6. Fora de escopo, declarado

O que segue **não** entra na fila, com o motivo, para não ser reproposto:

1. **Módulos internos do Tarantool** — `memprof`, `sysprof`, `lj_symtab`,
   `lj_wbuf`, `lj_utils`/leb128, métricas de plataforma (`lj_mapi`), 11 arquivos
   em `src/` mais build próprio. São a instrumentação do banco, não do LuaJIT;
   o `Makefile` deles não é o nosso.
2. **CMake e empacotamento do WohlSoft** (Haiku, VitaSDK, MSVC, `P3` sem SSE2):
   o projeto usa o `Makefile` do LuaJIT e tem contrato próprio de `.deb`
   (`make deb`); adotar CMake dobraria a superfície de build sem ganho.
3. **Multithreading lockless (`LuaJITMT`)**: 1 280 arquivos, 4 182 commits;
   muda o escalonador, o GC e o assembler. Não é incorporável item a item.
4. **Redesenho do RaptorJIT**: apaga `vm_x86`, `vm_ppc`, `vm_mips*`; é outro
   projeto, não uma melhoria desta base.
5. **`moonjit`** (arquivado em 2021) e **`fperrad/LuaJIT`** (parado em 2023):
   histórico; o trabalho de linguagem deles já está superado pela camada de
   compatibilidade deste fork.
6. **Ofuscador (`Srlion/LuaJIT-Obfuscator`)**: ferramenta sobre o bytecode, não
   melhoria do núcleo.
7. **Sintaxe própria do MAD** (`\x ->`, `:=`, unário `+`, `1..2`): é linguagem
   do fork; aceitar isso quebraria a promessa de "Lua 5.1 + compatibilidade
   5.2→5.5".
8. **Espelhos** (`corsix`, `fsfod`, `linux-on-ibm-z`): 0 patches próprios.

## 7. Candidatos de matriz (registrados aqui, não na matriz)

Durante o inventário a matriz ficou **intocada** (`test/tools/inventory.lua` e
`docs/compat/matrix.md` não foram alterados; os totais continuaram 60 OK / 6
partial / 22 absent). Depois dele, a etapa 13 registrou **uma** linha ao
incorporar `lua_resetthread` — `LUA54API-RESETTHREAD`, 61 OK / 6 / 22 — pelo
mesmo critério abaixo: é o único candidato que mapeia para uma versão de
referência. O motivo de os outros ficarem de fora: dos 9 recursos ausentes, **oito não são
compatibilidade de versão** — `table.clone/isempty/isarray/nkeys` e
`thread.exdata` não existem em nenhuma versão de referência do Lua, e
`jit.prngstate`, `-bl` com constantes e `lua_hashstring` são ferramenta/API do
próprio LuaJIT. Registrá-los na matriz faria o número subir sem que a
conformidade com o Lua tenha mudado.

O único candidato que mapeia para uma versão era:

| ID | versão | área | status hoje | origem | custo |
|----|--------|------|-------------|--------|-------|
| `LUA54API-RESETTHREAD` | 5.4 | `api` | **OK** desde a etapa 13 | openresty `dd18e26b` | S |

A linha entrou em `test/tools/inventory.lua` (sonda: o símbolo está em
`src/lua.h`, que é contra o que quem embute compila), com `make inventory` e
`tools/docs/readme.lua --write` para os números do `README.md`. O contrato de
execução não fica na sonda da matriz: está no caso
`test/cases/54_resetthread.lua` e na sonda diferencial
`test/tools/refprobe/resetthread.c` (ADR-045).

## 8. Fila recomendada, uma incorporação por vez

Ordem por valor ÷ (risco × custo), cada passo fechável sozinho, com prova e
release no padrão vigente. Nenhum passo depende do seguinte.

**Estado (etapas 13 a 24):** os itens **1 a 11 estão incorporados** e o item 12
está **em curso**: o **12a (RISC-V 64)** fechou na etapa 24 (release `0.0.24`,
ADR-054, [`../compat/09-riscv64-port.md`](../compat/09-riscv64-port.md)),
restando o 12b (s390x) e o 12c (LoongArch), na ordem já decidida. Ver
[`../compat/03-state.md`](../compat/03-state.md) §Etapa 13 (itens 1 a 3, com
DEBT-054), §Etapa 14 (item 4), §Etapa 15 (item 5), §Etapa 16 (item 6),
§Etapa 17 (item 7, com a ADR-047), §Etapa 18 (item 8), §Etapa 19 (item 9, com a
ADR-048), §Etapa 20 (item 11, com a ADR-049) e §Etapa 22 (item 10, com a
ADR-050). A tabela abaixo continua sendo a ordem do que resta; os incorporados
ficam com o registro de por que estavam ali.

| # | item | valor | risco | custo | por que nesta posição |
|---|------|-------|-------|-------|----------------------|
| 1 | ~~verificar o defeito arm64 do MAD~~ **feito: virou DEBT-054, corrigido** (F10, `aecfd466`) | alto se real | nenhum (é teste) | S | é a única alegação de **defeito** ainda não decidida; um caso no job arm64 resolve, e se reproduzir entra no catálogo com sonda e prioridade |
| 2 | ~~`lua_resetthread`~~ **feito** (F2) | médio | baixo | S | aditivo, 3 arquivos, fecha API C da 5.4 no ponto em que já fechamos `coroutine.close` |
| 3 | ~~limite de upvalues 60 → 120~~ **feito** (F3) | médio | baixo-médio | S | o custo é uma linha; o risco é de contrato (alarga o que compila), coberto por caso + nota |
| 4 | ~~`table.clone`~~ **feito** (F1, openresty `617f1183`) | médio | médio | S | 32 linhas e o menor dos quatro; serve de ensaio para a gravação em trace |
| 5 | ~~`table.isempty` + `table.nkeys`~~ **feito** (F1) | médio | médio | M | mesmos arquivos do 4, agora com contrato de iteração do `lj_tab.c` |
| 6 | ~~`table.isarray`~~ **feito** (F1) | baixo-médio | médio | M | 402 linhas, o maior dos quatro; por último, com 4 e 5 já provados |
| 7 | ~~`-bl` com constantes + opção `L`~~ **feito** (F5) | baixo-médio | baixo | S | só ferramenta; melhora a depuração das etapas seguintes |
| 8 | ~~`jit.prngstate`~~ **feito** (F4, openresty `8b510167`) | baixo-médio | baixo | S | determinismo de trace para as sondas diferenciais |
| 9 | ~~`lua_hashstring`~~ **feito** (F6, tarantool `b8587faf`) | baixo | médio | S | vira contrato público; decidir com calma |
| 10 | ~~`luajit-gdb.py`~~ **feito** (F7, tarantool `7396a120`), adaptado — ADR-050; sonda `test/tools/gdb/`, job `gdb` | médio | baixo | M | útil e independente, mas é manutenção contínua |
| 11 | ~~`thread.exdata` + variante `2`~~ **feito** (F8, openresty `c844a613` e `341aded9`) | baixo | médio-alto | M | só se formos alvo do ecossistema OpenResty |
| 12 | portes RISC-V → s390x → LoongArch (F9) — **12a feito** (etapa 24: 21 commits importados, autoria preservada, suíte 804/804 e `ffiabi` 16/16 sob `qemu-riscv64` no gate); **12b é o próximo** (3–4 rodadas); 12c depois da rodada de toolchain, [`../compat/07-estimate-ports.md`](../compat/07-estimate-ports.md) | médio → baixo | baixo no x86/arm64 | XL cada | etapa própria, com CI e matriz de arquiteturas; nunca junto de outra coisa |

Critério de aceitação, igual para todos os passos de código: `make -s compat`
verde, caso de regressão em `test/cases/` quando o comportamento muda, sonda em
`test/tools/` quando o item é observável, e release `v2.1-compat55-0.0.N` pelo
procedimento de [`../operations.md`](../operations.md) §4 com a nota dizendo o
que é ferramenta e o que muda comportamento.

## 9. O que este inventário não afirma

* **Não** afirma que os 187 patches do OpenResty e os 803 do Tarantool estão
  todos classificados individualmente. A classificação foi por área (arquivos
  tocados, assunto, autor) e por comportamento; os patches de CI, teste e build
  de cada fork não foram triados um a um — eles não entram na fila por
  definição.
* **Não** afirma ausência de defeito na base: afirma que **nenhum dos candidatos
  examinados** reproduziu defeito aqui (9 de 18 sondas verificam exatamente as
  correções que os forks carregam, e todas passam). O item 1 da fila é
  precisamente a exceção aberta.
* **Não** usou downloads, popularidade de release ou qualquer métrica que o
  GitHub não exponha de forma confiável (§2).

## 10. Como reproduzir

```sh
gh api repos/LuaJIT/LuaJIT --jq '.forks_count, .stargazers_count, .pushed_at'
gh api 'repos/LuaJIT/LuaJIT/forks?sort=stargazers&per_page=40' --jq '.[] | "\(.full_name) \(.stargazers_count)"'

git fetch https://github.com/openresty/luajit2 v2.1-agentzh:refs/remotes/fork/openresty_luajit2
git rev-list --count b82d612..refs/remotes/fork/openresty_luajit2     # à frente
git rev-list --count refs/remotes/fork/openresty_luajit2..b82d612     # atrás
git cherry b82d612 refs/remotes/fork/openresty_luajit2 | grep -c '^+' # patches novos
git diff --shortstat b82d612 refs/remotes/fork/openresty_luajit2

./src/luajit test/tools/forkscan.lua
```
