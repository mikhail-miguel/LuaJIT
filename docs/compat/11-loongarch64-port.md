# 11 — O porte de LoongArch64 (item 12c da fila)

Documento de **obra concluída**: o que foi importado, de onde, sob que regra; o
que a árvore de hoje obrigou a escrever aqui; o que prova que monta e que liga;
e o que **só o CI pode dizer**, dito com essa palavra. A regra de importar
somente a série do porte é a **ADR-054**, que vale igual para este alvo; as
divergências deliberadas deste porte estão na **ADR-060**.

## 1. O que entrou, de onde e com que licença

| item | valor |
|------|-------|
| origem | `LuaJIT/LuaJIT`, **pull request #875** ("Add support for LoongArch64"), branch `sophie-zhao:v2.1-loongarch64` |
| série | **20 commits**, `016f8b583c..7a526c7894` (todos de 2022-07-27/28) |
| autoria | **Xiaolin Zhao** `<zhaoxiaolin@loongson.cn>` nos 20 |
| situação no upstream | **fechado sem merge** em 2022-09-03 |
| base da série | `e1339aed` (v2.1 de 2022-07-27, "x86/x64: Limit VLOAD fusion to simple cases") |
| tamanho | **24 arquivos, +9 602 / −17** |
| licença | **MIT**, o mesmo `COPYRIGHT` da base; nada novo a importar |
| o que **não** entrou | o histórico do fork (2 611 commits de 2.0.0-beta1 até 2022), qualquer commit fora dos 20, e a árvore de exemplos de DynASM onde houver |

Arquivos novos (7): `src/vm_loongarch64.dasc` (4 608 linhas), `src/lj_asm_loongarch64.h`
(1 990), `src/lj_emit_loongarch64.h` (306), `src/lj_target_loongarch64.h` (313),
`dynasm/dasm_loongarch64.lua` (979), `dynasm/dasm_loongarch64.h` (448),
`src/jit/dis_loongarch64.lua` (637).

Encaixes em arquivo existente (17): `Makefile`, `src/Makefile`, `lj_arch.h`,
`lj_asm.c`, `lj_ccall.c`, `lj_ccall.h`, `lj_ccallback.c`, `lj_frame.h`,
`lj_gdbjit.c`, `lj_jit.h`, `lj_target.h`, `lj_trace.c`, `lj_vmmath.c`,
`host/buildvm.c`, `host/buildvm_asm.c`, `jit/bcsave.lua`, `lib_jit.c`.

O alvo é **64 bits, little-endian, GC64, dual-number, com JIT e FFI**, ABI
`lp64d`, entrada de retorno de exceção no registrador 4 e alcance de salto de
±2^27 (um `B` de 26 bits mais o bit de sinal).

## 2. O que a árvore de hoje obrigou a escrever, e por quê

O PR foi escrito contra a `v2.1` de julho de 2022. Esta árvore tem quatro anos de
divergência em cima da mesma base, mais o que este fork acrescentou. Medido
**antes** de portar, com `git apply --3way` do delta `e1339aed..7a526c7894`
contra `b82d612`: dos 24 arquivos, **7 novos aplicam direto** e **12 dos 17
modificados aplicam sem conflito**; **5 conflitavam** — `Makefile` (lista de
módulos do `jit/`), `src/lj_ccall.c` (a convenção RISC-V foi reescrita depois),
`src/lj_jit.h` (o enum `LJ_K64`/`LJ_K32` foi reorganizado), `src/lj_target.h`
(`RegSet` de 64 bits por arquitetura) e `src/lj_trace.c` (as constantes por
alvo). Cada conflito foi resolvido **preservando o que existe e acrescentando o
caso LoongArch**, nunca o contrário: neste porte, as 26 linhas removidas do
`HEAD` são todas guardas `#if` reescritas.

O que o porte de 2022 **não tinha**, porque o código-alvo não existia:

