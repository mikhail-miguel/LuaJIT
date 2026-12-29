# 07 — Estimativas pendentes de decisão: os três portes e o `luajit-gdb.py`

Documento de **decisão**, não de obra: reúne o que é preciso saber para aprovar
(ou recusar) o item 12 da fila do inventário de forks — os portes RISC-V 64,
s390x e LoongArch64 — e a retomada do item 10, o `luajit-gdb.py`. **Nada foi
portado**: não há código de porte no repositório, e a fila só anda com estimativa
aprovada pelo dono (é a regra que está em
[`05-pending.md`](05-pending.md) e na §8 de
[`../inventory/forks.md`](../inventory/forks.md)).

Para cada porte: origem e licença, arquivos e linhas, o que a base já tem, o que
é preciso para provar (emulador ou hardware), CI disponível, risco para as
arquiteturas atuais, custo em rodadas e uma recomendação. O item 10 vem no fim,
com o motivo do adiamento e o que falta para provar.

## 0. Como os números abaixo foram obtidos

Tudo o que é "linhas" e "arquivos" saiu de medição, não de leitura de README
alheio. Quem quiser conferir:

```sh
# tamanho do porte de verdade: o intervalo dos commits do próprio porte, não o
# diff da branch inteira (as três branches carregam anos de sincronização com o
# upstream, que não é porte)
gh api "repos/plctlab/LuaJIT/compare/1edc3e52...riscv64-v2.1-branch" \
  --jq '{ahead:.ahead_by, files:(.files|length),
         add:(.files|map(.additions)|add), del:(.files|map(.deletions)|add)}'
gh api "repos/loongson/LuaJIT/compare/3ab86b44^...v2.1-loongarch64" \
  --jq '{ahead:.ahead_by, files:(.files|length),
         add:(.files|map(.additions)|add), del:(.files|map(.deletions)|add)}'

# os 13 commits do s390x, um por um (o inicial + 12 consertos)
git log --oneline --grep=s390 --regexp-ignore-case <commit-de-openresty>

# o quanto a NOSSA árvore já divergiu de b82d612 nos arquivos que cada porte toca
git diff --shortstat b82d612..HEAD -- src/lj_arch.h src/lib_jit.c src/lj_ccall.c
```

Licença: os três forks não têm `LICENSE` próprio; cada um carrega o
`COPYRIGHT` da base, **2 935 B**, o texto MIT do LuaJIT (conferido por
`gh api repos/<fork>/contents/COPYRIGHT`). Portanto: **MIT, a mesma da base**,
sem cláusula nova e sem arquivo de licença separado a importar.

## 1. O que a base já tem (comum aos três)

Isso é o que **não** se paga de novo em cada porte:

* **8 alvos** em `src/lj_arch.h` (`x86`, `x64`, `arm`, `arm64`, `mips`,
  `mips64`, `ppc`, `ppc64`) e a detecção de alvo em `src/Makefile`, com o
  `TARGET_TESTARCH` que pergunta ao compilador em vez de adivinhar;
* a infraestrutura DynASM (`dynasm/dynasm.lua` + um `dasm_<arch>.lua` por
  alvo), o `buildvm` que gera `lj_vm.S`, `lj_ffdef.h`, `lj_bcdef.h` e
  `lj_libdef.h`, e o `buildvm_asm.c` que escolhe o back-end pelo `-D`;
* por alvo, os quatro arquivos que todo porte tem de escrever:
  `dynasm/dasm_<arch>.lua`, `src/lj_target_<arch>.h`,
  `src/lj_emit_<arch>.h`, `src/lj_asm_<arch>.h` e `src/vm_<arch>.dasc`;
* o desassembler de `-jdump`/`-jv` em `src/jit/dis_<arch>.lua`;
* o arnês de teste já sabe rodar sob emulador:
  `LUAJIT_TEST_INTERPRETER="qemu-<arch>-static -L <sysroot> src/luajit"` é o
  que o job `qemu` de `multiarch.yml` usa hoje para `arm` e `ppc` — a receita
  existe e é reaproveitável;
