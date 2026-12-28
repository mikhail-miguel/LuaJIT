# Etapa 6c — auditoria de débitos e documentação de continuidade

Relatório de entrega. Commit auditado: **`e50b019`** — todas as referências
`arquivo:linha` deste relatório e do catálogo são relativas a ele. A etapa não
muda comportamento: não há tag, não há release, não há artefato.

Porta de entrada da documentação: [`../README.md`](../README.md). Catálogo:
[`technical-debt.md`](technical-debt.md).

## 1. O que foi feito

| frente | resultado |
|--------|-----------|
| catálogo de débitos | 50 itens (`DEBT-001`…`050`) com linha exata, evidência, impacto, critério, alternativa, custo/risco, recomendação e condição de encerramento |
| itens conhecidos da ordem da etapa | 16 itens re-verificados um a um no código atual: 15 confirmados, 1 não reproduzido |
| hipóteses | 5 (`H1`…`H5`), separadas dos confirmados, cada uma com o teste que a confirmaria |
| verificações que não acharam débito | 14, registradas para não serem reabertas |
| documentação de continuidade | `docs/README.md` (porta de entrada única) + `architecture`, `semantics`, `interfaces`, `build`, `operations` |
| correções indispensáveis à auditoria | 3 defeitos de medição/documentação (nenhum de comportamento) — §6 |
| verificação | clone limpo seguindo só a documentação: build, suíte 434/434, inventário sem diff — §7 |

Escopo respeitado: nenhuma funcionalidade nova, nenhum refactor, nenhum
conserto por oportunidade. As três correções de código/texto da §6 são as
únicas mudanças fora de `docs/` e todas têm justificativa registrada.

## 2. Contagens

Contadas mecanicamente do próprio catálogo (parse dos campos `Origem`,
`Categoria`, `Criticidade`, `Prioridade`), não à mão:

| origem | itens | crítica | alta | média | baixa |
|--------|-------|---------|------|-------|-------|
| fork | 34 | 1 | 4 | 13 | 16 |
| upstream, com impacto demonstrado | 4 | 0 | 3 | 0 | 1 |
| processo, CI e publicação | 12 | 0 | 2 | 6 | 4 |
| **total** | **50** | **1** | **9** | **19** | **21** |

Categoria: linguagem 18 (inclui ABI), cobertura de teste 7, CI 6, publicação 4,
manutenção/robustez 4, build 3, desempenho 3, documentação 3, formato 1,
escopo 1. Prioridade: **P1** 9, **P2** 18, **P3** 23.

Critério de criticidade (está no cabeçalho do catálogo, repetido aqui porque é o
que sustenta a tabela):

- **crítica** — corrompe memória ou estado, ou derruba o processo, com caminho
  de entrada alcançável por código Lua comum;
- **alta** — resultado errado em caso de uso plausível, ou falha silenciosa de
  isolamento/segurança, ou ausência de verificação que já deixou passar erro;
- **média** — comportamento divergente da referência em caso de uso legítimo mas
  raro, ou custo de manutenção que já obrigou trabalho manual;
- **baixa** — divergência declarada de superfície, ou limpeza sem impacto
  observável.

Prioridade combina criticidade com custo: **P1** = crítico ou alta com custo
trivial; **P2** = alta com custo real, ou média que bloqueia a etapa seguinte;
**P3** = o resto.

## 3. Os dez mais importantes, em ordem

A ordem não é a da criticidade pura: ela é a ordem em que resolver reduz mais
risco por unidade de trabalho.

1. **DEBT-001** (`lj_bc.h:103-125` × `lj_bcdump.h:39`) — única crítica. Um
   `string.dump` de qualquer build anterior é aceito pelo build atual e derruba o
   processo: o campo de versão do formato não foi bumpado quando a etapa 4
   renumerou os opcodes. Uma linha de correção, um teste. Nada abaixo vale mais.
2. **DEBT-039** (`.github/workflows/multiarch.yml`) — o push não roda a suíte em
   x86-64, que é a arquitetura de desenvolvimento e a das releases. Um erro de
   x64 passa por todos os commits e só aparece na tag. Custo: um job de três
   linhas.
3. **DEBT-044** (`multiarch.yml`, `Makefile`) — `make compat` (matriz + benchmark
   + checagem de inventário) só roda na release. Toda contagem que este relatório
   apresenta depende de um comando que nenhum push executa: número que ninguém
   confere é número que apodrece. Uma linha no job do item 2 resolve.
4. **DEBT-040** (`multiarch.yml:123`) — `continue-on-error` no ppc faz o run
   verde mentir: o run `52260368202` está `success` e contém `::error::` do ppc.
   Manter o passo não bloqueante é correto; esconder o estado não é.
