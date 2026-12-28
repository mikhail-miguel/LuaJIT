# 7 — Evidência da etapa 7 (linguagem 5.5)

Registro de medição, não de opinião. Cada linha abaixo foi produzida por um
comando executado e é reproduzível pelos passos da seção "Como reproduzir".
Quando algo não foi verificado, está dito.

## 1. A referência

A etapa 7 valida contra a **Lua 5.5**, e a referência usada aqui é o espelho
oficial no GitHub, porque `lua.org` está fora do alcance de rede deste ambiente:

```sh
git clone --depth 1 --branch v5.5.1 https://github.com/lua/lua /tmp/lua551
cd /tmp/lua551 && make all          # gcc -O2, sem readline
./lua -v                            # Lua 5.5.1  Copyright (C) 1994-2026 Lua.org, PUC-Rio
```

| item | valor |
|------|-------|
| repositório | `github.com/lua/lua`, tag `v5.5.1` |
| commit | `7579fc9` — "Small change in scope of variables in repeat-until", 2026-07-23 |
| build | `make all`, gcc, `-O2`; binário `./lua` no próprio tree (não instalado) |
| `-v` | `Lua 5.5.1  Copyright (C) 1994-2026 Lua.org, PUC-Rio` |
| ressalva | a tag do espelho é a árvore de desenvolvimento do PUC-Rio, não o tarball de `lua.org` (que este ambiente não alcança). O `-v` concorda com 5.5.1; o conteúdo é o do commit acima, não o do tarball |

Comparações usam o binário do fork no commit em que este documento foi escrito
(`make -j8` → `src/luajit`).

## 2. `global`: palavra reservada ou palavra contextual?

O inventário (`01-inventory.md`) supunha "reserva de palavra". **A medição
derruba essa suposição**: em 5.5, `global` só é palavra-chave em posição de
comando, seguida de um Nome ou de `*`; em todo o resto continua identificador.

| construção | 5.1 (fork) | 5.5.1 (referência) |
|------------|-----------|---------------------|
| `local global = 1; return global` | ok, 1 | ok, 1 |
| `global = 1; return rawget(_G,"global")` | ok, 1 | ok, 1 |
| `local t = {global = 7}; return t.global` | ok, 7 | ok, 7 |
| `function f(global) return global end` | ok | ok |
| `t:global()` | ok | ok |
| `for global = 1, 2` | ok | ok |
| `goto global` / `::global::` | ok | ok |
| `global(x)` / `global "s"` / `global {1,2}` | ok (chamada) | ok (chamada) |
| `global x = 1` | **erro de sintaxe** (`'=' expected near 'x'`) | declaração |
| `global x, y = 1, 2` | erro de sintaxe | declaração |
| `global x` (sem valor) | erro de sintaxe | declaração (x = nil) |
| `global *` | erro de sintaxe | declara todos os globais |
| `global` sozinho | erro de sintaxe | erro de sintaxe |

O que **muda de verdade** com uma declaração `global` é o modo de compilação
**daquele chunk**:

| chunk | 5.1 (fork) | 5.5.1 (referência) |
|-------|-----------|---------------------|
| `return zzz` (sem `global`) | ok, nil | ok, nil |
| `print(zzz)` (sem `global`) | ok | ok |
| `global a = 1; return undefined` | — (não compila em 5.1) | **erro de compilação**: `variable 'undefined' not declared` |
| `global a = 1; return type(print)` | — | erro de compilação: `variable 'type' not declared` |
| `global a = 1; return _G.a` | — | erro de compilação: `variable '_G' not declared` |
| `global *; return undefined` | — | ok, nil (`global *` declara tudo) |
| `local a = 1; global a = 2` | — | erro em execução: `global 'a' already defined` |
| `global a = 1; global a = 2` | — | erro em execução: `global 'a' already defined` |
| `global a = 1; local a = 2` | — | erro em execução: `global 'a' already defined` |
| `global a <const> = 1; a = 2` | — | erro em execução: `attempt to assign to const variable 'a'` |
| `global a <close> = nil` | — | erro de compilação: `global variables cannot be to-be-closed` |
| `local f = function() global g = 9 end; f(); return g` | — | ok, 9 |

