# LuaJIT 2.1 + compatibilidade aditiva com Lua 5.2 → 5.5

Fork de [LuaJIT/LuaJIT](https://github.com/LuaJIT/LuaJIT). Base: branch `v2.1`,
commit `b82d612` ("Reset buf->L after __tostring metamethod call"), intocada.

## O que este projeto é

Uma **camada de compatibilidade aditiva** sobre a máquina virtual do LuaJIT 2.1,
cuja base continua sendo **Lua 5.1**, para **aceitar e executar código das
versões novas de Lua até 5.5 de forma incremental**: cada etapa acrescenta um
conjunto pequeno de recursos, mede o resultado contra o interpretador de
referência daquela versão e registra a medida numa **matriz de verificações**
([`docs/compat/matrix.md`](docs/compat/matrix.md)).

Duas regras valem para tudo o que entra:

* **código 5.1 existente não quebra.** A superfície da 5.1 continua inteira — as
  provas estão na matriz, na seção `LEGACY-51-*`, e a suíte roda com o motor JIT
  ligado e desligado a cada push.
* **recurso obsoleto não é removido sem incompatibilidade concreta provada.**
  `setfenv`, `loadstring`, `math.mod`, `table.getn` e companhia continuam
  funcionando; o critério é a referência recusar ou o comportamento colidir, e
  nesse caso o conflito vira teste com o nome da flag ou da versão no motivo.

A compatibilidade é sempre **medida, não prometida**: todo número deste README
sai de `make inventory`, que roda sondas contra o binário compilado, e é
reconciliado por parse contra a matriz e contra o título da última release
([`tools/docs/readme.lua`](tools/docs/readme.lua), `make docscheck`).

## O que este projeto não é

* **Não é uma implementação completa do Lua 5.5.** O que a máquina virtual do
  LuaJIT não consegue representar sem ser reescrita fica **fora**, e aparece na
  matriz com o desvio declarado em vez de aparecer como promessa:
  `_ENV` léxico somente com o modificador opt-in `E` (`LUA52-ENV`, PARTIAL; sem
  sincronização com `setfenv`/`getfenv` e com `string.dump` recusado para
  protótipos `E`), aritmética de inteiros de 64 bits (`LUA53-BITOPS-64`, ABSENT; `LUA53-BITOPS` é OK na aritmética de
  double), metamétodos de bit (`LUA53-BITOPS-MM`), coletor geracional
  (`LUA54-GC-GENERATIONAL`, PARTIAL), `lua_newuserdatauv` (`LUA54API-UDUV`),
  `collectgarbage("param")` (`LUA55-GC-PARAM`) e a cadeia de `__call`
  (`LUA55-CALL-CHAIN`).
* **Não é uma reimplementação da máquina virtual.** O modelo numérico é o do
  LuaJIT (doubles, com `//` e `%` de resultado inteiro em cima), o coletor é o
  dele, e o ABI não muda. Um recurso que exigiria trocar o modelo numérico
  entra como `partial` ou `absent` — nunca como uma segunda VM escondida atrás
  do mesmo `luajit`.
* **O que restringe código válido fica atrás de flag desligada.** Hoje há
  exatamente uma: `LUAJIT_ENABLE_LUA55COMPAT`, que aplica a regra da 5.5 de a
  variável de controle do `for` ser somente leitura (ADR-029). A build padrão
  aceita tudo o que aceitava antes; nada restritivo entra ligado por padrão.

## Grau de compatibilidade declarado

<!-- grau:start -->
Última release: **[`v2.1-compat55-0.0.32`](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.32)** — título publicado: “LuaJIT 2.1 compat55-0.0.32: compatibilidade parcial com Lua 5.5”.
Grau declarado ali: **compatibilidade parcial com Lua 5.5**.
<!-- grau:end -->

O grau é o do **título da release mais recente**, não uma nota deste README: ele
só sobe quando a matriz muda de degrau, e uma release que corrige defeito ou
renomeia artefato mantém o grau anterior, declarando isso nas notas.

## A matriz vigente

<!-- matriz:start -->
| versão-alvo | OK | partial | absent | verificações |
|-------------|----|---------|--------|--------------|
| Lua 5.1 | 4 | 0 | 0 | 4 |
| Lua 5.2 | 34 | 1 | 10 | 45 |
| Lua 5.3 | 11 | 3 | 7 | 21 |
| Lua 5.4 | 10 | 2 | 2 | 14 |
| Lua 5.5 | 3 | 1 | 1 | 5 |
| **total** | **62** | **7** | **20** | **89** |
<!-- matriz:end -->

As verificações são agrupadas pela versão de Lua que cada uma mira (o mesmo
recurso pode ser `OK` para 5.2 e `ABSENT` para 5.3). A lista item por item, com
área, risco e a sonda que produz cada linha, está em
[`docs/compat/matrix.md`](docs/compat/matrix.md); o que cada status significa e
como ele é obtido está em [`docs/compat/01-inventory.md`](docs/compat/01-inventory.md).

Regenerar e conferir:

```sh
make inventory   # roda as sondas e reescreve docs/compat/matrix.md
make docscheck   # os números deste README batem com a matriz e com a release?
```

## Compatibilidade comparada

| recurso | LuaJIT original 2.1 | Lua 5.1 | Lua 5.2 | Lua 5.3 | Lua 5.4 | Lua 5.5 | este fork |
|---|---|---|---|---|---|---|---|
| base da linguagem | 5.1 | sim | sim | sim | sim | sim | 5.1 preservada |
| compilação just-in-time | sim | não | não | não | não | não | sim |
| FFI | sim | não | não | não | não | não | sim |
| `bit` e `bit32` | `bit` | não | `bit32` | não | não | não | os dois |
| divisão inteira `//` | não | não | não | sim | sim | sim | sim |
| operadores bit a bit | não | não | não | sim | sim | sim | parcial, sem semântica inteira de 64 bits |
| inteiros de 64 bits | só via FFI | não | não | sim | sim | sim | só via FFI |
| `utf8` | não | não | não | sim | sim | sim | sim |
| `string.pack` e `string.unpack` | não | não | não | sim | sim | sim | sim |
| `<const>` e `<close>` | não | não | não | não | sim | sim | sim |
| `global` e modo estrito | não | não | não | não | não | sim | sim, sem checagem de nil em execução |
| `table.create` | não | não | não | não | não | sim | sim |
| `table.clone`, `isempty`, `nkeys`, `isarray` | não | não | não | não | não | não | sim, extensão de fork |
| `thread.exdata` | não | não | não | não | não | não | sim, extensão de fork |
| coletor geracional | não | não | não | não | sim | sim | aceito, responde incremental |
| `_ENV` | não | não | sim | sim | sim | sim | sim, somente com o modificador `E`; sem `E`, ambiente do 5.1; dumps `E` recusados |
| `__gc` em tabelas | não | não | sim | sim | sim | sim | sim, por padrão; `LUAJIT_DISABLE_TABGC` desliga |
| limite de upvalues | 60 | 60 | 60 | 60 | 60 | 60 | 120 |

## Lista completa

Contemplado: metatabela `__len`, `__pairs` e `__ipairs` atrás de flag,
`bit32`, `table.pack`, `table.unpack` e `ipairs` honrando `__index`,
`coroutine.isyieldable` e `coroutine.close`, `string.rep` com separador,
uservalor aceitando qualquer valor, `utf8`, `string.pack`, `string.unpack` e
`string.packsize`, divisão inteira como bytecode próprio gravável no JIT e
entre cdata, `math.type`, `math.tointeger`, `math.ult`, `math.random` inteiro,
`table.move`, `<const>` e `<close>` com `__close`, `warn`, `__name` no
`tostring`, `global` contextual com modo estrito por chunk, `global *`,
`_ENV` léxico opt-in com `E`, `__gc` em tabelas por padrão, `table.create`,
cadeia de `__call` até 15 níveis e variável de controle do
`for` somente leitura atrás de flag desligada. Superfície legada restaurada:
`math.mod` com `math.fmod` como alias, `string.gfind` e `table.setn`.
Extensões de fork fora da matriz: `table.clone`, `table.isempty`,
`table.nkeys`, `table.isarray`, `thread.exdata`, `thread.exdata2`,
`jit.prngstate`, `lua_hashstring` e listagem de bytecode com constantes e
linhas.

Parcial ou com desvio declarado: `_ENV` léxico requer `E` e não sincroniza
`setfenv`/`getfenv`; `string.dump` não serializa protótipos `E`; `charpattern` do
`utf8` sem o byte NUL, inteiros acima de 2 elevado a 53 arredondam na leitura,
`math.random(0)` com 53 bits, coletor geracional respondendo sempre
incremental, `global` sem checagem de nil em execução, `istailcall` não
suportado, fim padrão do `table.unpack` com `#t` cru, cadeia de `__call`
passando só o objeto chamado, `ipairs` com `__index` no interpretador,
`__close` sem `yield` no fim do escopo e função com `<close>` no
interpretador.

Ausente: modelo numérico com inteiros de 64 bits e subtipo próprio,
operadores bit a bit da 5.3 com semântica inteira de 64 bits, valores de usuário com múltiplos valores
associados da API C da 5.4, parâmetros do coletor da 5.5 e demais itens
absent da matriz.

## Utilidade

Para quem usa Lua e quer desempenho: código escrito para Lua 5.2 a 5.5, com
divisão inteira, `<const>`, `<close>`, `utf8`, `string.pack`, `global` e
`table.create`, roda no LuaJIT com compilação just-in-time nos laços quentes,
em vez de ficar restrito ao interpretador do Lua original ou de ser reescrito
para 5.1. A matriz declara o que funciona, o que é parcial e o que falta, então
a decisão de migrar é informada.

Para quem já usa LuaJIT em produção: as extensões incorporadas dos forks
mantidos, `table.clone`, `table.isempty`, `table.nkeys`, `table.isarray`,
`thread.exdata`, `jit.prngstate` e `lua_hashstring`, são as que o ecossistema
OpenResty e Tarantool já usa, reunidas numa árvore só, com sonda contra a
origem e sem remover nada do 5.1. Somam-se as correções de defeito que afetam
qualquer usuário atual e o limite de upvalues dobrado, que importa para código
gerado e camadas de compatibilidade.

Para quem mantém ou porta LuaJIT: catálogo de débitos com prova, documentação
de continuidade, listagem de bytecode completa, depuração com luajit-gdb.py
adaptado e portes provados sob emulador no CI. Isso reduz o custo de manter o
projeto vivo.

## Incompatibilidades declaradas

Não é Lua 5.5 completo. Os desvios conhecidos, registrados na matriz ou no
catálogo com condição de encerramento, incluem:

- inteiros de 64 bits como subtipo próprio não existem, operadores bit a bit
  da 5.3 sem a semântica inteira completa e valores acima de 2 elevado a 53
  arredondando;
- `_ENV` léxico requer o modificador opt-in `E`; sem `E`, o ambiente continua
  sendo o do 5.1 com `setfenv`, e a upvalue lexical não é sincronizada com
  `setfenv`/`getfenv`; protótipos `E` são recusados por `string.dump`, inclusive
  closures filhas e dumps stripped, sem alterar o formato de bytecode;
- `__gc` em tabelas está ligado por padrão e sua coexistência com `_ENV` léxico
  é testada; `LUAJIT_DISABLE_TABGC` desliga esse comportamento;
- coletor geracional aceito na chamada, respondendo sempre incremental;
- `global` sem a checagem de nil em execução da referência;
- `istailcall` não suportado;
- `charpattern` do `utf8` sem o byte NUL;
- `math.random(0)` com 53 bits em vez de 64;
- `__close` sem `yield` no fim do escopo e função com `<close>` no
  interpretador;
- valores de usuário com múltiplos valores associados da API C da 5.4 e
  parâmetros do coletor da 5.5 ausentes.

Para código que não toca nesses pontos, a compatibilidade é efetiva. Para
código que toca, o desvio é conhecido antes da migração, e o Lua original
continua sendo a referência.

## Compartilhamento com o LuaJIT original

A primeira camada são as correções de defeito do upstream. Cada uma tem caso
de reprodução, causa isolada e contraprova, formato que um mantenedor consegue
avaliar e aceitar. O caminho é issue com caso mínimo ou pull request pequeno,
um defeito por vez, sem arrastar a camada de compatibilidade junto.

A segunda camada são os itens de ferramenta e extensão com contrato medido
contra a origem compilada. São compartilháveis como proposta, porque mudam
superfície.

A terceira camada, a compatibilidade com Lua 5.2 a 5.5, é decisão de rumo do
upstream, que mantém a base 5.1 por escolha. O valor dela está neste fork,
documentada como parcial e medida em matriz, como referência para quem quiser
o mesmo caminho, sem expectativa de incorporação.

## Compilar e testar

```sh
make -j"$(nproc)"   # build (x86-64, arm64, arm; cross-build em docs/build.md)
make test           # suíte completa, JIT ligado e desligado
make compat         # make test + make inventory + make docscheck (o gate)
make bench          # cargas de desempenho contra as builds anteriores
make asan           # build com AddressSanitizer + suíte
```

`make test` roda cada caso duas vezes — motor JIT ligado e `-joff` — e é a mesma
suíte que o `.deb` publicado executa depois de instalado. As builds com flag têm
a contagem de pulos pinada no CI:

```sh
make XCFLAGS=-DLUAJIT_ENABLE_LUA55COMPAT   # a única flag que restringe código
make XCFLAGS=-DLUAJIT_DISABLE_LUA52LIB     # desliga a superfície da 5.2
```

Pacote Debian (a época `1:` entra no campo `Version` a partir da próxima
release; o nome do anexo não a carrega — ADR-030):

```sh
make deb TAG=v2.1-compat55-0.0.8
```

## Continuidade

Este repositório é organizado para que outra pessoa continue o trabalho sem
histórico de conversa. O ponto de entrada é
[`docs/README.md`](docs/README.md); os quatro documentos que respondem "onde
estamos" e "o que fazer agora":

| pergunta | documento |
|----------|-----------|
| o que já foi entregue, etapa por etapa, com números | [`docs/compat/03-state.md`](docs/compat/03-state.md) |
| o que fazer em seguida, em ordem | [`docs/compat/05-pending.md`](docs/compat/05-pending.md) |
| o que está quebrado, com evidência e prioridade | [`docs/audit/technical-debt.md`](docs/audit/technical-debt.md) |
| por que cada decisão foi tomada | [`docs/compat/04-decisions.md`](docs/compat/04-decisions.md) |

Notas de cada release publicada, com os artefatos e a verificação deles:
[`docs/releases/README.md`](docs/releases/README.md).

## Branches

Três blocos, no mesmo padrão dos nomes de release e de arquivo: base do LuaJIT,
alvo de compatibilidade (ADR-031).

| branch | papel |
|--------|-------|
| `v2.1` | base herdada do LuaJIT 2.1. **Não é tocada**: sem commit, sem merge, sem reescrita. É o termo de comparação (`git log v2.1..v2.1-compat55` = o que o fork acrescentou) |
| `v2.1-compat55` | **referência pública do projeto** — mesmo commit da área de trabalho, atualizada a cada etapa ou correção publicada; é a branch que deve ser a padrão do repositório |
| `arena/021ad84a-luajit` | área de trabalho desta sessão (o nome a que a plataforma amarra a escrita) |

Bases e alvos futuros seguem o padrão: `v2.2-compat55` (base 2.2, alvo 5.5),
`v2.1-compat56` (mesma base, alvo 5.6).

## Licença

LuaJIT 2.1, Copyright (C) 2005-2026 Mike Pall, licença MIT — ver
[`COPYRIGHT`](COPYRIGHT). O texto original do upstream, com a documentação em
HTML, está em [`README`](README) (sem extensão, é o arquivo do LuaJIT; este
`README.md` é a página deste fork) e em [`doc/luajit.html`](doc/luajit.html).
