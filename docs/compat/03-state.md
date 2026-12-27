# 03 — Estado atual

Atualizado ao fim de cada etapa, junto com o commit correspondente.

## Resumo

| item | valor |
|------|-------|
| etapa concluída | 0 — fundação |
| etapa em andamento | 1 — aditivos da 5.2 |
| conformidade total (matriz) | 25/78 OK, 1 partial, 52 absent |
| testes da suíte | 146 casos (JIT ligado + desligado) |
| suíte verde? | sim |
| próximo passo | Etapa 1 (ver [`05-pending.md`](05-pending.md)) |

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

## Medições

Ainda não há comparação antes/depois porque nenhuma etapa tocou a VM. O alvo
`make bench` entra na Etapa 2, junto com a primeira mudança em caminho quente.

## Como reproduzir

```sh
make -j$(nproc)     # build
make test           # suíte completa
make inventory      # regenera docs/compat/matrix.md
```
