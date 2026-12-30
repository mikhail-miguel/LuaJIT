# LuaJIT 2.1-compat.6 — compatibilidade Lua 5.1 → 5.5 (etapas 0 a 6)

Quinta release deste fork e a primeira com **mudança na linguagem 5.4**:
variáveis *to-be-closed* (`local x <close>`) e o atributo `<const>`. Cobre as
etapas **0 a 6** do plano de compatibilidade.

Binário: `luajit-2.1-compat-6-linux-x86_64.tar.gz` (Linux x86-64, com `luajit`,
`libluajit.a`, cabeçalhos, `README` e estas notas).
Código-fonte: `luajit-2.1-compat-6-src.tar.gz` (árvore da tag).
Pacote Debian: `luajit_2.1.compat6-1_amd64.deb` — instala em `/usr/bin/luajit`
com bibliotecas, cabeçalhos, módulos `jit/*.lua`, man page e `pkg-config`.

> **Artefatos.** Publicados e verificados pela ação
> [`.github/workflows/release.yml`](../../.github/workflows/release.yml), que
> constrói a tag, roda a suíte, empacota os tarballs e o `.deb`, anexa e então
> baixa o que publicou, roda `sha256sum -c SHA256SUMS.txt`, recompila o
> tarball de código-fonte e instala o `.deb` para rodar a suíte com o binário
> instalado. Detalhes em [`README.md`](README.md).
>
> ```sh
> gh release download compat-6
> sha256sum -c SHA256SUMS.txt
> sudo dpkg -i luajit_2.1.compat6-1_amd64.deb
> luajit -v
> ```

## O que ficou compatível

### Novo nesta release (Etapa 6, ADR-020)

* **`local x <close> = v`** — o valor é fechado na saída do escopo: fim normal,
  `break`, `goto`/`continue`, `return` e unwinding de erro. A ordem é a inversa
  da declaração, e o metamétodo recebe o erro pendente (`nil` quando a saída é
  normal). É o primeiro recurso da 5.4 neste fork que muda o **bytecode**:
  opcode `BC_TBC` novo e `BC_UCLO` passando a fechar também as variáveis
  pendentes.
* **`__close`** — procurado na metatabela do valor **direto** (sem `__index`,
  como a 5.4). Um valor sem `__close` que não seja `nil` nem `false` levanta
  `variable 'x' got a non-closable value` na declaração, com a posição, texto
  idêntico ao da referência.
* **Erro dentro de `__close`** — substitui o erro pendente e é o que sai do
  `pcall` (ou do processo). O interpretador não cai, e as demais variáveis
  pendentes do escopo continuam sendo fechadas.
* **`coroutine.close(co)`** agora fecha o que a coroutine suspensa deixou
  pendente e devolve `false, erro` se um `__close` falhar.
* **`local x <const>`** — e também `<close>`: variável constante, atribuir é
  erro de compilação (`attempt to assign to const variable 'x'`).
* **`return f()` deixa de ser tail call** quando há variável pendente no
  escopo, para que o fechamento aconteça na ordem da referência.

### Herdado das releases anteriores (Etapas 0 a 5)

Fundação (harness, matriz, benchmarks, docs, ADRs); 5.2 (`rawlen`,
`table.pack`/`unpack`, `package.searchers`/`searchpath`, `coroutine.running`
com `ismain`, `xpcall` com argumentos, `load` completo, `__len`, `__pairs`,
`__ipairs`); 5.3 (`utf8`, `string.pack`/`unpack`/`packsize`, `math.random`
inteiro, `//` com `__idiv`, `math.type`/`tointeger`/`ult`); 5.4 biblioteca
(`warn`, `coroutine.close`, `debug.setcstacklimit`, `__name`, modos de
`collectgarbage`); superfície da 5.1 preservada (`math.mod`, `string.gfind`,
`table.setn`).

## Testes executados

