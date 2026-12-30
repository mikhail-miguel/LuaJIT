# Etapa 6d — a fila recomendada pela auditoria

Relatório de entrega. Executa, na ordem pedida, os quatro itens que a etapa 6c
colocou antes da etapa 7, cada um fechado pela condição de encerramento do
catálogo ([`technical-debt.md`](technical-debt.md)). Nada foi antecipado da
etapa 7.

Commits: `69f81a9` (bytecode), `1d67512` (CI x86-64 e matriz), `e71b3d7` (ppc
visível), `3a48f27` (clone limpo). Branch `arena/021ad84a-luajit`.

## 1. DEBT-001 — bytecode de outra geração derrubava o processo

**O que estava errado.** A etapa 4 inseriu `IDIVVN/IDIVNV/IDIVVV` no meio do
`BCDEF` (`src/lj_bc.h`), renumerando todos os opcodes seguintes, e deixou
`BCDUMP_VERSION` em `2`. O carregador compara só esse campo
(`src/lj_bcread.c`, `bcread_header`), então um `string.dump` de qualquer build
anterior passava na checagem e era executado com a numeração errada.

**Correção.** `BCDUMP_VERSION = 0x80` (`src/lj_bcdump.h:47`), com o motivo e a
regra do próximo bump escritos ao lado. A recusa é a mensagem que o carregador
já tinha para o caso: `cannot load incompatible bytecode`.

**Teste.** `test/cases/regression/08_bcdump.lua`, cinco casos:

| caso | o que prova |
|------|-------------|
| dump do fork de `e50b019` recusado | bytecode da geração anterior é recusado, com o nome do chunk na mensagem |
| dump do upstream `b82d612` recusado | o mesmo para o bytecode de antes do fork — é o que derrubava o processo |
| dump atual com a versão forçada de volta a `2` | a garantia não depende dos fixtures embutidos |
| ida e volta de dump novo | mesmos resultados e nome de origem preservado |
| ida e volta de dump *stripped* | mesmos resultados, sem nome de origem |

Os dois fixtures são os dumps reais, gerados pelos binários dos dois commits e
embutidos em hex (154 bytes cada). **Controle negativo**: com a versão de volta
em `2`, três dos cinco casos falham — os dois fixtures carregam como função e o
byte de versão deixa de ser `0x80`. Sem o controle, o teste poderia passar por
motivo errado.

**Evidência do defeito original**, com o dump do upstream carregado pelo binário
de antes da correção:

```
$ ./src/luajit /tmp/6d/load.lua /tmp/6d/old_upstream.hex
Segmentation fault (exit 139)
```

Depois da correção, o mesmo arquivo produz `bcdump_fixture: cannot load
incompatible bytecode`, e o caso da suíte exige exatamente isso.

## 2. DEBT-039 e DEBT-044 — suíte x86-64 e matriz a cada push

`.github/workflows/ci.yml`, job `x86-64`: build, `make compat` (suíte com JIT
ligado e desligado mais `make inventory`) e `git diff --exit-code` em
`docs/compat/matrix.md` e `docs/compat/baseline.txt`. O resumo do run repete as
duas linhas medidas, para o verde dizer o que cobriu.

Antes: x86-64 só rodava dentro de `release.yml`, na tag, e a matriz só era
regerada na release. Um erro específico de x64 passava por todos os commits e
aparecia na publicação; a matriz podia ficar uma etapa inteira defasada.

Verde no run `52266162724` (commit `1d67512`) e em todos os pushes seguintes.
Decisão em ADR-025.

## 3. DEBT-040 — o ppc deixa de mentir, sem deixar de ser pendente

O passo do ppc continua não bloqueante — o guest morre dentro do emulador antes
do interpretador começar — mas agora publica `$GITHUB_STEP_SUMMARY` com o
resultado do passo, as últimas linhas da suíte e a frase "pending and
unresolved", emite `::warning::` quando falha e anexa `suite.out` e `trace.txt`
como artifact. O job `arm64-native` publica a própria linha; o resumo de um run
lê como tabela de arquiteturas.

Run `52266288659`, anotações do job de ppc:

```
warning: ppc: the suite did not finish, the architecture stays pending and unresolved (DEBT-037)
failure: Process completed with exit code 132.
failure: IN: fold_kfold_fpcall1
0x400908e0:  7d28482e  lwzx     r9, r8, r9
```

O run continua verde (o passo é não bloqueante) e o estado do ppc continua
**pendente e não resolvido**: DEBT-037 permanece aberto e a troca do emulador
está em MIK-86. Nenhuma linha deste relatório trata o ppc como resolvido.

## 4. DEBT-048 — clone limpo no CI, seguindo só a documentação

`.github/workflows/ci.yml`, job `clean-clone`: clona o commit em diretório vazio
e roda, sem flag extra, os três comandos de [`../operations.md`](../operations.md)
§7 — `make`, `make test`, `make inventory` — e falha se a árvore não terminar
limpa. O transcrito é escrito **fora** do clone: um log dentro dele sujaria a
árvore e faria o check falhar por conta própria (foi o que aconteceu na primeira
execução local).

Run `52266573883` (commit `3a48f27`): `x86-64` e `clean-clone` verdes.

## 5. Contagens reconciliadas

Contadas por parse mecânico dos documentos, não à mão:

| o que | como | resultado |
|-------|------|-----------|
| casos da suíte | `src/luajit test/run.lua --list \| wc -l` | **222** (eram 217; +5 da 6d) |
| execuções | saída do runner | **444/444** (JIT ligado e desligado) |
| matriz | `make inventory` | **87 verificações — 52 OK, 6 partial, 29 absent** (inalterada) |
| débitos | parse dos títulos do catálogo | **50 itens, 42 abertos, 8 fechados** — fechados na 6c: 021, 023, 047; na 6d: 001, 039, 040, 044, 048 (depois da release: +024, +025 → 40/10; ver apêndice) |

Verificações extras desta etapa: GC64 **444/444**; ASan **444/444** sem
relatório (build conferido com `ldd` mostrando `libasan`, porque a primeira
tentativa copiou os objetos já construídos e não era um build ASan de verdade);
clone limpo local `de7e93a` com build, 444/444 e inventário sem diferença.

## 6. Documentos tocados

* [`technical-debt.md`](technical-debt.md) — cinco itens marcados
  `[resolvido na 6d]`, cada um com bloco de resolução (commit, teste, run), sem
  apagar o registro do defeito; DEBT-037 e DEBT-043 ganharam nota de atualização;
  resumo passa a ter estado (42 abertos, 8 fechados); ordem recomendada reescrita.
* [`../README.md`](../README.md) — estado, contagens e o gate de CI.
* [`../compat/03-state.md`](../compat/03-state.md) — resumo e seção da etapa 6d;
  o "42 débitos" da seção 6c, que era resto de rascunho, virou 50.
* [`../compat/04-decisions.md`](../compat/04-decisions.md) — ADR-024 com a nota
  de implementação e **ADR-025** (gate de CI).
* [`../compat/05-pending.md`](../compat/05-pending.md) — fila reescrita: sobraram
  DEBT-024 e DEBT-025 antes da etapa 7.
* [`../interfaces.md`](../interfaces.md) §3.5 — contrato de `string.dump` deixa
  de estar violado: versão `0x80` e a regra do próximo bump.
* [`../build.md`](../build.md) — workflow `ci.yml`, tabela de arquiteturas com o
  job que roda cada uma, receita do clone limpo.
* [`../operations.md`](../operations.md) §6 e §7 — o que o CI cobra e o clone
  limpo automatizado.
* [`../architecture.md`](../architecture.md), [`../../test/README.md`](../../test/README.md)
  — o caso novo e a convenção de fixture em hex.
* [`../releases/compat-6d.md`](../releases/compat-6d.md) — notas da release.

## 7. Se algo se revelou maior do que o estimado

Nada parou no meio. Duas coisas custaram mais do que a estimativa e ficaram
registradas:

* **fixture do teste** — a primeira versão do caso usava `H.err` em volta de
  `load`, que não levanta erro (devolve `nil, mensagem`), e tentava fazer ida e
  volta de um fechamento com upvalues, que `string.dump` não carrega. As duas
  coisas apareceram rodando o caso, e o caso foi reescrito antes do commit.
