# LuaJIT 2.1 compat55-0.0.21: compatibilidade parcial com Lua 5.5

Vigésima primeira release de compatibilidade deste fork. **Uma mudança de
comportamento:** passa a existir a biblioteca `thread` com `thread.exdata` e
`thread.exdata2`, e as quatro funções de API C correspondentes
(`lua_getexdata`/`lua_setexdata`, `lua_getexdata2`/`lua_setexdata2`). É
**extensão de fork** (o Lua de referência não tem `thread`), então a matriz
**não** muda (ADR-046). Quem só escreve Lua e não pede a biblioteca não vê
diferença nenhuma; quem embute o LuaJIT em C ganha duas janelas por thread.

* Tag: `v2.1-compat55-0.0.21` — âncora dos artefatos desta página.
* **Commit exato da base herdada do LuaJIT: `b82d612`** (`v2.1`, intocada).
  Todo o trabalho está em `v2.1-compat55`; a diferença entre as duas é
  `git log b82d612..v2.1-compat55`.
* Binário: `luajit-2.1-compat55-0.0.21-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.21-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.21-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.21-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **369 casos, 738 execuções** (JIT ligado + desligado), verdes nos dois
  modos e em todas as arquiteturas do CI (x86-64, arm64 nativo, arm e ppc sob
  qemu). Matriz **89 verificações — 61 OK, 6 partial, 22 absent**, inalterada.
  Catálogo **54 itens — 4 abertos, 50 fechados**, nenhum P1 aberto, inalterado.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.
  O formato do bytecode não é tocado.

## O que muda comportamento

**`thread.exdata([ptr])` (openresty/luajit2 `c844a613`, item 11 da fila do
inventário de forks).** Lê o ponteiro de contexto da thread corrente como
`cdata<void *>`; com argumento, grava o ponteiro que estiver no **conteúdo** de
um cdata (`ffi.new("uintptr_t", ...)` serve, `ffi.cast("void *", ...)` também) e
não devolve nada. É o mecanismo que o OpenResty usa para pendurar o contexto da
requisição numa corrotina sem variável global.

**`thread.exdata2([ptr])` (`341aded9`).** O mesmo, para um segundo ponteiro
independente. Entrou junto: é o mesmo campo, o mesmo código e o mesmo contrato;
a separação em dois commits é acidente da ordem em que a origem os publicou
(ADR-049).

**`lua_getexdata`/`lua_setexdata` e `lua_getexdata2`/`lua_setexdata2`.** Os
mesmos dois ponteiros pelo lado C, existindo também em construção sem FFI
(`-DLUAJIT_DISABLE_FFI`); nessa construção a biblioteca Lua **não** é
registrada, e o `require "thread.exdata"` diz que o módulo não existe — igual à
origem.

O contrato de execução, em cinco linhas:

* estado novo nasce com os dois ponteiros nulos;
* a **corrotina filha herda** os dois (`lj_state_new` copia o ponteiro), mas tem
  campo próprio: gravar no filho não muda o pai, e vice-versa;
* `exdata` e `exdata2` são campos separados;
* sem o módulo `ffi` carregado a **leitura** falha com `ffi module not loaded
  (yet)` — o `thread.exdata` em si carrega, porque quem cria o `CTState` é o
  `require "ffi"`;
* argumento que não é cdata é erro nomeado (`cdata expected, got number`).

*Prova diferencial:* `test/tools/refprobe/thread_exdata.c` é um programa
compilado contra o `libluajit.a` das duas árvores (a origem é
`openresty/luajit2` `6c78faaa`, o commit seguinte ao `341aded9`), mais dois
scripts que exercitam a biblioteca pelo lado Lua. A saída é **idêntica** nas
duas árvores, linha por linha — as duas frentes, a herança, a independência dos
campos e as mensagens de erro. O programa não imprime endereço nenhum: os
âncoras vão para o mundo Lua como light userdata e a comparação é de
identidade, então a saída não muda com a aleatorização de endereços do processo.

*Contraprovas (duas, uma de estado e uma de traço):* (a) tirando
`L1->exdata = L->exdata` de `lj_state_new`, o caso falha em 2 execuções ("a
corrotina herda o ponteiro da thread que a criou"); (b) trocando o
`IR_FLOAD IRFL_THREAD_EXDATA` do gravador por `lj_ir_kptr(J, NULL)`, o teste
"sob JIT a leitura compilada vê o valor atual" falha em 2 execuções — o
interpretador continua certo e só o código compilado mente. Com o código no
lugar, os 10 testes (20 execuções) passam.

## O que entra sem mudar comportamento

* `src/lj_obj.h` — `void *exdata` e `void *exdata2` no fim de `lua_State`
  (o objeto thread ganha duas palavras; nada do que já estava muda de lugar).
* `src/lj_state.c` — os dois zerados em `lua_newstate` e herdados em
  `lj_state_new`.
* `src/lj_api.c` e `src/lua.h` — as quatro funções de API C, fora de qualquer
  guarda de FFI.
* `src/lj_ir.h`, `src/lj_ffrecord.c` — `IRFL_THREAD_EXDATA`/`IRFL_THREAD_EXDATA2`
  e os dois gravadores, dentro de `#if LJ_HASFFI` (numa construção sem FFI eles
  não existem, e a árvore compila; sem a guarda, `CTID_P_VOID` não resolve à
  compilação — medido).
