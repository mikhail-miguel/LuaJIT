# LuaJIT 2.1 · compat55

**Lua moderno para quem quer continuar usando LuaJIT.**

Escreva scripts com divisão inteira, texto UTF-8 e variáveis constantes. Mantenha os módulos Lua 5.1 que usam `setfenv` e `loadstring`. Na mesma aplicação, chame bibliotecas C pela FFI e deixe o compilador JIT transformar os caminhos mais executados em código de máquina.

<!-- grau:start -->
**[Baixar 0.0.34](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.34)** · binários para 15 combinações de sistema e arquitetura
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
| versão-alvo | OK | parcial | ausente | verificações |
|-------------|----|---------|--------|--------------|
| Lua 5.1 | 4 | 0 | 0 | 4 |
| Lua 5.2 | 34 | 1 | 10 | 45 |
| Lua 5.3 | 12 | 2 | 7 | 21 |
| Lua 5.4 | 10 | 2 | 2 | 14 |
| Lua 5.5 | 3 | 1 | 1 | 5 |
| **total** | **63** | **6** | **20** | **89** |
<!-- matriz:end -->

## Limites de compatibilidade

* **Números.** Acima de 2⁵³, nem todo inteiro é representável em `double`. Os operadores bit a bit sobre números seguem regras de 32 bits. `math.random(0)` não oferece os 64 bits da referência.
* **Ambientes e bytecode.** `string.dump` recusa funções e closures filhas compiladas com `E`. Esse modo também recusa entrada binária. O bytecode do fork tem formato próprio. Guarde o fonte.
* **Recursos e corrotinas.** Laços com `<close>` podem ficar no interpretador. O fechamento não admite `yield`. Em `coroutine.close`, o método roda na thread que solicita o fechamento.
* **Coleta e API C.** O coletor continua incremental mesmo quando se solicita o modo geracional. A API não oferece todos os valores de usuário por userdata do Lua 5.4 nem os parâmetros de coleta do 5.5.
* **Lua 5.5.** Uma declaração `global` pode sobrescrever um valor existente. A restrição de escrita na variável de controle do `for` exige `LUAJIT_ENABLE_LUA55COMPAT`.

[Desvios conhecidos](docs/audit/pending.md) · [Decisões técnicas](docs/compat/04-decisions.md) · [Licença MIT](COPYRIGHT) · [README original](README)
