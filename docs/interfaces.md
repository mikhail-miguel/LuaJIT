# Contratos de interface: público, interno e ABI

Tudo aqui é contrato: se o código deixar de cumprir, é defeito, e há teste ou
assert que sustenta a afirmação. Linhas citadas: commit `e50b019`.

## 1. Interface pública Lua

**Estável.** É a razão de existir do fork: um programa escrito para 5.1 a 5.4
roda, e a superfície por versão está em [`semantics.md`](semantics.md) §6.

| contrato | garantia | verificado por |
|----------|----------|----------------|
| nomes 5.1 nunca saem | `math.mod`, `string.gfind`, `table.setn`, `setfenv`, `loadstring`, `unpack`, `newproxy`, `bit`, `jit`, `ffi` | `test/cases/legacy_surface.lua` |
| `//` e `math.type` | aritmética e classificação de 5.3 dentro do modelo de número documentado | `test/cases/53_*.lua` |
| `<close>`/`<const>` | fechamento em ordem inversa, erro pendente repassado ao metamétodo | `test/cases/54_tbc.lua` |
| mensagens de erro | texto e número de argumento da referência | asserções em `52_*`/`53_*`/`54_*` |
| `string.dump` | chunk legado gerado por **este** build recarrega neste build; protótipos `E` são recusados | `test/cases/regression/01_core.lua`, `test/cases/52_env.lua` |

**Não-estável (declarado):** `_ENV` léxico somente com o modificador opt-in `E`
(ADR-034), `ipairs` com `__index`, `table.unpack` com `__index` (ver catálogo).
Sem `E`, o modelo 5.1 de `setfenv`/`getfenv` continua sendo o contrato; a
upvalue lexical não é sincronizada automaticamente. `__gc` em tabelas está
ligado por padrão e a coexistência com `E` é testada; `LUAJIT_DISABLE_TABGC`
restaura o comportamento 5.1.

## 2. API C

O LuaJIT expõe a API C do **Lua 5.1** (`src/lua.h`, `src/lauxlib.h`,
`src/lualib.h`), com as extensões do LuaJIT (`src/luajit.h`, `luaL_newstate` +
`luaJIT_setmode`, FFI). A API 5.2+ é escopo da etapa 8 e está **ausente**:
`lua_rawlen`, `lua_compare`, `lua_rotate`, `lua_absindex`, `lua_pushglobaltable`,
`lua_geti`/`lua_seti`, `lua_isinteger`, `luaL_requiref`, `luaL_tolstring`,
`luaL_len`, `luaL_getsubtable`, `lua_newuserdatauv` aparecem como ABSENT na
matriz (`LUA5*API-*`). Quem compila extensão contra estes cabeçalhos não pode
usar essas funções.

ABI: `libluajit-5.1.so.2` (`src/lj_arch.h`, `Makefile:59`). `lua_State` é
opaco para o chamador; ainda assim, `sizeof(struct lua_State)` **cresceu** na
etapa 6 (três campos de `<close>` em `src/lj_obj.h:711-720`). Consequência: um
módulo compilado contra os cabeçalhos internos antigos (`lj_obj.h`) não é
compatível; módulo compilado contra `lua.h`/`lauxlib.h` é.

## 3. Contratos internos que o fork toca

### 3.1 Variáveis `<close>` (`src/lj_state.c:222-395`)

| função | pré-condição | pós-condição |
|--------|--------------|--------------|
| `lj_state_tbcopen(L, o, kidx)` | `o` aponta para um slot **da pilha de `L`**; `kidx` é o índice do nome no proto corrente | variável registrada (ou erro `variable 'x' got a non-closable value`); `L->top` reposto |
| `lj_state_closetbc(L, level)` | `level` é um ponteiro para a pilha | fecha em ordem inversa de declaração; entrada removida **antes** do metamétodo rodar |
| `lj_state_closetbc_protected(L, level)` | o objeto de erro está em `L->top-1` | cada `__close` roda em `pcall`; novo erro substitui o pendente |
| `lj_state_closetbcthread(L, co)` | `co` suspensa ou morta | `__close` roda **na thread `L`** (DEBT-007); devolve 0, ou 1 com o erro em `L->top-1` |