| o que faltava | sintoma medido | o que foi escrito |
|---|---|---|
| `BC_BNOT`, `BC_BAND`, `BC_BOR`, `BC_BXOR`, `BC_BSHL`, `BC_BSHR`, `BC_BSAR`, `BC_TBC` | `buildvm`: `Error: undefined opcode BC_BNOT` depois de `BC_IDIVVN` | oito handlers com o padrão do RISC-V (`checkint` + `->vmeta_bitop` com `lj_meta_bitop`), e o `BC_TBC` com `lj_state_tbcopen` |
| `BC_IDIVVN/NV/VV` | `Error: undefined opcode BC_IDIVVN` | `ins_arithpre` + `add.d RA, BASE, RA` + `->vmeta_arith`: divisão de piso não tem caminho rápido inteiro em arquitetura nenhuma deste fork |
| `lj_vm_num2int_check`, `lj_vm_num2i64`, `lj_vm_num2u64`, `lj_vm_tobit` | `ld.lld: undefined hidden symbol: lj_vm_num2i64` (e mais três) | as quatro funções na seção nova "number conversion functions" |
| `asm_tail_prep(ASMState *)` | `too many arguments to function call, expected single argument 'as', have 2` | assinatura de hoje, `(as, lnk)`, com `UNUSED(lnk)`: a saída cabe sempre num `B` |
| `asm_head_side_base(as, irp, allow)` devolvendo `RegSet` | `too few arguments to function call, expected 3, have 2` | assinatura de hoje, `(as, irp)` devolvendo `Reg` |
| `ccall_classify_struct()` definida **depois** de `ccall_set_args()` | `call to undeclared function 'ccall_classify_struct'` | a função foi movida para antes de `ccall_set_args()`, que é onde as macros a expandem |
| `__clear_cache()` no caminho genérico de `lj_mcode_sync` | `call to undeclared function '__clear_cache'` no clang | `__builtin___clear_cache`, que é o que a libgcc chama e o clang declara |
| ABI `lp64d` exigindo `_ABILP64` **e** `_LOONGARCH_SIM` | `#error "Only LOONGARCH lp64d ABI is supported"` com o toolchain do clang | aceita `_LOONGARCH_SIM == _ABILP64` (GCC) **ou** `__loongarch_lp64 && __loongarch_double_float` (clang), rejeitando só o que o toolchain declara diferente |
| `LUAJIT_ARCH_LOONGARCH64` numerado 8 | colidiria com `LUAJIT_ARCH_RISCV64` | **10**, depois de `S390X` 9 |

O `lj_vm_num2u64` merece uma linha própria: o LoongArch **não tem** conversão
`double → uint64` (`ftintrz.lu.d` não existe; o RISC-V tem `fcvt.lu.d`). De 2^63
para cima o código subtrai 2^63, converte com sinal e liga o bit 63 — a mesma
semântica do caminho do RISC-V, escrita à mão.

O que ficou **como estava**, sem tocar: `luajit.h`/`jit.version`, as referências
de release, o `BCDUMP_VERSION`, e todo o código das arquiteturas que já existiam
— as guardas `#if` que mudaram foram ampliadas, nunca estreitadas.

## 3. O que a árvore de testes obriga (e por que trixie)

O porte não traz caso de FFI para a ABI; ele é provado pela sonda que já existe:
`make ffiabi` (`test/tools/ffi/{run.sh,abi.c,abi.lua}`) compila a metade C com o
**mesmo cross compiler do build** e roda a metade Lua sob o **mesmo emulador**,
com 16 verificações: dez inteiros `long`, dez negativos, inteiros e dobros
alternados, estreitos com e sem sinal, struct de 8 bytes por valor, struct de 32
bytes (**por referência**), struct mista (64/32/8 bits), três retornos por valor
(8 bytes, dois dobros, 32 bytes por referência), três grupos de varargs e dois
callbacks. É exatamente a metade da ABI que o porte implementa em
`lj_ccall.c`/`lj_ccallback.c`.

A entrada da matriz é **a única que roda em `debian:trixie`**: o
`gcc-loongarch64-linux-gnu` entrou no archive depois do `bookworm`, e o
`qemu-user-static` do trixie traz o `qemu-loongarch64-static`. As outras quatro
entradas continuam em `bookworm`, agora dito na matriz (o `container` passou a
ser `${{ matrix.container }}`) em vez de no cabeçalho do job.

## 4. A prova nesta máquina, e o limite dela

Sem emulador loongarch64 e sem o toolchain oficial disponíveis aqui, a prova
local é de **construção**, e está dita com esse escopo:

| prova | resultado |
|---|---|
| construção cruzada (`zig cc -target loongarch64-linux-musl`, estática) | `OK Successfully built LuaJIT`; `readelf -h` → `ELF64`, `2's complement, little endian`, `Machine: LoongArch`, `EXEC` |
| `make smoke` (novo alvo do `compat`) | sonda de fumaça do alvo, com uma linha `step:` antes de cada etapa; é o que diz *onde* um binário novo morre, e nasceu deste porte |
| `make la64vm` (novo alvo do `compat`) | DynASM + `buildvm` de **host** geram a VM do alvo no x86-64: **3 338 linhas** de `lj_vm.S`, 174 de `vmdef.lua` |
| `make rv64vm s390xvm` (controle) | continuam montando: 3 959 e 3 301 linhas |
| x86-64 | **834 testes, 826 passando, 0 falhando, 8 pulados**; `make ffiabi` 16/16; `make compat` inteiro verde |
| `make inventory` / `readme` | 89 checks (61 OK, 6 partial, 22 absent); nada de arquitetura entra nessa matriz, e ela não mudou |

O que **não** foi provado aqui, e por que: a suíte sob `qemu-loongarch64` e a
sonda de ABI rodando de verdade — as duas coisas que só dizem se o **código
gerado** está certo. Este ambiente não tem `qemu-loongarch64` (o `apt` não tem
rede nem permissão, e os binários de release do `multiarch/qemu-user-static`
moram em `release-assets.githubusercontent.com`, fora dos hosts alcançáveis) nem
o `gcc-loongarch64-linux-gnu`. Quem diz isso é o CI, na entrada nova da matriz; a
condição de fechamento do item é o job verde com o número de testes na anotação.

## 4b. O defeito que o CI do porte achou (DEBT-068)

A primeira corrida do job `flags` com o porte na árvore passou a falhar de forma
intermitente ao carregar `test/cases/regression/22_arm64_int_aload_fp.lua`, com
`undefined label '_'` numa linha que **não tem `goto`**. Não é do porte: é do
`parse_for_iter()` e só existe com `LUAJIT_ENABLE_LUA55COMPAT`. Medido: **4117
de 20 000** cargas do arquivo falham com a flag e **0** sem ela; a causa é a
ordem de avaliação de `ls->vstack[var_new(...)].info |= VSTACK_RO`, com a
`var_new()` realocando o vetor por dentro. Está registrado no catálogo como
**DEBT-068**, com a sonda `test/tools/parse/vstack_ro.lua` (`make vstackro`,
dentro do `compat` e do job das flags): **388 de 2000** cargas antes da
correção, **0** depois.

Fica aqui porque é o argumento a favor do job: o defeito existia desde a etapa 7
e nenhuma das cinco arquiteturas o mostrou em quatro anos de suíte — ele apareceu
quando um alvo novo fez o CI rodar o job das flags no mesmo commit duas vezes.

## 5. O que fica em aberto

1. **Windows x64** continua sem runner, como já estava declarado no DEBT-063.
2. **Lasx/LSX**: o porte não usa as extensões SIMD do alvo (`__loongarch_sx`);
   `jit_cpudetect()` entra no caso "sem features opcionais", e o comentário diz
   isso — não é omissão silenciosa.
3. **`BC_IDIVVN/NV/VV` sem caminho rápido**: igual ao RISC-V e ao s390x. Se
   algum dia houver caminho inteiro na arquitetura, é aqui que ele entra.
4. **O `Zba`/`Zbb` do RISC-V tem par no LoongArch?** Não medido, e não é
   requisito: a lista de features opcionais do alvo ficou vazia e declarada.

## 6. A hipótese do emulador, testada (dez/2026)

A queda do `parse` no convidado loongarch64 — `loadfile("test/tools/smoke.lua")`
com `uncaught target signal 11` — tinha uma explicação alternativa antes de
qualquer suspeita no porte: o emulador da biblioteca central é distribuído
**empacotado com UPX**, e um binário descomprimido em memória por um stub de
terceiros é um lugar razoável para procurar corrupção.

A hipótese foi fechada com duas medidas, não com argumento.

### 6.1 A forma do emulador não muda nada

