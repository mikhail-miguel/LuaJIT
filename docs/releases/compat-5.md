# LuaJIT 2.1-compat.5 — compatibilidade Lua 5.1 → 5.5 (etapas 0 a 5)

Quarta release deste fork e a primeira com a **biblioteca da 5.4**:
`warn`, `coroutine.close`, `debug.setcstacklimit`, `__name` respeitado por
`tostring` e os nomes de modo do `collectgarbage`. Cobre as etapas **0 a 5** do
plano de compatibilidade.

Binário: `luajit-2.1-compat-5-linux-x86_64.tar.gz` (Linux x86-64, com `luajit`,
`libluajit.a`, cabeçalhos, `README` e estas notas).
Código-fonte: `luajit-2.1-compat-5-src.tar.gz` (árvore da tag).
Pacote Debian: `luajit_2.1.compat5-1_amd64.deb` — instala em `/usr/bin/luajit`
com bibliotecas, cabeçalhos, módulos `jit/*.lua`, man page e `pkg-config`.

> **Artefatos.** Publicados e **verificados** pela ação
> [`.github/workflows/release.yml`](../../.github/workflows/release.yml): ela
> constrói a tag, roda a suíte, empacota os dois tarballs e o `.deb`, anexa,
> e então baixa o que publicou, roda `sha256sum -c SHA256SUMS.txt`, recompila o
> tarball de código-fonte e instala o `.deb` para rodar a suíte com o binário
> instalado. Checksums ficam **só** no `SHA256SUMS.txt` anexado (binário e
> `.deb` não são reprodutíveis byte a byte; ver
> [`README.md`](README.md#checksums)).
>
> ```sh
> gh release download compat-5
> sha256sum -c SHA256SUMS.txt
> sudo dpkg -i luajit_2.1.compat5-1_amd64.deb
> luajit -v
> ```

## O que ficou compatível

### Novo nesta release (Etapa 5, flag `LJ_54LIB`)

* **`warn(...)`** — escreve `Lua warning: <argumentos concatenados>` em stderr.
  `@on` liga, `@off` desliga, qualquer `@...` desconhecido é engolido (para que
  um verbo de controle futuro não vire texto). Começa **desligado**, como no
  interpretador de referência, que só instala o escritor de avisos com `-W`.
  Argumento que não é string nem número levanta erro mesmo com avisos
  desligados — a referência faz o mesmo.
* **`coroutine.close(co)`** — fecha de verdade: encerra upvalues abertos, aborta
  o traço que estava rodando nela, solta a função inicial e encolhe a pilha.
  Respostas idênticas às da 5.4.9: `true` para suspensa ou nunca iniciada (que
  passa a `dead` e não pode mais ser resumida), `false, erro` para coroutine
  morta por erro (uma vez só), e erro nas duas recusas — `cannot close a
  running coroutine` e `cannot close a normal coroutine`.
* **`debug.setcstacklimit(n)`** — stub fiel: valida o argumento e responde
  sempre `200`, sem guardar nada, que é o que a 5.4.3+ faz (limite menor de
  pilha C é primitiva de crash; LuaJIT tem contabilidade própria).
* **`__name` no `tostring`** — `tostring(setmetatable({}, {__name = "MyType"}))`
  agora imprime `MyType: 0x...`; vale também para `string.format("%s")`, que usa
  o mesmo caminho. `__tostring` continua com prioridade e `__name` que não é
  string é ignorado.
* **`collectgarbage("generational"/"incremental")`** — aceitos para não quebrar
  código 5.4; a resposta é sempre `"incremental"` (PARTIAL declarado: o coletor
  do LuaJIT é único e incremental).

### Herdado das releases anteriores (Etapas 0 a 4)

Fundação (harness, matriz, benchmarks, docs, ADRs); 5.2 (`rawlen`,
`table.pack`/`unpack`, `package.searchers`/`searchpath`, `coroutine.running`
com `ismain`, `xpcall` com argumentos, `load` completo, `__len`, `__pairs`,
`__ipairs`); 5.3 (`utf8`, `string.pack`/`unpack`/`packsize`, `math.random`
inteiro, `//` com `__idiv`, `math.type`/`tointeger`/`ult`); superfície da 5.1
preservada (`math.mod`, `string.gfind`, `table.setn`).

## Testes executados

| verificação | resultado |
|-------------|-----------|
| `make test` (suíte inteira, JIT ligado **e** desligado) | **410/410 verdes** (eram 372) |
| validação diferencial contra `lua5.4.9` (`54_lib`, `53_idiv`, `53_math_type`, `53_math`, `53_strpack`, `53_utf8`) | **164/164 verdes** |
| `make inventory` | 91 checks: **53 OK, 7 PARTIAL, 31 ABSENT** (era 48/6/37) |
| `make bench` (13 workloads, melhor de 5, JIT ligado) | lado a lado com o binário da `compat-4`, mesma máquina: numérico 13,55–13,63 ms contra 13,55–13,59; `#t` 1,19–1,20 contra 1,19–1,20; chamadas 2,40–2,41 contra 2,40–2,43 — sem regressão |
| build limpo (`make clean && make`) | OK, suíte verde |
| `make deb TAG=compat-5` | pacote gerado, extraído e executado pelo próprio script |

Números por versão do inventário: 5.1 4/4; 5.2 30 OK / 2 PARTIAL; 5.3 12 OK / 4
PARTIAL; **5.4 7 OK / 1 PARTIAL**; 5.5 0.

## Desvios declarados

1. **Nomes de argumento em erro** aparecem como `'?'` (`bad argument #1 to
   '?'`). Atinge todas as bibliotecas; documentado, não corrigido.
2. **Sem subtipo `integer` de 64 bits** (ADR-002/ADR-013/ADR-017):
   `math.type` classifica por valor; `1 // 0` dá `inf`; `string.pack` é exato até
   `2^53`.
3. **`collectgarbage("generational")` é PARTIAL**: aceito, mas não há coletor
   geracional; a resposta é sempre `"incremental"`.
4. **O interruptor do `warn` é por processo**, não por `lua_State`: o
   `global_State` do LuaJIT não tem slot para ele e o fork não muda ABI por uma
   flag. Um embedder com vários estados veria avisos compartilhados.
5. **`debug.setcstacklimit` não tem efeito** além de validar e responder `200`.
6. `//` em cdata ausente; `math.maxinteger`/`mininteger` ausentes de propósito;
   `utf8.charpattern` começa em `\1`; `__gc` para tabelas ausente (ADR-010);
   `select(-1)` mantém o comportamento da 5.1 (ADR-004).

## Pendências conhecidas

* **`ipairs` honrando `__index`** — continua pendente, com o diagnóstico da
  tentativa revertida na etapa 4 em
  [`../compat/05-pending.md`](../compat/05-pending.md).
* **`coroutine.close` ainda não executa variáveis a-fechar** — depende de
  `<close>`, que é a etapa 6; o ponto de chamada já está isolado em
  `compat_coroutine_reset()`.
* `debug.getinfo().istailcall` ausente (etapa 8/9).
* `for` com controle read-only foi movido para a etapa 7, junto com os
  atributos da 5.5.
* `table.unpack` é alias da `unpack` da 5.1 e não honra `__index`;
  `debug.getlocal(level, -n)` para varargs não implementado.
* Núcleo (`src/lj_*.c`, `src/vm_*.dasc`) normaliza a documentação **ao tocar**
  (ver [`../compat/06-style.md`](../compat/06-style.md)).

## Como verificar

```sh
make test        # 410 testes, JIT ligado e desligado
make inventory   # regenera docs/compat/matrix.md (91 verificações)
make bench       # 13 workloads, comparáveis com a base b82d612
make deb TAG=compat-5
```
