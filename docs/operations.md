# Operação: instalar, testar, depurar, publicar e recuperar

Receitas executadas no commit `e50b019`. Cada comando assume a raiz do
repositório como diretório corrente.

## 1. Instalar e rodar

```sh
make -j"$(nproc)"
./src/luajit -v                     # LuaJIT 2.1.<relver>
./src/luajit -e 'print(("x"):rep(3), 7 // 2, math.type(3))'
sudo make install PREFIX=/usr      # /usr/bin/luajit + lib + headers + jit/*.lua
```

`make install` depende de `src/luajit`; `DESTDIR` é absoluto por dentro
(`make install DESTDIR=/tmp/root`), porque o alvo entra em `src/` antes de
escrever.

## 2. Testar

```sh
make test                     # 311 casos × 2 modos (JIT on/off) = 622 execuções
./src/luajit test/run.lua --filter=53_strpack     # um arquivo
./src/luajit test/run.lua --jit-only              # 311 execuções
./src/luajit test/run.lua --list                  # ids
./src/luajit test/run.lua --timeout=120           # limite por arquivo (padrão 60 s)
make runnertest               # prova o runner (arquivos que abortam de propósito)
make inventory                # regenera docs/compat/matrix.md + baseline.txt
make docscheck                # README.md x matriz x título da última release
make debtcheck                # catálogo de débitos x triagem x 03-state
make coverage                 # cobertura de C (--coverage + gcov; não é gate)
make compat                   # test + inventory + docscheck + debtcheck + runnertest
make bench                    # micro-benchmarks (sem CI)
```

Saída TAP-like (`ok`/`not ok`); o resumo final é
`622 tests, 622 passed, 0 failed, 0 skipped (on+off)`. **"622 tests" são 622
execuções**: 311 casos rodados com JIT ligado e desligado (DEBT-023).

Cada **arquivo** de caso roda em processo próprio (DEBT-026, ADR-041): um caso
que estoura a pilha, escreve em ponteiro nulo ou entra em laço infinito custa
**uma linha**, não a execução inteira, e a linha diz qual arquivo foi:

```
not ok 5 - cases/02_crash.lua: the case file did not finish
  # the process died on signal 11
```

O limite por arquivo é imposto por `timeout(1)` quando ele existe (`--timeout=N`,
padrão 60 s, `0` desliga); sem a ferramenta, a execução avisa que o limite não
pode ser imposto. Um arquivo que morre perde o rótulo `[on]`/`[off]` da última
execução — o processo morreu, então o runner não sabe em que modo estava. Um build
com `LUAJIT_DISABLE_*` reporta 570/590/588 com 52/32/34 pulos no lugar de falhas
(ADR-026); o build com `LUAJIT_ENABLE_LUA55COMPAT` reporta 620 com 2 pulos
declarados, o caso que atribui à variável de controle do `for` (ADR-029).

## 3. Depurar

| sintoma | como investigar |
|---------|-----------------|
| divergência entre interpretador e JIT | rode o caso com `--jit-only` e `--no-jit`; a suíte já faz os dois |
| suíte sob emulador falha com `the case file did not finish` e status 126/127 | o runner inicia cada arquivo de caso com `arg[-1]`, que sob qemu é o binário convidado; exporte `LUAJIT_TEST_INTERPRETER="qemu-arm-static -L <sysroot> src/luajit"` (DEBT-026, `test/README.md`) |
| trace não compila | `LUA_PATH=./src/?.lua;; ./src/luajit -jv script.lua` (mostra `NYI: bytecode …`) |
| quer ver o bytecode | `./src/luajit -bl script.lua` ou `-jdump` (módulos em `src/jit/`) |
| suspeita de estouro de memória | build com ASan: receita em [`build.md`](build.md) §5 |
| crash no interpretador | `gdb` não ajuda no código gerado; use ASan, e no CI o job qemu reexecuta com `-d in_asm -D trace.txt` |
| pilha de Lua | `debug.traceback`, `jit.util.traceinfo` (via `require "jit.util"`) |

