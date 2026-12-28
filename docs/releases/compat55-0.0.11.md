# LuaJIT 2.1 compat55-0.0.11: compatibilidade parcial com Lua 5.5

Décima primeira release de compatibilidade deste fork. **Nenhuma mudança de
comportamento:** o que entra é ferramenta — o gerador do `libdef` e a suíte de
testes — e o caminho que publica esta página sem nenhum passo manual (DEBT-041).

* Tag: `v2.1-compat55-0.0.11` — âncora dos artefatos desta página.
* **Commit exato da base herdada do LuaJIT: `b82d612`** (`v2.1`, intocada).
  Todo o trabalho está em `v2.1-compat55`; a diferença entre as duas é
  `git log b82d612..v2.1-compat55`.
* Binário: `luajit-2.1-compat55-0.0.11-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.11-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.11-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.11-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **311 casos, 622 execuções** (JIT ligado + desligado), verde em x86-64,
  nas quatro builds de flag, no GC64, no `make asan` e com o `make runnertest`.
* `*VERSION`, `jit.version` e `jit.version_num` **não** mudam, `BCDUMP_VERSION`
  **não** muda e a matriz continua **60 OK / 6 partial / 22 absent**: esta
  release não toca o runtime.

## O que muda

**1. O gerador do `libdef` consulta uma tabela, não o texto de uma macro
(DEBT-017, ADR-040).** O `buildvm` decidia se um `LJLIB_CF` condicional entrava
no `libdef` comparando o **texto** da linha `#if` com três nomes literais. Um
espaço a mais, um `#if defined(...)` ou uma macro nova com o mesmo papel deixavam
a função fora do registro — ou dentro, sem corpo, com o erro aparecendo só no
link. Agora existe uma tabela única (`libdef_macros[]`) e um nome de flag do fork
que não esteja nela **falha o build** com `unknown library flag '…'.
Register it in libdef_macros[]`.

*Prova de que nada mudou no que funcionava:* os quatro arquivos gerados
(`lj_libdef.h`, `lj_ffdef.h`, `lj_recdef.h`, `lj_bcdef.h`) saem **byte a byte
idênticos** aos do gerador antigo, no build padrão e nas três variantes de flag.
*Contraprova:* `#if LJ_52LBI` (typo) e `#if LJ_55LIB` (flag inexistente) passavam
em silêncio e agora param o build.

**2. A suíte roda um processo por arquivo de caso (DEBT-026, ADR-041).** Um caso
que estourava a pilha, escrevia em ponteiro nulo, chamava `os.exit` ou entrava em
laço infinito levava junto o resultado dos outros vinte e nove arquivos, e o TAP
que sobrava não dizia qual morreu. Agora:

```
not ok 5 - cases/02_crash.lua: the case file did not finish
  # the process died on signal 11
```

O limite é `--timeout=N` por arquivo (padrão 60 s), imposto por `timeout(1)` — um
*hook* cortaria o laço por dentro, mas desligaria o JIT, que é metade do que a
suíte mede. `make runnertest` gera as quatro formas de morrer e um arquivo
saudável depois delas, e roda dentro do `make compat`. O item "falha esperada"
ficou de fora com evidência: o caso que o motivou é o ppc, cujo defeito é o
emulador morrendo em código do sysroot, não uma asserção falhando.

**3. A release é criada pelo workflow, a partir da tag (DEBT-041, ADR-042).** A
tag continua sendo criada com `git tag <tag> <sha>` + `git push origin <tag>` —
é o push que dispara o build — e o `release.yml` faz o resto: confere que o
commit construído é o commit que a tag aponta **no remoto**, cria a release se
ela não existir (`gh release create --verify-tag`, nunca `--target`), anexa os
quatro arquivos, emite a atestação de proveniência e verifica o que publicou.
Esta é a primeira release publicada assim.

## Por que uma release sem mudança de comportamento

A regra do projeto é publicar quando o comportamento muda (ADR-015); ela não
proíbe publicar quando o que muda é o **processo** de publicar. Aqui a publicação
é o objeto: o caminho automático só se prova publicando por ele, e a condição de
encerramento do DEBT-041 pede **duas** releases verificadas — uma prova que
funciona, duas provam que se repete. A âncora dos artefatos é a tag, então quem
baixa esta release recebe exatamente a árvore descrita acima.

## Pendências declaradas

* `gh release download` continua falhando no ambiente que publica (`EOF`, mesma
  limitação de `gh run download`), então a conferência local dos anexos não é
  feita aqui: a evidência é o passo *Verify the published artifacts* do run, que
  baixa o que foi publicado, roda `sha256sum -c`, recompila o tarball de fonte,
  instala o `.deb` e roda a suíte com o binário instalado.
* `LUA54-ISTAILCALL` continua ABSENT (ADR-039) e os seis PARTIAL da matriz não
  mudaram nesta release.
* DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado com a próxima mudança de
  bytecode, sem bump isolado.
