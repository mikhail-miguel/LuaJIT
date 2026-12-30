# 08 — Triagem das issues abertas do upstream (etapa 23)

Frente de triagem aberta sem mexer na fila já decidida (item 12: RISC-V → s390x
→ rodada de toolchain do LoongArch). O alvo são os **64 relatos abertos** do
[`LuaJIT/LuaJIT`](https://github.com/LuaJIT/LuaJIT/issues) — 77 itens abertos
contando os PRs —, com foco nos **oito relatos de dezembro de 2026** que o dono
nomeou. Cada issue entra em uma das três caixas, e a caixa diz o que fica no
repositório:

| caixa | quando | o que fica |
|-------|--------|------------|
| **reproduzível** | a sonda reproduz o defeito nesta árvore | entrada no catálogo com prioridade, sonda versionada, correção com contraprova e caso de regressão |
| **não reproduzível** | a sonda roda e passa | cobertura verificada: a sonda versionada fica como contrato, e o run que a executa é o registro |
| **sem caso extraível** | o relato não traz programa, ou o que ele mede não é resultado e sim forma de IR/desempenho | declarado com o que falta para virar prova |

## 1. Regra de origem e licença

* O LuaJIT é **MIT** (`COPYRIGHT`, 2 935 B, na raiz desta árvore); os
  reprodutores das issues são do mesmo projeto e do mesmo autor ou de terceiros
  que os publicaram ali. Cada arquivo de `test/tools/upstream/` diz no cabeçalho
  de onde veio e o que é nosso.
* **Nenhuma correção de terceiro foi importada.** As três correções desta etapa
  foram escritas nesta árvore, com o relato citado como origem do caso de teste;
  onde a sugestão do relator difere da nossa, a diferença está declarada
  (ADR-052).
* **Nenhuma issue do upstream foi comentada ou fechada em nosso nome.** O que
  esta árvore faz com um relato é medi-lo aqui; a conversa lá é dos autores.

## 2. O lote de dezembro de 2026, medido

`make upstream` roda as oito sondas, com o JIT no modo que o caso exige, e imprime
um `verdict:` por issue. No x86-64, `LUAJIT_TEST_INTERPRETER` vazio, todas rodam;
em arm64 e sob qemu os jobs do `multiarch.yml` chamam o mesmo alvo.

`make upstream-gate` roda só as sondas cujo defeito **já está corrigido** nesta
árvore (`GATE`, em `test/tools/upstream/run.sh`: 1551, 1560, 1563 e 1564). Para
elas uma reprovação é regressão, não dívida herdada, e é esse alvo que o CI chama
sem `|| true` — o `make upstream` continua publicando todas, inclusive as que
ainda reproduzem defeito do upstream.

| issue | relato | arquitetura citada | caso extraído | x86-64 | arquitetura citada | classificação |
|-------|--------|--------------------|---------------|--------|--------------------|---------------|
| #1551 | `x ^ 2` difere entre traço e interpretador | todas | sim, do relato | **reproduzia** → corrigido | — | reproduzível, **corrigido** na etapa 23 |
| #1560 | `<<`, `>>` e `~>>` não mascaram a contagem | arm 32, ppc | sim, do relato | passa (não é o alvo) | **reproduzia** nos dois → corrigido | reproduzível, **corrigido** na etapa 23 |
| #1561 | estreitamento de TOBIT perde a rota inteira fora de int32 | arm64, ppc | **não há**: o relato mede tempo, não resultado | 1,1× | 3,2–3,4× (arm64), 1,5–3,9× (arm), 10,1–11,4× (ppc) | sem caso extraível; oráculo de forma do IR na sonda (2026-12-29): `PASS` em arm64/arm/ppc/riscv64 (pequeno 0 CONV/0 TOBIT, grande 2/2), `SKIP` no x86-64 (formas coincidem) e no s390x (sem JIT) |
| #1562 | instrução inválida em traço de laço no ARM64 | arm64 | sim, do relato (varredura de mcode) | pula por arquitetura | **reproduzia**: 1 palavra inválida (`0xeb6b827f`, +1132 de 1580 bytes) nas rodadas 18 a 284; depois da correção, `PASS` em 400 rodadas, 4 execuções | corrigido no fork, **upstream em aberto** (DEBT-061 fechado, raiz no DEBT-067) |
| #1563 | `int32_t` obsoleto depois de escrita em byte do mesmo union | x86-64 | sim, do relato | **reproduzia** → corrigido | — | reproduzível, **corrigido** na etapa 23 |
| #1564 | aritmética inteira errada em laço no ARM64 | arm64 | sim, do relato | passa (não é o alvo) | **reproduzia** 1360457 contra 2042242 → **corrigido** na etapa 28 | reproduzível, **corrigido** na etapa 28 (ADR-057), sonda no `make upstream-gate` |
| #1565 | cópia de struct por referência sem âncora durante a chamada | Windows x64, arm64, ppc, riscv64, s390x | sim, do relato (C + Lua) | pula: a ABI não passa struct por referência | **reproduzia**: 100 de 100 chamadas viravam o argumento mudar; depois da correção, 0 de 100, e a sonda nova `1565n` (duas cópias vivas) também zera | corrigido no fork, **upstream em aberto** (DEBT-063 fechado) |
| #1567 | fusão de XLOAD atravessa chamada C que escreve o mesmo buffer | x64 | sim, do relato | **reproduzia** → corrigido | — | reproduzível, **corrigido** na etapa 23 |

As **56 issues restantes** não foram triadas nesta rodada: o dono nomeou os
relatos de dezembro, e a fila decidida (item 12) tem precedência sobre alargar a
triagem. Elas continuam no backlog, sem promessa de data.

## 3. As correções, com contraprova

Cada uma tem sonda em `test/tools/upstream/` e caso em `test/cases/regression/`.
A contraprova foi medida **com as três correções revertidas**, no mesmo binário
de antes:

| issue | antes | depois |
|-------|-------|--------|
| #1551 | `compiled=0x1.b13114b9c51dcp+53 interpreted=0x1.b13114b9c51ddp+53` | as quatro iterações saem `...51ddp+53`, igual ao interpretador |
| #1563 | `iteracao 58, offset 2: esperado 65536, obtido 0` | `10000 idas e voltas entre int32 e bytes no mesmo union` |
| #1567 | `soma 1797872, esperado 690000` | `soma 690000, o buffer foi relido depois de cada chamada` |

Nos casos da suíte, o mesmo par: sem as correções, **5 de 12** asserções falham
(`15_pow2_consistency`, `16_union_punning`, `17_xload_call_fusion`); com elas,
**12 de 12**.

### #1551 — `x ^ 2`

`simplify_numpow_k()` (src/lj_opt_fold.c) trocava `x ^ 2` por `IR_MUL`. `pow(x, 2)`
e `x * x` não são a mesma função: para `x = 123456789` o resultado difere no
último bit da mantissa, e o interpretador sempre chamou `pow()`. A dobra saiu;
`x ^ 0` e `x ^ 1` ficam porque são exatas em todo `x` (inclusive `NaN` e `inf`).
Custo: `x ^ 2` dentro de traço passa a ser uma chamada a `pow()`. É o preço de o
JIT não mudar o resultado — a mesma escolha da etapa 13 para `floor`/`ceil`.

### #1563 — punning entre inteiros

`aa_xref()` (src/lj_opt_mem.c) implementa aliasing estrito e só deixava aliasar
**pares de sinalidade oposta**. `int32_t` e `uint8_t` no mesmo objeto eram
declarados disjuntos, então a carga de `u.word` foi encaminhada da escrita
anterior (`u.word = 0`) e ignorou a escrita em `u.bytes[o]` — o próprio
comentário do arquivo dizia que punning por union é permitido e força recarga,
mas a regra de tipo era aplicada antes de qualquer análise de alocação. Agora
dois acessos **inteiros** de larguras diferentes só são descartados quando
`aa_cnew()` prova que as alocações diferem; o resto força recarga. O par
fp/inteiro continua disjunto como antes (é outro caso, declarado em aberto).

### #1564 — derivação de constante a partir do registrador escrito (etapa 28)

Não é `src/lj_asm_arm64.h` que estava errado, e sim o contrato entre ele e
`src/lj_emit_arm64.h`: `asm_intop()` toma o destino primeiro e depois aloca o
operando constante — que pode cair no **mesmo** registrador, o que é legítimo
para uma instrução de três operandos (lê antes de escrever); mas
`emit_kdelta()` materializa uma constante *derivando* de um registrador vivo, e
essa derivação executa **depois** da instrução que a escreve. `ASMState.hazard`
(`src/lj_asm.c`) passa a marcar o registrador que a instrução em assemblagem
escreve, e `emit_kdelta()` recusa essa base. Contraprova: o caso
`test/cases/regression/21_arm64_kdelta_dest.lua` reprova sem a correção com
`expected 2042242, got 1360457` e passa com ela; a sonda 1564 vai de
`1360457 ~= 2042242` a `2042242 == 2042242` no arm64 local sob qemu
([ADR-057](04-decisions.md)).

### #1567 — fusão de XLOAD através de chamada C

O assembler funde a carga (`IR_XLOAD`) no operando da instrução que a consome, o
que **move a carga para o ponto de uso**. `noconflict()` (src/lj_asm_x86.h)
tratava `IR_CALLS` e `IR_NEWREF` como barreira, mas não `IR_CALLXS`: com três
`modf()` escrevendo no mesmo buffer, a soma leu o último valor três vezes. A
correção é nossa e mais ampla que a sugestão do relator (que mexia só no caso
`XSTORE`/`CALLXS`): `IR_CALLXS` entra na barreira de todas as fusões que já
tratavam chamada Lua, e a fusão de XLOAD passa a pedir essa verificação.

## 4. O que falta, issue por issue

### #1562 — instrução inválida no ARM64 (corrigido na etapa 29, DEBT-061)

A sonda varre o código de máquina de cada traço e acha a palavra inválida na
rodada 105 a 224 de 400, em três runs do runner arm64 — o relato diz "em 6 de 6
execuções, dentro de 250 rodadas", e o nosso número cai na mesma faixa; em
`c369b590`, nas rodadas 24, 29 e 77, o que é a mesma coisa vista de outro ângulo:
o traço que sai errado depende das penalidades de aborto, que são aleatórias.

**Medição (etapa 27).** A sonda passou a anotar o traço que reprova e o
deslocamento da palavra. No `arm64-native`: `primeira palavra 0xeb6b827f no
traço 2, +1132 de 1580 bytes`, num traço de **170 ins** — `ABC 18, ALOAD 19,
AREF 19, CONV 14, FLOAD 21, HLOAD 1, HREFK 1, HSTORE 2, MUL 6, MULOV 4, TNEW 2,
UGT 2, ULT 2`, com 42 NUM contra 74 INT. É a forma do relato: o `MULOV` e o `ULT`
inteiros convivendo com o `ALOAD` e o `CONV` no meio, no mesmo traço.

O caminho de volta desses dados é uma anotação do check, montada em
`test/tools/upstream/irshape.lua` (leitor de IR e desmontagem) mais o `run.sh` e
o `multiarch.yml`: o log do job e os artefatos ficam num armazenamento que este
ambiente não alcança, e sem esse caminho a iteração no arm64 não existe.

**Medição (etapa 28).** O arm64 local sob qemu-aarch64 reprova igual ao CI, com
a mesma palavra e o mesmo deslocamento (`0xeb6b827f`, +1132 de 1580 bytes), em
traço 2 ou 4, e a rodada da primeira falha varia de 18 a 213 em oito execuções —
uma delas passou as 400, o que mostra que o traço culpado depende do hashing do
processo. A palavra cai na classe *add/subtract (shifted register)* com `S=0`,
`Rd=31` (`xzr`) e o **bit 21 ligado**: campo que a classe exige zero, logo
instrução não alocada — a assinatura da hipótese registrada acima, de um número
de registrador de 5 bits escrito num campo que não é dele. A correção do #1564
([ADR-057](04-decisions.md)) **não** muda nada aqui (com e sem ela, as mesmas
rodadas e a mesma palavra), então são dois furos distintos. E uma varredura da
palavra depois de cada `asm_ir()` e do bloco inteiro ao fim do laço **não** a
encontra: sobram a cabeça e a cauda do traço (`asm_tail_*`) e os remendos de fim
de assemblagem (`asm_mcode`/`patchtgt`) — é por aí que a próxima rodada começa.

**Correção (etapa 29) — a alça da etapa 28 era a instrumentação, não o
assembler.** A varredura que não achava a palavra olhava o mapa de faixas do
passe errado: `lj_asm_trace()` remonta o traço quando o IR cresce, e o mapa
ficava no passe anterior. Varrendo o bloco já remendado e anotando o IR no ponto
da emissão, a palavra sai com dono — `EMITNM curins=105 op=66 ai=eb40801f rn=19
rm=43`: é `IR_ALOAD` inteiro (`dest = d11`, RID 43) recebendo a guarda de tipo de
`asm_ahuvload()` com um registrador de FPR no campo `Rm`. `A64F_M(43)` sem
máscara põe o sexto bit no **bit 21**, que é o da forma estendida; daí
`cmp x19, x11, lsr #32` com o bit 21 ligado.

O `CONV` que falta é da cópia de slot depois do LOOP (DEBT-067); a defesa do
back-end é da [ADR-058](04-decisions.md): se o tipo exige GPR e o destino está
numa FPR, a carga vai para um GPR de rascunho e a FPR recebe `FCVT_F64_S32` — a
conversão que o IR pedia. Sonda 1562: `PASS` em 400 rodadas, quatro execuções;
caso `test/cases/regression/22_arm64_int_aload_fp.lua`, que falha no binário sem
a correção.

**O que falta agora:** o upstream não corrigiu o #1562 (issue aberta em
2026-12-20), então a divergência é declarada aqui e na ADR-058 e é candidata a
relato; e a raiz — a cópia de slot que atravessa o LOOP sem o `CONV` do tipo do
uso — fica no **DEBT-067** (P2), que exige rodada medida nos quatro alvos com
JIT antes de mexer no IR. A causa ganhou sonda própria na etapa 32
(`test/tools/upstream/1562_ir_conv.lua`, `1562ir` no `run.sh`): lê o **IR** e
acusa uso `num` sobre `ALOAD` `int` sem `CONV`, o que a 1562 não faz — ela varre
o código de máquina, e só o arm64 tem a palavra inválida. Por isso a 1562ir roda
em todo alvo com JIT e o `verdict` dela é a leitura comparável entre os quatro.
As duas primeiras leituras: x86-64 `PASS` (250 traços, 0 acusações) e arm64
`FAIL` (10 usos em 292 traços, o primeiro `[123] MUL NUM` sobre `[105] ALOAD
INT`) — a forma que a 1562 pune só quando vira instrução inválida.