**Conclusão.** `global` é aditivo: um chunk que não usa declaração `global`
compila exatamente como hoje, e nenhum identificador chamado `global` deixa de
funcionar — a referência 5.5 faz o mesmo. O custo de implementar é o modo
"todos os globais declarados" por chunk, não uma palavra reservada.

## 3. Variável de controle do `for`: a única quebra real

| construção | 5.1 (fork) | 5.5.1 (referência) |
|------------|-----------|---------------------|
| `for i = 1, 3 do i = i + 10 end` | ok, 3 iterações | **erro de compilação**: `attempt to assign to const variable 'i'` |
| `for i = 1, 3 do local i = 10 end` | ok | ok (sombra) |
| `for k in next, {1} do k = 1 end` | ok | erro de compilação (primeira variável é const) |
| `for k, v in ipairs({1,2}) do v = 0 end` | ok | **ok** (as demais variáveis continuam graváveis) |
| `for i = 1, 2 do for i = 1, 2 do end end` | ok | ok (sombra) |

O erro é de **compilação**, não de execução: o arquivo de teste do fork
`test/cases/regression/09_ident_global.lua` inteiro **não carrega** na
referência:

```sh
$ /tmp/lua551/lua -e 'print(loadfile("test/cases/regression/09_ident_global.lua"))'
nil	attempt to assign to const variable 'i'
```

Isso é a prova concreta de incompatibilidade pedida para a etapa 7: existe
código válido hoje (o passo manual `for i = 1, n do if cond then i = i + 2 end
end`, por exemplo) que deixaria de compilar se a regra 5.5 fosse o padrão. A
decisão está na ADR-027.

## 4. `table.create`

| chamada | 5.5.1 |
|---------|-------|
| `table.create(3)` | ok, tabela vazia (`#` = 0) |
| `table.create(3, 2)` | ok, tabela vazia |
| `table.create(0)` | ok |
| `table.create()` | erro: `bad argument #1 to 'create' (number expected, got no value)` |
| `table.create(2.5)` | erro: `(number has no integer representation)` |
| `table.create(-1)` | erro: `(out of range)` |
| `table.create("3")` | ok (coerção de string, como nos demais argumentos numéricos) |
| `table.create("2.5")` | erro: `(number has no integer representation)` |
| `table.create(2^31)` | erro: `(out of range)` — o teto é `INT_MAX`, medido também em `2^32-1` e `1e10` |
| `table.create(-1e40)`, `create(0/0)`, `create(math.huge)` | erro: `(number has no integer representation)` |
| `table.create(1, -1)` / `(1, 2^31)` | erro em **#2**: `(out of range)` |
| `table.create(1, nil)` | ok: segundo argumento ausente e `nil` são tratados igual (`luaL_optinteger`) |
| número de resultados | 1 |
| pré-alocação | observável: `create(100000)` custa 879,0 KB (16 bytes/slot), `#` = 0 |
| no fork, até `79284c6` | `nil` (não existia) — implementado na parte 2, contrato em §5.2 |

## 5. Implementação da parte 1 (`global`) e o que o diferencial mediu

Implementado em `src/lj_parse.c` (`parse_gdecl`, `gdecl_find`, `gdecl_strict`,
`gdecl_all`, `gdecl_add`, `gdecl_check_decl`, `gdecl_assign`) e três mensagens
novas em `src/lj_errmsg.h`. Os casos estão em `test/cases/55_global.lua`.

Mesmo probe (`test/tools/refprobe/scope.lua`), rodado nos dois binários,
`diff` das saídas — o que sobra são as divergências:

| caso | 5.5.1 | fork | veredicto |
|------|-------|------|-----------|
| leitura, chamada, atribuição e nome de biblioteca não declarados | CERR `variable 'x' not declared` | CERR **texto idêntico** | igual |
| `global *`, `global a, b = …`, `global a <const>`, `<close>`, atributo desconhecido | iguais | iguais | igual |
| declaração em bloco, função aninhada, código antes da declaração, chunk seguinte | iguais | iguais | igual |
| `global print = 1` (nome que já existe em `_G`) | erro **em execução** `global 'print' already defined` | aceito (sobrescreve) | **desvio declarado** (DEBT-051) |
| mesma declaração duas vezes no chunk | erro **em execução** | erro **em compilação**, texto igual | **desvio declarado**: falha mais cedo |
| indexar um global `nil` (`t:m()` com `t` declarado) | `attempt to index a nil value (global 't')` | `attempt to index global 't' (a nil value)` | **desvio pré-existente**, é o formato de mensagem de erro da 5.5, não o `global` |

Os dois primeiros desvios são “falha mais cedo”/“falha ausente” em código que
usa a palavra nova; nenhum deles afeta código 5.1. O terceiro é anterior a esta
etapa e vale para qualquer `nil` indexado.

### 5.1 `setfenv`, `string.dump` e JIT

| sonda | resultado |
|-------|-----------|
| chunk com `global g = 1`, `setfenv` para uma tabela nova | `f()` devolve 42 e `env.g == 42`: a declaração não muda o caminho de acesso — o global continua sendo o `_ENV` da função, como em 5.1 (a 5.5 não tem `setfenv`, então não há lado de referência) |
| `string.dump` de um chunk com declaração | recarrega e roda (`11`); os bytes **não** contêm `global`; o chunk que carrega o dump **não** entra em modo estrito |
| laço quente somando num global declarado, `jit.on()` | 2 traces gravados, valor correto (100 000); com `jit.off()` o mesmo laço dá o valor correto |
| `global a <const> = 1; a = 2` | erro de compilação, então não existe caminho JIT para violar a const |

A checagem de nomes é de compilação: nada novo chega ao bytecode, ao gravador
de traços ou ao dump. Por isso não há NYI nem queda para o interpretador nesta
parte — e o dump prova isso (se a sintaxe vazasse para o bytecode, o teste de
dump acharia a palavra).

### 5.2 `table.create` (parte 2) e o diferencial

Implementado em `src/lib_table.c` (`table_create_checkint` + `LJLIB_CF(table_create)`,
registrado no `libdef` pelo mesmo caminho de `table.sort`) e uma mensagem nova em
`src/lj_errmsg.h` — `AOUTRANGE`, `"out of range"` — porque a mais próxima do
fork (`NUMRNG`, `"number out of range"`) não tem o texto da referência. Os casos
estão em `test/cases/55_table_create.lua`.

A checagem copia `tcreate` de `ltablib.c`: o valor tem de ter representação
inteira de 64 bits (`luaL_checkinteger`) e, **depois**, convertido para sem
sinal, caber em `INT_MAX` — é por isso que `-1` é `out of range`, e não uma faixa
negativa própria. O fork não tem inteiro de 64 bits, então as duas condições são
reproduzidas em `double`: fora de `(-2^63, 2^63)` ou NaN → `no integer
representation`; `d < 0` ou `d > 2^31-1` → `out of range`; parte fracionária
(que só é possível abaixo de 2^52) → `no integer representation`. O teto é o
**mesmo** dos dois binários (`INT_MAX`), apesar de os modelos de inteiro serem
diferentes: não há desvio de faixa a declarar.

