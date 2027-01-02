# Ciclo contínuo de compatibilidade após a 0.0.35

## Resultado

Rodada de investigação, medição e validação na branch `v2.1-compat55`, iniciada
no commit `6e109d9cf25769867159a64467e006bd1ecc4091`. A revisão não encontrou
débito executável novo: o catálogo mantém 81 itens, 78 fechados e 3 abertos,
todos dependentes de decisão (DEBT-051, DEBT-065 e DEBT-066). Não foi introduzida
mudança de runtime nem alterada a superfície Lua 5.1.

A tentativa de desenrolar a reversão de bytes em `string.pack/unpack` para
valores de 4 e 8 bytes passou os testes funcionais, mas não demonstrou ganho
reprodutível; foi descartada. O código mantém o caminho genérico existente.

## Compatibilidade e testes

`make inventory` regenerou a matriz pelo binário construído. Ela permaneceu em
89 verificações: **73 OK, 9 parciais e 7 ausentes**. Os hashes dos arquivos
gerados coincidem com a linha de base congelada:

| arquivo | SHA-256 |
|---------|---------|
| `matrix.md` | `ed82d970e299ec7438216aae545d9b4e52d75434cffd277819762ed3e9687018` |
| `baseline.txt` | `d4bb00df489782553dcdf08e6e953e2262789184ab75a1739cfc9bebb733c9da` |

O caso dedicado `53_strpack.lua` passou com JIT ligado e desligado: **42 testes,
42 aprovados, 0 falhas e 0 pulos**. `make -s compat` concluiu com **906
execuções, 896 aprovadas, 0 falhas e 10 pulos**: dois casos de `__gc` já
habilitados por padrão e oito sondas exclusivas de arm64, não aplicáveis ao
host x86-64. As sondas locais, a ABI do FFI (16/16), o smoke test, o teste do
runner, a verificação do vstack e a montagem das VMs de RISC-V, s390x e
LoongArch64 também passaram. Não houve execução local de QEMU nem comparação
com binários de referência Lua 5.2–5.5; portanto, esta rodada não comprova a
execução desses alvos, que dependem dos gates de arquitetura/CI existentes.

`make -s asan` também passou: compilação com AddressSanitizer, sonda `gdecl`
(36 estados, nenhuma falha), suíte completa (906 execuções, 896 aprovadas,
10 pulos, nenhuma falha), dois testes adicionais (2/2) e sonda `tabgc` com
1000 finalizações de `lua_close` e a ordem esperada de finalização de userdata
e tabelas. Não foram reportados erros do ASan. A build ASan foi substituída por
uma build normal após a validação.

## Medição de desempenho

Ambiente: Linux x86-64, GCC 13.3.0, LuaJIT 2.1.1798854571. A carga específica
executou 500.000 operações por amostra, JIT ligado, melhor de 7 rodadas; os
valores são milissegundos. “Candidato” é a reversão desenrolada; “mantido” é o
código original medido após descartá-la.

| formato | `pack` candidato | `pack` mantido | `unpack` candidato | `unpack` mantido |
|---------|-----------------:|---------------:|-------------------:|-----------------:|
| `=d` | 25,10 | 24,53 | 19,41 | 19,38 |
| `>d` | 25,73 | 25,63 | 22,23 | 21,04 |
| `=f` | 27,91 | 26,28 | 22,28 | 21,92 |
| `>f` | 26,93 | 26,04 | 22,52 | 22,08 |

O candidato não melhorou os formatos medidos de forma consistente; `unpack`
big-endian regrediu aproximadamente 5,7% em `>d`. Portanto, não atende ao
critério do plano para aceitar otimização. `make -s bench` também foi executado
no caminho mantido (melhor de 5, JIT ligado): `ipairs` em tabela simples,
2,28 ms; `ipairs` via `__index`, 18,61 ms; `//`, 1,22 ms; `/`, 1,27 ms;
concatenação de strings, 15,40 ms. São medidas indicativas do host, sem
afirmação de ganho frente a uma comparação intercalada.

## Estado, decisões e limitações

No início da rodada, a branch pública e remota `v2.1-compat55` estava em
`6e109d9cf25769867159a64467e006bd1ecc4091`; `v2.1` estava em
`b82d612fe6d4d9901e63cb9fb9d7ddd201b03180`. Os três débitos em aberto exigem
decisão antes de prosseguir: opcode/versão de bytecode para `global` (DEBT-051),
callbacks FFI C→Lua no s390x (DEBT-065) e sinal de zero em `floor/ceil` no
s390x (DEBT-066). Nenhum foi alterado por inferência.

O build local emitiu os avisos já existentes de label `recbit` não usada e de
`.note.GNU-stack` ausente em `lj_aeabi_dyn.o`; nenhum aviso novo veio desta
rodada. O resultado versionado desta execução acompanha este relatório e a
atualização do estado da compatibilidade.
