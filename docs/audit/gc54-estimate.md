# `__gc` em tabelas — medição antes do código (fila do dono, depois do item 12c)

Documento de **medição**, escrito antes da implementação e com a flag de
comportamento **desligada**, como o dono pediu. Ele não muda nada na árvore: diz
o que existe hoje, o que a mudança toca, quantos bytes e quantos nanossegundos
ela custa nas duas pontas (o `setmetatable` e o ciclo do GC), e o que só pode ser
medido depois do código.

## 1. O que existe hoje

| item | estado medido |
|---|---|
| comportamento | `setmetatable({}, {__gc = f})` **não** agenda finalização: o `__gc` nunca roda |
| código | `src/lj_gc.c` — `lj_gc_separateudata()` trata `~LJ_TUDATA` e `~LJ_TCDATA`; `gc_finalize()` só sabe devolver userdata e cdata à lista |
| catálogo | **DEBT-033**, fechado na etapa 9 pela **ADR-010** com a recomendação "manter, documentar que só userdata/cdata finalizam" |
| matriz | `LUA52-__gc-table` = **ABSENT** (uma das 22 ausências), medida no build padrão |
| suíte | um único ponto toca o assunto, e ele **pina o comportamento 5.1**: `test/cases/regression/02_metamethods.lua:120`, com o comentário `BEHAVIOUR-PIN(5.2)` |
| semântica | `docs/semantics.md` §5 lista `__gc` em tabela como ausência da 5.2, apontando o DEBT-033 |

Ligar a mudança **sem** flag mudaria o resultado desse caso e a matriz de uma vez;
por isso a implementação entra atrás de flag, e este documento é a rodada de
medição que o dono aprovou antes dela.

## 2. O que a mudança toca, e por que o desenho é barato

O caminho caro seria procurar `__gc` no metatable de **toda** tabela varrível a
cada ciclo. Não é preciso: a referência (5.2+) marca a tabela **no momento em que
ela ganha um metatable com `__gc`** (`luaC_checkfinalizer`), e o GC só consulta
um bit. Isso muda o custo de lugar — sai do ciclo, entra no `setmetatable`.

| ponto | o que muda | custo |
|---|---|---|
| `lj_api.c` (`lua_setmetatable`) | se o metatable tem `__gc`, marcar a tabela | **1 busca de metamétodo**, só nesse `setmetatable` |
| bit de marcação | `GCtab.marked` bit **0x80** | **0 byte** por tabela |
| `lj_gc_separateudata()` | aceitar `~LJ_TTAB` marcada, como já aceita udata/cdata | **1 teste de bit** por objeto branco, dentro do laço que já existe |
| `gc_finalize()` | devolver a tabela à lista e chamar o `__gc` do metatable | igual ao caminho de userdata, que já existe |
| lista de finalizáveis | **não** é a mesma — ver a correção da §2.1 | **0 B** por tabela comum, ~40 B por tabela *com* `__gc` |

### 2.1 A correção que a medição trouxe: o laço de `lj_gc_separateudata()` não vê tabelas

A linha "a mesma lista" da primeira versão desta estimativa estava **errada**, e a
instrumentação temporária de `lj_gc_separateudata()` mostrou por quê: com
200 000 tabelas vivas, o laço foi chamado 8 vezes e viu **32 objetos, todos
userdata/cdata** (`tab=0`). O motivo está no código:

| fato | onde |
|---|---|
| userdata e cdata nascem encadeados em `mainthread(g)->nextgc` | `src/lj_udata.c:27`, `src/lj_cdata.c` |
| o laço de separação começa exatamente em `mainthread(g)->nextgc` | `src/lj_gc.c:146` |
| tabela nasce em `g->gc.root`, isto é, **antes** do mainthread na lista | `lj_gc_new()` |
| `g->gc.mmudata` reusa o **mesmo** campo `nextgc` | `src/lj_gc.c` |

Ou seja: o laço percorre a cauda da lista global, e é ali que udata/cdata moram.
Uma tabela nunca aparece ali, e movê-la para a cauda ou para a `mmudata` exige
**desencadeá-la** da lista global — o que precisa do antecessor (que o laço tem,
mas só para os objetos que ele percorre) ou de um campo próprio.

Duas saídas, com custos medidos:

