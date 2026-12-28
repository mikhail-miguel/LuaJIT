# LuaJIT 2.1 compat55-0.0.12: compatibilidade parcial com Lua 5.5

Décima segunda release de compatibilidade deste fork. **Nenhuma mudança de
código e nenhuma mudança de comportamento:** o que entra é o registro da
`0.0.11` — commit, run, anexos, conferências — e a **segunda** publicação pelo
caminho automático, que é a condição de encerramento do DEBT-041: uma release
prova que funciona, duas provam que se repete.

* Tag: `v2.1-compat55-0.0.12` — âncora dos artefatos desta página.
* **Commit exato da base herdada do LuaJIT: `b82d612`** (`v2.1`, intocada).
  Todo o trabalho está em `v2.1-compat55`; a diferença entre as duas é
  `git log b82d612..v2.1-compat55`.
* Binário: `luajit-2.1-compat55-0.0.12-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.12-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.12-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.12-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **311 casos, 622 execuções** (JIT ligado + desligado), com
  `make runnertest` verde; matriz **60 OK / 6 partial / 22 absent**, sem
  alteração em relação à `0.0.11`.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.

## O que entra

**1. O registro da `0.0.11`.** Tag `v2.1-compat55-0.0.11` no commit `79cccb3`,
run `52370046918` verde com os 14 passos, quatro anexos publicados e a
verificação do próprio run (download dos anexos, `sha256sum -c`, tarball de fonte
recompilado com a suíte, `.deb` instalado rodando a suíte). A tag foi conferida
por `git ls-remote` **antes** e **depois** do run, e o commit não mudou.

**2. A segunda publicação pelo caminho automático (DEBT-041, ADR-042).** Nenhum
comando de release foi digitado para esta página existir: o push da tag
`v2.1-compat55-0.0.12` disparou o `release.yml`, que conferiu o commit da tag
contra o remoto, criou a release (`gh release create --verify-tag`), construiu,
anexou, atestou e verificou. Duas releases seguidas pelo mesmo caminho, em dois
commits diferentes, é o que fecha o item — o registro completo fica em
[`README.md`](README.md), seção "Estado da publicação".

## Por que uma release sem mudança de comportamento

A regra do projeto é publicar quando o comportamento muda; ela não proíbe
publicar quando o que muda é o processo de publicar. A âncora é a tag, então
quem baixa esta release recebe exatamente a árvore descrita acima — e a
propriedade que se está publicando é a de que **a tag basta**.

## Pendências declaradas

* `gh release download` continua falhando no ambiente que publica (`EOF`), então
  a conferência local dos anexos não é feita aqui; a evidência é o passo *Verify
  the published artifacts* do run, que confere o que ficou publicado.
* `LUA54-ISTAILCALL` continua ABSENT (ADR-039); os seis PARTIAL não mudaram.
* DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado com a próxima mudança de
  bytecode, sem bump isolado.
