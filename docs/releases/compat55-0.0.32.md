# LuaJIT 2.1 compat55-0.0.32: compatibilidade parcial com Lua 5.5

Trigésima segunda release de compatibilidade deste fork. A etapa 38 fecha a
validação do **Windows x86-64** com os dois toolchains pedidos: **MSVC x64** e
**MinGW-w64/UCRT64**. A release `0.0.31` e a tag `v2.1-compat55-0.0.31` não são
alteradas; esta versão carrega as correções e os novos anexos Windows.

* **Base herdada do LuaJIT:** `b82d612` (`refs/heads/v2.1` permanece intocada).
* **Suíte Windows:** os mesmos **50 arquivos** de `test/cases`, em JIT `on+off`,
  executam **844 testes, 834 passou, 0 falhou e 10 pulou** no MSVC e no MinGW.
* **Anexos publicados (sete no total):** os quatro artefatos Linux da release
  atual, mais `luajit-2.1-compat55-0.0.32-windows-msvc-x86_64.zip`,
  `luajit-2.1-compat55-0.0.32-windows-mingw-x86_64.zip` e
  `SHA256SUMS-windows.txt`. Os zips são atestados pelo GitHub; os checksums são
  verificados depois do download público.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` não mudam.

## Correções medidas no Windows

* `src/msvcbuild.bat` inclui `lib_utf8.c` e `lib_strpack.c` na geração das
  tabelas do `buildvm`; `src/lib_strpack.c` declara `LUA_LIB` antes dos includes
  para não importar a própria API no build DLL.
* `test/tools/windows/run.ps1` executa os 50 arquivos sem depender dos comandos
  POSIX do runner, recursa zero testes, abortos, timeout e ausência de `on+off`,
  e fixa a contagem esperada para impedir perda silenciosa de cobertura.
* No Windows, `LUAJIT_NO_LOG2` produz `math.log(8,2) = 2.9999999999999996`.
  A asserção de `regression/05_stdlib.lua` usa tolerância `1e-12` somente nesse
  alvo; os demais alvos mantêm a igualdade exata. A implementação matemática
  não foi alterada.
* O UCRT do MinGW não exporta `snprintf` como símbolo: a sonda encontrou
  `__stdio_common_vsprintf`, enquanto o `msvcrt` expõe `_snprintf`. O caso FFI
  usa `_snprintf` somente como fallback Windows quando `ffi.C.snprintf` não
  existe. O MSVC e o POSIX continuam usando `ffi.C.snprintf`; os dois testes
  variadic voltam a executar no MinGW e o total passa de 840 para 844.

## Publicação Windows

`.github/workflows/windows-release.yml` é disparado pela tag e aguarda o run Linux da mesma tag terminar com sucesso, evitando corrida na
criação da release e publicando antes da verificação Linux. Os
jobs MSVC e MinGW compilam a mesma tag, rodam a suíte completa, empacotam os
zips e emitem atestação de proveniência. O job final publica os dois zips e
`SHA256SUMS-windows.txt` sem `--clobber`, baixa os anexos publicados, confere os
hashes e testa a integridade dos zips. Não há sobrescrita de assets publicados.

A publicação foi confirmada pelos runs Linux `52692468686` e Windows
`52693903928`, ambos `success`. O job `publish` informa `GH_REPO` explicitamente,
porque executa sem checkout; a tag `v2.1-compat55-0.0.32` permanece em `2ad5930`.

## O que continua declarado em aberto

A validação cobre Windows x86-64 nos dois toolchains e o build POSIX local; não
afirma Windows ARM64, UWP, builds static/mixed ou outras opções de
`msvcbuild.bat`. Permanecem os itens já triados do catálogo, incluindo o DEBT-037
bloqueado no ppc e os quatro itens que dependem de decisão do dono.
