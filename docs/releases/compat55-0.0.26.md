# LuaJIT 2.1 compat55-0.0.26: compatibilidade parcial com Lua 5.5

Vigésima sexta release de compatibilidade deste fork, e a **primeira que corrige
um defeito de resultado que só aparece fora do x86-64** — em código herdado, não
escrito aqui. O `v2.1` em arm64 devolve um valor errado num laço com catorze
inteiros locais (upstream [#1564]); esta release corrige isso no alocador de
registradores e passa a **testemunhar** a correção em três lugares: a sonda da
issue, um caso da suíte (que falha sem a correção) e um gate que reprova o CI se
ela voltar.

Até esta etapa o arm64 era o único alvo com defeito reproduzível que não podia
ser iterado daqui: relato e sonda rodavam no `arm64-native`, e o único caminho de
volta eram as anotações do check. Esta release também publica esse caminho: um
build **arm64-musl estático** (Zig) que roda sob `qemu-aarch64-static` no
ambiente de trabalho e reproduz a CI em 0,23 s. A correção foi achada e provada
nele antes de existir no CI.

* **Commit exato da base herdada do LuaJIT: `b82d612`** (branch `v2.1`,
  intocada). A diferença entre as duas é `git log b82d612..refs/tags/v2.1-compat55`.
* Esta página **não repete o próprio SHA**: o corpo da release nasce do arquivo
  do commit tagueado, e um número que só existe depois desse commit entraria
  como marcador (a armadilha da `0.0.24`, em
  [`../operations.md`](../operations.md) §4). O commit desta tag, o id do run e
  o estado das referências ficam no índice,
  [`README.md`](README.md) §"Estado da publicação", medidos com `git ls-remote`
  depois do run verde.
* Referências no fechamento da `0.0.25`, medidas antes desta release:

  | ref | valor | avança nesta release? |
  |-----|-------|-----------------------|
  | `refs/heads/v2.1` | `b82d612` | **não**, e não deve |
  | `refs/heads/v2.1-compat55` | `1ef0c0d` | **não** — sessão de trabalho só escreve na própria branch (ADR-053) |
  | `refs/tags/v2.1-compat55` | `3bd5c75` (a `0.0.25`) | **sim**, para o commit desta release, depois do run verde |
  | `refs/tags/v2.1-compat55-0.0.25` | `3bd5c75` | não: tag de release não se move |

* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.
* Suíte: **415 casos, 830 execuções** (JIT ligado + desligado) no x86-64, em 47
  arquivos. Em **cinco** alvos: x86-64 nativo (826 verdes, 4 pulos), arm64 nativo
  (830 verdes), arm 32 bits, RISC-V 64 e s390x sob qemu. O convidado do s390x
  roda **um** modo e conta **415 testes, 400 verdes, 15 pulados** — os pulos
  declarados por motivo no resumo do job. Matriz **89 verificações — 61 OK,
  6 partial, 22 absent**, inalterada. Catálogo **65 itens — 9 abertos, 56
  fechados**, nenhum P1 aberto.

## O que muda comportamento

**1. No arm64, o registrador que a instrução escreve deixa de servir de base para
materializar constante (`src/lj_asm.c`, `src/lj_emit_arm64.h`, ADR-057).** É a
única mudança de comportamento, e ela só existe no arm64.

O defeito: `emit_kdelta()` (`src/lj_emit_arm64.h`) materializa uma constante
**derivando** de um registrador vivo que já tem outra — `add w23, w27, #1676`
para 681472 a partir de 679796. Essa derivação é emitida enquanto os operandos da
instrução são alocados, então executa **depois** da instrução. Em `asm_intop()`
(`lj_asm_arm64.h`) o destino é tomado primeiro — o que libera o registrador do
laço — e o operando constante da **mesma** instrução pode cair nesse mesmo
registrador, o que é legítimo para uma instrução de três operandos (lê antes de
escrever). O que não era legítimo é a leitura implícita de `emit_kdelta()`:
duas instruções com oito bytes de distância, e a segunda lia o valor que a
primeira acabara de escrever.

```
subs  w27, w27, w23      ; IR[34]: v12 = 679796 - v7, destino e operando em w27
add   w23, w27, #1676    ; IR[35]: a constante 681472, derivada de 679796
```

Com v12 = −1989 na última iteração o adendo vira −313 em vez de 681472 e o `v9`
do laço sai `1360457` em vez de `2042242`, a diferença exata do relato
(−681785). A correção: o estado do assembler guarda o registrador que a
instrução em assemblagem escreve (`ASMState.hazard`, posto em `ra_dest()` e
zerado a cada instrução) e `emit_kdelta()` recusa essa base, caindo na
materialização completa — sempre correta, uma instrução a mais naquela
constante. O traço do relato fica do mesmo tamanho (564 bytes, laço em +324):
o custo foi zero no caso medido.

**2. Onde o defeito veio.** Não é do fork: `src/lj_emit_arm64.h` é **idêntico**
ao `v2.1` (`b82d612`), `src/lj_asm.c` difere em onze linhas que não tocam a
alocação (o encaixe dos back-ends de RISC-V e s390x) e o `ra_dest()` do fork é o
do upstream. O `v2.1` em arm64 tem o mesmo furo; a correção é deste fork.

**3. No x86-64 nada muda.** As 830 execuções nativas continuam as mesmas e o
binário sai com o mesmo comportamento — a derivação de constante só existe no
arm64. Nenhuma função de API, nenhuma palavra-chave e nenhum formato de bytecode
muda, então esta release **não** mexe em `BCDUMP_VERSION`.

## O que entra sem mudar comportamento

* `test/cases/regression/21_arm64_kdelta_dest.lua`: o programa do relato,
  comparando compilado com interpretado no mesmo processo, mais o localizador
  que devolve os catorze valores. **Falha sem a correção** (`expected 2042242,
  got 1360457`) e passa com ela; fora do arm64 declara o pulo (4 execuções).
* **`make upstream-gate`**: as sondas cujo defeito já foi corrigido nesta árvore
  (1551, 1560, 1563, **1564**) saem de "não bloqueante" e passam a reprovar o
  job. O `make upstream` continua publicando todas, inclusive as que ainda
  reproduzem defeito do upstream. Nos jobs arm64 e qemu do `multiarch.yml` o
  gate roda sem `|| true` e publica a saída numa anotação (o log do job não é
  legível deste ambiente).
* As sondas 1551 e 1560 passam a declarar o pulo em alvo sem compilador de traço
  (`jit.status()`), em vez de morrer em `jit.opt.start`: no s390x elas
  publicavam `verdict: FAIL (sem verdict)` desde a primeira rodada, escondido
  pelo passo não bloqueante.
* As contagens fixas do job `flags` acompanham o caso novo e a suíte maior:
  **56/58/38/6** pulos (eram 52/54/34/2), medidas numa árvore limpa, um build por
  flag. `docs/build.md` leva os mesmos números — os que estavam lá (44/32/34)
  já estavam defasados.
* ADR-057 (a decisão, com o diagnóstico e o critério de reabertura) e a etapa 28
  em [`../compat/03-state.md`](../compat/03-state.md).

## O que fica declarado em aberto

* **O #1562 continua reproduzindo** (DEBT-061, P2, alto): instrução inválida num
  traço de laço no arm64, `1 palavra inválida` em alguma rodada entre 18 e 224 de
  400. **Não é o defeito desta release** — com e sem a correção ele reprova nas
  mesmas rodadas, com a mesma palavra (`0xeb6b827f`, classe *add/subtract shifted
  register* com o bit 21 ligado e `Rd=xzr`). A varredura da palavra depois de
  cada `asm_ir()` e no bloco inteiro ao fim do laço não a encontra; a alça da
  próxima rodada é a cabeça e a cauda do traço (`asm_tail_*`) e os remendos de
  fim de assemblagem (`asm_mcode`/`patchtgt`).
* **O #1565 continua reproduzindo** (DEBT-063, P2, alto): struct passado por
  referência sem âncora durante a chamada C, 100 de 100 chamadas com o argumento
  mudando. As duas opções de desenho (âncora no `lua_State` × âncora na pilha da
  chamada) serão estimadas antes de qualquer código.
* **Nível de confiança do arm64**: a correção foi provada no arm64 nativo do CI
  (a sonda 1564 passa lá, não só sob emulador) e no arm64 local sob qemu. Não há
  número de desempenho medido nesta release.
* **A fila segue**: DEBT-061, DEBT-063, o porte **LoongArch** e, só depois, o
  `__gc` em tabelas com rodada de medição. A ferramenta de minificação fica para
  depois, por decisão do dono de esperar.
