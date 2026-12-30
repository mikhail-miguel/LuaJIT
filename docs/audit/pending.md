# Pendências da auditoria de divergências e frescor

Nenhuma correção funcional foi aplicada. Esta lista separa decisões semânticas, cobertura ausente e validação externa; ela não altera `docs/compat/matrix.md`.

## Desvios que exigem decisão ou documentação

| ID | comportamento | diferença | desvio fixado |
|---|---|---|---|
| `LUA52-TABLE-UNPACK` | testado | saída idêntica na sonda principal; fork=0 valores; Lua 5.2.4=2 valores nil,nil; o teste fixa o uso do comprimento raw | fixado: BEHAVIOUR-PIN: comprimento padrão raw e rejeição de argumento não-tabela |
| `LUA52-FMT-Q-INF` | testado | fork=LUA52-FMT-Q-INF=s("1e9999"),s("-1e9999"),s("(0/0)"); Lua 5.2.4=LUA52-FMT-Q-INF=s("\"inf\""),s("\"-inf\""),s("\"-nan\"") | não declarado |
| `LUA52-UNPACK-INDEX` | testado | fork=LUA52-UNPACK-INDEX=n(10),n(20); Lua 5.2.4=LUA52-UNPACK-INDEX=nil,nil | não declarado |
| `LUA52-USERVALUE-ANY` | testado | fork=LUA52-USERVALUE-ANY=n(2),boolean(true),n(2),boolean(true),n(2),boolean(true),n(1),nil; Lua 5.2.4=LUA52-USERVALUE-ANY=n(2),boolean(false),n(2),boolean(false),n(2),boolean(true),n(1),nil | não declarado |
| `LUA52-GETLOCAL-VARARG` | testado | saída idêntica na sonda principal; tail call com parâmetros fixos dá nil no fork contra (*vararg) na referência; o teste fixa esse caso | fixado: BEHAVIOUR-PIN: tail call com parâmetros fixos devolve nil |
| `LUA52-IO-READ-L` | parcial | fork=LUA52-IO-READ-L=s("610a"); Lua 5.2.4=LUA52-IO-READ-L=s("ERR"); *L preserva a quebra nos seis; a forma L sem asterisco é a diferença | não declarado |
| `LUA52-COLLECTGC-OPTS` | parcial | fork=LUA52-COLLECTGC-OPTS=n(2),boolean(true),boolean(true),n(2),boolean(true),s("string"),s("incremental"); Lua 5.2.4=LUA52-COLLECTGC-OPTS=n(2),boolean(true),boolean(true),n(2),boolean(true),s("number"),n(0) | não declarado |
| `LUA53-STRING-PACK` | testado | fork=LUA53-STRING-PACK=s("0000000000002000"),n(8),n(9007199254740992),n(9); Lua 5.3.6=LUA53-STRING-PACK=s("0100000000002000"),n(8),n(9007199254740992),n(9); literal 2^53+1 segue caminhos diferentes; a sonda não isola lexer de pack nem implica endian | documentado: limite acima de 2^53 é documentado; a sonda não isola lexer de pack |
| `LUA53-MATH-RANDOM` | testado | saída idêntica na sonda principal; fork e 5.4 aceitam random(0); 5.2/5.3 rejeitam. A distribuição odd/big é não conclusiva para precisão | documentado: limite de precisão é declarado; contagens de PRNG não provam bits |
| `LUA53-MATH-TYPE` | testado | fork=LUA53-MATH-TYPE=s("integer"),s("integer"),s("float"); Lua 5.3.6=LUA53-MATH-TYPE=s("float"),s("integer"),s("float") | fixado: declared deviation para números inteiros acima de 2^53 |
| `LUA53-UTF8-CHARPTN` | testado | fork=LUA53-UTF8-CHARPTN=n(2),n(3); Lua 5.3.6=LUA53-UTF8-CHARPTN=n(3),n(3); o fork não casa NUL no charpattern e os bytes do padrão diferem | documentado: variante sem NUL é documentada pelo motor de padrões 5.1 |
| `LUA53-IPARIS-INDEX` | testado | saída idêntica na sonda principal; no término, fork devolve zero resultados; Lua 5.3/5.4 devolve um nil | fixado: BEHAVIOUR-PIN: término devolve zero resultados em vez de um nil |
| `LUA54-CLOSE` | testado | saída idêntica na sonda principal; yield em __close difere; o probe JIT atual não reproduziu o defeito histórico | fixado: yield em __close é recusado; DEBT-053 não é reaberto por uma sonda não reproduzida |
| `LUA54-CORO-CLOSE` | testado | saída idêntica na sonda principal; __close vê a thread que fecha no fork; a referência vê a corrotina fechada | fixado: __close roda na thread que fecha, não na corrotina fechada |
| `LUA54-GC-GENERATIONAL` | parcial | fork=LUA54-GC-GENERATIONAL=n(2),boolean(true),s("incremental"),n(2),boolean(true),s("incremental"),n(2),boolean(true),s("incremental"); Lua 5.4.9=LUA54-GC-GENERATIONAL=n(2),boolean(true),s("generational"),n(2),boolean(true),s("incremental"),n(2),boolean(true),s("generational") | fixado: declared deviation ADR-019: collector sempre incremental |
| `LUA54API-RESETTHREAD` | parcial | raw difere no caso 3 e no caso 6 exclusivo; após normalização limitada, casos comuns são idênticos | fixado: diferenças de thread/resume são deliberadas e documentadas |
| `LUA55-GLOBAL-KW` | testado | saída idêntica na sonda principal; existing global é aceito no fork; duplicado falha na compilação contra erro em execução na 5.5 | fixado: declared deviation para declaração duplicada; existing global também difere |
| `LUA55-CALL-CHAIN` | testado | fork=LUA55-CALL-CHAIN=OK:s("end") \| ERR:CALL; Lua 5.5.1=LUA55-CALL-CHAIN=OK:s("end") \| ERR:CHAIN_LIMIT; a cadeia passa argumentos diferentes dos intermediários; o teste fixa esse desvio | fixado: BEHAVIOUR-PIN: argumentos dos chamáveis intermediários |

