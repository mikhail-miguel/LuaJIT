# 8 — Evidência da etapa 8 (correção do DEBT-053 e nomenclatura de release)

Registro de medição, não de opinião. Cada linha abaixo foi produzida por um
comando executado nesta árvore (x86-64, `make -j8`, `src/luajit`), e os passos
de reprodução estão na seção 9. Quando algo não foi verificado, está dito.

A etapa 8 não acrescenta compatibilidade: ela **fecha o defeito crítico**
registrado na etapa 7 (DEBT-053) e troca a nomenclatura de release. Por isso a
matriz de conformidade não muda (seção 5) e o "grau" declarado no título
continua **parcial**.

## 1. O defeito, como estava

Três programas, os três do registro do DEBT-053, rodados no binário do `HEAD`
antes desta etapa (`5d04efe`, árvore `compat-7`):

| programa | JIT ligado (antes) | JIT desligado |
|----------|--------------------|---------------|
| `for i = 1, 100 do local x <close> = nil end` | **SIGSEGV**, rc 139 | completa |
| objeto reutilizado, `__close` contando | `s = 14` (esperado 100), `closes = 100` | `100`/`100` |
| objeto novo por iteração | **266** iterações (esperado 100) | 100 |

O `make asan` do mesmo commit dava `SEGV on unknown address`, leitura de
endereço alto, com `_Unwind_RaiseException` na pilha — o mesmo caminho do
relatório da etapa 7.

## 2. A causa, medida (e não a hipótese da etapa 7)

A hipótese registrada no catálogo era que o *unwinding* fechasse variáveis
pendentes no meio de uma moldura **viva**. A instrumentação (temporária, não
commitada) mostrou que o *unwinding* não tinha culpa: a pilha já estava
corrompida **antes** do aborto do traço.

Sequência impressa no binário instrumentado, para
`for i = 1, 100 do local x <close> = nil end`:

```
HOT op=57 base=10 top=15          <- vm_hotloop: top = base + framesize (5)
TRACEINS op=82 base=10 top=15
TRACEINS op=46 base=10 top=15     <- KPRI (x = nil), gravado
REC op=46 idx=5 maxslot=4
REC end op=46 base=10 top=15
DCALL op_prev=... base=10 top=9    <- !!! despacho de CHAMADA no lugar do TBC
TRACEINS op=107 base=10 top=9      <- o gravador registra "TBC"
REC op=107 idx=6 maxslot=5
ERRINFO e=7 base=10 top=9          <- lj_trace_err_info empilha em top=9 = base-1
UNW enter base=10 top=10 cf=... errcode=0
UNW cf=... nres=-72 frame=9 type=0 <- moldura em base-1 já corrompida
BACKTRACE
```

Dois fatos:

1. No lugar do `TBCopen` esperado aparece um **despacho de chamada**
   (`lj_dispatch_call`), que monta `L->top = L->base - 1` (`top=9` com
   `base=10`).
2. O objeto de erro do aborto (`lj_trace_err_info` faz
   `setintV(J->L->top++, e)`) é escrito em `base-1`, que sob `LJ_FR2` é **a
   palavra de moldura** (`func` em `base-2`, `PC/delta/ft` em `base-1`).

O `backtrace` do sinal resolveu, com `addr2line -i -e src/luajit` (build com
`-g -O0 -no-pie`, `TARGET_STRIP=:`), para:

```
err_unwind                      src/lj_err.c:145   (frame_prevl -> frame_pc(frame)[-1])
lj_err_unwind_dwarf             src/lj_err.c:462
_Unwind_RaiseException          libgcc_s
err_raise_ext                   src/lj_err.c:773
lj_err_throw                    src/lj_err.c:797
lj_record_ins                   src/lj_record.c (caso BC_TBC -> lj_trace_err_info)
trace_state / lj_vm_cpcall      src/lj_trace.c
lj_trace_ins                    src/lj_trace.c:783
lj_dispatch_call                src/lj_dispatch.c:507
```

Isto é: `frame_prevl` de uma moldura cujo PC já era o **inteiro 7** (o erro
empilhado) lê `frame_pc(frame)[-1]` num endereço inválido — o SIGSEGV.

Por que o `TBC` virou chamada: `BC_TBC` tinha sido **acrescentado no fim** de
`BCDEF` (`src/lj_bc.h`), isto é, acima de `BC_FUNCF`. O despachante separa as
tabelas em `GG_LEN_SDISP == BC_FUNCF` (`src/lj_dispatch.h`): todo opcode a
partir de `BC_FUNCF` é tratado como entrada de **chamada** e não tem casa
própria na tabela estática. Durante a gravação, `->vm_record`
(`src/vm_x64.dasc`) redespacha por

