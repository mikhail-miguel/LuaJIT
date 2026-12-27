# LuaJIT 2.1-compat.4 — compatibilidade Lua 5.1 → 5.5 (etapas 0 a 4)

Terceira release deste fork e a primeira com **aritmética da 5.3**: o operador
de divisão inteira `//` com o metamétodo `__idiv`, e os auxiliares numéricos
`math.type`, `math.tointeger` e `math.ult`. Cobre as etapas **0 a 4** do plano
de compatibilidade.

Binário: `luajit-2.1-compat-4-linux-x86_64.tar.gz` (Linux x86-64, com
`luajit`, `libluajit.a` e cabeçalhos, compilado com `make` puro a partir da tag).
Código-fonte: `luajit-2.1-compat-4-src.tar.gz` (árvore do commit da tag) — o
GitHub também anexa automaticamente os arquivos `Source code` da tag.

> **Artefatos.** Como na `compat-3b`, o ambiente que publica esta release não
> consegue enviar arquivos para `uploads.github.com`; os anexos entram pela
> ação [`.github/workflows/release.yml`](../../.github/workflows/release.yml)
> (ou por `gh release upload compat-4 <arquivo>`). Enquanto isso o binário se
> reproduz em qualquer Linux x86-64 com `make && make test`.
> Checksums dos tarballs gerados a partir da tag:
>
> ```
> 4c3d4882c91988e7dc1a82d6fbec96233b9b63a605b875c8394fd662103032e6  luajit-2.1-compat-4-linux-x86_64.tar.gz
> f7154fe327363a9322ed46d6d78a7822c7dfd02b3b184ce2c5d317cedd97c769  luajit-2.1-compat-4-src.tar.gz
> ```

## O que ficou compatível

### Novo nesta release (Etapa 4)

* **`//` de verdade, não desugar**: `a // b` compila para
  `BC_IDIVVN/NV/VV`, no mesmo cluster aritmético de `+ - * / %`
  (ADR-016). Isso preserva três coisas que um desugar para `math.floor(a/b)`
  quebraria: a precedência da `*`, a mensagem de erro da referência e o
  metamétodo.
* **`__idiv`** honrado em tabelas e userdata; `lj_meta_arith` trata o caso
  numérico por `lj_vm_idiv` e o resto pelo metamétodo.
* **JIT compila `//`**: gravação como `IR_DIV` + `IR_FPMATH` `FLOOR`, sem
  opcode de IR novo. Medido em laço de 1M: `//` 1,40 ms contra `/` 1,41 ms.
* **`math.type`**, **`math.tointeger`**, **`math.ult`** com a semântica da
  5.3 (ADR-017), incluindo `math.ult` comparando como `uint64_t` e recusando
  operando sem representação inteira com a mensagem da referência.

### Herdado das releases anteriores (Etapas 0 a 3b)

* Fundação (harness, matriz, benchmarks, docs, ADRs).
* 5.2: `rawlen`, `table.pack`/`unpack`, `package.searchers`/`searchpath`,
  `coroutine.running()` com `ismain`, `xpcall` com argumentos, `assert`
  multi-retorno, `load` completo, `__len`, `__pairs`, `__ipairs`.
* 5.3: `utf8`, `string.pack`/`unpack`/`packsize`, `math.random` inteiro.
* Superfície da 5.1 preservada (`math.mod`, `string.gfind`, `table.setn`).

## Testes executados

| verificação | resultado |
|-------------|-----------|
| `make test` (suíte inteira, JIT ligado **e** desligado) | **372/372 verdes** (338 na 3b, +34 dos casos novos) |
| validação diferencial contra `lua5.4.9` (`53_idiv`, `53_math_type`, `53_math`, `53_strpack`, `53_utf8`) | **126/126 verdes** |
| `make inventory` | 91 checks: **48 OK, 6 PARTIAL, 37 ABSENT** |
| `make bench` (12 workloads, melhor de 5, JIT ligado) | dentro do ruído da 3b: numérico 14,36 ms (era 14,33/14,40), `%d` 20,04 ms (19,86/19,96), `math.random(1,100)` 3,91 ms (3,90/3,94) |
| build limpo (`make clean && make`) a partir da tag | OK, suíte verde |

Números por versão do inventário: 5.1 (superfície legada) 4/4; 5.2 30 OK / 2
PARTIAL; 5.3 **12 OK / 4 PARTIAL**; 5.4 2 OK; 5.5 0.

Casos novos: `test/cases/53_idiv.lua` (22 testes: piso nos quatro sinais,
mistura com precedência, strings numéricas, `__idiv`, erros, fold de constante
contra execução) e `test/cases/53_math_type.lua` (12 testes, com o desvio de
`math.type` fixado explicitamente para os dois interpretadores).

## Desvios declarados

1. **Nomes de argumento em erro** aparecem como `'?'` (`bad argument #1 to
   '?'`). Atinge todas as bibliotecas; documentado, não corrigido.
2. **Sem subtipo `integer` de 64 bits** (ADR-002, ADR-013). Nesta etapa a
   consequência visível é nova:
   * `math.type` classifica **por valor**: `math.type(2^60)` responde
     `"integer"`, onde a referência responde `"float"` (o valor é exato); e
     `math.type(3.0)` responde `"integer"`, não `"float"`. `LUA53-MATH-TYPE` =
     PARTIAL, fixado em teste nos dois interpretadores.
   * `1 // 0` devolve `inf` em vez de levantar
     `attempt to perform 'n//0'`: o erro da referência existe só quando os dois
     operandos são inteiros. `LUA53-IDIV` = OK com esse caso remarcado como
     PARTIAL.
3. **`//` em cdata** (`7LL // 2LL`) levanta
   `attempt to perform arithmetic on a cdata value` — o FFI não tem `__idiv`.
4. **`math.maxinteger`/`math.mininteger`** continuam ausentes de propósito:
   anunciar `2^53-1` como máximo quebraria comparações contra a referência
   (ADR-017).
5. `utf8.charpattern` começa em `\1`; `__gc` para tabelas ausente (ADR-010);
   `select(-1)` mantém o comportamento da 5.1 (ADR-004).

## Pendências conhecidas

* **`ipairs` honrando `__index`** (herdado da Etapa 2, tentado na 4 e
  **revertido**): o handler de `ipairs_aux` em assembly não distingue nil real
  de valor vindo de `__index`, e a rota pelo fallback em C derrubava o processo
  (segfault) no caminho do metamétodo. O diagnóstico completo, com o caminho
  sugerido para a próxima tentativa, está em
  [`../compat/05-pending.md`](../compat/05-pending.md). Preferimos um build
  verde com o desvio declarado a um `ipairs` que às vezes quebra.
* Handlers de `BC_IDIV*` dos backends que não são x86-64 **não verificados em
  hardware** (seguem o mesmo padrão de `BC_POW`/`BC_MOD`).
* `table.unpack` é alias da `unpack` da 5.1 e não honra `__index`.
* `debug.getlocal(level, -n)` para varargs não implementado.
* Núcleo (`src/lj_*.c`, `src/vm_*.dasc`) ainda não segue as diretrizes de
  documentação — normalização **ao tocar**, ver
  [`../compat/06-style.md`](../compat/06-style.md).

## Como verificar

```sh
make test        # 372 testes, JIT ligado e desligado
make inventory   # regenera docs/compat/matrix.md (91 verificações)
make bench       # 12 workloads, comparáveis com a base b82d612
```
