# 10. Registro de ambiente e compiladores — retomada barata após reinício

Documento versionado + cópia no Dropbox em `/Projects/luajit/ambiente-compiladores/10-ambiente-compiladores.md`. Ao retomar: ler este arquivo e `9-zig-cross-matrix.md` antes de baixar ou sondar qualquer coisa; não repetir download nem sondagem já registrados. Sem segredo, senha ou token neste arquivo.

## 10.1 Regras do ambiente (medidas e registradas)

- Reinício pode apagar `/tmp` e kits locais: reconstruir a partir do Dropbox/repo; não presumir arquivo local (já ocorreu: `/tmp/toolchains`, `/tmp/qemu`, `/tmp/artifacts` perdidos uma vez).
- Snapshot de `/home/user`: teto 128 MB e 10.000 arquivos; acima disso o arquivo não é guardado. No restauro todo arquivo volta com permissão 644 e mesmo mtime: bit de execução se perde — reaplicar `chmod +x` e validar por `sha256sum`; mtime não prova data.
- `/tmp`: declarado tmpfs separado de 992 MB, volátil, fora do snapshot, sem garantia no turno seguinte; medição de 2027-01-01: `df -h /tmp` = `/dev/root` 21G neste boot (discrepância registrada; tratar `/tmp` como volátil de qualquer forma). Compilar e extrair em `/tmp`; preservar só resultado em local seguro. Sem segredo em `/tmp`.
- Pacote apt não persiste entre mensagens; só arquivo sob `/home/user` entra no snapshot.
- Timeout do bash: padrão 30 s (medido 30.075 ms), teto declarado 1800 s; processo em segundo plano com `bash` + `setsid nohup` sobreviveu entre turnos em medição; sem sleep longo para aguardar processo externo.
- Rede de saída pode variar: testar o domínio antes de depender dele. O conector Dropbox roda fora das restrições do terminal e materializa o arquivo no workspace; link temporário `dl.dropboxusercontent.com` já falhou com SSL neste ambiente — não repetir `curl` nesse domínio. PyPI já provou funcionar (`pip download ziglang==0.17.1`).
- `content_hash` do Dropbox não é SHA256: validar por tamanho e SHA256 local.
- `ln` entre `/tmp` e `/home/user` falha: usar `cp`.
- Saída de comando trunca em 20.000 caracteres: preferir `grep -n`, `sed -n` e leitura por offset.

## 10.2 Sistema (medição de 2027-01-01)

- SO/kernel: Linux 6.1.158+ x86_64 (`uname -srm`)
- gcc: `gcc (Debian 12.2.0-14+deb12u1) 12.2.0`
- Python: 3.11.2; GNU Make: 4.3; núcleos: 2; RAM: 3939 MB; disco `/`: 21G

## 10.3 Softwares: origem, caminho, tamanho, SHA256

### Zig 0.17.1 (compilador cruzado preferido: `zig cc`/`zig c++`)

- Origem primária (Dropbox): `/Projects/build-environment/dev/toolchains/zig-0.17.1/zig-x86_64-linux-0.17.1.tar.xz` — 57411036 B, SHA256 `3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a`. Obtenção: conector Dropbox `get_file_content` (materializa no workspace); `curl` no link temporário falhou com `SSL_ERROR_SYSCALL` — não repetir.
- Origem alternativa provada (PyPI): wheel `ziglang==0.17.1` `manylinux_2_12_x86_64`, SHA256 `ea6cc5d87b033cf0aedfbc8f9549a908cae6c50ac31f1698188fa48a74524b54`.
- Binário `zig` (ambas as origens, idêntico): SHA256 `58959f01285c05a74276f09327b551d42ed6006bf325a78dc661a024e314987b`; `zig version` = `0.17.1`.
- Extração: `tar -xJf zig-x86_64-linux-0.17.1.tar.xz -C /tmp/toolchains` → `/tmp/toolchains/zig-x86_64-linux-0.17.1/zig` (após restauro: `chmod +x` + conferir SHA256).
- Cache do Zig durante o turno: `ZIG_GLOBAL_CACHE_DIR=/tmp/zig-cache`, `ZIG_LOCAL_CACHE_DIR=/tmp/zig-cache-local` (preservado entre alvos; volátil entre turnos).

### QEMU user-static (execução sob emulação; obtido do Dropbox antes de compilar — seção 6 do relatório 9)

