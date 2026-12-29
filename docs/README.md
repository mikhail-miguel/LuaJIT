# Documentação do fork

Este diretório é a memória do projeto. Ele existe para que **outra pessoa ou
outro agente** continue o trabalho sem precisar de histórico de conversa, e para
que cada afirmação sobre o estado do código possa ser conferida em arquivo,
linha, commit, issue ou teste.

Repositório: fork de `LuaJIT/LuaJIT` (branch `v2.1`, base **`b82d612`**,
"Reset buf->L after __tostring metamethod call"), que acrescenta a camada de
compatibilidade Lua 5.2 → 5.5 descrita em [`compat/`](compat/README.md).

**A página inicial do projeto é [`../README.md`](../README.md)** — o que o
trabalho é, o que não é, a matriz vigente com os números reconciliados por parse
e como compilar e testar. Este arquivo aqui é o índice da documentação.

Branches, em três blocos (ADR-031, e o procedimento em
[`operations.md`](operations.md#8-branches)): `v2.1` é a base herdada e **não é
tocada**; `v2.1-compat55` é a **referência pública** (mesmo commit da área de
trabalho, atualizada a cada etapa ou correção publicada); `arena/021ad84a-luajit`
é a área de trabalho da sessão.

## Por onde começar

| se você quer… | leia |
|---------------|------|
| saber **o que o projeto é** e como o código está organizado | [`architecture.md`](architecture.md) |
| saber **o que o código promete** (semântica e compatibilidade entre versões) | [`semantics.md`](semantics.md) |
| saber **quais contratos não podem quebrar** (APIs, ABI, bytecode, invariantes) | [`interfaces.md`](interfaces.md) |
| **compilar** para cada arquitetura, cross-build, flags | [`build.md`](build.md) |
| **rodar, testar, depurar, publicar** release com `.deb`, e o que fazer quando algo quebra | [`operations.md`](operations.md) |
| ver **o que falta**, com evidência e prioridade | [`audit/technical-debt.md`](audit/technical-debt.md) |
| ver **como a auditoria foi feita** (contagens, top 10, o que não deu para verificar) e **qual issue trata cada débito** | [`audit/6c-report.md`](audit/6c-report.md), [`audit/6d-report.md`](audit/6d-report.md) |
| ver **o estado por etapa** (o que foi entregue, com números) | [`compat/03-state.md`](compat/03-state.md) |
| ver **por que** uma decisão foi tomada | [`compat/04-decisions.md`](compat/04-decisions.md) |
| ver **o que fazer a seguir** (fila curta) | [`compat/05-pending.md`](compat/05-pending.md) |
| decidir **o que trazer de outros forks** (inventário e fila de incorporação) | [`inventory/forks.md`](inventory/forks.md) |
| ver **onde as diretrizes de estilo já foram aplicadas** | [`compat/06-style.md`](compat/06-style.md) |
| ver o **plano por etapas** e o inventário de conformidade | [`compat/02-plan.md`](compat/02-plan.md), [`compat/01-inventory.md`](compat/01-inventory.md) |
| ver a **matriz gerada** item por item | [`compat/matrix.md`](compat/matrix.md) |
| ver as **notas de release publicadas** | [`releases/README.md`](releases/README.md) |
| voltar para a **página inicial** (o que o projeto é e não é) | [`../README.md`](../README.md) |

## Estado em uma linha

Etapas **0 a 8 entregues** (`compat-7` e `v2.1-compat55-0.0.8` publicadas), a
**etapa 9** fechou por prova a dívida que já estava resolvida, a **etapa 10** —
a primeira que acrescenta funcionalidade de compatibilidade — está **fechada**
(`//` entre cdata, `table.unpack` honrando `__index`, `debug.getlocal` com
índice negativo, cadeia de `__call` de 15 níveis e `ipairs` honrando `__index`),
a **etapa 13** incorporou os três primeiros itens da fila do inventário de
forks (o defeito do sinal do zero em `math.floor`/`math.ceil`, DEBT-054;
`lua_resetthread`; o limite de upvalues 120), a **etapa 14** trouxe
`table.clone()`, a **etapa 15** trouxe `table.nkeys()` e `table.isempty()`, a
**etapa 16** trouxe `table.isarray()` e as etapas 17 a 22 fecharam o resto da
fila do inventário de forks: `-bl` com constantes e `-bL`, `jit.prngstate`,
`lua_hashstring`/`lua_hash`, `thread.exdata`/`thread.exdata2` e a extensão de
gdb `src/luajit-gdb.py`. A **etapa 23** abriu a triagem das issues abertas do
upstream em paralelo, com quatro correções provadas e quatro defeitos herdados
registrados. A **etapa 24** fechou o item 12a da fila: o porte de **RISC-V 64**,
importado de `plctlab/LuaJIT` com autoria preservada e com suíte e ABI do FFI no
gate (ADR-054), e do **s390x**, o único alvo **big-endian**, importado do
`openresty/luajit2` com a metade L→C da ABI no gate e os callbacks do FFI
declarados ausentes (ADR-055). A **etapa 31** fechou o item 12c: o porte de
**LoongArch64**, importado do pull request upstream #875 (só os 20 commits do
porte, ADR-060), com construção cruzada provada, a VM do alvo montada no host
pelo novo `make la64vm` e entrada própria na matriz — e com um defeito do
parser achado no caminho e corrigido na mesma etapa (DEBT-068, `make vstackro`).
Suíte: **413 casos, 826 execuções** (JIT ligado + desligado).
Matriz: **89 verificações — 61 OK, 6 PARTIAL, 22 ABSENT** e **nenhum item
crítico aberto**.
Arquiteturas: x86-64,
arm64, arm, **RISC-V 64** e **s390x** rodam a suíte a cada push — os dois últimos
sob `qemu`, com o `make ffiabi` no gate — e o **LoongArch64**, que tem job
próprio na matriz (em `debian:trixie`, a única entrada que precisa dela)
([`compat/09-riscv64-port.md`](compat/09-riscv64-port.md),
[`compat/10-s390x-port.md`](compat/10-s390x-port.md)); ppc constrói mas não
executa (bloqueio do emulador, estado publicado no resumo do run);
x86/mips/mips64 sem execução (ver
[`audit/technical-debt.md`](audit/technical-debt.md), DEBT-037).

## Verificar tudo em um comando

```sh
make compat      # test + inventory (matriz) + docscheck (README) + debtcheck (catálogo)
```

O mesmo comando, e a comparação da matriz com a versão commitada, rodam a cada
push em `.github/workflows/ci.yml`, junto com as três variantes `LUAJIT_DISABLE_*`
e o AddressSanitizer (ADR-025, ADR-026); o ppc e o clone limpo também.

Se `docs/compat/matrix.md` ou `baseline.txt` mudarem, a árvore está defasada: o
commit precisa incluir a matriz regenerada (`git diff --stat` deve ficar vazio).
`docs/compat/README.md` explica o que cada arquivo de `compat/` contém e como os
números são medidos.

## O que não está aqui

- **Manual do LuaJIT** (linguagem, FFI, API C): `doc/*.html`, herdado do
  upstream. A seção de compatibilidade em `doc/extensions.html` descreve o que o
  fork acrescenta; onde ela divergir deste diretório, vale este diretório e a
  divergência é um defeito (ver DEBT-050).
- **Histórico de release**: as notas de cada etapa ficam em
  [`releases/`](releases/README.md) e são copiadas para a release do GitHub por
  `tools/packaging/make-deb.sh` e por `.github/workflows/release.yml`.
