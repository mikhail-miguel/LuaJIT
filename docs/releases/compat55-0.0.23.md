# LuaJIT 2.1 compat55-0.0.23: compatibilidade parcial com Lua 5.5

Vigésima terceira release de compatibilidade deste fork. **Quatro correções de
resultado**, todas herdadas do `v2.1` e todas provadas com a correção revertida
antes de entrar: `x ^ 2` dentro de traço, `<<`/`>>`/`~>>` compilados no arm 32 e
no ppc, leitura de union depois de escrita de outra largura e carga fundida
atravessando chamada C. Vem junto a frente de triagem das issues abertas do
upstream — o documento `docs/compat/08-upstream-triage.md` e a sonda
`test/tools/upstream/` (`make upstream`).

* Tag da release: **`v2.1-compat55-0.0.23`** → commit **`ea97548`** (o commit da
  release; os dois commits de documento que vieram depois não a movem).
* **Commit exato da base herdada do LuaJIT: `b82d612`** (branch `v2.1`,
  intocada). A diferença entre as duas é `git log b82d612..refs/tags/v2.1-compat55`.
* Referências no fechamento, medidas com `git ls-remote` (ADR-053):

  | ref | valor | avançou nesta sessão? |
  |-----|-------|-----------------------|
  | `refs/tags/v2.1-compat55` | `0d7ee74` | **sim** (`--force-with-lease`, a cada release) |
  | `refs/heads/v2.1-compat55` | `1ef0c0d` | **não** — sessão de trabalho só escreve na própria branch |
  | `refs/heads/v2.1` | `b82d612` | não, e não deve |

  O nome `v2.1-compat55` existe como **tag** e como **branch**, e as duas não
  andam juntas: a referência publicada é a **tag**, a branch é histórico. Sempre
  que esta página citar `v2.1-compat55` sem qualificar, leia a tag.
* Binário: `luajit-2.1-compat55-0.0.23-linux-x86_64.tar.gz`.
* Código-fonte: `luajit-2.1-compat55-0.0.23-src.tar.gz`.
* Pacote Debian: `luajit_2.1+compat55-0.0.23-1_amd64.deb`, com o campo
  `Version:` em **`1:2.1+compat55-0.0.23-1`** — a época **não** aparece no nome
  do arquivo (ADR-030).
* Suíte: **393 casos, 786 execuções** (JIT ligado + desligado), verdes nos dois
  modos e em todas as arquiteturas do CI (x86-64, arm64 nativo, arm e ppc sob
  qemu). Matriz **89 verificações — 61 OK, 6 partial, 22 absent**, inalterada.
  Catálogo **62 itens — 8 abertos, 54 fechados**, nenhum P1 aberto.
* `*VERSION`, `jit.version`, `jit.version_num` e `BCDUMP_VERSION` **não** mudam.
  O formato do bytecode não é tocado.

## O que muda comportamento

Os quatro casos abaixo são defeitos do `v2.1` que esta árvore herdou; em todos, o
**interpretador estava certo** e o código compilado estava errado. Quem não usa o
JIT não vê diferença nenhuma.