O `qemu-loongarch64-static.upx` 7.2 da biblioteca
(`sha256 1ede551e…38cf85`, 1 483 544 B, pacote Debian
`1:7.2+dfsg-7+deb12u18+b3`) foi descomprimido com o `upx` 5.3.1 da biblioteca
(`sha256 8cdbad93…af1e1`, 650 584 B) para 10 115 216 B
(`sha256 bd9a5146…cd10d`). As duas formas relatam a mesma versão:

```
qemu-loongarch64 version 7.2.22 (Debian 1:7.2+dfsg-7+deb12u18+b3)   comprimido
qemu-loongarch64 version 7.2.22 (Debian 1:7.2+dfsg-7+deb12u18+b3)   descomprimido
```

O que roda no alvo, roda igual nas duas formas; o que não roda, não roda igual
nas duas formas — as saídas são **byte a byte idênticas** nos quatro pares:

| sonda | comprimido | descomprimido |
|---|---|---|
| C trivial `int main(){return 42;}` (zig, musl, estático) | exit 42 | exit 42 |
| C com `printf` (zig, musl, estático) | SIGILL | SIGILL |
| LuaJIT do porte (`zig cc -target loongarch64-linux-musl -static`) | SIGILL | SIGILL |
| `loadfile` de `test/tools/smoke.lua` no mesmo LuaJIT | SIGILL | SIGILL |

Um stub de descompressão que corrompesse o emulador não produziria o mesmo
`SIGILL` no mesmo ponto; e o emulador que reproduz a queda no CI é outro —
`apt-get install qemu-user-static` no `debian:trixie`, **sem UPX no caminho**
(o passo de diagnóstico publica agora nome e versão do pacote em cada run).
A hipótese está eliminada: **a queda é do porte, não da forma do binário**.

### 6.2 O 7.2 não serve para exercitar o parser

O 7.2 é o primeiro QEMU com loongarch64 e não executa binários reais da
arquitetura: código sem libc roda, e qualquer programa que entre na libc
morre com `uncaught target signal 4 (Illegal instruction)` — inclusive um
`printf`. Isso vale para as duas formas, então a comparação de 6.1 é sólida,
mas o 7.2 **não** é um banco de provas do parser. Quando a loongarch64 da
biblioteca 11.1.4 chegar (`…/qemu-user-static/11.1.4/`), a mesma tabela é
repetida nas duas formas e é ela que passa a valer para o convidado.

### 6.3 Reproduzir o alvo no sandbox, sem compilador cruzado

Não há `gcc-loongarch64-linux-gnu` fora do contêiner trixie, mas há `zig`, e
ele basta para exercitar o código do alvo localmente:

```sh
printf '#!/bin/sh\nexec zig cc -target loongarch64-linux-musl "$@"\n' > /tmp/loong-cc
chmod +x /tmp/loong-cc
make -j4 CC=/tmp/loong-cc HOST_CC=gcc TARGET_SYS=Linux TARGET_STRIP=: \
     TARGET_FLAGS="-static" XCFLAGS="-DLUAJIT_NO_UNWIND"
```

O `XCFLAGS=-DLUAJIT_NO_UNWIND` não é enfeite: sem ele o `ld.lld` do zig para no
`_Unwind_RaiseException` e no `__deregister_frame`, porque o musl não traz o
`libgcc_eh` que o `LUAJIT_UNWIND_EXTERNAL` espera. Com ele o build fecha
(`Successfully built LuaJIT 2.1`) e o binário estático é o que a tabela de 6.1
usa como sonda do alvo.

## 7. A queda do `parse` era a conversão `double -> int32_t` (dez/2026)

O convidado loongarch64 abortava ao carregar `test/tools/smoke.lua`,
`test/harness.lua` e `test/tools/ffi/abi.lua`. O sintoma dividia-se entre
`uncaught target signal 11` e laço infinito, e a primeira pergunta — “é o
emulador?” — está fechada na §6.

### 7.1 O caso mínimo tem uma linha

```
local x = 1.5
```

`loadstring` do mesmo texto **também trava**, e é isso que localiza o defeito
no **parser**, não no interpretador. Passam: `print(1.5)`, `local x = 1.5
print(x)`, `local x = 1.5 return x`, `x = 1.5`, `local x, y = 1.5, 2`,
`local t = {1.5, 2}` e `local x = 1` (que nem chega na tabela de constantes,
porque `1` cabe em `BC_KSHORT`). Falham: `local x = 1.5`, `local x = 0.5`,
`local x = 2.5`, `local x = 1.5 + 0`, `do local x = 1.5 end`, `local x = 1.5
local y = 2` e `local x, y = 1.5, 2.5` — todos com **constante fracionária
na tabela de constantes**.