### #1564 — aritmética inteira errada em laço no ARM64 (corrigido na etapa 28, DEBT-062)

Reproduz **exatamente** os números do relato: `1360457` compilado contra
`2042242` interpretado. **O que falta:** o mesmo tipo de investigação do #1562
— o relato já isolou que o registro em excesso (`v14`) é o gatilho, o que
aponta para a alocação de registradores do laço, não para a aritmética.

**Medição (etapa 27).** O IR do traço que reprova **não é o mesmo do x86-64**, e
isso explica por que o defeito só aparece lá:

| alvo | forma do traço | contagem |
|------|----------------|----------|
| x86-64 (local) | começa no corpo do laço, locais já como `num`, sem `ADDOV` | 63 ins, 49 NUM |
| arm64 (CI) | começa na entrada do laço, locais inteiros, estreitamento dispara | 70 ins, `ADDOV 18`, `SUBOV 10`, `PHI 14`, `RENAME 13`, 55 INT |

O mcode do arm64 é de 564 bytes, laço a partir de +324. No alto do laço a
constante 681854 é materializada em `w28` (`mov w28, #26494` + `movk w28, #10,
lsl #16`) e as outras treze são derivadas dela, cada uma no seu registrador
(`sub w27, w28, #2058` = 679796, `add w26, w28, #9` = 681863, ...). O corpo
escreve valores por cima desses registradores, e duas instruções com oito bytes
de distância fecham a conta:

