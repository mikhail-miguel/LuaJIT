# DEBT-063 / upstream #1565 — estimativa das duas opções de ancoragem

Estimativa pedida pelo dono **antes** de qualquer código: a cópia de struct que
a ABI passa por referência não tem referência de lugar nenhum, e a correção pode
seguir dois desenhos — âncora no `lua_State` ou âncora na pilha da chamada. Este
documento mede os dois e recomenda um, com o que ainda falta medir.

Nada aqui foi implementado. Todos os números vêm do código desta árvore
(`b82d612` + etapas 24 a 29), medidos como se diz em cada linha.

## 1. O defeito, no ponto exato

`ccall_set_args()` (`src/lj_ccall.c`), macro `CCALL_HANDLE_STRUCTARG`:

```c
/* arm64 SysV, linha 328 */
#define CCALL_HANDLE_STRUCTARG \
  unsigned int cl = ccall_classify_struct(cts, d); \
  if (cl == 0) {  /* Pass struct by reference. */ \
    rp = cdataptr(lj_cdata_new(cts, did, sz)); \
    sz = CTSIZE_PTR; \
  } else if (cl > 1) { ... }
```

`lj_cdata_new()` devolve um objeto do GC que **ninguém referencia**: não está na
pilha de valores do Lua, não está em tabela, não é campo de outro objeto. A cópia
do valor para dentro dele vem depois (`lj_cconv_ct_tv()`), e o ponteiro vai como
argumento. Se o chamado reentrar no Lua (`callback()` da sonda) e o GC rodar, o
objeto é coletado enquanto o C ainda o lê — 100 de 100 chamadas na sonda 1565.

O mesmo trecho existe em **cinco** convenções, com o mesmo formato:

| arquitetura | linha | quando cai em `rp` |
|---|---|---|
| Windows x64 | 116, 123 | struct que não cabe em registrador |
| arm64 SysV | 331 | struct não-HFA ou com mais de 16 bytes |
| ppc | 388 | struct que não é POD ou maior que 16 bytes |
| RISC-V 64 | 643, 682 | struct por memória e variante de `struct` em registrador |
| s390x | 788, 795 | idem, no alvo big-endian |

O x64 SysV **não** tem o defeito: lá a struct por valor vai para `cc->stack`
(`ccall_struct_arg()`), que é memória do próprio frame da chamada. É o precedente
que a opção B aproveita.

## 2. O que a correção tem de garantir

| requisito | por quê |
|---|---|
| **R1. a cópia vive até o retorno da chamada** | é o defeito |
| **R2. chamada aninhada** | o `callback` pode chamar outra função C que também passe struct por referência; duas cópias vivas ao mesmo tempo |
| **R3. erro no meio** | se o callback der `error()`, o `longjmp` sobe; a âncora não pode virar lixo nem vazar para sempre |
| **R4. custo por chamada** | `ffi` é caminho quente; nada de alocar por argumento além do que já aloca |
| **R5. os cinco alvos** | a macro é por arquitetura; a âncora tem de ser no ponto comum (`ccall_set_args`) |
| **R6. GC** | se a âncora for um campo de objeto do GC, precisa de barreira e de marcação |

## 3. Opção A — âncora no `lua_State`

**Desenho.** Um campo novo em `struct lua_State` (`src/lj_obj.h`), `GCRef
ccall_ref`, apontando para o cdata da última cópia; `setgcref` mais
`lj_gc_objbarrier()` em `ccall_set_args()`; `setgcrefnull()` na criação da
thread (`lj_state_new()`) e limpeza no fim de `lj_ccall_func()`; marcação em
`lj_gc.c` (o `lua_State` já é marcado campo a campo).

**Números medidos** (`gcc -I src`, `sizeof` e `offsetof` do próprio header):