### 7.2 O rastro, medido no convidado

O `qemu` perde o log de `-d in_asm` quando o processo é morto e o `gdb` do
host não entende a arquitetura, então o parser ganhou um trace que escreve
direto no descritor 2 (`-DLUAJIT_PARSE_TRACE`, §7.3). O rastro do caso que
cai, comparado com o do caso que passa:

```
cai:  PA:chunk PL:lhs PL:expr ET:in ET:knum CN:set NK:rehash NK:in ... (gira)
ok:   PA:chunk PL:lhs PL:expr ET:in ET:knum CN:set NK:free CN:new ET:ins ...
```

A queda é dentro de `lj_tab_set`, na primeira inserção da `kt`. As marcas com
valor fecharam a cadeia:

| marca | convidado | host |
|---|---|---|
| `NK:hmask` / `NK:occ` / `NK:keyed` / `NK:top` | `1` / `2` / `2` / `2` | `1` / `2` / `2` / `2` |
| `CH:total` (o `counthash`) | `2` | `2` |
| `CI:ok` / `CI:i64` (o `countint`) | `1` / `8000000000000000` | `0` / `8000000080000000` |
| `RH:total` / `RH:hbits` / `RS:hsize` | `2` / `1` / `2` | `3` / `2` / `4` |
| `NV:1.5` / `NV:2.0` / `NV:0.5` | `8000000000000000` / `2` / `8000000000000000` | `8000000080000000` / `2` / `8000000080000000` |

A tabela está cheia (dois nós ocupados, nenhum livre), o `counthash` conta os
dois corretamente e, mesmo assim, o `total` do rehash sai **2** em vez de 3: o
`countint` da chave que está sendo inserida descontou uma chave que não existe.
Ele desconta porque `1.5` “cabe na faixa” — e cabe porque o valor de falha da
conversão perdeu a metade baixa.

### 7.3 A causa e a correção

`lj_obj.h` documenta `lj_vm_num2int_check()` como “o `int32_t` convertido em
caso de sucesso, `0x8000000080000000` em caso de falha”, e `lj_num2int_cond()`
decide a validade com `(uint32_t)i64 < LJ_MAX_ASIZE`. As duas metades têm
função: a **baixa** é o que reprova a conversão. O porte devolvia
`0x8000000000000000`, com os 32 bits baixos zerados, então toda chave não
inteira passava pelo teste.

```diff
   |  bcnez FCC0, >1
-  |  addi.d CRET1, r0, 1		// Fora de faixa: 0x8000000000000000.
-  |  slli.d CRET1, CRET1, 63
+  |  addi.d CRET1, r0, 1
+  |  slli.d CRET1, CRET1, 63
+  |  addi.d TMP0, r0, 1
+  |  slli.d TMP0, TMP0, 31
+  |  or CRET1, CRET1, TMP0
```

O `arm64` e o `mips` já construíam o valor completo; o `riscv64` também. A
sonda que fica é `test/tools/tab/num2int.lua` (`make num2int`, dentro do
`compat`): mede o efeito, e não o registrador.

### 7.4 O que o trace custa e por que ele fica

`-DLUAJIT_PARSE_TRACE` não muda o código gerado sem a flag (as macros são
vazias) e é a única forma de olhar um alvo em que não há depurador. Ele foi
decisivo aqui: sem o rastro, o sintoma era “signal 11”; com ele, a diferença
entre um `movgr2gr` e um `or` de uma constante.

## 8. O que ficou: 817 testes, 705 passam, 50 falham (dez/2026)

Com o DEBT-069 corrigido o convidado deixou de morrer no `parse` e a suíte
passou a rodar. O número do run `52591900984`:

```
817 tests, 705 passed, 50 failed, 62 skipped (on+off)
```

O smoke passa (`hello`, `versao`, `parse smoke/abi/harness/run`, longas,
`ffi`) e o job falha mais adiante, com 50 falhas concentradas em seis
arquivos: `53_ipairs.lua`, `54_tbc.lua`, `55_table_create.lua`,
`ext_bclist.lua`, `ext_jit_prngstate.lua` e `ext_lua_hashstring.lua`.

