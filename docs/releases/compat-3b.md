# LuaJIT 2.1-compat.3b — compatibilidade Lua 5.1 → 5.5 (etapas 0 a 3b)

Primeira release pública deste fork. Ela cobre as etapas **0 a 3b** do plano de
compatibilidade: fundação, aditivos da 5.2, metatabelas da 5.2 e as bibliotecas
isoladas da 5.3 (`utf8`, `string.pack`, `math.random` inteiro), mais a
preservação explícita da superfície da 5.1.

Binário: `luajit-2.1-compat-3b-linux-x86_64.tar.gz` (Linux x86-64, com
`luajit`, `libluajit.a` e cabeçalhos, compilado com `make` puro a partir da tag).
Código-fonte: `luajit-2.1-compat-3b-src.tar.gz` (árvore do commit da tag) — o
GitHub também anexa automaticamente os arquivos `Source code` da tag.

> **Artefatos.** Os tarballs foram gerados e verificados nesta release, mas o
> ambiente que publicou não consegue enviar arquivos para
> `uploads.github.com`, então os anexos aparecem depois, pela ação
> [`.github/workflows/release.yml`](../../.github/workflows/release.yml) (ou por
> `gh release upload compat-3b <arquivo>`). Enquanto isso, o binário se
> reproduz em qualquer máquina Linux x86-64 com `make && make test`.
> Checksums dos tarballs gerados a partir da tag:
>
> ```
> 11e07266f12d90a66977a16fd63c8f8e1862532737f111b06ed5b050911496bb  luajit-2.1-compat-3b-linux-x86_64.tar.gz
> d5f7da339dbd0fe5c73cdc7c172b0eb7727deefb7f432dd4a6bbbf20f55cd701  luajit-2.1-compat-3b-src.tar.gz
> ```

## O que ficou compatível

**Lua 5.2 (Etapas 1 e 2)**

* `rawlen`, `table.pack` (com `n`) e `table.unpack`.
* `package.searchers` como alias de `package.loaders`, `package.searchpath`.
* `coroutine.running()` devolvendo `(co, ismain)`; `xpcall` com argumentos
  extras; `assert` devolvendo todos os argumentos; `debug.getuservalue` /
  `debug.setuservalue`.
* `load` com a assinatura completa (`chunkname`, `mode`, `env`), `%q`
  numérico recarregável.
* `__len` em tabelas, `__pairs` e `__ipairs`, com as flags `LJ_52LIB` /
  `LJ_52META` separadas do `LJ_52` (ADR-008, ADR-009).

**Lua 5.3 (Etapas 3 e 3b)**

* `utf8`: `char`, `code`, `codes`, `codepoint`, `len`, `offset`, `charpattern`,
  com o argumento `lax` da 5.4. Partes inválidas dão erro só quando lidas, como
  na referência.
* `string.pack` / `string.unpack` / `string.packsize`, validados **byte a byte**
  contra o Lua 5.4.9 de referência: todas as opções de tamanho e endianness,
  alinhamento (`!`, `X`), overflow com e sem sinal, inteiros de 16 bytes com
  extensão de sinal, posições (inclusive negativas) e todas as mensagens de
  erro.
* `math.random` com semântica inteira: `math.random(0)` com todos os bits,
  intervalo vazio recusado, argumento fracionário recusado,
  `math.randomseed(x, y)` aceito.
* `math.mod`, `string.gfind` e `table.setn` **restaurados** (regra permanente:
  nada antigo sai sem conflito concreto, ADR-012).

## Bug real corrigido nesta release

O gravador de traços de `math.random` (`src/lj_ffrecord.c`) só conhecia as
formas da 5.1: para `m == 0` ele emitia `floor(d*0) + 1`, isto é, **1 sempre**.
Com a semântica nova, interpretador e código compilado divergiram — 50 sorteios
davam 11 valores distintos com JIT ligado e 50 com JIT desligado. O gravador
passou a emitir guardas das pré-condições da 5.3 (ADR-014). Custo medido:
nenhum (`math.random(1,100)` em laço, 3,90 ms contra 3,94 ms da base).

## Testes executados

| verificação | resultado |
|-------------|-----------|
| `make test` (suíte inteira, JIT ligado **e** desligado) | **338/338 verdes** |
| validação diferencial contra `lua5.4.9` (`53_utf8`, `53_strpack`, `53_math`) | **92/92 verdes** |
| `make inventory` | 87 checks: **41 OK, 4 PARTIAL, 42 ABSENT** |
| `make bench` (10 workloads, melhor de 5, JIT ligado) | dentro do ruído da base `b82d612` |
| build limpo a partir da tag em worktree separado | OK, suíte verde |

Números por versão do inventário: 5.1 (superfície legada) 4/4; 5.2 30 OK / 2
PARTIAL; 5.3 7 OK / 2 PARTIAL; 5.4 1 OK; 5.5 0.

## Desvios declarados

1. **Nomes de argumento em erro** aparecem como `'?'` no caminho ERRDEF
   (`bad argument #1 to '?'`), não com o nome da função. Atinge todas as
   bibliotecas, não só as novas; documentado, não corrigido.
2. **Sem subtipo `integer` de 64 bits** (ADR-002, ADR-013): todo número é
   `double`. Consequências:
   * `string.pack`/`unpack` são exatos até `2^53`; acima disso a leitura
     arredonda (`LUA53-STRING-PACK` = PARTIAL, verificado comparando **bytes**);
   * `math.random(0)` devolve 53 bits aleatórios, não 64;
   * `math.randomseed(x)` não devolve os componentes da semente.
3. **`utf8.charpattern`** começa em `\1`, não em `\0`: o motor de padrões da
   5.1 do LuaJIT não aceita NUL dentro de um conjunto
   (`LUA53-UTF8-CHARPTN` = PARTIAL).
4. **`__gc` para tabelas** não entra agora (ADR-010).
5. **`select(-1)`** mantém o comportamento da 5.1 (ADR-004).

## Pendências conhecidas

* `ipairs` ainda não honra `__index` (herdado da Etapa 2) — entra na etapa 4.
* `table.unpack` é alias da `unpack` da 5.1 e não honra `__index`.
* `debug.getlocal(level, -n)` para varargs não implementado.
* `utf8.charpattern` e a busca de padrões com NUL; `__gc` para tabelas.
* Núcleo (`src/lj_*.c`, `src/vm_*.dasc`) ainda não segue as diretrizes de
  documentação — normalização **ao tocar**, ver
  [`../compat/06-style.md`](../compat/06-style.md).

## Como verificar

```sh
make test        # 338 testes, JIT ligado e desligado
make inventory   # regenera docs/compat/matrix.md
make bench       # 10 workloads, comparáveis com a base
```
