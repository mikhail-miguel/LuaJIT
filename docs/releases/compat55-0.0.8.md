# LuaJIT 2.1 compat55-0.0.8: compatibilidade parcial com Lua 5.5

Oitava release de compatibilidade deste fork, e a primeira com a nomenclatura
nova (três blocos: versão base do LuaJIT, referência de compatibilidade, versão
deste projeto). Fecha a **etapa 8** do plano, que **não acrescenta
compatibilidade**: corrige o defeito crítico DEBT-053 (`<close>` em laço quente
com o JIT ligado derrubava o processo) e troca o nome dos artefatos. Por isso o
grau declarado continua **parcial**.

* Tag: `v2.1-compat55-0.0.8` — âncora dos artefatos desta página.
* Binário: `luajit-2.1-compat55-0.0.8-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.8-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.8-1_amd64.deb`.
* Suíte: **262 casos, 524 execuções** (JIT ligado + desligado), verde em x86-64,
  nas seis builds de flag e no `make asan`; arm64 nativo, arm 32 bits sob qemu e
  ppc seguem como na release anterior (ppc constrói, execução **pendente, não
  resolvida** — DEBT-037).
* `*VERSION`, `jit.version` e `jit.version_num` **não** mudam: a identificação
  de runtime continua LuaJIT 2.1. A compatibilidade é declarada no título, nas
  notas e na matriz.

## Matriz atual (recontada por parse do arquivo)

**87 verificações — 54 OK, 8 PARTIAL, 25 ABSENT**
([`../compat/matrix.md`](../compat/matrix.md)). As três colunas somam 87, e os
números desta página saíram de um parse do próprio arquivo, não de cópia.

| versão-alvo | OK | PARTIAL | ABSENT |
|-------------|----|---------|--------|
| 5.1 (legado preservado) | 4 | 0 | 0 |
| 5.2 | 30 | 2 | 13 |
| 5.3 | 9 | 3 | 8 |
| 5.4 | 9 | 2 | 2 |
| 5.5 | 2 | 1 | 2 |
| **total** | **54** | **8** | **25** |

O que **falta** para a compatibilidade deixar de ser parcial, item por item:

* **Os 8 PARTIAL:** `table.unpack` honrando `__index`; `debug.setuservalue`
  aceitando qualquer valor; `string.pack/unpack/packsize`; `math.type` /
  `math.tointeger` / `math.ult` (a lacuna de criticidade alta aqui é o subtipo
  inteiro); `utf8.charpattern`; a variável de controle do `for` somente leitura
  (existe, atrás de `LUAJIT_ENABLE_LUA55COMPAT`); `collectgarbage
  ('generational')`; e `global` com modo estrito (implementado, com o desvio do
  DEBT-051 descrito abaixo).
* **Os 25 ABSENT:** 13 de 5.2 (a maior parte é API C — `lua_rawlen`,
  `lua_compare`, `lua_rotate`, `lua_absindex`, `lua_pushglobaltable`,
  `luaL_requiref`, `luaL_tolstring`, `luaL_len`, `luaL_getsubtable` —, mais
  `_ENV`, `__gc` para tabelas, `select()` com índice negativo e
  `debug.getlocal` para vararg); 8 de 5.3 (subtipo inteiro de 64 bits, operadores
  bit a bit em 64 bits, metamétodos bit a bit, rejeição de float não integral,
  `tostring` de inteiro, `ipairs` honrando `__index`, `lua_geti/lua_seti`,
  `lua_isinteger`); 2 de 5.4 (`debug.getinfo().istailcall`,
  `lua_newuserdatauv`); 2 de 5.5 (cadeia de `__call` com 15 objetos,
  `collectgarbage('param')`).

O grau do título só cai quando a matriz não tiver **nenhum** item PARTIAL nem
ABSENT: os 33 itens acima, mais o desvio declarado do DEBT-051, são essa lista.

## O defeito crítico, corrigido

**DEBT-053** — com o JIT ligado, um `<close>` declarado dentro de um laço que
esquenta corrompia a moldura da função. Antes desta release, nesta árvore:

| programa | JIT ligado | JIT desligado |
|----------|-----------|---------------|
| `for i = 1, 100 do local x <close> = nil end` | **SIGSEGV** (rc 139) | completa |
| objeto fechável reutilizado, `__close` contando | `s = 14`, `closes = 100` | `100`/`100` |
| objeto novo por iteração | **266** iterações | 100 |

Depois: os três dão o resultado certo e nenhum derruba o processo, com o JIT
ligado e desligado.

**Causa raiz (medida, e não a hipótese que estava registrada):** `BC_TBC` tinha
sido acrescentado no fim da tabela `BCDEF`, isto é, **acima de `BC_FUNCF`**. O
despachante trata todo opcode a partir de `BC_FUNCF` como entrada de chamada
(`GG_LEN_SDISP == BC_FUNCF`), e esses opcodes não têm casa própria na tabela
estática: durante a gravação de um traço, `->vm_record` redespachava por
`disp[GG_LEN_DDISP + 107]`, que caía **fora** de `global_State.dispatch`. O que
havia em memória ali se comportava como um despacho de chamada, montava
`L->top = L->base - 1`, e o objeto de erro do aborto
(`lj_trace_err_info` → `setintV(J->L->top++, e)`) era escrito em cima da palavra
de moldura; o *unwinding* então andava por uma moldura corrompida e lia
endereço inválido. O `<close>` não tinha culpa: o defeito era do **número do
opcode**, e só aparecia com o JIT ligado porque é o modo de gravação que usa o
redespacho estático.

**Correção:** `BC_TBC` passou para antes dos cabeçalhos de função, com
`LJ_STATIC_ASSERT((int)BC_TBC < (int)BC_FUNCF)` para a regra não se perder. O
caminho interpretado não mudou: semântica, ordem de fechamento e `__close` com
o erro pendente são as mesmas de antes.

**Regressão:** `test/cases/regression/11_close_jit.lua`, 8 testes rodando com o
JIT ligado e desligado (16 execuções) — `nil`, `false`, objeto reutilizado,
objeto novo por iteração, `<close>` na função chamada, ordem de fechamento,
erro pendente no laço quente e o gravador depois do traço abortado. O mesmo
arquivo **derruba o runner por SIGSEGV** na árvore anterior, então o caso não é
decorativo. A contagem de fechamentos e de iterações é exata, não "pelo menos".

## Mudanças de bytecode, sintaxe e semântica

* **Bytecode: sim, pela primeira vez desde a etapa 4.** `BC_TBC` mudou de 107
  para **99** e `BC_FUNCF..BC_FUNCCW` de 99..106 para **100..107**; `BC__MAX`
  continua 108. A tabela de opcodes mudou porque a posição é o que corrige o
  defeito.
* **Formato de dump: `BCDUMP_VERSION` 0x80 → 0x81.** Dumps gravados por
  `compat-3b` até `compat-7` (0x80) passam a ser **recusados**, com a mensagem
  que nomeia o chunk (`…: cannot load incompatible bytecode`). Sem essa
  mudança, um dump 0x80 com `<close>` seria aceito e executaria o `TBC` como
  `FUNCCW`: medido, **SIGSEGV**. Não há caminho de migração — regravar o dump
  com esta build é a única saída.
* **Sintaxe: nenhuma mudança.** Nada foi aceito ou recusado de novo.
* **Semântica: nenhuma mudança.** O comportamento de `<close>`, `<const>`,
  `__close`, `global`, `table.create` e da flag `LUAJIT_ENABLE_LUA55COMPAT` é o
  mesmo da `compat-7`; o que muda é que o JIT não corrompe mais a pilha.
* **ABI/FFI:** sem mudanças.

## Desempenho

Mediana de 5 execuções, duas árvores alternadas (`compat-7` contra esta),
`--repeat=5`:

| carga | `compat-7` (ms) | agora (ms) | razão |
|-------|-----------------|------------|-------|
| numeric loop | 13,56 | 13,58 | 1,001 |
| pairs on plain table | 3,29 | 3,34 | 1,015 |
| string concat buffer | 17,95 | 17,94 | 1,000 |
| math.random(1,100) loop | 4,33 | 4,29 | 0,989 |
| compile small chunk | 6,56 | 6,57 | 1,001 |
| numeric for, interpretador | 1,18 | 1,18 | 0,998 |
| close per iteration | 0,52 | 0,58 | 1,109 (modo diferente) |

