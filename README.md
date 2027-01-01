# LuaJIT 2.1 compatível incrementalmente com Lua 5.1 a 5.5

**A versão de Lua mais compatível entre versões, mantendo inclusive os recursos declarados obsoletos, sem quebrar o código antigo e com cada recurso testado um a um.**

**Para quem está chegando:** é o LuaJIT de sempre, rápido como ele já era, só que agora entende também quase tudo do Lua novo, das versões 5.2 a 5.5, sem quebrar o código antigo da 5.1. Binários prontos para Linux, Windows, FreeBSD e OpenBSD, em 15 combinações de sistema e arquitetura.

**Para especialistas:** fork sobre a série rolling 2.1, sem remover legado: `_ENV` lexical opt-in pelo modificador `E`; `__gc` em tabelas ligado por padrão; `__len`, `__pairs` e `__ipairs`; divisão inteira gravável no JIT e entre `cdata`; `utf8`, `string.pack` e `string.unpack`; `const` e `close`, com `__close` fora do recorder; `global` contextual e modo estrito. Matriz de 89 verificações: 63 OK, 6 parciais e 20 ausentes; inteiros de 64 bits como subtipo, ausentes. Suíte de 892 testes, com 882 aprovados. Windows com MSVC e MinGW, 15 pacotes binários em 4 sistemas e PPC zerado.

---

## O que este projeto é, em uma frase

Este fork parte do LuaJIT 2.1 e acrescenta, de forma incremental, a compatibilidade com Lua 5.1, 5.2, 5.3, 5.4 e 5.5, sem retirar os recursos antigos que as versões novas do Lua declararam obsoletos ou removeram. Código de Lua 5.1 a 5.5 roda com compilação just-in-time nos laços quentes, e o código 5.1 que já existia continua rodando, porque nenhum recurso obsoleto é removido sem uma incompatibilidade concreta e provada. Dito de forma simples: o Lua novo quebra parte do código antigo, e o LuaJIT original não aceita parte do código novo; este fork é a ponte entre os dois.

Neste README, as palavras têm sempre o mesmo sentido. "OK" quer dizer que a verificação passou. "Parcial" quer dizer que o recurso existe, mas ainda não cobre tudo o que a versão-alvo do Lua faz. "Ausente" quer dizer que o recurso ainda não existe aqui. "Legado" e "obsoleto" dizem respeito aos recursos antigos que continuam funcionando de propósito, e não a código abandonado.

## `_ENV` lexical, quando você precisar

A release atual permite compilar um chunk com `_ENV` lexical usando o modificador `E` no modo `tE`. Isso é opt-in, isto é, só acontece quando você pede: o modo padrão continua preservando o comportamento do Lua 5.1.

```lua
local env = { x = 42 }
local f = assert(load("return x", "=exemplo", "tE", env))
assert(f() == 42)
```

O ambiente que você informa passa a ser a upvalue `_ENV` lexical do chunk. O `setfenv` continua agindo somente no ambiente do Lua 5.1 e não sincroniza essa upvalue lexical; são dois mecanismos distintos, e um não atualiza o outro.

Funcionam, entre outros: divisão inteira `//`, `<const>` e `<close>` com `__close`, `__gc` em tabelas ligado por padrão, `utf8`, `string.pack` e `string.unpack`, `bit32`, `global` com modo estrito, `table.create`, `table.move`, `coroutine.close`, `warn`, metatabela `__len`, `__pairs` e `__ipairs`, e as extensões que o ecossistema já usa, `table.clone`, `table.isempty`, `table.nkeys`, `table.isarray`, `thread.exdata`, `jit.prngstate` e `lua_hashstring`, com o limite de upvalues dobrado, de 60 para 120. E continuam funcionando `setfenv`, `loadstring`, `math.mod`, `table.getn` e `math.fmod` como alias.

## Teste agora

A última release é a [`v2.1-compat55-0.0.34`](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.34), com 23 anexos: 15 pacotes binários da matriz Zig 0.17.1, Linux em 9 arquiteturas, Windows em 3, FreeBSD em 2 e OpenBSD em 1, mais código-fonte, pacote Debian amd64, Windows MSVC e MinGW x86-64 e somas de verificação. Use `SHA256SUMS.txt`, `SHA256SUMS-windows.txt` e `SHA256SUMS-matriz-zig.txt` para conferir os downloads. Baixe, rode o seu código e meça: se ele usa recursos de Lua 5.2 a 5.5, a chance é rodar mais rápido sem reescrita. A branch padrão, `v2.1-compat55`, carrega o estado vigente do projeto.

## Para quem serve

Quem hoje roda Lua 5.4 ou 5.5 interpretado, em jogos, ferramentas, scripts embarcados e automação, ganha compilação just-in-time sem precisar reescrever o código para 5.1. Quem já usa LuaJIT em produção ganha a superfície nova sem trocar de máquina virtual, as extensões reunidas numa árvore só e correções de defeito do original. Quem mantém código antigo e código novo ao mesmo tempo ganha um interpretador só para os dois.

## Compatibilidade medida, não prometida

<!-- grau:start -->
Última release: **[`v2.1-compat55-0.0.34`](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.34)**, binários da matriz de compilação cruzada Zig 0.17.1.

| versão-alvo | grau |
|---|---|
| Lua 5.1 | completo |
| Lua 5.2 | quase completo |
| Lua 5.3 | parcial |
| Lua 5.4 | parcial |
| Lua 5.5 | parcial |
<!-- grau:end -->

O grau acima resume, versão por versão, o quanto este fork já cobre de cada Lua. Ele não é uma promessa: é o resultado das verificações abaixo, feitas uma a uma.

São 89 verificações contra os interpretadores de referência de cada versão, agrupadas pela versão que cada uma mira. A lista item por item está em [`docs/compat/matrix.md`](docs/compat/matrix.md).

<!-- matriz:start -->
| versão-alvo | OK | parcial | ausente | verificações |
|---|---:|---:|---:|---:|
| Lua 5.1 | 4 | 0 | 0 | 4 |
| Lua 5.2 | 34 | 1 | 10 | 45 |
| Lua 5.3 | 12 | 2 | 7 | 21 |
| Lua 5.4 | 10 | 2 | 2 | 14 |
| Lua 5.5 | 3 | 1 | 1 | 5 |
| **total** | **63** | **6** | **20** | **89** |
<!-- matriz:end -->

## Comparação

A tabela abaixo compara, recurso a recurso, o LuaJIT original 2.1, cada versão do Lua de referência e este fork. "Sim" quer dizer que o recurso existe; "não", que não existe; e as observações na coluna deste fork dizem exatamente onde ele ainda é parcial.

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

## As 335 alterações em relação ao LuaJIT original

Em relação ao LuaJIT original, este fork difere em 335 caminhos, registrados um a um no manifesto em [`docs/audit/divergence-manifest.json`](docs/audit/divergence-manifest.json). Como a lista completa é longa demais para caber bem neste README, ela está em arquivo próprio, agrupada pela categoria que o manifesto atribui a cada alteração: [a lista completa das 335 alterações](docs/alteracoes-em-relacao-ao-luajit-original.md). O resumo por categoria é este:

| categoria | alterações |
|---|---:|
| build | 36 |
| correção de defeito | 30 |
| documentação | 73 |
| infraestrutura de teste | 156 |
| recurso de compatibilidade | 40 |
| **total** | **335** |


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
