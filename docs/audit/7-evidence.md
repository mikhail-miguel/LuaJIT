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

### 5.3 A variável de controle do `for` (parte 3) e o diferencial

Implementação em `src/lj_parse.c`: a variável visível do `for` numérico e a
primeira do `for` genérico recebem `VSTACK_RO` no `var_new`, antes do corpo ser
compilado, quando `LJ_55COMPAT` (`LUAJIT_ENABLE_LUA55COMPAT`, desligada por
padrão) está ligado. O erro sai do `var_assign` que já tratava `<const>`.

Nove sondas, rodadas nos dois binários com a regra ativa — **saída idêntica**:

| sonda | 5.5.1 e fork com a flag |
|-------|-------------------------|
| `for i = 1, 2 do i = i + 1 end` | CERR `attempt to assign to const variable 'i'` |
| `for i = 1, 2 do i, x = 1, 2 end` | CERR `… const variable 'i'` |
| `for i = 1, 2 do local f = function() i = 1 end end` | CERR `… const variable 'i'` (upvalue) |
| `for i = 1, 2 do local i = 1; i = 2 end` | compila (sombreamento não é atribuição) |
| `for k, v in pairs({}) do k = 1 end` | CERR `… const variable 'k'` |
| `for k, v in pairs({}) do v = 1 end` | compila |
| `for a, b, c in pairs({}) do c = 1 end` | compila |
| `for i = 1, 2 do local x = i end` | compila |
| `for i = 1, 2 do if i == 1 then local y = i end end` | compila |

O arquivo de conflito é executável nos três runtimes:

```sh
$ ./src/luajit test/run.lua --filter=for_assign          # build padrão
8 tests, 8 passed, 0 failed, 0 skipped (on+off)
$ make clean && make XCFLAGS=-DLUAJIT_ENABLE_LUA55COMPAT
$ ./src/luajit test/run.lua --filter=for_assign          # com a regra ativa
8 tests, 6 passed, 0 failed, 2 skipped (on+off)
$ /tmp/lua551/lua test/run.lua --filter=for_assign       # referência 5.5.1
8 tests, 6 passed, 0 failed, 2 skipped (on+off)
```

Os dois pulos são o mesmo teste nas duas passagens de JIT, com a flag nomeada no
motivo — é o que o job `flags` do CI pina (`skipped: 2`).

**Bytecode idêntico.** O dump de um laço numérico e de um `for` genérico
(`luajit -bl`, endereços removidos) é igual byte a byte entre a build padrão e a
build com `LUAJIT_ENABLE_LUA55COMPAT`: a regra só decide se o programa compila.
A build com a flag também devolve OK para a sonda `LUA54-FOR-READONLY` do
inventário (`test/tools/inventory.lua --stdout`), contra PARTIAL na build
padrão.

### 5.4 DEBT-051: o custo da checagem de execução, medido

A regra combinada: corrigir nesta etapa **só** se for uma checagem em execução
no ponto da declaração que (a) não mude o bytecode de código sem declaração e
(b) não custe nada para quem não usa `global`; se exigir mudança estrutural,
manter o desvio declarado com justificativa medida.

**O que a referência faz.** Não existe instrução, na VM da 5.5, capaz de levantar
`global 'x' already defined`: a PUC-Rio **acrescentou um opcode** para isso.
`lparser.c:checkglobal` → `lcode.c:luaK_codecheckglobal`, que emite
`OP_ERRNNIL A=<registrador> Bx=<índice do nome>`, e `ldebug.c:luaG_errnnil`
produz a mensagem. Ou seja: a checagem é de execução porque depende do conteúdo
da tabela de globais, e cobra uma instrução nova.

**O que custaria aqui.** O último opcode que este fork acrescentou foi `BC_TBC`
(etapa 6, commit `c8c166c`): `29 arquivos, +1051 −45`, incluindo os **sete**
`src/vm_*.dasc`, `lj_record.c`, `lj_snap.c`, o livro-caixa em `lj_state.c` e os
testes. Um `BC_ERRNNIL` equivalente teria a mesma forma (definição em
`lj_bc.h`, sete back-ends, gravador de traços, parser, testes) — e três
arquiteturas (`x86`, `mips`, `mips64`) não têm execução de suíte neste projeto
(DEBT-036, DEBT-037), então o handler entraria sem prova de execução nelas.
No ponto da declaração, cada nome declarado ganharia duas instruções
(`GETTABUP` + a checagem).

