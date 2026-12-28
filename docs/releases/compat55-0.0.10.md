# LuaJIT 2.1 compat55-0.0.10: compatibilidade parcial com Lua 5.5

Décima release de compatibilidade deste fork. Fecha a **etapa 11**, que pegou as
duas últimas dívidas de decisão da etapa 9: uma virou código (o uservalor da 5.2
aceita qualquer valor), a outra virou desvio declarado com custo medido
(`istailcall` não cabe no formato de moldura do LuaJIT).

* Tag: `v2.1-compat55-0.0.10` — âncora dos artefatos desta página.
* **Commit exato da base herdada do LuaJIT: `b82d612`** (`v2.1`, intocada).
  Todo o trabalho está em `v2.1-compat55`; a diferença entre as duas é
  `git log b82d612..v2.1-compat55`.
* Binário: `luajit-2.1-compat55-0.0.10-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.10-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.10-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.10-1`** — a época **não** aparece no nome
  do arquivo (o motivo está na seção da época).
* Suíte: **311 casos, 622 execuções** (JIT ligado + desligado), verde em x86-64,
  nas quatro builds de flag, no `make asan` e nos três jobs de arquitetura
  (arm64 nativo, arm 32 bits e ppc sob qemu).
* `*VERSION`, `jit.version` e `jit.version_num` **não** mudam: a identificação de
  runtime continua LuaJIT 2.1.

## O que muda de comportamento

**1. O uservalor da 5.2 aceita qualquer valor (DEBT-029, ADR-038).**

Até a 0.0.9, `debug.getuservalue/setuservalue` usavam o campo de ambiente do
userdata, que é o da 5.1 e só aceita tabela. Agora o uservalor é um **slot de
valor próprio** (`TValue uv` em `GCudata`), separado do ambiente:

```lua
local u = io.tmpfile()
print(debug.getuservalue(u))          -- nil   (antes: a tabela de globais)
debug.setuservalue(u, 42)             -- antes: table expected, got number
print(debug.getuservalue(u))          -- 42
debug.setuservalue(u, nil)            -- antes: table expected, got nil
local t = {}
debug.setuservalue(u, t)
print(debug.getuservalue(u) == t)     -- true  (identidade preservada)
```

* qualquer valor: número, texto, booleano, `nil`, função, thread, outro userdata;
* um valor por userdata, com identidade preservada para objetos;
* `debug.setuservalue` devolve o userdata (5.2/5.3) e recusa argumento faltando
  com `value expected`;
* `debug.getfenv`/`setfenv` continuam falando **só** com o ambiente: as duas
  ideias ficaram separadas, que é a diferença entre 5.1 e 5.2.

**Custo medido, não estimado.** `sizeof(GCudata)` foi de 48 para **56** bytes com
`GCRef` de 8 bytes e de 24 para **40** com `GCRef` de 4 bytes. `env` e
`metatable` ficam nos mesmos offsets (são compartilhados com `GCfunc` e `GCtab`),
o payload continua alinhado a 8 e agora isso é **provado** por
`LJ_STATIC_ASSERT` em `lj_obj.h`, não implícito num campo de enchimento. O slot é
rastreado pelo coletor (`gc_marktv`) e escrito com barreira (`lj_gc_barrier`),
porque userdata nunca fica cinza.

**Diferencial escrito antes da mudança.** `test/tools/refprobe/uservalue.lua`
roda no Lua 5.3.6 e no fork: 18 casos, saídas **idênticas, linha por linha**.
Antes da mudança, 9 dessas linhas divergiam (recusa de `nil`, `table expected`
para todo valor não-tabela e `_G` como uservalor inicial).

**2. `istailcall` continua ausente, agora como desvio declarado (DEBT-031,
ADR-039).**

`debug.getinfo(level, "t")` segue respondendo `bad argument #2 to 'getinfo'
(invalid option)`. A referência responde `istailcall` para qualquer moldura, mas
a moldura do LuaJIT **não tem bit livre**: o slot gasta os dois bits baixos no
tipo e o resto no PC, e em modo não-`FR2` o outro slot é o ponteiro do objeto de
função sem tag. Um marcador exigiria formato de moldura novo — 7 back-ends com
10 a 13 pontos de `BC_CALLT`/`ins_callt`, 9 arquivos C lendo o layout, o contrato
de `lj_snap` e a varredura de pilha do GC (para comparar: o `BC_TBC` da etapa 6
custou 29 arquivos e `+1051 −45`). O upstream nunca implementou o campo.

A escolha é deliberada: responder `false` sempre — ou só no caso de *tail call*
vindo de C — seria **silenciosamente errado**, e uma ferramenta não teria como
distinguir "não foi *tail call*" de "não sei". A opção recusada é um "não
suportado" que nenhum consumidor confunde com resultado. O comportamento está
pinado em `cases/regression/12_deviations.lua`, e a sonda
`test/tools/refprobe/istailcall.lua` registra o que cada lado responde nos 13
casos. **Reabre** junto do DEBT-051, que já está agrupado com a próxima mudança
de bytecode.

## Matriz atual (recontada por parse do arquivo)