| opção | custo | onde |
|---|---|---|
| (a) campo `nextfin` em `GCtab` | **+8 B em toda tabela** (~8% sobre os 96 B/tabela medidos) | `src/lj_obj.h` |
| (b) entrada em `gcroot[GCROOT_TAB_FIN]`, tabela com chave fraca | **0 B** por tabela comum, ~40 B por tabela finalizável; a separação percorre **só** as finalizáveis | `src/lj_gc.h`, `src/lj_api.c` |

A (b) tem o mesmo desenho que o `ffi` já usa para finalizador de cdata
(`GCROOT_FFI_FIN`) e mantém o custo proporcional ao número de tabelas que de
fato declaram `__gc`, que é raro; é a recomendada. A separação deixa de varrer
a lista inteira e passa a varrer uma tabela que só tem entradas quando alguém
declara `__gc` — o ciclo fica **mais barato** que hoje para quem não usa.

O bit 0x80 de `marked` está **livre em tabelas**: `src/lj_gc.h` usa 0x01/0x02
(brancos), 0x04 (preto), 0x08 (`WEAKKEY`), 0x10 (`WEAKVAL`), 0x20 (`FIXED`),
0x40 (`SFIXED`); o 0x80 só é usado em **cdata** (`cdataisv`), não em tabela.
Logo: **zero byte novo por tabela**, que é a medição que decide a viabilidade.

## 3. As medições feitas agora (x86-64, interpretador, `jit.off()`)

Números de 1 000 000 de operações, `os.clock()` em volta do laço, resultado
consumido por um acumulador global para o compilador não poder eliminar o laço:

| operação | tempo |
|---|---|
| `setmetatable({}, mt)` com metatable **sem** `__gc` | **38,4 ns** |
| `setmetatable({}, mt)` com metatable **com** `__gc` | **38,8 ns** |
| `setmetatable` + uma busca `mt.__gc` (o que a mudança acrescenta) | **39,5 ns** |
| a busca `mt.__gc` isolada (pior caso, tabela hash) | **8,1 ns** |

Ou seja: a checagem entra em um caminho que já custa ~38 ns e acrescenta, na
medição composta, **~1 ns**; a busca isolada, que é o pior caso teórico, é
**8,1 ns** — e só acontece quando alguém põe metatable em uma tabela.

Do lado do coletor, a linha de base de hoje (sem finalização de tabela), 500 000
tabelas mortas:

| caso | tempo do `collectgarbage("collect")` |
|---|---|
| 500 000 tabelas **sem** metatable | **6,8 ms** |
| 500 000 tabelas **com** metatable e `__gc` (não finalizadas hoje) | **10,9 ms** |

A diferença de 4,1 ms é a varredura de metatable que **já** acontece; a mudança
acrescenta um teste de bit nesse mesmo laço, não uma varredura nova.

## 4. O risco, e onde ele mora

Não é o custo: é a **ordem** e a **ressurreição**. A referência finaliza em ordem
inversa à de marcação, permite que o `__gc` ressuscite o objeto (uma única vez) e
garante que o `__gc` roda no máximo uma vez por objeto. O LuaJIT já tem o
mecanismo para userdata (`LJ_GC_FINALIZED`, a lista `mmudata`, `gc_call_finalizer`
com `L->top` reservado), então o desenho é **reusar** esse caminho, não inventar
outro — e é isso que mantém o risco baixo.

O que **não** pode ser copiado do caminho de userdata sem pensar: `sizeudata()` e
os pontos que assumem `gco2ud(o)` (a struct `GCtab` tem `metatable` no mesmo
offset, mas não é `GCudata`), e o `lj_gc_finalize_cdata`/`_udata` do
encerramento, que precisam passar a fechar tabelas também.

## 5. O plano com a flag desligada

1. `LUAJIT_ENABLE_LUA54GC` (nome de trabalho) em `lj_arch.h`, **desligada** por
   padrão; `LJ_HAS54GC`.
2. `GCROOT_TAB_FIN` (opção (b) da §2.1): `lua_setmetatable` marca o bit e
   registra o finalizador na tabela-raiz de chave fraca; a separação percorre
   **essa** tabela (não a lista global), e `gc_finalize` devolve a tabela ao
   ciclo pelo caminho que o cdata já usa. O caso 02 ganha a variante que **só**
   roda com a flag.
3. Sonda própria, com o mesmo formato das outras: cria tabelas com `__gc`, força
   dois ciclos, conta quantas vezes o metamétodo rodou, testa ressurreição e
   `__gc` repetido.
