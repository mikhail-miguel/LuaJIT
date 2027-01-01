# Próxima versão do LuaJIT compat55

## O que avaliar antes de atualizar

Se a aplicação usa `utf8.charpattern` para percorrer texto que contém bytes NUL, inclua esse caso nos testes de migração. O padrão reconhece o byte zero em `gmatch` e `gsub`.

```lua
local texto = "A\0B"
local resultado, total = texto:gsub(utf8.charpattern, ".")
assert(resultado == "..." and total == 3)
```

## Compatibilidade

* **Ambientes.** Use `load` com `"tE"` para escolher um ambiente lexical por trecho. Distribua o fonte dessas funções. O fork recusa seu dump.
* **Recursos.** O fechamento por `<close>` continua no interpretador. Meça separadamente os laços que usam esse atributo.
* **Integração nativa.** O s390x permite chamadas de Lua para C pela FFI. Callbacks de C para Lua continuam indisponíveis.

Consulte a [matriz por recurso](../compat/matrix.md) e os [desvios conhecidos](../audit/pending.md). As decisões sobre inicialização de globais e sinal do zero estão na [ADR-065](../compat/04-decisions.md).