## Cobertura insuficiente

| ID | veredito | o que falta |
|---|---|---|
| `LUA52-SEARCHPATH` | COBERTURA_INSUFICIENTE | somente a presença de package.searchpath; faltam busca, nomes retornados e erros |
| `LUA52-UPVALUEID` | COBERTURA_INSUFICIENTE | a sonda verifica id não-nulo e presença de upvaluejoin; faltam join e identidade compartilhada |
| `LUA52-IO-READ-L` | DESVIO | a sonda principal é uma amostra; *L coincide, mas a forma L sem asterisco difere e não há cobertura integral de I/O |
| `LUA52-IO-LINES-FMT` | COBERTURA_INSUFICIENTE | há uma amostra *n e testes básicos de io.lines; faltam formatos, EOF e erros |
| `LUA52-COLLECTGC-OPTS` | DESVIO | isrunning é testado; a semântica de generational não tem teste dedicado suficiente |
| `LUA52API-COPY` | COBERTURA_INSUFICIENTE | três casos C são uma amostra; faltam índices inválidos, alias e bordas de stack |
| `LUA53-IDIV-CDATA` | COBERTURA_INSUFICIENTE | há testes FFI no x86-64, mas Lua oficial não oferece FFI e o PPC atual falha nesses casos |
| `LUA53-BITOPS` | COBERTURA_INSUFICIENTE | há uma expressão e regressões de shift; faltam &, \|, ~, erros e casos-limite |
| `LUA53-ESC-U` | COBERTURA_INSUFICIENTE | há uma amostra \u{41}; faltam faixas, código inválido e erros |
| `LUA53-TABLE-MOVE` | COBERTURA_INSUFICIENTE | há uma amostra simples; faltam sobreposição, limites, erros e __index |
| `LUA53-MATH-RANDOM` | DESVIO | intervalos normais são testados; a interface random(0) difere e a distribuição de PRNG não é oráculo de bits |
| `LUA53-MATH-FLOOR-INT` | COBERTURA_INSUFICIENTE | math.type em uma amostra não prova subtype inteiro real nem todos os limites |
| `LUA53-REMOVED-ALIASES` | COBERTURA_INSUFICIENTE | a sonda principal só verifica tipos; legacy_surface testa alguns aliases, não todos |
| `LUA54-FOR-READONLY` | COBERTURA_INSUFICIENTE | a build com LUAJIT_ENABLE_LUA55COMPAT não tem resultado comportamental legível; o passo extra do CI está skipped |
| `LUA54-RANDOM-INT` | COBERTURA_INSUFICIENTE | há amostras de intervalo e valor inteiro, mas não há prova de subtype inteiro real/64 bits; random(0) é sonda separada |
| `LUA54-GC-GENERATIONAL` | DESVIO | o teste declara o desvio do collector; a transição generational/incremental não é implementada |
| `LUA54API-RESETTHREAD` | DESVIO | a sonda C é uma amostra e o raw difere no caso 3 e no caso 6 exclusivo do fork |