5. **DEBT-024** (`lj_arch.h:750-777`) — três flags de build documentadas
   (`DISABLE_LUA52LIB`, `52META`, `54LIB`) compilam e quebram a suíte: 26, 18 e
   36 falhas de 434. A documentação promete um build que não existe.
6. **DEBT-002** (`lj_record.c:2785-2790`) — uma função com `<close>` nunca é
   gravada: 12 tentativas de traço, todas `NYI: bytecode UCLO`. O custo de
   desempenho recai sobre qualquer código que adote o recurso recém-entregue.
7. **DEBT-005** (`lib_base.c:115` + sete `.dasc`) — `ipairs` não honra
   `__index`; a tentativa anterior segfaultou e foi revertida. É a lacuna de 5.3
   de maior visibilidade, e a que já consumiu uma tentativa.
8. **DEBT-003** (`lj_carith.c`, `lj_meta.c:230`) — `//` existe para números e não
   para cdata: `7LL // 2LL` levanta erro. Operador entregue pela metade.
9. **DEBT-032** (parser, `lj_parse.c`) — `local _ENV = {…}` compila, roda e não
   isola nada: falha silenciosa com consequência de sandbox, a pior classe de
   divergência.
10. **DEBT-037** (`multiarch.yml`, `docs/architecture.md`) — x86, ppc e mips
    nunca executaram a suíte; ppc aborta em `0xfc17048e` com e sem JIT. O item
    inclui a exigência de a matriz de arquitetura dizer isso em vez de mascarar.

Ficaram fora do topo, de propósito: `DEBT-036` (x86 não monta com GCC 12 —
idêntico no upstream, só entra no catálogo pelo impacto concreto) e `DEBT-025`
(sem alvo de sanitizador — a receita já está escrita, falta virar alvo).

## 4. Confirmado, hipótese e impossível de verificar

**Confirmados por medição ou leitura de código (os 15 itens da ordem, todos):**
`ipairs` sem `__index` (0 iterações com metatabela); `utf8.charpattern` sem NUL
(`("a\0b"):gsub(utf8.charpattern,"X")` -> `XX`, o NUL fica); `string.pack` de
`i16` acima de 2^53 (`2^53+1` volta `9007199254740992`); `math.randomseed` sem
retorno (0 valores); `math.random(0)` em 53 bits; `collectgarbage("generational")`
e `"incremental"` aceitos com um único coletor (`"count"` devolve 1 valor);
`debug.setcstacklimit` stub; `__gc` de tabela nunca roda (finalizador não
chamado após dois `collectgarbage`); `yield` dentro de `__close` (`attempt to
yield across C-call boundary`); `coroutine.close` rodando `__close` fora do
thread da corrotina (`coroutine.running() == co` é `false` dentro do
metamétodo); `BC_TBC` NYI no gravador (12 x `NYI: bytecode UCLO`); ppc mascarado
pelo `continue-on-error`; release criada à mão; `gh release create --target`
pondo a tag no head; e as áreas onde a guideline de estilo/documentação não
está aplicada.

**Não reproduzido:** nenhum item da ordem. A única hipótese derrubada é uma
sub-afirmação do item 2 — a de que `utf8.charpattern` casaria NUL *por
acidente*: o padrão simplesmente não casa NUL, que é a divergência em si, não um
segundo defeito.

**Hipóteses (`H1`…`H5`) — não são débitos até haver evidência:** custo de
`lua_State` maior que o upstream para embedders; perda de desempenho de `//`
frente a `/` em laço quente; custo de memória do vetor de `<close>`; divergência
de `__eq`/`__lt` entre interpretador e gravador em cdata; sensibilidade de
`lib_ffi.c` a mudança de layout de `cdata`. Cada uma tem no catálogo o
experimento que a confirmaria.

**Impossível de verificar neste ambiente — declarado como lacuna, não como
débito resolvido:**

- execução em **ppc** e **mips/mips64** (emulador aborta antes do `luajit`);
- execução em **x86** (não monta — `DEBT-036`);
- **dump de bytecode entre arquiteturas** (sem `-m32` no host, sem emulador com
  sysroot compatível);
- **desempenho absoluto**: `make bench` roda, mas não há máquina de referência
  nem baseline upstream no repositório, então nenhum número de benchmark deste
  relatório sustenta afirmação de regressão — por isso nenhum é citado.

## 5. Documentos: criados, corrigidos, removidos por duplicação

**Criados** (todos versionados, todos com cabeçalho dizendo para que servem e
para quem):

- `docs/README.md` — porta de entrada única; tabela "se você quer… leia";
  estado em uma linha; o comando que valida a matriz.
- `docs/architecture.md` — mapa de diretórios, fluxo de execução
  (lexer → parser → bytecode → dispatch → gravador → asm), GC, modelos de dados
  centrais, fronteiras de contrato, mapa da suíte.
