# LuaJIT 2.1 compat55-0.0.14: compatibilidade parcial com Lua 5.5

Décima quarta release de compatibilidade deste fork. **Três mudanças de
comportamento**, e é por isso que ela existe (ADR-015): o sinal do zero em
`math.floor`/`math.ceil` dentro de um traço, a função de API C
`lua_resetthread` e o limite de upvalues de 60 para 120. As três saíram da fila
do inventário de forks, uma por vez, cada uma com prova e contraprova próprias.

* Tag: `v2.1-compat55-0.0.14` — âncora dos artefatos desta página.
* **Commit exato da base herdada do LuaJIT: `b82d612`** (`v2.1`, intocada).
  Todo o trabalho está em `v2.1-compat55`; a diferença entre as duas é
  `git log b82d612..v2.1-compat55`.
* Binário: `luajit-2.1-compat55-0.0.14-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.14-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.14-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.14-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **321 casos, 642 execuções** (JIT ligado + desligado); matriz
  **61 OK / 6 partial / 22 absent** (uma linha nova); catálogo 54 itens, 4
  abertos, **nenhum P1 aberto**.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.

## O que muda comportamento

**1. `math.floor`/`math.ceil` deixam de trocar o sinal do zero dentro de um
traço (DEBT-054).** Era a única alegação de **defeito** que o inventário de
forks deixou em aberto (MAD, `aecfd466`). O caso que a decidiu reproduziu a
alegação **e** encontrou uma segunda divergência, independente:

* no `arm64`, `1/math.floor(-0.0)` dava `-inf` no interpretador e `+inf` no
  traço: `src/lj_ffrecord.c` estreitava o resultado para inteiro mesmo onde a
  função rápida da arquitetura devolve número (`vm_arm64.dasc` termina em
  `b ->fff_resn`);
* no `arm` (e no x86-64 em modo dual), a soma de um laço alternando `-0.0` e
  `-0.5` dava `nan` traçado e `inf` interpretado: o atalho `num(int(x)) ==> x`
  de `src/lj_opt_fold.c` é a identidade para todo inteiro **menos** `-0.0`, e
  apagava o sinal que o estreitamento tinha posto.

A correção tem duas partes (`LJ_FPRND_NARROW` em `src/lj_arch.h` e a guarda do
atalho em `src/lj_opt_fold.c`) e **não toca nas funções rápidas de nenhuma
arquitetura**. Custo: nulo no build padrão x86-64 (`LJ_DUALNUM` é falso: o bloco
de estreitamento nem é compilado e o atalho não tem esse padrão para casar);
binário **idêntico** (613.976 bytes em `libluajit.so`, antes e depois).

*Contraprova:* o caso `test/cases/regression/13_math_round_sign.lua` fica
vermelho nos jobs `arm64-native` (runner nativo) e `qemu (arm)` no commit
`52d30b7c6` e verde nos dois depois da correção; no x86-64 dual reproduzido
aqui, o laço alternado sai `inf`/`inf` depois e `inf`/`nan` antes.

**2. `lua_resetthread` (API C da 5.4).** É o `lua_closethread(L, NULL)` da 5.4:
fecha as variáveis pendentes de uma thread, devolve-a ao estado de nova e
reporta o resultado como status. Fecha em C o ponto que `coroutine.close()` já
cobria em Lua (DEBT-007), com 54 linhas em `src/lj_api.c`, uma mensagem e uma
declaração. Duas divergências **deliberadas**, em ADR-045 e na linha
`LUA54API-RESETTHREAD` da matriz: o `__close` roda na thread **chamadora** (como
`coroutine.close`) e resetar a thread corrente é recusado com `LUA_ERRRUN` e a
mensagem "cannot reset a running thread" — a referência desenrola as molduras do
próprio chamador, o que precisa do modelo de molduras da 5.4.

*Prova diferencial:* `test/tools/refprobe/resetthread.c` é compilado duas vezes,
contra o Lua 5.4.9 e contra esta árvore; as saídas coincidem nas cinco primeiras
linhas de resultado (a única diferença é o texto do erro que a API 5.1 deixa na
pilha da corrotina, não na do chamador) e o caso 6, exclusivo do fork, prova a
recusa. `test/cases/54_resetthread.lua` repete o contrato pela API C do próprio
binário, em todas as arquiteturas do CI.

**3. Limite de upvalues 60 → 120.** Uma linha em `src/lj_def.h`, abaixo do teto
de 127 que o gravador impõe na prática (ele empacota número e hash do upvalue em
16 bits). A camada de compatibilidade consome upvalues, então o limite de 60
morde antes aqui do que no upstream. Custo medido: binário idêntico, nada muda
para quem usa menos de 60 upvalues (o limite é do parser, não aloca nada); um
`string.dump` com 120 upvalues mede 4.675 bytes contra 2.310 com 60.

## O que entra sem mudar comportamento

* `test/cases/regression/14_upvalue_limit.lua` (4 testes, dois modos): no limite
  compila, carrega 120 upvalues e roda em traço; um acima é recusado com o
  número na mensagem; o limite viaja no bytecode.
* `test/tools/refprobe/` passa a existir: é o lugar das sondas diferenciais que
  precisam ser um programa em C (aqui, porque a API C não se testa de Lua sem
  FFI e a sonda tem de rodar também contra a referência).
* `test/tools/inventory.lua`: a linha `LUA54API-RESETTHREAD` da matriz, com a
  sonda que consulta `src/lua.h`.
* O job do CI que roda `arm64` e `arm` passou a anotar **seis linhas** a partir
  da primeira falha (o bloco `not ok` com os valores da asserção), que é o que
  permitiu diagnosticar o item 1 sem acesso ao log do runner.

## Por que três itens juntos

Cada um fecha sozinho, e essa era a regra da fila. Eles saem na mesma release
porque a etapa 13 é uma etapa, e a versão acompanha a etapa (`0.0.14` é a 13).
Quem quiser separar o que mudou tem um commit por item na história
(`git log --oneline v2.1-compat55-0.0.13..v2.1-compat55-0.0.14`).

## Pendências declaradas

* O *tipo* do resultado de `math.floor` em `arm64` continua divergente por
  desenho do modelo de número (lá o interpretador devolve número onde os outros
  alvos devolvem inteiro). O caso fixa valor e sinal do zero, não o tipo.
* `mips` e `mips64` não são executados por nenhum job (DEBT-036/037): a leitura
  do `.dasc` diz que estreitam como x86 e ppc, então ficam cobertos pela mesma
  correção, mas sem execução.
* A leitura de bytecode continua **sem checar** o limite de upvalues, como
  antes: um dump feito à mão pode carregar mais de 120, e o teto de 127 do
  gravador vale igual.
* Retomar uma thread **depois** de `lua_resetthread` devolve erro no x86-64 mas
  derruba o processo no `arm` (`unprotected error in call to Lua API`): o
  `lua_resume()` da API 5.1 exige uma função na pilha da thread, e depois do
  reset não há nenhuma. É erro de quem chama, anterior a esta função; por isso o
  caso da suíte cobre os cinco comportamentos de contrato e a retomada fica
  medida na sonda em C (caso 5) e declarada na ADR-045.
* `LUA54-ISTAILCALL` segue ABSENT (ADR-039); os 6 PARTIAL não mudaram.
* DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado com a próxima mudança de
  bytecode, sem bump isolado. Nenhuma mudança desta release mexe no bytecode.
* O resto da fila do inventário (itens 4 a 12: `table.clone`,
  `isempty`/`nkeys`/`isarray`, `-bl` com `L`, `jit.prngstate`,
  `lua_hashstring`, `luajit-gdb.py`, `thread.exdata`, portes de arquitetura)
  **não** entrou aqui.