* o CI: `arm64-native` em `ubuntu-24.04-arm` e o job `qemu` num contêiner
  `debian:bookworm` com `qemu-user-static` e os cross compilers.

E o que **é** custo em cada porte, porque a árvore já divergiu da base:

| arquivo | divergência nossa desde `b82d612` | por que importa |
|---------|-----------------------------------|-----------------|
| `src/lj_arch.h` | +73/−1 | todo porte mexe aqui (novo `LJ_TARGET_*`, fim da cadeia de `#elif`) |
| `src/lib_jit.c` | +72/−1 | todo porte mexe aqui (o desassembler de `-jdump`) |
| `src/jit/bcsave.lua` | +8/−3 | s390x e LoongArch tocam (objeto/`obj`) |
| `src/lj_vmmath.c`, `src/lj_jit.h`, `src/lj_trace.c`, `src/Makefile` | +14, +2, +3, +2 | idem |
| `src/vm_*.dasc` (7 arquivos) | +258/−58 | **só** entra em cena se o porte arrastar sincronização de upstream; o porte em si não toca back-end alheio |

Limite do ambiente de trabalho (medido, não suposto): aqui não há **nenhum**
binário `qemu-*`, nem cross compiler instalado, e a máquina é Debian 12 com
saída restrita a GitHub/PyPI/npm — não dá para `apt-get install`. Ou seja:
**nenhum dos três portes pode ser provado localmente**; a prova é job de CI.
Dos runners hospedados do GitHub só existem `x86_64` e `arm64` (este em
`ubuntu-24.04-arm`): os três alvos novos rodam **sob emulador**, sempre.

A suíte inteira leva **0,5 s** nesta máquina (770 execuções, 160 processos: 80
arquivos de caso × 2 modos, cada um no próprio processo — DEBT-026). Sob emulador o custo é dominado pelo *startup* de cada
processo — a estimativa é de 30 s a 3 min por arquitetura, folgado dentro dos
120 min de `timeout-minutes` do job atual.

## 2. RISC-V 64

| item | valor |
|------|-------|
| origem | `plctlab/LuaJIT`, branch `riscv64-v2.1-branch` |
| porte de verdade | **22 commits**, `1edc3e52..2c509ee6` (2026-08-11), **31 arquivos, +11 336/−8** |
| o que **não** é porte | dos 99 commits acima de `v2.1`, ~76 são sincronização com o upstream (`Merge branch 'master' into v2.1`, correções de x64, FFI, docs) — o patchset útil é só a série `riscv(...)` |
| arquivos novos | `src/vm_riscv64.dasc` 138 642 B, `src/lj_asm_riscv64.h` 71 419 B, `src/lj_emit_riscv.h` 18 051 B, `src/lj_target_riscv.h` 14 035 B, `dynasm/dasm_riscv.lua` 27 878 B (+ `dasm_riscv.h` 12 776 B, `dasm_riscv32.lua`/`dasm_riscv64.lua` 581 B cada), `src/jit/dis_riscv.lua` e `dis_riscv64.lua` |
| encaixes em arquivo existente | `lj_ccall.c` **+400** (convenção de chamada FFI para a ABI RISC-V), `lib_jit.c` +120, `lj_ccallback.c` +63, `lj_jit.h` +42, `buildvm_asm.c` +31, `lj_arch.h` +23, `lj_mcode.c` +17, `lj_ccall.h` +17, `lj_gdbjit.c` +15, `lj_frame.h` +9, `src/Makefile` +8, `lj_asm.c` +4, `lj_target.h` +3, `lj_vm.h` +3, `lj_vmmath.c` +2, `buildvm.c` +2, `lj_trace.c` +1, `lj_alloc.c` +1, `bcsave.lua` +1, `Makefile` +1 |
| o que já existe na base | nada de RISC-V; concorrência: `riscv` é o nono alvo, e a cadeia de detecção em `lj_arch.h`/`src/Makefile` é a mesma dos oito |
| prova | `qemu-riscv64-static` + cross compiler `riscv64-linux-gnu` (esperado no `debian:bookworm` do job `qemu`; **confirmar no passo 0**). Sem runner hospedado para RISC-V |
| CI | nova entrada na matriz do job `qemu` de `multiarch.yml`, com `emulator: qemu-riscv64-static`. Alvo de 64 bits **não** precisa do truque do `buildvm` i686 (ponteiro de 64 bits nos dois lados), ao contrário de `arm`/`ppc` |
| risco para as arquiteturas atuais | baixo-médio e **localizado**: os encaixes caem em `lj_ccall.c`, `lj_ccallback.c`, `lj_arch.h`, `lj_jit.h`, `lib_jit.c` — justamente onde a nossa árvore diverge (+73 e +72 linhas nos dois últimos). Nenhum back-end existente é tocado **se** a sincronização de upstream for descartada; o patchset tem duas esquisitices de plataforma (`mremap()` não-móvel por causa do espaço de endereçamento e sincronização de icache via `lj_vm_fence_rw_rw`) que ficam dentro de `#if LJ_TARGET_RISCV64` |
| custo | **4 a 5 rodadas**: 1 para importar só a série `riscv(...)` e conferir que nada de upstream entrou; 1 para compilar e rodar a suíte sob `qemu-riscv64`; 1–2 para o que a suíte achar (o lugar provável é a ABI do FFI, `lj_ccall.c`); 1 para o job de CI, `build.md` §4.3, `architecture.md` e a release |
| valor | **alto** — é o único dos três com ecossistema de hardware real e em crescimento, e o único cujo patchset é recente (2026) e feito sobre a `v2.1` corrente |
| **executado (etapa 24)** | **feito**, release `0.0.24`: **21 dos 22 commits** importados (o README da origem não entra, ADR-054), **30 arquivos, +11 292/−8**; job `qemu (riscv64)` **bloqueante** com suíte **804/804** e `make ffiabi` **16/16** no convidado; cinco defeitos do delta consertados; registro completo em [`09-riscv64-port.md`](09-riscv64-port.md) |

