# Documentação do fork

Este diretório é a memória do projeto. Ele existe para que **outra pessoa ou
outro agente** continue o trabalho sem precisar de histórico de conversa, e para
que cada afirmação sobre o estado do código possa ser conferida em arquivo,
linha, commit, issue ou teste.

Repositório: fork de `LuaJIT/LuaJIT` (branch `v2.1`, base **`b82d612`**,
"Reset buf->L after __tostring metamethod call"), que acrescenta a camada de
compatibilidade Lua 5.2 → 5.5 descrita em [`compat/`](compat/README.md).
Branch de trabalho: `arena/021ad84a-luajit`.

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
| ver **onde as diretrizes de estilo já foram aplicadas** | [`compat/06-style.md`](compat/06-style.md) |
| ver o **plano por etapas** e o inventário de conformidade | [`compat/02-plan.md`](compat/02-plan.md), [`compat/01-inventory.md`](compat/01-inventory.md) |
| ver a **matriz gerada** item por item | [`compat/matrix.md`](compat/matrix.md) |
| ver as **notas de release publicadas** | [`releases/README.md`](releases/README.md) |

## Estado em uma linha

Etapas **0 a 6d entregues** (`compat-6d` publicada), **etapa 7** (linguagem 5.5)
foi **fechada na `compat-7`** (`global`, `table.create` e a flag
`LUAJIT_ENABLE_LUA55COMPAT` com o `for` somente leitura, desligada por padrão).
Suíte: **252 casos, 504 execuções** (JIT ligado + desligado).
Matriz: **87 verificações — 54 OK, 8 PARTIAL, 25 ABSENT**. Há um defeito
conhecido crítico aberto (**DEBT-053**, `<close>` em laço quente com o JIT
ligado), anterior a esta etapa. Arquiteturas: x86-64,
arm64 e arm rodam a suíte a cada push; ppc constrói mas não executa (bloqueio do
emulador, estado publicado no resumo do run); x86/mips/mips64 sem execução (ver
[`audit/technical-debt.md`](audit/technical-debt.md), DEBT-037).

## Verificar tudo em um comando

```sh
make compat      # make test (504 execuções) + make inventory (matriz)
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