## Diferenças fora do escopo principal

- `LUA52-ENV`: o modo óptico `tE` tem testes dedicados em `52_base.lua`; a sonda `local _ENV` sem `E` (`targeted:env_default`) é o desvio declarado de DEBT-032 e não é usada como falha desse contrato óptico.
- `LUA55-TABLE-CREATE`: o comportamento funcional tem testes dedicados; o texto `'?'` contra `'create'` é DEBT-052 e fica separado do contrato funcional.
- `LUA54-RANDOM-INT`: `random(0)` não é `random(m,n)`; a sonda de interface é registrada separadamente e a distribuição de PRNG não é usada como prova de bits.
- `LUA53-UTF8`: a aridade de `utf8.offset` da 5.5 não reescreve a linha 5.3; a diferença fica em `LUA55-UTF8-OFFSET` e na sonda dirigida.

## Validação externa atual

- CI `52819446469` e multiarch `52819446787`: API e página pública marcam `success` para o HEAD auditado `201ee5c6e43cebc939cdb2335451c65a42c183d3`. Isso valida o HEAD versionado na evidência, não os artefatos de auditoria nem um commit de publicação posterior.
- **PPC atual não está validado**: run `52819446787`, job `163501144519`; a API mostra job/passos `success`, mas as anotações públicas mostram `Process completed with exit code 1`, `851 tests, 826 passed, 15 failed, 10 skipped`, guest Illegal instruction e `pending and unresolved`. Os 15 nomes estão no JSON `ci.ppc.failed_cases`.
- Download de `ppc-logs` (artifact `18268817748`) e endpoint de logs falharam com `EOF`; a evidência usada é a página pública do job, não uma afirmação de logs integralmente inspecionados.
- Flags `LUAJIT_ENABLE_LUA55COMPAT`: job `163501143494` é `success`, mas o passo extra está `skipped`; não usar isso para promover `LUA54-FOR-READONLY`.

## Fontes oficiais 5.2.4

- `/tmp/lua-official/lua-5.2.4/ldblib.c`:64-72 — db_setuservalue exige full userdata e, quando o segundo valor não é nil, exige tabela; números/strings são rejeitados. SHA-256 `1224e99e251a81801df7a4df9f52afa97d9bf24c2e0b16f831305c6a291742c0`.
- `/tmp/lua-official/lua-5.2.4/ltablib.c`:137-150 — table.unpack usa luaL_len para o limite padrão e lua_rawgeti para os elementos; não segue __index. SHA-256 `ec757268c2778cbe283cc6d2837cfdca906519590670ccac2dfaffa14d40bd18`.
- `/tmp/lua-official/lua-5.2.4/lstrlib.c`:833-855 e 946-948 — string.format("%q") usa luaL_checklstring e addquoted; os valores não finitos são convertidos em strings citadas. SHA-256 `d714e043fe6cc0fcc77220e885cbbdd882a7b5e849093c1b3b22438a2d349c13`.

## Proveniência e manifesto

- Gerador e verificador foram exercitados; o manifesto atual tem 323 entradas; o verificador retorna OK.
- No momento da geração, `HEAD` simbólico era permitido somente para arquivos novos do worktree; após o commit, o manifesto é regenerado com hashes reais. Teste negativo confirma rejeição para `src/lib_utf8.c`, que já está no diff de HEAD.
- Origens são atribuídas por caminho. `src/lib_utf8.c` e `src/lib_strpack.c` têm origem de porte da Lua 5.4.9; RISC-V inicial e `src/lj_arch.h` permanecem `não rastreada` sem inferência. Lacunas de proveniência continuam sendo pendências de auditoria, não prova de origem.

## Comandos de validação

- `PYTHONDONTWRITEBYTECODE=1 python3 -B test/tools/audit/render_reports.py`
- `PYTHONDONTWRITEBYTECODE=1 python3 -B test/tools/audit/validate_reports.py`
- `PYTHONDONTWRITEBYTECODE=1 python3 -B tools/docs/divergence_manifest.py`
- `PYTHONDONTWRITEBYTECODE=1 python3 -B tools/docs/divergence.py`
- `make docscheck`
- `make -s compat` (hash da matriz versionada verificado antes/depois)
- Suíte local completa e 50 processos por arquivo: resultados no JSON.
