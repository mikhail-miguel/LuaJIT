# 03 — Estado atual

Atualizado ao fim de cada etapa, junto com o commit correspondente.

## Resumo

| item | valor |
|------|-------|
| etapas concluídas | 0 — fundação; 1 — aditivos da 5.2 |
| etapa em andamento | 2 — metatabela da 5.2 |
| conformidade total (matriz) | 33/81 OK, 2 partial, 46 absent |
| testes da suíte | 198 casos (JIT ligado + desligado) |
| suíte verde? | sim |
| próximo passo | Etapa 2 (ver [`05-pending.md`](05-pending.md)) |

## Etapa 0 — fundação (concluída)

**O que existe agora.**

* `test/harness.lua` — mini-framework sem dependências: `test`, `ok`, `eq`,
  `neq`, `near`, `err`, `noerr`, com mensagens que mostram valor esperado e
  obtido no formato de origem.
* `test/run.lua` — runner TAP-like; roda cada caso com JIT ligado e desligado,
  aceita `--filter`, `--list`, `--jit-only`, `--no-jit`, e descobre casos
  recursivamente.
* `test/tools/inventory.lua` — sonda o binário em 78 pontos de conformidade e
  gera `matrix.md` + `baseline.txt`.
* `test/cases/regression/` — 146 testes fixando o comportamento atual:
  núcleo (`01`), metatabelas (`02`), corrotinas (`03`), erros (`04`),
  biblioteca padrão (`05`), JIT (`06`), lexer/parser (`07`).
* `make test`, `make inventory`, `make compat`.

**Desvios descobertos (e fixados como teste).** Ver a seção "Desvios
encontrados durante o inventário" em [`01-inventory.md`](01-inventory.md).
Os principais: `%q` de inf/nan não faz round-trip numérico, `select(-1)` aceito,
`__len`/`__gc`/`__pairs` de tabela não honrados, bit a bit truncando em 32 bits,
cadeia de `__call` quebrando em 7 níveis.

**Nada foi alterado no runtime nesta etapa.** O binário é idêntico em
comportamento ao snapshot base; a etapa só adiciona rede de segurança.

## Etapa 1 — aditivos da 5.2 (concluída)

**Achado que mudou o plano.** O snapshot base já continha boa parte da 5.2,
mas atrás do flag histórico `LUAJIT_ENABLE_LUA52COMPAT` (`LJ_52`), que empacota
tudo junto: superfície aditiva **e** mudanças de comportamento
(`os.execute()` devolvendo `(ok, "exit", code)`, `__len` em tabelas, ...).
Ligar o flag inteiro quebraria código 5.1.

**Decisão.** Em vez de reescrever as funções (duplicando código já existente e
testado), o flag foi **fatiado**:

| flag | conteúdo | default |
|------|----------|---------|
| `LJ_52LIB` | superfície aditiva: `rawlen`, `table.pack/unpack`, `package.searchers`, `coroutine.running` com dois resultados, `debug.get/setuservalue` | **ligado** |
| `LJ_52` | mudanças de comportamento (metatabela, `os.execute`, ...) | desligado, opt-in |

`LUAJIT_DISABLE_LUA52LIB` desliga a superfície aditiva para quem precisa do
binário estritamente 5.1.

**Entregue.**
* `rawlen()` (com gravação de IR: `IR_FLOAD`/`IR_ALEN`, sem cair no interpretador).
* `table.pack` (com `n`) e `table.unpack` (alias da `unpack` 5.1).
* `package.searchers` como alias da **mesma** tabela de `package.loaders`.
* `coroutine.running()` devolvendo `(co, ismain)`.
* `debug.getuservalue`/`debug.setuservalue`.
* `string.format("%q", x)` para **qualquer** número emite literal numérico
  (`1e9999`, `-1e9999`, `(0/0)`, `3`), em vez de string citada — antes o
  resultado de `%q` de um número recarregava como *string*.

**Desvios documentados nesta etapa** (marcados `PARTIAL` na matriz):
`table.unpack` não honra `__index`; `debug.setuservalue` só aceita tabela.

**Matriz.** 25 → **33 OK** (81 checks). Suíte 146 → **198 testes**, verde com
JIT ligado e desligado.

## Medições

Ainda não há comparação antes/depois porque nenhuma etapa tocou a VM. O alvo
`make bench` entra na Etapa 2, junto com a primeira mudança em caminho quente.

## Como reproduzir

```sh
make -j$(nproc)     # build
make test           # suíte completa
make inventory      # regenera docs/compat/matrix.md
```
