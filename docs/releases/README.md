# Releases

Cada etapa do plano ([`../compat/02-plan.md`](../compat/02-plan.md)) que termina
**concluída e validada** vira uma release no GitHub, com binário, código-fonte e
notas. Este diretório é o índice versionado dessas releases: as mesmas notas
que vão para o GitHub ficam aqui, para o estado ficar auditável sem depender da
interface do GitHub.

Regra (ADR-015): a release só sai depois de

1. `make test` verde com JIT **ligado e desligado**;
2. `make inventory` regerado e commitado;
3. `make bench` sem regressão fora do ruído quando a etapa toca a VM;
4. documentação (`01` a `06`) atualizada no mesmo commit;
5. pendências e desvios declarados nas notas.

| release | etapa | tag | commit | notas |
|---------|-------|-----|--------|-------|
| `2.1-compat.3b` | 0 a 3b | `compat-3b` | `12f670f` | [`compat-3b.md`](compat-3b.md) |
| `2.1-compat.4` | 0 a 4 | `compat-4` | `3cf3697` | [`compat-4.md`](compat-4.md) |
| `2.1-compat.5` | 0 a 5 | `compat-5` | `e87740f` | [`compat-5.md`](compat-5.md) |
| `2.1-compat.6` | 0 a 6 | `compat-6` | `c8c166c` | [`compat-6.md`](compat-6.md) |
| `2.1-compat.6b` | 0 a 6b | `compat-6b` | `99ee53e` | [`compat-6b.md`](compat-6b.md) |
| `2.1-compat.6d` | 0 a 6d | `compat-6d` | `ccf4cac` | [`compat-6d.md`](compat-6d.md) |
| `2.1-compat.7` | 0 a 7 | `compat-7` | `df0ea15` | [`compat-7.md`](compat-7.md) |


> **Etapa 6c não tem release.** É auditoria de débitos e documentação de
> continuidade: não muda comportamento, então não gera tag nem artefatos. O
> registro dela está em [`../audit/6c-report.md`](../audit/6c-report.md).
>
> **A 6d tem**, porque muda formato de bytecode (`BCDUMP_VERSION`): ver
> [`compat-6d.md`](compat-6d.md).

## Estado da publicação

| release | anexos | verificação |
|---------|--------|-------------|
| `compat-3b` | `…-linux-x86_64.tar.gz`, `…-src.tar.gz`, `luajit_2.1.compat3b-1_amd64.deb`, `SHA256SUMS.txt` | run `52192033997` — verde |
| `compat-4` | `…-linux-x86_64.tar.gz`, `…-src.tar.gz`, `luajit_2.1.compat4-1_amd64.deb`, `SHA256SUMS.txt` | run `52192169793` — verde |
| `compat-5` | `…-linux-x86_64.tar.gz`, `…-src.tar.gz`, `luajit_2.1.compat5-1_amd64.deb`, `SHA256SUMS.txt` | run `52192991287` — verde (publicada já com `.deb` e verificação) |
| `compat-6` | `…-linux-x86_64.tar.gz`, `…-src.tar.gz`, `luajit_2.1.compat6-1_amd64.deb`, `SHA256SUMS.txt` | run `52198040994` — verde (anexos e verificação pela ação; a release precisou existir antes, criada com `gh release create`) |
| `compat-6b` | `…-linux-x86_64.tar.gz`, `…-src.tar.gz`, `luajit_2.1.compat6b-1_amd64.deb`, `SHA256SUMS.txt` | run `52259763765` — verde, disparado pelo push da própria tag (anexos, `sha256sum -c`, tarball de fonte recompilado e `.deb` instalado rodando a suíte) |
| `compat-6d` | `luajit-2.1-compat-6d-linux-x86_64.tar.gz`, `luajit-2.1-compat-6d-src.tar.gz`, `luajit_2.1.compat6d-1_amd64.deb`, `SHA256SUMS.txt` | run `52267439432` — verde. Tag criada no commit exato (`ccf4cac`) pela própria `gh release create --target <sha>`, a release antes do push da tag (ADR/DEBT-041): o workflow achou a release existente e anexou; verificação baixou os quatro anexos, `sha256sum -c` ok, fonte recompilada com a suíte e `.deb` instalado rodando a suíte |
| `compat-7` | `luajit-2.1-compat-7-linux-x86_64.tar.gz` (710 926 B), `luajit-2.1-compat-7-src.tar.gz` (1 334 733 B), `luajit_2.1.compat7-1_amd64.deb` (425 276 B), `SHA256SUMS.txt` (306 B) | run `52300686493` — verde. Tag criada **localmente** em `df0ea15` e empurrada antes da release (`git tag compat-7 df0ea15 && git push origin compat-7`), então `gh release create` pelo DEBT-041: `git ls-remote --tags` confirma `refs/tags/compat-7 = df0ea15`. Os quatro anexos foram baixados de volta, `sha256sum -c` ok, a fonte foi recompilada e a suíte rodada com o `.deb` instalado, tudo **dentro do workflow** (o `gh release download` não funciona neste ambiente — `EOF`, mesma limitação do `gh run download`, então a verificação local dos anexos não foi feita aqui e está declarada como tal) |