## 4. Publicar um release (com `.deb`)

Esta seção é o **procedimento inteiro** (DEBT-046): quem a segue daqui não
precisa de ADR, de run antigo nem de memória do autor. Cada passo tem o comando e
o resultado esperado; **se o resultado não bater, pare ali** — o passo seguinte
assume o anterior cumprido. O que o workflow faz por dentro está no fim da seção,
para conferência, não como parte do procedimento.

Nomenclatura (etapa 8 em diante, [`releases/README.md`](releases/README.md)):
tag `v2.1-compat55-<versão>`, notas em `docs/releases/compat55-<versão>.md`,
anexos `luajit-2.1-compat55-<versão>-*` e pacote
`luajit_2.1+compat55-<versão>-1`. `<versão>` é `X.Y.Z` e anda de um em um.

### 4.1 Antes de taguear (na branch de trabalho, árvore limpa)

| # | comando | resultado esperado |
|---|---------|--------------------|
| 1 | `git status --porcelain` | vazio |
| 2 | `make -s compat` | último caso verde e `debt: … open …`; nada de `not ok` |
| 3 | `ls docs/releases/compat55-<versão>.md` | o arquivo existe e a primeira linha é `# LuaJIT 2.1 compat55-<versão>: <grau>` |
| 4 | `./src/luajit tools/docs/readme.lua --write` | `readme: … and the LuaJIT 2.1 compat55-<versão> title` |
| 5 | `git commit -am "notas da release …"` | commit novo com as notas, o `README.md` regerado e `docs/releases/README.md` com a linha da release |
| 6 | `sh tools/packaging/check-deb-versions.sh` | ordem das versões Debian aceita `<versão>` |

A versão do projeto acompanha a etapa (`0.0.13` é a etapa 12, `0.0.14` é a 13), e o grau é
"compatibilidade parcial com Lua 5.5" enquanto a matriz tiver qualquer item
PARTIAL ou ABSENT.

### 4.2 Criar a tag e disparar

```sh
versao=0.0.13
tag="v2.1-compat55-$versao"
commit=$(git rev-parse HEAD)
git tag "$tag" "$commit"
git push origin "$tag"
```

| # | comando | resultado esperado |
|---|---------|--------------------|
| 7 | `git ls-remote --tags origin "refs/tags/$tag"` | `<commit>	refs/tags/$tag`, **antes** de qualquer outra coisa |
| 8 | `gh run list --workflow=release.yml --limit 1 --json databaseId,headBranch,status` | um run novo com `headBranch` igual à tag |

O push da tag é o gatilho; nada mais é digitado para a release existir
(DEBT-041, ADR-042). `gh release create` **não** é usado: o workflow cria a
release com `--verify-tag`, que falha se a tag não existir em vez de inventá-la.

### 4.3 Conferir o que foi publicado

| # | comando | resultado esperado |
|---|---------|--------------------|
| 9 | `gh run view <run> --json status,conclusion` | `completed` / `success` |
| 10 | `gh run view <run> --json jobs --jq '[.jobs[].steps[]\|select(.conclusion!="success")]'` | `[]` — todos os passos verdes, inclusive *Check that the tag is the commit being built*, *Create the release if the tag has none*, *Attest the provenance* e *Verify the published artifacts* |
| 11 | `gh release view "$tag" --json name,tagName,assets` | `name` no formato de três blocos, `tagName` igual à tag, **quatro** anexos Linux (`…-linux-x86_64.tar.gz`, `…-src.tar.gz`, `…_<versão>-1_amd64.deb`, `SHA256SUMS.txt`); na **0.0.32**, os três anexos Windows adicionais também devem estar presentes |
| 12 | `git ls-remote --tags origin "refs/tags/$tag"` | **o mesmo** `<commit>` do passo 7: a tag não se moveu |
| 13 | `make deb TAG="$tag"` e `dpkg-deb -I dist/*.deb \| grep Version` | `Version: 1:2.1+compat55-<versão>-1` (época na versão, **não** no nome do anexo) |
| 14 | `gh release view "$tag" --json body --jq .body \| head -3` | o corpo é o arquivo de notas (primeira linha = título) |

