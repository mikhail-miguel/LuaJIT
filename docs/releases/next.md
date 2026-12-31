# Próxima versão de compatibilidade

* `utf8.charpattern` passa a incluir NUL em `gmatch` e `gsub`. Código
  que comparava o texto do padrão ou ignorava NUL verá a diferença.
* Matriz de 89 verificações: 63 OK, 6 parciais e 20 ausentes. A compatibilidade
  com Lua 5.5 continua parcial. Os 20 desvios estão classificados na ADR-064.
* Novas sondas para random, modos do coletor e reutilização após reset.
* O fechamento com `<close>` continua a exigir o interpretador nos caminhos
  com BC_TBC. A tentativa de gravação foi revertida (DEBT-002).
* A revisão de RISC-V passa a comparar a origem antes de cada versão.
  As sondas de s390x e RISC-V verificam declarações globais, sinal do zero
  e disponibilidade de callbacks. O s390x continua sem callbacks FFI.
* O fork permite inicializar um global existente. Lua 5.5.1 recusa essa
  operação. O sinal do zero em floor e ceil depende do modo numérico.
  A ADR-065 registra os resultados por versão. A VM permanece inalterada
  nesta revisão de contratos.
