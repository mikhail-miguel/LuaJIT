# LuaJIT 2.1 compat55-0.0.28: compatibilidade parcial com Lua 5.5

Vigésima oitava release de compatibilidade deste fork, e a **terceira que
acrescenta uma arquitetura** — depois do RISC-V 64 (`0.0.24`) e do s390x
(`0.0.25`): o **LoongArch64** (LA64, `LP64D`, GC64, dual-number, com compilador
de traço) passa a compilar, rodar a suíte inteira e a metade L→C da ABI do FFI
sob `qemu-loongarch64` no CI, como job bloqueante.

O alvo entra **no caminho padrão de unwind** — sem `-DLUAJIT_NO_UNWIND`, sem
flag de contorno — e fecha com o mesmo placar do build nativo:
**842 testes, 834 passam, 0 falham, 8 pulos**. O porte foi o que acusou cinco
defeitos, e todos fecharam na causa, com caso de regressão ou sonda de processo
para cada um.

* **Commit exato da base herdada do LuaJIT: `b82d612`** (branch `v2.1`,
  intocada). A diferença entre as duas é `git log b82d612..refs/tags/v2.1-compat55`.
* Esta página **não repete o próprio SHA**: o corpo da release nasce do arquivo
  do commit tagueado, e um número que só existe depois desse commit entraria
  como marcador (a armadilha da `0.0.24`, em
  [`../operations.md`](../operations.md) §4). O commit desta tag, o id do run e
  o estado das referências ficam no índice,
  [`README.md`](README.md) §"Estado da publicação", medidos com
  `git ls-remote` depois do run verde.
* Anexos: **quatro** — `luajit-2.1-compat55-0.0.28-linux-x86_64.tar.gz`,
  `luajit-2.1-compat55-0.0.28-src.tar.gz`, `luajit_2.1+compat55-0.0.28-1_amd64.deb`
  e `SHA256SUMS.txt`, com atestação de proveniência do GitHub (ADR-037). O
  workflow baixa os quatro de volta, roda `sha256sum -c`, recompila o tarball de
  fonte com a suíte e instala o `.deb` rodando a suíte.
* Referências no fechamento da `0.0.27`, medidas antes desta release:

  | ref | valor | avança nesta release? |
  |-----|-------|-----------------------|
  | `refs/heads/v2.1` | `b82d612` | **não**, e não deve |
  | `refs/heads/v2.1-compat55` | `1ef0c0d` | **não** — sessão de trabalho só escreve na própria branch (ADR-053) |
  | `refs/tags/v2.1-compat55` | `3bd5c75` (a `0.0.25`) | **sim**, para o commit desta release, depois do run verde: arquitetura nova é degrau de compatibilidade, como nas `0.0.24` e `0.0.25` |
  | `refs/tags/v2.1-compat55-0.0.27` | `a6d156b` | não: tag de release não se move |

* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.
* Suíte: **421 casos, 842 execuções** (JIT ligado + desligado) no x86-64, em 49
  arquivos. Em **seis** alvos: x86-64 nativo (834 verdes, 8 pulos), arm64 nativo,
  arm 32 bits, RISC-V 64, s390x e **LoongArch64** sob qemu. Matriz **89
  verificações — 61 OK, 6 partial, 22 absent**, inalterada. Catálogo **71 itens
  — 8 abertos, 63 fechados**, nenhum P1 aberto.

## O que muda comportamento

Só onde não havia arquitetura: nenhuma função de API, palavra-chave, formato de
bytecode ou regra de linguagem muda nas arquiteturas que já existiam.