Se o run falhar: `gh run view <run> --json jobs` mostra qual passo caiu, a
anotação dele tem uma linha com o nome do artifact onde está o log inteiro
(`<job>-logs`, DEBT-045), e o caminho de recuperação é
`gh workflow run release.yml --ref <branch> -f tag="$tag"` — release existente ou
não, é o mesmo caminho.

### 4.4 Registrar (depois do run verde)

| # | onde | o que entra |
|---|------|-------------|
| 15 | `docs/releases/README.md` §"Estado da publicação" | linha com os anexos e tamanhos, os ids dos runs e as conferências dos passos 7/12 (a tag não se moveu) |
| 16 | `docs/releases/README.md` (índice) | linha da release com a tag e o **commit** dela |
| 17 | `docs/compat/03-state.md` | a release na tabela de releases publicadas e o "próximo passo" |

### 4.5 Windows x86-64 (a partir da 0.0.32)

A tag `v2.1-compat55-0.0.32` dispara **dois** workflows: `release.yml`, que cria a
release e publica os artefatos Linux, e `windows-release.yml`, que aguarda o run
Linux terminar com sucesso antes de compilar os alvos Windows. Não é necessário
criar a release manualmente nem usar `gh release create --target`.

O workflow Windows executa os 50 casos nos modos `on+off` no MSVC e no
MinGW-w64/UCRT64, empacota os zips, atesta seus hashes e só então publica:

* `luajit-2.1-compat55-0.0.32-windows-msvc-x86_64.zip`;
* `luajit-2.1-compat55-0.0.32-windows-mingw-x86_64.zip`;
* `SHA256SUMS-windows.txt`.

A release final tem **sete anexos** (quatro Linux e três Windows). A verificação
final baixa os três anexos Windows, roda `sha256sum -c SHA256SUMS-windows.txt` e
testa a integridade dos zips. Os uploads não usam `--clobber`: se um anexo já
existir, o run para em vez de substituir bytes publicados. A release `0.0.31` e
seus quatro anexos não são alterados por este procedimento.

### Época Debian (a partir da 0.0.9)

`tools/packaging/make-deb.sh` aplica a época `1:` a partir da `0.0.9`
(`epoch_floor`), então o `control` sai com `Version: 1:2.1+compat55-<versão>-1` e
o anexo continua `luajit_2.1+compat55-<versão>-1_amd64.deb` (a época não entra no
nome do arquivo — `:` é reescrito pelo GitHub em nome de anexo; ADR-030). A ordem
está provada por `sh tools/packaging/check-deb-versions.sh`, que também mostra o
motivo da decisão: `2.1.compat7-1` era **maior** que `2.1+compat55-0.0.8-1` e
passa a ser menor que qualquer versão com época. **A tag precisa existir antes da
compilação do pacote**: a versão vem de `git describe --tags`, e um `make deb`
rodado antes da tag produz a versão anterior.

### O que o workflow faz (conferência, não procedimento)

`.github/workflows/release.yml`, na ordem: confere o commit da tag contra o remoto
(`git ls-remote`, com *peel* para tag anotada), **cria a release se a tag não
tiver uma** (`gh release create --verify-tag --title <três blocos> --notes-file
docs/releases/<versão>.md`), `make`, `make test`, regenera o inventário e falha
se estiver defasado, empacota os dois tarballs, chama
`tools/packaging/make-deb.sh` (ou o *fallback* inline para tags antigas), escreve
`SHA256SUMS.txt`, emite a atestação de proveniência, anexa (`gh release upload`,
sem `--clobber`: nome já publicado falha o run), **baixa o que publicou**, roda
`sha256sum -c`, recompila o tarball de fonte, instala o `.deb` e roda a suíte com
o binário instalado. Cada passo publica a própria anotação; quando um falha, o
log inteiro está no artifact `release-verify-logs` (DEBT-045).

### Armadilhas conhecidas