Nenhuma carga se move fora do ruído (0,99–1,02). A carga de `<close>` não é
comparável entre as duas colunas: em `compat-7` ela rodava com `jit.off()`
forçado (era a forma de não medir um resultado corrompido), agora roda com o
JIT ligado, onde o traço aborta no `BC_TBC`. Medida isolada na mesma árvore:
0,6 ms com JIT ligado contra 0,5 ms com `-joff`; a diferença é o aborto, uma vez
por região quente.

## Nomenclatura e ordem de instalação

| | até `compat-7` | desta release em diante |
|---|---|---|
| tag | `compat-7` | `v2.1-compat55-0.0.8` |
| título | `2.1-compat.7 — linguagem Lua 5.5` | `LuaJIT 2.1 compat55-0.0.8: compatibilidade parcial com Lua 5.5` |
| binário | `luajit-2.1-compat-7-linux-x86_64.tar.gz` | `luajit-2.1-compat55-0.0.8-linux-x86_64.tar.gz` |
| fonte | `luajit-2.1-compat-7-src.tar.gz` | `luajit-2.1-compat55-0.0.8-src.tar.gz` |
| pacote | `luajit_2.1.compat7-1_amd64.deb` | `luajit_2.1+compat55-0.0.8-1_amd64.deb` |

O nome do pacote continua `luajit` (mesmo nome, mesmo arquivo: substitui o
antigo, sem `Provides`/`Replaces` e sem dois pacotes convivendo). A ordem das
versões foi verificada com `dpkg --compare-versions`
(`tools/packaging/check-deb-versions.sh`): `2.1` < `2.1+compat55-0.0.1` < … <
`2.1+compat55-0.0.8` < `2.1+compat55-0.0.8-1`, sem til em nenhuma das formas.

**Desvio declarado:** `.` ordena acima de `+`, então as versões do esquema
antigo (`2.1.compat7-1`) são **maiores** que as do esquema novo. Instalar este
`.deb` numa máquina que tem um `2.1.compatN-1` é um *downgrade* para o dpkg e
pede `--force-downgrade` (ou remover o antigo antes). Medido e registrado em
[`../audit/8-evidence.md`](../audit/8-evidence.md) §7.

## Desvios declarados que continuam

* `global print = 1` (nome que já existe em `_G`) é aceito; a 5.5 levanta
  `global 'print' already defined` em execução — **DEBT-051**, aberto, com
  condição de encerramento (exige opcode novo).
* O nome da função numa mensagem de argumento sai como `'?'` quando a chamada
  passa por uma função Lua — **DEBT-052**, anterior a esta etapa.
* O formato de mensagem de erro é o do LuaJIT.
* **DEBT-002** continua aberto: a presença de um `<close>` desliga a gravação
  de traço na função inteira. Esta release corrige a corrupção, não o custo:
  o laço quente com `<close>` roda interpretado depois do aborto.
* A verificação dos artefatos publicados é feita **dentro do workflow**: o
  `gh release download` não funciona neste ambiente (`EOF`), então não há
  conferência local dos anexos — declarado, como nas releases anteriores.

## Como verificar

```sh
make -j"$(nproc)"
make test            # 524 execuções, 0 falhas, 0 pulos
make inventory       # 87 verificações: 54 OK, 8 partial, 25 absent
make asan            # 524/524, com libasan linkada
./src/luajit test/run.lua --filter=close_jit   # 16 execuções, verdes
./src/luajit test/run.lua --filter=bcdump      # 14 execuções, verdes
sh tools/packaging/check-deb-versions.sh       # ordem das versões Debian
make clean && make XCFLAGS=-DLUAJIT_ENABLE_LUA55COMPAT
./src/luajit test/run.lua   # 522 passando, 2 pulos declarados
```

## Verificação dos artefatos

O workflow `release.yml` recompila o tarball de fonte publicado, roda a suíte com
o `.deb` instalado e confere o `SHA256SUMS.txt`. Este documento é anexado à
release junto com o tarball, o `.deb` e o arquivo de somas.