4. Medição depois do código, com `make bench` antes e depois **na mesma
   máquina**, e a contagem de tabelas finalizáveis que a suíte cria (com a flag
   ligada) — o número que hoje não dá para medir sem a implementação, porque
   nada é marcado.
5. A matriz e o README só mudam na rodada em que a flag for **ligada** por
   padrão: a matriz é gerada no build padrão, e com a flag desligada
   `LUA52-__gc-table` continua ABSENT — de propósito, não por esquecimento.

## 6. Critério de encerramento proposto

* suíte verde **com a flag desligada** (idêntica à de hoje) e **com a flag
  ligada** (o caso 02 muda de variante, o resto não pode regredir);
* sonda nova no `compat`, com contador de finalizações e o caso de ressurreição;
* `make bench` sem diferença fora do ruído com a flag desligada (o caminho
  antigo é o compilado por padrão);
* ADR nova revogando a recomendação da ADR-010, com os números desta medição e
  os que a implementação produzir.

## 7. O experimento: a primeira implementação, medida e revertida

O desenho da §2.1 foi implementado atrás de `LUAJIT_ENABLE_LUA54GC` (desligada
por padrão) e medido. **Não entrou na árvore**: com a flag ligada a suíte não
fica verde. O que segue é o resultado, porque é ele que muda o plano.

**O que funcionou.** Com a flag **desligada** a suíte é idêntica à de hoje
(834 testes, 826 verdes, 8 pulos). Com a flag ligada, os casos simples batem:
uma tabela com `__gc` é finalizada **uma** vez; ressuscitar a tabela dentro do
`__gc` funciona e ela não é finalizada de novo; trocar o metatable antes da
coleta não finaliza (a decisão é tomada na coleta, não no `setmetatable`); 100
tabelas mantidas vivas durante a criação são finalizadas **100 de 100**.

**O que não funcionou.** Com a flag ligada: **530 testes, 499 verdes, 23
falhas, 8 pulos**, e dois deles morrem com **SIGSEGV** (`52_base.lua` e
`52_table.lua`, ambos no teste de `gc_modes`, isto é, no modo generacional). E,
no caso que interessa à semântica: **43 das 100 tabelas** criadas e descartadas
dentro de um laço compilado nunca são finalizadas — com `jit.off()` são 100 de
100, o que localiza o problema na interação com o traço, não no laço do
coletor.

**Três fatos que a estimativa não previa**, e que são o motivo de o item
precisar de uma rodada própria:

| fato | consequência |
|---|---|
| `setmetatable` é *fast function* com caminho rápido escrito à mão em **cada** `vm_*.dasc`; ele grava o campo `metatable` direto e nunca passa pelo `lua_setmetatable` nem pelo `lib_base.c` | marcar a tabela no `setmetatable` exige editar oito arquivos de assembly — ou decidir na coleta, que foi o caminho do experimento |
| a lista de objetos do GC é **única** (`nextgc` serve `root`, `mmudata` e as listas de cinza); o Lua 5.4 tem `finobj` separada desde o `luaC_checkfinalizer` | não dá para "mover para a lista de finalizáveis" no `setmetatable`, como a referência faz; a separação tem de esperar a fase atômica, e uma tabela que morre **depois** dela só é salva no `gc_sweep` (foi o segundo ponto tocado) |
| a `mmudata` é compartilhada com udata e cdata, e `gc_mark_mmudata()` a marca **inteira** a cada ciclo | o caso da tabela no `gc_finalize` interage com o modo generacional, que é exatamente onde os dois SIGSEGV aparecem |

**Próximo passo, com o que está medido:** separar tabelas nos **dois** pontos
(fase atômica e `gc_sweep`) e revisar `gc_mark_mmudata()`/modo generacional com o
caso de tabela antes de qualquer coisa. O critério de encerramento da §6 não
muda; o que muda é o tamanho: não é "uma flag e um bit", é uma rodada dedicada
ao coletor, com a suíte e o ASan como gate nas duas configurações.

## 8. O desenho que responde aos três fatos (etapa 34, antes de codificar)

A §7 deixou três fatos e uma frase: "não é uma flag e um bit, é uma rodada
dedicada ao coletor". Esta seção faz o que o dono pediu — **estimativa de
desenho antes de implementar** — e responde fato por fato, dizendo também o que
o desenho **não** resolve sozinho. Nada aqui está implementado: a árvore segue
com o comportamento da ADR-010.

### 8.1 A forma

