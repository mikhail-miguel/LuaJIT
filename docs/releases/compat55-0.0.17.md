# LuaJIT 2.1 compat55-0.0.17: compatibilidade parcial com Lua 5.5

Décima sétima release de compatibilidade deste fork. **Uma mudança de
comportamento:** `table.isarray()` passa a existir. É **extensão de fork**
(nenhuma versão de referência do Lua a tem), então a matriz **não** muda
(ADR-046). Com ela fecha o bloco das quatro `table.*` do OpenResty.

* Tag: `v2.1-compat55-0.0.17` — âncora dos artefatos desta página.
* **Commit exato da base herdada do LuaJIT: `b82d612`** (`v2.1`, intocada).
  Todo o trabalho está em `v2.1-compat55`; a diferença entre as duas é
  `git log b82d612..v2.1-compat55`.
* Binário: `luajit-2.1-compat55-0.0.17-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.17-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.17-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.17-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **331 casos, 662 execuções** (JIT ligado + desligado), verdes nos dois
  modos e em todas as arquiteturas do CI (x86-64, arm64 nativo, arm e ppc sob
  qemu). Matriz **89 verificações — 61 OK, 6 partial, 22 absent**, inalterada.
  Catálogo **54 itens — 4 abertos, 50 fechados**, nenhum P1 aberto, inalterado.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.

## O que muda comportamento

**`table.isarray(t)` (openresty, item 6 da fila do inventário de forks).** Diz se
a tabela é "array puro". O nome sugere contiguidade e a origem **não** verifica
contiguidade: a parte array é indexada por inteiro por construção, então só a
parte node é examinada, e a chave ali precisa ser um número inteiro.

Consequências, todas medidas na origem compilada antes de escrever código:

* **buraco não importa** — `{[3]=3, [5]=5}` e `{"a", nil, true}` são arrays;
* **zero e negativo inteiros também não** — `{[0]=0}` e `{[-1]=1}` são arrays
  (a regra é sobre o tipo da chave, não sobre a posição);
* chave fracionária, string, booleana ou tabela derruba;
* tabela vazia é array, inclusive criada com capacidade de hash
  (`table.new(0, 20)`).

*Prova diferencial:* `test/tools/refprobe/table_isarray.lua` roda **igual** sob o
fork do OpenResty compilado do `refs/remotes/fork/openresty_luajit2`
(LuaJIT 2.1.1796874287) e sob esta árvore — **22 linhas idênticas**, incluindo os
três exemplos da documentação da origem, os buracos, as chaves float integrais e
fracionárias, zero e negativas, as quatro famílias de chave não numérica e a
mensagem de erro de argumento.

**O traço usa a mesma guarda do `isempty`.** A resposta é calculada no momento
da gravação e a chamada em tempo de execução fica como guarda: um traço gravado
numa tabela array sai do traço assim que aparece uma chave string.

*Contraprova:* removendo a guarda do gravador, o caso
`test/cases/ext_table_isarray.lua` falha em "a trace recorded on an array leaves
it when a string key appears"; com a guarda, os 10 testes (20 execuções) passam.

## O que entra sem mudar comportamento

* `test/cases/ext_table_isarray.lua` — 10 testes, dois modos: os exemplos da
  documentação da origem, buracos, chaves integrais e fracionárias, zero e
  negativas, as quatro famílias de chave não numérica, tabela vazia com
  capacidade, erro de argumento, laço quente e a prova da guarda no traço.
* `test/cases/legacy_surface.lua` passa a exigir `table.isarray` entre as
  extensões que nenhuma etapa pode remover.
* `docs/compat/01-inventory.md`: linha nova na tabela das extensões do fork, com
  origem, contrato e a sonda que a prova. Com isso as quatro `table.*` do
  OpenResty estão na árvore, na suíte e com sonda.

## Pendências declaradas

* A mensagem de erro de argumento sai com `'?'` no nome da função (DEBT-052,
  desvio declarado na etapa 10), igual na origem.
* "Chave negativa é array" é o comportamento da origem, medido e fixado; não é
  corrigido aqui — mudá-lo seria divergir sem motivo.
* Sem linha de matriz para a função, e não haverá enquanto nenhuma versão de
  referência do Lua a adotar (ADR-046).
* `LUA54-ISTAILCALL` segue ABSENT (ADR-039); os 6 PARTIAL não mudaram.
* DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado com a próxima mudança de
  bytecode. Esta release não mexe no bytecode.
* O resto da fila do inventário (itens 7 a 12) **não** entrou aqui.
