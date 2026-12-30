# LuaJIT 2.1 compat55-0.0.33: compatibilidade parcial com Lua 5.5

Trigésima terceira release de compatibilidade deste fork. O ganho principal é o
**_ENV lexical opt-in**: quando o código precisa desse comportamento, ele é
ativado explicitamente, sem mudar o modo tradicional do Lua 5.1.

## _ENV lexical com o modificador E

Use o modo `tE` ao compilar um chunk com `load`. O ambiente informado passa a
ser a upvalue `_ENV` lexical do chunk:

```lua
local env = { x = 42 }
local f = assert(load("return x", "=exemplo", "tE", env))
assert(f() == 42)
```

O modo padrão (`t`) continua preservando o comportamento do Lua 5.1. O `E` é
opt-in e não muda os programas que não o utilizam.

## Limitações conhecidas

A compatibilidade continua **parcial entre Lua 5.1 e Lua 5.5**; esta release
não é uma implementação completa do Lua 5.5.

- **Dump lexical recusado:** `string.dump` devolve `nil` e um erro para funções
  compiladas no modo lexical `E`, inclusive quando a depuração é removida. A
  entrada binária compilada com `E` também é recusada; recompile o fonte com
  `tE` quando for necessário.
- **`setfenv` não é sincronizado com `_ENV`:** ele continua agindo somente no
  ambiente do Lua 5.1 e não atualiza a upvalue lexical de um chunk compilado
  com `tE`.
- O modo lexical é opcional e tem essas restrições de dump; os demais pontos
  de compatibilidade parcial permanecem declarados na documentação do projeto.

## Publicação prevista

A tag `v2.1-compat55-0.0.33` será criada somente após a aprovação desta
revisão. Os anexos de Linux e Windows e os arquivos de checksums serão gerados
pelo workflow de release e conferidos depois do download. Nesta etapa, nenhuma
tag ou anexo é publicado.
