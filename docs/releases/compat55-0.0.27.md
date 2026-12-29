# LuaJIT 2.1 compat55-0.0.27: compatibilidade parcial com Lua 5.5

Vigésima sétima release de compatibilidade deste fork, e a **segunda que sai
sozinha, fora do ciclo**, para entregar uma correção de runtime. O `v2.1` corrompe
dados quando uma struct grande atravessa a fronteira do FFI num alvo que a passa
**por referência** — arm64, Windows x64, ppc, RISC-V 64 e s390x. A cópia que o
`ccall_set_args()` fazia não tinha referência de lugar nenhum, então o GC podia
coletá-la enquanto o C ainda a lia (upstream [#1565]).

A correção ancora a cópia na **pilha de valores do Lua**, o mesmo mecanismo que a
struct de resultado já usava, e a decisão de desenho foi tomada **antes** do
código, com três medições publicadas: margem real de pilha, tempo por chamada e o
caso de duas cópias vivas ao mesmo tempo.

* **Commit exato da base herdada do LuaJIT: `b82d612`** (branch `v2.1`,
  intocada). A diferença entre as duas é `git log b82d612..refs/tags/v2.1-compat55`.
* Esta página **não repete o próprio SHA**: o corpo da release nasce do arquivo
  do commit tagueado, e um número que só existe depois desse commit entraria
  como marcador (a armadilha da `0.0.24`, em
  [`../operations.md`](../operations.md) §4). O commit desta tag, o id do run e
  o estado das referências ficam no índice,
  [`README.md`](README.md) §"Estado da publicação", medidos com `git ls-remote`
  depois do run verde.
* Referências no fechamento da `0.0.26`, medidas antes desta release:

  | ref | valor | avança nesta release? |
  |-----|-------|-----------------------|
  | `refs/heads/v2.1` | `b82d612` | **não**, e não deve |
  | `refs/heads/v2.1-compat55` | `1ef0c0d` | **não** — sessão de trabalho só escreve na própria branch (ADR-053) |
  | `refs/tags/v2.1-compat55` | `3bd5c75` (a `0.0.25`) | **não**: release de correção não é degrau de compatibilidade, como na `0.0.26` |
  | `refs/tags/v2.1-compat55-0.0.26` | `9bec3a6` | não: tag de release não se move |

* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.
* Suíte: **417 casos, 834 execuções** (JIT ligado + desligado) no x86-64, em 48
  arquivos. Em **cinco** alvos: x86-64 nativo (826 verdes, 8 pulos), arm64 nativo,
  arm 32 bits, RISC-V 64 e s390x sob qemu. Matriz **89 verificações — 61 OK,
  6 partial, 22 absent**, inalterada. Catálogo **66 itens — 8 abertos, 58
  fechados**, nenhum P1 aberto.

## O que muda comportamento

**1. A cópia de struct que a ABI passa por referência passa a ser ancorada até o
fim da chamada (`src/lj_ccall.c`, ADR-059).** É a única mudança de comportamento,
e ela só aparece onde a ABI passa struct por referência.

O defeito: `ccall_set_args()` fazia

```c
rp = cdataptr(lj_cdata_new(cts, did, sz));
```

e passava esse ponteiro ao C. A cópia não estava na pilha de valores, nem em
tabela, nem em campo de outro objeto — nada a referenciava. Se o chamado
reentrasse no Lua (um callback) e o GC rodasse, a cópia era coletada enquanto o C
ainda a usava; a próxima alocação do mesmo tamanho reusava o endereço e o
argumento mudava no meio da chamada. Medido no arm64 local: **100 de 100**
chamadas com o argumento mudado.

A correção: `ccall_refcopy()` aloca a cópia **e a empurra na pilha de valores**
com o mesmo `setcdataV(L, L->top++, cd)` que a struct de resultado já usava duas
telas acima no mesmo arquivo. As oito ocorrências nas cinco convenções passam a
chamar essa função, `ccall_set_args()` reserva `nargs + 1` slots com
`lj_state_checkstack()` antes de capturar `top` (a reserva pode mover a pilha),
`lj_ccall_func()` guarda o slot do resultado e restaura `L->top` no fim, e
`ccall_get_results()` recebe esse slot em vez de usar `L->top-1` — que passaria a
ser a última cópia.

**2. As três medições que vieram antes do código.** Publicadas em
[`../audit/debt063-estimate.md`](../audit/debt063-estimate.md) §7:

| medição | antes | depois |
|---|---|---|
| margem real de pilha no ponto da chamada | — | mínimo **25 slots** (x86-64, 3 structs de 64 B, 10 frames Lua) contra a garantia de projeto de 8; 53 no arm64 |
| tempo por chamada (arm64 sob qemu, melhor de 5 execuções de 200 000) | 782–784 ns | 792–799 ns (~1,3%, dentro do ruído) |
| duas cópias vivas ao mesmo tempo (sonda nova) | **100 de 100** externas mudadas | **0 e 0** |

A medição de tempo tem uma lição registrada: a primeira versão da correção media
**+68 ns** e o custo não era do mecanismo — era um `ctype_rawchild()` no caminho
quente, que virou parâmetro de saída de `ccall_set_args()`.

**3. Onde o defeito veio.** Não é do fork: o `ccall_set_args()` do `v2.1`
(`b82d612`) tem a mesma alocação sem âncora, nas mesmas cinco convenções. O
issue do upstream segue **aberto**; a correção é deste fork e é candidata a
relato junto com a sonda que separa as duas opções de desenho.

**4. No x86-64 SysV nada muda de comportamento.** Ele não passa struct por
referência — copia para `cc->stack`, memória do próprio frame —, então nenhuma
cópia nova aparece. As 834 execuções nativas seguem as mesmas. Nenhuma função de
API, palavra-chave ou formato de bytecode muda, então esta release **não** mexe
em `BCDUMP_VERSION`.

## O que entra sem mudar comportamento

* `test/tools/upstream/1565_nested_ref.lua` e as duas funções novas em
  `1565_struct_ref.c`: a sonda em que o callback faz **outra** chamada FFI com
  struct por referência, deixando duas cópias vivas. É ela que separa a âncora na
  pilha de uma âncora única no `lua_State` — a opção recusada na estimativa, que
  teria sobrescrito a âncora de fora com a de dentro.
* **O gate cresce e passa a compilar no modo `--gate`.** `GATE="1551 1560 1562
  1563 1564 1565 1565n"`: entram a **1562** (corrigida na `0.0.26`, que faltava
  no gate por esquecimento da etapa 29) e as duas sondas do #1565. E o `run.sh`
  passou a compilar a biblioteca da 1565 **também** no modo `--gate` — antes o
  `--gate` pulava a sonda por não compilar, o que fazia o gate não provar nada.
* ADR-059 (a decisão, com as três medições e o critério de reabertura), o §7 da
  estimativa preenchido e a etapa 30 em
  [`../compat/03-state.md`](../compat/03-state.md).

## O que fica declarado em aberto

* **O Windows x64 fica sem verificação.** A ABI afetada existe lá e a correção é
  a mesma, mas não há runner: declarado, não testemunhado.
* **O DEBT-067** (P2) continua aberto: é a raiz do #1562, a cópia de slot que
  atravessa o LOOP sem o `CONV` do tipo do uso. A correção do `0.0.26` defende o
  back-end arm64; o IR continua saindo mal tipado, e mexer nele exige rodada
  medida nos quatro alvos com JIT.
* **O #1562 segue aberto no upstream** (issue de 2026-12-20), com a correção
  local testemunhada pela sonda 1562 no gate e pelo caso
  `regression/22_arm64_int_aload_fp.lua`.
* **A fila do dono** segue com o **porte LoongArch** (importando somente os
  commits do porte, com suíte sob emulador no CI e caso de FFI) e depois o
  **`__gc` em tabelas**, com rodada de medição e a flag desligada antes de mudar
  comportamento. A ferramenta de minificação fica para depois, por decisão do
  dono.
