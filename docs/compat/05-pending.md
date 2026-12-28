# 05 — Pendências e próximos passos

Lista viva. Cada item tem dono implícito (a próxima etapa), impacto e o que
destrava. Ordem = ordem de execução.

## Bloqueantes da próxima etapa

Nenhum. O bloqueante de build que existia para `arm`, `arm64` e `ppc` foi
resolvido na etapa 6b (ver "Etapa 6b — registrado").

## Etapa 6b — registrado

- [x] **`ppc`: suíte não executa sob o emulador.** O binário ppc 32 bits é
      construído (geração do `lj_vm.S`, montagem e ligação) e o job de CI roda
      um programa C do próprio sysroot para isolar o problema, mas a suíte
      aborta com `Illegal instruction` na instrução `0xfc17048e` em
      `0x3ef2e850`, dentro de uma função do sysroot (prólogo com `stwu`/`mflr`,
      `stfd f1,0x10(r1)`), com **e sem** o motor JIT, com o modelo de
      CPU padrão e com `-cpu 7450`. O `qemu-ppc-static` do `debian:bookworm` não decodifica essa
      instrução. Falta hardware ppc ou um emulador mais novo para fechar a
      execução; o job `qemu (ppc)` guarda o traço a cada execução e não é
      bloqueante (o *build* é).
- [ ] **`ppc` e `arm` seguem sem o fast path do `UCLO`** e sem validação de
      desempenho; o que existe é correção funcional.
- [x] **Modelo numérico** — `LJ_DUALNUM` ligado em arm/arm64/ppc e desligado no
      x86-64 deste fork. Toda a camada de compatibilidade passou a ler os dois
      subtipos (ADR-021); quem editar `lib_math.c`, `lj_strfmt.c` ou
      `lj_meta.c` não pode voltar a decidir por `tvisnum()`.
- [x] **`arm` e `arm64` no CI** — `multiarch.yml`, com a suíte inteira.

## Concluído na Etapa 1

- [x] `rawlen(v)` e gravação de IR (`recff_rawlen`)
- [x] `table.pack(...)` (com `n`) e `table.unpack`
- [x] `package.searchers` como alias da mesma tabela
- [x] `coroutine.running()` devolvendo `(co, ismain)`
- [x] `debug.getuservalue` / `debug.setuservalue`
- [x] `string.format("%q", x)` numérico recarregável (`1e9999`, `(0/0)`, `3`)
- [x] Flag `LJ_52LIB` separado do `LJ_52` (ver ADR-008)

## Fila de trabalho

### Pendências herdadas da Etapa 1

- [ ] `debug.getlocal(level, -n)` para varargs (5.2) — o `lua_getlocal` deste
      build não trata índice negativo; exige entender o layout do frame
      (`debug_localname`). Adiado: baixo uso, risco desproporcional agora.
- [ ] `table.unpack` honrar `__index` — hoje é alias da `unpack` 5.1 (raw).
      Honrar o metamétodo tira o laço interno do trace compiler; decisão
      registrada como `PARTIAL` na matriz.

### Pós-Etapa 2 (ficou de fora de propósito)

- [ ] `ipairs` honrando `__index` (5.3) — exige editar o fast function do
      iterador nos 7 back-ends; hoje o iterador lê a parte array direto.
- [ ] `__gc` para tabelas (5.2) — risco alto no GC do LuaJIT; ver ADR-010.
- [x] `make bench` criado (`test/tools/bench.lua`) com números no `03-state.md`.

### Etapa 3b — concluída

- [x] `utf8` completa (porte do 5.4.9), com `lax`.
- [x] `string.pack` / `string.unpack` / `string.packsize` (`src/lib_strpack.c`),
      validados byte a byte contra o 5.4.9; PARTIAL só acima de `2^53`.
- [x] `math.random` com semântica inteira da 5.3: `random(0)`, intervalo vazio,
      argumento fracionário, `randomseed(x, y)`.