| verificação | resultado |
|-------------|-----------|
| `make test` (suíte inteira, JIT ligado **e** desligado) | **432/432 verdes** (eram 410) |
| `test/cases/54_tbc.lua` no binário de referência (`lua5.4.9`) | **22/22 verdes** — mesmo arquivo, dois runtimes |
| sondas diferenciais contra a 5.4.9 (`s6b.lua`, `dev1..3.lua`) | idênticas, exceto os dois desvios declarados |
| `make inventory` | 91 checks: **55 OK, 7 PARTIAL, 29 ABSENT** (era 53/7/31) |
| `make bench` (13 workloads, melhor de 5, JIT ligado) | lado a lado com o binário da `compat-5`: numérico 13,55 ms contra 13,55; `#t` 1,19 contra 1,19; chamadas 2,39 contra 2,39; `pairs` 3,24 contra 3,21 — sem regressão |
| build limpo (`make clean && make`) | OK, suíte verde |
| ASan (`-fsanitize=address`) nas sondas de `<close>` | sem report, inclusive no caminho de erro |

Números por versão do inventário: 5.1 4/4; 5.2 30 OK / 2 PARTIAL; 5.3 10 OK / 3
PARTIAL; **5.4 3 OK**; 5.5 0.

## Dois bugs que a comparação com a referência pegou

1. **`repeat` não fechava por iteração**: sem upvalues, o `JMP` de volta ao topo
   do laço pulava o `UCLO`, e as duas iterações fechavam o *mesmo* slot no fim
   (`f1/nil f1/nil` em vez de `f0/nil f1/nil`).
2. **`return f()` virava tail call** e fechava as variáveis antes do chamado
   rodar (`c/nil d/nil` em vez de `d/nil c/nil`).

Os dois estão cobertos por teste em `test/cases/54_tbc.lua` e descritos em
[`../compat/03-state.md`](../compat/03-state.md).

## Desvios declarados

1. **`__close` não pode dar `yield`** no fim normal de escopo: o fechamento
   entra na VM por uma chamada C, então o `yield` bate em "attempt to yield
   across C-call boundary". A 5.4 permite.
2. **`coroutine.close` roda o `__close` na thread corrente**, não na coroutine:
   `coroutine.running()` dentro do metamétodo responde a thread que chamou
   `close`. A 5.4 roda na coroutine.
3. **Função que declara `<close>` roda no interpretador**: `BC_TBC` é NYI no
   gravador de traços, como já acontece com `_ENV`/`pcall`.
4. Nomes de argumento em erro aparecem como `'?'`; sem subtipo `integer` de
   64 bits (ADR-002/013/017); `collectgarbage("generational")` é PARTIAL;
   o interruptor do `warn` é por processo; `debug.setcstacklimit` é stub;
   `ipairs` não honra `__index`; `__gc` para tabelas ausente (ADR-010);
   `select(-1)` mantém o comportamento 5.1 (ADR-004).

## Pendências conhecidas

* **`arm`, `arm64` e `ppc` não geram `lj_vm.S`** desde a etapa 4 — bug
  pré-existente (`||` inválido dentro de corpos de macro no DynASM), não
  introduzido nesta etapa. **Bloqueia o build dessas arquiteturas**, e portanto
  também a validação dos handlers de `BC_TBC`/`BC_UCLO` que esta etapa
  escreveu nelas. `x86` e `mips`/`mips64` ao menos geram assembly.
* `coroutine.yield` dentro de `__close` e o `coroutine.running()` do desvio 2
  pedem um caminho de retomada próprio para o fechamento.
* Fast path do `UCLO` (pular a chamada C quando não há upvalue nem variável
  pendente) só existe em x86/x64; nas demais arquiteturas a chamada é sempre
  feita.
* `for` com controle read-only, `global` da 5.5 e demais itens das etapas
  seguintes continuam em [`../compat/05-pending.md`](../compat/05-pending.md).

## Como verificar

```sh
make test        # 432 testes, JIT ligado e desligado
make inventory   # regenera docs/compat/matrix.md (91 verificações)
make bench       # 13 workloads, comparáveis com a base b82d612
make deb TAG=compat-6
```