```
subs  w27, w27, w23      ; IR[34]: v12 = 679796 - v7, destino w27
add   w23, w27, #1676    ; IR[35] precisa da constante 681472
```

A segunda é `emit_kdelta()` (`src/lj_emit_arm64.h`) materializando 681472 a partir
de um registrador que acredita valer 679796 — que a primeira acabou de trocar por
v12. Com v12 = −1989 na última iteração o adendo vira `−1989 + 1676 = −313` em
vez de `681472`, e `v9 = v8 + adendo` sai `1360457` em vez de `2042242`: a
diferença medida (`−681785`) cai exatamente.

O localizador da sonda (a mesma função devolvendo os catorze valores, compilada
contra interpretada no mesmo processo) mostra a mesma coisa por variável: `v5`
`+681785`, `v6` `+680575`, `v9` `−681785`, as outras dez iguais. `v5` e `v6` são
jusante (`v6 = 681828 − v9`, `v5 = v6 + 680170`); a raiz é o `v9`.

O furo é o **uso implícito**: `emit_kdelta()` lê um registrador de constante que
não está declarado no IR, e o alocador não sabe dessa leitura. Como a alocação
caminha do fim para o começo (a emissão prepõe instruções), o destino de IR[34]
pode ser o próprio registrador da constante — correto para IR[34], que lê antes
de escrever, e fatal para a leitura implícita de IR[35], que em ordem de execução
vem depois. É a mesma família do #1562.