**Veredicto: manter o desvio.** A condição (a) seria cumprida e a (b) também
(nada executa em código que não usa `global`), mas o preço é uma **mudança
estrutural na camada de bytecode** — opcode novo, sete back-ends, gravador e o
contrato de dump das notas de release —, não uma checagem local barata. O
critério da regra (“se exigir mudança estrutural, manter com justificativa
medida”) é o que se aplica. `LUA55-GLOBAL-KW` continua **PARTIAL** e o item
continua aberto, agora com o custo medido e condição de encerramento revisada
(ver `docs/audit/technical-debt.md`).

O alcance do desvio é pequeno e está delimitado: só um chunk que **declara** um
nome que já existe na tabela de globais em tempo de execução (`global print =
1`) diverge; declarar um nome novo, ou redeclarar dentro do próprio chunk,
continua coberto (o segundo é erro de compilação com o mesmo texto).

### 5.5 `make bench`: antes e depois da etapa 7

`test/tools/bench.lua` ganhou quatro cargas nesta etapa — compilação de um chunk
(parser, onde as regras 5.4/5.5 vivem), laço numérico no interpretador, e as
cargas de `//` e `<close>` que já existiam ou faltavam (DEBT-038). O arquivo
passou a rodar também em builds antigas: `//`, `rawlen` e `<close>` ficam em
strings protegidas, então a mesma medição serve de *antes*.

Mediana de 5 execuções (cada uma já é o melhor de 5), sandbox x86-64, JIT
ligado, `--repeat=25` na carga de parser:

| carga | `b82d612` (base) | `79284c6` (parte 1) | agora (parte 3) | agora/base |
|-------|------------------|---------------------|-----------------|------------|
| compile small chunk | 6,443 ms | 6,562 ms | 6,592 ms | **1,023** |
| numeric loop | 13,630 ms | 13,745 ms | 13,619 ms | 0,999 |
| numeric for, interpreter | 1,176 ms | 1,178 ms | 1,180 ms | 1,003 |
| function calls | 2,400 ms | 2,472 ms | 2,399 ms | 1,000 |
| pairs on plain table | 3,420 ms | 3,341 ms | 3,330 ms | 0,974 |
| string concat buffer | 18,126 ms | 18,182 ms | 18,057 ms | 0,996 |

Leitura: a parte 1 custa **~2 % na compilação** (a checagem contextual de
`global` por comando; +37 ns por chunk de ~20 comandos) e **nada** nos caminhos
de VM; a parte 3 fica dentro do ruído (1,005 contra `79284c6`, faixas
sobrepostas). Números absolutos são deste sandbox; o que vale é a razão.

A carga de `<close>` por iteração roda com `jit.off()` de propósito: com o JIT
ligado ela é **miscompilada** hoje — defeito anterior a esta etapa, registrado
como DEBT-053 (ver §6).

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
* **Defeito aberto, encontrado nesta etapa e anterior a ela:** com o JIT ligado,
  um `<close>` dentro de um laço que esquenta corrompe a moldura — `local x
  <close> = t` com o mesmo objeto devolve contagem errada e `local x <close> =
  nil` **derruba o processo** (SIGSEGV; `hotloop=1000` não reproduz, `jit.off()`
  dá o resultado certo). Reproduzido nesta árvore, em `79284c6` e no commit da
  etapa 6 (`c8c166c`), então vem da compat-6, não da etapa 7. Registrado como
  DEBT-053 com a reprodução; a suíte fixa o caminho interpretado e o `bench`
  mede com o JIT desligado até a correção. **Corrigido na etapa 8** (causa: o
  opcode `BC_TBC` acima de `BC_FUNCF`, sem casa na tabela de despacho
  estática) — ver [`8-evidence.md`](8-evidence.md); a carga de `<close>` do
  `bench` voltou a rodar com o JIT ligado.
* A regra do `for` **com a flag** não foi medida em arm/arm64/ppc: as sondas
  acima são de x86-64; o job `multiarch` executa a suíte (que inclui o arquivo
  de conflito) mas os números por arquitetura não são legíveis fora do runner.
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

# 5. parte 3: a regra do `for` com a flag, e o mesmo arquivo nos dois runtimes
make clean && make XCFLAGS=-DLUAJIT_ENABLE_LUA55COMPAT
./src/luajit test/run.lua --filter=for_assign        # 6 passam, 2 pulos
make clean && make
./src/luajit test/run.lua --filter=for_assign        # 8 passam, 0 pulos
/tmp/lua551/lua test/run.lua --filter=for_assign     # 6 passam, 2 pulos

# 6. bench antes/depois (a mesma árvore de benchmark nas três builds)
make bench
```

Os três casos de `global` como identificador do arquivo
`test/cases/regression/09_ident_global.lua` também rodam sob a referência e
passam (`3 case(s) under Lua 5.5`), o que fixa os dois lados: o comportamento
que o fork tem hoje é o que a 5.5 também tem.
