# 06 — Diretrizes de código e onde elas já foram aplicadas

Documento vivo. Registra as diretrizes permanentes de código do projeto e, para
cada uma, **onde já está aplicada e onde ainda falta** — que é o que o dono do
projeto pediu ao aprovar as Etapas 2 e 3.

Regra de escopo: as diretrizes valem para **todo arquivo tocado a partir da
Etapa 3b** e para a revisão do que já foi feito. Elas não autorizam reescrever o
núcleo do LuaJIT inteiro: uma reformatação em massa do VM e do trace compiler
destruiria a revisão por diff e arriscaria o desempenho. O que vale é
**normalizar ao tocar** e usar o padrão novo em todo arquivo novo.

## 1. As diretrizes

### 1.1 Documentação

* Cada arquivo tem um cabeçalho explicando **o que é**, **de onde veio** (porte
  de qual arquivo/versão do Lua, quando for o caso) e **por que existe** neste
  ponto da árvore.
* Cada função tem comentário com **finalidade, entradas, saídas e efeitos**
  (incluindo "levanta erro" e "avança estado").
* Cada trecho não trivial tem comentário explicando **o motivo da escolha** —
  não o que a linha faz, e sim por que ela é assim.
* Nada de repetir o óbvio (`/* incrementa i */`).
* Comentários e documentação do projeto são em português; comentários de código
  C, em inglês, para casar com o restante do LuaJIT e com o upstream.

### 1.2 Estilo de código

* **Fluxo principal contínuo, procedural.** Uma função lê de cima para baixo;
  sem camadas de indireção, sem fábricas de função, sem "framework".
* **Explicitação sintático-operacional.** Nada de mágica implícita: quem lê vê
  a ordem das operações e as condições.
* **Nomenclatura autoexplicativa**, com palavras completas (`packstate`,
  `totalsize`, `alignment`, `strpack_posrelat`), não abreviações criativas.
* **Concisão de implementação** e **minimização de abstrações**: só se cria
  função ou tipo quando há reutilização real ou quando o nome documenta uma
  regra (`strpack_getdetails`, `strpack_checkrange`).
* **Variáveis intermediárias só com função identificável** — se o nome não
  explica por que a variável existe, ela não deve existir.
* **K&R** nos arquivos com chaves: chave de abertura na mesma linha da
  declaração/condição; `else`/`else if` na linha do fechamento anterior. O
  código C do LuaJIT já é assim; o padrão é mantido.
* **Agrupar instruções relacionadas na mesma linha** quando formam uma unidade
  lógica (`buff[0] = x; buff[1] = y;`), separando por linha em branco as
  mudanças de finalidade.

## 2. Onde já está aplicada

| arquivo / área | situação |
|----------------|----------|
| `src/lib_strpack.c`, `src/lib_strpack.h` (novos, Etapa 3b) | **padrão completo**: cabeçalho com procedência e justificativa de existir em arquivo próprio, comentário em toda função com entradas/saídas/efeitos, comentário de motivo nos trechos sutis (modelo de inteiros, alinhamento, recusa de fração), K&R, nomes por extenso |
| `src/lib_utf8.c` (novo, Etapa 3) | padrão completo; cabeçalho explica as adaptações em relação ao `lutf8lib.c` e o desvio de `charpattern` |
| `src/lib_math.c` — `math_random`, `math_randomcheckintegral`, `math_randomseed`, `math_mod` | funções reescritas na Etapa 3b com o padrão completo, incluindo o motivo de cada guarda e de cada mensagem |
| `src/lj_ffrecord.c` — `recff_math_random`, `recff_math_randomconst`, `recff_math_randomwhole`, `recff_math_randomorder` | reescritas na Etapa 3b, com o comentário explicando por que constantes são avaliadas em tempo de gravação e por que a guarda usa `m <= floor(m)` |
| `src/lib_table.c` — `table_setn`; `src/lib_string.c` — alias `gfind` e registro de `pack` | documentados na Etapa 3b |
| `src/lj_errmsg.h` — `NOINT`, `INTVL` | bloco comentado explicando que os textos são os da referência |
| `test/cases/53_utf8.lua`, `53_strpack.lua`, `53_math.lua`, `legacy_surface.lua` | cada teste tem cabeçalho dizendo o que fixa e por que; expectativas validadas contra o interpretador de referência |
| `test/tools/bench.lua`, `inventory.lua` (novas sondas) | cabeçalho e comentários de motivo em cada workload/sonda |
| `docs/compat/*.md` | estrutura, ADRs e pendências mantidos a cada etapa |

## 3. Onde ainda falta aplicar

