# Contratos adicionais do PR 9

Base `f3d3182a`, testes `b0210275`, Linux x86-64, TZ=UTC.
Os dados de `contracts_pr9` em `docs/audit/divergence-results.json` complementam
as 66 comparações históricas. Não se somam a elas. A matriz mede a superfície
original. A triagem distingue casos em que aquela superfície é insuficiente.

## Doze contratos

Execute `src/luajit test/tools/audit/contracts.lua ID` e repita com o executável
PUC da versão indicada. A suíte reutiliza as mesmas funções. Para o caso C,
compare `make -s copyprobe` com o executável compilado por
`cc -I"$L52" test/tools/audit/api_copy.c "$L52/liblua.a" -lm -ldl -o /tmp/copy52`,
onde L52 aponta para o diretório src de Lua 5.2.4.

| ID | Evidência e decisão |
|---|---|
| LUA52-SEARCHPATH | Busca no segundo molde, ausência com nome transformado e tipo inválido coincidem. |
| LUA52-UPVALUEID | Identidade antes e depois da junção, escrita pelo segundo par e índices inválidos coincidem. |
| LUA52-IO-LINES-FMT | *n e *L na mesma iteração, última linha sem terminador, EOF e erro de formato coincidem. |
| LUA52API-COPY | Quatro linhas idênticas. A origem 257 é aceitável após lua_checkstack(257), mas está acima do topo e fornece nil. Destino inválido viola api_checkvalidindex em moveto de lapi.c e não tem resultado portátil. |
| LUA53-IDIV-CDATA | Lua 5.3.6 só fornece o oráculo inteiro para os três pares de sinais e divisor zero. O fork usa int64_t. Sem equivalência de tipo FFI. Os quatro casos PPC de uint64 e operandos mistos passaram após c1682bd4. |
| LUA53-BITOPS | Em 5.3.6, deslocar 8 à esquerda por -1 dá 4. No fork dá 0. A contagem é reduzida módulo 32. 1.5 & 1 também é aceito. Alterar largura ou coerção afeta o gravador e código existente. |
| LUA53-ESC-U | Bytes idênticos de U+0000 a U+10FFFF nos oito extremos, três erros de compilação coincidentes. |
| LUA53-TABLE-MOVE | Sobreposição, intervalo vazio e limite positivo int32 passam. Com origem virtual, 5.3.6 lê 7 e 8, o fork lê nil e nil. Adotar metamétodos exige decidir também escrita, erros parciais e reentrada. |
| LUA53-MATH-FLOOR-INT | Valores pequenos e math.type testados coincidem. ±(2^53+1) já chegam arredondados no fork. Um ajuste local em floor ou ceil não recupera o inteiro original. |
| LUA53-REMOVED-ALIASES | pow e atan2 presentes na compilação 5.3.6 com compatibilidade 5.2. loadstring e unpack globais são extensões 5.1 intencionais. |
| LUA54-FOR-READONLY | A referência 5.4.8/5.4.9 e o padrão aceitam as quatro atribuições. Lua 5.5.1 e a flag rejeitam as duas primeiras. O ID histórico identifica a versão errada. Preservar ADR-029. |
| LUA54-RANDOM-INT | 128 amostras em [-7,5], limites e erros passam. Em intervalo unitário 2^53+1, Lua 5.4.9 conserva o inteiro, o fork recebe 2^53. O teste não estima a entropia do gerador. |

## Decisões de compatibilidade

As sondas dirigidas abaixo estão em `targeted.cases` do JSON. Execute o campo
source com cada interpretador. Os quatro desvios continuam documentados e
cobertos pelos testes indicados na triagem. Não se altera a VM nesta revisão.

