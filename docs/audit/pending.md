# Pendências da auditoria de divergências e frescor

Revisão de 16fdef06 integrada em f3d3182a (Linux x86-64). LUA52-FMT-Q-INF e LUA52-IO-READ-L corrigidos conforme Lua 5.2.4. As cinco sondas LUA52 da revisão e fmtq foram repetidas. Valores anteriores em lua52_recheck. A suíte histórica e a CI abaixo continuam vinculadas ao HEAD original. A revisão do PR 9 em b0210275 está separada em contracts_pr9 e docs/audit/contracts.md.

## Revisão do PR 9

Ver `docs/audit/contracts.md` para as doze sondas, quatro decisões de compatibilidade e o desenho do DEBT-002. O PPC do job 163568421885 reproduziu os 15 nomes conhecidos. Veja a revalidação abaixo.

## Desvios que exigem decisão ou documentação

| ID | comportamento | diferença | desvio fixado |
|---|---|---|---|
| `LUA52-TABLE-UNPACK` | testado | saída idêntica na sonda principal; fork=0 valores; Lua 5.2.4=2 valores nil,nil; o teste fixa o uso do comprimento raw | fixado: BEHAVIOUR-PIN: comprimento padrão raw e rejeição de argumento não-tabela |
| `LUA52-UNPACK-INDEX` | testado | fork=LUA52-UNPACK-INDEX=n(10),n(20); Lua 5.2.4=LUA52-UNPACK-INDEX=nil,nil | fixado: DEBT-028: table.unpack segue __index como Lua 5.3.6. Lua 5.2.4 usa lua_rawgeti |
| `LUA52-USERVALUE-ANY` | testado | fork=LUA52-USERVALUE-ANY=n(2),boolean(true),n(2),boolean(true),n(2),boolean(true),n(1),nil; Lua 5.2.4=LUA52-USERVALUE-ANY=n(2),boolean(false),n(2),boolean(false),n(2),boolean(true),n(1),nil | desvio deliberado: DEBT-029/ADR-038 ratificado pelo proprietário. Aceita qualquer valor desde Lua 5.3. Lua 5.2.4 exige tabela ou nil. |
| `LUA52-GETLOCAL-VARARG` | testado | saída idêntica na sonda principal; tail call com parâmetros fixos dá nil no fork contra (*vararg) na referência; o teste fixa esse caso | fixado: BEHAVIOUR-PIN: tail call com parâmetros fixos devolve nil |
| `LUA52-COLLECTGC-OPTS` | testado | fork=LUA52-COLLECTGC-OPTS=n(2),boolean(true),boolean(true),n(2),boolean(true),s("string"),s("incremental"); Lua 5.2.4=LUA52-COLLECTGC-OPTS=n(2),boolean(true),boolean(true),n(2),boolean(true),s("number"),n(0) | fixado: ADR-019: coletor sempre incremental. Lua 5.2.4 troca o modo e retorna zero |
| `LUA53-BITOPS` | testado | saída idêntica na sonda principal; contrato 5.3.6 diferente (contracts_pr9) | documentado: Deslocamentos usam contagem módulo 32 e operandos fracionários são convertidos. Lua 5.3.6 inverte a direção para negativos e rejeita 1.5. Mudar afeta o contrato bit e o JIT. |
| `LUA53-STRING-PACK` | testado | fork=LUA53-STRING-PACK=s("0000000000002000"),n(8),n(9007199254740992),n(9); Lua 5.3.6=LUA53-STRING-PACK=s("0100000000002000"),n(8),n(9007199254740992),n(9); literal 2^53+1 segue caminhos diferentes; a sonda não isola lexer de pack nem implica endian | documentado: limite acima de 2^53 é documentado; a sonda não isola lexer de pack |
| `LUA53-TABLE-MOVE` | testado | saída idêntica na sonda principal; contrato 5.3.6 diferente (contracts_pr9) | documentado: Sobreposição nos dois sentidos, intervalo vazio e índice 2147483647 passam. A leitura é raw e ignora __index. Invocar metamétodos introduziria efeitos observáveis. |
| `LUA53-MATH-RANDOM` | testado | saída idêntica na sonda principal; fork e 5.4 aceitam random(0); 5.2/5.3 rejeitam. A distribuição odd/big é não conclusiva para precisão | documentado: limite de precisão é declarado; contagens de PRNG não provam bits |
| `LUA53-MATH-TYPE` | testado | fork=LUA53-MATH-TYPE=s("integer"),s("integer"),s("float"); Lua 5.3.6=LUA53-MATH-TYPE=s("float"),s("integer"),s("float") | fixado: declared deviation para números inteiros acima de 2^53 |
| `LUA53-MATH-FLOOR-INT` | testado | saída idêntica na sonda principal; contrato 5.3.6 diferente (contracts_pr9) | documentado: floor e ceil acertam negativos e limites de math.type testados. ±(2^53+1) já chegam arredondados ao cálculo no fork. Não se atribui a perda à função. |
| `LUA53-UTF8-CHARPTN` | testado | fork=LUA53-UTF8-CHARPTN=n(2),n(3); Lua 5.3.6=LUA53-UTF8-CHARPTN=n(3),n(3); o fork não casa NUL no charpattern e os bytes do padrão diferem | documentado: variante sem NUL é documentada pelo motor de padrões 5.1 |
| `LUA53-IPARIS-INDEX` | testado | saída idêntica na sonda principal; no término, fork devolve zero resultados; Lua 5.3/5.4 devolve um nil | fixado: BEHAVIOUR-PIN: término devolve zero resultados em vez de um nil |
| `LUA53-REMOVED-ALIASES` | testado | fork=LUA53-REMOVED-ALIASES=s("function"),s("function"),s("function"),s("function"); Lua 5.3.6=LUA53-REMOVED-ALIASES=s("nil"),s("nil"),s("nil"),s("nil"); a diferença contra 5.3 é a compatibilidade legada intencional; os quatro aliases foram exercitados; contrato 5.3.6 diferente (contracts_pr9) | documentado: pow e atan2 funcionam na referência com LUA_COMPAT_5_2. loadstring e unpack globais são preservados por compatibilidade 5.1 no fork. |
| `LUA54-CLOSE` | testado | saída idêntica na sonda principal; yield em __close difere; o probe JIT atual não reproduziu o defeito histórico | fixado: yield em __close é recusado; DEBT-053 não é reaberto por uma sonda não reproduzida |
| `LUA54-CORO-CLOSE` | testado | saída idêntica na sonda principal; __close vê a thread que fecha no fork; a referência vê a corrotina fechada | fixado: __close roda na thread que fecha, não na corrotina fechada |
| `LUA54-RANDOM-INT` | testado | saída idêntica na sonda principal; random(0) não é random(m,n); a sonda de bits não é oráculo semântico; contrato 5.4.9 diferente (contracts_pr9) | documentado: 128 amostras, intervalo unitário, vazio, fracionário e 2^40. Em [2^53+1,2^53+1] o limite já chega arredondado no fork. Nenhuma inferência sobre distribuição. |
| `LUA54-GC-GENERATIONAL` | parcial | fork=LUA54-GC-GENERATIONAL=n(2),boolean(true),s("incremental"),n(2),boolean(true),s("incremental"),n(2),boolean(true),s("incremental"); Lua 5.4.9=LUA54-GC-GENERATIONAL=n(2),boolean(true),s("generational"),n(2),boolean(true),s("incremental"),n(2),boolean(true),s("generational") | fixado: declared deviation ADR-019: collector sempre incremental |
| `LUA54API-RESETTHREAD` | parcial | raw difere no caso 3 e no caso 6 exclusivo; após normalização limitada, casos comuns são idênticos | fixado: diferenças de thread/resume são deliberadas e documentadas |
| `LUA55-GLOBAL-KW` | testado | saída idêntica na sonda principal; existing global é aceito no fork; duplicado falha na compilação contra erro em execução na 5.5 | fixado: declared deviation para declaração duplicada; existing global também difere |
| `LUA55-CALL-CHAIN` | testado | fork=LUA55-CALL-CHAIN=OK:s("end") \| ERR:CALL; Lua 5.5.1=LUA55-CALL-CHAIN=OK:s("end") \| ERR:CHAIN_LIMIT; a cadeia passa argumentos diferentes dos intermediários; o teste fixa esse desvio | fixado: BEHAVIOUR-PIN: argumentos dos chamáveis intermediários |

