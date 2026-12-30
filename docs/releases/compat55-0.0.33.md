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

## Publicação

A tag `v2.1-compat55-0.0.33` foi criada sobre o commit mesclado
`f68a0ca6f6604530e9f775dbfd42f051d72178f0`, com árvore idêntica à ponta
`v2.1-compat55`. A release publica **sete anexos**: tarball Linux x86-64,
tarball de fonte, pacote Debian amd64, `SHA256SUMS.txt`, zip Windows MSVC,
zip Windows MinGW/UCRT64 e `SHA256SUMS-windows.txt`.

Os anexos foram gerados pelos workflows existentes e conferidos depois do
download. Use `SHA256SUMS.txt` para os arquivos Linux e
`SHA256SUMS-windows.txt` para os dois zips do Windows. A tag não foi movida
durante a publicação; as branches protegidas `v2.1` e `v2.1-compat55`
permaneceram nos commits `b82d612fe6d4d9901e63cb9fb9d7ddd201b03180` e
`f68a0ca6f6604530e9f775dbfd42f051d72178f0`, respectivamente.

## Validação publicada

- Suíte normal e Windows MSVC/MinGW: **866 execuções, 856 passed, 0 failed e
  10 skipped**.
- PPC, job não bloqueante: **851 execuções, 826 passed, 15 failed e 10
  skipped**. As 15 falhas são as mesmas do run anterior, sem adição ou remoção
  (DEBT-037); o `success` do job não significa suíte PPC verde.
- O run Linux também recompilou a fonte publicada, rodou a suíte e instalou o
  pacote `.deb`; o run Windows conferiu os checksums e a integridade dos zips.
- Os zips Windows foram compilados após checkout da tag `f68a0ca`; como o upload
  usou `workflow_dispatch` da branch com a correção, as atestações registram
  `949a6304` como commit do workflow.
- Esta publicação não cobre Windows ARM64, UWP nem builds static/mixed.