* **A release precisa existir antes do upload** — resolvido na 0.0.11
  (DEBT-041): o workflow cria a release quando a tag não tem uma. Se a tag foi
  empurrada e o run falhou, `gh workflow run release.yml --ref <branch> -f
  tag=<tag>` repete; release existente ou não, o caminho é o mesmo.
* **`gh release create --target <branch>` cria a tag no head da branch**, não no
  SHA tagueado localmente (`compat-6b` ficou em `99ee53e` em vez de `06af530`,
  MIK-83). O workflow agora usa `--verify-tag`, que **falha** se a tag não
  existir em vez de criá-la, e confere `git ls-remote` contra o commit
  construído antes de construir qualquer coisa. Continue criando a tag com
  `git tag` + `git push origin <tag>`; `--target` está fora do procedimento.
* **As notas não podem ter marcador no commit que a tag aponta.** O corpo da
  release nasce do `docs/releases/<versão>.md` **do commit tagueado**; se as
  notas só ficam completas num commit posterior (é o que acontece quando o
  número da própria tag e o commit da release só existem depois), o corpo
  publicado fica com o marcador. As notas dizem **o que** será medido e o
  commit seguinte mede — e a correção do corpo publicado é
  `gh release edit <tag> --notes-file docs/releases/<versão>.md`, com a tag e
  os anexos intocados (foi o que a `0.0.24` fez, medida por
  `gh release view <tag> --json body`).
* Workflow novo (`gh workflow run`) só existe no remoto depois de estar na
  branch padrão.
* O log de job do Actions não é legível neste ambiente (o `gh` busca o log em
  `productionresultssa*.blob.core.windows.net`, fora da allowlist), e o `.zip` de
  um artifact sai pelo mesmo host. O que se lê daqui é a **anotação** — uma
  linha, com o nome do artifact onde está o log inteiro (DEBT-045) — e o resumo
  do run; o log completo fica no artifact `<job>-logs` daquele run, que é a
  única cópia depois que o runner é descartado (`$RUNNER_TEMP` some com ele).

## 5. Recuperação de falhas conhecidas

| falha | causa | o que fazer |
|-------|-------|-------------|
| `make` falha no `buildvm` com `pointer size mismatch in cross-build` | alvo de 32 bits com host de 64 | `HOST_CC="i686-linux-gnu-gcc -static"` (ver `build.md` §4) |
| `unknown statement '||vk'` no DynASM | linha do `.dasc` com *swallow* a mais (`|  ||…`) | uma linha por arquivo; foi o MIK-82 |
| `gcc-multilib` conflita com `gcc-arm-linux-gnueabihf` | pacotes mutuamente exclusivos | use `gcc-i686-linux-gnu` para o host de 32 bits |
| suíte vermelha no CI só no ppc com `Illegal instruction` | emulador `qemu-ppc-static` não decodifica `0xfc17048e` (código do sysroot, com e sem JIT) | job não bloqueante, traço `-d in_asm` anexado; pendência aberta (`compat/05-pending.md`) |
| `lj_err.c:502: #error "Broken build system"` | build com flags de sanitizador sem `-DLUAJIT_UNWIND_EXTERNAL` | force a flag e mantenha `-Wl,-E` (receita em `build.md` §5) |
| inventário defasado no release | `make inventory` não rodado | `make inventory` e commitar; o workflow recusa publicar |
| `.deb` com `.so` ausente | build estático (`BUILDMODE=static`) | `make deb` usa o que `make install` produz; confira `BUILDMODE` |
| suíte passa com `LUAJIT_DISABLE_*` e **0 pulos** | a árvore já estava construída sem a flag; `make` não vê mudança de flag e reusa os objetos | `make clean` antes de trocar de flag (nada de `TARGET_CFLAGS` sozinho: quebra o build) — ver `build.md` §3.1 e ADR-026 |
| suíte falha com `LUAJIT_DISABLE_*` | um caso novo toca a superfície desligada sem `H.needs`, ou o build ficou misturado | veja o caso que falhou e o número de pulos documentado (44/32/34) em `build.md` §3.1 |
| `make deb` sem tag | `git describe` falha em clone sem tags | `make deb TAG=compat-XX` (DEBT-049) |