**Causa (etapa 28), com o alocador no circuito.** A alça era `-DLUAJIT_DEBUG_RA`
(`ra_dprintf` em `src/lj_asm.c`) num arm64 local sob qemu-aarch64 — e ela mostra
os dois lados do furo. Em `asm_intop()` (`lj_asm_arm64.h`) o destino é tomado
primeiro (`ra_dest`, que libera o registrador do laço) e o operando constante da
mesma instrução é alocado **no mesmo registrador** logo depois: `alloc K013 x27`,
`remat K019 x23`. Reuso legítimo — `subs w27, w27, w23` lê antes de escrever. O
que sobra errado é a leitura **implícita** que `emit_kdelta()` faz desse
registrador para IR[35]: um `fprintf` dentro da função imprime
`KDELTA rd=23 k=681472 base=27 ref=32755 iskref=0 kx=679796`, que é exatamente o
delta de 1676 do código. Gravar o custo do destino em `ra_dest()` **não** resolve
(a alocação da constante vem depois e sobrescreve o custo): o que falta não é o
custo, é o aviso de que o registrador vai ser escrito.

**Correção (etapa 28).** `ASMState.hazard` (em `src/lj_asm.c`) guarda o
registrador que a instrução em assemblagem escreve — posto em `ra_dest()`, zerado
a cada instrução em `lj_asm_trace()` — e `emit_kdelta()` recusa essa base,
caindo na materialização completa da constante, que é sempre correta
([ADR-057](04-decisions.md)).

