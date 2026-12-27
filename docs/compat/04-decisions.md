# 04 — Decisões de arquitetura (ADRs)

Formato: contexto → decisão → consequências. Uma entrada por decisão que
alguém revisitaria no futuro ("por que diabos está assim?").

---

## ADR-001 — Compatibilidade é aditiva, não é "modo 5.4"

**Contexto.** Existem dois caminhos possíveis: (a) transformar o LuaJIT em um
Lua 5.4 completo, (b) manter a linguagem 5.1 e acrescentar o que não conflita.

**Decisão.** (b). `LUA_VERSION` continua `"Lua 5.1"`, o bytecode continua o da
5.1 e nenhuma palavra-chave nova muda o significado de programa existente.
Funcionalidades que **exigem** mudar semântica existente (`select(-1)`,
`tostring(3.0)`) ficam explicitamente de fora ou atrás de decisão registrada em
ADR-004.

**Consequências.** O fork nunca será "Lua 5.4"; será "LuaJIT com o superconjunto
útil da 5.2–5.5". Ecossistema LuaJIT (OpenResty, Kong, Neovim) continua
funcionando, que é o ponto do fork.

---

## ADR-002 — Sem subtipo `integer` de 64 bits; emulação em `double`

**Contexto.** A mudança central da 5.3 é o subtipo inteiro com aritmética de 64
bits e wrap-around. O LuaJIT guarda números em `double` no `TValue`, e o FFI,
o trace compiler e o GC dependem disso.

**Decisão.** Não reimplementar aritmética inteira. Oferecer a **API** de
inteiros (`math.type`, `math.tointeger`, `math.ult`, `math.maxinteger`,
`math.mininteger`) com semântica "inteiro exato em `double`" (`±2^53-1`),
marcada como `PARTIAL` na matriz.

**Consequências.**
* `math.maxinteger` é `9007199254740991`, não `9223372036854775807`. Código que
  usa o valor como sentinela de 64 bits precisa de ajuste — documentado.
* `math.type(3)` devolve `"integer"` para valores sem parte fracionária dentro
  do intervalo exato; `3.0` continua sendo `"float"` só se veio de operação
  float... **não**: em `double` não há como distinguir `3` de `3.0`. A decisão é
  `math.type` reportar `"integer"` quando o valor é integral e está no
  intervalo exato, e `"float"` caso contrário. Isso é uma aproximação
  documentada, não uma igualdade com a 5.3.
* `string.format("%d", 3.5)` continua truncando (comportamento 5.1) em vez de
  errar como a 5.3. Mantido por compatibilidade; registrado como desvio.

---

## ADR-003 — Testes rodam com JIT ligado **e** desligado

**Contexto.** O LuaJIT tem dois motores executando o mesmo bytecode. Um bug de
compatibilidade pode aparecer em apenas um deles (tipicamente: o interpretador
aceita, o trace compiler grava IR errado).

**Decisão.** O runner executa cada caso duas vezes, com `jit.on()` e `jit.off()`,
e trata os resultados como um único conjunto.

**Consequências.** Suíte ~2× mais lenta (ainda < 1 s) e cobertura real dos dois
caminhos. Casos que só fazem sentido com JIT ligado checam `jit.status()`.

---

## ADR-004 — `select(-1)` mantém o comportamento 5.1

**Contexto.** A 5.2 passou a rejeitar índice negativo em `select`. Mudar isso
quebraria código 5.1 existente sem ganho para código novo (ninguém depende de
*erro*).

**Decisão.** Manter o comportamento 5.1 (devolve o elemento a partir do fim) e
registrar como desvio `BEHAVIOUR-PIN(5.2)` na suíte. `select(0, ...)` continua
errando, como em todas as versões.

**Consequências.** A matriz marca `LUA52-SELECT-NEG` como `ABSENT`
deliberadamente. É uma lacuna aceita, não um esquecimento.

---

## ADR-005 — `rawlen`/`table.pack` são as primeiras entregas

**Contexto.** Priorização por uso × risco.

**Decisão.** A Etapa 1 é 100% aditiva e isolada em `lib_base.c`/`lib_table.c`,
sem tocar em `lj_meta`/`lj_record`. Isso permite estabelecer o fluxo
(teste vermelho → implementação → teste verde → matriz atualizada → commit)
com risco próximo de zero antes de encarar a VM.

**Consequências.** Ganho de conformidade rápido e um "padrão de fábrica" para
as etapas seguintes.

---

## ADR-006 — Documentação e estado vivem no repositório