Uma **lista circular própria** de tabelas a finalizar, encadeada pelo
`nextgc` que **todo** objeto GC já tem (`GCHeader`), mais uma função de
marcação própria. Sem campo novo, sem tabela-raiz, sem tocar em assembly.

| peça | o que é | por que assim |
|---|---|---|
| `g->gc.tabfin` | `GCobj *`, lista circular como a `mmudata` | `nextgc` já existe em todo objeto: **0 byte** por tabela |
| interceptação em `gc_sweep` | tabela branca com metatable que tem `__gc` não é liberada; entra na `tabfin` | o `gc_sweep` **já** percorre todo objeto branco e **já** tem o `switch` por `gct`: o custo novo é **um teste de ponteiro de metatable** por tabela morta, e a busca de `__gc` só nas tabelas que têm metatable |
| `gc_mark_tabfin()` | marca a lista inteira a cada ciclo, como `gc_mark_mmudata()` faz para udata | é o que mantém viva a tabela entre a interceptação e a finalização |
| `gc_finalize()` para tabela | desencadeia da `tabfin`, devolve à lista global, `makewhite`, resolve `__gc` no metatable **na hora**, chama `gc_call_finalizer` | mesmo formato do caminho de udata, com `gct` decidindo o ramo |

### 8.2 Fato por fato

| fato medido (§7) | resposta do desenho | o que fica devendo |
|---|---|---|
| (i) `setmetatable` é *fast function* com caminho rápido em cada `vm_*.dasc`, e não passa por `lua_setmetatable` | **não marcar em `setmetatable`**: a decisão é na coleta, e é equivalente à referência — o 5.4 também decide na hora de finalizar (`GCTM` sem `__gc` só tira da lista). O experimento da §7 já provou a equivalência observável: trocar o metatable antes da coleta não finaliza | nada para o desenho; custa a checagem por tabela morta, medida abaixo |
| (ii) lista de objetos única (`nextgc` serve `root`, `mmudata` e as cinzas); sem `finobj` separada; tabela que morre depois da fase atômica só é salva no `gc_sweep` | a `tabfin` é uma lista **própria**, encadeada pelo mesmo `nextgc`, e a interceptação é **no `gc_sweep`** — que é exatamente o ponto onde a tabela morre, nas duas fases e nos dois modos. Um ciclo de atraso é o que a referência também aceita | a ordem de finalização (inversa à de marcação) não sai de graça da lista: a `tabfin` é LIFO por construção do encadeamento, e é isso que se prova na sonda |
| (iii) `mmudata` é compartilhada com udata/cdata e `gc_mark_mmudata()` a marca inteira; é onde os dois SIGSEGV do modo generacional apareceram | a `tabfin` **não é** a `mmudata`: `gc_mark_mmudata()` continua vendo só udata/cdata, e o ramo de tabela em `gc_finalize` é decidido por `gct`, sem `gco2ud()` nem `sizeudata()` | **é o ponto que o desenho não fecha sozinho**: o SIGSEGV do generacional só se explica medindo, e a §7 mostra que ele aparece com a flag ligada nos dois casos que tocam `gc_modes` |

### 8.3 Custo estimado do desenho

| operação | antes | depois (estimado) |
|---|---|---|
| memória por tabela | 96 B medidos | **96 B** — a lista usa o `nextgc` do cabeçalho |
| memória por tabela **finalizável viva** | — | **0 B** além dela mesma (a `tabfin` não copia nada) |
| `setmetatable` | 38,4–38,8 ns medidos | **igual**: nada muda no caminho |
| ciclo do GC, tabela morta sem metatable | 6,8 ms / 500 mil | **+ um teste de ponteiro por tabela morta** |
| ciclo do GC, tabela morta com `__gc` | 10,9 ms / 500 mil (sem finalizar) | + a finalização em si, que é o que o recurso existe para fazer |

O teto do teste novo é conhecido: é o mesmo laço que já roda, com uma comparação
de ponteiro a mais; a busca de `__gc` é `lj_meta_fastg`, que **não aloca**, e só
acontece em tabela com metatable.

### 8.4 O que o desenho não resolve, e por que isso decide a rodada

* **Modo generacional.** Os dois SIGSEGV da §7 são em `gc_modes`, com a flag
  ligada. O desenho tira a tabela da `mmudata`, que é a suspeita, mas "tirar a
  suspeita" não é prova: o caminho novo ainda marca uma lista de objetos de tipo
  diferente no meio da fase atômica, e o modo generacional mexe em `makewhite` e
  nas listas cinzas.