**Prova.** Sonda 1564 no arm64 local sob qemu-aarch64: antes
`compilado 1360457 ~= interpretado 2042242` (os números do relato, em 0,23 s),
depois `compilado 2042242 == interpretado 2042242`, com o traço do mesmo tamanho
(564 bytes, laço a partir de +324). O caso
`test/cases/regression/21_arm64_kdelta_dest.lua` falha sem a correção com
`expected 2042242, got 1360457` e passa com ela. O **#1562 não muda** com isso: é
outro furo, no mesmo arquivo.

**Isto é do upstream.** `src/lj_emit_arm64.h` é idêntico ao `v2.1` (`b82d612`),
`src/lj_asm.c` difere em onze linhas que não tocam a alocação (o encaixe dos
back-ends de RISC-V e s390x) e o `ra_dest()` do fork é o do upstream: o `v2.1` em
arm64 tem o mesmo defeito, e a correção é deste fork — candidata a relato no
#1564.

### #1565 — struct por referência sem âncora (corrigido na etapa 30, DEBT-063)

Reproduz no arm64 Linux: **100 de 100** chamadas viram o argumento mudar, que é
a assinatura da cópia coletada e reutilizada. Prioridade **P2**: corrupção de
dados nas cinco convenções que passam struct por referência (Windows x64, arm64,
ppc, riscv64, s390x — o x64 SysV não passa, e é justamente ele que já copia para
a stack do `CCallState`), mas exige um callback Lua **e** GC durante a chamada C.