* **`clean-clone`** — a primeira execução local falhou porque o log era escrito
  dentro do clone. Corrigido no próprio commit, com o motivo no comentário.

Nenhuma decisão de compatibilidade foi necessária nesta etapa: o único item que
mexe em formato já tinha ADR (ADR-024), e o resto é CI.

## 8. Release

A 6d muda bytecode (`BCDUMP_VERSION`), então fecha com release: **`compat-6d`**,
publicada no run `52267439432` (verde, todos os passos), com tarball de binário
(707 411 B), tarball de código-fonte (1 288 833 B), `.deb`
(`luajit_2.1.compat6d-1_amd64.deb`, 423 956 B) e `SHA256SUMS.txt`. A tag foi
criada no commit exato (`ccf4cac`) com `gh release create --target <sha>` sobre
um commit, e a release existia antes do push da tag — a ordem que faz o passo de
anexar funcionar (DEBT-041 continua aberto para automatizar isso). A verificação
do workflow baixou os quatro anexos, conferiu `sha256sum -c`, recompilou o
tarball de código-fonte com a suíte e instalou o `.deb` para rodar a suíte com o
binário instalado.
O efeito visível para quem usa o fork está nas notas: **chunks pré-compilados
por builds anteriores deixam de carregar** — é o objetivo, e é a mensagem que o
teste fixa.

## 9. Próximo passo

Etapa 7 (linguagem 5.5), autorizada com a 6d aceita. Os dois itens baratos que
esta etapa deixou na fila por dependerem de decisão — DEBT-024 (destino das três
flags `LUAJIT_DISABLE_*`) e DEBT-025 (ASan como alvo e job) — foram fechados
**depois** da publicação de `compat-6d`, no commit `185313f`, e entram na próxima
release; ver o apêndice abaixo.

## Apêndice — fechamento de DEBT-024 e DEBT-025 (pós-`compat-6d`)

As tabelas acima medem o commit `69f81a9`, que é o que a release `compat-6d`
contém; este apêndice registra o que mudou depois, no commit `185313f`, sem
reescrever a medição da release.

| item | decisão / entrega | medição |
|------|-------------------|---------|
| DEBT-024 | flags ficam (ADR-026); a suíte declara a dependência via `H.needs` e a tabela fechada `FEATURE_FLAG`, `test/run.lua` sonda as doze superfícies e imprime `# SKIP LUAJIT_DISABLE_<X> removes <feature>`; job `flags` no `ci.yml`; `test/cases/00_flags.lua` fixa o contrato de tudo-ou-nada por grupo | 225 casos / 450 execuções; 52LIB **412 passaram, 38 pulados**, 52META **418/32**, 54LIB **418/32**, zero falhas nas três |
| DEBT-025 | alvo `make asan` (receita de `docs/build.md` §5, com `make clean`) e job `asan` | **450/450**, exit 0, sem relatório; `ldd` mostra `libasan` |

Verificações desta rodada: `make asan` 450/450; GC64 à mão 450/450; as três
flags em árvores limpas 412/418/418; runs `52270939247` (ci: `x86-64`, `flags`
×3, `asan`, `clean-clone`, todos `success`) e `52270939185` (multiarch: arm64,
arm, ppc, todos `success` — o ppc passou nesta execução, o que não muda o
registro "pendente, não resolvido": o emulador continua instável e a issue
MIK-93 segue aberta).

**Armadilha registrada.** A primeira tentativa de medir as flags usou árvores já
construídas: o `make` não acompanha mudança de flag, então os objetos antigos
ficaram e o resultado foi um build misturado (falhas parciais, e noutro caso
zero pulos). A receita correta, medida em árvore limpa, é `make clean && make
XCFLAGS=-D<FLAG>` — `XCFLAGS` chega ao host e ao alvo via `CCOPTIONS`.
`TARGET_CFLAGS` sozinho não constrói (`lj_err.c:502 #error "Broken build
system"`). Está em `docs/build.md` §3.1.