Origem: `/Projects/build-environment/linux/static/amd64/qemu-user-static/11.1.4/` e `.../7.2/`; download pelo conector `get_file_content`, conferência contra os `SHA256SUMS.txt` dos conjuntos. Os `.upx` são ELF UPX auto-descompactáveis (executam direto, sem upx). Tabela completa (caminho, bytes, SHA256 conferido, versão) na seção 6.1 de `9-zig-cross-matrix.md`; resumo:

| binário | conjunto | bytes | versão |
|---|---|---|---|
| `qemu-aarch64-static` | 11.1.4 | 7235504 | 11.1.4 |
| `qemu-arm-static` | 11.1.4 | 4527984 | 11.1.4 (sem uso: linux-armv7 não compilou) |
| `qemu-loongarch64-static` | 11.1.4 | 4013520 | 11.1.4 |
| `qemu-riscv64-static.upx` | 7.2 | 1609528 | 7.2.22 |
| `qemu-s390x-static.upx` | 7.2 | 1572132 | 7.2.22 |
| `qemu-mips64-static.upx` | 7.2 | 1653516 | 7.2.22 |
| `qemu-mips64el-static.upx` | 7.2 | 1645576 | 7.2.22 |

Sem emulador no inventário: `qemu-aarch64_be-static`, `qemu-ppc64le-static` (só `qemu-ppc-static.upx` 32 bits no conjunto 7.2).

### Demais (do sistema, sem download)

gcc 12.2.0 (HOST_CC nativo ou `zig cc -target x86-linux-musl` para host 32 bits), GNU Make 4.3, Python 3.11.2 (empacotamento determinístico e sondas).

## 10.4 Comandos exatos, na ordem (regime)

1. Inventariar no Dropbox (conector `list_folder`): `/Projects/arena-build-environment`, `/Projects/build-environment`, `/Projects/build-environment/dev/toolchains/zig-0.17.1` — reutilizar o que existir; registrar caminho, tamanho e SHA256. Não tentar apt, npm nem GitHub Releases para baixar software.
2. Obter software pelo conector `get_file_content` (materializa no workspace) — nunca `curl` em `dl.dropboxusercontent.com`. Validar: `sha256sum` + tamanho; `chmod +x` se restauro por snapshot.
3. Extrair em `/tmp`: `tar -xJf <tar> -C /tmp/toolchains`; conferir `zig version` e SHA256 do binário.
4. Sondar triplas em paralelo (cache preservado): `zig cc -target <tripla> /tmp/hello.c -o /tmp/probes/<tripla>.bin`.
5. Compilar por alvo: `make clean && make -j2 CC="zig cc -target <tripla>" HOST_CC=<gcc|zig cc -target x86-linux-musl> TARGET_SYS=<Linux|Windows|Darwin|FreeBSD|OpenBSD|NetBSD> TARGET_STRIP=: [TARGET_LIBS=-lunwind]`. Não alterar código para forçar alvo novo sem registrar como alteração separada com teste.
6. Contornos só de build (sem tocar fonte), quando aplicável: wrapper `/tmp/ccwrap/zigcc-<alvo>` com `-D'__clear_cache(a,b)=__builtin___clear_cache((char *)(a),(char *)(b))'` (s390x, mips64, mips64el); no `lj_vm.S` s390x gerado, `sed .hword->.short`.
7. Executar sob QEMU (musl estáticos, sem `-L`, sem sysroot; `./src/luajit` no lugar pós-build): `LUAJIT_TEST_INTERPRETER="/tmp/qemu/qemu-<arch>-static ./src/luajit"`; suíte completa `test/run.lua`. Regenerar `src/jit/vmdef.lua` fora do `make clean` (senão só `ext_bclist.lua` cai).
8. Empacotar cada sucesso como `luajit-2.1-compat55-<sistema>-<arquitetura>.tar.gz` (tar determinístico: mtime 0, uid/gid 0, `luajit` 0755 + `LICENSE.txt`) e gerar SHA256 do pacote e do `SHA256SUMS.txt` do conjunto.
9. Enviar ao Dropbox `/Projects/luajit/binarios/` pelo conector `upload_file` (`mode=add`; `SHA256SUMS.txt` com `mode=overwrite`); links com `create_shared_link` só com `path`+`settings` (`link_password` é rejeitado).
10. Registrar link, tamanho e SHA256 na tabela do relatório (`9-zig-cross-matrix.md`); alvo só compilado vai marcado como não executado, sem esconder limitação.
11. Commit + push na branch `arena/593541dc-luajit`; não alterar `_VERSION`, `jit.version`, `jit.version_num` nem `LUAJIT_VERSION`; não remover recurso obsoleto; branch `v2.1` intocável.

