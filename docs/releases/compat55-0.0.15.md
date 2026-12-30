# LuaJIT 2.1 compat55-0.0.15: compatibilidade parcial com Lua 5.5

Décima quinta release de compatibilidade deste fork. **Uma mudança de
comportamento:** a função `table.clone()` passa a existir. Ela é **extensão de
fork**, não compatibilidade com o Lua — nenhuma versão de referência tem essa
função —, e por isso a matriz **não** muda (ADR-046).

* Tag: `v2.1-compat55-0.0.15` — âncora dos artefatos desta página.
* **Commit exato da base herdada do LuaJIT: `b82d612`** (`v2.1`, intocada).
  Todo o trabalho está em `v2.1-compat55`; a diferença entre as duas é
  `git log b82d612..v2.1-compat55`.
* Binário: `luajit-2.1-compat55-0.0.15-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.15-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.15-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.15-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **329 casos, 658 execuções** (JIT ligado + desligado), verdes nos dois
  modos e em todas as arquiteturas do CI (x86-64, arm64 nativo, arm e ppc sob
  qemu). Matriz **89 verificações — 61 OK, 6 partial, 22 absent**, inalterada.
  Catálogo **54 itens — 4 abertos, 50 fechados**, nenhum P1 aberto, inalterado.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.

## O que muda comportamento

**`table.clone(t)` — cópia rasa de uma tabela (openresty `617f1183`, item 4 da
fila do inventário de forks).** A semântica é a da origem, não uma interpretação
dela: cópia rasa (tabelas e strings aninhadas são compartilhadas), **metatabela
não copiada**, cópia é uma tabela nova (escrever nela não toca a original), valor
de tabela na parte hash preservado, segundo argumento ignorado e erro de
argumento com a mensagem da biblioteca.

*Prova diferencial:* `test/tools/refprobe/table_clone.lua` roda **igual** sob o
fork do OpenResty compilado do `refs/remotes/fork/openresty_luajit2`
(LuaJIT 2.1.1796874287) e sob esta árvore — 13 linhas, idênticas, incluindo as
mensagens de erro. O caso `test/cases/ext_table_clone.lua` (8 testes, dois
modos) fixa os mesmos pontos na suíte, mais "o resultado é o mesmo com o JIT
ligado e desligado" e "o traço do laço quente compila".

Detalhe que exigiu código e não só cópia: o duplicador de tabela que o `BC_TDUP`
usa em tempo de carga anula valor de tabela na parte hash, porque é assim que o
compilador marca chave morta. Uma cópia em tempo de execução sobre ele perderia
entradas — `lj_tab_clone()` compartilha a implementação por um parâmetro e
preserva o valor. A sonda verifica exatamente esse caso.

Registro: `require "table.clone"` devolve a função e instala o campo em `table`,
como `table.new` e `table.clear` e como na origem (submódulo pré-carregado).

## O que entra sem mudar comportamento

* `test/tools/refprobe/README.md` — as regras das sondas que precisam ser um
  programa (referência nomeada, linhas estáveis, divergência declarada em ADR).
* `test/cases/legacy_surface.lua` passa a exigir `table.clone` entre as
  extensões do fork que nenhuma etapa pode remover.
* **ADR-046** — extensão de fork entra na biblioteca, na suíte e numa sonda; a
  matriz fica só com o que existe em versão de referência. Vale também para
  `table.isempty`/`nkeys`/`isarray`, `jit.prngstate` e `lua_hashstring`, que
  estão na fila.
* `docs/compat/01-inventory.md` ganhou a tabela "Extensões do fork (fora da
  matriz)", com origem e contrato de cada uma.

## Pendências declaradas

* A mensagem de erro de argumento sai com `'?'` no lugar do nome da função —
  é o DEBT-052, desvio declarado na etapa 10, e vale igual na origem.
* Não há linha de matriz para `table.clone` nem haverá enquanto nenhuma versão
  de referência do Lua a adotar (ADR-046).
* `LUA54-ISTAILCALL` segue ABSENT (ADR-039); os 6 PARTIAL não mudaram.
* DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado com a próxima mudança de
  bytecode. Esta release não mexe no bytecode.
* O resto da fila do inventário (itens 5 a 12) **não** entrou aqui.