- `docs/semantics.md` — a regra "nada sai sem incompatibilidade provada por
  teste", classes de mudança aditiva × mudança de significado, modelo numérico,
  convenções de erro/resultado, veredictos da matriz, procedimento para
  adicionar compatibilidade, lista de não-fazer.
- `docs/interfaces.md` — superfície pública Lua, API/ABI C (5.2+ ausente,
  `lua_State` cresceu), contratos internos com pré/pós-condição, contratos das
  ferramentas.
- `docs/build.md` — dependências, alvos, tabela de flags com o que o CI nunca
  constrói, cross-build (receita Debian+qemu, shim zig), estado real por
  arquitetura, receita de sanitizador verificada.
- `docs/operations.md` — instalar, testar, depurar, publicar release e `.deb`
  com as três armadilhas conhecidas, recuperação de falhas conhecidas,
  manutenção, verificação de clone limpo.
- `docs/audit/technical-debt.md` — o catálogo.
- `docs/audit/6c-report.md` — este relatório.

**Corrigidos** (documento → o que estava errado → correção):

| documento | defeito | correção |
|-----------|---------|----------|
| `docs/compat/01-inventory.md` | números de 6b (55/7/29) e contagem de 91 checks | 87 checks = 52/6/29, com a nota de deduplicação |
| `docs/compat/03-state.md` | "432 execuções" e "434 testes" misturados com 217 casos | 217 casos = 434 execuções, em todas as ocorrências; seção da etapa 6c |
| `docs/compat/05-pending.md` | 268 linhas de pendências duplicando o catálogo, incluindo duas afirmações falsas (`__call` limite 7, `UCLO` só x86/x64) | rescrito como fila curta + riscos + não-débitos; as duas afirmações falsas removidas e registradas em `DEBT-047` |
| `docs/compat/README.md` | não apontava para o catálogo nem dizia qual documento manda | ponteiros para `audit/` e regra "catálogo é a fonte única" (ADR-022) |
| `docs/compat/04-decisions.md` | faltavam as decisões desta etapa | ADR-022 (fonte única), ADR-023 (como contar), ADR-024 (`BCDUMP_VERSION`) |
| `docs/releases/README.md` | nada dizia que 6c não gera release | nota explícita |
| `docs/compat/06-style.md` | tabela de aplicação do guia parava na 6b | linha para o conjunto de 6c |
| `.github/workflows/multiarch.yml` | comentário mandava usar `gcc-multilib` para ppc/arm | comentário certo (`i686-linux-gnu-gcc -static`, multilib conflita com armhf) |
| `src/lib_base.c` (`compat_coroutine_reset`) | comentário dizia que `<close>` "ainda não existe" | diz que quem fecha é o chamador, e por quê |
| `test/tools/inventory.lua` | quatro verificações duplicadas inflavam a contagem | 87 checks (ver `DEBT-021`) |
| `docs/compat/matrix.md`, `baseline.txt` | derivados das contagens antigas | regerados |

**Removidos por duplicação:** nenhum arquivo. A duplicação era de *conteúdo* —
`05-pending.md` repetia o catálogo e `03-state.md` repetia números em três
formatos. Ambos foram reduzidos a ponteiros. Notas históricas de release
(`compat-6.md`, `compat-6b.md`) **não** foram reescritas: por ADR-023 elas são
registro da etapa, com os números da época; só afirmações falsas sobre o código
atual foram corrigidas.

## 6. As três correções de medição/documentação

Nenhuma muda comportamento; todas são necessárias para que a auditoria meça o
que diz medir.

1. **`test/tools/inventory.lua`** — quatro verificações apareciam duas vezes; a
   matriz contava 91 checks onde havia 87. Sem isso, todo número do catálogo
   estaria inflado. `DEBT-021`, fechado.
2. **"434 testes"** — são 217 casos executados duas vezes (JIT ligado e
   desligado). O número certo é 434 *execuções*; chamar de testes confundia a
   contagem com a do inventário. `DEBT-023`, fechado; ADR-023 fixa a regra.
3. **`docs/compat/05-pending.md`** — duas afirmações que o código desmente
   (`__call` com limite de 7 níveis; `UCLO` com caminho rápido só em x86/x64) e
   a lista de pendências duplicando o catálogo. `DEBT-047`, fechado.

Correções de código que **não** foram feitas, de propósito: `DEBT-001` (uma
linha, mas muda o formato de dump e exige teste novo — é trabalho de correção,
não de auditoria; está no topo da fila), `DEBT-039`/`044`/`040` (CI) e
`DEBT-024` (flags). Todas estão registradas com condição de encerramento.

## 7. Verificação da entrega

Tudo abaixo foi executado nesta etapa; os números são os medidos.