**Contexto.** Organização do trabalho também existe em ferramentas externas
(Linear). Ferramentas mudam; o fork não pode depender delas para explicar a si
mesmo.

**Decisão.** `docs/compat/` é a fonte de verdade. O Linear espelha o mesmo
conteúdo em issues e documentos, mas nenhuma decisão existe **apenas** lá.
A matriz é gerada por código (`test/tools/inventory.lua`), nunca escrita à mão.

**Consequências.** Toda etapa tem custo extra de documentação — pago de propósito.

---

## ADR-008 — Fatiar `LJ_52` em vez de reimplementar a 5.2

**Contexto.** O fork já continha boa parte da 5.2 atrás de
`LUAJIT_ENABLE_LUA52COMPAT` (`LJ_52`), um flag tudo-ou-nada que mistura
superfície aditiva (`rawlen`, `table.pack`) com mudanças de comportamento
(`os.execute()`, `__len` em tabelas). Ligá-lo quebraria código 5.1; mantê-lo
desligado deixava compatibilidade na mesa; reimplementar duplicaria código
existente e testado.

**Decisão.** Três grupos independentes:
`LJ_52LIB` (aditivo, **ligado**), `LJ_52META` (metatabela, **ligado**, ADR-009)
e `LJ_52` (demais mudanças de comportamento, desligado). Cada grupo tem um
`LUAJIT_DISABLE_*` correspondente.

**Consequências.** Quem precisa de um binário estritamente 5.1 pode desligar
cada grupo. A documentação precisa manter a tabela de flags atualizada.

---

## ADR-009 — `__len`/`__pairs` em tabelas ligados por padrão

**Contexto.** Honrar `__len` e `__pairs` em tabelas é a única mudança desta
fase que um programa 5.1 **pode** observar: se ele pendura `__len`/`__pairs` numa
tabela e conta com o fato de serem ignorados.

**Decisão.** Ligar por padrão (`LJ_52META`). Quem pendura esses campos quer o
comportamento 5.2 — o caso contrário é um programa com um campo morto. E o
caminho rápido é preservado: a VM testa `metatable != NULL` e, em seguida, o
flag `nomm` que `lj_meta_len` mantém atualizado, então `#t` em tabela com
metatabela sem `__len` custa um teste de bit a mais (medido em `make bench`,
dentro do ruído).

**Consequências.** `LUAJIT_DISABLE_LUA52META` existe para quem discordar.

---

## ADR-010 — `__gc` para tabelas não entra agora

**Contexto.** A 5.2 passou a finalizar tabelas com `__gc`. O GC do LuaJIT é
incremental, separado por tipo, e a fila de finalização atual só conhece
`userdata`/`cdata`.

**Decisão.** Não implementar nesta fase: o custo (passada extra sobre tabelas,
risco de latência e de reentrância no GC) é desproporcional ao uso, e o upstream
também não tem. Fica como desvio documentado (`LUA52-GC-TABLE` = `ABSENT`).

**Consequências.** Código 5.2+ que depende de finalização de tabela precisa usar
`ffi.gc` ou `newproxy` explicitamente.

---

## ADR-011 — Bibliotecas novas são portes fiéis da referência, não reescritas

**Contexto.** `utf8`, `string.pack` e afins existem no Lua de referência como
código pequeno, autocontido e com semântica já especificada, incluindo
mensagens de erro. Reescrever "no estilo LuaJIT" multiplicaria as chances de
divergência silenciosa.

**Decisão.** Portar `lutf8lib.c` (5.4.9) quase literalmente, mudando só o que a
API 5.1 obriga (`luaL_register`, `lua_pushnil`, codificação inline no lugar de
`%U`). As expectativas de teste são validadas **contra um binário 5.4 real**
antes de entrarem na suíte: `test/cases/53_utf8.lua` roda nos dois.

**Consequências.** Cada função nova chega com contrato verificado por um oráculo
externo, não pela minha memória da especificação. Desvios ficam explícitos
quando a infraestrutura do LuaJIT impede o porte (caso do `charpattern`).

---

## ADR-007 — Erros e mensagens acompanham o Lua de referência

**Contexto.** Bibliotecas testam mensagens de erro (`pcall` + `match`) e código
de usuário as exibe.

**Decisão.** Ao portar funções da 5.4 (`string.pack`, `utf8`), as mensagens de
erro são copiadas da implementação de referência, inclusive o texto e o
número do argumento, em vez de inventar mensagens próprias.

**Consequências.** Porte um pouco mais verboso; testes de terceiros passam sem
ajuste.