**1. O La64 ganha VM própria (`src/vm_loongarch64.dasc`).** O porte vem do pull
request upstream [LuaJIT#875] ("Add support for LoongArch64", Xiaolin Zhao),
fechado sem merge em 2022-09-03: 20 commits, 24 arquivos, 9602 linhas, escritos
contra a `v2.1` de 2022-07-27. Nada além do porte foi importado. Contra esta
árvore, 7 arquivos novos aplicaram direto e 12 dos 17 modificados aplicaram
limpos; os 5 que conflitaram (Makefile, `lj_ccall.c`, `lj_jit.h`, `lj_target.h`,
`lj_trace.c`) foram resolvidos preservando o que existe e acrescentando o caso
LoongArch — as remoções são 26 linhas, todas guardas `#if` reescritas. O que o
porte de 2022 não tinha, porque o código-alvo não existia, está listado em
[`../compat/11-loongarch64-port.md`](../compat/11-loongarch64-port.md) §6.

**2. `lj_vm_num2int_check` devolvia o valor de falha sem a metade baixa
(DEBT-069).** O contrato de `lj_obj.h` é `0x8000000080000000`; o porte devolvia
`0x8000000000000000`, e `lj_num2int_cond()` decide com
`(uint32_t)i64 < LJ_MAX_ASIZE` — com os 32 bits baixos zerados, **toda chave não
inteira "cabia na faixa"**. `countint()` passou a contar `1.5` como inteiro e o
`parse` do convidado morria em `signal 11` ou laço infinito **ao carregar
qualquer arquivo** da suíte.

**3. `vm_ffi_call` copiava oito vezes demais os argumentos de pilha (DEBT-071).**
`ccall_set_args()` guarda `cc->nsp` em **bytes** e reserva 32; o `->vm_ffi_call`
do La64 fazia `slli.w CARG2, CARG2, 3` antes do laço. Com um argumento na pilha
(`nsp = 8`) ele copiava 64 bytes para dentro de 32, e as 24 palavras de estouro
caíam em cima de `CCSTATE` em `-24(sp)`, `r23` em `-16(sp)` e `ra` em `-8(sp)` —
as três que a própria função acabara de gravar. Todo `ffi.cast` com argumento na
pilha derrubava o processo: **nove** inteiros em um protótipo eram `SIGSEGV`,
oito funcionavam. Agora copia `nsp` bytes, como o riscv64 vizinho.

**4. O `.eh_frame` da VM saía sem o CFA, e o erro virava `PANIC` (DEBT-070).**
O FDE que o desenrolador do sistema lê saía **sem `DW_CFA_def_cfa_offset`**: o
CFA ficava `sp + 0` em vez de `sp + CFRAME_SIZE` (200), e todas as regras de
registro do mesmo FDE (`ra` em `2*5`, `fp` em `2*6`, `r23`-`r31`, `f24`-`f31`)
contam a partir dele. O desenrolador lia os salvos 200 bytes abaixo do lugar
certo, e o `lj_err_unwind_dwarf` — que faz `cf = _Unwind_GetCFA(ctx)` e
`L = cframe_L(cf)` — não achava `CFrame` nenhum: o `->vm_unwind_c_eh` nunca era
alcançável e um erro levantado dentro de função Lua chamada de C virava
`PANIC: unprotected error in call to Lua API` em vez de voltar pelo `pcall`. O
`.debug_frame`, que só serve a depurador, sempre esteve certo: o porte perdeu a
linha no bloco do `.eh_frame`. No mesmo lugar havia um segundo defeito — o FDE
de `lj_vm_ffi_call` usava as regras do frame da VM, e aquela função não tem
frame de VM (guarda o `sp` de entrada em `r23`); passou a declarar
`def_cfa_register 23`, a mesma forma do riscv64 com `x18`.

**5. A superfície de 5.2 saía compilada fora do La64 (DEBT-072).** O `.dasc`
importado guardava `__len`, `__pairs` e `__ipairs` com os sete `#if LJ_52` do
texto de origem, e neste fork `LJ_52` é **0 no build padrão** — o interruptor do
upstream foi partido em `LJ_52LIB`, `LJ_52META` (ligado por padrão) e `LJ_52`
(opt-in). Os sete sítios viraram `LJ_52META`, como o riscv64 já usava nos
equivalentes; o `lj_BC_LEN` do alvo cresce de 100 para 124 bytes.

**6. Arredondamento e dois casts indefinidos.** `vm_round_hf` ajustava `floor`/
`ceil`/`trunc` com soma e subtração de 2^52 e perdia o sinal do zero
(`ceil(-0.5)` saía `+0`, e `1/resultado` mudava); agora trunca exato com
`ftintrz.l.d`, escolhe o ajuste por `fsel` e copia o sinal do zero de `x`, que é
a regra da IEEE 754. `LJ_FPRND_NARROW` estava ligado no La64 embora o
`math_round` da VM devolva *número* — o gravador estreitava e o traço devolvia 0
onde o interpretador devolvia o número. E dois casts de `double` para inteiro
sem checagem de faixa (`strpack_checkintegral`, `jit.prngstate`) respondiam
diferente no La64 porque são comportamento indefinido em C; a checagem de faixa
passou para antes do cast.

## O que entra sem mudar comportamento

* **`test/cases/regression/19_ffi_call_abi.lua`** passa a citar o DEBT-071 no
  cabeçalho: é o caso que morria antes do primeiro teste. Ele cobre os dez `int`,
  os dez `int64_t` negativos, `double` além do banco de registradores e chamadas
  variádicas — a bateria que fecha a convenção de chamada de cada alvo.
* **`test/cases/regression/23_c_pcall_unwind.lua`** (novo): erro em função Lua
  chamada por C volta pelo `pcall` pelos três caminhos de C (`table.unpack` com
  `__index` que erra, o laço do `ipairs_aux` e o `__close` do `<close>`), e o
  estado continua usável depois de três desenrolares. Vale nos dois modos de
  unwind, então mede o contrato e não a flag; os dois testes que dependem de
  `table.unpack` declaram `H.needs("table_unpack")` e são pulados no build com
  `-DLUAJIT_DISABLE_LUA52LIB` (o pulo cravado daquele job foi de 60 para 64, e
  `docs/build.md` acompanha).
* **`test/tools/loongarch64/vmcheck.sh`**: monta a VM do alvo na máquina de
  trabalho, sem cross compiler (dynasm com minilua + `buildvm` de host com
  `-DLUAJIT_TARGET=LUAJIT_ARCH_LOONGARCH64`). Foi ele que mediu o `lj_BC_LEN` de
  100 para 124 bytes do DEBT-072 e o `.eh_frame` do DEBT-070 antes e depois.
* **Duas sondas de processo**, porque o defeito que passa não é o que quebra:
  os jobs que **não** passam flag (`multiarch` e o `x86-64` do `ci`) falham
  quando a suíte pula uma superfície citando `LUAJIT_DISABLE_*` (DEBT-072), e o
  job do `multiarch` publica, em anotação, o motivo de cada pulo com a contagem
  — o log é um artifact num host que o ambiente de publicação não alcança.
* O diagnóstico que existe porque o convidado morria calado (`-DLUAJIT_PARSE_TRACE`
  documentado no build do alvo, a sonda de fumaça, o PC do convidado na
  anotação) fica, declarado como ferramenta: ele é o que transformou "signal 11"
  em `lj_vm_num2int_check` em duas rodadas.
* `docs/compat/11-loongarch64-port.md`, ADR-060, a etapa 34 em
  [`../compat/03-state.md`](../compat/03-state.md) e os quatro itens novos do
  catálogo (DEBT-069 a DEBT-072), todos fechados com prova.

## O que fica declarado em aberto

* **O ppc continua sem terminar a suíte, e isso é anterior a esta release**
  (DEBT-037): o job segue `continue-on-error` e o convidado morre com `Illegal
  instruction` em `53_idiv`/`53_cdata_idiv` (**15 falhas**). Não é do porte: o
  mesmo job falha igual no commit da `0.0.27`.
* **DEBT-067 (P2)** é o próximo item da fila: a cópia de slot que atravessa o
  LOOP sem o `CONV` do tipo do uso, raiz do #1562. A sonda da causa (`1562ir`)
  já acusa no arm64 — **10 usos num sobre ALOAD int em 292 traços** — e no La64,
  4 em 284.
* **`__gc` em tabelas** só entra com desenho que responda aos três fatos já
  medidos, e com a flag desligada antes de mudar comportamento.
* **A minificação** fica para quando o dono liberar.
* **O Windows x64** segue sem verificação: não há runner, declarado e não
  testemunhado.
* **O emulador do CI não é o do banco de provas local**: `qemu-user-static`
  **10.0.13** no job, **11.1.4** estático nas medições. O porte foi fechado nos
  dois, e a diferença está declarada porque um `Illegal instruction` de emulador
  e um do guest se parecem.

[LuaJIT#875]: https://github.com/LuaJIT/LuaJIT/pull/875
