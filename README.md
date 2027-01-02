# LuaJIT 2.1 · compat55

**Lua moderno para quem quer continuar usando LuaJIT.**

Escreva scripts com divisão inteira, texto UTF-8 e variáveis constantes. Mantenha os módulos Lua 5.1 que usam `setfenv` e `loadstring`. Na mesma aplicação, chame bibliotecas C pela FFI e deixe o compilador JIT transformar os caminhos mais executados em código de máquina.

<!-- grau:start -->
Última release: **[`v2.1-compat55-0.0.33`](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.33)** — título publicado: “LuaJIT 2.1 compat55-0.0.33: compatibilidade parcial com Lua 5.5”.
Grau declarado ali: **compatibilidade parcial com Lua 5.5**.
<!-- grau:end -->

[Meu primeiro script](docs/primeiros-passos.md) · [Guia avançado](docs/guia-avancado.md) · [Comparar recursos](#comparativo) · [Histórico de versões](docs/releases/README.md)

## Experimente em um minuto

Você tem 125 jogadores e 32 vagas por partida. Quantas partidas precisa abrir?

```lua
local jogadores = 125
local vagas <const> = 32
local partidas = (jogadores + vagas - 1) // vagas

print(partidas)  -- 4
print(jogadores - (partidas - 1) * vagas)  -- 29 na última partida
```

Salve como `partidas.lua` ao lado do executável. Rode `./luajit partidas.lua` no Linux ou BSD e `.\luajit.exe partidas.lua` no PowerShell. Troque 125 por 128 e depois por 129. Um jogador a mais abre a quinta partida.

[Escolha o pacote para Linux, Windows, FreeBSD ou OpenBSD](docs/releases/compat55-0.0.34.md) ou [siga o tutorial completo](docs/primeiros-passos.md).

## O que você ganha

| Para… | Use |
|---|---|
| Migrar uma aplicação aos poucos | Ative `_ENV` lexical só nos scripts que precisam dele. Os demais mantêm o ambiente do Lua 5.1. |
| Trabalhar com arquivos e protocolos | Conte pontos de código com `utf8` e leia ou grave registros binários com `string.unpack` e `string.pack`. |
| Controlar a vida de um recurso | Execute `__close` ao sair do escopo com `<close>`. Associe finalizadores `__gc` a tabelas. |
| Organizar scripts maiores | Declare constantes com `<const>`, escolha globais explícitos com `global` e capture até 120 variáveis externas por função. |
| Manipular coleções | Reserve espaço com `table.create`. Carregue `table.clone`, `table.nkeys`, `table.isempty` e `table.isarray` com `require`. |
| Integrar Lua e C | Use a API C ou a FFI, inclusive divisão inteira entre valores `cdata`. Inspecione o bytecode com `-bl` e `-bL`. |

## Uma regra, dois ambientes

Um jogo pode oferecer a mesma regra de pontuação em dois modos. O código é compartilhado. Cada modo fornece seus próprios dados.

```lua
local regra = "return pontos * bonus"
local normal = { pontos = 40, bonus = 1 }
local evento = { pontos = 40, bonus = 2 }

local a = assert(load(regra, "=normal", "tE", normal))
local b = assert(load(regra, "=evento", "tE", evento))
assert(a() == 40 and b() == 80)

evento.bonus = 3
assert(a() == 40 and b() == 120)
```

O modificador `E` faz cada função consultar sua própria tabela `_ENV`. Mudar o bônus do evento não exige recompilar a regra nem alterar uma variável global da aplicação.

## Comparativo

Cada coluna descreve a distribuição padrão. As versões de Lua são as implementações de referência sem opções de compatibilidade retroativa. A coluna LuaJIT usa a revisão `b82d612`. **Parcial** indica diferenças de comportamento explicadas [ao fim da página](#limites-de-compatibilidade).

| Recurso | compat55 | LuaJIT 2.1 | Lua 5.1 | 5.2 | 5.3 | 5.4 | 5.5 |
|---|---|---|---|---|---|---|---|
| JIT e FFI integrados | Sim¹ | Sim¹ | Não | Não | Não | Não | Não |
| `setfenv` e `getfenv` | Sim | Sim | Sim | Não | Não | Não | Não |
| `_ENV` lexical | Por script | Não | Não | Sim | Sim | Sim | Sim |
| `__gc` em tabelas | Sim | Não | Não | Sim | Sim | Sim | Sim |
| Biblioteca de bits | `bit` | `bit` | Não | `bit32` | Não² | Não | Não |
| Operadores bit a bit | Parcial | 32 bits | Não | Não | Sim | Sim | Sim |
| Divisão inteira `//` | Sim | Não | Não | Não | Sim | Sim | Sim |
| Subtipo inteiro de 64 bits³ | Não | Não | Não | Não | Sim | Sim | Sim |
| Biblioteca `utf8` | Sim | Não | Não | Não | Sim | Sim | Sim |
| `string.pack` e `string.unpack` | Sim | Não | Não | Não | Sim | Sim | Sim |
| `table.move` | Sim | Sim | Não | Não | Sim | Sim | Sim |
| `<const>` e `<close>` | Sim | Não | Não | Não | Não | Sim | Sim |
| `coroutine.close` | Parcial | Não | Não | Não | Não | Sim | Sim |
| Coletor geracional | Não | Não | Não | Experimental | Não | Sim | Sim |
| Declaração `global` | Parcial | Não | Não | Não | Não | Não | Sim |
| `table.create` | Sim | Não | Não | Não | Não | Não | Sim |
| `table.clone`, `nkeys`, `isempty`, `isarray` | Módulos | Não | Não | Não | Não | Não | Não |
| Upvalues por função | 120 | 60 | 60 | 255 | 255 | 255 | 255 |

¹ A disponibilidade depende da arquitetura e da compilação. Consulte o [guia avançado](docs/guia-avancado.md).

² Lua 5.3 pode oferecer `bit32` em compilações com compatibilidade 5.2.

³ Considera Lua de referência com inteiros de 64 bits. No LuaJIT, a FFI oferece `int64_t` e `uint64_t` como `cdata`.

## Por dentro da VM

O compat55 é um fork independente do [LuaJIT 2.1 de Mike Pall](https://luajit.org/). A base é a revisão [`b82d612`](https://github.com/LuaJIT/LuaJIT/commit/b82d612fe6d4d9901e63cb9fb9d7ddd201b03180). O projeto mantém o compilador de traços, acrescenta instruções à VM e inclui portes para RISC-V 64, LoongArch64 e s390x.

O [guia avançado](docs/guia-avancado.md) acompanha uma operação do bytecode ao traço compilado, mostra como comparar os resultados com o interpretador e indica onde investigar diferenças de ABI. Consulte também a [arquitetura](docs/architecture.md), as [interfaces](docs/interfaces.md) e o [inventário de alterações](docs/audit/divergence-manifest.json).

### Compilar e testar no Linux

```sh
git clone --branch v2.1-compat55 https://github.com/mikhail-miguel/LuaJIT.git
cd LuaJIT
make -j"$(nproc)"
make test
```

A suíte exercita o JIT ligado e desligado nos alvos com compilador. `make compat` acrescenta sondas de API e ABI e verifica os números publicados. [Instruções de compilação](docs/build.md) · [Resultados do CI](https://github.com/mikhail-miguel/LuaJIT/actions)

## Compatibilidade medida

A [matriz completa](docs/compat/matrix.md) identifica cada comportamento testado. Os totais contam verificações, sem estimar a porcentagem de programas compatíveis.

<!-- matriz:start -->
| versão-alvo | OK | partial | absent | verificações |
|-------------|----|---------|--------|--------------|
| Lua 5.1 | 4 | 0 | 0 | 4 |
| Lua 5.2 | 43 | 1 | 1 | 45 |
| Lua 5.3 | 13 | 3 | 5 | 21 |
| Lua 5.4 | 10 | 3 | 1 | 14 |
| Lua 5.5 | 3 | 2 | 0 | 5 |
| **total** | **73** | **9** | **7** | **89** |
<!-- matriz:end -->

## Limites de compatibilidade

* **Números.** Acima de 2⁵³, nem todo inteiro é representável em `double`. Os operadores bit a bit sobre números seguem regras de 32 bits. `math.random(0)` não oferece os 64 bits da referência.
* **Ambientes e bytecode.** `string.dump` recusa funções e closures filhas compiladas com `E`. Esse modo também recusa entrada binária. O bytecode do fork tem formato próprio. Guarde o fonte.
* **Recursos e corrotinas.** Laços com `<close>` podem ficar no interpretador. O fechamento não admite `yield`. Em `coroutine.close`, o método roda na thread que solicita o fechamento.
* **Coleta e API C.** O coletor continua incremental mesmo quando se solicita o modo geracional. A API não oferece todos os valores de usuário por userdata do Lua 5.4 nem os parâmetros de coleta do 5.5.
* **Lua 5.5.** Uma declaração `global` pode sobrescrever um valor existente. A restrição de escrita na variável de controle do `for` exige `LUAJIT_ENABLE_LUA55COMPAT`.

| recurso | LuaJIT original 2.1 | Lua 5.1 | Lua 5.2 | Lua 5.3 | Lua 5.4 | Lua 5.5 | este fork |
|---|---|---|---|---|---|---|---|
| base da linguagem | 5.1 | sim | sim | sim | sim | sim | 5.1 preservada |
| compilação just-in-time | sim | não | não | não | não | não | sim |
| FFI | sim | não | não | não | não | não | sim |
| `bit` e `bit32` | `bit` | não | `bit32` | não | não | não | os dois |
| divisão inteira `//` | não | não | não | sim | sim | sim | sim |
| operadores bit a bit | não | não | não | sim | sim | sim | parcial, sem semântica inteiro de 64 bits |
| inteiros de 64 bits | só via FFI | não | não | sim | sim | sim | só via FFI |
| `utf8` | não | não | não | sim | sim | sim | sim |
| `string.pack` e `string.unpack` | não | não | não | sim | sim | sim | sim |
| `<const>` e `<close>` | não | não | não | não | sim | sim | sim |
| `__gc` em tabelas | não | não | sim | sim | sim | sim | sim |
| `global` e modo estrito | não | não | não | não | não | sim | sim, sem checagem de nil em execução |
| `table.create` | não | não | não | não | não | não | sim |
| `table.clone`, `isempty`, `nkeys`, `isarray` | não | não | não | não | não | não | sim, extensão de fork |
| `table.move` | não | não | não | sim | sim | sim | sim |
| coletor geracional | não | não | não | não | sim | sim | aceito, responde incremental |
| `_ENV` | não | não | sim | sim | sim | sim | parcial, opt-in por chunk via `tE`; dump lexical e entrada binária com `E` recusados |
| limite de upvalues | 60 | 60 | 60 | 60 | 60 | 60 | 120 |

## O que funciona

Metatabela `__len`, `__pairs` e `__ipairs`, `__gc` em tabelas, `bit32`, `table.pack`, `table.unpack` e `ipairs` honrando `__index`, `coroutine.isyieldable` e `coroutine.close`, `string.rep` com separador, `string.gsub` com tabela e função, valores de `string.pack` e `string.unpack` e `string.packsize`, divisão inteira como bytecode próprio gravável no JIT e entre cdata, `math.type`, `math.tointeger`, `math.ult`, `math.random` inteiro, `table.move`, `<const>` e `<close>` com `__close`, `warn`, `__name` no `tostring`, `global` contextual com modo estrito por chunk, `global *` e `global ^`, cadeia de `__call` até 15 níveis e `_ENV` lexical opt-in por chunk (`tE`, com a limitação de bytecode descrita abaixo). A superfície legada foi restaurada: `math.mod` com `math.fmod` como alias, `string.gfind` e `table.getn`. Extensões de fork: `table.clone`, `table.isempty`, `table.nkeys`, `table.isarray`, `thread.exdata`, `thread.exdata2`, `jit.prngstate`, `lua_hashstring` e listagem de bytecode com constantes e linhas.

## As 344 alterações em relação ao LuaJIT original

Em relação ao LuaJIT original, este fork difere em 344 caminhos, registrados um a um no manifesto em [`docs/audit/divergence-manifest.json`](docs/audit/divergence-manifest.json). Como a lista completa é longa demais para caber bem neste README, ela está em arquivo próprio, agrupada pela categoria que o manifesto atribui a cada alteração: [a lista completa das 344 alterações](docs/alteracoes-em-relacao-ao-luajit-original.md). O resumo por categoria é este:

| categoria | alterações |
|---|---:|
| build | 36 |
| correção de defeito | 30 |
| documentação | 74 |
| infraestrutura de teste | 162 |
| recurso de compatibilidade | 42 |
| **total** | **344** |


## Validação

A suíte roda com o JIT ligado e desligado, e os números publicados são conferidos contra o binário compilado. Na branch padrão, são 892 testes, 882 aprovados e 10 pulos, em Linux e Windows, com 8 alvos executados, 5 com suíte completa verde. Uma auditoria diferencial contra Lua 5.2.4, 5.3.6, 5.4.9 e 5.5.1, com manifesto de divergências verificado contra o diff real, está em [`docs/audit/`](docs/audit/): cada desvio conhecido é corrigido, documentado ou fixado por teste, sem desvio silencioso. A compatibilidade é parcial: consulte a matriz e as limitações abaixo antes de migrar o seu código.

## Limitações conhecidas

Não é Lua 5.5 completo, e isso é declarado sem esconder. Para código que não toca nestes pontos, a compatibilidade é efetiva; para código que toca, o desvio é conhecido antes da migração.

- inteiros de 64 bits como subtipo próprio não existem, operadores bit a bit da 5.3 sem a semântica inteira completa e valores acima de 2 elevado a 53 arredondando;
- chunks compilados com `tE` usam `_ENV` lexical; o modo padrão continua com ambiente 5.1. `string.dump` recusa com `nil, erro` para o chunk e todas as suas funções, inclusive com depuração removida, e a entrada binária com `E` também é recusada. `setfenv` não sincroniza a upvalue lexical `_ENV`; consulte o [contrato de carregamento](docs/semantics.md#ambiente-lexical-por-chunk);
- coletor geracional aceito no chamado, respondendo sempre incremental;
- `global` sem a checagem de nil em execução da referência;
- `__istailcall` não suportado;
- `charpattern` do `utf8` sem o byte NUL;
- `math.random(0)` com 53 bits em vez de 64;
- `__close` sem `yield` no fim de escopo e função com `<close>` no interpretador;
- valores de usuário com múltiplos valores associados da API C da 5.4 e parâmetros do coletor da 5.5 ausentes.

O que restringe código válido fica atrás de flag desligada: hoje `LUAJIT_ENABLE_LUA55COMPAT`, que aplica a regra da 5.5 de a variável de controle do `for` ser somente leitura. A build padrão aceita tudo o que aceitava antes.

## Compilar e testar

```sh
make -j"$(nproc)"  # build
make test           # suíte completa, JIT ligado e desligado
make compat         # suíte, matriz e conferência dos números publicados
make asan           # build com AddressSanitizer e suíte
```

## Licença

LuaJIT 2.1, Copyright (C) 2005-2026 Mike Pall, licença MIT, ver [`COPYRIGHT`](COPYRIGHT). O texto original do upstream está em [`README`](README), sem extensão, e a documentação em [`doc/luajit.html`](doc/luajit.html). Este `README.md` é a página deste fork.