| verificação | comando | resultado |
|-------------|---------|-----------|
| suíte, JIT ligado e desligado | `make test` | 217 casos, **434 execuções, 434 passed** |
| só JIT | `make test LUAJIT_TEST=./test/run.lua` com `-joff` removido | **217/217** |
| GC64 | `make XCFLAGS=-DLUAJIT_ENABLE_GC64` + suíte | **434/434** |
| ASan | receita de `docs/build.md` §5 | **434/434**, sem relatório |
| flags de build | 3 builds com `-DLUAJIT_DISABLE_*` | 408 / 416 / 398 de 434 → `DEBT-024` |
| inventário | `make inventory` | **87 checks: 52 OK, 6 partial, 29 absent** |
| contagens | parse mecânico do catálogo | 50 itens; tabelas da §2 |
| clone limpo | `git clone` + só o que está em `docs/` | build OK, `434 passed`, `make inventory` **sem diff** |
| ppc | `qemu-ppc-static src/luajit test/run.lua` | aborta em `0xfc17048e` com e sem JIT → segue pendente, **não resolvido** |

O clone limpo é a prova da §4 do pedido: o repositório clonado, com apenas a
documentação produzida, chega a binário que passa a suíte inteira e reproduz a
matriz byte a byte. Os passos estão em [`../build.md`](../build.md) §1 e
[`../operations.md`](../operations.md) §6.

## 8. Rastreabilidade — débito → issue

Crítica e alta têm issue própria; o resto foi agrupado por tema (sem issue por
item trivial). Projeto *LuaJIT — Compatibilidade Lua 5.2 → 5.5*.

| débito | criticidade | issue |
|--------|-------------|-------|
| DEBT-001 | crítica | MIK-84 |
| DEBT-039 | alta | MIK-85 |
| DEBT-040 | alta | MIK-86 |
| DEBT-024 | alta | MIK-87 |
| DEBT-002 | alta | MIK-88 |
| DEBT-005 | alta | MIK-89 |
| DEBT-003 | alta | MIK-90 |
| DEBT-032 | alta | MIK-91 |
| DEBT-036 | alta | MIK-92 |
| DEBT-037 | alta | MIK-93 |
| DEBT-004, 006–014, 028–031, 033, 034 | média/baixa (linguagem) | MIK-94 |
| DEBT-041–046, 048, 049 | média (processo/CI/publicação) | MIK-95 |
| DEBT-015–020, 022, 025–027, 038, 050 (+021, 023, 047 fechados) | média/baixa (manutenção/build/teste) | MIK-96 |

Nenhum item do catálogo ficou sem registro: os 50 aparecem nesta tabela ou no
`DEBT-035` (escopo das etapas 7/8, que já é o roteiro do plano e não um débito a
corrigir).

## 9. Ordem recomendada

**Antes da etapa 7** (fecham risco aberto, não mudam linguagem):

1. `DEBT-001` — bump de `BCDUMP_VERSION` + teste com dump antigo embutido.
2. `DEBT-039` + `DEBT-044` no mesmo job — suíte x86-64 e `make compat` por push.
3. `DEBT-040` — estado do ppc visível no resumo do run.
4. `DEBT-048` — verificação de clone limpo reaproveitando a receita da §7.
5. `DEBT-024` — decidir flag por flag: governar por `H.features` ou remover com
   ADR.
6. `DEBT-025` — transformar a receita de ASan em alvo do Makefile.

**Depois da etapa 7** (linguagem e desempenho, quando a superfície estiver
fechada):

1. `DEBT-005` e `DEBT-003` — as duas lacunas de 5.3 que já custaram tentativa,
   com os testes que pegaram o segfault escritos **antes**.
2. `DEBT-002` — `<close>` no gravador, com medição antes e depois.
3. `DEBT-032` — decisão final sobre `_ENV` (implementar ou ADR de não-suporte).
4. `DEBT-037`/`036` — execução em x86, ppc e mips; até lá, matriz declarando o
   estado real.
5. `DEBT-041`/`049`/`042` — publicação por workflow, tag presa ao commit,
   artefatos com checksum.
6. O lote de `MIK-94`/`MIK-96` por último: cada um é aditivo e isolado.

## 10. Se algo invalidou etapa anterior

Nada invalidou. Duas coisas **quase** invalidaram e estão registradas:

- a contagem de checks (91 → 87) vinha de duplicação no `inventory.lua`, não de
  compatibilidade a menos: os itens são os mesmos, o denominador é que estava
  inflado;
- o resultado de 6b em ppc continua o que foi entregue (build verde, execução
  bloqueada pelo emulador). A etapa 6c não o reclassifica como resolvido; ela
  apenas exige que o verde do CI não o esconda (`DEBT-040`).

Nenhum número de 6a/6b precisou ser refeito além das duas correções da §6, e
nenhuma conclusão de etapa anterior caiu.
