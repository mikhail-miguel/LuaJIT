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
  `_ENV` e ambientes lexicais (`LUA52-ENV`, ABSENT), aritmética de inteiros de
  64 bits (`LUA53-BITOPS-64`, ABSENT; `LUA53-BITOPS` é OK na aritmética de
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
Última release: **[`v2.1-compat55-0.0.17`](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.17)** — título publicado: “LuaJIT 2.1 compat55-0.0.17: compatibilidade parcial com Lua 5.5”.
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
| Lua 5.2 | 33 | 0 | 12 | 45 |
| Lua 5.3 | 11 | 3 | 7 | 21 |
| Lua 5.4 | 10 | 2 | 2 | 14 |
| Lua 5.5 | 3 | 1 | 1 | 5 |
| **total** | **61** | **6** | **22** | **89** |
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