## 10.5 Tentativas falhas e causa (não repetir às cegas)

- `curl` no link temporário `dl.dropboxusercontent.com`: `SSL_ERROR_SYSCALL` — usar o conector.
- `apt-get`: sem rede/permissão; npm: 404; GitHub Releases (Zig 0.17.1): 404 (sem release nessa versão).
- PyPI `qemu-*` (`qemu-user-static`, `qemu-static`, `qemu-user`, `qemu-binaries`, `qemu-system`, `qemu-static-binaries`, `static-qemu`, `qemu-arm`, `qemu-aarch64`): 404 em todos; `qemu 0.0.0a1` existe mas é tooling de build/debug, sem binários qemu-user — não usado.
- Upload de anexos às releases do GitHub deste ambiente: `gh release upload` = EOF em `uploads.github.com`; POST via `api.github.com` = 404; upload web exige cookie de sessão (token não autentica sessão). Pacotes seguem no Dropbox; release `v2.1-compat55-0.0.34` tem só os 7 assets da CI.
- `create_shared_link` com `link_password`: rejeitado ("Allowed properties: path, settings").
- `ln` entre `/tmp` e `/home/user`: falha — usar `cp`.
- Compilação: `linux-armv7` símbolos `__floatdidf` etc. indefinidos (`lj_ir.c:61`); `linux-ppc64le`/`linux-ppc64` `#error "No support for PPC64"` (`lj_arch.h`); `linux-mips`, `macos-*`, `x86_64-dragonfly`, `x86_64-illumos`, `x86_64-haiku`, `*-android`, `x86_64-serenity`, `x86_64-fuchsia`, `aarch64-fuchsia`, `x86_64-ps4`: Zig "unable to provide libc"; `x86_64-redox`: `UnknownOperatingSystem`; `aarch64-ios`: `stdio.h` não encontrado; `linux-riscv32`, `linux-sparc64`, `wasi-wasm32`: `lj_arch.h:81 Architecture not supported`; `linux-arm-soft`: `ld.lld: undefined symbol __aeabi_cdcmple/__aeabi_cdcmpeq`.
- Execução: suíte cross fora da árvore falha só em `ext_bclist.lua` (vmdef apagado pelo `make clean`) — rodar com `./src/luajit` pós-build; smoke QEMU aarch64/riscv64/loongarch64: FAIL `Symbol not found: isdigit` (musl estático) com suíte verde nos mesmos alvos; s390x/mips64/mips64el (zig-musl + qemu 7.2.22): erro não desenrola (signal 11/PANIC; repro mínimo na seção 6.3 do relatório 9); `linux-x32` direto: ENOEXEC (kernel sem ABI x32), sem qemu-x32.

## 10.6 Estado da fila (2027-01-01)

- Repositório: branch `arena/593541dc-luajit` a partir de `b7bc3d5749e62e940a3e1a106a4497eced075c44` (`v2.1-compat55`); relatório completo em `docs/audit/9-zig-cross-matrix.md` (seções 1–8).
- Binários: **20 pacotes guardados** no Dropbox `/Projects/luajit/binarios/` (15 da seção 7 + 5 da seção 8: NetBSD x86_64/aarch64, OpenBSD aarch64, FreeBSD i386, Linux x32), cada um com link público, tamanho e SHA256 na tabela; `SHA256SUMS.txt` do conjunto: 2135 B, SHA256 `4004be4432360444ae95a5e767fa740a329c77c2ddb99aca1f9cf7c3128dae6c`.
- Execução provada: 8 alvos (5 verdes: linux-x86_64, linux-i386 nativos; linux-aarch64, linux-riscv64, linux-loongarch64 sob QEMU; 3 com falha no desenrolamento de erro: s390x, mips64, mips64el). Compilados não executados: 12. Falhos de compilação: 10 (detalhes na seção 10.5).
- GitHub: release `v2.1-compat55-0.0.34` (id `506114997`) com 7 assets da CI; os 20 pacotes da matriz não anexados (bloqueio de rede registrado no relatório 9, seção 7).
- Nenhum fonte alterado em toda a série: só documentos em `docs/audit/`.

## 10.7 Próximo passo

Nenhum pendente na fila aprovada. Ao retomar: (1) ler este registro e o relatório 9; (2) reextrair Zig e QEMU do Dropbox para `/tmp` (conector `get_file_content`), `chmod +x`, validar SHA256 contra a seção 10.3; (3) não repetir download nem sondagem já registrados; (4) só abrir frente nova mediante instrução.