```
jmp aword [DISPATCH+OP*8+GG_DISP2STATIC]     // disp[GG_LEN_DDISP + op]
```

e para `op = 107` (`BC_TBC`) esse índice caía **fora** de
`global_State.dispatch`. O que estava em memória ali se comportava como
despacho de chamada — daí `top = base - 1` e o resto.

O defeito, portanto, não era do mecanismo de `<close>`: qualquer opcode de
instrução colocado acima de `BC_FUNCF` teria o mesmo destino, e só aparecia com
o JIT ligado porque é o **modo de gravação** que usa o redespacho estático.
Interpretado, `disp[107]` recebe `makeasmfunc(lj_bc_ofs[107])` (a tabela de
chamadas) e o `TBC` roda certo — o que explica por que `jit.off()` sempre deu o
resultado correto.

## 3. A correção

Movimento de uma entrada em `src/lj_bc.h`: `_(TBC, base, ___, str, ___)`
passou para **antes** do bloco "Function headers", com o comentário que explica
por que não pode voltar, mais
`LJ_STATIC_ASSERT((int)BC_TBC < (int)BC_FUNCF);`.

| item | antes | depois |
|------|-------|--------|
| `BC_TBC` | 107 | **99** |
| `BC_FUNCF` … `BC_FUNCCW` | 99 … 106 | **100 … 107** |
| `BC__MAX` | 108 | 108 (inalterado) |
| `GG_LEN_SDISP` | 99 | 100 (agora cobre o `TBC`) |
| `BCDUMP_VERSION` | 0x80 | **0x81** |

Nada do caminho interpretado mudou: semântica de `<close>`, ordem de
fechamento, `__close` com o objeto de erro pendente, `<const>` — tudo o que
`test/cases/54_tbc.lua` fixa continua valendo, e o arquivo passa nos dois modos.

### 3.1 A versão do dump tinha de subir

`src/lj_bcdump.h` já manda subir o último byte a cada mudança na tabela de
opcodes (foi o que a etapa 6d fez no DEBT-001). A prova de que aqui não é
cosmético: um dump **0x80** que contenha um `<close>` carrega no `compat-7` e,
com o byte de versão forjado para 0x81 (isto é, o que aconteceria **sem** o
bump), é aceito pela árvore corrigida e **derruba o processo**:

```
$ ./src/luajit /tmp/fxforge.lua          # dump 0x80, byte 4 trocado para 0x81
load -> function: 0x7fa64c5e6c50        nil
Segmentation fault (rc 139)
```

Com o bump, o mesmo dump é recusado com a mensagem que nomeia o chunk:

```
$ ./src/luajit /tmp/fxcheck2.lua
...: fx80: cannot load incompatible bytecode
```

O dump 0x80 completo (94 bytes) virou *fixture* de
`test/cases/regression/08_bcdump.lua` (`DUMP_FORK_0x80_WITH_TBC`), ao lado das
duas fixtures de 0x02 que já existiam. Ele foi gerado pela árvore do `5d04efe`
com o chunk:

```lua
return function(a)
  local x <close> = a
  return 1
end
```

## 4. Cobertura de regressão

`test/cases/regression/11_close_jit.lua` — 8 testes, rodados nos dois modos
pelo `test/run.lua` (16 execuções):

| teste | fixa |
|-------|------|
| `<close>` com `nil` em laço quente | completa, contagem exata |
| `false` não é fechável | contagem exata, nenhum `__close` |
| objeto reutilizado | 100 iterações **e** 100 fechamentos, erro `nil` |
| objeto novo por iteração | 100/100 (era 266) |
| `<close>` na **função chamada** em laço quente | 100 fechamentos, soma exata |
| ordem de fechamento no laço | `body b a` em todas as iterações |
| erro pendente no laço quente | `__close` recebe `"boom"`, 100 fechamentos |
| gravador depois do traço abortado | laço numérico posterior exato (500500) |

Contraprova, para o caso não ser decorativo: com a árvore anterior (`HEAD`
`5d04efe`, `BC_TBC` = 107) o mesmo arquivo **derruba o runner**:

```
$ ./src/luajit test/run.lua test/cases/regression/11_close_jit.lua
Segmentation fault        (rc 139)
```

e na árvore corrigida dá `16 tests, 16 passed`.

O `test/tools/bench.lua` voltou a medir a carga de `<close>` com o JIT no modo
que o chamador escolheu (antes forçava `jit.off()`, com o motivo escrito no
arquivo); o comentário foi atualizado para o motivo novo: o traço **aborta** no
`BC_TBC` e o resto roda interpretado, mas o caminho medido agora inclui o
aborto, que é o que o defeito corrompia.

## 5. Suíte, flags, sanitizador, matriz e catálogo depois da correção