## 3. s390x (big-endian)

| item | valor |
|------|-------|
| origem | `openresty/luajit2`, 13 commits: `f3ffeda7` "Added initial s390x support" (2019-04-17) até `07425820` "Fix BC_UNM of 0 on s390x" (2026-09-14) |
| porte de verdade | **5 arquivos, 239 KB**: `src/vm_s390x.dasc` 118 596 B, `dynasm/dasm_s390x.lua` 50 023 B, `src/jit/dis_s390x.lua` 53 438 B, `dynasm/dasm_s390x.h` 15 019 B, `src/lj_target_s390x.h` 2 367 B. O commit inicial são **18 arquivos e 7 202 inserções** (a VM inteira de uma vez); os outros 12 commits são consertos de 1 a 67 linhas |
| encaixes em arquivo existente | 16 arquivos, hunks pequenos: `lj_arch.h` (2×), `lj_target.h`, `lj_frame.h`, `lj_err.c`, `lj_ccall.c`, `lj_ccall.h`, `lj_ccallback.c`, `lj_asm.c`, `lib_jit.c`, `jit/bcsave.lua`, `host/buildvm.c`, `host/buildvm_asm.c`, `src/Makefile` |
| o que já existe na base | suporte a **big-endian** (`LJ_ARCH_BE`, `ppc` e `mips64` BE), incluindo as conversões de `lj_cconv.c` e a serialização — o caminho existe e é usado; o que **não** existe é uma execução verde de referência nele: o único BE que roda no CI hoje é `ppc`, e ele **morre dentro do emulador** (DEBT-037/MIK-86) |
| prova | `qemu-s390x-static` + cross compiler `s390x-linux-gnu` (esperado no `debian:bookworm`; **confirmar no passo 0**). Sem runner hospedado para s390x |
| CI | entrada na matriz do job `qemu`, alvo de 64 bits (sem truque de `buildvm` i686) |
| risco para as arquiteturas atuais | o **menor** dos três em superfície (16 arquivos, hunks de poucas linhas, nenhum back-end existente tocado), mas o **maior** em confiança: é o único porte que exercita o caminho big-endian, e a única testemunha BE do repositório hoje é o `ppc`, que não completa a suíte. Ou seja: um defeito de endianness no porte pode aparecer como "o emulador morreu" e não como falha de teste — exatamente o que já acontece no `ppc` |
| custo | **3 a 4 rodadas**: 1 para importar os 13 commits (são pequenos e em ordem) e compilar; 1 para a suíte sob `qemu-s390x` — com a ressalva de que o primeiro run pode gastar a rodada só separando "erro nosso" de "erro do emulador"; 1 para CI, docs e release; 1 de folga para o que a suíte achar |
| valor | **baixo** — não temos hardware s390x nem previsão de ter; o valor é o caminho big-endian testado, não a arquitetura em si |

