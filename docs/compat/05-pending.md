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

### Pós-Etapa 2 (ficou de fora de propósito)

- [ ] `ipairs` honrando `__index` (5.3) — exige editar o fast function do
      iterador nos 7 back-ends; hoje o iterador lê a parte array direto.
- [ ] `__gc` para tabelas (5.2) — risco alto no GC do LuaJIT; ver ADR-010.
- [x] `make bench` criado (`test/tools/bench.lua`) com números no `03-state.md`.

### Etapa 3b — resto das bibliotecas 5.3 (em andamento)

- [x] `utf8` completa (porte do 5.4.9), com `lax`.
- [ ] `string.pack` / `string.unpack` / `string.packsize`.
- [ ] `math.random` com semântica inteira da 5.3 (`math.random(0)`).
- [ ] Reabilitar `ipairs` honrando `__index` (herdado da Etapa 2).

### Etapa 3 original (referência)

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

## Pendências descobertas nas etapas 1 e 2

0. `utf8.charpattern` não casa byte NUL (motor de padrões 5.1): usar `utf8.len`
   ou `utf8.codepoint` para dados binários; corrigir exigiria tornar o motor de
   padrões "length aware" (5.2), fora do escopo desta fase.
1. `#cdata` falha neste snapshot, inclusive para VLAs (`ffi.new("int[?]", 4)`),
   embora o upstream suporte VLA. Pré-existente, registrado como
   `PENDING-CDATA-LEN`. `lj_meta_lookup` não encontra o `__len` do cdata.
2. `debug.getlocal(level, -n)` (varargs) não implementado.
3. `table.unpack` não honra `__index` (alias da `unpack` 5.1, raw).
4. `debug.setuservalue` aceita apenas tabela (armazena o ambiente).
5. `__call` em cadeia quebra em 7 níveis neste build.

## Dívidas técnicas conhecidas no snapshot base

1. Operadores bit a bit são 32 bits e sem metamétodos — inconsistente com a
   5.3 e com o próprio `bit` library do LuaJIT.
2. Cadeia de `__call` limitada a 7 neste build (5.5 permite 15).
3. `coroutine.wrap` sobre corrotina morta só erra na segunda chamada.
4. `string.rep` com contagem negativa devolve string vazia silenciosamente.
5. `debug.getinfo(f, "u").nparams` existe, mas `params` (nome 5.1) não — código
   antigo que usa `params` recebe `nil`.
