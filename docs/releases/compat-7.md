# compat-7 — linguagem Lua 5.5

Sétima release de compatibilidade deste fork. Fecha a **etapa 7** do plano:
`global`, `table.create` e a flag `LUAJIT_ENABLE_LUA55COMPAT` com o `for`
somente leitura. Nenhuma mudança de bytecode, de ABI ou de formato de dump.

* Tag: `compat-7` — âncora dos artefatos desta página.
* Suíte: **252 casos, 504 execuções** (JIT ligado + desligado), verde em x86-64,
  arm64 nativo e arm 32 bits sob qemu; ppc constrói e a execução segue
  **pendente, não resolvida** (DEBT-037), publicada no resumo do run.
* Matriz: **87 verificações — 54 OK, 8 PARTIAL, 25 ABSENT**
  ([`../compat/matrix.md`](../compat/matrix.md)).

## Sintaxe nova aceita por padrão

* **`global` como comando contextual.** `global a, b = 1, 2`, `global x <const>`
  e `global *` são aceitos na build padrão. `global` **não** é palavra
  reservada: `local global = 1`, `t.global` e `for global = 1, 2` continuam
  válidos, como na 5.5 (medido).
* **Modo estrito por chunk.** Um chunk que contém uma declaração passa a
  recusar leitura/atribuição de global não declarado (`variable 'x' not
  declared`). O modo começa na declaração, vale até o fim do chunk, nunca
  alcança um chunk carregado depois, e um chunk sem declaração fica exatamente
  como em 5.1.
* **`table.create(n [, m])`.** Tabela vazia pré-alocada; `n` com representação
  inteira e no máximo `2^31-1` (o teto `INT_MAX` da referência); erros com o
  texto da 5.5 (`number has no integer representation`, `out of range`).

## Flag nova, desligada por padrão

* **`LUAJIT_ENABLE_LUA55COMPAT`** liga a regra da 5.5 para o `for`: a **primeira**
  variável de controle (numérico ou genérico) fica somente leitura, e
  `for i = 1, 3 do i = i + 2 end` deixa de compilar com `attempt to assign to
  const variable 'i'`. As demais variáveis do `for` genérico continuam
  graváveis, e sombrear com `local` continua permitido — como na referência.
* **Desligada por padrão** porque restringe código válido hoje: o passo manual
  de laço é idioma real. Build: `make clean && make XCFLAGS=-DLUAJIT_ENABLE_LUA55COMPAT`.
  A build com a flag passa 502 execuções e pula **um** caso (o que atribui à
  variável de controle), nas duas passagens de JIT, com a flag nomeada no motivo.

## Mudanças de bytecode, sintaxe e semântica

* **Bytecode: nenhuma.** As três entregas são de compilação. O dump de uma
  função com laço é idêntico entre a build padrão e a build com a flag
  (comparado com `-bl`), e a declaração `global` compila para o mesmo bytecode
  de uma atribuição comum — `string.dump` não carrega rastro da sintaxe nova.
* **Sintaxe:** `global` como comando (nova), `global *`, `global nome <const>`
  (novas). **Nada foi removido**: toda sintaxe 5.1 continua aceita.
* **Semântica:** modo estrito por chunk só em chunk que declara; `table.create`
  é aditivo; a regra do `for` só existe com a flag.
* **ABI/FFI:** sem mudanças.

## Desvios declarados que continuam

* `global print = 1` (nome que já existe em `_G`) é aceito; a 5.5 levanta
  `global 'print' already defined` em execução. A checagem exigiria um opcode
  novo — a PUC-Rio criou `OP_ERRNNIL` para isso —, e o custo medido está no
  catálogo (**DEBT-051**, aberto, com condição de encerramento).
* Declaração duplicada **no mesmo chunk** falha em compilação (mesmo texto da
  5.5, que falha em execução): falha mais cedo, nunca mais tarde.
* O nome da função numa mensagem de argumento sai como `'?'` quando a chamada
  passa por uma função Lua (**DEBT-052**, anterior a esta etapa).
* O formato de mensagem de erro é o do LuaJIT (`attempt to index global 't' (a
  nil value)` e não `attempt to index a nil value (global 't')`).

## Defeito conhecido crítico, anterior a esta release

* **DEBT-053**: com o JIT ligado, um `<close>` declarado dentro de um laço que
  esquenta corrompe a moldura — `local x <close> = nil` em um `for` de 100
  iterações **derruba o processo** (SIGSEGV), e um objeto fechável reutilizado
  devolve contagem errada. Reproduzido nesta árvore, no fim da parte 1 e no
  commit da etapa 6, então **vem da compat-6**, não desta etapa; `jit.off()`
  devolve o resultado certo. Registrado com reprodução, prioridade P1, e é o
  primeiro item depois desta release. A suíte fixa o caminho interpretado e o
  `make bench` mede a carga de `<close>` com o JIT desligado.

## Como verificar

```sh
make -j"$(nproc)"
make test            # 504 execuções, 0 falhas, 0 pulos
make inventory       # 87 verificações: 54 OK, 8 partial, 25 absent
make asan            # 504/504
make clean && make XCFLAGS=-DLUAJIT_ENABLE_LUA55COMPAT
./src/luajit test/run.lua   # 502 passando, 2 pulos declarados
```

## Verificação dos artefatos

O workflow `release.yml` recompila o tarball de fonte publicado, roda a suíte com
o `.deb` instalado e confere o `SHA256SUMS.txt`. Este documento é anexado à
release junto com o tarball, o `.deb` e o arquivo de somas.