## 4. LoongArch64

| item | valor |
|------|-------|
| origem | `loongson/LuaJIT`, branch `v2.1-loongarch64` |
| porte de verdade | **12 commits**, `3ab86b44^..204f6235` (**2022-07-27**), **25 arquivos, +9 624/−23** |
| o que **não** é porte | dos 217 commits acima de `v2.1`, a esmagadora maioria é sincronização de 2022 até hoje (+12 321/−1 211 no total da branch, contra +9 624/−23 do porte) — o resto do diff é upstream que não temos de importar |
| arquivos novos | `src/vm_loongarch64.dasc` 132 783 B, `src/lj_asm_loongarch64.h` 69 958 B, `dynasm/dasm_loongarch64.lua` 30 201 B (+ `.h` 13 105 B), `src/jit/dis_loongarch64.lua` 18 372 B, `src/lj_target_loongarch64.h` 9 644 B, `src/lj_emit_loongarch64.h` 9 484 B |
| encaixes em arquivo existente | `lj_ccall.c` +147, `lj_ccallback.c` +57, `lj_arch.h` +34, `lj_ccall.h` +16, `lj_jit.h` +12/−8, `lj_gdbjit.c` +12, `src/Makefile` +9, `lj_frame.h` +9, `buildvm_asm.c` +9, `lj_trace.c` +6/−6, `lj_asm.c` +5, `lib_jit.c` +4, `lj_target.h` +3, `lj_mcode.c` +2, `lj_vmmath.c` +2, `buildvm.c` +2, `bcsave.lua` +1, `Makefile` +1 |
| o que já existe na base | nada de LoongArch; nada do que ele precisa é exótico, mas os hunks são de **2022** e caem em `lj_ccall.c`, `lj_ccallback.c`, `lj_jit.h`, `lj_trace.c`, `lj_mcode.c`, `lj_gdbjit.c` — arquivos que mudaram muito em quatro anos de upstream **e** que a nossa árvore já mexeu. O custo não é escrever o back-end (ele vem pronto), é **rebasar** esses hunks |
| prova | **medido na rodada de toolchain (2026-12-29, §4.1)**: `qemu-loongarch64-static` existe nas duas imagens (7.2.22 no `bookworm`, 10.0.13 no `trixie`), mas o cross compiler **só** no `trixie`: `gcc-loongarch64-linux-gnu` (gcc 14.2.0) mais `libc6-dev-loong64-cross` — o Debian chama o port de `loongarch64` no compilador e de `loong64` na libc, e é por isso que a estimativa não conseguia nem confirmar a existência. No `bookworm` não há nenhum pacote cruzado do port |
| CI | entrada na matriz do job `qemu`, com imagem de contêiner diferente da dos outros dois — é o único dos três que **não** roda no `debian:bookworm` padrão. O custo medido da troca: **um** `container: debian:trixie` naquela entrada e `gcc-loongarch64-linux-gnu libc6-dev-loong64-cross` (141 MB, instalação em 4 s) |
| risco para as arquiteturas atuais | médio: os hunks de rebase são em código compartilhado (`lj_ccall.c`, `lj_ccallback.c`, `lj_trace.c`, `lj_mcode.c`) e vieram de uma árvore de 2022; um rebase errado aqui não quebra o alvo novo, quebra o **x86-64**, que é o que todos os jobs usam |
| custo | **5 a 7 rodadas**: 1 para acertar a toolchain no contêiner — **feita, ver §4.1**: a toolchain é baixada, não construída, então os **+2** de folga não são necessários; 1–2 para rebasar os hunks sobre 2026 e manter a suíte do x86-64 verde (é o critério de aceite que morde); 1 para compilar e rodar sob `qemu-loongarch64`; 1 para CI, docs e release; 1–2 de folga |
| valor | **baixo** — arch minoritária, sem hardware nosso, com o maior custo de rebase dos três |

