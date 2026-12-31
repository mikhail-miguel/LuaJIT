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
| LUA53-IDIV-CDATA | Lua 5.3.6 só fornece o oráculo inteiro para os três pares de sinais e divisor zero. O fork usa int64_t. Sem equivalência de tipo FFI. Permanecem quatro falhas PPC em uint64 e operandos mistos. |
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

Com L54 apontando para Lua 5.4.9, as três saídas têm 10.725 bytes idênticos.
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
Não há execução remota destas alterações. Os jobs Windows da ponta falharam
por esperar 866 em vez dos 870 observados. O novo total exigido é 892.
A configuração sem biblioteca 5.4 agora usa o requisito gc_modes. A suíte
da flag 5.5 já executava. O passo extra ganhou uma sonda explícita.
