# LuaJIT 2.1-compat.6b — arquiteturas arm, arm64 e ppc (etapas 0 a 6b)

Sexta release deste fork. **Não muda a linguagem**: existe para pagar a dívida
que as etapas 4, 5 e 6 acumularam em três arquiteturas, cujo `lj_vm.S` deixou de
ser gerado e cujos handlers nunca foram compilados nem executados.

Cobre as etapas **0 a 6b** do plano de compatibilidade.

Binário: `luajit-2.1-compat-6b-linux-x86_64.tar.gz` (Linux x86-64, com `luajit`,
`libluajit.a`, cabeçalhos, `README` e estas notas).
Código-fonte: `luajit-2.1-compat-6b-src.tar.gz` (árvore da tag).
Pacote Debian: `luajit_2.1.compat6b-1_amd64.deb` — instala em `/usr/bin/luajit`
com bibliotecas, cabeçalhos, módulos `jit/*.lua`, man page e `pkg-config`.

> **Artefatos.** Publicados e verificados pela ação
> [`.github/workflows/release.yml`](../../.github/workflows/release.yml), que
> constrói a tag, roda a suíte, empacota os tarballs e o `.deb`, anexa e então
> baixa o que publicou, roda `sha256sum -c SHA256SUMS.txt`, recompila o
> tarball de código-fonte e instala o `.deb` para rodar a suíte com o binário
> instalado.
>
> ```sh
> gh release download compat-6b
> sha256sum -c SHA256SUMS.txt
> sudo dpkg -i luajit_2.1.compat6b-1_amd64.deb
> luajit -v
> ```

## O que estava quebrado

`arm`, `arm64` e `ppc` não geravam assembly desde a etapa 4: a linha
`|  ||vk = ((int)op - BC_ADDVN) / (BC_ADDNV-BC_ADDVN);` das três `.dasc` levava
dois *swallows* antes do `||`, então o DynASM tratava `||vk = …` como instrução e
abortava com `unknown statement`. Como nada compilava essas arquiteturas, os
handlers escritos nas etapas 4, 5 e 6 nunca foram nem montados.

## O que a validação nas três arquiteturas encontrou

1. **`lj_ffrecord.c` sem `#include <math.h>`** — em ppc, arm64 e mips soft-float
   o `lj_vm.h` mapeia `lj_vm_floor` para a `floor` da libc; o protótipo só era
   necessário fora do x86, onde existe o ajudante em assembly.
2. **`BC_IDIV` do `arm64` e do `ppc` saltava para o metamétodo sem decodificar
   os operandos** — todo `//` morria com endereço inválido (achado pela suíte no
   arm64 nativo).
3. **`BC_TBC` das três arquiteturas não gravava `BASE` em `L->base`** antes de
   `lj_state_tbcopen()`, que levanta erro e reconstrói `L->top` a partir dele.
4. **`math.type`, `math.tointeger`, `math.ult` e `%q` decidiam por `tvisnum()`**,
   falso para o subtipo inteiro de 32 bits que `arm`, `arm64` e `ppc` usam
   (`LJ_DUALNUM`): `math.type(3)` respondia `nil`, `math.ult(1, 2)` recusava os
   próprios argumentos e `string.format("%q", 3)` saía entre aspas. Decisão em
   [ADR-021](../compat/04-decisions.md).
5. **`utf8.char` estreitava o argumento antes de checar a faixa** — em 32 bits,
   `utf8.char(0x80000000)` virava `0` e era aceito.
6. **`string.pack("<s4", s)` calculava o limite com `(size_t)1 << 32`**,
   deslocamento indefinido com `size_t` de 32 bits, que rejeitava qualquer string
   de tamanho prefixado.
7. **Três suposições de 64 bits nos testes** (`size_t`, um filho que não inicia).

## Testes executados

| verificação | resultado |
|-------------|-----------|
| `make test` x86-64 (JIT ligado **e** desligado) | **434/434 verdes** (eram 432: dois testes a mais por plataforma) |
| suíte em **arm64 nativo** (`ubuntu-24.04-arm`) | **434/434 verdes** |
| suíte em **arm 32 bits** sob `qemu-arm-static` | **434/434 verdes** |
| suíte em **ppc 32 bits** sob `qemu-ppc-static` | **bloqueada pelo emulador** (ver pendências) |
| `lj_vm.S` gerado nas seis arquiteturas | OK, cada uma com os **108** `lj_BC_*` do `BCDEF` |
| ligação completa (asm + C) em `arm64`, `arm` e `ppc` | OK (binários de 6,3 MB, 4,3 MB e 4,9 MB, compilador cruzado `zig cc`) |
| `make inventory` | 91 checks: **55 OK, 7 PARTIAL, 29 ABSENT** (sem mudança) |
| `make bench` | não se aplica: nenhuma mudança de caminho quente no x86-64 |

## Pendências conhecidas

* **ppc: a suíte não executa sob o emulador.** O binário é construído e o job de
  CI isola o emulador com um programa C do sysroot, mas a suíte aborta com
  `Illegal instruction` na instrução `0xfc17048e`, dentro de uma função do
  próprio sysroot, com e sem JIT. Falta hardware ppc ou um emulador que
  decodifique essa instrução. O traço fica anexado ao job `qemu (ppc)`.
* `arm`, `arm64` e `ppc` seguem sem o fast path do `UCLO` (chamada C sempre) e
  sem medição de desempenho.
* Os desvios declarados das etapas anteriores continuam valendo, inclusive
  `yield` dentro de `__close` e o `coroutine.running()` de `coroutine.close`.
* `global` e `for` com controle somente leitura da 5.5 são a etapa 7.

## Como verificar

```sh
make test        # 434 testes, JIT ligado e desligado
make inventory   # regenera docs/compat/matrix.md (91 verificações)
make deb TAG=compat-6b
gh workflow run multiarch.yml    # arm64 nativo, arm e ppc sob qemu
```
