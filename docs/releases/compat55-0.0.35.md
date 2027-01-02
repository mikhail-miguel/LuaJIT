# LuaJIT 2.1 compat55-0.0.35: compatibilidade parcial com Lua 5.5

Esta versão reúne a sincronização das branches de desenvolvimento e novas
implementações da API C, além de correções de portabilidade para builds ARM,
s390x e toolchains GCC/Clang.

## API C

A API C ganhou funções úteis para integrar bibliotecas Lua 5.2 e 5.4:

- `lua_rotate`, `lua_isinteger`, `lua_geti` e `lua_seti`;
- `luaL_requiref`, `luaL_tolstring`, `luaL_len` e `luaL_getsubtable`;
- `lua_newuserdatauv`, `lua_getiuservalue` e `lua_setiuservalue` para criar
  userdata com slots de uservalue e acessá-los.

Também há suporte parcial a `collectgarbage("param", name[, value])`. Os
parâmetros `pause` e `stepmul` podem ser lidos e ajustados; parâmetros do
coletor geracional ou de tamanho de passo não disponíveis nesta VM retornam
`-1`.

## Correções

- `string.pack` e `string.unpack` agora respeitam os prefixos explícitos de
  endianness para `f`, `d` e `n`, inclusive em dados desalinhados.
- Helpers AEABI de ponto flutuante permitem ligar builds ARM mesmo quando a
  toolchain não fornece os símbolos auxiliares esperados.
- O código gerado para s390x usa diretivas aceitas também pelo assembler LLVM;
  a invalidação de cache de instruções usa o builtin de GCC/Clang.
- O build PPC64 sem backend falha com uma mensagem explícita. A sonda FFI
  também distingue corretamente libc estática sem símbolos exportados de uma
  falha funcional.

## Compatibilidade e validação

A compatibilidade permanece parcial entre Lua 5.1 e Lua 5.5. A matriz desta
versão tem **89 verificações: 73 OK, 9 parciais e 7 ausentes**. O gate
`make compat` passou com **906 execuções, 896 aprovadas, 10 puladas e nenhuma
falha**, incluindo testes nos modos JIT ligado e desligado, sondas C, sonda de
ABI da FFI e montagem das VMs de RISC-V, s390x e LoongArch64.

A release foi construída a partir da base LuaJIT
[`b82d612`](https://github.com/mikhail-miguel/LuaJIT/commit/b82d612fe6d4d9901e63cb9fb9d7ddd201b03180).
Consulte a [matriz por recurso](../compat/matrix.md) e os
[desvios conhecidos](../audit/pending.md) antes de migrar.