## 6. Manutenção

* **Ciclo de etapa**: implementar → `make compat` → atualizar
  `compat/03-state.md` + catálogo + (se houver desvio) ADR → commit → release.
  O procedimento detalhado está em [`semantics.md`](semantics.md) §7.
* **O que o CI já cobra de você**: o push roda `make compat` em x86-64 e falha
  se `matrix.md`/`baseline.txt` não baterem com o código (ADR-025); um push que
  mude comportamento sem regerar a matriz não passa.
* **Ao tocar a VM**: medir com `make bench` e registrar em
  `compat/03-state.md`; rodar um build com GC64 (`build.md` §3) quando a
  mudança tocar frame ou pilha.
* **Ao tocar o gravador**: lembrar que `BC_TBC`/`BC_UCLO`/`BC_FNEW` abortam o
  traço (DEBT-002) e que as guardas de `math.random` são obrigatórias
  (ADR-014).
* **Ao tocar `lj_obj.h`**: ABI interna e `BCDUMP_F_FR2`; ver
  [`interfaces.md`](interfaces.md) §2 e §3.5.
* **Dívida técnica**: a lista viva com evidência, prioridade e condição de
  encerramento é [`audit/technical-debt.md`](audit/technical-debt.md). A fila
  curta da próxima etapa é [`compat/05-pending.md`](compat/05-pending.md).

## 7. Verificação de clone limpo (o teste da própria documentação)

```sh
git clone <repo> /tmp/check && cd /tmp/check
make -j"$(nproc)" && make test && make inventory && make docscheck && git diff --stat   # vazio
```

`make docscheck` compara o front page (`README.md`) com a matriz e com o título
da release mais recente; ele faz parte do `make compat` desde a etapa 8, então
um clone limpo que não reproduza a árvore falha aqui também.

Os mesmos comandos, na mesma ordem, rodam no job `clean-clone` de
`.github/workflows/ci.yml` a cada push: se algum passo exigir informação que não
está em `docs/`, o check falha. A verificação manual continua valendo para quem
está mexendo na documentação — a etapa 6c registrou a primeira em
[`audit/6c-report.md`](audit/6c-report.md) e a 6d automatizou.

## 8. Branches

Três blocos, no mesmo padrão dos nomes de release e de arquivo — base do LuaJIT,
alvo de compatibilidade (ADR-031):

| branch | papel | regra |
|--------|-------|-------|
| `v2.1` | base herdada do LuaJIT 2.1 | **intocada**: sem commit, sem merge, sem reescrita. É o termo de comparação do fork |
| `v2.1-compat55` | referência pública do projeto | mesmo commit da área de trabalho, atualizada a cada etapa ou correção **publicada**; deve ser a branch padrão do repositório |
| `arena/021ad84a-luajit` | área de trabalho da sessão | onde os commits nascem; o nome é fixo porque a plataforma amarra a escrita a ele |

Conferir as três de uma vez:

```sh
git ls-remote --heads origin                  # v2.1, v2.1-compat55, arena/...
git rev-parse origin/v2.1                     # b82d612 (base, para sempre)
git ls-remote --heads origin v2.1-compat55    # == arena/021ad84a-luajit
```

Atualizar a referência pública ao fechar uma etapa ou correção publicada:

```sh
git push origin HEAD:v2.1-compat55            # fast-forward, mesmo commit
```

Bases e alvos futuros seguem o padrão: `v2.2-compat55` (base 2.2 do LuaJIT, alvo
5.5), `v2.1-compat56` (mesma base, alvo 5.6).

**Pendência do dono, fora do escopo do agente:** trocar a branch padrão do
repositório para `v2.1-compat55`, nas configurações do GitHub. Enquanto a padrão
for outra, a página inicial mostra o `README` (sem extensão) do upstream em vez
do `README.md` deste fork.