## 5. Ordem recomendada

| # | passo | valor | risco para a base | custo (rodadas) | por que nesta posição |
|---|-------|-------|-------------------|-----------------|----------------------|
| 1 | **RISC-V 64** | alto | baixo-médio, localizado em `lj_ccall.c`/`lj_jit.h`/`lib_jit.c` | 4–5 | maior valor e patchset mais novo (2026) sobre a `v2.1` corrente: é o que menos rebase pede e o que mais entrega |
| 2 | **s390x** | baixo | o menor em superfície, o maior em confiança (é o único BE) | 3–4 | é o mais barato dos três, mas depende de uma receita de "suíte sob qemu" que o passo 1 vai ter acabado de provar; e um `ppc` que não termina hoje já avisa que BE sob emulador dá trabalho |
| 3 | **LoongArch64** | baixo | médio (rebase em código compartilhado) | 5–7 (+2) | só depois de uma decisão explícita sobre a toolchain fora do `bookworm`; é o mais caro e o de menor valor |

Duas observações que valem mais que a ordem:

1. **Nenhum dos três é "importar a branch".** O patchset útil é o intervalo dos
   commits do porte (22, 13 e 12 commits, respectivamente); o resto da branch é
   sincronização com o upstream, que não temos de importar e **não devemos** —
   é o mesmo critério que já valeu para o item 1 da fila (o MAD), onde só as
   correções com reprodução própria entraram.
2. **Cada porte é uma etapa com release própria**, pelo procedimento vigente, e
   não entra junto de outra coisa (é o que a §8 do inventário já diz). Um porte
   que não termina não deixa dívida escondida: ou vira etapa concluída com job
   verde, ou o trabalho é revertido e a estimativa revista.

### Critério de aceite de cada porte (proposto, para aprovação junto)

* `make` cruzado do zero e `make -C src TARGET_LJARCH=<arch> lj_vm.S` gerando os
  108 `lj_BC_*` da base;
* suíte **inteira** sob o emulador, nos dois modos, como job **bloqueante** — se
  a arquitetura não completar a suíte, o job entra não bloqueante com a mesma
  declaração pública que o `ppc` tem hoje (DEBT-037/DEBT-040), e o porte **não**
  é anunciado como suportado;
* `docs/build.md` §4.3, `docs/architecture.md` e o parágrafo de arquiteturas do
  [`../README.md`](../README.md) atualizados no mesmo commit;
* nenhuma arquitetura existente muda de comportamento: a suíte de `x86-64`,
  `arm64` e `arm` continua verde no mesmo run;
* release no padrão vigente, com nota dizendo o que é suportado e o que é
  "compila e roda sob emulador" — sem prometer hardware que não temos.

## 6. Item 10 — retomar o `luajit-gdb.py`

**O que é.** O depurador de GDB/LLDB do `tarantool/luajit` (`58790750`, arquivo
novo de **685 linhas**, mais a série `gdb:` que o ajusta): `lj-stack`, `lj-tv`,
`lj-bc`, `lj-trace`, leitura da pilha Lua e das traces a partir do processo
vivo.

**Por que foi adiado (29/12).** Não há `gdb` nem `lldb` no ambiente de trabalho
— medido: `command -v gdb lldb gdb-multiarch` não devolve nada. Um porte feito
aqui seria escrito às cegas e só se saberia certo ou errado no CI, no primeiro
run; o dono decidiu adiar em vez de fechar assim.

**O que falta para provar.** Três coisas, e a terceira é a que dá trabalho:

1. **um lugar que rode `gdb`**: um job em `ubuntu-24.04` que instale `gdb`,
   compile a árvore e rode o script em modo `--batch`;
