# LuaJIT 2.1 compat55-0.0.9: compatibilidade parcial com Lua 5.5

Nona release de compatibilidade deste fork e a **primeira que acrescenta
funcionalidade de linguagem**: fecha a **etapa 10**, com cinco mudanças de
comportamento pedidas por quem executa código das versões novas. Também é a
primeira release com **época Debian `1:`** no pacote e a primeira com
**atestação de proveniência** de build.

* Tag: `v2.1-compat55-0.0.9` — âncora dos artefatos desta página.
* **Commit exato da base herdada do LuaJIT: `b82d612`** (`v2.1`, intocada).
  Todo o trabalho desta release está em `v2.1-compat55`, e a diferença entre as
  duas é `git log b82d612..v2.1-compat55`.
* Binário: `luajit-2.1-compat55-0.0.9-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.9-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.9-1_amd64.deb` — o campo `Version:` do
  pacote é **`1:2.1+compat55-0.0.9-1`** (a época **não** aparece no nome do
  arquivo, e o porquê está abaixo).
* Suíte: **306 casos, 612 execuções** (JIT ligado + desligado), verde em x86-64,
  nas quatro builds de flag e no `make asan`; arm64 nativo e arm 32 bits sob qemu
  verdes no job `multiarch`; ppc constrói e a execução segue **pendente, não
  resolvida** (DEBT-037).
* `*VERSION`, `jit.version` e `jit.version_num` **não** mudam: a identificação de
  runtime continua LuaJIT 2.1. A compatibilidade é declarada no título, nestas
  notas e na matriz.

## As cinco mudanças de comportamento da etapa 10

Todas foram medidas contra a referência (lua5.3.6 e lua5.4.8, builds locais) e
têm teste na suíte rodando com JIT ligado **e** desligado.

1. **`//` entre cdata** (DEBT-003). `7LL // 2LL` era erro; agora é `3LL`, com
   divisão de 64 bits com e sem sinal truncando para menos infinito
   (`-7LL // 2LL == -4LL`), divisão por zero com a mensagem da 5.3 e
   `math.mininteger // -1LL` saturando como a referência. `__idiv` funciona
   também para cdata.
2. **`table.unpack` honra `__index`** (DEBT-028). Deixou de ser um alias do
   `unpack` da 5.1: `table.unpack(setmetatable({1,2,3}, {__index = ...}), 1, 5)`
   responde `1 2 3 104 105`, como a 5.3. O **`unpack` global continua cru**, por
   decisão registrada (ADR-012), e a diferença está pinada por teste.