| ID e sonda | Diferença reproduzida | Custo e decisão |
|---|---|---|
| LUA53-IPARIS-INDEX, ipairs_stop_repro | select('#', iter(t,1)) dá 0 contra 1 na 5.3.6 | Baixo benefício para for genérico, mudança visível para chamada direta. Corrigir só lib_base.c deixaria caminhos rápidos vm_*.dasc e recff_ipairs_aux divergentes. Manter. |
| LUA54-CORO-CLOSE, coroclose_running_repro | O método vê a thread chamadora, contra a fechada na 5.4.9 | Alto risco. lj_state_closetbcthread teria de preservar pilha, erros e estado de uma thread suspensa. Manter até haver prova de reentrada e propagação de erro. |
| LUA52-TABLE-UNPACK, unpack_default_len em freshness_probe.lua | Zero resultados contra dois nil na 5.2.4 | Custo intermediário. Mudar só o limite omitido de table.unpack exigiria validar __len, erros e guarda em recff_table_unpack. Preservar unpack global e o contrato atual. |
| LUA55-GLOBAL-KW, global_duplicate_repro | LOAD contra RUN false na 5.5.1 | Alto impacto. Adiar a rejeição permite executar efeitos anteriores à segunda declaração. Exige política própria para ambientes estritos e execução repetida. Manter. |

## DEBT-002, desenho sem alteração do gravador

Em src/lj_record.c, lj_record_ins aborta em BC_TBC e BC_UCLO.
Em src/lj_snap.c, USE_SLOT em BC_TBC registra um uso, sem representar
a pilha de fechamentos pendentes. Em src/lj_state.c, lj_state_tbcopen valida
o método e guarda um deslocamento de pilha. O fechamento retira a entrada
antes de chamar o método. Invariantes propostos para um gravador futuro:

1. Na entrada, delimitar por frame o prefixo de L->tbcvec pertencente ao
   chamador. Cada snapshot deve identificar o prefixo preservado, a sequência
   ordenada de slots ativos e o PC de retomada. Proibir fusão de snapshots ou
   links de traços com estados incompatíveis. Nunca guardar endereços da pilha.
2. Antes de BC_TBC, manter um snapshot anterior à validação. Nil e false não
   registram nada. Na saída de uma guarda antes do registro, reexecutar a
   instrução. Se o valor exigir validação, começar por sair para o interpretador
   antes de qualquer efeito. Para gravar o registro futuramente, materializar
   o valor, sincronizar base/top, tratar realocação e publicar exatamente uma
   entrada. Só então permitir snapshot com PC posterior à instrução.
3. Em lj_snap_add e na análise de vivacidade, preservar os slots ativos mesmo
   sem leituras futuras explícitas. Impedir eliminação da alocação observável.
   Em lj_snap_restore restaurar frames e valores antes de reconciliar os
   deslocamentos com o prefixo. Não repetir registros já materializados.
4. Até existir suporte a chamadas protegidas, retornar ao interpretador antes
   de BC_UCLO, retorno ou saída que reduza o escopo. Consultar __close nesse
   momento, sem congelar o método visto na abertura. Remover a entrada antes
   da chamada, preservar a ordem inversa e entregar o erro aos demais métodos.
   Não retomar antes de um efeito já realizado. Rejeitar otimizações que
   dependam apenas de guardas de tipo.

Contraprova independente da contagem agregada:

```sh
p=test/tools/audit/tbc_exit.lua
"$L54" "$p" >/tmp/puc.out
src/luajit -joff "$p" >/tmp/off.out
LUA_PATH='src/?.lua;;' src/luajit -Ohotloop=2 -jv "$p" >/tmp/on.out 2>/tmp/trace.log
cmp /tmp/puc.out /tmp/off.out
cmp /tmp/puc.out /tmp/on.out
grep 'NYI: bytecode TBC' /tmp/trace.log
```

Com L54 apontando para Lua 5.4.9, a sonda original produziu três saídas idênticas de 10.725 bytes.
Foram observados 11 abortos TBC. A contagem de abortos é diagnóstica.
Comparam-se identidade, ordem e erro em retorno normal, retorno antecipado,
erro no corpo, troca do método com erro e break, além de transição tardia
de nil/false para valor inválido ou fechável. A prova atual mede o fallback.
Para aceitar um gravador futuro, exigir também traço cobrindo a instrução,
saídas forçadas antes e depois do registro, crescimento de pilha, aninhamento,
GC, reentrada e erro durante o desenrolamento. Nenhum protótipo foi aplicado.