## Cobertura insuficiente

| ID | veredito | o que falta |
|---|---|---|
| `LUA53-MATH-RANDOM` | DESVIO | intervalos normais são testados; a interface random(0) difere e a distribuição de PRNG não é oráculo de bits |
| `LUA54-GC-GENERATIONAL` | DESVIO | o teste declara o desvio do collector; a transição generational/incremental não é implementada |
| `LUA54API-RESETTHREAD` | DESVIO | a sonda C é uma amostra e o raw difere no caso 3 e no caso 6 exclusivo do fork |

## Diferenças fora do escopo principal

- `LUA52-ENV`: o modo óptico `tE` tem testes dedicados em `52_base.lua`; a sonda `local _ENV` sem `E` (`targeted:env_default`) é o desvio declarado de DEBT-032 e não é usada como falha desse contrato óptico.
- `LUA55-TABLE-CREATE`: o comportamento funcional tem testes dedicados; o texto `'?'` contra `'create'` é DEBT-052 e fica separado do contrato funcional.
- `LUA54-RANDOM-INT`: `random(0)` não é `random(m,n)`; a sonda de interface é registrada separadamente e a distribuição de PRNG não é usada como prova de bits.
- `LUA53-UTF8`: a aridade de `utf8.offset` da 5.5 não reescreve a linha 5.3; a diferença fica em `LUA55-UTF8-OFFSET` e na sonda dirigida.

