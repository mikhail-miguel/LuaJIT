# `tools/toolchain` — a rodada de toolchain antes de um porte

`probe.yml` (`.github/workflows/toolchain.yml`) responde duas perguntas **antes**
de qualquer linha de porte, e responde com números:

1. **o cross compiler existe na imagem que o resto do CI usa?** A estimativa de
   [`07-estimate-ports.md`](../../docs/compat/07-estimate-ports.md) diz que o do
   LoongArch64 **não** está no `debian:bookworm`. A sonda instala em
   `debian:bookworm` e em `debian:trixie` e publica a mensagem de cada uma
   (falha de `apt` numa, versão do `gcc` na outra);
2. **quanto custa?** tempo de instalação, tamanho em disco do conjunto
   (`gcc-cross` + sysroot) e se o par compilador+emulador produz um convidado que
   roda (um `hello` com `floor`/`fmod`, o mesmo do passo de isolamento do job
   `qemu`).

Nada aqui afirma nada: é bancada de medida, como o `diag.yml`. Este diretório
existe para que um push que o toque dispare a sonda (o `workflow_dispatch` exige
o arquivo na branch padrão, que esta branch não é).

O que **não** se faz nesta rodada: escrever porte, importar os 12 commits do
LoongArch64, ou tocar `lj_ccall.c`. O custo de rebase daqueles hunks de 2022 em
código compartilhado é assunto da rodada seguinte, com o número da toolchain na
mão.
