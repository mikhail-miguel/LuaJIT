# LuaJIT 2.1-compat.6d — formato de bytecode versionado e gate de CI (etapas 0 a 6d)

Sétima release deste fork. Muda **uma coisa no formato** e nada na linguagem: o
campo de versão do dump de bytecode passou a ser privado (`0x80`), e o projeto
ganhou o gate de CI que a auditoria de 6c pediu.

Cobre as etapas **0 a 6d** do plano de compatibilidade.

Binário: `luajit-2.1-compat-6d-linux-x86_64.tar.gz` (Linux x86-64, com `luajit`,
`libluajit.a`, cabeçalhos, `README` e estas notas).
Código-fonte: `luajit-2.1-compat-6d-src.tar.gz` (árvore da tag).
Pacote Debian: `luajit_2.1.compat6d-1_amd64.deb` — instala em `/usr/bin/luajit`
com bibliotecas, cabeçalhos, módulos `jit/*.lua`, man page e `pkg-config`.

> **Artefatos.** Publicados e verificados pela ação
> [`.github/workflows/release.yml`](../../.github/workflows/release.yml), que
> constrói a tag, roda a suíte, empacota os tarballs e o `.deb`, anexa e então
> baixa o que publicou, roda `sha256sum -c SHA256SUMS.txt`, recompila o tarball
> de código-fonte e instala o `.deb` para rodar a suíte com o binário instalado.
>
> ```sh
> gh release download compat-6d
> sha256sum -c SHA256SUMS.txt
> sudo dpkg -i luajit_2.1.compat6d-1_amd64.deb
> luajit -v
> ```

## Atenção: bytecode de builds anteriores deixa de carregar

Esta é a mudança que se nota. `BCDUMP_VERSION` passou de `2` para `0x80`, então
`load` de um `.luac` — ou de uma string de `string.dump` — gerado por qualquer
build anterior, **inclusive o LuaJIT 2.1 puro**, é recusado:

```
cannot load incompatible bytecode
```

Antes era pior: o dump era aceito e executado com a numeração de opcodes errada,
porque a etapa 4 inseriu `IDIVVN/IDIVNV/IDIVVV` no meio do `BCDEF` e não subiu a
versão. O resultado era um **segmentation fault** (DEBT-001, o único item
crítico do catálogo de auditoria).

Recusa é a alternativa segura, e o `src/lj_bcdump.h` sempre disse isso: "se você
fizer qualquer modificação privada no bytecode ou no formato do dump, **deve**
definir `BCDUMP_VERSION` para `0x80` ou mais" (ADR-024). A decisão e o
procedimento do próximo bump estão em
[`../compat/04-decisions.md`](../compat/04-decisions.md).

## O que a etapa entregou

1. **DEBT-001** — `BCDUMP_VERSION = 0x80` e cinco casos em
   `test/cases/regression/08_bcdump.lua`: dois dumps reais de antes do bump
   (fork `e50b019` e upstream `b82d612`) embutidos em hex, ambos recusados; um
   dump atual com o byte de versão forçado de volta a `2`, também recusado; ida
   e volta de dump novo e de dump *stripped*. Sem a correção, três dos cinco
   casos falham.
2. **DEBT-039 e DEBT-044** — `.github/workflows/ci.yml`: a cada push, build,
   `make compat` e comparação da matriz com a versão commitada, em x86-64.
3. **DEBT-040** — o ppc continua não bloqueante, mas o estado dele vai para o
   resumo do run, com `::warning::` e os logs como artifact. **Continua pendente
   e não resolvido**: o guest morre dentro do emulador (`exit 132`,
   `fold_kfold_fpcall1`) antes do interpretador começar.
4. **DEBT-048** — job `clean-clone`: clona o commit e roda os três comandos de
   [`../operations.md`](../operations.md) §7, falhando se a árvore não ficar
   limpa.

## Testes executados

| verificação | resultado |
|-------------|-----------|
| `make test` x86-64 (JIT ligado **e** desligado) | **444/444 verdes** (222 casos; eram 217) |
| matriz de conformidade | **87 verificações: 52 OK, 6 partial, 29 absent** — inalterada |
| build com GC64 | **444/444** |
| build com ASan | **444/444**, sem relatório |
| suíte em **arm64 nativo** (`ubuntu-24.04-arm`) | **444/444 verdes** |
| suíte em **arm 32 bits** sob `qemu-arm-static` | **444/444 verdes** |
| suíte em **ppc** sob `qemu-ppc-static` | **não executa**: o emulador aborta antes do `luajit`; job não bloqueante, estado publicado no resumo (DEBT-037) |
| gate de CI por push | run `52266573883`: `x86-64` e `clean-clone` verdes |
| clone limpo seguindo só a documentação | build, 444/444 e inventário sem diferença |

## O que continua aberto

42 débitos no catálogo ([`../audit/technical-debt.md`](../audit/technical-debt.md)),
8 fechados. Os mais visíveis para quem usa:

* `ipairs` não honra `__index` (DEBT-005) e `//` não existe para cdata
  (DEBT-003) — as duas lacunas de 5.3 que já custaram uma tentativa;
* `local _ENV = {...}` compila, roda e não isola nada (DEBT-032);
* função com `<close>` não é gravada pelo JIT (DEBT-002);
* `x86`, `ppc` e `mips/mips64` nunca executaram a suíte (DEBT-036/037);
* as três flags `LUAJIT_DISABLE_*` compilam e quebram a suíte (DEBT-024).

A fila recomendada está em [`../compat/05-pending.md`](../compat/05-pending.md);
o relatório da etapa, com evidência de cada item, em
[`../audit/6d-report.md`](../audit/6d-report.md).

## Reproduzir

```sh
make -j"$(nproc)" && make test        # 444 testes, JIT ligado e desligado
make inventory                        # 87 verificações
./src/luajit test/run.lua --filter=bcdump
```

## Instalar

```sh
sudo dpkg -i luajit_2.1.compat6d-1_amd64.deb
luajit -v
```

O `.deb` conflita e substitui o pacote `luajit` da distribuição, e provê
`luajit` e `libluajit-5.1-2`.

## Nota pós-publicação

Os dois itens que esta etapa deixou de fora por dependerem de decisão —
`DEBT-024` (as flags `LUAJIT_DISABLE_*` versus a suíte) e `DEBT-025` (`make
asan`) — fecharam depois da publicação, no commit `185313f`, com a decisão em
ADR-026: as flags ficam e a suíte passa a declarar o que o build desligou
(225 casos / 450 execuções; job `flags` com 38/32/32 pulos e job `asan`).

Isso **não muda** o binário desta release: bytecode, ABI e superfície de
biblioteca são os de `ccf4cac`. Quem usa a release continua na mesma; quem
compila do branch passa a ter suíte verde também nas três variantes de flag e sob
AddressSanitizer. As duas entradas entram nas notas da próxima release.