Tudo medido nesta árvore, com `make clean` entre builds de flag diferente
(a flag não invalida objeto).

| build | execuções | passam | falham | pulos |
|-------|-----------|--------|--------|-------|
| padrão | 524 | 524 | 0 | 0 |
| `LUAJIT_DISABLE_LUA52LIB` | 524 | 486 | 0 | 38 |
| `LUAJIT_DISABLE_LUA52META` | 524 | 492 | 0 | 32 |
| `LUAJIT_DISABLE_LUA54LIB` | 524 | 492 | 0 | 32 |
| `LUAJIT_ENABLE_LUA55COMPAT` | 524 | 522 | 0 | 2 |
| `LUAJIT_ENABLE_GC64` | 524 | 524 | 0 | 0 |
| `make asan` (`ldd` mostra `libasan`) | 524 | 524 | 0 | 0 |

A contagem subiu de 504 para 524 execuções: +16 dos 8 testes novos de
`11_close_jit.lua` e +4 dos 2 testes novos de `08_bcdump.lua`, cada um rodando
com JIT ligado e desligado.

`make inventory` → **87 verificações: 54 OK, 8 parciais, 25 ausentes**, o mesmo
resultado da etapa 7 (a matriz não muda: esta etapa corrige um defeito, não
acrescenta conformidade). O arquivo gerado saiu byte a byte igual ao commitado.

Catálogo (`docs/audit/technical-debt.md`), recontado pelo mesmo parse da etapa
6c: **53 itens, 42 abertos, 11 fechados** (era 43/10). Os dois itens de
criticidade crítica do catálogo estão fechados (DEBT-001 na 6d, DEBT-053 na 8):
**nenhum item crítico aberto**. Prioridade P1: 10 itens, 9 abertos.

## 6. `make bench`: antes e depois

Mediana de 5 execuções de `test/tools/bench.lua --repeat=5`, alternando as duas
árvores (A = `HEAD` `5d04efe`, árvore `compat-7`; B = esta árvore), cada uma com
o seu próprio arquivo de benchmark:

| carga | A (ms) | B (ms) | B/A |
|-------|--------|--------|-----|
| numeric loop | 13,56 | 13,58 | 1,001 |
| pairs on plain table | 3,29 | 3,34 | 1,015 |
| function calls | 2,39 | 2,39 | 1,000 |
| string concat buffer | 17,95 | 17,94 | 1,000 |
| string.format %d | 17,43 | 17,41 | 0,999 |
| math.random(1,100) loop | 4,33 | 4,29 | 0,989 |
| integer division `//` | 1,28 | 1,28 | 1,002 |
| compile small chunk | 6,56 | 6,57 | 1,001 |
| numeric for, interpreter | 1,18 | 1,18 | 0,998 |
| **close per iteration** | 0,52 | 0,58 | 1,109 |

Leitura: nenhuma carga se move fora do ruído (0,99–1,02); o custo de despacho
não mudou, o que era o risco de mexer na tabela de opcodes. A carga de
`<close>` **não é comparável** entre as colunas: em A ela rodava com `jit.off()`
forçado, em B roda com o JIT ligado (traço abortado no `BC_TBC`). Medida
isolada, mesma árvore, mesma carga (melhor de 5, 2·10⁴ iterações):

| modo | tempo |
|------|-------|
| JIT ligado (novo padrão da carga) | 0,6 ms |
| `-joff` | 0,5 ms |

A diferença de ~0,1 ms é o aborto do traço, que acontece uma vez por região
quente; numa carga de 0,5 ms ela é da ordem do ruído da própria carga.

## 7. Nomenclatura de release e a ordem das versões Debian

Esta etapa troca a nomenclatura (três blocos: versão base do LuaJIT,
referência de compatibilidade, versão deste projeto):

| | esquema antigo (até `compat-7`) | esquema atual |
|---|---|---|
| tag | `compat-7` | `v2.1-compat55-0.0.8` |
| título | `2.1-compat.7 — linguagem Lua 5.5` | `LuaJIT 2.1 compat55-0.0.8: compatibilidade parcial com Lua 5.5` |
| binário | `luajit-2.1-compat-7-linux-x86_64.tar.gz` | `luajit-2.1-compat55-0.0.8-linux-x86_64.tar.gz` |
| fonte | `luajit-2.1-compat-7-src.tar.gz` | `luajit-2.1-compat55-0.0.8-src.tar.gz` |
| pacote | `luajit_2.1.compat7-1_amd64.deb` | `luajit_2.1+compat55-0.0.8-1_amd64.deb` |

`*VERSION`, `jit.version` e `jit.version_num` **não** mudam: a identificação de
runtime continua LuaJIT 2.1; o que muda é o nome do artefato e o título.

