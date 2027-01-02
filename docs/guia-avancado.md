# Do bytecode ao código de máquina

[README](../README.md) · [Arquitetura](architecture.md) · [API C](interfaces.md) · [Decisões do projeto](compat/04-decisions.md)

## Verifique se o laço compilou

Use uma árvore compilada do fork em Linux x86-64. Os módulos de diagnóstico ficam em `src/jit`. Os pacotes que contêm apenas o executável e a licença não incluem esses módulos.

Salve como `lotes.lua` na raiz do repositório.

```lua
local function contar(n, tamanho)
  local total = 0
  for i = 1, n do
    total = total + i // tamanho
  end
  return total
end

assert(-7 // 2 == -4)
assert(7LL // 2LL == 3LL)
local resultado = contar(100000, 10)
assert(resultado == 499960000)
print(resultado)
```

```sh
export LUA_PATH='src/?.lua;;'
src/luajit -bl lotes.lua
src/luajit -joff lotes.lua > interpretado.txt
src/luajit -Ohotloop=2 -jv lotes.lua > jit.txt 2> tracos.txt
cmp interpretado.txt jit.txt
cat tracos.txt
src/luajit -Ohotloop=2 -jdump=i lotes.lua
```

Procure `IDIVVV` na listagem, pois os dois operandos do laço estão em registradores. No log de `-jv`, localize o traço da linha do `for` que termina em `loop`. O `cmp` comprova igualdade da saída. Só o log comprova que o laço compilou.

Em [`lj_record.c`](../src/lj_record.c), os casos `BC_IDIVNV`, `BC_IDIVVN` e `BC_IDIVVV` compartilham o tratamento numérico. O gravador emite divisão e arredondamento para baixo. A otimização pode transformar a representação intermediária. A asserção com `7LL` exercita cdata separadamente e não demonstra compilação desse caminho.

Use `hotloop=2` para investigar o traço. Para medir desempenho, remova os diagnósticos, use a configuração de produção e registre arquitetura, compilador, flags e carga. Separe o tempo de aquecimento do tempo em regime estável.

## Ambientes e persistência

Teste a fronteira entre o ambiente tradicional de função e a upvalue lexical antes de migrar um carregador de plugins.

```lua
local env = { x = 7 }
local fonte = "return function() return x end"
local chunk = assert(load(fonte, "=plugin", "tE", env))
local ler = chunk()
setfenv(ler, { x = 9 })
assert(ler() == 7)
env.x = 11
assert(ler() == 11)
local bytes, erro = string.dump(ler, true)
assert(bytes == nil and type(erro) == "string")

local legado = assert(loadstring("return x"))
setfenv(legado, { x = 9 })
assert(legado() == 9)
```

Guarde o fonte e o modo de carregamento. `E` é uma escolha por trecho textual. O fork recusa o dump também nas funções filhas. Uma tabela de ambiente seleciona os nomes disponíveis, mas não garante isolamento de código não confiável.

## Fechamento determinístico e coleta

```lua
local eventos = {}
local mt = { __close = function(obj, erro)
  eventos[#eventos + 1] = obj.nome
  assert(erro == "falha")
end }

local ok, erro = pcall(function()
  local a <close> = setmetatable({nome="a"}, mt)
  local b <close> = setmetatable({nome="b"}, mt)
  error("falha", 0)
end)
assert(not ok and erro == "falha")
assert(table.concat(eventos) == "ba")
```

Use `<close>` com objetos que implementam `__close`. Um arquivo retornado diretamente por `io.tmpfile()` nesta versão não oferece esse método. Use `file:close()` ou um objeto que implemente o fechamento. Para finalização por coleta, defina `__gc` antes de associar a metatabela. Adicioná-lo depois não registra retroativamente a tabela.

O [gravador](../src/lj_record.c) interrompe a gravação em `BC_TBC` e `BC_UCLO`. Um traço em uma função chamada por `__close` não prova que o laço com o fechável compilou. A [contraprova de saídas laterais](audit/contracts.md) documenta a diferença.

## FFI, ABI e portabilidade

* **Inteiros.** Para preservar um valor de 64 bits, mantenha-o como `int64_t` ou `uint64_t` desde a entrada. Converter um `double` já arredondado para cdata não recupera os bits perdidos.
* **Chamadas.** Teste separadamente Lua → C e C → Lua. O porte [s390x](compat/10-s390x-port.md) tem interpretador e chamadas para C, sem compilador JIT nem callbacks FFI.
* **Portes.** Consulte os registros de [RISC-V 64](compat/09-riscv64-port.md) e [LoongArch64](compat/11-loongarch64-port.md). A execução sob QEMU testa comportamento. Para avaliar velocidade, meça no processador de destino.

| Comando na raiz | O que verificar |
|---|---|
| `make test` | Resultados por modo e motivos dos testes ignorados |
| `make ffiabi` | Argumentos, estruturas, retornos e callbacks conforme a arquitetura |
| `make compat` | Suíte, inventário, documentação e sondas de integração |
| `make asan` | Compilação instrumentada e execução com AddressSanitizer |

Consulte o [guia de compilação](build.md) para requisitos e flags. Registre a revisão com `git rev-parse HEAD` e compare os resultados com a [matriz de comportamentos](compat/matrix.md).
