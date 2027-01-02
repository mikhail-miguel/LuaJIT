# Resultado da rodada de compatibilidade (plano docs/compat/02-plan.md)

Data: 2027-01-02-08-48-34 · Branch: `arena/021ad84a-luajit` (pr_open) · HEAD: e5eba0e · `v2.1-compat55` e `v2.1` não tocados.

## Ações
1. Árvore local reconciliada com `origin/arena/021ad84a-luajit` (`c4e17cf`). Cópia da árvore anterior preservada em `/home/user/backups/` (fora do repositório; não versionada).
2. Linha de base: `make` OK; `make test` **866 tests, 856 passed, 0 failed, 10 skipped (on+off)**; `make debtcheck` **79 itens, 5 abertos (0 executáveis, 1 bloqueado, 4 de decisão), 74 fechados**; `make inventory` **89 verificações: 62 OK, 7 partial, 20 absent** (matriz regenerada, sem diferença).
3. Defeito encontrado e corrigido: `make docscheck` falhava (`diff=325; registros=323`) por `src/lj_aeabi.S` e `docs/builder/REGISTRO-LOTE.md` fora do manifesto. Registrados em `docs/audit/divergence-manifest.json`. Depois: `OK; diff=325; registros=325`.
4. `docs/compat/02-plan.md`: etapas 6 e 7 marcadas concluídas (conforme `03-state.md`); etapas 8 e 9 marcadas pendentes com a verificação.

## Etapas do plano
| etapa | estado |
|---|---|
| 0–7 | concluídas (conforme plano e `03-state.md`) |
| 8 — C API 5.2+ | **pendente**, não iniciada: `lua_rawlen`, `lua_compare`, `lua_rotate`, `lua_absindex`, `lua_pushglobaltable`, `luaL_requiref`, `luaL_tolstring`, `luaL_len`, `luaL_getsubtable`, `lua_geti/seti`, `lua_isinteger` ausentes de `src/lua.h`/`src/lauxlib.h`; `test/api/` inexistente |
| 9 — C API 5.4+ | **pendente**: `lua_newuserdatauv`, `lua_setcstacklimit` ausentes; `lua_closethread` só interno |

## Não feito nesta rodada
- Etapas 8 e 9 (código, testes em C `test/api/`, matriz).
- Medição de desempenho (`make bench`) antes/depois: não há alteração de VM.
- Execução JIT ligado/desligado dedicada por etapa: a suíte geral já roda nos dois modos (866 execuções).
- `make compat` completo (inclui alvos cruzados e QEMU): não executado aqui.
- Cross-compilação de alvos e QEMU: fora do escopo deste Construtor (ver `docs/builder/REGISTRO-LOTE.md`).

## Commits
- `e5eba0e` docs(compat): sincroniza estado do plano e registra divergências do lote do Construtor.
