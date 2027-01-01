# LuaJIT 2.1 · compat55

**Use recursos do Lua moderno em aplicações que dependem do LuaJIT.**

Este fork independente mantém o modelo de execução do Lua 5.1 e acrescenta recursos selecionados do Lua 5.2 ao 5.5. Você pode manter módulos que usam `setfenv`, chamar bibliotecas C pela FFI e adotar ambientes lexicais em um script por vez.

<!-- grau:start -->
**[Baixar 0.0.34](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.34)** · binários para 15 combinações de sistema e arquitetura
<!-- grau:end -->

[Escolher um pacote](docs/releases/compat55-0.0.34.md) · [Consultar compatibilidade](docs/compat/matrix.md) · [Compilar](docs/build.md) · [Histórico de versões](docs/releases/README.md)

## Uma regra, dois contratos

Imagine um serviço que cobra por lote. A regra é a mesma para todos os clientes. O tamanho do lote varia por contrato.

```lua
local regra = "return (itens + lote - 1) // lote"
local env = { itens = 125, lote = 50 }
local calcular = assert(load(regra, "=lotes", "tE", env))

assert(calcular() == 3)  -- 125 itens em lotes de 50
env.lote = 25
assert(calcular() == 5)  -- a mesma função lê o novo tamanho
```

A fórmula arredonda a quantidade de lotes para cima usando a divisão inteira `//`. Com o modificador `E`, a função busca `itens` e `lote` na tabela que recebeu como `_ENV`. Você compila a regra uma vez e pode mudar os dados sem recompilá-la. Os demais scripts continuam com o ambiente do Lua 5.1.

## O que muda na prática

| Se você precisa de… | Pode usar | Antes de migrar |
|---|---|---|
| Scripts com ambientes separados | `load` com `"tE"` e `_ENV` lexical | Guarde o fonte. `string.dump` recusa essas funções e suas filhas. |
| Dados binários e texto | `string.pack`, `string.unpack` e `utf8` | O tipo numérico padrão não representa todos os inteiros de 64 bits. |
| Liberação de recursos ao sair do escopo | `<close>` e `__close` | O fechamento não admite `yield`. Laços com `<close>` podem ficar no interpretador. |
| Finalização de tabelas | `__gc` habilitado por padrão | A coleta é incremental. Use `<close>` quando o momento da liberação importar. |
| Declarações explícitas | `<const>` e `global` contextual | Ao contrário do Lua 5.5.1, o fork permite inicializar um global já existente. |

## Experimente

[Baixe um binário](https://github.com/mikhail-miguel/LuaJIT/releases/latest) para Linux, Windows, FreeBSD ou OpenBSD. Confira [quais pacotes foram executados e como verificar o download](docs/releases/compat55-0.0.34.md). No diretório do executável, rode no Linux ou BSD:

```sh
./luajit -e 'print(jit.version, jit.os, jit.arch, 125 // 50)'
```

No PowerShell, use `.\luajit.exe` no lugar de `./luajit`. O último valor impresso deve ser `2`.

## Compatibilidade por versão

Cada linha conta os recursos que a [matriz de compatibilidade](docs/compat/matrix.md) verifica naquela versão. Uma aprovação vale para o caso testado. As quatro verificações de Lua 5.1, por exemplo, não representam toda a linguagem.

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

Consulte as [diferenças de semântica](docs/semantics.md) e os [desvios documentados](docs/audit/pending.md) antes de migrar. O bytecode deste fork tem formato próprio. Recompile a partir do fonte.

## Compilar e testar no Linux

```sh
git clone --branch v2.1-compat55 https://github.com/mikhail-miguel/LuaJIT.git
cd LuaJIT
make -j"$(nproc)"
make test
```

`make test` executa a suíte com o JIT ligado e desligado. `make compat` também verifica a matriz, a documentação e as sondas de compatibilidade. Veja os [pré-requisitos de compilação](docs/build.md) e os [resultados do CI](https://github.com/mikhail-miguel/LuaJIT/actions).

## Origem e licença

Baseado no [LuaJIT 2.1](https://luajit.org/) de Mike Pall, revisão [`b82d612`](https://github.com/LuaJIT/LuaJIT/commit/b82d612fe6d4d9901e63cb9fb9d7ddd201b03180). [Licença MIT](COPYRIGHT) · [README original](README) · [Alterações do fork](docs/audit/divergence-manifest.json)