Invariantes: `tbcvec` guarda **offsets** (`tbc_ofs`), nunca ponteiros, porque
`lj_state_growstack` realoca a pilha; as entradas estão em ordem de declaração
(= ordem de pilha); `ntbc` conta só variáveis que precisam fechar (`nil`/`false`
não entram). Quem chama `lj_state_tbcopen` do interpretador **deve** gravar
`BASE` em `L->base` antes — foi o defeito corrigido em arm/arm64/ppc na etapa 6b.

### 3.2 Metamétodos (`src/lj_meta.c`, `src/lj_obj.h:545-580`)

* `MMDEF` tem uma **ordem aritmética** obrigatória: `(MM - MM_add)` indexa a
  tabela de `lj_vm_foldarith`. `MM_idiv` e `MM_close` ficam **fora** dessa
  sequência, e `lj_meta_arith` desvia `MM_idiv` explicitamente
  (`src/lj_meta.c:226-234`). Um `MM_` aritmético novo exige atualizar
  `lj_vm_foldarith`, o gravador e este documento.
* `MMDEF_PAIRS` (`pairs`/`ipairs`) existe quando `LJ_52META || LJ_HASFFI`; a
  cache negativa (`GCtab.nomm`, bit por metamétodo) depende dessa ordem.

### 3.3 Gravador de traços (`src/lj_record.c`, `src/lj_ffrecord.c`)

* `BC_UCLO`, `BC_FNEW` e `BC_TBC` são **NYI** no gravador
  (`src/lj_record.c:2785-2790`): função com qualquer um deles não compila
  (DEBT-002). Não é bug silencioso — o traço é abortado e o interpretador
  continua.
* `math.random` tem guardas próprias de tempo de gravação
  (`recff_math_randomwhole`, `recff_math_randomorder`): qualquer mudança de
  semântica da fast function tem de vir junto, senão o JIT fica com a semântica
  antiga (ADR-014).

### 3.4 Números e formatação

* `math_number_value(cTValue *o, lua_Number *out)` (`src/lib_math.c:266`) é o
  único lugar autorizado a converter "número inteiro ou float" para
  `lua_Number` na camada de compatibilidade.
* `string.format("%q", n)` (`src/lj_strfmt.c:456-470`) imprime inteiro sem
  sufixo e float com `.0`; depende de `tvisint()`/`tvisnum()` corretamente.

### 3.5 Bytecode e `string.dump`

* Formato: `src/lj_bcdump.h`, `BCDUMP_VERSION = 0x81`, flags
  `BCDUMP_F_BE|STRIP|FFI|FR2`. O carregador compara a versão e recusa o resto
  (`cannot load incompatible bytecode`).
* **Regra:** qualquer mudança na tabela de opcodes (`src/lj_bc.h`) ou no layout
  do dump obriga a subir o último byte da versão (`0x81`, `0x82`, …). A etapa 4
  inseriu `IDIV*` no meio do `BCDEF` sem subir, e dumps de builds anteriores
  passaram a ser aceitos e reinterpretados (crash); a 6d subiu para `0x80` e
  fixou o contrato em `test/cases/regression/08_bcdump.lua`, que carrega dois
  dumps reais de antes do bump e exige a recusa (DEBT-001, ADR-024).
* `BCDUMP_F_FR2`/`DUALNUM` também fazem parte do dump: um chunk de build com
  `LJ_FR2` não carrega em build sem ele.
* Protótipos originados com o modificador `E` são recusados por `string.dump`,
  inclusive closures filhas e dumps stripped. O marcador `LJ_GC_PROTO_ENV` é
  metadado interno preservado pelo GC e não altera o layout serializado;
  bytecode com `E` também é recusado pelo carregador. Dumps legados sem `E`
  mantêm o round-trip.

## 4. Contratos de ferramenta

| interface | contrato |
|-----------|----------|
| `make` (topo) | `make` = build; `make test`, `make inventory`, `make bench`, `make compat`, `make deb TAG=…`, `make install [DESTDIR=… PREFIX=…]`, `make clean` (ver `Makefile:176-196`) |
| `test/tools/inventory.lua` | gera `docs/compat/matrix.md` e `baseline.txt` de forma **determinística**; identificadores únicos (verificado por `sort \| uniq -d`) |
| `tools/packaging/make-deb.sh` | único lugar que conhece o layout do `.deb`; `OUT`, `JOBS`, e o primeiro argumento (tag) |
| workflows | `multiarch.yml`: push/PR; `release.yml`: push de tag `compat-*` ou `workflow_dispatch` com `tag` |
