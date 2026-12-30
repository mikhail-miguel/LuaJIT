# Regras de semântica e de compatibilidade entre versões de Lua

Este é o documento que decide **o que significa "compatível"** neste fork. Quem
for acrescentar comportamento lê isto antes; quem for revisar usa isto como
critério. As decisões por trás de cada regra estão em
[`compat/04-decisions.md`](compat/04-decisions.md) (ADRs).

## 1. A regra que manda em todas

> **Nenhum recurso é removido, e nenhum programa Lua 5.1 válido muda de
> significado, a menos que exista incompatibilidade concreta provada por teste.**

"Provada por teste" quer dizer: um caso na suíte que mostre o conflito, com o
comportamento das duas versões lado a lado, e um ADR registrando a escolha. Se
não houver conflito, as duas superfícies convivem (`math.mod` **e** `math.fmod`,
`package.loaders` **e** `package.searchers`, `setfenv` **e** `load` com
ambiente). A trava executável dessa regra é `test/cases/legacy_surface.lua`
(ADR-012): ele falha se alguém remover um nome antigo.

## 2. Duas classes de mudança

| classe | exemplo | padrão | como ligar/desligar |
|--------|---------|--------|---------------------|
| **aditiva** | `rawlen`, `table.pack`, `utf8.*`, `string.pack`, `warn`, `coroutine.close`, `math.type` | **ligada por padrão** | `-DLUAJIT_DISABLE_LUA52LIB` / `-DLUAJIT_DISABLE_LUA54LIB` (`src/lj_arch.h:750-777`) |
| **muda o significado de um programa 5.1** | `__len`/`__pairs` em tabela, `os.execute()` devolvendo `(ok, "exit", code)`, comparação relaxada de `__lt`/`__le` | **desligada por padrão**, salvo a exceção abaixo | `-DLUAJIT_ENABLE_LUA52COMPAT` (`LJ_52`) |

Exceção registrada: `LJ_52META` (metatabela de tabela: `__len`, `__pairs`,
`__ipairs`) está **ligado por padrão** porque só muda o significado de um
programa 5.1 que anexe esses metamétodos a uma tabela e conte com a ignorância
deles (ADR-009). `docs/compat/matrix.md` mede o resultado, item por item.

> **Atenção operacional:** os três `LUAJIT_DISABLE_*` compilam, mas **quebram a
> suíte cobre as três flags desde a 6d (ADR-026): cada build roda os casos
> aplicáveis e **pula, com o motivo na saída**, os que dependem da superfície
> desligada (44/32/34 pulos, 0 falhas). Quem precisar deles tem de passar a
> governar os casos por `H.features` antes (o harness já expõe o mecanismo).

## 3. O modelo de número (a regra que mais confunde)

Este runtime **não tem subtipo inteiro**. "Inteiro" é uma propriedade do
**valor**: número redondo que caberia num inteiro de 64 bits.

* `math.type(3)` → `"integer"`, `math.type(3.0)` → `"integer"` (ADR-002,
  ADR-021). Um build `LJ_DUALNUM` (arm, arm64, ppc) guarda inteiros de 32 bits
  como subtipo interno, mas a resposta pública é a mesma.
* Região exata: **até 2^53**. Acima disso, `string.pack` de `i16`/`I16`
  arredonda (ADR-013) e `math.random(0)` entrega 53 bits (DEBT-014).
* `math.maxinteger`/`math.mininteger` **não existem** de propósito (ADR-017):
  anunciar `2^53-1` faria comparações contra a referência darem errado.
* **Regra de código:** nunca decida presença de número com `tvisnum()` — ele é
  falso para o subtipo inteiro dos alvos `LJ_DUALNUM`. Use
  `tvisnumber()`/`tvisint()` ou `math_number_value()` (`src/lib_math.c:266`).
  A etapa 6b corrigiu quatro funções que violavam isso (ADR-021).

## 4. Mensagens de erro e resultados

As mensagens são as da referência, incluindo o número do argumento (ADR-007).
Exemplos fixados por teste: `bad argument #1 to 'char' (value out of range)`,
`variable 'x' got a non-closable value`, `cannot close a running coroutine`.
Resultados de borda seguem a mesma regra, e quando a referência mudou entre
5.3 e 5.4 a escolha está na matriz: `coroutine.close` devolve `true`/`false,erro`
(ADR-019), `math.randomseed` **não** devolve nada (DEBT-014), `collectgarbage`
devolve o modo realmente em uso.

## 5. O que "conforme" quer dizer na matriz

[`compat/matrix.md`](compat/matrix.md) é gerado por
`test/tools/inventory.lua`. Os três veredictos têm significado preciso:

| veredicto | significado | consequência |
|-----------|-------------|--------------|
| **OK** | a sonda da referência passa sem ressalva | nada a fazer |
| **PARTIAL** | a funcionalidade existe e diverge num ponto declarado | precisa de linha em ADR **e** de teste que fixe o desvio |
| **ABSENT** | a funcionalidade não existe | precisa de linha em `05-pending.md`/catálogo com prioridade |