**1. `x ^ 2` em traço (upstream #1551).** O otimizador trocava `x ^ 2` por
`x * x`, e `pow(x, 2)` difere de `x * x` em um ulp para alguns `x`. Um laço quente
devolvia `0x1.b13114b9c51dcp+53` onde a mesma expressão num ponto frio devolvia
`0x1.b13114b9c51ddp+53`. A dobra saiu; `x ^ 0` e `x ^ 1` ficam, porque são
exatas. **Custo declarado:** `x ^ 2` em traço passa a ser uma chamada a `pow()`
— é o preço de o JIT devolver o mesmo bit que o interpretador, a mesma escolha
da 0.0.14 para `math.floor`/`math.ceil`.

**2. `<<`, `>>` e `~>>` no arm 32 e no ppc (upstream #1560).** O interpretador
mascara a contagem com 31 nesses alvos (`LJ_TARGET_MASKSHIFT` é 0, o VM emite
`and cnt, cnt, #31`) e `bit.lshift()` sempre fez o mesmo; o gravador do bytecode
ia direto ao deslocamento, então `x << 32` dava `0` no código compilado e `x` no
interpretador — e o mesmo para as 31 contagens seguintes. Agora o gravador
mascara onde o hardware não mascara. Nos alvos que mascaram (x86, arm64) nada
muda: o `and` é dobrado de volta.

**3. Union com membros de larguras diferentes (upstream #1563).** Depois de
`u.word = 0`, uma escrita em `u.bytes[i]` não invalidava a leitura de `u.word`:
a análise de aliasing só deixava aliasar pares de sinalidade oposta, então
`int32_t` e `uint8_t` no mesmo objeto eram declarados disjuntos. **Isto era
corrupção de dado silenciosa** — a leitura devolvia o valor de antes da escrita.
Dois acessos inteiros de larguras diferentes agora forçam recarga, salvo quando
as alocações são provadamente distintas.

**4. Carga fundida atravessando chamada C (upstream #1567).** O assembler funde
a carga no operando que a consome, o que a move para o ponto de uso; a barreira
de fusão conhecia chamada Lua mas não chamada C (`IR_CALLXS`). Com três `modf()`
escrevendo no mesmo buffer, a soma dava `1797872` em vez de `690000`. Chamada C
passa a ser barreira, em todas as fusões que já tratavam chamada Lua.

## O que entra sem mudar comportamento

* `test/tools/upstream/` — a sonda de cada issue do lote de dezembro (oito
  arquivos, mais um `run.sh` que imprime `verdict: PASS|FAIL|SKIP` por issue).
  `make upstream` roda tudo e está **dentro do `make compat`**.
* `test/cases/regression/15` a `18` — os quatro casos de regressão (14 execuções
  por modo somadas), cada um com o porquê e a contraprova no cabeçalho.
* Jobs `arm64-native` e `qemu` do `multiarch.yml` — rodam `make upstream` **fora
  do gate** e publicam o veredito no resumo do run e numa anotação por issue. É
  o mesmo tratamento que o ppc já recebia: defeito herdado não pinta CI de
  vermelho, mas fica visível, e o dia em que a sonda fica verde é o dia de
  promovê-la a gate.
* `docs/compat/08-upstream-triage.md`, ADR-051 (política da triagem) e ADR-052
  (as quatro correções), mais as entradas DEBT-056 a DEBT-063 no catálogo.

## O que fica declarado em aberto

* **#1562 (arm64, SIGILL em traço de laço)** — reproduzido no CI: uma palavra de
  instrução inválida entre as rodadas 105 e 224, em três runs do runner
  arm64. DEBT-061, P2.
* **#1564 (arm64, aritmética inteira em laço)** — reproduzido com os mesmos
  números do relato: `1360457` compilado contra `2042242` interpretado.
  DEBT-062, P2.
* **#1565 (arm64 e Windows x64, struct por referência sem âncora)** — reproduzido
  no arm64 Linux: **100 de 100** chamadas veem o argumento mudar. DEBT-063, P2;
  depende de uma decisão de desenho (onde ancorar a cópia), não de digitação.
* **#1561 (narrowing de TOBIT)** — sem oráculo de reprovação: o relato mede
  tempo. A sonda registra a razão entre o caso com constante pequena e o com
  constante grande: **1,1× no x86-64, 3,2–3,4× no arm64, 1,5–3,9× no arm 32 e
  10,1–11,4× no ppc**. É tempo, não resultado: a razão varia entre runs (no arm
  32 por um fator de 2,5×) e o que ela sustenta é a ordem de grandeza. DEBT-060, P3, esperando decisão.
* As **56 issues restantes** do upstream não foram triadas nesta rodada: o dono
  nomeou os relatos de dezembro, e a fila decidida (item 12) tem precedência.
* Nenhuma issue do upstream foi comentada ou fechada em nosso nome, e nenhuma
  correção de terceiro foi importada: as quatro são escritas nesta árvore, com o
  relato citado como origem do caso (ADR-051).
* DEBT-051 (bump de `BCDUMP_VERSION`) segue agrupado com a próxima mudança de
  bytecode. Esta release não mexe no bytecode.
* `LUA54-ISTAILCALL` segue ABSENT (ADR-039); os 6 PARTIAL não mudaram.
