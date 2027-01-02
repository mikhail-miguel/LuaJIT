# Resultado da rodada: etapas 8 e 9 do plano de compatibilidade

Branch: arena/021ad84a-luajit. Commits: 3f9049b (etapa 8), 8ae239f (registro de divergências), 7f80ae7 (etapa 9).

- make capitest: 35 testes por modo (JIT ligado e desligado), 0 falhas.
- make test: 866 tests, 856 passed, 0 failed, 10 skipped (on+off).
- make docscheck: OK, diff=329, registros=329.
- Matriz (make inventory): 89 verificações, 74 OK, 7 partial, 8 absent.

Pendências declaradas: etapas 4 e 5 do plano aparecem como pendentes na tabela de 02-plan.md; fila do Builder 7/12.
Limitação: lua_newuserdatauv com nuvalue > 1 lança erro (um único uservalue por userdata).
