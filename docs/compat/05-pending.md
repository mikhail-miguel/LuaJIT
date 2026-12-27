# 05 — Pendências e próximos passos

Lista viva. Cada item tem dono implícito (a próxima etapa), impacto e o que
destrava. Ordem = ordem de execução.

## Bloqueantes da próxima etapa

Nenhum.

## Concluído na Etapa 1

- [x] `rawlen(v)` e gravação de IR (`recff_rawlen`)
- [x] `table.pack(...)` (com `n`) e `table.unpack`
- [x] `package.searchers` como alias da mesma tabela
- [x] `coroutine.running()` devolvendo `(co, ismain)`
- [x] `debug.getuservalue` / `debug.setuservalue`
- [x] `string.format("%q", x)` numérico recarregável (`1e9999`, `(0/0)`, `3`)
- [x] Flag `LJ_52LIB` separado do `LJ_52` (ver ADR-008)

## Fila de trabalho

### Pendências herdadas da Etapa 1

- [ ] `debug.getlocal(level, -n)` para varargs (5.2) — o `lua_getlocal` deste
      build não trata índice negativo; exige entender o layout do frame
      (`debug_localname`). Adiado: baixo uso, risco desproporcional agora.
- [ ] `table.unpack` honrar `__index` — hoje é alias da `unpack` 5.1 (raw).
      Honrar o metamétodo tira o laço interno do trace compiler; decisão
      registrada como `PARTIAL` na matriz.

### Etapa 2 — metatabela da 5.2 (próxima)

- [ ] `__len` para tabelas (caminho sem metatabela não pode ficar mais lento).
- [ ] `__pairs`/`__ipairs`.
- [ ] `ipairs` honrando `__index`.
- [ ] `__gc` para tabelas: **só** se `make bench` não regredir; senão virar
      desvio documentado.
- [ ] Criar `make bench` (loop numérico, acesso a tabela, chamada de função,
      concatenação) com números no `03-state.md`.

### Etapa 3 — bibliotecas 5.3

- [ ] `src/lib_utf8.c` portado de `lutf8lib.c` (5.4.9).
- [ ] `string.pack/unpack/packsize` portados de `lstrlib.c` (5.4.9).
- [ ] `math.random(m, n)` inteiro e `math.randomseed` com duas sementes.
- [ ] Testes derivados de `testes/utf8.lua` e `testes/strings.lua` do Lua.

### Etapa 4 — aritmética 5.3

- [ ] Opcode `BC_IDIV*` + `MM_idiv` + fold de constantes.
- [ ] Gravação de IR (`IR_DIV` + `FPMATH_FLOOR`) para `//` poder ser compilado.
- [ ] `math.type`, `math.tointeger`, `math.ult`, `math.maxinteger/mininteger`.
- [ ] Bit a bit recusando floats com parte fracionária (com decisão registrada
      sobre o truncamento silencioso atual).
- [ ] Verificar os 7 back-ends (`vm_*.dasc`) — x64 testável aqui, os demais
      apenas por revisão; registrar em "Riscos abertos".

### Etapas 5 a 8

Ver [`02-plan.md`](02-plan.md). Resumo: biblioteca 5.4, linguagem 5.4
(`<close>`), linguagem 5.5, C API.

## Riscos abertos

| risco | impacto | mitigação atual |
|-------|---------|-----------------|
| back-ends não-x64 sem hardware de teste | `//` pode quebrar em ARM/MIPS/PPC | implementação espelha o cluster aritmético existente; marcado como não verificado |
| mudança de bytecode invalida `string.dump` antigo | chunks pré-compilados deixam de carregar | versão do dump em `lj_bcdump.h`; documentar no release notes |
| `math.type` é aproximação (ADR-002) | código que distingue `3` de `3.0` se confunde | desvio documentado e testado (`PARTIAL` na matriz) |
| `__gc` para tabelas pode custar GC | latência em cargas com muitas tabelas | medir antes de aceitar; alternativa é manter desvio |
| suíte é nova e pode ter pontos cegos | regressão escapar | cresce a cada etapa; roda em JIT on/off |

## Dívidas técnicas conhecidas no snapshot base

1. Operadores bit a bit são 32 bits e sem metamétodos — inconsistente com a
   5.3 e com o próprio `bit` library do LuaJIT.
2. Cadeia de `__call` limitada a 7 neste build (5.5 permite 15).
3. `coroutine.wrap` sobre corrotina morta só erra na segunda chamada.
4. `string.rep` com contagem negativa devolve string vazia silenciosamente.
5. `debug.getinfo(f, "u").nparams` existe, mas `params` (nome 5.1) não — código
   antigo que usa `params` recebe `nil`.