Um PARTIAL sem ADR é defeito de processo; um ABSENT que não está em nenhuma
lista é defeito de documentação. A etapa 6c conferiu os 35 não-OK um a um
([`audit/technical-debt.md`](audit/technical-debt.md), seção "Verificações").

## 6. Superfície por versão (resumo operacional)

| versão | o que o fork entrega | o que falta (ver catálogo) |
|--------|----------------------|----------------------------|
| **5.1** | tudo — é a base, e não pode quebrar | — |
| **5.2** | `rawlen`, `table.pack`/`unpack`, `package.searchers`, `coroutine.running` com dois resultados, `debug.get/setuservalue`, metatabela de tabela, `load` com ambiente, `__gc` em tabelas, `_ENV` lexical opt-in por chunk (`tE`) | dump lexical e bytecode com `E` recusados, `select(-1)` (DEBT-034), C API 5.2 (etapa 8) |
| **5.3** | `//` e `__idiv`, `math.type`/`tointeger`/`ult`, `floor`/`ceil` inteiros, `string.pack`/`unpack`, `utf8` completo, `math.random` inteiro | inteiros de 64 bits (por desenho), `ipairs` com `__index` (DEBT-005), `//` em cdata (DEBT-003), operadores bit a bit de 64 bits e seus metamétodos |
| **5.3** `utf8.charpattern` | casa qualquer sequência UTF-8 válida | o padrão do LuaJIT é `"[\1-\127\194-\253][\128-\191]*"` e **não** casa o byte NUL (ADR-011). Alternativa sem depender do padrão: iterar com `utf8.offset`/`utf8.codepoint`, ou `gmatch("[\0-\127\194-\253][\128-\191]*")` com o intervalo começando em `\0` |
| **5.4** | `<const>`, `<close>`/`__close`, `warn`, `coroutine.close`, `debug.setcstacklimit`, `__name`, modos de `collectgarbage`, `table.move`, `math.maxinteger` ausente por decisão; `for` com controle somente leitura atrás de `LUAJIT_ENABLE_LUA55COMPAT` | `yield` em `__close` (DEBT-006), `__close` na thread certa (DEBT-007), `istailcall` (DEBT-031), `<close>` em laço quente com JIT (DEBT-053, crítico) |
| **5.5** | `global` (comando contextual, modo estrito por chunk, `<const>`), `table.create` | `collectgarbage("param")`, limite de cadeia `__call` de 15, C API 5.5; e, como desvio declarado, `global 'x' already defined` em execução (DEBT-051) |

### Ambiente lexical por chunk

```lua
local env = {x = 41}
local f = assert(load("return function() return x + 1 end", "=demo", "tE", env))
local g = f()
assert(g() == 42)
local bytes, err = string.dump(g, true)
assert(bytes == nil and err == "cannot dump lexical _ENV function (mode E)")
```

O modificador `E` ativa a resolução lexical em código-fonte. O ambiente omitido
ou `nil` mantém o ambiente corrente. `setfenv` altera somente o ambiente 5.1.
`local _ENV` sombreia a ligação no modo lexical. Sem `E`, o nome continua
ordinário e não isola acessos globais. A validação de `global` vale nos dois modos.

`string.dump` recusa qualquer função definida no texto compilado com `E`,
mesmo sem capturas, antes de processar as opções de depuração. `lua_dump`
retorna um código diferente de zero sem chamar o escritor. A entrada binária
com `E` também é recusada. Sem `E`, dumps legados continuam aceitos e as
upvalues recarregadas começam em `nil`, inclusive uma chamada `_ENV`.
Um dump lexical antigo sem marcador não pode ser identificado. Recompile o
fonte com `tE`. Veja [ADR-063 e provas](audit/env-per-chunk.md).

## 7. Como acrescentar compatibilidade (procedimento)

1. Confira a referência **executando-a**, não de memória (o projeto usa o
   interpretador 5.4.9 e o código-fonte oficial como oráculo).
2. Escreva o caso de teste primeiro, em `test/cases/<versão>_<área>.lua`, com
   cabeçalho dizendo o que fixa e por quê.
3. Implemente de forma aditiva; se a mudança puder alterar um programa 5.1,
   coloque-a atrás de flag e registre em ADR.
4. Se houver desvio, marque `PARTIAL` na sonda correspondente de
   `test/tools/inventory.lua` **e** escreva o ADR.
5. `make compat` (test + inventory); a matriz regenerada entra no mesmo commit.
6. Atualize `compat/03-state.md`, o catálogo (`audit/technical-debt.md`) e, se
   for o caso, a fila em `compat/05-pending.md`.

## 8. Regras de não-fazer

* Não remover nome antigo de `_G`, de biblioteca ou de `package`.
* Não trocar mensagem de erro existente sem ADR e sem ajustar o teste que a fixa.
* Não decidir número/`nil` por `tvisnum()` (ver §3).
* Não introduzir abstração nova sem necessidade: o fork é uma camada de
  biblioteca sobre um runtime existente (ver
  [`compat/06-style.md`](compat/06-style.md)).
* Não aceitar opção e ignorar o efeito em silêncio, exceto quando a referência
  também ignora — e nesse caso o ADR diz que é de propósito (DEBT-009/DEBT-010).
