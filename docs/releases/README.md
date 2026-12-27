# Releases

Cada etapa do plano ([`../compat/02-plan.md`](../compat/02-plan.md)) que termina
**concluída e validada** vira uma release no GitHub, com binário, código-fonte e
notas. Este diretório é o índice versionado dessas releases: as mesmas notas
que vão para o GitHub ficam aqui, para o estado ficar auditável sem depender da
interface do GitHub.

Regra (ADR-015): a release só sai depois de

1. `make test` verde com JIT **ligado e desligado**;
2. `make inventory` regerado e commitado;
3. `make bench` sem regressão fora do ruído quando a etapa toca a VM;
4. documentação (`01` a `06`) atualizada no mesmo commit;
5. pendências e desvios declarados nas notas.

| release | etapa | tag | commit | notas |
|---------|-------|-----|--------|-------|
| `2.1-compat.3b` | 0 a 3b | `compat-3b` | `12f670f` | [`compat-3b.md`](compat-3b.md) |
| `2.1-compat.4` | 0 a 4 | `compat-4` | `fc16688` | [`compat-4.md`](compat-4.md) |