### 8.1 O `PANIC` que aparecia antes delas

O primeiro deles não era uma falha de teste e sim um `PANIC: unprotected error
in call to Lua API`: um erro levantado **de dentro de função Lua chamada a
partir de C** não era apanhado pelo `pcall`.

```lua
local t = setmetatable({}, {__index = function() error("boom") end})
print(pcall(table.unpack, t, 1, 1))   -- PANIC no convidado; "false boom" no host
```

É o **unwind externo** (`LUAJIT_UNWIND_EXTERNAL`, o caminho do `libgcc`). Com
`-DLUAJIT_NO_UNWIND` — o unwind interno que o LuaJIT já usa em iOS e nas
consoles — o `PANIC` desaparece e a suíte sobe de 692 para 705 aprovados. Foi
contorno de duas rodadas, até a causa aparecer na etapa 34 (§9.2): o FDE do
`.eh_frame` da VM saía sem `DW_CFA_def_cfa_offset`. Com a correção o job voltou
ao caminho padrão, sem a flag, e fechou verde.

### 8.2 O que os 50 casos têm em comum

Ainda não medido caso a caso — o que se sabe é que eles **não** dependem do
caminho de erro (com o unwind interno continuam falhando) e que `52_table.lua`,
que travava, passou a terminar. A próxima rodada começa pela mensagem de cada
um, que o passo `Diagnose the failing cases` publica.

## 9. O convidado fecha verde: 822 testes, 734 passam, 0 falham (dez/2026)

A etapa 34 fechou as falhas do convidado uma a uma, cada uma com caso mínimo e
contraprova própria. O placar local (QEMU 11.1.4 sem compressão, `musl` estático,
`-DLUAJIT_NO_UNWIND`):

```
822 tests, 734 passed, 0 failed, 88 skipped (on+off)      convidado
834 tests, 826 passed, 0 failed, 8 skipped (on+off)       host, make compat
```

No CI (`qemu-loongarch64` 10.0.13, gcc `loongarch64-linux-gnu`, glibc,
`-DLUAJIT_NO_UNWIND`), o run **`52599084295`**, commit `8c0fc26`, fecha **verde**:

```
834 tests, 772 passed, 0 failed, 62 skipped (on+off)
loongarch64 job: success
```

Dos 62 pulos, 8 são os do back-end arm64; os outros 54 **não** eram "os de
sempre" — eram a superfície de 5.2 compilada fora do alvo, medida na §9.3. O degrau anterior, run `52597908747` (commit `88a294d`, antes da
correção do `vm_ffi_call`), mostra o quanto o último defeito custava:

```
817 tests, 754 passed, 1 failed, 62 skipped (on+off)
```

isto é, o `19_ffi_call_abi` morria antes do primeiro teste e levava junto os 17
testes seguintes daquele arquivo.

### 9.1 As três causas que sobravam

1. **O `ceil`/`floor` perdia o sinal do zero no traço** (`regression/13`). Não
   era o `vm_round_hf` do `.dasc` — uma reescrita dele não mudou nenhuma saída,
   e o arquivo foi restaurado. Era o `LJ_FPRND_NARROW` de `src/lj_arch.h`
   listando só `arm64` e `riscv64` como alvos que **não** estreitam o resultado
   de `math.floor`/`ceil`/`trunc` para inteiro: o macro `math_round` do
   loongarch64 (`vm_loongarch64.dasc:1520`) termina em `b ->fff_resn` e devolve
   número, então o alvo é do lado 0. É a mesma família do DEBT-054.
2. **`19_ffi_call_abi` morria em `signal 11`** e levava junto todos os casos
   seguintes. O `->vm_ffi_call` copiava oito vezes demais os argumentos de pilha
   (`nsp` já está em bytes) e o estouro caía em cima do `CCState`/`r23`/`ra`
   que ele mesmo acabara de gravar. DEBT-071.
3. **`ext_thread_exdata` falhava em dois casos** por um motivo do *banco de
   provas*, não do alvo: o binário estático não exporta os próprios símbolos
   para o `dlsym`, e o caso cria um segundo `lua_State` a partir do C do
   binário. Agora existe a sonda `exe_symbols` no `run.lua` e o caso é
   **pulado com a razão** nesse build; nos builds compartilhados (todos os do
   CI e da release) ele roda inteiro.