| área | o que falta | por que não agora |
|------|-------------|-------------------|
| `src/lj_*.c` e `src/lj_*.h` (núcleo: VM, GC, parser, trace compiler) | comentários de finalidade/motivo nos trechos que formos tocar | reescrever comentários do núcleo inteiro é um diff de milhares de linhas que esconde as mudanças funcionais; normalizar **ao tocar** |
| `src/vm_*.dasc` (sete back-ends) | mesma regra | idem, e cada arquivo é gerado por macro-assembler onde comentário errado custa caro |
| `src/lib_*.c` não tocados (base, io, os, package, debug, bit, ffi, jit, buffer) | documentação no padrão novo | entram quando a etapa correspondente os tocar (Etapas 4 a 9) |
| testes anteriores à Etapa 3b (`test/cases/regression/*`, `52_*.lua`) | cabeçalhos mais completos | foram escritos antes da diretriz; revisão oportunista |

### Etapa 5 — o que foi tocado e como (ADR-019)

| arquivo / símbolo | como a diretriz foi aplicada |
|-------------------|------------------------------|
| `src/lib_base.c` — `warn`, `compat_warn_enabled` | cabeçalho com entradas/saídas/efeitos, motivo do estado por processo e do `@...` engolido |
| `src/lib_base.c` — `coroutine_close`, `compat_coroutine_reset` | comentário explicando cada uma das quatro respostas, o que é liberado e onde `<close>` vai entrar |
| `src/lib_base.c` — `collectgarbage`, `compat_gc_mode_option` | motivo de responder antes do `lua_gc()` e por que o modo é sempre "incremental" |
| `src/lib_debug.c` — `debug_setcstacklimit` | comentário dizendo por que é stub e o que a 5.4.3+ faz |
| `src/lj_strfmt.c` — `strfmt_objname`, `lj_strfmt_obj` | motivo do `SBuf` próprio (buffer temporário em uso) e do caminho rápido preservado |
| `src/lj_arch.h` — `LJ_54LIB`; `src/host/buildvm_lib.c` | flag documentada com o único caso em que muda comportamento, e o pré-processador do buildvm ensinado a respeitar as flags do fork |
| `src/lj_errmsg.h` — `CCLOSERUN`, `CCLOSENORM` | comentário ligando cada mensagem ao caso de `coroutine.close` que a levanta |
| `test/cases/54_lib.lua`, `test/tools/inventory.lua`, `test/cases/regression/02_metamethods.lua` | cabeçalho por caso com o motivo e a origem da expectativa; o pin de `__name` foi invertido com a explicação |

### Etapa 4 — o que foi tocado e como

| arquivo / símbolo | como a diretriz foi aplicada |
|-------------------|------------------------------|
| `src/lj_vmmath.c` — `lj_vm_idiv` | função curta com cabeçalho dizendo entradas, saída e por que o piso é feito com `floor(x/y)` e não com ajuste de sinal |
| `src/lj_vmmath.c` — `foldarith_index` | comentário explicando o motivo de existir (a ordem dos `OPR_*` deixou de coincidir com a das IR) e o que aconteceria sem ele |
| `src/lj_lex.c`, `src/lj_lex.h` — token `TK_idiv`, `IDIV_TOKEN_TEXT` | o texto do token vive em macro própria porque `//` dentro de argumento de macro em C vira comentário |
| `src/lj_parse.c` — `bcemit_arith`/`BC_IDIV*`, `LJ_STATIC_ASSERT` | asserts estáticos vizinhos documentam qual invariante de ordem eles protegem |
| `src/lj_meta.c` — `MM_idiv` em `lj_meta_arith` | comentário na ramificação numérica dizendo que ela é a única forma alcançável sem subtipo inteiro |
| `src/lj_record.c` — gravação de `BC_IDIV*` | comentário explicando por que a gravação é `IR_DIV`+`FPMATH FLOOR` em vez de um `IR_` novo |
| `src/lib_math.c` — `math_type`, `math_tointeger`, `math_ult` | padrão completo: cabeçalho de função com entradas/saídas, comentário no trecho da faixa de 64 bits |
| `src/lib_base.c` — `ipairs_aux` | **alteração revertida**; o comentário final é o do upstream. A tentativa documentou o contrato de resultados de fast function, que fica registrado em `05-pending.md` |
| `test/cases/53_idiv.lua`, `53_math_type.lua`, `test/tools/inventory.lua`, `test/tools/bench.lua` | cabeçalhos no padrão dos testes da 3b, com o motivo de cada caso e a separação explícita dos desvios |
| `doc/` (manuais HTML) | seção dizendo o que é compatibilidade e o que é extensão (ADR-012) | depende da Etapa 9 (C API), quando a superfície estabiliza |

## 4. Como isso é verificado

Não existe (ainda) um formatador automático no projeto; a verificação é por
revisão e pelos próprios testes:

* `make test` roda a suíte com JIT ligado e desligado — é o que pega divergência
  de semântica entre interpretador e código compilado (foi assim que o bug de
  `math.random(0)` apareceu).
* `make inventory` mostra, item por item, se uma etapa derrubou algo.
* `make bench` mostra se uma etapa custou desempenho.

Uma checagem de estilo automatizada (`astyle`/`clang-format` com o perfil do
LuaJIT) está registrada como pendência em [`05-pending.md`](05-pending.md),
porque o upstream não mantém arquivo de configuração e inventar um agora
reformataria a árvore inteira.