- [x] Corrigido o gravador de traços de `math.random` (ADR-014): o JIT
      compilava `math.random(0)` como `math.random(1)`.
- [x] Superfície legada restaurada: `math.mod`, `string.gfind`, `table.setn`
      (ADR-012) + `test/cases/legacy_surface.lua` como trava.
## Etapa 6 — pendências registradas (ADR-020)

- [x] **`arm`, `arm64` e `ppc` não geram assembly desde a etapa 4** — resolvido
      na etapa 6b: a linha `|  ||vk = …` das três `.dasc` carregava um *swallow*
      a mais e o DynASM tratava `||vk = …` como instrução. Uma linha por
      arquivo; as seis arquiteturas geram `lj_vm.S`.
- [x] **`BC_TBC`/`BC_UCLO` das arquiteturas não-x86 gerados mas não testados** —
      coberto na etapa 6b pela suíte em arm64 nativo, arm e ppc cruzados, e pelo
      job de CI `multiarch`.
- [ ] **`__close` não pode dar `yield`** no fim normal de escopo: a chamada
      entra na VM por `lj_state_close` (C), e o `yield` bate em
      "attempt to yield across C-call boundary". A referência permite.
      Corrigir pede um caminho de retomada para o fechamento (o mesmo que
      permitiria `__close` yieldable durante unwinding, que nem a 5.4 permite).
- [ ] **`coroutine.close` roda `__close` na thread corrente**, não na coroutine:
      `coroutine.running()` dentro do metamétodo responde a main. Desvio
      declarado, medido contra a 5.4.9; corrigir exige trocar de thread dentro
      de `lj_state_closetbcthread()` (resume interno), com o custo de um
      `lj_vm_resume` no caminho de `coroutine.close`.
- [ ] **`<close>` desabilita tail call e gravação de traço** na função que o
      declara (ADR-020): a função roda no interpretador. Otimização possível:
      ensinar o gravador a tratar `BC_TBC`/`BC_UCLO` com pendências, ou pelo
      menos não abortar o traço quando a variável já foi fechada na mesma
      gravação.
- [ ] **Fast path do `UCLO` só existe em x86/x64.** Nas demais arquiteturas o
      `UCLO` chama `lj_state_close` sempre (duas cargas + chamada por saída de
      escopo). Voltar ao teste `openupval == 0 && ntbc == 0` ali assim que
      essas arquiteturas voltarem a gerar assembly.

## Etapa 5 — pendências registradas (ADR-019)

- [x] ~~`coroutine.close` não executa variáveis a-fechar~~ — resolvido na etapa 6:
      `lj_state_closetbcthread()` (chamada por `coroutine_close`) fecha os
      pendentes e devolve `false, erro` quando um `__close` falha.
- [ ] **Interruptor do `warn` é por processo** (`static int` em `lib_base.c`).
      Para um embedder com vários `lua_State` isso diverge da referência, onde o
      estado é por estado. Resolver exige um campo no `global_State` (ABI) —
      registrado, não feito.
- [ ] **`debug.setcstacklimit` é stub**: valida e responde `200` sem efeito,
      como a 5.4.3+. Um limite de pilha C configurável de verdade exigiria
      contabilidade nova no `lj_state.c`.
- [ ] **`collectgarbage("generational")` é PARTIAL**: aceito, mas o coletor é
      único e incremental; não há modo geracional para escolher. A resposta é
      sempre `"incremental"`.
- [ ] **`debug.getinfo().istailcall`** continua ausente (`LUA54-ISTAILCALL`):
      o campo precisa ser rastreado pelo frame a partir do `lj_debug.c`, o que
      é escopo da etapa 8/9.
- [ ] **`for` com controle read-only** mudou de etapa: vai com os atributos da
      5.5 (etapa 7), por tocar o parser do mesmo jeito.

### Armadilhas encontradas nesta etapa (para quem repetir)