2. **a adaptação ao nosso `lua_State`**: o script lê offsets da estrutura. Esta
   árvore acrescentou, depois da base, os campos de `<close>`
   (`tbcvec`, `ntbc`, `sizetbc`) e os dois `thread.exdata` (`exdata`,
   `exdata2`), além de ter **renumerado opcodes** na etapa 8 (`BC_TBC` movido)
   e trocado o hash da tabela de strings (`hashalg`, semente). O que o script lê
   por offset e por tabela de opcodes tem de ser reescrito com os números de
   **hoje** — é isso, e não o porte, o custo real;
3. **uma prova com resultado fixo**: um roteiro `gdb --batch` com `lj-stack`,
   `lj-tv` e `lj-trace` sobre um programa curto, cuja saída é comparada com um
   arquivo de referência versionado, rodando no CI.

**Custo.** **2 a 3 rodadas**: 1 para portar e ajustar os offsets/opcodes;
1 para o job de CI e o roteiro com saída de referência; 1 de folga.
**Risco para o runtime: zero** — é um script Python e um job; não entra no
binário. **Valor: médio**, e maior do que parece no dia em que um porte falhar
sob `qemu`: com um depurador de VM funcionando, "o guest morreu" deixa de ser o
fim da investigação.

**Recomendação.** Fazer o item 10 **antes** do primeiro porte: é mais barato que
qualquer um dos três, não toca o runtime e é a ferramenta que vai ser usada
quando o porte emperrar no emulador. Ressalva honesta: ele depura a árvore
**nativa**; para depurar o convidado de um porte seria preciso
`gdb-multiarch` mais o `qemu -g`, que é outro escopo e não entra nesta
estimativa.

**Executado (etapa 22), e o que a estimativa errou.** Duas rodadas, dentro do
previsto; o item fechou com a sonda de `test/tools/gdb/`, o job `gdb` e a
ADR-050. Mas duas previsões desta seção não se confirmaram, e uma delas era a que
a estimativa chamava de "o custo real":

* **A renumeração de opcodes não importou.** O texto acima supõe que o script
  ande por tabela de opcodes; o arquivo de `7396a120` **não decodifica opcode
  nenhum**: em `frames()` ele lê o campo `A` da última instrução da moldura para
  saber quantos slots ela desceu, e o campo `A` está no mesmo lugar com qualquer
  numeração. Conferido por leitura e pela sonda, que sai com as molduras certas
  numa árvore cujo `BC_TBC` mudou de número.
* **A quebra real veio de três tabelas de nomes, não de offsets.** O script da
  origem rodava contra a nossa árvore (medido, antes de qualquer alteração) e
  mentia em três pontos: `lj-state` imprimia `LFUNC` para o estado **C** (mapa
  velho de `LJ_VMST_*`), o estado de primeiro registro de traço saía em
  hexadecimal (falta `LJ_TRACE_RECORD_1ST`), e `lj-gc` **morria** com
  `no member named strmask` (a máscara mora em `g->str.mask`). Nenhum offset
  precisou ser reescrito: o script lê tudo por DWARF.
* **Os campos novos não viraram adaptação, viraram comando.** `tbcvec`/`ntbc`/
  `sizetbc` e `exdata`/`exdata2` não têm onde aparecer num script escrito antes
  deles: o `lj-exdata` é comando novo, com o formato dos outros.
* **`lj-bc` e `lj-trace`, citados acima, não existem nesta versão.** Os comandos
  do arquivo portado são `lj-arch`, `lj-state`, `lj-gc`, `lj-stack`, `lj-tv`,
  `lj-str` e `lj-tab`. A lista desta seção veio da descrição da série `gdb:` da
  origem, não do arquivo.

## 7. Consolidado

| item | rodadas | risco para a base | valor | depende de |
|------|---------|-------------------|-------|------------|
| 10 — `luajit-gdb.py` | 2–3 (**feito: 2**) | zero no runtime | médio | só de um job com `gdb` |
| 12a — RISC-V 64 | 4–5 (**feito; custou mais, ver §2**) | baixo-médio | alto | receita de `qemu` do job atual |
| 12b — s390x | 3–4 | baixo em superfície, alto em confiança (BE) | baixo | 12a ter provado a receita |
| 12c — LoongArch64 | 5–7 (+2) | médio (rebase em código compartilhado) | baixo | decisão sobre toolchain fora do `bookworm` |
| **total** | **14–19 (16–21 com a toolchain)** | | | |