**Refinamento do critério de aceite (sem mudança de código):** a transição de `BC_TBC` deve ser atômica para o deoptimizer. O snapshot anterior retoma no próprio `BC_TBC` sem efeitos publicados; o snapshot posterior contém exatamente um registro ativo e retoma na instrução seguinte. O vetor de fecháveis precisa de mapeamento estável de slots por frame, independente de realocação de pilha; é proibido combinar snapshots com prefixos/ordens diferentes. Toda chamada ou erro que possa executar `__close`, inclusive GC/reentrada/corrotina, deve abandonar o traço antes do primeiro efeito. O aceite exige prova de que um traço efetivamente gravou `BC_TBC`, além de comparação byte a byte com Lua 5.4.9 e interpretador nos cenários `tbc_exit.lua`; igualdade apenas com fallback e ausência de abortos NYI não constituem prova suficiente.

## Execução e limites

Use árvores limpas por configuração e `make -j6 XCFLAGS=-D<flag>`.
Com TZ=UTC, execute `src/luajit test/run.lua`. Para LUA_USE_ASSERT, siga
o passo de .github/workflows/ci.yml com GCMARK_MODE=t e tE.
Cada execução contabiliza 892 testes on+off e zero falhas.

| Configuração | Aprovados | Ignorados |
|---|---:|---:|
| padrão e cada modo com asserções | 882 | 10 |
| LUAJIT_ENABLE_LUA55COMPAT | 880 | 12 |
| LUAJIT_DISABLE_LUA52LIB | 822 | 70 |
| LUAJIT_DISABLE_LUA52META | 828 | 64 |
| LUAJIT_DISABLE_LUA54LIB | 846 | 46 |
| LUAJIT_DISABLE_TABGC | 882 | 10 |

Na ponta f3d3182a, o job PPC 163568421885 reportou 855/830/15/10.
Os 15 nomes em ci.ppc.failed_cases coincidem com o job anterior 163544377521.
Esse registro antecede o PR 11. Os jobs Windows da ponta falharam
por esperar 866 em vez dos 870 observados. O novo total exigido é 892.
A configuração sem biblioteca 5.4 agora usa o requisito gc_modes. A suíte
da flag 5.5 já executava. O passo extra ganhou uma sonda explícita.


## DEBT-037, reprodução PPC32 em 9eddf7d9

O job 163600717848 tinha 15 falhas. Os jobs 163699993797 e 163705131456
registraram apenas a interrupção de 05_stdlib.lua. O caso de dump usa
`total * x // 3`, portanto também exercita IDIVVN. O teste manteve a igualdade
exata. A comparação nominal está em pending.md.

Com GCC 12, sysroot Debian Bookworm e o mesmo ELF nas duas execuções,
a saída de `--child` mostrou seis testes aprovados antes de math library.
A chamada isolada de sin(0) falhou também com -joff e em C puro. O rastreamento
dos dois programas terminou em `0x3f70e850: fc17048e` (mffscrni f0,0 em libm).
A sonda ffi_callbacks já havia terminado. Nenhum callback ou serializador foi alterado.

```sh
powerpc-linux-gnu-gcc -fno-builtin test/tools/ppc_sin.c -lm -o /tmp/ppc-sin
# Execute para cada QEMU com a mesma árvore e o mesmo sysroot.
export TZ=UTC
export LUAJIT_TEST_INTERPRETER="$QEMU -L $SYSROOT src/luajit"
"$QEMU" -L "$SYSROOT" -d in_asm -D /tmp/sin.trace /tmp/ppc-sin
"$QEMU" -L "$SYSROOT" src/luajit -joff -e 'print(math.sin(0))'
"$QEMU" -L "$SYSROOT" src/luajit test/run.lua --verbose
```

QEMU 7.2 devolveu 132 nas sondas e 877/866/1/10 na suíte. QEMU 10.0.13
devolveu `sin(0) = 0x0p+0` e 892/882/0/10, incluindo os 22 casos de stdlib.
A matriz usa Trixie para obter o emulador atualizado no PPC. O A/B local
isolou o emulador, enquanto a troca de imagem no CI também muda o sysroot.

## DEBT-002, protocolo para provar a restauração

A sonda ampliada força crescimento de pilha, coleta e reentrada no fechamento.
Na iteração 193 o erro do corpo é substituído por outro objeto. Os quatro
últimos dos 388 eventos devem ser `b193!,a193*,nested.,outer*`. Lua 5.4.9,
-joff e -Ohotloop=2 -jv produziram 12.848 bytes idênticos. Os 14 abortos TBC
desta execução apenas comprovam o fallback. O recorder continua inalterado.