## Validação externa atual

- CI `52819446469` e multiarch `52819446787`: API e página pública marcam `success` para o HEAD auditado `201ee5c6e43cebc939cdb2335451c65a42c183d3`. Isso valida o HEAD versionado na evidência, não os artefatos de auditoria nem um commit de publicação posterior.
- **PPC histórico**: run `52819446787`, job `163501144519`; a API mostra job/passos `success`, mas as anotações públicas mostram `Process completed with exit code 1`, `851 tests, 826 passed, 15 failed, 10 skipped`, guest Illegal instruction e `pending and unresolved`. Os 15 nomes estão no JSON `ci.ppc.failed_cases`.
- Download de `ppc-logs` (artifact `18268817748`) e endpoint de logs falharam com `EOF`; a evidência usada é a página pública do job, não uma afirmação de logs integralmente inspecionados.
- PR 9, Linux x86-64 com LUAJIT_ENABLE_LUA55COMPAT: 892 testes, 880 aprovados, 12 ignorados. O passo extra antes ignorado agora tem uma sonda própria. Contagem local histórica.

### Revalidação PPC32 em 9eddf7d9

Job 163600717848 → jobs 163699993797 e 163705131456 após c1682bd4. Das 15 falhas, 14 desapareceram. O SIGILL em sin(0) também ocorre em C puro. Com o mesmo ELF e sysroot e apenas o QEMU atualizado de 7.2 para 10.0.13, a suíte local terminou com 892/882/0/10. Detalhes em contracts.md.

CI PPC após a troca (job 163863956893): `sin(0) = 0x0p+0`, `892 tests, 882 passed, 0 failed, 10 skipped (on+off)`.

| Falha de origem | Após IDIV | QEMU 10 local |
|---|---|---|
| `[on] cases/53_cdata_idiv.lua:floor division of uint64 is plain division` | ausente | aprovado |
| `[on] cases/53_cdata_idiv.lua:floor division mixes with numbers and with other cdata` | ausente | aprovado |
| `[off] cases/53_cdata_idiv.lua:floor division of uint64 is plain division` | ausente | aprovado |
| `[off] cases/53_cdata_idiv.lua:floor division mixes with numbers and with other cdata` | ausente | aprovado |
| `[on] cases/53_idiv.lua:floor division coerces numeric strings` | ausente | aprovado |
| `[on] cases/53_idiv.lua:floor division calls __idiv when an operand is not a number` | ausente | aprovado |
| `[on] cases/53_idiv.lua:unary minus and floor division` | ausente | aprovado |
| `[on] cases/53_idiv.lua:floor division keeps working inside loops and calls` | ausente | aprovado |
| `[off] cases/53_idiv.lua:floor division coerces numeric strings` | ausente | aprovado |
| `[off] cases/53_idiv.lua:floor division calls __idiv when an operand is not a number` | ausente | aprovado |
| `[off] cases/53_idiv.lua:unary minus and floor division` | ausente | aprovado |
| `[off] cases/53_idiv.lua:floor division keeps working inside loops and calls` | ausente | aprovado |
| `cases/regression/05_stdlib.lua: the case file did not finish` | SIGILL | 22 casos aprovados |
| `[on] cases/regression/08_bcdump.lua:fresh dump round-trips with the same results and source name` | ausente | aprovado |
| `[off] cases/regression/08_bcdump.lua:fresh dump round-trips with the same results and source name` | ausente | aprovado |