| medida | valor |
|---|---|
| `sizeof(lua_State)` hoje | **128 B** |
| `sizeof(GCRef)` | 8 B |
| depois do campo | **136 B**, ou 144 B se o alinhamento empurrar o fim do struct |
| custo fixo | **+8 B por thread**, para sempre, mesmo sem FFI |
| escritas por argumento por referência | 1 (`setgcref`) + 1 (`gc_mark` do objeto âncora) + 1 (limpeza) |
| arquivos tocados | `lj_obj.h`, `lj_state.c`, `lj_gc.c`, `lj_ccall.c` |
| linhas estimadas | **35 a 45** |

**O problema que decide contra.** Um campo único **não atende R2**: a segunda
chamada sobrescreve a âncora da primeira, e a primeira cópia volta a ficar solta.
Para atender R2 o campo tem de virar pilha — lista encadeada (o `GCcdata` não
tem campo livre para o elo), tabela por chamada (uma alocação a mais por
chamada, contra R4) ou vetor de tamanho fixo no `lua_State` (custo fixo por
thread e limite novo). Qualquer uma das três custa mais que a opção B e mexe em
mais arquivos.

**R3 também fica pior.** No erro, o `lua_State` sobrevive: o campo continua
apontando para o cdata, que fica vivo para sempre até a próxima chamada. Não
corrompe, mas vaza — e o vazamento é do tamanho da struct.

## 4. Opção B — âncora na pilha da chamada

Duas variantes, ambas sem campo novo em `lua_State`.

### B1 — empurrar o cdata na pilha de valores do Lua