**88 verificações — 60 OK, 6 PARTIAL, 22 ABSENT**
([`../compat/matrix.md`](../compat/matrix.md)). Era 59/7/22 na 0.0.9: uma
verificação mudou de PARTIAL para OK (`LUA52-USERVALUE-ANY`).

| versão-alvo | OK | PARTIAL | ABSENT | total |
|-------------|----|---------|--------|-------|
| 5.1 (legado preservado) | 4 | 0 | 0 | 4 |
| 5.2 | 33 | 0 | 12 | 45 |
| 5.3 | 11 | 3 | 7 | 21 |
| 5.4 | 9 | 2 | 2 | 13 |
| 5.5 | 3 | 1 | 1 | 5 |
| **total** | **60** | **6** | **22** | **88** |

O grau do título continua **parcial**: sobram 6 PARTIAL e 22 ABSENT.

* **Os 6 PARTIAL:** `string.pack/unpack/packsize`; `math.type`/`math.tointeger`/
  `math.ult` (a lacuna de criticidade alta é o subtipo inteiro de 64 bits);
  `utf8.charpattern`; a variável de controle do `for` somente leitura (existe,
  atrás de `LUAJIT_ENABLE_LUA55COMPAT`); `collectgarbage('generational')`; e
  `global` com modo estrito (implementado, com o desvio do DEBT-051).
  **A 5.2 não tem mais nenhum PARTIAL.**
* **Os 22 ABSENT:** 12 de 5.2 (a maior parte é API C — `lua_rawlen`,
  `lua_compare`, `lua_rotate`, `lua_absindex`, `lua_pushglobaltable`,
  `luaL_requiref`, `luaL_tolstring`, `luaL_len`, `luaL_getsubtable` —, mais
  `_ENV`, `__gc` para tabelas e `select()` com índice negativo); 7 de 5.3
  (subtipo inteiro de 64 bits, operadores bit a bit em 64 bits, metamétodos bit
  a bit, rejeição de float não integral, `tostring` de inteiro,
  `lua_geti/lua_seti`, `lua_isinteger`); 2 de 5.4 (`istailcall`, agora com
  ADR-039, e `lua_newuserdatauv`); 1 de 5.5 (`collectgarbage('param')`).

## Época Debian `1:`, ordenação e nomes

O esquema continua o da 0.0.9 (ADR-030): o campo `Version:` leva época e o nome
do anexo não.

```
Version: 1:2.1+compat55-0.0.10-1
anexo:   luajit_2.1+compat55-0.0.10-1_amd64.deb
```

| forma | exemplo | ordem relativa |
|-------|---------|----------------|
| pacote da distribuição (base do LuaJIT) | `2.1` | mais baixa |
| esquema antigo do fork | `2.1.compat7-1` | acima da base |
| corrente, sem época (0.0.1 … 0.0.8) | `2.1+compat55-0.0.8-1` | abaixo do esquema antigo |
| **corrente, com época (0.0.9 …)** | **`1:2.1+compat55-0.0.10-1`** | **acima de tudo que não tem época** |

A prova é `tools/packaging/check-deb-versions.sh` (`dpkg --compare-versions`),
rodado no build. A época fica fora do nome do arquivo porque o GitHub reescreve
caracteres fora de `[A-Za-z0-9._+-]` em nomes de anexo e todo `sha256sum -c`
quebraria.

## Proveniência dos artefatos

Como na 0.0.9 (DEBT-042, ADR-037), no lugar de assinatura própria:

```sh
gh attestation verify luajit-2.1-compat55-0.0.10-linux-x86_64.tar.gz \
  --repo mikhail-miguel/LuaJIT
```

Cobre **o conteúdo** (digest), **a origem de build** (workflow, repositório,
commit da tag, run) e **o processo** (a tag é construída, a suíte roda e a matriz
é conferida antes de empacotar). **Não** cobre: não é assinatura de pacote
(`apt`/`dpkg` não verificam atestação), não atesta qualidade, não sobrevive a
conta comprometida (o que protege é a rastreabilidade do commit), não substitui
o `SHA256SUMS.txt` contra corrupção nem ele a atestação contra troca, e não
verifica offline sem o bundle. Os anexos **não são sobrescritos**.

## Como verificar

```sh
make test          # 311 casos x 2 modos = 622 execuções, verde
make compat        # suíte + matriz + README reconciliado + contagem de débitos
make asan          # 622/622 sob AddressSanitizer
make deb           # reproduz o pacote; confira o campo Version: com época
tools/packaging/check-deb-versions.sh   # prova a ordem com dpkg
gh attestation verify <anexo> --repo mikhail-miguel/LuaJIT
```

## Dívida aberta depois desta release

**9 itens abertos** de 53 no catálogo (44 fechados): 5 executáveis adiados
(DEBT-017, 026, 041, 045, 046), 3 bloqueados com prova de ambiente (DEBT-036,
037, 043) e 1 dependendo de decisão do dono (DEBT-051). Detalhes em
[`../audit/technical-debt.md`](../audit/technical-debt.md).

**DEBT-051 continua agrupado com a próxima mudança de bytecode** — nunca um bump
isolado de `BCDUMP_VERSION` — e leva o DEBT-031 junto se essa mudança tocar o
formato de moldura.
