# LuaJIT compat55 · Histórico de versões

[Baixar a versão atual](https://github.com/mikhail-miguel/LuaJIT/releases/latest) · [Escolher um pacote](compat55-0.0.34.md) · [Verificar compatibilidade](../compat/matrix.md)

## Distribuição e integração

### [0.0.35](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.35) · API C e portabilidade

A API C ganha funções Lua 5.2/5.4, `collectgarbage("param")` recebe suporte parcial e `string.pack` corrige a endianness explícita de `f`, `d` e `n`. Inclui correções de build ARM, s390x e GCC/Clang.

### [0.0.34](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.34) · Binários para quatro sistemas

Escolha entre 15 combinações de sistema e arquitetura. A [matriz de distribuição](compat55-0.0.34.md) identifica os 11 pacotes que passaram na suíte e os quatro apenas compilados.

### [0.0.33](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.33) · Ambientes lexicais por script

Passe `"tE"` a `load` para ativar `_ENV` em um trecho sem alterar os demais. Mantenha o fonte dessas funções, pois o dump lexical é recusado.

### [0.0.32](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.32) · Windows x86-64

Escolha entre [MSVC e MinGW-w64](compat55-0.0.32.md). Os dois pacotes foram validados separadamente.

### [0.0.31](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.31) · Finalizadores de tabelas por padrão

Tabelas com `__gc` passam a participar da finalização. Para manter o comportamento anterior, compile com `LUAJIT_DISABLE_TABGC`.

### [0.0.30](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.30) · Fechamento e FFI em MIPS

Corrige o uso de `<close>` em MIPS e MIPS64 e o retorno de estruturas com dois doubles na ABI O32/FPXX.


## Arquiteturas e correções de execução

### [0.0.29](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.29) · Otimização de laços no JIT

Corrige em `loop_unroll()` a origem da instrução inválida observada em ARM64 no caso #1562.

### [0.0.28](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.28) · LoongArch64

O novo backend permite executar código Lua com compilação JIT em LA64 com ABI LP64D.

### [0.0.27](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.27) · Estruturas grandes na FFI

Corrige corrupção de dados ao passar estruturas por referência em ARM64, Windows x64, PPC, RISC-V 64 e s390x.

### [0.0.26](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.26) · Resultados de laços em ARM64

Corrige a alocação de registradores no caso #1564, reproduzido em um laço com 14 inteiros locais.

### [0.0.25](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.25) · s390x

O interpretador chega ao s390x de 64 bits, em ordem de bytes big-endian. A FFI permite chamadas para C, sem callbacks para Lua.

### [0.0.24](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.24) · RISC-V de 64 bits

O porte para RV64GC com ABI LP64D inclui a validação da convenção de chamadas da FFI.

### [0.0.23](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.23) · Quatro correções de resultado

Corrige quadrados em código compilado, deslocamentos em ARM32 e PPC, leituras de unions e leituras de memória ao redor de chamadas C.


## Ferramentas e bibliotecas

### [0.0.22](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.22) · Inspeção no GDB

Use `src/luajit-gdb.py` para examinar o estado da VM em compilações com símbolos de depuração.

### [0.0.21](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.21) · Dados por thread

Associe dois campos de dados a cada thread por `thread.exdata`, `thread.exdata2` ou pelas funções equivalentes da API C.

### [0.0.20](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.20) · Hash pela API C

Aplicações nativas ganham `lua_hashstring()` e `lua_hash()`. A interface Lua permanece igual.

### [0.0.19](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.19) · Estado do gerador pseudoaleatório

Leia e restaure o estado do gerador com `jit.prngstate()` para reproduzir sequências em testes.

### [0.0.18](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.18) · Bytecode com linhas de origem

Use `-bl` para inspecionar constantes e `-bL` para relacionar cada instrução à linha correspondente do fonte.

### [0.0.17](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.17) · Identificação de arrays

A extensão `table.isarray()` permite consultar se uma tabela tem a estrutura de um array.

### [0.0.16](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.16) · Contagem de chaves

Use `table.nkeys()` para contar chaves e `table.isempty()` para verificar se a tabela está vazia.

### [0.0.15](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.15) · Cópia de tabelas

Crie uma cópia superficial com `table.clone()`. Os objetos aninhados continuam compartilhados.

### [0.0.14](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.14) · Closures maiores e reinicialização de threads

O limite de upvalues sobe de 60 para 120. A API C ganha `lua_resetthread` e o JIT corrige o sinal do zero em arredondamentos.

### [0.0.13](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.13) · Diagnóstico de builds

Os logs de cada job ficam disponíveis como artefatos para investigar falhas de compilação e teste.

### [0.0.12](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.12) · Publicação reproduzível

A segunda publicação automática confirma o procedimento e registra os artefatos da versão anterior. A VM permanece igual.

### [0.0.11](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.11) · Automação de releases

O processo passa a publicar as notas versionadas automaticamente. O gerador de `libdef` e a suíte recebem ajustes.


## Primeiras versões

### [0.0.10](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.10) · Valores associados a userdata

A API de uservalue aceita valores de qualquer tipo. A informação de depuração `istailcall` continua indisponível.

### [0.0.9](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.9) · Divisão de cdata e metatabelas

Use `//` com cdata. `table.unpack` e `ipairs` passam a consultar `__index`. Cadeias de `__call` admitem até 15 níveis.

### [0.0.8](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-0.0.8) · Estabilidade de laços com fechamento

Corrige a queda do processo em laços quentes com `<close>` e JIT habilitado. O fechamento continua no interpretador.

### [compat-7](https://github.com/mikhail-miguel/LuaJIT/releases/tag/compat-7) · Declarações globais

Introduz `global` contextual e `table.create`. A restrição de escrita na variável de controle do `for` exige uma opção de compilação.

### [compat-6d](https://github.com/mikhail-miguel/LuaJIT/releases/tag/compat-6d) · Formato próprio de bytecode

O identificador de versão muda. Recompile os scripts a partir do fonte antes de substituir os binários anteriores.

### [compat-6b](https://github.com/mikhail-miguel/LuaJIT/releases/tag/compat-6b) · ARM, ARM64 e PPC

Atualiza os backends para as instruções introduzidas nas etapas anteriores, sem acrescentar sintaxe.

### [compat-6](https://github.com/mikhail-miguel/LuaJIT/releases/tag/compat-6) · Tempo de vida de variáveis

Use `<const>` para impedir reatribuições e `<close>` para liberar recursos ao sair do escopo.

### [compat-5](https://github.com/mikhail-miguel/LuaJIT/releases/tag/compat-5) · Bibliotecas do Lua 5.4

Adiciona avisos com `warn`, fechamento de corrotinas com `coroutine.close` e suporte a `__name`.

### [compat-4](https://github.com/mikhail-miguel/LuaJIT/releases/tag/compat-4) · Divisão inteira

O operador `//` e o metamétodo `__idiv` permitem expressar divisão com arredondamento para baixo.

### [compat-3b](https://github.com/mikhail-miguel/LuaJIT/releases/tag/compat-3b) · Primeira versão pública

O projeto parte do LuaJIT 2.1 e incorpora recursos de bibliotecas e metatabelas do Lua 5.2.

## Registro técnico de publicação

Regra (ADR-015): a release só sai depois de

1. `make test` verde com JIT **ligado e desligado**;
2. `make inventory` regerado e commitado;
3. `make bench` sem regressão fora do ruído quando a etapa toca a VM;
4. documentação (`01` a `06`) atualizada no mesmo commit;
5. pendências e desvios declarados nas notas;
6. artefatos com **atestação de proveniência** do GitHub e anexos que não se
   sobrescrevem (ADR-037, abaixo).

| release | etapa | tag | commit | notas |
|---------|-------|-----|--------|-------|
| `compat55-0.0.1` | 0 a 3b | `compat-3b` | `12f670f` | [`compat-3b.md`](compat-3b.md) |
| `compat55-0.0.2` | 0 a 4 | `compat-4` | `3cf3697` | [`compat-4.md`](compat-4.md) |
| `compat55-0.0.3` | 0 a 5 | `compat-5` | `e87740f` | [`compat-5.md`](compat-5.md) |
| `compat55-0.0.4` | 0 a 6 | `compat-6` | `c8c166c` | [`compat-6.md`](compat-6.md) |
| `compat55-0.0.5` | 0 a 6b | `compat-6b` | `99ee53e` | [`compat-6b.md`](compat-6b.md) |
| `compat55-0.0.6` | 0 a 6d | `compat-6d` | `ccf4cac` | [`compat-6d.md`](compat-6d.md) |
| `compat55-0.0.7` | 0 a 7 | `compat-7` | `df0ea15` | [`compat-7.md`](compat-7.md) |
| `compat55-0.0.8` | 0 a 8 | `v2.1-compat55-0.0.8` | `a83f9d1` | [`compat55-0.0.8.md`](compat55-0.0.8.md) |
| `compat55-0.0.9` | 0 a 10 | `v2.1-compat55-0.0.9` | `206c06b` | [`compat55-0.0.9.md`](compat55-0.0.9.md) |
| `compat55-0.0.10` | 0 a 11 | `v2.1-compat55-0.0.10` | `8c6a76f` | [`compat55-0.0.10.md`](compat55-0.0.10.md) |
| `compat55-0.0.11` | 0 a 12 | `v2.1-compat55-0.0.11` | `79cccb3` | [`compat55-0.0.11.md`](compat55-0.0.11.md) |
| `compat55-0.0.12` | 0 a 12 | `v2.1-compat55-0.0.12` | `c51c667` | [`compat55-0.0.12.md`](compat55-0.0.12.md) |
| `compat55-0.0.13` | 0 a 12 | `v2.1-compat55-0.0.13` | `2da41b5` | [`compat55-0.0.13.md`](compat55-0.0.13.md) |
| `compat55-0.0.14` | 0 a 13 | `v2.1-compat55-0.0.14` | `8733478` | [`compat55-0.0.14.md`](compat55-0.0.14.md) |
| `compat55-0.0.15` | 0 a 14 | `v2.1-compat55-0.0.15` | `7d221dd` | [`compat55-0.0.15.md`](compat55-0.0.15.md) |
| `compat55-0.0.16` | 0 a 15 | `v2.1-compat55-0.0.16` | `91a1797` | [`compat55-0.0.16.md`](compat55-0.0.16.md) |
| `compat55-0.0.17` | 0 a 16 | `v2.1-compat55-0.0.17` | `7e15d09` | [`compat55-0.0.17.md`](compat55-0.0.17.md) |
| `compat55-0.0.18` | 0 a 17 | `v2.1-compat55-0.0.18` | `bb4c62b` | [`compat55-0.0.18.md`](compat55-0.0.18.md) |
| `compat55-0.0.19` | 0 a 18 | `v2.1-compat55-0.0.19` | `d911fd6` | [`compat55-0.0.19.md`](compat55-0.0.19.md) |
| `compat55-0.0.20` | 0 a 19 | `v2.1-compat55-0.0.20` | `ddeab5d` | [`compat55-0.0.20.md`](compat55-0.0.20.md) |
| `compat55-0.0.21` | 0 a 20 | `v2.1-compat55-0.0.21` | `563c88b` | [`compat55-0.0.21.md`](compat55-0.0.21.md) |
| `compat55-0.0.22` | 0 a 22 | `v2.1-compat55-0.0.22` | `5068d04` | [`compat55-0.0.22.md`](compat55-0.0.22.md) |
| `compat55-0.0.23` | 0 a 23 | `v2.1-compat55-0.0.23` | `ea97548` | [`compat55-0.0.23.md`](compat55-0.0.23.md) |
| `compat55-0.0.24` | 0 a 24 | `v2.1-compat55-0.0.24` | `4b8c9d6` | [`compat55-0.0.24.md`](compat55-0.0.24.md) |
| `compat55-0.0.25` | 0 a 25 | `v2.1-compat55-0.0.25` | `3bd5c75` | [`compat55-0.0.25.md`](compat55-0.0.25.md) |
| `compat55-0.0.26` | 0 a 26 | `v2.1-compat55-0.0.26` | `9bec3a6` | [`compat55-0.0.26.md`](compat55-0.0.26.md) |
| `compat55-0.0.27` | 0 a 27 | `v2.1-compat55-0.0.27` | `a6d156b` | [`compat55-0.0.27.md`](compat55-0.0.27.md) |
| `compat55-0.0.28` | 0 a 34 | `v2.1-compat55-0.0.28` | `6a62ca0` | [`compat55-0.0.28.md`](compat55-0.0.28.md) |
| `compat55-0.0.29` | 0 a 34 | `v2.1-compat55-0.0.29` | `dc64382` | [`compat55-0.0.29.md`](compat55-0.0.29.md) |
| `compat55-0.0.30` | 0 a 36 | `v2.1-compat55-0.0.30` | `e7fb993` | [`compat55-0.0.30.md`](compat55-0.0.30.md) |
| `compat55-0.0.31` | 0 a 37 | `v2.1-compat55-0.0.31` | `ed8bed1` | [`compat55-0.0.31.md`](compat55-0.0.31.md) |
| `compat55-0.0.32` | — | `v2.1-compat55-0.0.32` | `2ad5930` | [`compat55-0.0.32.md`](compat55-0.0.32.md) |
| `compat55-0.0.33` | — | `v2.1-compat55-0.0.33` | `f68a0ca` | [`compat55-0.0.33.md`](compat55-0.0.33.md) |
| `compat55-0.0.34` | — | `v2.1-compat55-0.0.34` | `c426e52` | [`compat55-0.0.34.md`](compat55-0.0.34.md) |
| `compat55-0.0.35` | — | `v2.1-compat55-0.0.35` | `72f66fb` | [`compat55-0.0.35.md`](compat55-0.0.35.md) |


## Publicação automática (a partir da 0.0.11)

A publicação exigia um passo humano por um motivo técnico: `gh release upload`
falha quando a release não existe, então a release tinha de existir antes do run
que anexa os arquivos — e o atalho usado para isso, `gh release create --target
<branch>`, criava a **tag** no head da branch quando ela não existia no remoto,
que é como a `compat-6b` acabou tagueada em `99ee53e` em vez de `06af530`
(MIK-83). A partir da 0.0.11 (DEBT-041, ADR-042):

* a **tag** é criada por `git tag <tag> <sha>` + `git push origin <tag>`, e nada
  mais cria tag; é o push que dispara o build;
* o **workflow cria a release** quando a tag não tem uma, com
  `gh release create --verify-tag` — tag inexistente faz o run falhar em vez de
  ser inventada — e o título de três blocos é derivado do nome da tag;
* antes de construir, o run compara o commit que ele fez check-out com o commit
  que a tag aponta **no remoto**, e falha se discordarem; o par vai para o
  resumo do run.

Publicar, então, é: criar a tag, empurrar, e ler o run. `--target` saiu do
procedimento, e [`../operations.md`](../operations.md) §4 tem os três comandos.

## Nomenclatura (a partir da etapa 8)

Todo título de release tem **três blocos, nesta ordem**: a versão base do
LuaJIT (`2.1`), a referência de compatibilidade no padrão `compat53` /
`LUAJIT_ENABLE_LUA52COMPAT` (`compat55`, ou seja, Lua 5.5) e a versão deste
projeto (`0.0.8`). Sem travessão, sem seta, sem "etapas 0 a X": dois-pontos e a
frase continua em minúscula.

```
LuaJIT 2.1 compat55-0.0.8: compatibilidade parcial com Lua 5.5
   ^       ^         ^                    ^
   |       |         |                    grau de compatibilidade
   |       |         versão deste projeto (0.0.8)
   |       referência de compatibilidade (Lua 5.5)
   versão base do LuaJIT
```

Regras que valem junto:

* **A versão deste projeto acompanha a etapa**: 0.0.7 foi a etapa 7, 0.0.8 é a
  etapa 8. Há espaço para 0.1.0 quando a compatibilidade amadurecer e 1.0.0
  quando a matriz fechar.
* **O hífen depois de `compat55`** separa a versão-alvo de Lua da versão do
  projeto. No pacote Debian o último hífen é a revisão
  (`2.1+compat55-0.0.8-1`).
* **O grau** no título é "parcial" enquanto a matriz tiver qualquer item
  PARTIAL ou ABSENT. Ele só cai quando não houver nenhum.
* **`*VERSION`, `jit.version` e `jit.version_num` não mudam**: a identificação
  de runtime continua LuaJIT 2.1. A compatibilidade é declarada no título, nas
  notas e na matriz.

### Tabela de correspondência

Os títulos das releases já publicadas foram **renomeados** para o formato novo
na etapa 8. Nada mais foi tocado: a tag não se move, os anexos não são
renomeados e o corpo das notas não muda (as notas versionadas neste diretório
são as mesmas; o nome do arquivo é o antigo e continua sendo).

| título novo | título antigo | tag | anexos publicados (nomes antigos, mantidos) |
|-------------|---------------|-----|--------------------------------------------|
| `LuaJIT 2.1 compat55-0.0.1: compatibilidade parcial com Lua 5.5` | `LuaJIT 2.1-compat.3b — compatibilidade Lua 5.1 → 5.5 (etapas 0 a 3b)` | `compat-3b` | `luajit-2.1-compat-3b-linux-x86_64.tar.gz`, `luajit-2.1-compat-3b-src.tar.gz`, `luajit_2.1.compat3b-1_amd64.deb`, `SHA256SUMS.txt` |
| `LuaJIT 2.1 compat55-0.0.2: compatibilidade parcial com Lua 5.5` | `LuaJIT 2.1-compat.4 — etapas 0 a 4 (//, __idiv, math.type/tointeger/ult)` | `compat-4` | `luajit-2.1-compat-4-linux-x86_64.tar.gz`, `luajit-2.1-compat-4-src.tar.gz`, `luajit_2.1.compat4-1_amd64.deb`, `SHA256SUMS.txt` |
| `LuaJIT 2.1 compat55-0.0.3: compatibilidade parcial com Lua 5.5` | `LuaJIT 2.1-compat.5 — etapas 0 a 5 (warn, coroutine.close, __name, modos de GC)` | `compat-5` | `luajit-2.1-compat-5-linux-x86_64.tar.gz`, `luajit-2.1-compat-5-src.tar.gz`, `luajit_2.1.compat5-1_amd64.deb`, `SHA256SUMS.txt` |
| `LuaJIT 2.1 compat55-0.0.4: compatibilidade parcial com Lua 5.5` | `LuaJIT 2.1-compat.6 — etapas 0 a 6 (<close>, __close e <const>)` | `compat-6` | `luajit-2.1-compat-6-linux-x86_64.tar.gz`, `luajit-2.1-compat-6-src.tar.gz`, `luajit_2.1.compat6-1_amd64.deb`, `SHA256SUMS.txt` |
| `LuaJIT 2.1 compat55-0.0.5: compatibilidade parcial com Lua 5.5` | `LuaJIT 2.1-compat.6b — arquiteturas arm, arm64 e ppc (etapas 0 a 6b)` | `compat-6b` | `luajit-2.1-compat-6b-linux-x86_64.tar.gz`, `luajit-2.1-compat-6b-src.tar.gz`, `luajit_2.1.compat6b-1_amd64.deb`, `SHA256SUMS.txt` |
| `LuaJIT 2.1 compat55-0.0.6: compatibilidade parcial com Lua 5.5` | `LuaJIT 2.1-compat.6d — bytecode versionado e gate de CI (etapas 0 a 6d)` | `compat-6d` | `luajit-2.1-compat-6d-linux-x86_64.tar.gz`, `luajit-2.1-compat-6d-src.tar.gz`, `luajit_2.1.compat6d-1_amd64.deb`, `SHA256SUMS.txt` |
| `LuaJIT 2.1 compat55-0.0.7: compatibilidade parcial com Lua 5.5` | `2.1-compat.7 — linguagem Lua 5.5` | `compat-7` | `luajit-2.1-compat-7-linux-x86_64.tar.gz`, `luajit-2.1-compat-7-src.tar.gz`, `luajit_2.1.compat7-1_amd64.deb`, `SHA256SUMS.txt` |
| `LuaJIT 2.1 compat55-0.0.8: compatibilidade parcial com Lua 5.5` | (primeira publicada já no formato novo) | `v2.1-compat55-0.0.8` | `luajit-2.1-compat55-0.0.8-linux-x86_64.tar.gz`, `luajit-2.1-compat55-0.0.8-src.tar.gz`, `luajit_2.1+compat55-0.0.8-1_amd64.deb`, `SHA256SUMS.txt` |

Por que os anexos antigos **não** foram renomeados: renomear um anexo publicado
quebra todo link, todo `SHA256SUMS.txt` já divulgado e todo script de download
de quem já usa a release. O título é rótulo; o nome do arquivo é contrato. O
workflow `release.yml` decide os nomes pelo **esquema da tag** (bloco
"Resolve artifact names from the tag"), então `compat-*` continua produzindo
`luajit-2.1-<tag>-*` e `v2.1-compat55-*` produz `luajit-2.1-compat55-<versão>-*`.

### Ordem de instalação dos pacotes Debian

Verificada com `dpkg --compare-versions` em
[`../../tools/packaging/check-deb-versions.sh`](../../tools/packaging/check-deb-versions.sh):
`2.1` < `2.1+compat55-0.0.1` < … < `2.1+compat55-0.0.8-1` <
`1:2.1+compat55-0.0.9-1` < … , e sem til em nenhuma das formas (um til
ordenaria abaixo do que ele precede, isto é, o fork perderia para o pacote da
distro).

**A época `1:` faz parte do esquema a partir da 0.0.9** (ADR-030, em
[`../compat/04-decisions.md`](../compat/04-decisions.md)). A razão é medida, não
estética: `.` (0x2e) ordena acima de `+` (0x2b), então o esquema antigo —
`2.1.compat3b-1` até `2.1.compat7-1` — fica **acima** de qualquer
`2.1+compat55-…` sem época, e instalar um pacote corrente sobre um antigo era um
*downgrade* para o dpkg. Uma época ordena acima de qualquer versão sem época, o
que resolve o problema de uma vez e para sempre:

| forma | exemplo | ordem relativa |
|-------|---------|----------------|
| base do LuaJIT | `2.1` | mais baixa |
| esquema antigo | `2.1.compat7-1` | acima da base |
| corrente, sem época (0.0.1 … 0.0.8) | `2.1+compat55-0.0.8-1` | **abaixo** do esquema antigo — foi o buraco |
| corrente, com época (0.0.9 …) | `1:2.1+compat55-0.0.9-1` | **acima de tudo** que não tem época |

A época **não é retroativa**: `tools/packaging/make-deb.sh` só a aplica de
`0.0.9` em diante (piso em `epoch_floor`), então re-rodar o script sobre uma tag
já publicada reproduz exatamente o pacote que foi publicado. O nome do pacote
continua `luajit` nas três formas, então não há dois pacotes convivendo e não há
`Provides`/`Replaces`.

**A época não aparece no nome do arquivo.** `1:2.1+compat55-0.0.9-1` é o campo
`Version:` do `control`; o anexo continua
`luajit_2.1+compat55-0.0.9-1_amd64.deb`. Motivo medido na documentação da API de
releases: o GitHub **renomeia** anexos com caracteres fora de
`[A-Za-z0-9._+-]`, trocando-os por `.`; um `:` publicado como
`luajit_1:2.1+…` seria guardado como `luajit_1.2.1+…` e todo `SHA256SUMS.txt`
(escrito a partir do nome local) falharia `sha256sum -c` no arquivo baixado — é
a falha que vários projetos relatam com `~` em pacotes Debian. O Debian escreve a
época como `%3a` nos caminhos do *pool*, que o GitHub também reescreve.
`make-deb.sh` recusa qualquer nome de anexo fora do conjunto seguro, para que o
`:` não volte por descuido. Título, tag e nomes de tarball não têm época: ela é
do pacote.

**As notas da `0.0.9` — a primeira release com época — declaram a troca de
esquema e o motivo** (ADR-030), do mesmo jeito que a `0.0.8` declarou a troca de
nomenclatura: ver [`compat55-0.0.9.md`](compat55-0.0.9.md) §"Época Debian `1:`".

> **Etapa 6c não tem release.** É auditoria de débitos e documentação de
> continuidade: não muda comportamento, então não gera tag nem artefatos. O
> registro dela está em [`../audit/6c-report.md`](../audit/6c-report.md).
>
> **A 6d tem**, porque muda formato de bytecode (`BCDUMP_VERSION`): ver
> [`compat-6d.md`](compat-6d.md).

## Proveniência dos artefatos (a partir da 0.0.9)

A `release.yml` emite uma **atestação de proveniência de build**
(`actions/attest-build-provenance`) para o tarball de binário, o tarball de
código-fonte e o `.deb`. Não há assinatura própria do projeto: não existe chave
no repositório, e guardar uma chave num repositório público é pior do que não
assinar (ADR-037).

Como conferir, depois de baixar o anexo:

```sh
gh attestation verify luajit-2.1-compat55-0.0.9-linux-x86_64.tar.gz \
  --repo mikhail-miguel/LuaJIT
```

**O que a atestação cobre.**

* **O que foi construído**: o `subject-digest` é o SHA-256 do arquivo baixado, e
  a atestação só valida se o digest bater.
* **Quem construiu**: o emissor é o token OIDC do GitHub para o workflow
  `release.yml` **deste** repositório, no **commit** da tag — o nome do workflow,
  o `SHA` do commit e o run ficam no *predicate*.
* **Que o arquivo passou pelo processo declarado**: o workflow constrói a tag,
  roda a suíte, confere a matriz e só então empacota; a atestação é emitida sobre
  o resultado desse run, não sobre um upload arbitrário.

**O que ela não cobre** — e é importante que esteja escrito:

* **Não é assinatura de pacote.** `apt`/`dpkg` não verificam atestação; instalar
  com `dpkg -i` continua sem checagem nenhuma, e um repositório `apt` deste
  projeto (se existir) precisaria de `Release.gpg`, que não temos.
* **Não diz que o código é bom.** Ela prova a origem no sentido de "este arquivo
  saiu deste workflow, neste commit". Não há revisão de terceiros, nem auditoria,
  nem garantia de ausência de defeito ou de má-fé no próprio repositório.
* **Não protege contra conta comprometida.** Se alguém com escrita no repositório
  publicar um commit novo e re-emitir a atestação, ela será válida para aquele
  commit novo. O que protege é a **rastreabilidade**: o commit fica registrado, e
  quem compara com `git ls-remote` vê que a tag não bate com o que esperava.
* **Não substitui o `SHA256SUMS.txt` para corrupção de download**, e o contrário
  também vale: o `SHA256SUMS.txt` é gerado no mesmo run, então por si só ele não
  protege contra troca — quem quiser essa garantia verifica a atestação.
* **Não funciona offline sem o bundle.** `gh attestation verify` consulta a API
  do GitHub (e o log de transparência) por padrão; sem rede é preciso baixar o
  bundle antes e usar `--bundle`, com a raiz de confiança do Sigstore em cache.

**Anexos não se sobrescrevem.** O upload não usa `--clobber`: cada arquivo é
enviado sozinho (para que um run interrompido ainda entregue o resto) e, se algum
já existir, o run **falha** avisando que aquele nome já foi publicado. Republicar
bytes diferentes sob o mesmo nome quebraria todo `SHA256SUMS.txt` já divulgado e
todo link de quem baixou — o caminho é subir a versão do projeto.

## Estado da publicação

A tabela abaixo foi **reconstruída** em 2026-12-29 para as releases `0.0.14` a
`0.0.25`, que nunca tiveram linha aqui (parou na `0.0.13`). Cada célula vem de
fonte conferível, não de memória: o commit de cada tag do
`git ls-remote --tags origin` (com dereferência dos objetos anotados), os nomes e
tamanhos dos anexos da API de releases, o run do `release.yml` que construiu cada
tag (id, conclusão, commit construído) e o texto das notas versionadas em
`docs/releases/compat55-0.0.*.md`. Em **todas as doze**, o commit que o run
construiu é o mesmo que o `ls-remote` dá hoje para a tag, e as doze declaram nas
notas a base herdada (`b82d612`).

Na mesma passada apareceu um defeito que ninguém tinha visto: a linha da
**`0.0.12` estava colada dentro de si mesma** (1650 bytes onde cabiam 825, com um
`||` na emenda), e o markdown renderizava seis colunas sem ninguém reclamar. Foi
desduplicada — as duas cópias eram byte a byte o mesmo texto — e agora
`tools/docs/releases.lua` recusa qualquer linha desta tabela que não tenha
exatamente três colunas (roda no `make docscheck`).

**O que não pôde ser reconstruído, e fica declarado:**

* **o estado das referências** (`refs/tags/v2.1-compat55`, `refs/heads/v2.1`,
  `refs/heads/v2.1-compat55`) só está escrito nas notas da `0.0.23`, da `0.0.24`
  e da `0.0.25`. Para `0.0.14` a `0.0.22` as notas não registram isso, e o valor
  de então **não é recuperável** de fonte versionada nenhuma: essas linhas
  registram só o que se prova hoje — o commit da tag e o run que o construiu;
* **nenhum digest foi conferido localmente** nestas doze: o `gh release download`
  continua falhando neste ambiente (`EOF`), então os tamanhos vêm da API e a
  conferência de `sha256sum -c` é a que o próprio run fez;
* **a `0.0.22` teve dois runs** (a tag foi movida dentro da release) — o run que
  vale está na linha dela, com o motivo.

| release | anexos | verificação |
|---------|--------|-------------|
| `compat-3b` | `…-linux-x86_64.tar.gz`, `…-src.tar.gz`, `luajit_2.1.compat3b-1_amd64.deb`, `SHA256SUMS.txt` | run `52192033997` — verde |
| `compat-4` | `…-linux-x86_64.tar.gz`, `…-src.tar.gz`, `luajit_2.1.compat4-1_amd64.deb`, `SHA256SUMS.txt` | run `52192169793` — verde |
| `compat-5` | `…-linux-x86_64.tar.gz`, `…-src.tar.gz`, `luajit_2.1.compat5-1_amd64.deb`, `SHA256SUMS.txt` | run `52192991287` — verde (publicada já com `.deb` e verificação) |
| `compat-6` | `…-linux-x86_64.tar.gz`, `…-src.tar.gz`, `luajit_2.1.compat6-1_amd64.deb`, `SHA256SUMS.txt` | run `52198040994` — verde (anexos e verificação pela ação; a release precisou existir antes, criada com `gh release create`) |
| `compat-6b` | `…-linux-x86_64.tar.gz`, `…-src.tar.gz`, `luajit_2.1.compat6b-1_amd64.deb`, `SHA256SUMS.txt` | run `52259763765` — verde, disparado pelo push da própria tag (anexos, `sha256sum -c`, tarball de fonte recompilado e `.deb` instalado rodando a suíte) |
| `compat-6d` | `luajit-2.1-compat-6d-linux-x86_64.tar.gz`, `luajit-2.1-compat-6d-src.tar.gz`, `luajit_2.1.compat6d-1_amd64.deb`, `SHA256SUMS.txt` | run `52267439432` — verde. Tag criada no commit exato (`ccf4cac`) pela própria `gh release create --target <sha>`, a release antes do push da tag (ADR/DEBT-041): o workflow achou a release existente e anexou; verificação baixou os quatro anexos, `sha256sum -c` ok, fonte recompilada com a suíte e `.deb` instalado rodando a suíte |
| `compat-7` | `luajit-2.1-compat-7-linux-x86_64.tar.gz` (710 926 B), `luajit-2.1-compat-7-src.tar.gz` (1 334 733 B), `luajit_2.1.compat7-1_amd64.deb` (425 276 B), `SHA256SUMS.txt` (306 B) | run `52300686493` — verde. Tag criada **localmente** em `df0ea15` e empurrada antes da release (`git tag compat-7 df0ea15 && git push origin compat-7`), então `gh release create` pelo DEBT-041: `git ls-remote --tags` confirma `refs/tags/compat-7 = df0ea15`. Os quatro anexos foram baixados de volta, `sha256sum -c` ok, a fonte foi recompilada e a suíte rodada com o `.deb` instalado, tudo **dentro do workflow** (o `gh release download` não funciona neste ambiente — `EOF`, mesma limitação do `gh run download`, então a verificação local dos anexos não foi feita aqui e está declarada como tal) |
| `v2.1-compat55-0.0.8` | `luajit-2.1-compat55-0.0.8-linux-x86_64.tar.gz` (712 875 B), `luajit-2.1-compat55-0.0.8-src.tar.gz` (1 352 542 B), `luajit_2.1+compat55-0.0.8-1_amd64.deb` (427 648 B), `SHA256SUMS.txt` (325 B) | run `52305216228` — verde, e é a primeira release do esquema novo de nomes: a tag (`v2.1-compat55-0.0.8` em `a83f9d1`) foi criada localmente e empurrada **antes** da release (`git tag v2.1-compat55-0.0.8 a83f9d1 && git push origin v2.1-compat55-0.0.8`), então `gh release create` achou a tag no commit certo (`git ls-remote` confirma `refs/tags/v2.1-compat55-0.0.8 = a83f9d1`). O passo novo *Resolve artifact names from the tag* derivou `2.1-compat55-0.0.8` do nome da tag e os quatro anexos saíram com o nome novo; a verificação foi feita **dentro do workflow** (download dos quatro anexos, `sha256sum -c`, fonte recompilada com a suíte rodada, `.deb` instalado rodando a suíte), passo a passo verde. O `gh release download` continua falhando neste ambiente (`EOF`), então não houve conferência local dos anexos — declarado, como nas releases anteriores |
| `v2.1-compat55-0.0.9` | `luajit-2.1-compat55-0.0.9-linux-x86_64.tar.gz` (715 587 B), `luajit-2.1-compat55-0.0.9-src.tar.gz` (2 102 110 B), `luajit_2.1+compat55-0.0.9-1_amd64.deb` (429 384 B), `SHA256SUMS.txt` (325 B) | run `52335140069` — verde, disparado pelo push da tag. **Primeira release com época Debian e com proveniência:** a tag `v2.1-compat55-0.0.9` foi criada localmente em `206c06b` e empurrada **antes** da release, aí o pacote saiu com `Version: 1:2.1+compat55-0.0.9-1` (o `make deb` local, rodado antes da tag existir, ainda produziu `0.0.8` — a versão vem de `git describe` —, e depois da tag produziu `1:2.1+compat55-0.0.9-1`: a ordem tag → pacote não é preferência, é dependência) e o anexo ficou **sem** época no nome. O passo *Attest the provenance of the artifacts* rodou e o *Verify the published artifacts* baixou os quatro anexos, rodou `sha256sum -c`, recompilou a fonte e instalou o `.deb` rodando a suíte, tudo verde. `v2.1-compat55` foi para o mesmo commit (`206c06b`) e `v2.1` continua em `b82d612` (conferido por `git ls-remote`). O `gh release download` continua falhando neste ambiente (`EOF`), então a conferência local dos anexos não foi feita aqui — declarado, como nas releases anteriores; a atestação não pôde ser verificada localmente pelo mesmo motivo |
| `v2.1-compat55-0.0.10` | `luajit-2.1-compat55-0.0.10-linux-x86_64.tar.gz` (714 868 B), `luajit-2.1-compat55-0.0.10-src.tar.gz` (2 116 487 B), `luajit_2.1+compat55-0.0.10-1_amd64.deb` (427 952 B), `SHA256SUMS.txt` (328 B) | run `52352182928` — verde, disparado pelo push da tag. Tag `v2.1-compat55-0.0.10` criada em `8c6a76f` e empurrada **antes** da release; o `make deb` local, rodado antes da tag existir, ainda produziu `0.0.9` (a versão vem de `git describe --tags`), e depois da tag produziu `Version: 1:2.1+compat55-0.0.10-1` — a ordem tag → pacote continua sendo dependência, não preferência. `check-deb-versions.sh` prova a ordem com `0.0.10` incluída. Os 12 passos do run ficaram verdes, incluindo a atestação de proveniência e a verificação (download dos quatro anexos, `sha256sum -c`, fonte recompilada com a suíte, `.deb` instalado rodando a suíte). `v2.1` segue em `b82d612` e `v2.1-compat55` foi para o mesmo commit da branch de trabalho. `gh release download` continua falhando neste ambiente (`EOF`), então a conferência local dos anexos e da atestação não foi feita aqui |
| `v2.1-compat55-0.0.11` | `luajit-2.1-compat55-0.0.11-linux-x86_64.tar.gz` (712 939 B), `luajit-2.1-compat55-0.0.11-src.tar.gz` (2 134 226 B), `luajit_2.1+compat55-0.0.11-1_amd64.deb` (426 460 B), `SHA256SUMS.txt` (328 B) | run `52370046918` — verde, disparado pelo push da tag. **Primeira release publicada sem passo manual** (DEBT-041, ADR-042): a tag foi criada com `git tag v2.1-compat55-0.0.11 79cccb3 && git push origin v2.1-compat55-0.0.11`, o `git ls-remote --tags` confirmou `79cccb3` **antes** do run, e o run fez o resto — o passo *Check that the tag is the commit being built* comparou o commit construído com o remoto, o *Create the release if the tag has none* criou a release (`author: github-actions[bot]`, título de três blocos derivado da tag, corpo = estas notas) e os 14 passos ficaram verdes, incluindo a atestação de proveniência e a verificação do publicado. Depois do run, `git ls-remote` continua `79cccb3`: a tag não se moveu. O campo `target_commitish` da API mostra `v2.1-compat55` (o GitHub registra a branch padrão para release criada sobre tag existente); a âncora é `tag_name`, cujo SHA é `79cccb3`. `v2.1` segue em `b82d612`. `gh release download` continua falhando neste ambiente (`EOF`) |
| `v2.1-compat55-0.0.12` | `luajit-2.1-compat55-0.0.12-linux-x86_64.tar.gz` (712 159 B), `luajit-2.1-compat55-0.0.12-src.tar.gz` (2 135 665 B), `luajit_2.1+compat55-0.0.12-1_amd64.deb` (425 100 B), `SHA256SUMS.txt` (328 B) | run `52370316934` — verde, **segunda** release publicada sem passo manual (DEBT-041 fecha aqui): tag `v2.1-compat55-0.0.12` criada em `c51c667` e conferida por `git ls-remote` antes e depois do run, os 14 passos verdes (tag contra remoto, criação da release por `github-actions[bot]`, build, suíte, inventário, empacotamento, atestação, anexos e verificação do publicado com `sha256sum -c`, fonte recompilada e `.deb` instalado rodando a suíte). `v2.1` segue em `b82d612`; `v2.1-compat55` foi para o mesmo commit da branch de trabalho. `gh release download` continua falhando neste ambiente (`EOF`) |
| `v2.1-compat55-0.0.13` | `luajit-2.1-compat55-0.0.13-linux-x86_64.tar.gz` (712 656 B), `luajit-2.1-compat55-0.0.13-src.tar.gz` (2 140 030 B), `luajit_2.1+compat55-0.0.13-1_amd64.deb` (426 024 B), `SHA256SUMS.txt` (328 B) | run `52388766602` — verde, **a release que prova o DEBT-046**: publicada seguindo só `docs/operations.md` §4, passo a passo, sem consultar ADR nem run anterior. Passo 7 (`git ls-remote`) e passo 12 (de novo, depois do run) deram o mesmo commit `2da41b5`, então a tag não se moveu; título de três blocos, quatro anexos, corpo igual às notas; passo 13 (`make deb TAG=v2.1-compat55-0.0.13`) produziu `Version: 1:2.1+compat55-0.0.13-1` no `control` e `luajit_2.1+compat55-0.0.13-1_amd64.deb` no nome, e `check-deb-versions.sh` fechou a ordem com `0.0.11`, `0.0.12` e `0.0.13` na escada. Único passo "não verde" do run é o upload do log de falha, que é pulado num run verde de propósito (DEBT-045). `v2.1` segue em `b82d612`. `gh release download` continua falhando neste ambiente (`EOF`) |
| `v2.1-compat55-0.0.14` | `luajit-2.1-compat55-0.0.14-linux-x86_64.tar.gz` (715 285 B), `luajit-2.1-compat55-0.0.14-src.tar.gz` (2 175 213 B), `luajit_2.1+compat55-0.0.14-1_amd64.deb` (428 004 B), `SHA256SUMS.txt` (328 B) | run `52404957917` — verde, construiu `8733478`, o mesmo commit que o `ls-remote` dá para a tag hoje; as notas declaram a base herdada `b82d612`. O que as notas registram: Décima quarta release de compatibilidade deste fork. **Três mudanças de comportamento**, e é por isso que ela existe (ADR-015): o sinal do zero em `math.floor`/`math.ceil` dentro de um traço, a função de API C `lua_resetthread` e o limite de upvalues de 60 para 120. As três… |
| `v2.1-compat55-0.0.15` | `luajit-2.1-compat55-0.0.15-linux-x86_64.tar.gz` (714 110 B), `luajit-2.1-compat55-0.0.15-src.tar.gz` (2 181 289 B), `luajit_2.1+compat55-0.0.15-1_amd64.deb` (427 032 B), `SHA256SUMS.txt` (328 B) | run `52411220778` — verde, construiu `7d221dd`, o mesmo commit que o `ls-remote` dá para a tag hoje; as notas declaram a base herdada `b82d612`. O que as notas registram: Décima quinta release de compatibilidade deste fork. **Uma mudança de comportamento:** a função `table.clone()` passa a existir. Ela é **extensão de fork**, não compatibilidade com o Lua — nenhuma versão de referência tem essa função —, e por isso a matriz **não** muda (ADR-046). |
| `v2.1-compat55-0.0.16` | `luajit-2.1-compat55-0.0.16-linux-x86_64.tar.gz` (715 232 B), `luajit-2.1-compat55-0.0.16-src.tar.gz` (2 184 079 B), `luajit_2.1+compat55-0.0.16-1_amd64.deb` (427 692 B), `SHA256SUMS.txt` (328 B) | run `52414757125` — verde, construiu `91a1797`, o mesmo commit que o `ls-remote` dá para a tag hoje; as notas declaram a base herdada `b82d612`. O que as notas registram: Décima sexta release de compatibilidade deste fork. **Uma mudança de comportamento:** `table.nkeys()` e `table.isempty()` passam a existir. São |
| `v2.1-compat55-0.0.17` | `luajit-2.1-compat55-0.0.17-linux-x86_64.tar.gz` (716 005 B), `luajit-2.1-compat55-0.0.17-src.tar.gz` (2 187 717 B), `luajit_2.1+compat55-0.0.17-1_amd64.deb` (428 152 B), `SHA256SUMS.txt` (328 B) | run `52422429253` — verde, construiu `7e15d09`, o mesmo commit que o `ls-remote` dá para a tag hoje; as notas declaram a base herdada `b82d612`. O que as notas registram: Décima sétima release de compatibilidade deste fork. **Uma mudança de comportamento:** `table.isarray()` passa a existir. É **extensão de fork** (nenhuma versão de referência do Lua a tem), então a matriz **não** muda (ADR-046). Com ela fecha o bloco das quatro `table.*` do… |
| `v2.1-compat55-0.0.18` | `luajit-2.1-compat55-0.0.18-linux-x86_64.tar.gz` (716 878 B), `luajit-2.1-compat55-0.0.18-src.tar.gz` (2 197 800 B), `luajit_2.1+compat55-0.0.18-1_amd64.deb` (429 148 B), `SHA256SUMS.txt` (328 B) | run `52465730236` — verde, construiu `bb4c62b`, o mesmo commit que o `ls-remote` dá para a tag hoje; as notas declaram a base herdada `b82d612`. O que as notas registram: Décima oitava release de compatibilidade deste fork. **Nenhuma mudança de comportamento:** esta é uma release **só de ferramenta**, declarada como tal. O que muda é a saída do `luajit -bl`, que passa a listar as constantes, a nova opção `-bL`, que põe a linha de origem de cada… |
| `v2.1-compat55-0.0.19` | `luajit-2.1-compat55-0.0.19-linux-x86_64.tar.gz` (717 543 B), `luajit-2.1-compat55-0.0.19-src.tar.gz` (2 204 664 B), `luajit_2.1+compat55-0.0.19-1_amd64.deb` (429 868 B), `SHA256SUMS.txt` (328 B) | run `52466903883` — verde, construiu `d911fd6`, o mesmo commit que o `ls-remote` dá para a tag hoje; as notas declaram a base herdada `b82d612`. O que as notas registram: Décima nona release de compatibilidade deste fork. **Uma mudança de comportamento:** `jit.prngstate()` passa a existir — leitura e escrita do estado do PRNG do compilador. É **extensão de fork** (o Lua de referência não tem `jit`), então a matriz **não** muda (ADR-046). |
| `v2.1-compat55-0.0.20` | `luajit-2.1-compat55-0.0.20-linux-x86_64.tar.gz` (717 910 B), `luajit-2.1-compat55-0.0.20-src.tar.gz` (2 212 880 B), `luajit_2.1+compat55-0.0.20-1_amd64.deb` (429 552 B), `SHA256SUMS.txt` (328 B) | run `52469483414` — verde, construiu `ddeab5d`, o mesmo commit que o `ls-remote` dá para a tag hoje; as notas declaram a base herdada `b82d612`. O que as notas registram: Vigésima release de compatibilidade deste fork. **Uma mudança de comportamento:** duas funções de API C passam a existir — `lua_hashstring()` e `lua_hash()`. É **extensão de fork** (o Lua de referência não as tem), então a matriz **não** muda (ADR-046). Quem só escreve Lua não… |
| `v2.1-compat55-0.0.21` | `luajit-2.1-compat55-0.0.21-linux-x86_64.tar.gz` (720 864 B), `luajit-2.1-compat55-0.0.21-src.tar.gz` (1 525 301 B), `luajit_2.1+compat55-0.0.21-1_amd64.deb` (431 552 B), `SHA256SUMS.txt` (328 B) | run `52480789433` — verde, construiu `563c88b`, o mesmo commit que o `ls-remote` dá para a tag hoje; as notas declaram a base herdada `b82d612`. O que as notas registram: Vigésima primeira release de compatibilidade deste fork. **Uma mudança de comportamento:** passa a existir a biblioteca `thread` com `thread.exdata` e `thread.exdata2`, e as quatro funções de API C correspondentes (`lua_getexdata`/`lua_setexdata`,… |
| `v2.1-compat55-0.0.22` | `luajit-2.1-compat55-0.0.22-linux-x86_64.tar.gz` (721 553 B), `luajit-2.1-compat55-0.0.22-src.tar.gz` (1 560 911 B), `luajit_2.1+compat55-0.0.22-1_amd64.deb` (432 744 B), `SHA256SUMS.txt` (328 B) | run `52493723124` — verde, construiu `5068d04`, o mesmo commit que o `ls-remote` dá para a tag hoje; as notas declaram a base herdada `b82d612`. **A tag foi movida dentro desta release**: há dois runs, `52493013843` construindo `9880879` e `52493723124` construindo `5068d04` (descendente do primeiro); vale o segundo, e é o que gerou os quatro anexos. O que as notas registram: Vigésima segunda release de compatibilidade deste fork. **Só ferramenta e documentação: nenhuma mudança de comportamento.** O que entra é a extensão de depuração `src/luajit-gdb.py` (item 10 da fila do inventário de forks), adaptada a esta árvore, com sonda própria no CI.… |
| `v2.1-compat55-0.0.23` | `luajit-2.1-compat55-0.0.23-linux-x86_64.tar.gz` (720 435 B), `luajit-2.1-compat55-0.0.23-src.tar.gz` (1 587 880 B), `luajit_2.1+compat55-0.0.23-1_amd64.deb` (431 136 B), `SHA256SUMS.txt` (328 B) | run `52496255004` — verde, construiu `ea97548`, o mesmo commit que o `ls-remote` dá para a tag hoje; as notas declaram a base herdada `b82d612`. Estado das referências, nas notas: `refs/tags/v2.1-compat55` = `0d7ee74` (com `--force-with-lease`), `refs/heads/v2.1-compat55` = `1ef0c0d` e `refs/heads/v2.1` = `b82d612`. Conferido agora: `0d7ee74` é **descendente** de `ea97548`, o commit da tag da release — a referência móvel segue os commits de documento que vêm depois, não o commit da release. O que as notas registram: Vigésima terceira release de compatibilidade deste fork. **Quatro correções de resultado**, todas herdadas do `v2.1` e todas provadas com a correção revertida antes de entrar: `x ^ 2` dentro de traço, `<<`/`>>`/`~>>` compilados no arm 32 e no ppc, leitura de union depois de… |
| `v2.1-compat55-0.0.24` | `luajit-2.1-compat55-0.0.24-linux-x86_64.tar.gz` (721 479 B), `luajit-2.1-compat55-0.0.24-src.tar.gz` (1 687 606 B), `luajit_2.1+compat55-0.0.24-1_amd64.deb` (436 784 B), `SHA256SUMS.txt` (328 B) | run `52504024153` — verde, construiu `4b8c9d6`, o mesmo commit que o `ls-remote` dá para a tag hoje; as notas declaram a base herdada `b82d612`. As notas registram: `refs/tags/v2.1-compat55` `71b99d8` → commit `4b8c9d6` (com `--force-with-lease`), `refs/tags/v2.1-compat55-0.0.24` = `59e4b92` (objeto anotado) → commit `4b8c9d6`, `refs/heads/v2.1-compat55` = `1ef0c0d`, `refs/heads/v2.1` = `b82d612`. Conferido agora: `71b99d8` é objeto de tag anotada apontando para `4b8c9d6`, e o `ls-remote` dereferencia exatamente para `4b8c9d6`. O que as notas registram: Vigésima quarta release de compatibilidade deste fork, e a primeira que acrescenta **uma arquitetura**: o **RISC-V 64** (RV64GC, LP64D, GC64) passa a rodar a suíte inteira e a ABI do FFI sob `qemu-riscv64` no CI, como job bloqueante. O porte entra pelo item 12a da fila do… |
| `v2.1-compat55-0.0.25` | `luajit-2.1-compat55-0.0.25-linux-x86_64.tar.gz` (721 809 B), `luajit-2.1-compat55-0.0.25-src.tar.gz` (1 765 167 B), `luajit_2.1+compat55-0.0.25-1_amd64.deb` (437 116 B), `SHA256SUMS.txt` (328 B) | run `52512009269` — verde, construiu `3bd5c75`, o mesmo commit que o `ls-remote` dá para a tag hoje; as notas declaram a base herdada `b82d612`. As notas registram: `refs/tags/v2.1-compat55` `71b99d8` → **`3bd5c75`** (com `--force-with-lease`, depois do run verde), `refs/tags/v2.1-compat55-0.0.25` = `3bd5c75`, `refs/heads/v2.1-compat55` = `1ef0c0d`, `refs/heads/v2.1` = `b82d612` intocada. Conferido agora: o objeto `71b99d8` apontava para `4b8c9d6`, então o commit da referência móvel andou de `4b8c9d6` para `3bd5c75`. O que as notas registram: Vigésima quinta release de compatibilidade deste fork, e a segunda que acrescenta **uma arquitetura**: o **s390x** (64 bits, **big-endian**, GC64, dual-number, **sem compilador de traço**) passa a rodar a suíte inteira e a metade L→C da ABI do FFI sob `qemu-s390x` no CI, como… |
| `v2.1-compat55-0.0.26` | `luajit-2.1-compat55-0.0.26-linux-x86_64.tar.gz` (721 408 B), `luajit-2.1-compat55-0.0.26-src.tar.gz` (1 800 111 B), `luajit_2.1+compat55-0.0.26-1_amd64.deb` (436 160 B), `SHA256SUMS.txt` (328 B) | run `52537367304` — verde, construiu `9bec3a6`, o mesmo commit que o `ls-remote` dá para a tag hoje; as notas declaram a base herdada `b82d612`. As notas registram: `refs/tags/v2.1-compat55` fica em `3bd5c75` (esta release não move a referência móvel), `refs/tags/v2.1-compat55-0.0.26` = `9bec3a6`, `refs/heads/v2.1-compat55` = `1ef0c0d`, `refs/heads/v2.1` = `b82d612` **intocada**. O que as notas registram: vigésima sexta release deste fork, e a primeira que sai **fora do ciclo**, sozinha, para entregar uma correção de runtime: o hazard do arm64 do #1564 (`ra_dest()` podia entregar ao operando constante o mesmo registrador que a instrução escrevia, e `emit_kdelta()` derivava a constante desse registrador já sobrescrito — v9 saía `1360457` onde o interpretador diz `2042242`), com a correção em `ASMState.hazard` e `emit_kdelta()`, ADR-057, caso `test/cases/regression/21_arm64_kdelta_dest.lua` e a sonda do issue promovida a gate; e o que fica aberto: #1562 (DEBT-061, P2, com a alça escrita), #1565 (DEBT-063, P2) e a confiança do arm64, que só cresce com rodada medida. |
| `v2.1-compat55-0.0.27` | `luajit-2.1-compat55-0.0.27-linux-x86_64.tar.gz` (721 496 B), `luajit-2.1-compat55-0.0.27-src.tar.gz` (1 822 947 B), `luajit_2.1+compat55-0.0.27-1_amd64.deb` (435 996 B), `SHA256SUMS.txt` (328 B) | run `52542517743` — verde, construiu `a6d156b`, o mesmo commit que o `ls-remote` dá para a tag hoje; as notas declaram a base herdada `b82d612`. As notas registram: `refs/tags/v2.1-compat55` fica em `3bd5c75` (release de correção não move a referência móvel, como na `0.0.26`), `refs/tags/v2.1-compat55-0.0.27` = `a6d156b`, `refs/tags/v2.1-compat55-0.0.26` = `9bec3a6`, `refs/heads/v2.1-compat55` = `1ef0c0d`, `refs/heads/v2.1` = `b82d612` **intocada**. O que as notas registram: vigésima sétima release deste fork, a segunda que sai fora do ciclo, para entregar a correção do upstream #1565 — a cópia de struct que a ABI passa por referência não tinha referência de lugar nenhum e o GC podia coletá-la durante a chamada (100 de 100 no arm64); a correção ancora a cópia na pilha de valores do Lua, com as três medições antes do código (margem mínima de 25 slots, 782–784 → 792–799 ns por chamada, e duas cópias vivas de 100 para 0) — ADR-059; e o que fica aberto: Windows x64 sem runner, DEBT-067 (a raiz do #1562) e a fila do dono (LoongArch e depois `__gc` em tabelas). |
| `v2.1-compat55-0.0.28` | `luajit-2.1-compat55-0.0.28-linux-x86_64.tar.gz` (723 509 B), `luajit-2.1-compat55-0.0.28-src.tar.gz` (1 941 405 B), `luajit_2.1+compat55-0.0.28-1_amd64.deb` (439 984 B), `SHA256SUMS.txt` (328 B) | run `52610944142` — verde, disparado pelo push da tag. Tag `v2.1-compat55-0.0.28` criada localmente em `6a62ca0` e conferida por `git ls-remote` **antes** do run (passo 7) e **depois** (passo 12): o mesmo `6a62ca0`, a tag não se moveu. Dos 18 passos do run, 17 ficaram verdes, incluindo *Check that the tag is the commit being built* (`6a62ca0`), *Create the release if the tag has none* (título de três blocos derivado da tag, corpo = estas notas), *Attest the provenance of the artifacts* e *Verify the published artifacts* (download dos quatro anexos, `sha256sum -c`, fonte recompilada com a suíte, `.deb` instalado rodando a suíte); o único passo fora de verde é *Upload the verification log*, que é **pulado** num run verde de propósito (DEBT-045). Passo 13: `make deb TAG=v2.1-compat55-0.0.28` produz `Version: 1:2.1+compat55-0.0.28-1` no `control` e `luajit_2.1+compat55-0.0.28-1_amd64.deb` no nome (época fora do anexo). As notas registram: `refs/tags/v2.1-compat55` **avança** de `3bd5c75` para `6a62ca0` (arquitetura nova é degrau de compatibilidade, como nas `0.0.24` e `0.0.25`), `refs/tags/v2.1-compat55-0.0.28` = `6a62ca0`, `refs/tags/v2.1-compat55-0.0.27` = `a6d156b`, `refs/heads/v2.1-compat55` = `1ef0c0d` e `refs/heads/v2.1` = `b82d612` **intocada**. A referência móvel foi movida **depois** do run verde, com `--force-with-lease=refs/tags/v2.1-compat55:3bd5c75`; o `ls-remote` de fechamento dá `6a62ca0` nela. O que as notas registram: vigésima oitava release deste fork, e a **terceira que acrescenta uma arquitetura** — o **LoongArch64** (LA64, LP64D, GC64, dual-number, com compilador de traço) roda a suíte inteira e a metade L→C da ABI do FFI sob `qemu-loongarch64` no CI, como job bloqueante e **no caminho padrão de unwind** (sem `-DLUAJIT_NO_UNWIND`), fechando `842 testes, 834 passam, 0 falham, 8 pulos` — o mesmo placar do build nativo; o porte acusou cinco defeitos, todos fechados na causa com caso ou sonda: DEBT-069 (`lj_vm_num2int_check` devolvia o valor de falha sem a metade baixa), DEBT-071 (`vm_ffi_call` copiava oito vezes demais os argumentos de pilha), DEBT-070 (o `.eh_frame` da VM saía sem `DW_CFA_def_cfa_offset`, e o erro virava `PANIC` em vez de voltar pelo `pcall`), DEBT-072 (a superfície de 5.2 compilada fora do `.dasc` por causa de `#if LJ_52`) e o arredondamento com sinal de zero mais dois casts indefinidos; e o que fica aberto: ppc sem terminar a suíte (DEBT-037, 15 falhas de `53_idiv`, anterior a esta release), DEBT-067 como próximo da fila, `__gc` em tabelas só com desenho que responda aos três fatos medidos, minificação só quando o dono liberar, e Windows x64 sem runner |
| `v2.1-compat55-0.0.29` | `luajit-2.1-compat55-0.0.29-linux-x86_64.tar.gz` (722 566 B), `luajit-2.1-compat55-0.0.29-src.tar.gz` (1 952 650 B), `luajit_2.1+compat55-0.0.29-1_amd64.deb` (438 584 B), `SHA256SUMS.txt` (328 B) | run `52620237019` — verde, disparado pelo push da tag `v2.1-compat55-0.0.29` criada em `dc64382` e conferida por `git ls-remote` **antes** (passo da tag) e **depois** do run: o mesmo `dc64382`, a tag não se moveu. O único passo fora de verde é *Upload the verification log*, **pulado** num run verde de propósito (DEBT-045). O workflow baixou os quatro anexos, rodou `sha256sum -c`, recompilou a fonte com a suíte e instalou o `.deb` rodando a suíte. Fechamento medido por `git ls-remote`: `refs/heads/v2.1` = `b82d612` **intocada**, `refs/heads/v2.1-compat55` = `1ef0c0d` (não avançou), `refs/tags/v2.1-compat55` = `6a62ca0` (**não avançou**, como as notas declararam: correção não é degrau de compatibilidade), `refs/tags/v2.1-compat55-0.0.28` = `6a62ca0` e `refs/tags/v2.1-compat55-0.0.29` = `dc64382`. O que as notas registram: vigésima nona release deste fork e a primeira que fecha um defeito do compilador de traço herdado do upstream **na causa** — a família do #1562 tinha raiz em `loop_unroll()`, que reemitia `num` sobre um operando `int` substituído sem o `CONV`, e a correção revalida o tipo do operando na reemissão; a forma foi rastreada por estágio (0 no fim do registro e no `dce`, 2 a partir do `lj_opt_loop`), o slot foi descartado com as asserções do upstream ligadas, e depois da correção a sonda `1562ir` fica **vazia nos cinco alvos com JIT** (arm64 266 traços, arm 289, riscv64 295, ppc 285, loongarch64 293; s390x `SKIP`), agora como **gate** do `make upstream-gate`; o piso do x86-64 (300 rodadas compilado×interpretado em `test/tools/rounds.lua`, 0 divergências) e o `make bench` best-of-5 não pioram (laço numérico 13,83 → 13,03 ms, divisão inteira 1,36 → 1,32, `compile small chunk` 6,61 → 6,22). Fica declarado em aberto: a defesa da ADR-058 **sem uso** (sai só com rodada que mostre que nunca é tomada), o s390x sem testemunha por não ter JIT, ppc sem terminar a suíte (DEBT-037), `__gc` em tabelas só com desenho que responda aos três fatos medidos, minificação só com liberação do dono, e Windows x64 sem runner |

| `v2.1-compat55-0.0.30` | `luajit-2.1-compat55-0.0.30-linux-x86_64.tar.gz` (722 602 B), `luajit-2.1-compat55-0.0.30-src.tar.gz` (3 730 858 B), `luajit_2.1+compat55-0.0.30-1_amd64.deb` (438 692 B), `SHA256SUMS.txt` (328 B) | run `52672688575` — verde, disparado pelo push da tag `v2.1-compat55-0.0.30` criada em `e7fb993` e conferida por `git ls-remote` **antes** e **depois** do run: o mesmo `e7fb993`, a tag não se moveu. O único passo fora de verde é *Upload the verification log*, **pulado** num run verde de propósito (DEBT-045). O workflow baixou os quatro anexos, rodou `sha256sum -c`, recompilou a fonte com a suíte e instalou o `.deb` rodando a suíte; passo 13 (`make deb TAG=v2.1-compat55-0.0.30`) deu `Version: 1:2.1+compat55-0.0.30-1`, e `check-deb-versions.sh` fechou a ordem. Fechamento medido por `git ls-remote`: `refs/heads/v2.1` = `b82d612` **intocada**, `refs/heads/v2.1-compat55` = `1ef0c0d` (não avançou), `refs/tags/v2.1-compat55` = `6a62ca0` (**não avançou**, como as notas declararam), `refs/tags/v2.1-compat55-0.0.29` = `dc64382` e `refs/tags/v2.1-compat55-0.0.30` = `e7fb993`. O que as notas registram: trigésima release deste fork, com três mudanças de comportamento em alvos entregues — DEBT-075 (`<close>` em mips/mips64: `BC_TBC` gravava `L->base` antes de `lj_state_tbcopen`, 804/794/2/8 e 805/794/3/8 → 842/834/0/8 nos dois), DEBT-076 (`gc_mark` iterativo sobre `ud->uv`, `GCUV_CHAIN=3000000` com `verdict: PASS`) e DEBT-077 (ABI o32/FPXX de `struct { double x, y; }`: `CCALL_HANDLE_REGARG` exige `ngpr == 2*nfpr` quando há ponteiro oculto de sret, antes `p.x=0`/`1.08699e-311`, depois `verdict: PASS`; `ffiabi`, `pairprobe` e a suíte viraram gate nos dois alvos mips) — e `__gc` em tabelas integrado atrás de `LUAJIT_ENABLE_TABGC` desligada (DEBT-078, ADR-061), com ordem global, ASAN, arm64 e custo de ~25 ns/iter medidos. Catálogo 77 itens, 6 abertos (0 executáveis, 1 bloqueado, 5 decisão), 71 fechados; suíte 842/834/0/8, matriz 61/89 inalterada; ficam abertos DEBT-033/037/051/064/065/066 e Windows x64 sem runner |
| `v2.1-compat55-0.0.31` | `luajit-2.1-compat55-0.0.31-linux-x86_64.tar.gz` (724 996 B), `luajit-2.1-compat55-0.0.31-src.tar.gz` (3 735 732 B), `luajit_2.1+compat55-0.0.31-1_amd64.deb` (440 296 B), `SHA256SUMS.txt` (328 B) | run `52684634123` — verde, disparado pelo push da tag `v2.1-compat55-0.0.31` criada em `ed8bed1` e conferida por `git ls-remote` **antes** e **depois** do run: o mesmo `ed8bed1`, a tag não se moveu. O único passo fora de verde é *Upload the verification log*, **pulado** num run verde de propósito (DEBT-045). O workflow baixou os quatro anexos, rodou `sha256sum -c`, recompilou a fonte com a suíte e instalou o `.deb` rodando a suíte; passo 13 (`make deb TAG=v2.1-compat55-0.0.31`) deu `Version: 1:2.1+compat55-0.0.31-1`, e `check-deb-versions.sh` fechou a ordem. Gates da tag, todos `success`: `release` `52684634123`, `ci` `52684634190`, `multiarch` `52684634183` (nove alvos, incluindo ARM e x86 de 32 bits), `toolchain` `52684634148` e `diag` `52684634142`. Fechamento medido por `git ls-remote`: `refs/heads/v2.1` = `b82d612` **intocada**, `refs/heads/v2.1-compat55` avançou de `1ef0c0d` até o commit de registro desta rodada, passando pelo commit da release `ed8bed1` (o valor exato do branch é conferido por `git ls-remote`: esta linha não pode guardar o próprio SHA), `refs/tags/v2.1-compat55` = `ed8bed1` (movida com `--force-with-lease` depois do run verde, como as notas declararam), `refs/tags/v2.1-compat55-0.0.30` = `e7fb993` e `refs/tags/v2.1-compat55-0.0.31` = `ed8bed1`. O que as notas registram: trigésima primeira release deste fork, `__gc` em tabelas **ligado por padrão** (DEBT-033/DEBT-078, ADR-061/062), matriz 62/89 OK e suíte 844/834/0/10, mais as duas correções de backend de 32 bits que a release expôs (x86 32 bits: `RC` == `RD`/NARGS corrompendo `L->top` no fallback de `setmetatable`; ARM: imediatos `DISPATCH_GL` de `strempty`, `tmpbuf` e `tmptv` fora do alcance K12). Catálogo 77 itens, 5 abertos (0 executáveis, 1 bloqueado, 4 de decisão), 72 fechados; ficam abertos DEBT-037/051/064/065/066 e Windows x64 sem runner. |
| `v2.1-compat55-0.0.33` | `luajit-2.1-compat55-0.0.33-linux-x86_64.tar.gz` (723 890 B), `luajit-2.1-compat55-0.0.33-src.tar.gz` (3 751 410 B), `luajit_2.1+compat55-0.0.33-1_amd64.deb` (438 252 B), `SHA256SUMS.txt` (328 B), `luajit-2.1-compat55-0.0.33-windows-msvc-x86_64.zip` (481 970 B), `luajit-2.1-compat55-0.0.33-windows-mingw-x86_64.zip` (729 314 B), `SHA256SUMS-windows.txt` (239 B) | runs `52816225537` (Linux) e `52816755721` (Windows MSVC/MinGW corrigido) — `success`; CI `52816225456` e multiarch `52816225608` — `success`; tag em `f68a0ca6f6604530e9f775dbfd42f051d72178f0`, árvore idêntica ao merge `b04dffe9`; Windows: fontes da tag `f68a0ca`, workflow/attestação `949a6304`; `refs/heads/v2.1` e `refs/heads/v2.1-compat55` intocadas; PPC 851/826/15/10 com as mesmas 15 falhas do baseline (DEBT-037), não bloqueante |
| `v2.1-compat55-0.0.34` | 23 anexos: binários de 15 combinações, 2 zips Windows, tarball fonte, `.deb` e somas | run `53086974223` — `success`, commit `c426e52068f828ea43ab5aa1edb555ca9f6775d5`; release e anexos publicados |
| `v2.1-compat55-0.0.35` | `luajit-2.1-compat55-0.0.35-linux-x86_64.tar.gz` (729 995 B), `luajit-2.1-compat55-0.0.35-src.tar.gz` (3 928 512 B), `luajit_2.1+compat55-0.0.35-1_amd64.deb` (442 484 B), `SHA256SUMS.txt` (328 B) | run `53230244618` — `success`; tag `72f66fbfe83c0d014439c4561f08236bee7eb48a` confirmada antes e depois; build, suíte, proveniência, anexos e verificação publicados concluíram; upload de log pulado como esperado |


As releases `compat-3b` e `compat-4` ficaram **sem anexos** por algumas horas depois de
publicadas.
Causa, correção e prova:

### Causa (duas falhas encadeadas)

1. **O job morria antes de empacotar.** O passo "Regenerate the inventory and
   fail if it is stale" comparava `docs/compat/matrix.md` recém-gerado com o
   commitado. O gerador escrevia a linha `Binary: LuaJIT 2.1.<carimbo>`, e o
   carimbo vem do horário do commit; na máquina do CI a linha sempre saía
   diferente da commitada. Como o passo de anexar vem depois, nada era enviado
   e o erro visível era só "Process completed with exit code 1".
2. **O passo de empacotamento copiava `README.md`**, que não existe neste
   repositório (o upstream publica `README`, sem extensão). Depois de corrigir
   (1) o job passou a falhar um passo adiante, no `cp`.

Os anexos do ambiente de publicação também falhavam por outro motivo,
independente: `gh release upload` fala com `uploads.github.com`, fora da
allowlist de rede do sandbox (`SSL_ERROR_SYSCALL`, reportado pelo `gh` como
`EOF`).

### Correção

* `test/tools/inventory.lua` não escreve mais o carimbo de build, então a
  matriz regerada é idêntica byte a byte em qualquer máquina;
* o workflow compara o diff ignorando a linha `Binary:`, para republicar tags
  antigas cujo gerador ainda emite o carimbo;
* o empacotamento copia `README` e, quando existe, as notas da release
  (`RELEASE.md`);
* `DESTDIR` passou a ser absoluto (as regras de instalação fazem `cd src`
  antes de escrever, então um caminho relativo caía em `src/dist/`);
* a publicação deixou de depender do sandbox: quem constrói, anexa e confere é
  a ação `release.yml`, disparada com `gh workflow run release.yml --ref
  arena/021ad84a-luajit -f tag=<tag>`.

### Prova

Depois de anexar, a própria ação **verifica o que ficou publicado** — não o que
está em `dist/`:

1. baixa os quatro anexos da release;
2. roda `sha256sum -c SHA256SUMS.txt`;
3. extrai o tarball de código-fonte publicado, compila e roda `make test`;
4. instala o `.deb` com `sudo dpkg -i`, confere `luajit -v`, a superfície da
   5.2 e roda a suíte completa da tag com o **binário instalado**.

Cada uma dessas checagens publica a própria anotação
(`::error title=verify: …`), porque o log do job também não é acessível do
ambiente que publica.

```sh
gh run view 52192169793          # compat-4, todas as etapas verdes
gh api repos/mikhail-miguel/LuaJIT/releases/tags/compat-4 \
  --jq '.assets[] | "\(.name)  \(.digest)"'
```

### Pacote Debian

Toda release passa a levar um `.deb` (ADR-018). O pacote é gerado por
[`tools/packaging/make-deb.sh`](../../tools/packaging/make-deb.sh) ou por
`make deb TAG=compat-N`, instala em `/usr` (binário, bibliotecas, cabeçalhos,
`jit/*.lua`, man page e `pkg-config`), e traz as notas da release como
`/usr/share/doc/luajit/changelog.gz`. O script só termina com sucesso depois de
extrair o pacote e executar o binário extraído; o workflow repete a prova com
`dpkg -i` de verdade.

### Checksums

Ficam **apenas** no `SHA256SUMS.txt` anexado. O tarball de binário e o `.deb`
são reempacotados a cada execução (mtimes, ordem do `ar`), então números fixos
nas notas envelhecem — foi o que aconteceu com a `compat-3b`, cujas notas
traziam checksums de tarballs construídos localmente que nunca chegaram a ser
anexados. O tarball de código-fonte é o único reprodutível (`git archive`), e
seu digest vem se mantendo idêntico entre execuções e máquinas.