**Correção (etapa 30).** A cópia é ancorada na pilha de valores do Lua com o
mesmo mecanismo da struct de resultado (`setcdataV(L, L->top++, cd)`), via
`ccall_refcopy()`; `ccall_set_args()` reserva `nargs + 1` slots antes de capturar
`top`, `lj_ccall_func()` restaura `L->top` no fim (as âncoras saem, o resultado
fica) e `ccall_get_results()` recebe o slot do resultado em vez de usar
`L->top-1` ([ADR-059](04-decisions.md)). Medido no arm64 local: 100 de 100 →
**0 de 100**, e a sonda nova de duas cópias vivas também zera. As duas sondas
(1565 e 1565n) entraram no `GATE` do `run.sh`, junto com a 1562.

**Estimativa (etapa 29).** As duas opções de desenho foram medidas em
[`../audit/debt063-estimate.md`](../audit/debt063-estimate.md): a âncora num
campo do `lua_State` custa +8 B por thread (128 → 136 B), uma barreira por
argumento e **não** atende chamada aninhada nem o caminho de erro sem virar
pilha; a âncora na pilha da chamada custa 0 B fixos, 2 escritas por argumento,
atende os dois de graça e reaproveita o mecanismo que a struct de **retorno** já
usa. A recomendação é a segunda, com o buffer no `CCallState` (o caminho do x64
SysV) como passo 2 só se a medição mostrar peso. Falta medir margem de pilha,
tempo e aninhamento — o §7 da estimativa lista os três.

### #1561 — TOBIT fora de int32 (sem caso extraível, DEBT-060)