As releases `compat-3b` e `compat-4` ficaram **sem anexos** por algumas horas depois de
publicadas.
Causa, correção e prova:

### Causa (duas falhas encadeadas)

1. **O job morria antes de empacotar.** O passo "Regenerate the inventory and
   fail if it is stale" comparava `docs/compat/matrix.md` recém-gerado com o
   commitado. O gerador escrevia a linha `Binary: LuaJIT 2.1.<carimbo>`, e o
   carimbo vem do horário do commit; na máquina do CI a linha sempre saía
   diferente da commitada. Como o passo de anexar vem depois, nada era enviado
   e o erro visível era só "Process completed with exit code 1".
2. **O passo de empacotamento copiava `README.md`**, que não existe neste
   repositório (o upstream publica `README`, sem extensão). Depois de corrigir
   (1) o job passou a falhar um passo adiante, no `cp`.

Os anexos do ambiente de publicação também falhavam por outro motivo,
independente: `gh release upload` fala com `uploads.github.com`, fora da
allowlist de rede do sandbox (`SSL_ERROR_SYSCALL`, reportado pelo `gh` como
`EOF`).

### Correção

* `test/tools/inventory.lua` não escreve mais o carimbo de build, então a
  matriz regerada é idêntica byte a byte em qualquer máquina;
* o workflow compara o diff ignorando a linha `Binary:`, para republicar tags
  antigas cujo gerador ainda emite o carimbo;
* o empacotamento copia `README` e, quando existe, as notas da release
  (`RELEASE.md`);
* `DESTDIR` passou a ser absoluto (as regras de instalação fazem `cd src`
  antes de escrever, então um caminho relativo caía em `src/dist/`);
* a publicação deixou de depender do sandbox: quem constrói, anexa e confere é
  a ação `release.yml`, disparada com `gh workflow run release.yml --ref
  arena/021ad84a-luajit -f tag=<tag>`.

### Prova

Depois de anexar, a própria ação **verifica o que ficou publicado** — não o que
está em `dist/`:

1. baixa os quatro anexos da release;
2. roda `sha256sum -c SHA256SUMS.txt`;
3. extrai o tarball de código-fonte publicado, compila e roda `make test`;
4. instala o `.deb` com `sudo dpkg -i`, confere `luajit -v`, a superfície da
   5.2 e roda a suíte completa da tag com o **binário instalado**.

Cada uma dessas checagens publica a própria anotação
(`::error title=verify: …`), porque o log do job também não é acessível do
ambiente que publica.

```sh
gh run view 52192169793          # compat-4, todas as etapas verdes
gh api repos/mikhail-miguel/LuaJIT/releases/tags/compat-4 \
  --jq '.assets[] | "\(.name)  \(.digest)"'
```

### Pacote Debian

Toda release passa a levar um `.deb` (ADR-018). O pacote é gerado por
[`tools/packaging/make-deb.sh`](../../tools/packaging/make-deb.sh) ou por
`make deb TAG=compat-N`, instala em `/usr` (binário, bibliotecas, cabeçalhos,
`jit/*.lua`, man page e `pkg-config`), e traz as notas da release como
`/usr/share/doc/luajit/changelog.gz`. O script só termina com sucesso depois de
extrair o pacote e executar o binário extraído; o workflow repete a prova com
`dpkg -i` de verdade.

### Checksums

Ficam **apenas** no `SHA256SUMS.txt` anexado. O tarball de binário e o `.deb`
são reempacotados a cada execução (mtimes, ordem do `ar`), então números fixos
nas notas envelhecem — foi o que aconteceu com a `compat-3b`, cujas notas
traziam checksums de tarballs construídos localmente que nunca chegaram a ser
anexados. O tarball de código-fonte é o único reprodutível (`git archive`), e
seu digest vem se mantendo idêntico entre execuções e máquinas.