* **Interação com o traço**: 43 de 100 tabelas criadas e descartadas num laço
  compilado não eram finalizadas (100 de 100 com `jit.off()`). O desenho da
  interceptação não toca nisso — o que salva a tabela é o `gc_sweep`, e o
  experimento já interceptava em dois pontos.
* **Encerramento**: `lj_gc_finalize_udata()` e `lj_gc_finalize_cdata()` são os
  caminhos de `lua_close()`; falta o de tabela, e ele é onde a ordem importa
  (tabela com `__gc` que referencia outra tabela com `__gc`).

### 8.5 Obrigações de prova (o gate da rodada de implementação)

1. suíte verde **com a flag desligada**, idêntica à de hoje (842/834/0/8), e
   **com a flag ligada**, nos **dois** modos de GC — é o critério que reprovou a
   primeira tentativa (530 testes, 23 falhas, dois SIGSEGV);
2. sonda nova com contador de finalizações e o caso de ressurreição, e a
   variante do laço compilado (`100 de 100`, não `57 de 100`);
3. ASan (ou valgrind) limpo nas duas configurações — o SIGSEGV é o sintoma, não
   a lista inteira de defeitos;
4. `make bench` best-of-5 na mesma máquina, antes e depois, com a flag desligada
   sem diferença fora do ruído, e a memória por tabela conferida em 96 B;
5. ADR nova revogando a recomendação da ADR-010, com os números das duas
   rodadas.


### 8.6 Veredito desta rodada

**O desenho fecha no papel e não fecha com prova.** Cada um dos três fatos tem
resposta com custo declarado e **zero byte novo por tabela**, e o desenho usa só
mecanismos que a árvore já exercita (`nextgc`, lista circular, `gc_sweep`,
`gc_finalize` com `gct`). Mas a prova exige a implementação e as cinco
obrigações da §8.5, e a primeira tentativa mostrou que o risco está concentrado
justamente onde o papel não decide — modo generacional e interação com o traço.

Fica **registrado** como o plano de reabertura do DEBT-033 (fechado pela
ADR-010) e **não implementado** nesta rodada, como o dono autorizou: a fila
segue para pendências menores, sem abrir frente nova.

### 8.7 Orientação do upstream (consulta do dono ao DeepWiki com Codemap)

O dono consultou o Codemap sobre o `LuaJIT/LuaJIT` e trouxe o desenho que a
referência usa hoje. Ele **confirma** a forma da §8.1 e acrescenta um ponto que
a estimativa não tinha:

| peça do upstream | como o desenho daqui usa |
|---|---|
| separa **userdata branco com `__gc`** na etapa atômica para a lista circular `mmudata` | é o que `lj_gc_separateudata()` faz hoje; para tabela, a interceptação vai no `gc_sweep`, que é o ponto onde a tabela morre (fato (ii)) |
| **ressuscita por um ciclo** antes de finalizar | é o efeito de marcar a lista a cada ciclo (`gc_mark_tabfin()`), igual ao que `gc_mark_mmudata()` faz |
| finaliza em **estado dedicado, com chamada protegida** | `gc_call_finalizer()` já é esse caminho; o ramo de tabela entra nele por `gct` |
| separação **forçada no fechamento, repetindo até 10 vezes** | é o laço de `lj_gc_finalize_udata()`; falta o equivalente para tabela, e ele entra na rodada de implementação como `lj_gc_finalize_tab()` |
| *fast path* de `setmetatable` nos `.dasc` **só com barreira de cor, sem noção de finalizador** | é a confirmação do fato (i): o caminho rápido não sabe de finalizador, então marcar ali exigiria editar oito arquivos — a decisão fica na coleta |
| **limpeza de tabela fraca** tem regra especial **só** para userdata finalizado | **ponto novo**: uma tabela finalizada que está como chave ou valor de tabela fraca precisa da mesma regra; o desenho tem de tocar `gc_cleartab()`/`gc_traverse_tab()` e isso vira obrigação de prova própria |

Com isso a lista de obrigações da §8.5 ganha a sexta: *tabela finalizada em
tabela fraca* (chave e valor, com e sem `__mode`), nas duas configurações de GC.
O veredito da §8.6 não muda — o desenho continua fechando no papel e **não**
fechando com prova sem a rodada de implementação.