**O que não está incluído** nesta estimativa, e por quê: hardware de nenhuma das
três arquiteturas (não temos, e o CI hospedado não oferece); manutenção
continuada dos back-ends novos — cada mudança futura que toque a VM passa a ter
**11** back-ends para conferir em vez de 8, e a nossa árvore já mexe em 7
`vm_*.dasc` com +258/−58 desde a base; e qualquer promessa de desempenho nessas
arquiteturas, que exigiria `make bench` sob emulador — número de emulador não é
número de máquina.

## 8. O que se pede ao dono

Uma decisão por linha, e nada começa antes dela:

1. **item 10**: aprovar 2–3 rodadas agora, ou manter adiado;
2. ~~**item 12a (RISC-V)**: aprovar 4–5 rodadas~~ — **aprovado e executado** na etapa 24;
3. **item 12b (s390x)**: aprovar 3–4 rodadas **depois** do 12a;
4. **item 12c (LoongArch)**: aprovar só a **rodada 1** (toolchain), com a
   decisão de continuar tomada depois de ela dizer se o `trixie` resolve;
5. os critérios de aceite da §5 valem como propostos, ou o dono muda algum
   antes de começar.

### 4.1 A rodada de toolchain (item 12c, passo 0) — medida, sem código

Antes de qualquer linha de porte, a pergunta era uma só: **o alvo pode ser
construído na imagem que o resto do CI usa?** A sonda
[`tools/toolchain/`](../../tools/toolchain/README.md)/`.github/workflows/toolchain.yml`
respondeu com números (run `52513473433`, dois contêineres em paralelo, nenhum
código de porte escrito):

| medida | `debian:bookworm` (a imagem do CI hoje) | `debian:trixie` |
|--------|------------------------------------------|------------------|
| cross compiler | **não existe**: `E: Unable to locate package gcc-loongarch64-linux-gnu`; nenhum pacote `loong64`/`loongarch64` cruzado na lista do `apt-cache` | **existe**: `gcc-loongarch64-linux-gnu` = **gcc 14.2.0** (Debian 14.2.0-19) |
| libc do alvo | — | **`libc6-dev-loong64-cross`** (o compilador é `loongarch64`, a libc é `loong64`: é o nome que a estimativa não tinha) |
| instalação | falha em **0–1 s** | **4 s** |
| tamanho em disco | — | **66 MB** (gcc-cross) + **75 MB** (sysroot) = **141 MB** |
| emulador | `qemu-loongarch64-static` 7.2.22 | `qemu-loongarch64-static` 10.0.13 |
| build cruzado de um `hello` com `floor`/`fmod` | não aplicável | **0 s**, 735 792 B, link **estático** ok |
| o convidado roda | não aplicável | **sim**: `1.000000 1.000000` sob `qemu-loongarch64-static -L` |

O que isso muda na estimativa, com exatidão:

* **a toolchain é baixada, não construída.** Os **+2 rodadas** de folga previstos
  para "toolchain construída em vez de baixada" **não são necessários**;
* **a imagem tem de mudar** — e é o único dos três portes em que isso acontece:
  um `container: debian:trixie` na entrada da matriz, mais os dois pacotes. O
  `bookworm` não tem sequer o compilador para o port;
* o **risco real do 12c continua sendo o rebase**, não a toolchain: hunks de 2022
  em `lj_ccall.c`, `lj_ccallback.c`, `lj_trace.c`, `lj_mcode.c`, com a suíte do
  x86-64 como critério de aceite.

O que **não** foi feito nesta rodada, de propósito: importar os 12 commits
(`3ab86b44^..204f6235`), tocar `lj_ccall.c` ou abrir entrada na matriz. A fila
segue para o `gc` em tabelas (rodada de medição, flag desligada) e para o lote
P2/P3 que corre em paralelo.