Probe `test/tools/refprobe/table_create.lua`, 28 casos, os dois binários:
**saída byte a byte idêntica** — `create()`, `(nil)`, `(true)`, `("x")`,
`(2.5)`, `(-1)`, `(-1.0)`, `("3")`, `("2.5")`, `(2^31)`, `(2^32-1)`, `(1e10)`,
`(-1e40)`, `(0/0)`, `(math.huge)`, `(1,-1)`, `(1,2.5)`, `(1,2^31)`, `(1,nil)`,
`(1,2,3)`, `(3)`, `(3,2)`, `(0)`, aridade, tipo, primeira chave e preenchimento
posterior.

O único ajuste do `diff` é o **nome** da função dentro da mensagem: o probe
normaliza `to '<nome>'` nos dois lados porque uma função rápida chamada de
dentro de uma função Lua reporta `'?'` neste fork, enquanto a 5.5 sempre resolve
o nome. Isso não vem desta parte: medido no commit base `b82d612`,
`pcall(function() return math.floor("x") end)` já imprime `bad argument #1 to
'?'`, e vale para toda função de biblioteca. Chamada direta, o texto é o da
referência:

```sh
$ ./src/luajit -e 'table.create("x")'
luajit: (command line):1: bad argument #1 to 'create' (number expected, got string)
$ /tmp/lua551/lua -e 'table.create("x")'
lua: (command line):1: bad argument #1 to 'create' (number expected, got string)
```

O desvio fica registrado como DEBT-052 (pré-existente, fora do escopo da etapa
7), com condição de encerramento.

A pré-alocação é observável e foi medida dos dois lados: `table.create(100000)`
custa **781,3 KB** no fork (8 bytes por slot) e **879,0 KB** na referência (16),
com `#` = 0 nos dois; um `{}` custa 0,1 KB. A suíte fixa o fato com limiar
folgado (> 100 KB) para não virar teste de alocador.

## 6. O que esta medição **não** cobre

* `lua.org` (tarball oficial) não é alcançável daqui; a referência é a tag do
  espelho, como registrado acima.
* A checagem de runtime de `global 'x' already defined` não foi implementada
  (DEBT-051): medimos a referência, registramos o desvio e deixamos o item no
  catálogo com condição de encerramento.
* Nada foi medido em arm/arm64/ppc para a etapa 7: as sondas acima rodaram só em
  x86-64, e as duas referências (fork e 5.5.1) são builds x86-64.
* De `table.create`, o que **não** foi medido: a pré-alocação da parte *hash*
  (`m`) não é observável por `collectgarbage("count")` de forma estável, então
  só o array é fixado na suíte; e falha de alocação (memória esgotada) não foi
  provocada em nenhum dos dois lados — os dois tetos param antes disso, em
  `INT_MAX`.
* A tabela da seção 2 mede o que a referência **faz**, não o que o manual diz;
  onde as duas divergirem, o manual ganha e a divergência vira nota.

## 7. Como reproduzir

```sh
# 1. referência (rede necessária para o clone)
git clone --depth 1 --branch v5.5.1 https://github.com/lua/lua /tmp/lua551
cd /tmp/lua551 && make all && ./lua -v

# 2. fork
cd /home/user/LuaJIT && make -j"$(nproc)"

# 3. fatos fixados na suíte
./src/luajit test/run.lua --filter=ident_global      # 10 execuções, verdes
./src/luajit test/run.lua --filter=55_table_create   # 18 execuções, verdes

# 4. diferencial da parte 2 (28 linhas em cada lado)
/tmp/lua551/lua test/tools/refprobe/table_create.lua > /tmp/ref_tc.txt
./src/luajit    test/tools/refprobe/table_create.lua > /tmp/fork_tc.txt
diff -u /tmp/ref_tc.txt /tmp/fork_tc.txt             # vazio
```

Os três casos de `global` como identificador do arquivo
`test/cases/regression/09_ident_global.lua` também rodam sob a referência e
passam (`3 case(s) under Lua 5.5`), o que fixa os dois lados: o comportamento
que o fork tem hoje é o que a 5.5 também tem.
