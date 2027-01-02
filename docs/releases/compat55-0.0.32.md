# LuaJIT 2.1 compat55-0.0.32: Windows x86-64 com MSVC e MinGW-w64

Agora você pode baixar o LuaJIT para Windows x86-64 com a mesma cadeia de compilação usada pela sua aplicação. Esta versão inclui pacotes separados para MSVC x64 e MinGW-w64 com UCRT64.

[Baixar para Windows](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.32)

Escolha o ZIP identificado por `msvc` ou `mingw`. Compare o SHA-256 do arquivo com a entrada em `SHA256SUMS-windows.txt`. Depois de extrair, execute `.\luajit.exe -v` no PowerShell.

A validação cobre as duas compilações em x86-64. Para Windows ARM64 ou x86 de 32 bits, consulte a matriz de distribuição da versão 0.0.34.