O relato mede **tempo**, não resultado: depois de `f80b349` (#1411), uma
constante fora da faixa de int32 deixa de ser estreitada em modo TOBIT, e
`bit.tobit(a + 0xd76aa478)` perde o caminho inteiro. A sonda mede a razão entre
a versão com o constante pequeno (`0x576aa478`, dentro de int32) e a com o
grande (`0xd76aa478`, fora), e é só isso que ela pode afirmar:

| alvo | razão big/small | leituras |
|------|-----------------|----------|
| x86-64 (nativo, local) | 1,1× | 1,1× em todas as execuções |
| arm64 (nativo) | 3,2–3,4× | 3,2× e 3,4× |
| arm 32 (qemu) | 1,5–3,9× | 1,5×, 2,8× e 3,9× |
| ppc 32 (qemu) | 10,1–11,4× | 10,1×, 11,0× e 11,4× |

A razão é uma medida de tempo, então varia entre runs do mesmo alvo — no arm 32
por um fator de 2,5×, o que é a assinatura de um efeito de aquecimento e não de
uma diferença de código. O que a tabela sustenta é **a ordem de grandeza e a
direção**: quanto mais fraco o narrowing de número em chamada do alvo, maior o
desperdício, do 1,1× do x86-64 (que já tinha o caminho rápido) ao ~11× do ppc.

**Tentativa de oráculo, medida em 2026-12-29.** A sonda passou a ler a forma do
IR: `jit.util.traceir` (que nesta árvore devolve `m, ot, op1, op2, prev`, com o
opcode em `ot >> 8` e o tipo no byte baixo) mais os nomes de `jit.vmdef.irnames`
— `jit.util.irnames` não existe aqui —, e conta as `CONV` da cadeia que alimenta
cada `TOBIT`. O resultado no x86-64 é **negativo e útil**: as duas formas
coincidem (1 `CONV` em cada, 40 × 39 instruções), o que combina com o 1,1× da
tabela acima.

A contraprova foi feita em build de rascunho, com o teste anterior ao `f80b349`
forçado de volta no `lj_opt_narrow.c` (estreitar qualquer constante inteira que
caiba em int64, truncando para 32 bits): a razão caiu de **1,2× para 1,0×**, o
caso grande passou de **39 para 40 instruções** (igual ao controle) e o resultado
ficou o mesmo (`-57032416`). Ou seja: **a forma não separa os dois estados no
x86-64** — ali o que separa é custo.

No CI, com a mesma sonda, o quadro é o oposto e fecha a pergunta (run
`52516502896`, `make upstream` de cada job, contagem de `CONV` e de `TOBIT` em
cada caso):

| alvo | caso pequeno (0x576aa478) | caso grande (0xd76aa478) | veredito |
|------|---------------------------|--------------------------|----------|
| x86-64 (local) | 1 CONV / 2 TOBIT / 40 ins | 1 CONV / 2 TOBIT / 39 ins | `SKIP` — as formas coincidem |
| arm64 (nativo) | **0 / 0** / 39 ins | **2 / 2** / 40 ins | `PASS` — o custo é forma |
| arm 32 (qemu) | 0 / 0 / 39 ins | 2 / 2 / 40 ins | `PASS` |
| ppc 32 (qemu) | 0 / 0 / 39 ins | 2 / 2 / 40 ins | `PASS` |
| riscv64 (qemu) | 0 / 0 / 39 ins | 2 / 2 / 40 ins | `PASS` |
| s390x (qemu) | — | — | `SKIP` — o alvo não tem JIT: sem `jit.util.traceir` |

Onde o estreitamento funciona, o caso pequeno **não tem `TOBIT` nenhum** (a
constante é dobrada no `ADD` inteiro, 39 instruções); onde ele falha, o caso
grande paga **duas `CONV` e dois `TOBIT`** (40 instruções) — que é exatamente
"`num ADD` + `TOBIT` onde antes havia um `ADD` inteiro". O oráculo que faltava
existe, mede no CI e diz `PASS` nos quatro alvos onde há JIT.

**Decisão (ADR-056, etapa 26):** o custo fica. O teste que devolve o caminho
rápido trunca constantes inteiras de int64 para 32 bits — invisível no formato da
sonda (o `tobit` envolve), mas é a razão de o `f80b349` existir —, e pagar um
risco de resultado errado em todo `bit.tobit` por um ganho medido em laço
sintético não se justifica. O DEBT-060 fecha como desvio aceito, a sonda
continua versionada (`PASS` = custo presente e aceito; `SKIP` no x86-64, onde as
formas coincidem), e a reabertura é caso de resultado errado ou custo medido em
carga real. Prioridade **P3**: não
muda resultado nenhum.

## 5. Cobertura verificada (o que a sonda garante onde passa)

Sonda que passa também é registro: cada linha abaixo é um contrato que o CI
executa a cada push, no alvo indicado.

| contrato | x86-64 | arm64 | arm 32 | ppc 32 |
|----------|--------|-------|--------|--------|
| #1551 `x ^ 2` igual ao interpretador | ✓ | ✓ | ✓ | ✓ |
| #1560 `<<`, `>>`, `~>>` mascarados | ✓ | ✓ | ✓ (corrigido) | ✓ (corrigido) |
| #1563 punning int32/byte no union | ✓ (corrigido) | ✓ | ✓ | n/a (big-endian) |
| #1567 buffer relido depois da chamada | ✓ (corrigido) | ✓ | ✓ | ✓ |

## 6. Como rodar e onde olhar

```sh
make upstream                      # as oito sondas, no seu alvo
make -s compat                     # inclui `upstream`, e é o gate de cada push
```

No CI: `make upstream` está dentro do `make compat` (x86-64, bloqueante); os jobs
`arm64-native` e `qemu` rodam o mesmo alvo **fora do gate**, publicam o resumo no
run e emitem uma anotação por issue — é assim que o estado de uma issue de
arquitetura fica visível sem transformar defeito herdado em CI vermelho. O dia em
que uma sonda de arquitetura ficar verde é o dia de promovê-la a caso da suíte.