3. **`debug.getlocal` com índice negativo** (DEBT-030). **Não houve mudança de
   código**: a evidência do catálogo estava errada (lia `-1` como "o último
   vararg"; o índice negativo conta a partir do **primeiro**) e o fork já
   respondia igual à 5.3. O caso passou a ser testado.
4. **Cadeia de `__call` até 15 níveis** (`LUA55-CALL-CHAIN`). Antes o fork parava
   no segundo nível; agora 1 a 15 resolvem e o 16º é recusado, que é o limite que
   a 5.5 documenta. `t.__call = t` termina em erro em vez de girar.
5. **`ipairs` honra `__index`** (DEBT-005). Era a divergência mais perigosa da
   lista — **silenciosa**: o laço terminava no primeiro buraco da tabela. Agora
   cada índice é resolvido por `__index`, e o laço termina no primeiro `nil`,
   venha ele da tabela ou do metamétodo. O caminho rápido do interpretador
   desvia para o corpo C quando a tabela tem metatabela; tabela sem metatabela
   continua no caminho rápido.

## Matriz atual (recontada por parse do arquivo)

**88 verificações — 59 OK, 7 PARTIAL, 22 ABSENT**
([`../compat/matrix.md`](../compat/matrix.md)). Era 87/54/8/25 na 0.0.8: uma
verificação nova (a de `//` em cdata) e quatro que mudaram de estado.

| versão-alvo | OK | PARTIAL | ABSENT |
|-------------|----|---------|--------|
| 5.1 (legado preservado) | 4 | 0 | 0 |
| 5.2 | 32 | 1 | 12 |
| 5.3 | 11 | 3 | 7 |
| 5.4 | 9 | 2 | 2 |
| 5.5 | 3 | 1 | 1 |
| **total** | **59** | **7** | **22** |

O grau do título continua **parcial**: há 7 PARTIAL e 22 ABSENT.

* **Os 7 PARTIAL:** `debug.setuservalue` aceitando qualquer valor;
  `string.pack/unpack/packsize`; `math.type`/`math.tointeger`/`math.ult` (a
  lacuna de criticidade alta é o subtipo inteiro de 64 bits); `utf8.charpattern`;
  a variável de controle do `for` somente leitura (existe, atrás de
  `LUAJIT_ENABLE_LUA55COMPAT`); `collectgarbage('generational')`; e `global` com
  modo estrito (implementado, com o desvio do DEBT-051).
* **Os 22 ABSENT:** 12 de 5.2 (a maior parte é API C — `lua_rawlen`,
  `lua_compare`, `lua_rotate`, `lua_absindex`, `lua_pushglobaltable`,
  `luaL_requiref`, `luaL_tolstring`, `luaL_len`, `luaL_getsubtable` —, mais
  `_ENV`, `__gc` para tabelas e `select()` com índice negativo); 7 de 5.3
  (subtipo inteiro de 64 bits, operadores bit a bit em 64 bits, metamétodos bit
  a bit, rejeição de float não integral, `tostring` de inteiro,
  `lua_geti/lua_seti`, `lua_isinteger`); 2 de 5.4 (`istailcall`,
  `lua_newuserdatauv`); 1 de 5.5 (`collectgarbage('param')`).

## Desempenho

A etapa toca o despacho de metamétodo, então foi medida antes e depois
(`make bench`, 10 rodadas intercaladas em ordem aleatória, processos presos ao
mesmo núcleo, mediana — porque a mesma máquina varia até ±7% em `pairs` quando
medida duas vezes com o mesmo binário):

| carga | antes da etapa 10 | depois | variação |
|-------|-------------------|--------|----------|
| laço numérico (JIT) | 13,57 ms | 13,57 ms | +0,1% |
| `pairs` tabela simples (200k) | 3,54 ms | 3,29 ms | −7,1% |
| `ipairs` tabela simples (200k) | 2,87 ms | 2,88 ms | +0,3% |
| chamadas de função (2M) | 2,40 ms | 2,40 ms | +0,0% |
| `string.format("%d")` (200k) | 18,90 ms | 18,95 ms | +0,2% |
| compilar chunk pequeno | 6,55 ms | 6,61 ms | +0,8% |

Nenhuma carga saiu da faixa de ruído; `pairs` oscilou para os dois lados nas
rodadas, que é ruído e não ganho. As duas cargas de `ipairs` entraram no
`bench.lua` nesta etapa, porque a correção do DEBT-005 não tinha medidor:

* `ipairs` sobre tabela **sem** metatabela continua no caminho rápido — o teste
  de metatabela que a correção acrescentou custa +0,3%;
* `ipairs` **seguindo `__index`** custa 111 ns/op (22,0 ms), contra 0,06 ms da
  base — mas a base não fazia o laço: ela **parava no primeiro buraco**. Não é
  regressão, é o custo de deixar de estar errado, e só é pago quando a tabela
  tem metatabela.

## Época Debian `1:` e a ordem de instalação

O pacote desta release é o **primeiro** com época (ADR-030):

```
Version: 1:2.1+compat55-0.0.9-1
```

Motivo medido, não estético: `.` (0x2e) ordena acima de `+` (0x2b), então os
pacotes antigos `2.1.compat3b-1` … `2.1.compat7-1` ficavam **acima** de qualquer
`2.1+compat55-…` sem época, e instalar um pacote corrente sobre um antigo era um
*downgrade* para o `dpkg`. Uma época ordena acima de qualquer versão sem época e
resolve o problema de uma vez:

| forma | exemplo | ordem relativa |
|-------|---------|----------------|
| pacote da distribuição (base do LuaJIT) | `2.1` | mais baixa |
| esquema antigo do fork | `2.1.compat7-1` | acima da base |
| corrente, sem época (0.0.1 … 0.0.8) | `2.1+compat55-0.0.8-1` | abaixo do esquema antigo |
| **corrente, com época (0.0.9 …)** | **`1:2.1+compat55-0.0.9-1`** | **acima de tudo que não tem época** |

Ou seja: o pacote desta release **ordena acima do pacote da distribuição e acima
de todas as releases anteriores deste fork**, e a verificação é
`tools/packaging/check-deb-versions.sh` (`dpkg --compare-versions`), rodado no
build.

**A época não está no nome do arquivo** (`luajit_2.1+compat55-0.0.9-1_amd64.deb`)
porque o GitHub reescreve caracteres fora de `[A-Za-z0-9._+-]` em nomes de
anexo: um `:` publicado como `luajit_1:2.1+…` viraria `luajit_1.2.1+…` e todo
`SHA256SUMS.txt` falharia `sha256sum -c` no arquivo baixado. A época é do campo
`Version:`; título, tag e nomes de anexo não têm época.

## Proveniência dos artefatos

Esta é a **primeira release com atestação de proveniência** (DEBT-042, ADR-037),
no lugar de assinatura própria — o projeto não tem chave e não guarda uma:

```sh
gh attestation verify luajit-2.1-compat55-0.0.9-linux-x86_64.tar.gz \
  --repo mikhail-miguel/LuaJIT
```

A atestação cobre **o conteúdo** (digest SHA-256), **a origem de build**
(workflow, repositório, commit da tag, run) e **o processo** (a tag é construída,
a suíte roda e a matriz é conferida antes de empacotar). O que **não** cobre, e
está escrito em [`README.md`](README.md) §Proveniência:

* não é assinatura de pacote — `apt`/`dpkg` não verificam atestação, e um
  repositório `apt` deste projeto precisaria de `Release.gpg`;
* não atesta qualidade, revisão nem ausência de defeito;
* não sobrevive a conta comprometida: quem publica um commit novo emite uma
  atestação válida para ele — o que protege é a rastreabilidade do commit;
* não substitui o `SHA256SUMS.txt` contra corrupção de download (e ele não
  substitui a atestação contra troca);
* não verifica offline sem o bundle e a raiz de confiança do Sigstore em cache.

Os anexos **não são sobrescritos**: o upload não usa `--clobber`, e um run que
tente republicar um nome já publicado falha. Nome de anexo publicado é contrato.

## Desvios declarados que continuam (e os novos)

Os cinco desvios que já existiam seguem iguais e agora têm **ADR** próprio:
`_ENV` fora de escopo (ADR-034), teto do vetor de `<close>` respondendo
`out of memory` (ADR-033), mensagem de argumento com `'?'` (ADR-036), `//` sem
caminho rápido no interpretador (ADR-032) e o que a matriz chama de ABSENT ser
escopo declarado (ADR-035). Cada um é pinado por teste quando é pinável — são
quatro testes novos em `test/cases/regression/12_deviations.lua`.

Desvios **novos** desta etapa, todos pinados:

* `table.unpack` usa `#t` cru como fim default (a 5.3 respeita `__len`) e exige
  tabela no primeiro argumento (a 5.3 aceita qualquer valor com comprimento);
* a cadeia de `__call` passa só o objeto chamado como argumento extra, onde a
  referência passa cada intermediário (`f(t, …)` contra `f(a, t, …)`) — o VM
  reserva um único slot para o desvio de metamétodo;
* `debug.getlocal` com índice negativo **em tail call que também tem parâmetros
  fixos** responde `nil`, igual ao commit base `b82d612` (herdado do upstream,
  medido na base — não é regressão do fork);
* `ipairs` sobre tabela cujo valor falta com `__index` fica no **interpretador**:
  o protocolo de gravação de fast function não pós-processa resultado de
  metamétodo. É decisão de desempenho, não de semântica.

## Como verificar

```sh
make test          # 306 casos x 2 modos = 612 execuções, verde
make compat        # suíte + matriz + README reconciliado + contagem de débitos
make asan          # 612/612 sob AddressSanitizer
make deb           # reproduz o pacote; confira o campo Version: com época
tools/packaging/check-deb-versions.sh   # prova a ordem com dpkg
gh attestation verify <anexo> --repo mikhail-miguel/LuaJIT
```

## Dívida aberta depois desta release

**11 itens abertos** de 53 no catálogo (42 fechados): 5 executáveis adiados
(DEBT-017, 026, 041, 045, 046), 3 bloqueados com prova de ambiente (DEBT-036,
037, 043) e 3 dependendo de decisão do dono (DEBT-029, 031, 051). Os detalhes
estão em [`../audit/technical-debt.md`](../audit/technical-debt.md).

**DEBT-051 continua agrupado com a próxima mudança de bytecode** — nunca um bump
isolado de `BCDUMP_VERSION` —, e **DEBT-029** e **DEBT-031** ficam para depois.