* `src/lib_base.c`, `src/lualib.h`, `src/lj_errmsg.h`, `src/lj_lib.c`/`.h` — a
  biblioteca `thread`, o registro por `lj_lib_prereg` em `luaopen_base`, a
  mensagem `ffi module not loaded (yet)` e o `lj_lib_checkcdata`.
  `src/lj_ffdef.h` e `src/lj_libdef.h` são gerados pelo `buildvm`.
* `test/cases/ext_thread_exdata.lua` — 10 testes, dois modos: contrato de
  função e tipo de retorno, ida e volta, número de resultados (gravação 0,
  leitura 1), independência dos dois campos, herança pela corrotina, herdar
  **e** copiar (gravar de um lado não muda o outro), erros de argumento, o erro
  de `ffi` não carregado num estado novo, e o traço: laço quente lendo o
  ponteiro com troca no meio, nos dois campos.
* `test/tools/refprobe/thread_exdata.c` — a sonda, com as linhas de compilação
  nas duas árvores no cabeçalho.
* `docs/compat/01-inventory.md`: a seção de C API e a tabela de extensões do
  fork passam a registrar as quatro funções e as duas entradas da biblioteca;
  `docs/compat/04-decisions.md` ganha a ADR-049.

## Higiene

* Os 149 arquivos `.gcda`/`.gcno` que o commit-âncora da 0.0.20 varreu para
  dentro da árvore (saída de build com cobertura, não fonte) foram removidos, e
  o `.gitignore` passou a ignorá-los. Nada de comportamento muda; o tarball de
  código-fonte fica menor e sem dado de execução alheio.

## Pendências declaradas

* `lua_resetthread` desta árvore é a forma da **5.4** (`lua_resetthread(L)`),
  que reinicia a própria thread e não copia ponteiro nenhum — a origem copia
  `L->exdata` para `th` porque a função de lá tem dois argumentos. É a ADR-049.
* O ponteiro é opaco e **não** é rastreado pelo GC: quem guarda um `ffi.new`
  ali é dono de mantê-lo vivo. É o contrato da origem, não um defeito novo.
* `luajit-gdb.py` (item 10 da fila) segue **adiado por decisão**: não há
  `gdb`/`lldb` no ambiente de trabalho, então a prova ficaria só num job de CI.
* `LUA54-ISTAILCALL` segue ABSENT (ADR-039); os 6 PARTIAL não mudaram.
* DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado com a próxima mudança de
  bytecode. Esta release não mexe no bytecode.
* O item 12 da fila (portes RISC-V → s390x → LoongArch) **não** entrou aqui e
  **só começa com estimativa aprovada**.