## Fontes oficiais 5.2.4

- `/tmp/lua-official/lua-5.2.4/ldblib.c`:64-72 — db_setuservalue exige full userdata e, quando o segundo valor não é nil, exige tabela; números/strings são rejeitados. SHA-256 `b03120fc9aa12f48d8d58ba66df9ac7ddfa444c4eaf34053beba8958babf7274`.
- `/tmp/lua-official/lua-5.2.4/ltablib.c`:137-150 — table.unpack usa luaL_len para o limite padrão e lua_rawgeti para os elementos; não segue __index. SHA-256 `3a6b7b2549878dd5e0741666a9d4e1d53752d2aa7ac77bfbed8cf3ecc934d43d`.
- `/tmp/lua-official/lua-5.2.4/lstrlib.c`:833-855 e 946-948 — string.format("%q") usa luaL_checklstring e addquoted; os valores não finitos são convertidos em strings citadas. SHA-256 `219607b495ad420a2beb59d21f8b5e381a75cdb8e9e6e8a021ad60cd853c4ce1`.
- `/tmp/lua-official/lua-5.2.4/liolib.c`:442-451 — g_read exige asterisco antes de L. SHA-256 `e3cba668db638f0a95c70417e6fdead54106c45cb414490b063ee194eaff543b`.
- `/tmp/lua-official/lua-5.2.4/lbaselib.c`:160-186 — generational e incremental usam lua_gc e devolvem o resultado inteiro. SHA-256 `99648b9cf49e601ab8002c640763a50afae151335b2b453c1b1a8cb37ac216c0`.

## Proveniência e manifesto

- Gerador e verificador foram exercitados; o manifesto atual tem 329 entradas; o verificador retorna OK.
- No momento da geração, `HEAD` simbólico era permitido somente para arquivos novos do worktree; após o commit, o manifesto é regenerado com hashes reais. Teste negativo confirma rejeição para `src/lib_utf8.c`, que já está no diff de HEAD.
- `src/lib_utf8.c` e `src/lib_strpack.c`: porte da Lua 5.4.9, como registrado anteriormente.
- RISC-V inicial: o commit `175094318bacc02a8e3304438cc9b35140e9b04b` (`riscv(interp): add base assembly interpreter VM`) é idêntico por SHA no fork, em `plctlab/LuaJIT` e em `unkgns/LuaJIT`; autor `gns` (`wangbingzhen.riscv@isrc.iscas.ac.cn`), 2026-08-11. O histórico inclui também `8a44b36e` (macros) e `39836423` (hooks). Proveniência do porte inicial rastreada; não se extrapola a identidade do commit para modificações posteriores.
- `src/lj_arch.h`: histórico rastreável à distribuição oficial `LuaJIT/LuaJIT`; commit compartilhado por SHA `7ff85518540617c0f97c4720558bb21c245994a8` (Mike Pall, 2026-06-24, colisão de macro iOS). O histórico do caminho remonta pelo menos à versão beta1 de 2009 (`55b16959`). Isso comprova a proveniência do arquivo do upstream, não a autoria individual de cada linha modificada pelo fork.

## Comandos de validação

- `PYTHONDONTWRITEBYTECODE=1 python3 -B test/tools/audit/render_reports.py`
- `PYTHONDONTWRITEBYTECODE=1 python3 -B test/tools/audit/validate_reports.py`
- `PYTHONDONTWRITEBYTECODE=1 python3 -B tools/docs/divergence_manifest.py`
- `PYTHONDONTWRITEBYTECODE=1 python3 -B tools/docs/divergence.py`
- `make docscheck`
- `make -s compat` (hash da matriz versionada verificado antes/depois)
- Suíte local completa e 50 processos por arquivo: resultados no JSON.