Para a prova futura, associe a cada snapshot um índice de estado imutável
por frame (prefixo externo, slots relativos ordenados e PC). Registre o valor
de ntbc na entrada como base dinâmica, sem especializar a profundidade do
chamador. Para cada saída, identifique trace, número da saída, snapshot e PC.
Force uma guarda antes da publicação (retomar em TBC, delta zero), outra
depois (PC seguinte, delta um para fechável e zero para nil/false) e uma
terceira antes de UCLO. Exija execução observada de cada saída e compare o
vetor restaurado após materialização dos slots. Repita com trace lateral,
realocação, erro e dois frames ativos. Rejeite links com estados divergentes.
Se o traço sair antes de UCLO em toda iteração, ainda falta provar a volta
compilada do laço. Só então reavalie a implementação.

## DEBT-002, experimento revertido em 6e11e70d

Build com LUA_USE_ASSERT. No caso TBC de lj_record_ins, desabilitei a
fusão de snapshot, chamei lj_snap_add e li A com getslot. Para nil/false
marquei needsnap. Para os demais valores mantive o aborto antes de publicar
qualquer entrada. O protótipo não chegou a implementar o estado de slots
ativos. Nem a volta do laço com valor inerte foi gravada, pois UCLO aborta.
Apenas ignorar UCLO perderia o fechamento de upvalues e de slots ativos.
Não houve saída lateral compilada demonstrável entre registro e fechamento.
O teste diferencial acima deu cmp=0 nas duas comparações, 12.848 bytes.
O log completo de -Ohotloop=2 -jv foi:

```text
[TRACE   1 tbc_exit.lua:4 return]
[TRACE --- tbc_exit.lua:15 -- NYI: bytecode TBC    at tbc_exit.lua:16]
[TRACE --- tbc_exit.lua:15 -- NYI: bytecode TBC    at tbc_exit.lua:16]
[TRACE --- tbc_exit.lua:15 -- NYI: bytecode TBC    at tbc_exit.lua:16]
[TRACE   2 (1/0) tbc_exit.lua:5 return]
[TRACE --- tbc_exit.lua:15 -- NYI: bytecode TBC    at tbc_exit.lua:16]
[TRACE --- tbc_exit.lua:28 -- NYI: bytecode TBC    at tbc_exit.lua:14]
[TRACE --- tbc_exit.lua:15 -- NYI: bytecode TBC    at tbc_exit.lua:16]
[TRACE --- tbc_exit.lua:13 -- NYI: bytecode TBC    at tbc_exit.lua:14]
[TRACE --- tbc_exit.lua:36 -- NYI: bytecode UCLO   at tbc_exit.lua:39]
[TRACE --- tbc_exit.lua:36 -- NYI: bytecode UCLO   at tbc_exit.lua:39]
[TRACE --- tbc_exit.lua:36 -- NYI: bytecode UCLO   at tbc_exit.lua:39]
[TRACE --- tbc_exit.lua:36 -- NYI: bytecode UCLO   at tbc_exit.lua:39]
[TRACE   3 tbc_exit.lua:53 return]
[TRACE --- tbc_exit.lua:69 -- NYI: bytecode TBC    at tbc_exit.lua:70]
[TRACE   4 (3/0) tbc_exit.lua:54 return]
[TRACE --- tbc_exit.lua:59 -- leaving loop in root trace at tbc_exit.lua:70]
[TRACE --- tbc_exit.lua:69 -- NYI: bytecode TBC    at tbc_exit.lua:70]
[TRACE --- tbc_exit.lua:59 -- leaving loop in root trace at tbc_exit.lua:70]
[TRACE --- tbc_exit.lua:69 -- NYI: bytecode TBC    at tbc_exit.lua:70]
[TRACE --- tbc_exit.lua:59 -- leaving loop in root trace at tbc_exit.lua:71]
[TRACE   5 tbc_exit.lua:49 up-recursion]
```

## Sondas de cobertura (ADR-064)