* `lj_strfmt_obj()` também é chamado por `lj_strfmt_pushvf()`, que já está
  segurando `G(L)->tmpbuf`. Qualquer string nova ali precisa de um `SBuf`
  próprio (`lj_buf_init` + `lj_buf_free`), nunca de `lj_buf_tmp_()`.
* `lj_tab_getstr()` sem `#include "lj_tab.h"` compila com *warning* de declaração
  implícita e devolve `int`: o ponteiro é truncado e o processo morre ao ler o
  valor. Foi exatamente o que aconteceu com a primeira versão do `__name`.

## Etapa 4 — pendências registradas

- [ ] **`ipairs` honrando `__index`** (herdado da Etapa 2, tentado na 4 e
      revertido). Diagnóstico para quem pegar: `ipairs_aux` é uma fast function
      em assembly (`|.ffunc_2 ipairs_aux` em cada backend) e atualmente devolve
      nil direto quando a busca crua falha. A tentativa foi, com a tabela tendo
      metatabela, desviar para o fallback em C (`LJLIB_ASM` body) e resolver
      `__index` ali com `lua_gettable`. Resultado: segfault reproduzível em
      qualquer tabela com metatabela, inclusive uma metatabela vazia, e o
      corpo em C nunca era alcançado nas execuções observadas — sinal de que o
      frame de fast function não estava sendo passado como o corpo esperava
      (`->fff_res` coloca os resultados abaixo da área de argumentos). Um
      caminho mais seguro, para a próxima tentativa: implementar o desvio no
      próprio assembly (checar `metatable` e chamar o corpo C) mantendo o
      contrato de resultados, e manter `LJLIB_ASM` (o `FF_NUM_ASMFUNC` de
      `lj_dispatch.h` precisa acompanhar qualquer mudança de ASM para C).
- [ ] **Handlers de `BC_IDIV*` não verificados em hardware** fora de x86-64. Nos
      cinco backends restantes o handler é um salto para o caminho de
      metamétodo já existente (`ins_arithfallback` em ARM/ARM64, `->vmeta_arith`
      em MIPS, `->vmeta_arith_*` em PPC); o padrão é o mesmo usado por `BC_POW`
      e `BC_MOD`, mas só x64 foi compilado e testado aqui.
- [ ] **`//` em cdata** (`7LL // 2LL`): hoje levanta
      `attempt to perform arithmetic on a cdata value`, porque o `__idiv` do
      FFI não existe. Implementar exige um `CCHARITH` novo em `lj_carith.c`
      (divisão inteira com sinal e sem sinal, 64 bits).
- [ ] **`math.maxinteger`/`math.mininteger`**: deliberadamente ausentes (ADR-017);
      anunciar `2^53-1` como máximo quebraria comparações feitas contra a
      referência.
- [ ] **Caminho rápido de `//` no interpretador**: hoje todo `BC_IDIV*` passa
      por `lj_meta_arith`. Se aparecer carga interpretada com `//` em laço
      quente, o padrão a copiar é `ins_arith divsd` + piso (`roundsd` em SSE4.1,
      `vm_floor` nos demais backends).

### Etapa 3 original (referência)

- [ ] `src/lib_utf8.c` portado de `lutf8lib.c` (5.4.9).
- [ ] `string.pack/unpack/packsize` portados de `lstrlib.c` (5.4.9).
- [ ] `math.random(m, n)` inteiro e `math.randomseed` com duas sementes.
- [ ] Testes derivados de `testes/utf8.lua` e `testes/strings.lua` do Lua.

### Etapa 4 — aritmética 5.3

- [ ] Opcode `BC_IDIV*` + `MM_idiv` + fold de constantes.
- [ ] Gravação de IR (`IR_DIV` + `FPMATH_FLOOR`) para `//` poder ser compilado.
- [ ] `math.type`, `math.tointeger`, `math.ult`, `math.maxinteger/mininteger`.
- [ ] Bit a bit recusando floats com parte fracionária (com decisão registrada
      sobre o truncamento silencioso atual).
