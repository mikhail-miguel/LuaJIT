# LuaJIT 2.1 compat55-0.0.29: compatibilidade parcial com Lua 5.5

Vigésima nona release de compatibilidade deste fork, e a primeira que fecha um
defeito do **compilador de traço herdado do upstream** na causa, e não no
sintoma: a família do **#1562** — instrução inválida no arm64, já reportada
contra o `LuaJIT/LuaJIT` e contornada aqui desde a `0.0.26` pela ADR-058 — tinha
raiz no **`loop_unroll()`**, na otimização de laço, e não no gravador de traço
como o catálogo supunha.

* **Commit exato da base herdada do LuaJIT: `b82d612`** (branch `v2.1`,
  intocada). A diferença entre as duas é `git log b82d612..refs/tags/v2.1-compat55-0.0.29`.
* Esta página **não repete o próprio SHA**: o corpo da release nasce do arquivo
  do commit tagueado, e um número que só existe depois desse commit entraria
  como marcador (a armadilha da `0.0.24`, em
  [`../operations.md`](../operations.md) §4). O commit desta tag, o id do run e
  o estado das referências ficam no índice, [`README.md`](README.md)
  §"Estado da publicação", medidos com `git ls-remote` depois do run verde.
* Anexos: **quatro** — `luajit-2.1-compat55-0.0.29-linux-x86_64.tar.gz`,
  `luajit-2.1-compat55-0.0.29-src.tar.gz`,
  `luajit_2.1+compat55-0.0.29-1_amd64.deb` e `SHA256SUMS.txt`, com atestação de
  proveniência do GitHub (ADR-037). O workflow baixa os quatro de volta, roda
  `sha256sum -c`, recompila o tarball de fonte com a suíte e instala o `.deb`
  rodando a suíte.
* Referências no fechamento da `0.0.28`, medidas antes desta release:

  | ref | valor | avança nesta release? |
  |-----|-------|-----------------------|
  | `refs/heads/v2.1` | `b82d612` | **não**, e não deve |
  | `refs/heads/v2.1-compat55` | `1ef0c0d` | **não** — sessão de trabalho só escreve na própria branch (ADR-053) |
  | `refs/tags/v2.1-compat55` | `6a62ca0` (a `0.0.28`) | **não**: release de correção não é degrau de compatibilidade, como na `0.0.26` e na `0.0.27` |
  | `refs/tags/v2.1-compat55-0.0.28` | `6a62ca0` | não: tag de release não se move |

* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.
* Suíte: **421 casos, 842 execuções** (JIT ligado + desligado) no x86-64, em 49
  arquivos: **842 testes, 834 passam, 0 falham, 8 pulos**. Matriz **89
  verificações — 61 OK, 6 partial, 22 absent**, inalterada. Catálogo **71 itens —
  7 abertos, 64 fechados**, nenhum P1 aberto; o fechado da etapa é o DEBT-067.

## O que muda comportamento

**A otimização de laço revalida o tipo do operando que substitui.** Em
`lj_opt_loop.c`, `loop_unroll()` faz *copy-substitution*: reemite cada instrução
do corpo do laço com `ir->ot` — o tipo **original** da instrução — e com os
operandos já substituídos (`subst[op1]`, `subst[op2]`). O código só consertava
instabilidade de tipo do **resultado** de uma dependência carregada pelo laço
(`irt_sametype(t, irr->t)` → `CONV`); o tipo dos **operandos** nunca era
revalidado. Quando a substituição devolvia um `int` sob uma instrução `num`, o
par era emitido assim mesmo: uma instrução que pede ponto flutuante e um
operando que produz inteiro. No arm64 é isso que manda o `int ALOAD` para um
registrador de FPR e produz o `signal 11` do **#1562**; foi para sobreviver a
esse IR torto que a ADR-058 pôs a conversão defensiva em `asm_ahuvload()`.

A correção emite o `CONV NUM_INT` que falta **no ponto da reemissão**, com
`IR_CONV` de fora — é a única instrução que recebe `int` e devolve `num` de
propósito. Instrução cujo par já está coerente não muda em nada.

O caminho até aqui foi medido, não deduzido:

* **Onde a forma nasce.** Uma varredura no fim de cada estágio do compilador
  (fim do registro, `dce`, `loop`, `split`, `sink`, antes do assembler) conta a
  mesma forma que a sonda `1562ir` reporta — instrução `num` com operando
  `int ALOAD` e sem `CONV`. No arm64: **0** no fim do registro, **0** depois do
  `dce`, **2** a partir do `lj_opt_loop` — `uso=[0123] op=43 (MUL)`,
  `carga=[0105] op=66 (ALOAD)` — e o mesmo par até o assembler. **O gravador
  está fora de causa.**
* **O slot também.** Com as asserções do próprio upstream ligadas
  (`-DLUA_USE_ASSERT`), o convidado arm64 roda a suíte inteira verde e a forma
  continua lá: `rec_check_slots()` não dispara, porque o TRef mal tipado nunca
  entra num slot.
* **Antes, por alvo** (sonda `1562ir`): arm64 12 usos em 293 traços, arm 18 em
  288, riscv64 10 em 308, ppc 8 em 295, loongarch64 2 em 292, s390x `SKIP` (sem
  JIT), x86-64 **0**. A contagem varia entre execuções (4 a 12 no arm64,
  conforme o conjunto de traços do run), então o critério é **zero sítios**, não
  "menos usos".
* **Depois, por alvo:** **zero sítios nos cinco alvos com JIT** — arm64 `PASS`
  266 traços, arm 289, riscv64 295, ppc 285, loongarch64 293; s390x continua
  `SKIP` por não ter JIT.
* **Piso do x86-64, antes e depois:** 300 rodadas do programa do relato,
  compilado contra interpretado, **0 divergências** nas duas pontas (o runner
  virou ferramenta, `test/tools/rounds.lua`); `make bench` best-of-5, mediana de
  três execuções, antes → depois: laço numérico 13,83 → 13,03 ms, divisão
  inteira 1,36 → 1,32 ms, `compile small chunk` 6,61 → 6,22 ms; chamada de
  função oscila para os dois lados (1,32–1,60 vs 1,48–1,93 ms) e fica dentro do
  ruído.
* **Gate.** A sonda `1562ir` entrou no `GATE` do `test/tools/upstream/run.sh`
  (`make upstream-gate`), então uma forma torta volta a **reprovar o job** em vez
  de só publicar anotação.

## O que entra sem mudar comportamento

* **A sonda de forma passou a publicar a janela de IR.** O `ir.format` saía
  indentado e o publicador do job só leva `diag:` na coluna zero: a janela
  existia e nunca chegava à anotação. Agora são três janelas (`uso:`, `laco:`,
  `fim:`), cada linha com prefixo `diag:`, e a leitura de um traço **vivo** — o
  traço do primeiro acerto já tinha levado `jit.flush()` — com segunda passada
  que para no primeiro acerto.
* **Duas sondas de diagnóstico em C, desligadas por padrão.** Sob
  `-DLJ_IR_CHECK_TYPES` (compila a nada sem a flag): a checagem dentro de
  `lj_opt_narrow_arith`, que lê só `rb`/`rc` e diz se o operando mal tipado está
  em slot, e a varredura por estágio do compilador. Nenhuma das duas aloca ou
  imprime dentro do gravador: os sítios vão para um vetor estático e o despejo
  sai em `main`.
* **`test/tools/rounds.lua`**, o runner diferencial das 300 rodadas, com
  `verdict:` e saída 1 na divergência.
* Catálogo, estado e ADR-058 atualizados com a medição: a condição (a) de
  "reabrir" a ADR foi cumprida — a defesa de `asm_ahuvload()` está **sem uso**
  nesta árvore.

## O que fica declarado em aberto

* **A defesa da ADR-058 fica no código, sem uso.** É a rede que transforma o
  defeito em conversão em vez de `signal 11`, custa uma comparação de tipo no
  caminho da carga e não muda o código gerado quando o par já está coerente. Sai
  só com uma rodada que mostre que nunca é tomada; a ADR diz o que reabre a
  discussão.
* **A sonda não tem testemunha no s390x**, o alvo sem JIT: lá ela sai `SKIP` por
  construção, e o silêncio dele não conta como prova.
* **ppc sem terminar a suíte** (DEBT-037, 15 falhas de `53_idiv`, anterior a
  esta release) e os outros dois bloqueios de ferramenta/CI (DEBT-036,
  DEBT-043) seguem como estavam.
* **`__gc` em tabelas** só entra com um desenho que responda aos três fatos já
  medidos; **minificação** só quando o dono liberar. Nada disso é aberto por
  esta release.
* **Windows x64** continua sem runner no CI.
