# Próxima versão de compatibilidade (rascunho)

* `utf8.charpattern` passa a incluir NUL em `gmatch` e `gsub`. Código
  que comparava o texto do padrão ou ignorava NUL verá a diferença.
* Matriz de 89 verificações: 63 OK, 6 parciais e 20 ausentes. A compatibilidade
  com Lua 5.5 continua parcial. Os 20 desvios estão classificados na ADR-064.
* Novas sondas para random, modos do coletor e reutilização após reset.
* O fechamento com `<close>` continua a exigir o interpretador nos caminhos
  com BC_TBC. A tentativa de gravação foi revertida (DEBT-002).