- [ ] Verificar os 7 back-ends (`vm_*.dasc`) — x64 testável aqui, os demais
      apenas por revisão; registrar em "Riscos abertos".

### Etapas 5 a 8

Ver [`02-plan.md`](02-plan.md). Resumo: biblioteca 5.4, linguagem 5.4
(`<close>`), linguagem 5.5, C API.

## Riscos abertos

| risco | impacto | mitigação atual |
|-------|---------|-----------------|
| back-ends não-x64 sem hardware de teste | `//` pode quebrar em ARM/MIPS/PPC | implementação espelha o cluster aritmético existente; marcado como não verificado |
| mudança de bytecode invalida `string.dump` antigo | chunks pré-compilados deixam de carregar | versão do dump em `lj_bcdump.h`; documentar no release notes |
| `math.type` é aproximação (ADR-002) | código que distingue `3` de `3.0` se confunde | desvio documentado e testado (`PARTIAL` na matriz) |
| `__gc` para tabelas pode custar GC | latência em cargas com muitas tabelas | medir antes de aceitar; alternativa é manter desvio |
| suíte é nova e pode ter pontos cegos | regressão escapar | cresce a cada etapa; roda em JIT on/off |

## Pendências de estilo e documentação (diretriz permanente)

* [x] `docs/compat/06-style.md` criado, com as diretrizes e **onde já foram
      aplicadas** e **onde ainda faltam** (`lj_*.c` do núcleo, `vm_*.dasc`,
      bibliotecas não tocadas, testes antigos, `doc/`).
* [ ] Normalizar cada arquivo do núcleo **ao tocá-lo** (Etapas 4 a 9).
* [ ] Perfil de formatação automatizado (`astyle`/`clang-format` no padrão
      K&R do LuaJIT) — pendente porque o upstream não mantém um e inventar
      agora reformataria a árvore inteira de uma vez.
* [ ] Revisão oportunista dos testes escritos antes da diretriz
      (`test/cases/regression/*`, `52_*.lua`): cabeçalhos mais completos.

## Pendências descobertas nas etapas 1, 2 e 3b

0b. Argumentos de `math.random` fora do contrato em código **compilado**: as
   guardas da Etapa 3b cobrem fração, intervalo vazio e `m == 0`. Se uma etapa
   futura mudar de novo a semântica de uma fast function, a guarda
   correspondente no gravador entra junto — senão o JIT fica com a semântica
   antiga (ADR-014).
0c. `string.packsize`/`string.pack` de `i16`/`I16` acima de `2^63` só é exato
   até `2^53`, como todo inteiro neste runtime (ADR-013).
0. `utf8.charpattern` não casa byte NUL (motor de padrões 5.1): usar `utf8.len`
   ou `utf8.codepoint` para dados binários; corrigir exigiria tornar o motor de
   padrões "length aware" (5.2), fora do escopo desta fase.
1. `#cdata` falha neste snapshot, inclusive para VLAs (`ffi.new("int[?]", 4)`),
   embora o upstream suporte VLA. Pré-existente, registrado como
   `PENDING-CDATA-LEN`. `lj_meta_lookup` não encontra o `__len` do cdata.
2. `debug.getlocal(level, -n)` (varargs) não implementado.
3. `table.unpack` não honra `__index` (alias da `unpack` 5.1, raw).
4. `debug.setuservalue` aceita apenas tabela (armazena o ambiente).
5. `__call` em cadeia quebra em 7 níveis neste build.

## Dívidas técnicas conhecidas no snapshot base

1. Operadores bit a bit são 32 bits e sem metamétodos — inconsistente com a
   5.3 e com o próprio `bit` library do LuaJIT.
2. Cadeia de `__call` limitada a 7 neste build (5.5 permite 15).
3. `coroutine.wrap` sobre corrotina morta só erra na segunda chamada.
4. `string.rep` com contagem negativa devolve string vazia silenciosamente.
5. `debug.getinfo(f, "u").nparams` existe, mas `params` (nome 5.1) não — código
   antigo que usa `params` recebe `nil`.
