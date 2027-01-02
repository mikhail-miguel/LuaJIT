# Compatibilidade Lua 5.2 → 5.5 no LuaJIT

Este diretório guarda o **histórico por etapa**: o que foi entregue, com que
números, por que cada decisão foi tomada e o que vem a seguir. Tudo aqui é
versionado junto com o código, para que o estado do fork seja auditável sem
depender de ferramentas externas.

> Porta de entrada única da documentação: [`../README.md`](../README.md).
> A lista viva de débitos técnicos (com evidência e prioridade) é
> [`../audit/technical-debt.md`](../audit/technical-debt.md); este diretório
> registra o que **foi feito**, não o que **está quebrado**.

| documento | conteúdo |
|-----------|----------|
| [`01-inventory.md`](01-inventory.md) | inventário completo do que falta para 5.2, 5.3, 5.4 e 5.5, com uso e risco estimados |
| [`02-plan.md`](02-plan.md) | plano por etapas, ordenado por uso × risco, com critérios de aceite |
| [`03-state.md`](03-state.md) | estado atual: etapas concluídas, testes, números do binário |
| [`12-ciclo-continuo-0.0.35.md`](12-ciclo-continuo-0.0.35.md) | relatório da rodada contínua após a release 0.0.35: matriz, gates, medição e decisões pendentes |
| [`04-decisions.md`](04-decisions.md) | decisões de arquitetura (ADRs) e o raciocínio por trás delas |
| [`05-pending.md`](05-pending.md) | fila curta da próxima etapa e riscos abertos (a lista completa de débitos está em [`../audit/technical-debt.md`](../audit/technical-debt.md)) |
| [`06-style.md`](06-style.md) | diretrizes de documentação e estilo de código, com a tabela de onde já foram aplicadas e onde ainda faltam |
| [`08-upstream-triage.md`](08-upstream-triage.md) | triagem das issues abertas do `LuaJIT/LuaJIT`: o que reproduz nesta árvore, o que fica em aberto e o que falta para provar o resto (ADR-051/052) |
| [`07-estimate-ports.md`](07-estimate-ports.md) | estimativas dos três portes do item 12 (RISC-V, s390x, LoongArch) — aprovados na ordem — e o resultado medido do item 10 (`luajit-gdb.py`, feito na etapa 22) |
| [`09-riscv64-port.md`](09-riscv64-port.md) | o porte de RISC-V 64 (item 12a): origem e licença, o delta que esta árvore teve de escrever, o que prova, o que fica declarado (ADR-054) |
| [`10-s390x-port.md`](10-s390x-port.md) | o porte de s390x (item 12b), o único alvo big-endian: origem e licença, os oito defeitos do delta, a comparação honesta com o `ppc` que não termina a suíte, e as duas lacunas declaradas (ADR-055, DEBT-065/066) |
| [`11-loongarch64-port.md`](11-loongarch64-port.md) | o porte de LoongArch64 (item 12c): os 20 commits do PR upstream #875, o que esta árvore teve de escrever com o sintoma medido de cada item, a prova de construção e o que só o CI pode dizer (ADR-060) |
| [`matrix.md`](matrix.md) | matriz de conformidade **gerada** por `test/tools/inventory.lua` |
| [`baseline.txt`](baseline.txt) | snapshot legível por máquina da matriz, usado para medir progresso entre etapas |
| [`../audit/`](../audit/technical-debt.md) | catálogo de débitos técnicos, relatório da auditoria 6c e as estimativas medidas antes do código (`debts063-estimate.md`, `gc54-estimate.md`) |
| [`../releases/`](../releases/README.md) | índice das releases publicadas e as notas que foram para o GitHub |

## Como medir progresso

```sh
make test          # suíte de regressão + conformidade (JIT ligado e desligado)
make inventory     # regenera matrix.md e baseline.txt
make bench         # micro-benchmarks; roda antes e depois de cada etapa que toca a VM
make compat        # = test + inventory
```

`make inventory` imprime o total de checks conformes. Cada etapa concluída
aumenta esse número e a diferença fica registrada em `baseline.txt`.

## Princípios

1. **Lua 5.1 nunca quebra.** Toda funcionalidade nova é aditiva. O que muda de
   comportamento em versões posteriores (por exemplo `select(-1)`) fica atrás de
   um ponto de decisão explícito, documentado em `04-decisions.md`.
2. **Nada entra sem teste.** Cada compatibilidade nova traz um caso em
   `test/cases/`, que roda com JIT ligado e desligado.
3. **Desempenho é requisito.** O caminho rápido do LuaJIT (interpreter + trace
   compiler) não pode regredir por causa de compatibilidade; quando a mudança
   toca a VM, a etapa inclui medição antes/depois.
4. **Nada de versão antiga é removido sem conflito concreto.** O objetivo é
   ser compatível com *todas* as versões do Lua ao mesmo tempo: `math.mod` e
   `math.fmod`, `package.loaders` e `package.searchers`, `setfenv` e `load`
   com ambiente convivem. A regra é executável em
   `test/cases/legacy_surface.lua` (ADR-012).
5. **Desvio documentado é melhor que desvio silencioso.** Se uma
   funcionalidade não pode ser emulada fielmente (por exemplo o subtipo
   `integer` de 64 bits), ela é marcada `PARTIAL` na matriz e explicada.
