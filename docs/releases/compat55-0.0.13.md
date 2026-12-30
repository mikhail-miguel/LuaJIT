# LuaJIT 2.1 compat55-0.0.13: compatibilidade parcial com Lua 5.5

Décima terceira release de compatibilidade deste fork. **Nenhuma mudança de
código e nenhuma mudança de comportamento:** o que entra é diagnóstico de CI
(o log de cada job passa a viajar como artifact) e o procedimento de publicação,
que agora é uma página só — e é esta release que o prova, publicada seguindo
apenas `docs/operations.md` §4.

* Tag: `v2.1-compat55-0.0.13` — âncora dos artefatos desta página.
* **Commit exato da base herdada do LuaJIT: `b82d612`** (`v2.1`, intocada).
  Todo o trabalho está em `v2.1-compat55`; a diferença entre as duas é
  `git log b82d612..v2.1-compat55`.
* Binário: `luajit-2.1-compat55-0.0.13-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.13-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.13-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.13-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **311 casos, 622 execuções** (JIT ligado + desligado), com
  `make runnertest` verde; matriz **60 OK / 6 partial / 22 absent**, sem
  alteração em relação à `0.0.12`.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.

## O que entra

**1. O log de cada job do CI viaja como artifact (DEBT-045, ADR-043).** A
anotação de um passo vermelho era o log inteiro escapado à mão (`%` → `%25`,
quebra de linha → `%0A`), truncado nos 700 bytes do `release.yml`; o log completo
não saía de lugar nenhum, e o log do job não é legível do ambiente que publica
estas releases. Agora:

* cada job publica um artifact com tudo o que escreveu — `x86-64-logs`
  (`compat.out`), `flags-<FLAG>-logs` (`suite.out`), `asan-logs` (`asan.out`),
  `clean-clone-logs` (`clean.out`, que vivia em `$RUNNER_TEMP` e morria com o
  runner), `<arch>-logs` (`apt.out`, `build.out`, `suite.out`, `trace.txt`) e
  `release-verify-logs` (`verify.out` + `dist/SHA256SUMS.txt`);
* a anotação passou a ser **uma linha**, dizendo o que falhou e em qual artifact
  está o log.

*Prova reproduzida:* um run com um caso falhando de propósito publicou seis
artifacts (com tamanho e digest na API) e dois passos de prova baixaram o
artifact de volta e o compararam com o arquivo do runner com `cmp` — byte a byte
igual. O caso e os passos de prova foram removidos no commit seguinte.

**2. A publicação é uma página só (DEBT-046).** `docs/operations.md` §4 virou um
procedimento numerado, com o comando e o resultado esperado em cada passo: antes
de taguear (árvore limpa, `make compat`, notas, `readme.lua`, `check-deb-versions`),
criar a tag e disparar, conferir o que foi publicado (tag no commit, run verde,
título, quatro anexos, época do pacote) e registrar — e o passo da época só fecha
com `sh tools/packaging/check-deb-versions.sh` verde, cuja escada de versões
dentro da época passou a listar `0.0.11`, `0.0.12` e `0.0.13` (antes ela ia de
`0.0.10` direto para `0.1.0`, e as versões publicadas no meio não apareciam).
Esta release foi produzida seguindo exatamente essa lista, sem consultar
histórico.

## Por que uma release sem mudança de comportamento

A regra é publicar quando o comportamento muda (ADR-015); ela não proíbe
publicar quando o que muda é o **processo** de publicar e o de diagnosticar. A
âncora é a tag, então quem baixa esta release recebe exatamente a árvore
descrita acima — o binário é o mesmo da `0.0.12` em comportamento, e as
diferenças estão em `docs/`, `.github/workflows/` e no que o CI entrega quando
algo falha.

## Pendências declaradas

* `gh release download` e o `.zip` de um artifact continuam inacessíveis do
  ambiente que publica (`EOF`: os dois saem por hosts fora da allowlist de rede).
  A conferência dos anexos é o passo *Verify the published artifacts* do próprio
  run; a do artifact de log é o `cmp` que o run fez.
* `LUA54-ISTAILCALL` continua ABSENT (ADR-039); os seis PARTIAL não mudaram.
* DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado com a próxima mudança de
  bytecode, sem bump isolado.