A ordem das versões Debian foi verificada com `dpkg --compare-versions`, dentro
de `tools/packaging/check-deb-versions.sh` (script novo, rodável em qualquer
máquina com dpkg):

```
$ sh tools/packaging/check-deb-versions.sh
== base to fork: the distro package must be below both fork schemes
ok   2.1                        <  2.1.compat3b-1
ok   2.1                        <  2.1+compat55-0.0.1

== current scheme ascends with the project version
ok   2.1                        <  2.1+compat55-0.0.1
ok   2.1+compat55-0.0.1         <  2.1+compat55-0.0.2
...
ok   2.1+compat55-0.0.7         <  2.1+compat55-0.0.8

== the Debian revision sits above the bare project version
ok   2.1+compat55-0.0.8         <  2.1+compat55-0.0.8-1
ok   2.1+compat55-0.0.7         <  2.1+compat55-0.0.8-1

== declared deviation: the legacy scheme sorts *above* the current one
ok   2.1.compat7-1              >  2.1+compat55-0.0.8-1
ok   2.1                        <  2.1.compat7-1
```

O último bloco é um **desvio declarado**, não um erro de digitação:
`.` (0x2e) ordena acima de `+` (0x2b), então `2.1.compat7-1` é maior que
`2.1+compat55-0.0.8-1` para o dpkg. Consequência prática: instalar o pacote
novo por cima de um `2.1.compatN-1` é um *downgrade* para o dpkg e pede
`--force-downgrade` (ou remover o antigo antes). Não há til em nenhuma das duas
formas — um til ordenaria **abaixo** do que ele precede, que é exatamente o que
faria o fork perder para o pacote da distro. O nome do pacote é o mesmo
(`luajit`) nas duas formas, então não há `Provides`/`Replaces` e não há dois
pacotes convivendo.

## 8. O que esta etapa **não** cobre

* Nada foi medido em arm, arm64, ppc, mips ou x86 32 bits; a matriz de flags
  acima é x86-64. O job `multiarch` do CI executa a suíte nessas arquiteturas,
  mas os números por arquitetura não são legíveis fora do runner.
* A ordem de versões foi verificada com o `dpkg` desta máquina
  (`/usr/bin/dpkg`); ela é uma propriedade do algoritmo do dpkg, não da
  arquitetura, mas só esta implementação foi executada.
* O `gh release download` continua falhando neste ambiente (`EOF`), então a
  conferência dos anexos publicados é feita **dentro do workflow**, como nas
  etapas anteriores — não localmente.
* Dumps gravados por builds do fork anteriores à etapa 8 (`BCDUMP_VERSION`
  0x80) que contenham `<close>` passam a ser **recusados**; dumps sem `<close>`
  também são recusados, porque o byte de versão é global. Não existe caminho de
  migração: regerar o dump com a build nova é a única saída, e a mensagem diz
  qual chunk falhou.
* O DEBT-002 (a presença de `<close>` desliga a gravação de traço na função
  inteira) continua aberto: esta etapa corrige a corrupção, não o custo.

## 9. Como reproduzir

```sh
cd /home/user/LuaJIT

# 1. o defeito, na árvore corrigida: não deve haver crash
./src/luajit -e 'for i = 1, 100 do local x <close> = nil end print("ok")'

# 2. a regressão nova, nos dois modos
./src/luajit test/run.lua --filter=close_jit          # 16 execuções, verdes

# 3. a contraprova (falha por SIGSEGV com a tabela de opcodes anterior)
git stash push src/lj_bc.h && make -j8
./src/luajit test/run.lua --filter=close_jit          # Segmentation fault, rc 139
git stash pop && make -j8

# 4. suíte, matriz e catálogo
make test && make inventory

# 5. flags e sanitizador (make clean entre builds: a flag não invalida objeto)
for f in LUAJIT_DISABLE_LUA52LIB LUAJIT_DISABLE_LUA52META \
         LUAJIT_DISABLE_LUA54LIB LUAJIT_ENABLE_LUA55COMPAT; do
  make clean && make -j8 XCFLAGS=-D$f && ./src/luajit test/run.lua | tail -1
done
make clean && make -j8 XCFLAGS=-DLUAJIT_ENABLE_GC64 && ./src/luajit test/run.lua | tail -1
make clean && make -j8 asan && ldd src/luajit | grep -c libasan && ./src/luajit test/run.lua | tail -1
make clean && make -j8

# 6. bench (A/B, duas árvores alternadas)
make bench

# 7. ordem das versões Debian
sh tools/packaging/check-deb-versions.sh

# 8. dump com <close>: recusa do dump antigo e round-trip do atual
./src/luajit test/run.lua --filter=bcdump              # 14 execuções, verdes
```