Rode `test/tools/audit/remaining.lua` com Lua 5.3.6, Lua 5.4.9 e o fork.
Use os dois comandos no cabeçalho de `test/tools/refprobe/resetthread.c`
com as bibliotecas correspondentes. O caso 7 verifica duas reinicializações
e reutilização com função nova, estado e pilha vazios após cada reset,
ordem ba e ausência de fechamento duplicado. As saídas estão registradas
em divergence-results.json, seção coverage_recheck. A cobertura de random
mede interfaces e limites, sem inferir uniformidade ou número de bits.
O teste de modos mede o modo anterior retornado e a opção inválida.
Não há coleta geracional no fork.

## DEBT-002 em eb87093c. Experimentos descartados

Com os comandos acima em x86-64, Lua 5.4.9, interpretador e JIT geraram
12.848 bytes idênticos. A base abortou 14 vezes em TBC. O primeiro
protótipo adicionou snapshot e needsnap para TBC nil/false e UCLO sem
ntbc nem openupval. Restaram 10 TBC e 4 UCLO. No segundo, UCLO aceitou
também a primeira upvalue aberta abaixo de base + A, ainda com ntbc zero.
A comparação byte a byte passou em ambos. Saída de -jv do segundo:

```text
[TRACE   1 tbc_exit.lua:4 return]
[TRACE --- tbc_exit.lua:15 -- NYI: bytecode TBC    at tbc_exit.lua:16]
[TRACE --- tbc_exit.lua:15 -- NYI: bytecode TBC    at tbc_exit.lua:16]
[TRACE --- tbc_exit.lua:15 -- NYI: bytecode TBC    at tbc_exit.lua:16]
[TRACE   2 (1/0) tbc_exit.lua:5 return]
[TRACE --- tbc_exit.lua:15 -- NYI: bytecode TBC    at tbc_exit.lua:16]
[TRACE --- tbc_exit.lua:28 -- NYI: bytecode TBC    at tbc_exit.lua:14]
[TRACE --- tbc_exit.lua:15 -- NYI: bytecode TBC    at tbc_exit.lua:16]
[TRACE --- tbc_exit.lua:13 -- NYI: bytecode TBC    at tbc_exit.lua:14]
[TRACE   3 tbc_exit.lua:36 loop]
[TRACE   4 (3/6) tbc_exit.lua:38 -> 3]
[TRACE --- tbc_exit.lua:59 -- leaving loop in root trace at tbc_exit.lua:70]
[TRACE   5 tbc_exit.lua:53 return]
[TRACE --- tbc_exit.lua:69 -- NYI: bytecode TBC    at tbc_exit.lua:70]
[TRACE --- tbc_exit.lua:59 -- leaving loop in root trace at tbc_exit.lua:70]
[TRACE --- tbc_exit.lua:69 -- NYI: bytecode TBC    at tbc_exit.lua:70]
[TRACE --- tbc_exit.lua:69 -- NYI: bytecode TBC    at tbc_exit.lua:70]
[TRACE --- tbc_exit.lua:59 -- leaving loop in root trace at tbc_exit.lua:71]
[TRACE   6 tbc_exit.lua:49 up-recursion]
[TRACE   7 (5/0) tbc_exit.lua:54 return]
```

O laço da linha 36 compilou sem fecháveis ativos. O teste de nível
consultava apenas o estado da gravação. Não havia guarda equivalente
para cada execução. As linhas 16 e 70 continuaram abortando antes do
registro de um valor ativo. O teste de reentrada, pilha, GC e substituição
de erro passa por fallback. Ambos os protótipos foram retirados.

Para aceitar UCLO com estado ativo, associar a cada snapshot o prefixo
de entrada e os slots relativos por frame. Manter vivos os valores até
o fim do escopo. Na saída restaurar frames, materializar valores e
reconstruir o sufixo de tbcvec sem duplicar o prefixo. Reservar capacidade
antes de publicar ntbc. Se houver fechamento ou upvalue no nível, retomar
no próprio UCLO antes de qualquer efeito. O interpretador executa
lj_state_close, que fecha TBC antes das upvalues e recalcula o nível após
realocação. Não avançar o PC duas vezes. Exigir saída compilada antes e
depois do registro e no UCLO com dois slots ativos, além dos oráculos acima.