**Desenho.** Em `ccall_set_args()`, depois de `lj_cdata_new()`, empurrar o objeto
na pilha (`setcdataV(L, L->top++, cd)`), exatamente o que a struct de **retorno**
já faz duas telas acima ("Preallocate cdata object and anchor it after
arguments"); guardar `TValue *otop = L->top` em `lj_ccall_func()` e restaurar no
fim.

| medida | valor |
|---|---|
| custo fixo | **0 B** |
| custo por argumento por referência | 1 slot de 8 B na pilha do Lua + 1 escrita em `L->top` |
| custo por chamada | 1 escrita (restauração de `L->top`) |
| `sizeof(TValue)` | 8 B |
| margem livre hoje | `LJ_STACK_EXTRA` = **8 slots** acima de `L->top` |
| arquivos tocados | `lj_ccall.c` (o `rp` e o índice do retorno) e, se preciso, `lj_state.c`/`lj_ccall.h` |
| linhas estimadas | **20 a 30** |

**Três pontos de integração, todos conhecidos:**

1. **O retorno deixa de estar no topo.** `ccall_get_results()` usa
   `cdataV(L->top-1)` ("Return cdata object which is already on top of stack").
   Com as cópias empurradas acima, o topo é a última cópia. Ou o `CCallState`
   ganha um `TValue *retv` (8 B, o struct já tem 448 B) ou o retorno é movido
   para o topo no fim.
2. **Margem de pilha.** Até 8 slots (8 argumentos por referência) cabem em
   `LJ_STACK_EXTRA`; acima disso é `lj_state_checkstack()`, que **realoca e move**
   a pilha e invalida `o`, `top` e `dp` — o mesmo motivo pelo qual `tbcvec`
   guarda offsets e não ponteiros. A preparação dos argumentos teria de ser
   refeita por índice ou a reserva feita de uma vez, antes do laço, com o
   número de argumentos conhecido (`narg`).
3. **`gcsteps`.** Hoje já há `gcsteps++` para cada `rp`; empurrar o objeto não
   muda a contagem. O que muda é que a coleta pode acontecer **durante** a
   chamada sem derrubar a cópia.

**R2 e R3 saem de graça:** cada chamada empurra os seus slots, e o `longjmp`
restaura `L->top` do frame, levando as âncoras junto. Nada vaza.

### B2 — copiar para a stack do próprio `CCallState`

**Desenho.** Não alocar cdata nenhum: copiar o valor para um buffer dentro do
`CCallState` (o mesmo caminho que o x64 SysV já usa com `cc->stack`), passando o
ponteiro desse buffer. Não há objeto do GC, logo não há âncora a manter.

| medida | valor |
|---|---|
| custo fixo | bytes na stack do C, somados a `sizeof(CCallState)` = **448 B** |
| limite atual de `cc->stack` | `CCALL_SIZE_STACK` = 31 × 8 = **248 B** |
| custo por chamada | cópia da struct (já acontece hoje) e zero objeto novo no GC |
| arquivos tocados | `lj_ccall.h` (buffer e limite) e `lj_ccall.c` |
| linhas estimadas | **30 a 40** |

**A desvantagem é funcional, não de custo.** Hoje o tamanho da struct por
referência é ilimitado (o cdata é alocado no heap); um buffer fixo impõe um teto
e devolve `LJ_ERR_FFI_NYICALL` acima dele. Um teto de 248 B divide espaço com os
argumentos que vão na pilha; subir para 1 KB soma 1 KB à stack de **toda**
chamada FFI, o que é caro para uma correção de defeito. B2 é uma otimização
possível **depois** de B1, e não o passo 1.

## 5. Comparação

| critério | A — campo no `lua_State` | B1 — pilha do Lua | B2 — stack do `CCallState` |
|---|---|---|---|
| custo fixo por thread | **+8 B** (128 → 136/144) | 0 | 0 (mais bytes na stack do C por chamada) |
| custo por argumento por referência | 3 escritas | 2 escritas (slot + `top`) | 0 escritas de âncora |
| R1 cópia viva | sim | sim | sim |
| R2 chamada aninhada | **não**, sem virar pilha | sim, natural | sim, natural |
| R3 erro no meio | **vaza** até a próxima chamada | limpo pelo `longjmp` | limpo (memória do frame) |
| R5 cinco alvos | um ponto comum, mas com marcação por alvo | um ponto comum | um ponto comum |
| limite novo | nenhum | nenhum | **sim** (regressão a declarar) |
| arquivos tocados | 4 | 2 | 2 |
| linhas estimadas | 35–45 | 20–30 | 30–40 |
| risco principal | aninhamento e vazamento no erro | margem de pilha / realocação | teto de tamanho |

## 6. Recomendação

**B1** como passo 1: é a única que atende os seis requisitos sem custo fixo por
thread, reaproveita o mecanismo que o retorno já usa e deixa o `longjmp` limpar
sozinho. O ponto de integração caro é a margem de pilha — e ele se resolve
reservando os slots de uma vez, antes do laço, com o número de argumentos já
conhecido, sem `lj_state_checkstack()` no meio.

**B2** fica registrada como passo 2, para o dia em que uma medição mostrar que o
cdata por argumento por referência pesa no GC; hoje ela custa um teto novo, e
regressão declarada por conveniência de desenho é o que a etapa 26 recusou fazer
(ADR-056).

**A** não se sustenta: atende R1 e não atende R2 nem R3 sem virar pilha, e o
custo fixo por thread é pago por todo programa, inclusive os que não usam FFI.

## 7. As três medições, feitas (etapa 30)

O dono aprovou a opção B1 e exigiu as três medições **antes** da ADR. Elas foram
feitas com o build arm64 local (musl estático sob qemu) e com as funções da sonda
linkadas no próprio binário — o build estático não carrega `.so`, e sem isso não
haveria como exercitar a ABI afetada fora do CI.

**1. Margem real de pilha** (`maxstack - top` no ponto de `ccall_set_args()`):

| alvo | chamada | frames Lua | margem (slots) |
|---|---|---|---|
| x86-64 | `f3` — 3 structs de 64 B | 0 / 1 / 10 | 77 / 65 / **25** |
| x86-64 | `f3` | 50 / 200 | 207 / 63 |
| x86-64 | `small3` — 3 inteiros | 0 / 200 | 863 / 63 |
| arm64 | `inner` — 1 struct por referência (`rp=1`) | 0 / 10 / 50 | 53 / 127 / 195 |

Mínimo medido: **25 slots**; a garantia de projeto é `LJ_STACK_EXTRA` = 8. A
reserva de `nargs + 1` feita antes do laço cobre os dois números, e é ela que
entrou no código.

**2. Tempo** (arm64 sob qemu, melhor de 5 execuções de 200 000 chamadas de uma
função com struct por referência):

| versão | ns/chamada |
|---|---|
| antes da correção | **782–784** |
| depois | **792–799** |

~1,3%, dentro do ruído de uma das execuções (uma deu 644 ns). A primeira versão
media **+68 ns** e o custo não era do mecanismo: era `ctype_rawchild()` no
caminho quente de `lj_ccall_func()`, que virou parâmetro de saída de
`ccall_set_args()`. O número fica registrado porque é a diferença entre "a
medição aprovou o desenho" e "a medição aprovou o meu primeiro rascunho".

**3. Chamada aninhada** — o caso que separa A de B1: o callback faz outra
chamada FFI com struct por referência, e duas cópias vivem ao mesmo tempo.

| versão | externas que mudaram | internas que mudaram |
|---|---|---|
| antes da correção | **100 de 100** | 0 de 100 |
| depois | **0 de 100** | 0 de 100 |

A linha "100 de 100" é a prova de que a opção A (campo único) teria falhado
exatamente aqui: a cópia de dentro, alocada depois, é a que sobrevive.

**Onde isso ficou provado fora do build local.** A `1565n` entrou no gate
(`GATE="1551 1560 1562 1563 1564 1565 1565n"`) e roda no `arm64-native` do
`multiarch.yml`, que é o único lugar com a ABI afetada de verdade. Run
`52543340615` (commit `84927bd`), job `arm64-native`:

```
1565n  verdict: PASS  as duas cópias sobreviveram ao callback em 100 chamadas
1565   verdict: PASS  nenhuma das 100 chamadas viu o argumento mudar
```

Antes disso a `1565n` rodava e passava, mas o `verdict` **não saía nas
anotações**: o passo filtrava as linhas com `^[0-9][0-9][0-9][0-9] `, e um nome
de cinco caracteres (`1565n`) não casa com quatro dígitos. O resumo do job tinha
a prova e o caminho de leitura deste ambiente não. Corrigido para
`^[0-9][0-9][0-9][0-9][a-z]* ` nos quatro pontos (verdict e blocos `diag:`/`pack:`
dos dois jobs com sondas) — sonda cujo veredito não se lê não é sonda.

## 7b. O que faltava medir antes de implementar (texto original)

1. **Margem de pilha de verdade.** Quantos slots livres `L->maxstack - L->top`
   tem no ponto em que `ccall_set_args()` roda, para uma chamada com 1 e com 8
   structs por referência (a sonda 1565 usa 1 struct de 64 B). Isso decide se a
   reserva antecipada é obrigatória ou se `LJ_STACK_EXTRA` basta.
2. **Custo de tempo.** `ffi` de chamada com struct por referência num laço, antes
   e depois de B1, no arm64 local sob qemu e no x86-64 nativo (onde a correção é
   sem efeito e serve de controle): o esperado é diferença dentro do ruído, e é
   preciso medir para poder declarar isso.
3. **Aninhamento.** Uma sonda nova em que o `callback` faz outra chamada FFI com
   struct por referência: hoje falha do mesmo jeito que a 1565; depois de B1 tem
   de passar, e é ela que separa A de B1 de forma decisiva.
4. **Windows x64.** Sem runner, fica declarado sem verificação, como o
   DEBT-063 já previa.

## 8. Como isto entra no processo

- O **DEBT-063** continua aberto, com prioridade P2 e a estimativa como prova de
  que a decisão de desenho foi tomada com número, não com preferência.
- A **ADR** de implementação (a próxima livre, ADR-059) só nasce com B1
  escolhida **e** as três medições acima feitas.
- A triagem (`08-upstream-triage.md` §4) aponta para cá; o issue do upstream
  (#1565) segue aberto e a correção é deste fork.
