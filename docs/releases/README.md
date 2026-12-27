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
| `2.1-compat.4` | 0 a 4 | `compat-4` | `3cf3697` | [`compat-4.md`](compat-4.md) |

### Estado da publicação (compat-4)

Publicada em https://github.com/mikhail-miguel/LuaJIT/releases/tag/compat-4
com as notas completas. Os três anexos (binário, fonte e `SHA256SUMS.txt`)
**não subiram**: `uploads.github.com` responde `EOF` a partir do ambiente que
publicou, o mesmo bloqueio da `compat-3b`. Os tarballs verificados estão em
`release-artifacts/` (fora do git) e no artefato de CI; para anexá-los:

```sh
make clean && make && make test
gh release upload compat-4 luajit-2.1-compat-4-linux-x86_64.tar.gz \
                          luajit-2.1-compat-4-src.tar.gz SHA256SUMS.txt
```

Ou disparar [`.github/workflows/release.yml`](../../.github/workflows/release.yml)
com a tag `compat-4` — ele reconstrói, roda a suíte e anexa os tarballs.