### 9.2 O `PANIC` do unwind externo era o CFA do `.eh_frame` (DEBT-070)

O último item aberto do alvo caiu junto, e a causa não era a que a §8.1
suspeitava (`EHRETREG`/`EHRAREG`, que estão certos). O `.eh_frame` da VM saía
**sem `DW_CFA_def_cfa_offset`**: o CFA ficava `sp + 0` em vez de
`sp + CFRAME_SIZE`, e todas as regras de registro do mesmo FDE (`ra`, `fp`,
`r23`-`r31`, `f24`-`f31`) contam a partir dele. O desenrolador lia os salvos
200 bytes abaixo do lugar certo — dentro do frame do chamador — e o
`lj_err_unwind_dwarf`, que faz `cf = _Unwind_GetCFA(ctx)` e
`L = cframe_L(cf)`, não achava `CFrame` nenhum. O `.debug_frame`, que só serve a
depurador, sempre esteve certo: o porte perdeu a linha no bloco do `.eh_frame`.

No mesmo lugar havia um segundo defeito: o FDE de `lj_vm_ffi_call` usava as
regras do frame da VM, e aquela função não tem frame de VM (ela guarda o `sp`
de entrada em `r23`, com `ra` em `-8` e `r23` em `-16`). Passou a declarar o CFA
como `r23`, a mesma forma do `riscv64` com `x18`.

Com isso o job voltou ao unwind externo, **sem** `-DLUAJIT_NO_UNWIND`, e o run
`52606406279` fecha verde:

```
834 tests, 772 passed, 0 failed, 62 skipped (on+off)
loongarch64 job: success   (caminho padrao, libgcc)
```

O caso que fica é `test/cases/regression/23_c_pcall_unwind.lua`, que mede o
contrato nos dois caminhos de unwind. Com isso o alvo está **verde no build
padrão**, que é a condição que a fila põe para a release do porte.

### 9.3 Os 54 pulos que não eram "os de sempre" (DEBT-072)

Fechar o DEBT-070 deixou a suíte do alvo verde com 62 pulos, e o verde escondia
duas coisas diferentes. Oito são legítimos — o caso do back-end arm64 pula em
qualquer alvo que não seja arm64. Os outros 54 saíam com o motivo
*"`LUAJIT_DISABLE_LUA52META` removes `__len`/`__pairs`/`__ipairs`"* num job que
**não passa flag nenhuma**: era o **porte** que não tinha a superfície.

O upstream tem um interruptor só (`LUAJIT_ENABLE_LUA52COMPAT` → `LJ_52`); este
fork o partiu em `LJ_52LIB`, `LJ_52META` (ligado por padrão) e `LJ_52` (opt-in,
para o resto). O `.dasc` importado manteve os sete `#if LJ_52` do texto de
origem, que aqui são 0 no build padrão, e com eles caíram o teste de metatabela
do `BC_LEN`, o protocolo de repetição do `->vmeta_len` e as guardas dos caminhos
rápidos de `ipairs`/`pairs`. A sonda do `harness` mede
`#setmetatable({}, {__len = function() return 7 end}) == 7`, recebia **0** e
mandava 27 testes × dois modos para o pulo. O `riscv64` usa `LJ_52META` nos
mesmos sete lugares: a divergência é do import, não do desenho.

Os sete sítios viraram `LJ_52META` e o `lj_BC_LEN` do alvo passa de 100 para
**124 bytes** no `lj_vm.S` gerado pelo `vmcheck.sh`. A sonda que fecha o buraco
é de processo, não de código: os jobs que não passam flag (`multiarch` e o
`x86-64` do `ci`) agora **falham** quando aparece um ` # SKIP ` citando um
`LUAJIT_DISABLE_*`, porque o motivo do pulo já sabia distinguir as duas coisas e
ninguém conferia.

O run `52610244518` fecha o alvo em **842 testes, 834 passam, 0 falham, 8
pulos** — o mesmo placar do build nativo, e os oito pulos são os do back-end
arm64. O run anterior do mesmo job, `52607250182`, era `842/780/0/62`: os 54
pulos eram esta superfície.
