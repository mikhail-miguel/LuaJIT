# LuaJIT 2.1 compat55-0.0.34: binários para 15 combinações de sistema e arquitetura

Agora você pode usar o compat55 no FreeBSD e no OpenBSD, além de Linux e Windows. Esta versão amplia a distribuição. Os 15 pacotes adicionais foram compilados a partir de [`b7bc3d5`](https://github.com/mikhail-miguel/LuaJIT/commit/b7bc3d5749e62e940a3e1a106a4497eced075c44), sem mudanças no código da VM.

[Baixar a versão 0.0.34](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.34)

## Escolha o pacote

Em Linux e BSD, consulte `uname -m`. Procure o sistema e a arquitetura no nome do arquivo. Os pacotes adicionais contêm o executável e a licença.

| Sistema | Suíte concluída sem falhas | Apenas compilação confirmada |
|---|---|---|
| Linux | x86_64, i386, aarch64, riscv64, mips64, mips64el, loongarch64, s390x | aarch64be |
| FreeBSD | x86_64, aarch64 | |
| OpenBSD | x86_64 | |
| Windows | | x86_64, i386, aarch64 |

Dos 15 pacotes, 11 concluíram a suíte de 880 testes. Linux x86_64 e i386 rodaram nativamente. Os outros nove passaram sob QEMU. Os quatro pacotes da última coluna não foram executados nessa validação.

**Windows x86_64.** Há também dois pacotes com `0.0.34` no nome, identificados por `msvc` e `mingw`. São compilações distintas do ZIP genérico da tabela.

**Linux ARM64.** A compilação experimental com musl falhou no teste de `pcall` sob QEMU. Ela não integra os 15 pacotes. A linha Linux da tabela se refere ao arquivo `linux-aarch64.tar.gz` publicado.

## Verifique o download

Baixe o arquivo de somas correspondente na mesma página da versão.

| Arquivo baixado | Lista SHA-256 |
|---|---|
| Pacote de sistema e arquitetura sem `0.0.34` no nome | `SHA256SUMS-matriz-zig.txt` |
| ZIP Windows com `msvc` ou `mingw` | `SHA256SUMS-windows.txt` |
| Fonte, pacote Debian amd64 ou Linux x86_64 com versão no nome | `SHA256SUMS.txt` |

Exemplo para Linux x86_64, no diretório do download:

```sh
sha256sum luajit-2.1-compat55-linux-x86_64.tar.gz
grep 'luajit-2.1-compat55-linux-x86_64.tar.gz' SHA256SUMS-matriz-zig.txt
```

Compare os 64 dígitos antes de extrair. No PowerShell, use `Get-FileHash -Algorithm SHA256` seguido do nome do ZIP.
