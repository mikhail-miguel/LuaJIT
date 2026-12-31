# 04 — Decisões de arquitetura (ADRs)

Formato: contexto → decisão → consequências. Uma entrada por decisão que
alguém revisitaria no futuro ("por que diabos está assim?").

---

## ADR-001 — Compatibilidade é aditiva, não é "modo 5.4"

**Contexto.** Existem dois caminhos possíveis: (a) transformar o LuaJIT em um
Lua 5.4 completo, (b) manter a linguagem 5.1 e acrescentar o que não conflita.

**Decisão.** (b). `LUA_VERSION` continua `"Lua 5.1"`, o bytecode continua o da
5.1 e nenhuma palavra-chave nova muda o significado de programa existente.
Funcionalidades que **exigem** mudar semântica existente (`select(-1)`,
`tostring(3.0)`) ficam explicitamente de fora ou atrás de decisão registrada em
ADR-004.

**Consequências.** O fork nunca será "Lua 5.4"; será "LuaJIT com o superconjunto
útil da 5.2–5.5". Ecossistema LuaJIT (OpenResty, Kong, Neovim) continua
funcionando, que é o ponto do fork.

---

## ADR-002 — Sem subtipo `integer` de 64 bits; emulação em `double`

**Contexto.** A mudança central da 5.3 é o subtipo inteiro com aritmética de 64
bits e wrap-around. O LuaJIT guarda números em `double` no `TValue`, e o FFI,
o trace compiler e o GC dependem disso.

**Decisão.** Não reimplementar aritmética inteira. Oferecer a **API** de
inteiros (`math.type`, `math.tointeger`, `math.ult`, `math.maxinteger`,
`math.mininteger`) com semântica "inteiro exato em `double`" (`±2^53-1`),
marcada como `PARTIAL` na matriz.

**Consequências.**
* `math.maxinteger` é `9007199254740991`, não `9223372036854775807`. Código que
  usa o valor como sentinela de 64 bits precisa de ajuste — documentado.
* `math.type(3)` devolve `"integer"` para valores sem parte fracionária dentro
  do intervalo exato; `3.0` continua sendo `"float"` só se veio de operação
  float... **não**: em `double` não há como distinguir `3` de `3.0`. A decisão é
  `math.type` reportar `"integer"` quando o valor é integral e está no
  intervalo exato, e `"float"` caso contrário. Isso é uma aproximação
  documentada, não uma igualdade com a 5.3.
* `string.format("%d", 3.5)` continua truncando (comportamento 5.1) em vez de
  errar como a 5.3. Mantido por compatibilidade; registrado como desvio.

---

## ADR-003 — Testes rodam com JIT ligado **e** desligado

**Contexto.** O LuaJIT tem dois motores executando o mesmo bytecode. Um bug de
compatibilidade pode aparecer em apenas um deles (tipicamente: o interpretador
aceita, o trace compiler grava IR errado).

**Decisão.** O runner executa cada caso duas vezes, com `jit.on()` e `jit.off()`,
e trata os resultados como um único conjunto.

**Consequências.** Suíte ~2× mais lenta (ainda < 1 s) e cobertura real dos dois
caminhos. Casos que só fazem sentido com JIT ligado checam `jit.status()`.

---

## ADR-004 — `select(-1)` mantém o comportamento 5.1

**Contexto.** A 5.2 passou a rejeitar índice negativo em `select`. Mudar isso
quebraria código 5.1 existente sem ganho para código novo (ninguém depende de
*erro*).

**Decisão.** Manter o comportamento 5.1 (devolve o elemento a partir do fim) e
registrar como desvio `BEHAVIOUR-PIN(5.2)` na suíte. `select(0, ...)` continua
errando, como em todas as versões.

**Consequências.** A matriz marca `LUA52-SELECT-NEG` como `ABSENT`
deliberadamente. É uma lacuna aceita, não um esquecimento.

---

## ADR-005 — `rawlen`/`table.pack` são as primeiras entregas

**Contexto.** Priorização por uso × risco.

**Decisão.** A Etapa 1 é 100% aditiva e isolada em `lib_base.c`/`lib_table.c`,
sem tocar em `lj_meta`/`lj_record`. Isso permite estabelecer o fluxo
(teste vermelho → implementação → teste verde → matriz atualizada → commit)
com risco próximo de zero antes de encarar a VM.

**Consequências.** Ganho de conformidade rápido e um "padrão de fábrica" para
as etapas seguintes.

---

## ADR-006 — Documentação e estado vivem no repositório

**Contexto.** Organização do trabalho também existe em ferramentas externas
(Linear). Ferramentas mudam; o fork não pode depender delas para explicar a si
mesmo.

**Decisão.** `docs/compat/` é a fonte de verdade. O Linear espelha o mesmo
conteúdo em issues e documentos, mas nenhuma decisão existe **apenas** lá.
A matriz é gerada por código (`test/tools/inventory.lua`), nunca escrita à mão.

**Consequências.** Toda etapa tem custo extra de documentação — pago de propósito.

---

## ADR-008 — Fatiar `LJ_52` em vez de reimplementar a 5.2

**Contexto.** O fork já continha boa parte da 5.2 atrás de
`LUAJIT_ENABLE_LUA52COMPAT` (`LJ_52`), um flag tudo-ou-nada que mistura
superfície aditiva (`rawlen`, `table.pack`) com mudanças de comportamento
(`os.execute()`, `__len` em tabelas). Ligá-lo quebraria código 5.1; mantê-lo
desligado deixava compatibilidade na mesa; reimplementar duplicaria código
existente e testado.

**Decisão.** Três grupos independentes:
`LJ_52LIB` (aditivo, **ligado**), `LJ_52META` (metatabela, **ligado**, ADR-009)
e `LJ_52` (demais mudanças de comportamento, desligado). Cada grupo tem um
`LUAJIT_DISABLE_*` correspondente.

**Consequências.** Quem precisa de um binário estritamente 5.1 pode desligar
cada grupo. A documentação precisa manter a tabela de flags atualizada.

---

## ADR-009 — `__len`/`__pairs` em tabelas ligados por padrão

**Contexto.** Honrar `__len` e `__pairs` em tabelas é a única mudança desta
fase que um programa 5.1 **pode** observar: se ele pendura `__len`/`__pairs` numa
tabela e conta com o fato de serem ignorados.

**Decisão.** Ligar por padrão (`LJ_52META`). Quem pendura esses campos quer o
comportamento 5.2 — o caso contrário é um programa com um campo morto. E o
caminho rápido é preservado: a VM testa `metatable != NULL` e, em seguida, o
flag `nomm` que `lj_meta_len` mantém atualizado, então `#t` em tabela com
metatabela sem `__len` custa um teste de bit a mais (medido em `make bench`,
dentro do ruído).

**Consequências.** `LUAJIT_DISABLE_LUA52META` existe para quem discordar.

---

## ADR-010 — `__gc` para tabelas não entra agora

**Contexto.** A 5.2 passou a finalizar tabelas com `__gc`. O GC do LuaJIT é
incremental, separado por tipo, e a fila de finalização atual só conhece
`userdata`/`cdata`.

**Decisão.** Não implementar nesta fase: o custo (passada extra sobre tabelas,
risco de latência e de reentrância no GC) é desproporcional ao uso, e o upstream
também não tem. Fica como desvio documentado (`LUA52-GC-TABLE` = `ABSENT`).

**Consequências.** Código 5.2+ que depende de finalização de tabela precisa usar
`ffi.gc` ou `newproxy` explicitamente.

---

## ADR-020 — `<close>` é um opcode próprio, com livro-caixa por thread

**Contexto.** `<const>` é só parser (marcar a variável e recusar atribuição), mas
`<close>` exige que a VM saiba, em tempo de execução, **quais slots** fechar —
e fechar em quatro saídas de escopo (fim normal, `break`, `goto`/`continue` e
erro). Um local do LuaJIT é um slot de registrador (índice em `L->base`), não
uma célula estável: qualquer coisa que guarde ponteiros para `TValue` quebra
quando a pilha cresce (um `__close` que chama função cresce). Também não existe
"CI" por escopo na VM deste fork.

**Decisão.**

1. **Opcode novo.** O parser, ao ver `<close>`, emite
   `BC_TBC A=<slot> D=<const da string do nome>`. O opcode é o registro: ele
   aceita `nil` e `false` sem metamétodo (a referência também aceita), exige
   `__close` **cru** na metatabela (sem `__index`, como a 5.4) e, se faltar,
   levanta `variable 'x' got a non-closable value` com a posição da declaração
   — mesma mensagem e mesmo prefixo `chunk:linha:` da referência.
2. **Livro-caixa de offsets, não ponteiros.** `lua_State` ganha
   `tbcvec`/`ntbc`/`sizetbc`; cada entrada é um **offset em relação a
   `L->stack`**. É o único jeito de sobreviver a realocações da pilha no meio
   de um `__close`. O vetor cresce 4 → 8 → … e tem teto (`LJ_MAX_TBC`).
3. **Saída de escopo.** `BC_UCLO` (que já fechava upvalues em fim de bloco,
   `break` e `goto`) passa a chamar `lj_state_close`, que fecha as variáveis
   to-be-closed **antes** das upvalues, em ordem inversa de declaração. Cada
   entrada é **removida antes** do metamétodo rodar, para um `__close` que
   falha não fechar a mesma variável duas vezes. Com
   `openupval == 0 && ntbc == 0` o handler continua sem chamar C: quem não usa
   `<close>` não paga nada.
4. **`return` e tail call.** `return` dentro de escopo com `<close>` emite o
   `UCLO` antes do `RET`. Um `return f()` **deixa de ser tail call** quando há
   variável pendente: a referência mantém os pendentes até o retorno do
   chamado e fecha depois (`d/nil c/nil`, não `c/nil d/nil`); reaproveitar o
   frame forçaria o fechamento antes.
5. **Unwinding.** `lj_err.c:unwindstack` fecha os pendentes dos frames
   descartados com o objeto de erro na pilha, e cada `__close` roda dentro de
   um `lj_vm_pcall`: erro no `__close` **substitui** o erro pendente (e é o que
   sai do `pcall`/do processo), em vez de derrubar o interpretador.
6. **`coroutine.close`.** Fecha o que a coroutine suspensa deixou pendente,
   rodando os metamétodos na thread corrente, e devolve `false, erro` se um
   deles falhar (como a 5.4).
7. **`<close>` é constante.** Igual à 5.4: atribuir a uma variável `<close>` é
   erro de compilação, mesmo sem `<const>`.

**Consequências.**

* `BC_TBC` é NYI no gravador de traços (`lj_record.c`): função que declara
  `<close>` roda no interpretador, como já acontece com `_ENV`/`pcall`.
  `BCDUMP_VERSION` sobe, então bytecode salvo antes da etapa não carrega.
* Dois desvios declarados, medidos contra a referência:
  (a) `__close` chamado por `coroutine.close` roda na thread **corrente**
  (`coroutine.running()` responde a main), enquanto a 5.4 roda na coroutine;
  (b) `coroutine.yield` dentro de `__close` levanta "attempt to yield across
  C-call boundary" (a 5.4 permite no fim normal de escopo), porque o
  fechamento entra na VM por uma chamada C.
* O caminho de fechamento é código de VM: só x86-64 (e x86, mesma família) foi
  construído e testado aqui; ver `05-pending.md` para as demais arquiteturas.

---

## ADR-019 — A biblioteca da 5.4 entra sob `LJ_54LIB`, com três desvios conscientes

**Contexto.** A Etapa 5 traz `warn`, `coroutine.close`,
`debug.setcstacklimit`, `__name` no `tostring` e os nomes de modo do
`collectgarbage`. Destes, só `__name` pode mudar a saída de um programa 5.1
válido (um objeto que carrega `__name` e é impresso). O plano original pedia
ainda `error(nil)` virando string, `collectgarbage("param")` e `for` com
controle read-only.

**Decisão.**

* **Flag nova `LJ_54LIB`**, no mesmo padrão de `LJ_52LIB`/`LJ_52META`: ligada por
  padrão, desligável (`LUAJIT_DISABLE_LUA54LIB`). A superfície 5.4 é
  majoritariamente aditiva e o desvio de `__name` é o que a própria referência
  faz.
* **`__name` vale no `tostring`** (e portanto em `string.format("%s")`, que usa
  o mesmo caminho), com `__tostring` tendo prioridade e `__name` não-string
  ignorado — igual à 5.4.9. O ganho de compatibilidade é grande (é o que faz
  bibliotecas de classes e mensagens de erro legíveis) e o custo é um lookup de
  tabela só para tabelas/userdata **com** metatabela.
* **`warn` começa desligado** e obedece `@on`/`@off`: é o que um programa vê no
  interpretador de referência, que só instala o escritor de avisos com `-W`.
  Qualquer `@...` desconhecido é engolido, para que um verbo de controle futuro
  não apareça como texto. Argumentos são validados mesmo com avisos desligados.
* **`debug.setcstacklimit` é stub fiel**: valida o argumento e responde sempre
  `200`, sem guardar nada. É o que a 5.4.3+ faz — um limite C menor é primitiva
  de crash, e LuaJIT tem contabilidade de pilha própria.
* **`coroutine.close`** faz o ciclo de vida de verdade (fecha upvalues abertos,
  aborta traço, solta a função inicial, encolhe a pilha) e reproduz as quatro
  respostas da referência. Como `<close>` ainda não existe (etapa 6), o lugar
  onde as variáveis a-fechar serão chamadas está marcado na função.
* **`collectgarbage("generational")` é PARTIAL**: aceito para não quebrar
  código 5.4, mas LuaJIT tem um coletor incremental e a resposta é sempre
  `"incremental"`. `"param"` não foi implementado: a referência também recusa.

**Consequências.** Três itens saíram do plano original por não existirem na
referência (`error(nil)` → string, `"param"`) ou por pertencerem a outra etapa
(`for` read-only, que vai junto com os atributos da 5.5). Dois desvios ficam
declarados e fixados em teste: o modo do `collectgarbage` e o interruptor de
avisos ser por processo (o `global_State` do LuaJIT não tem slot para ele e o
fork não muda ABI por uma flag).

---

## ADR-018 — Toda release leva pacote `.deb`, e a publicação é verificada pela própria ação

**Contexto.** As releases `compat-3b` e `compat-4` foram anunciadas com
binário, fonte e checksums, mas ficaram horas sem anexo. Investigando o
workflow, havia duas falhas encadeadas (carimbo de build na matriz tornando o
job "stale" sempre; `cp README.md` de um arquivo que não existe) e, por cima,
um limite do ambiente: `upload.github.com` e os CDNs de asset/log estão fora da
allowlist de rede de quem publica, então nem anexar nem conferir dali funciona.
Ao mesmo tempo, o requisito do projeto passou a incluir um `.deb` por release.

**Decisão.**

* **Quem publica é o GitHub Actions**, não o sandbox. O job constrói a tag, roda
  a suíte, empacota (dois tarballs + `.deb`), anexa e **verifica o que ficou
  publicado**: baixa os anexos, `sha256sum -c SHA256SUMS.txt`, recompila o
  tarball de código-fonte e instala o `.deb` com `dpkg -i`, terminando por rodar
  a suíte da tag com o binário instalado.
* **Checksums só no `SHA256SUMS.txt` anexado.** Tarball de binário e `.deb` não
  são reprodutíveis byte a byte entre execuções; publicar números fixos nas
  notas cria documento errado — foi o que aconteceu na `compat-3b`.
* **A matriz é determinística.** O gerador não escreve o carimbo de build, para
  que "matriz desatualizada" signifique de fato conteúdo desatualizado.
* **`.deb` como artefato de primeira classe**: `tools/packaging/make-deb.sh`
  (alvo `make deb TAG=…`) monta o pacote a partir do `make install`, com
  control/md5sums/licença/notas, e se autoconsome extraindo e executando o
  binário; o workflow usa o mesmo script e, para tags anteriores a ele, um
  fallback inline equivalente.
* **Falhas do job precisam ser legíveis de fora**: cada checagem da verificação
  publica uma anotação própria, porque o log do run não é acessível do ambiente
  que publica.

**Consequências.** Publicar deixou de ser um passo manual dependente de rede do
sandbox; o custo é depender do Actions do fork. Publicar de novo uma tag antiga
é `gh workflow run release.yml --ref <branch> -f tag=<tag>` e o job reempacota,
reanexa (`--clobber`) e reverifica.

---

## ADR-016 — `//` é um opcode real, com semântica de float

**Contexto.** A Etapa 4 precisava do operador de divisão inteira da 5.3. Havia
três caminhos: desugar para `math.floor(a/b)` no parser, criar um opcode e
implementar `floor` em assembly nos sete backends, ou criar o opcode e delegar a
operação ao caminho de metamétodo em C.

**Decisão.**

* **Opcode real** (`BC_IDIVVN/NV/VV`). Desugar para chamada de função quebraria
  o trace compiler exatamente no código que mais usa `//`, e não honraria
  `__idiv` (a referência chama o metamétodo, não `math.floor`).
* **Semântica = `floor(a/b)`.** Sem subtipo inteiro (ADR-002), esta é
  literalmente a definição da referência para floats. A única diferença
  inalcançável é o erro `attempt to perform 'n//0'`, que a referência só produz
  quando os dois operandos são inteiros.
* **Um só lugar para a conta.** `lj_vm_idiv` é usada pelo fold de constantes do
  parser e por `lj_meta_arith`; o gravador de traços grava `IR_DIV` +
  `IR_FPMATH` `FLOOR`, reusando as regras de fold existentes em vez de criar um
  opcode de IR novo.
* **Interpretador pelo caminho lento.** Os sete backends mandam `BC_IDIV*`
  para o metamétodo em C em vez de duplicarem `divsd`+piso. O custo aparece só
  em código interpretado; o JIT cobre os laços quentes.

**Consequências.** Mudança em muitos arquivos (bytecode, metamétodos, parser,
gravador, sete backends), com o risco concentrado na ordem dos enums — que é
justamente o que os `LJ_STATIC_ASSERT` de `lj_parse.c` protegem. Custo medido:
nenhum (`//` 1,41 ms contra `/` 1,40 ms em laço de 1M). Os handlers dos backends
que não são x86-64 **não foram verificados em hardware** nesta etapa; estão
registrados em `05-pending.md`.

---

## ADR-017 — `math.type` classifica por valor, não por representação

**Contexto.** Sem subtipo inteiro, `math.type(3)` e `math.type(3.0)` não podem
ser distinguidos: são o mesmo `double`. A referência responde `"integer"` e
`"float"` justamente com base nessa distinção.

**Decisão.** A classificação é **por valor**: inteiro dentro da faixa de 64 bits
→ `"integer"`; qualquer outro número → `"float"`; não-número → `nil`. A mesma
regra vale para `math.tointeger` (devolve o valor ou `nil`) e para `math.ult`
(compara como `uint64_t` depois de exigir representação inteira).

**Consequências.** Código 5.3 que testa `math.type(x) == "integer"` funciona;
código que espera `"float"` para um valor inteiro escrito como `3.0` não. É
declarado como PARTIAL na matriz e fixado em `test/cases/53_math_type.lua`, que
roda nos dois interpretadores e separa explicitamente o caso divergente.
`math.maxinteger`/`mininteger` ficam **fora**: anunciar `2^53-1` como máximo
seria um valor errado para quem compara com a referência.

---

## ADR-015 — Cada etapa validada vira uma release com binário e notas

**Contexto.** O projeto precisa ser consumível: quem quer testar a
compatibilidade não deveria ter que compilar o fork para saber o que ganhou.

**Decisão.** Toda etapa concluída e validada gera uma tag `compat-<etapa>` e uma
release no GitHub com: binário Linux x86-64 (`luajit` + `libluajit.a` +
cabeçalhos), tarball do código-fonte da tag, e notas com **compatibilidades
adicionadas, testes executados, pendências e desvios declarados**. As mesmas
notas ficam versionadas em `docs/releases/`, e a release é registrada no Linear
no issue da etapa.

A release só é publicada depois de: `make test` verde com JIT ligado e
desligado, `make inventory` regerado e commitado, `make bench` sem regressão
quando a etapa toca a VM, e documentação atualizada no mesmo commit.

**Consequências.** O histórico de compatibilidade fica auditável por tag, sem
depender da interface do GitHub. O custo é um passo de empacotamento por etapa —
deliberadamente manual, para não publicar artefato de árvore suja.

---

## ADR-012 — Nenhum recurso antigo é removido sem conflito concreto

**Contexto.** Cada versão nova do Lua removeu nomes antigos (`math.mod`,
`string.gfind`, `table.setn`, `table.getn`, `setfenv`, `newproxy`,
`loadstring`, `module`, `math.atan2`/`log10`/`pow`/...). O objetivo deste fork
não é imitar a versão mais nova, é ser **o mais compatível possível com todas
elas**: um programa de 5.1 e um de 5.4 devem rodar no mesmo binário.

**Decisão.** Nada é removido por estar obsoleto. Regra prática:

1. Nome antigo e nome novo coexistem sempre que não conflitam — é o caso de
   `package.loaders`/`package.searchers` (a mesma tabela),
   `math.mod`/`math.fmod` (duas funções, mesmo cálculo) e
   `string.gfind`/`string.gmatch` (a mesma função, como em 5.1).
2. Quando a assinatura muda (por exemplo `coroutine.running` devolvendo dois
   valores), a mudança é aditiva e documentada, com teste de fixação.
3. Só existe remoção quando há **conflito real e irresolúvel**, e nesse caso o
   recurso, o conflito, a decisão e o teste que prova a incompatibilidade vão
   para o Linear e para `05-pending.md`.
4. A regra é executável: `test/cases/legacy_surface.lua` e as quatro sondas
   `LEGACY-51-*` do inventário falham se um nome antigo sumir.

**Estado.** Conflitos reais encontrados até agora: **nenhum**. Na Etapa 3b,
`math.mod`, `string.gfind` e `table.setn` foram **restaurados**.

**Consequências.** O binário fica maior e a documentação precisa distinguir
"existe por compatibilidade" de "é a forma recomendada". O manual em `doc/`
deve ganhar essa marcação quando a Etapa 9 (C API) for concluída.

---

## ADR-013 — `string.pack` fala inteiros de 64 bits, mas recusa fração

**Contexto.** O formato `string.pack` da 5.3 define tamanhos e semântica de
inteiros de 64 bits; LuaJIT guarda todo número em `double` (ADR-002), então há
duas escolhas: emular 64 bits com perda, ou aceitar apenas o que cabe.

**Decisão.**

* `j`/`J` têm 8 bytes em qualquer plataforma, para o formato ser portátil entre
  builds de 32 e 64 bits (o Lua de referência também usa 64 bits em ambas).
* Um argumento fracionário é **erro** (`number has no integer representation`),
  não truncamento: `string.pack("i4", 1.5)` gravaria `1` e corromperia o dado
  em silêncio. É a única forma de manter o contrato de serialização.
* O valor é exigido dentro do intervalo do tamanho pedido, com `integer
  overflow` / `unsigned overflow` como na referência; valores negativos em
  formato sem sinal são escritos em complemento de dois (é o que a referência
  faz ao converter para `lua_Unsigned`).
* Acima de `2^53` a leitura arredonda para o `double` mais próximo. Isso é
  registrado como PARTIAL (`LUA53-STRING-PACK`) e testado comparando **bytes**,
  porque a comparação numérica não detecta a perda.

**Consequências.** Dados serializados por um Lua de 64 bits com inteiros acima
de `2^53` não são reproduzidos exatamente; até `2^53` — o intervalo inteiro que
um `double` representa — o *round-trip* é exato. `string.format("%d")` continua
truncando, porque ali o contrato é o da 5.1 e mudá-lo quebraria código
existente.

---

## ADR-014 — Guardas no gravador de traços em vez de semântica duplicada

**Contexto.** A Etapa 3b deu semântica 5.3 a `math.random` (recusa de fração,
intervalo vazio, `random(0)` = todos os bits). O gravador de traços,
`recff_math_random`, emitia IR para as formas antigas. Resultado medido: em laço
compilado, `math.random(0)` devolvia **1** para sempre, enquanto o
interpretador devolvia um valor aleatório — divergência JIT × interpretador, o
pior tipo de bug porque só aparece sob carga.

**Decisão.** O gravador passou a emitir guardas das pré-condições
(`floor(m) == m` via `m <= floor(m)`, `m >= 1`, `m <= n`), com avaliação em
tempo de gravação quando os argumentos são constantes. Guarda falsa = saída da
trace; o interpretador então faz o certo. Nada de reimplementar a semântica em
IR.

**Consequências.** Custo medido: nenhum (`math.random(1,100)` em laço, 3,90 ms
contra 3,94 ms da base, `make bench`). A regra vale para toda etapa futura:
**toda mudança de semântica de fast function precisa de guarda no gravador**,
senão o JIT fica com a semântica antiga.

---

## ADR-011 — Bibliotecas novas são portes fiéis da referência, não reescritas

**Contexto.** `utf8`, `string.pack` e afins existem no Lua de referência como
código pequeno, autocontido e com semântica já especificada, incluindo
mensagens de erro. Reescrever "no estilo LuaJIT" multiplicaria as chances de
divergência silenciosa.

**Decisão.** Portar `lutf8lib.c` (5.4.9) quase literalmente, mudando só o que a
API 5.1 obriga (`luaL_register`, `lua_pushnil`, codificação inline no lugar de
`%U`). As expectativas de teste são validadas **contra um binário 5.4 real**
antes de entrarem na suíte: `test/cases/53_utf8.lua` roda nos dois.

**Consequências.** Cada função nova chega com contrato verificado por um oráculo
externo, não pela minha memória da especificação. Desvios ficam explícitos
quando a infraestrutura do LuaJIT impede o porte (caso do `charpattern`).

---

## ADR-007 — Erros e mensagens acompanham o Lua de referência

**Contexto.** Bibliotecas testam mensagens de erro (`pcall` + `match`) e código
de usuário as exibe.

**Decisão.** Ao portar funções da 5.4 (`string.pack`, `utf8`), as mensagens de
erro são copiadas da implementação de referência, inclusive o texto e o
número do argumento, em vez de inventar mensagens próprias.

**Consequências.** Porte um pouco mais verboso; testes de terceiros passam sem
ajuste.

---

## ADR-021 — O modelo numérico do build não vaza para a compatibilidade

**Contexto.** O LuaJIT tem dois modelos de número, escolhidos por arquitetura em
`lj_arch.h`: *single* (todo número é `double`) e *dual* (`LJ_DUALNUM`, inteiros
de 32 bits guardados com etiqueta própria). No x86-64 deste fork o padrão é
*single*; em `arm`, `arm64` e `ppc` é *dual*. A diferença aparecia no código de
compatibilidade, que testava `tvisnum(o)` — verdadeiro só para o subtipo
`double`. Medido no arm64 nativo (job `arm64-native`, etapa 6b):

```
math.type(3)                  -> nil      (esperado "integer")
math.tointeger(3)             -> nil
math.ult(1, 2)                -> erro "number has no integer representation"
string.format("%q", 3)        -> "\"3\""  (esperado 3)
```

Nada disso falhava no x86-64, e a matriz de compatibilidade declarava as quatro
funções como conformes.

**Decisão.** A camada de compatibilidade lê números por um caminho que aceita os
dois subtipos, e testa presença de número com `tvisnumber()`, nunca com
`tvisnum()` sozinho. `lib_math.c` ganhou `math_number_value()`, usado por
`math.type`, `math.tointeger` e `math.ult`; `lj_strfmt.c` passou a reconhecer o
subtipo inteiro em `%q`. A semântica visível continua a de ADR-002: "inteiro" é
uma propriedade do **valor** (número inteiro dentro da faixa de 64 bits), não da
representação, então `math.type(3)` responde `"integer"` e `math.type(3.0)`
também — o desvio já declarado de não haver subtipo distinto.

**Consequências.** O comportamento das funções de compatibilidade passa a ser o
mesmo com `-DLUAJIT_NUMMODE=1`/`2` e nas arquiteturas *dual*, o que é o que
permite à suíte rodar em arm e arm64. O custo é um ramo a mais por conversão nas
arquiteturas *dual* (a *single* cai direto em `numV`). Quem escrever código novo
nessa camada precisa dos dois testes: `53_math_type.lua`, `52_string.lua` e
`54_lib.lua` rodam em arm64 no CI e travam a regressão.

**Prova.** Os testes acima são os mesmos casos da suíte; a falha foi observada
antes da correção nos três arquivos citados e o job `arm64-native` fica verde com
434/434 depois dela.

---

## ADR-022 — O catálogo de débitos é a fonte única; a fila é curta

**Contexto.** Até a etapa 6b, as pendências viviam em três lugares que
envelheciam em ritmos diferentes: `05-pending.md` (com itens resolvidos, itens
do snapshot base e listas copiadas de etapas antigas), as seções "pendências
registradas" de `03-state.md` e as notas de release. A auditoria 6c encontrou
duas afirmações falsas nesse arranjo (limite de 7 na cadeia de `__call`; fast
path do `UCLO` só em x86/x64) e uma contagem inflada por verificações
duplicadas.

**Decisão.** Um repositório só, três papéis separados:

* [`../audit/technical-debt.md`](../audit/technical-debt.md) — **todos** os
  débitos técnicos, com identificador estável (`DEBT-nnn`), localização,
  evidência, impacto, alternativas, recomendação e condição de encerramento.
  Um item entra aqui uma única vez e sai quando a condição de encerramento for
  verdadeira e testada.
* [`05-pending.md`](05-pending.md) — **fila curta** da próxima etapa, na ordem
  de execução, com ponteiro para o `DEBT-nnn`.
* [`../README.md`](../README.md) — porta de entrada única, com o mapa "que
  documento responde o quê".

**Consequências.** Nenhum item aberto tem dois lugares; as notas de release e os
documentos de etapa passam a ser registro histórico e não são reescritos (só
corrigidos quando afirmam algo falso sobre o código). Quem resolve um débito
atualiza o catálogo **e** a fila no mesmo commit. Custo: um documento a mais para
manter; ganho: a pergunta "o que está quebrado?" tem resposta única e auditável.

---

## ADR-023 — Como contar (casos, execuções, verificações)

**Contexto.** A mesma palavra era usada para três coisas: a suíte imprime
`434 tests` (execuções), os documentos chamavam isso de "434 casos", e a matriz
tinha 91 linhas para 87 verificações porque quatro sondas foram registradas duas
vezes na etapa 4. Nenhum número publicado conseguia ser reconciliado com outro.

**Decisão.**

* **Caso** = uma função registrada com `H.test` num arquivo de `test/cases/`.
  Hoje: **217**.
* **Execução** = um caso rodado num modo do JIT. A suíte roda dois modos
  (`on` e `off`), então o resumo imprime **434 execuções**. Todo documento que
  citar o número diz qual dos dois é.
* **Verificação** = uma sonda com identificador único em
  `test/tools/inventory.lua`, que gera `docs/compat/matrix.md`. Hoje: **87**
  (52 OK, 6 PARTIAL, 29 ABSENT), contadas por seção da matriz.
* Identificador de sonda é **único**: `sort | uniq -d` sobre os identificadores
  da matriz tem de sair vazio. Sonda nova para um fato já medido substitui a
  antiga; duas sondas do mesmo fato, só com identificadores distintos e um
  comentário dizendo por que medem coisas diferentes.

**Consequências.** Os números de etapas anteriores ficam como registro
histórico (não são reescritos), mas `03-state.md`, `01-inventory.md` e
`../README.md` passam a usar a contagem reconciliada. O runner **não** muda de
formato nesta etapa: mudar a linha de saída exigiria revisar todos os parsers de
saída por um ganho só de rótulo.

---

## ADR-024 — Mudança de bytecode exige `BCDUMP_VERSION` próprio

**Contexto.** A etapa 4 precisava de três opcodes (`IDIVVN`, `IDIVNV`, `IDIVVV`)
e os inseriu no meio do bloco aritmético do `BCDEF`, o que renumerou todos os
opcodes seguintes. `BCDUMP_VERSION` continuou `2`. Resultado verificado na
auditoria 6c: um `string.dump` produzido pelo binário da base `b82d612` é aceito
pelo binário atual e o processo morre com SIGSEGV ao executar o chunk. O
`lj_bcdump.h` já avisa: "se você fizer qualquer modificação privada no bytecode
ou no formato do dump, **deve** definir `BCDUMP_VERSION` para `0x80` ou mais".

**Decisão.** O fork usa a faixa privada do campo de versão:

* `BCDUMP_VERSION = 0x80` a partir da correção; dumps de qualquer build
  anterior passam a ser recusados com `bad byte-code format`, que é o
  comportamento seguro.
* Toda mudança futura de opcode, de ordem de opcode ou do formato do dump sobe
  esse número. O comentário em `src/lj_bcdump.h` é o lembrete e
  [`../interfaces.md`](../interfaces.md) §3.5 é o contrato.
* A suíte passa a ter um caso que carrega um dump antigo embutido e exige a
  recusa — não basta o teste manual que a auditoria fez.

**Consequências.** Chunks pré-compilados por builds anteriores deixam de
carregar (é o objetivo). As notas de release da correção dizem isso
explicitamente, e a tabela de "Riscos abertos" perde a linha que hoje só
documenta o problema.

**Implementação (etapa 6d, commit `69f81a9`).** `BCDUMP_VERSION = 0x80` em
`src/lj_bcdump.h:47`; mensagem de recusa é `cannot load incompatible bytecode`
(`LJ_ERR_BCFMT` em `src/lj_bcread.c`). Os fixtures de
`test/cases/regression/08_bcdump.lua` são os dumps reais de `e50b019` e de
`b82d612`; a garantia não depende deles, porque um terceiro caso forja o byte de
versão sobre um dump atual. DEBT-001 fechado.

## ADR-025 — Gate de CI: x86-64, matriz e clone limpo a cada push

**Contexto.** Até a 6d, o único lugar onde a suíte rodava em x86-64 era o
`release.yml`, na tag, e a matriz de conformidade só era regerada na release
(DEBT-039, DEBT-044). O `multiarch.yml` cobria arm64, arm e ppc, mas a
arquitetura em que as releases são construídas e em que o desenvolvimento
acontece não tinha check por push; e nada verificava a documentação, embora a
etapa 6c tivesse feito essa verificação à mão.

**Decisão.** Um workflow novo, `ci.yml`, com dois jobs, ambos a cada push:

* `x86-64` — build, `make compat` (suíte nos dois modos + `make inventory`) e
  `git diff --exit-code` em `docs/compat/matrix.md` e `baseline.txt`. Os dois
  números medidos vão para o resumo do run, para o verde dizer o que cobriu.
* `clean-clone` — clona o commit em diretório vazio e roda, sem flag extra, os
  três comandos de [`../operations.md`](../operations.md) §7; falha se a árvore
  não terminar limpa. O transcrito fica fora do clone de propósito.

O ppc continua não bloqueante (`multiarch.yml`), mas o estado vai para o resumo
do run, com `::warning::` e artifact (ADR próprio, DEBT-040): não bloqueia e não
mente.

**Por que não `continue-on-error` global nem job único.** Um `continue-on-error`
global esconderia a regressão de x86-64 que o job existe para pegar; e juntar
multi-arch com o gate de x86-64 faria o gate medir o emulador alheio. Separar
deixa cada check com um significado só: `ci` significa "nesta arquitetura e
nestes documentos", `multiarch` significa "nas outras arquiteturas".

**Consequências.** Push que muda comportamento sem regerar a matriz falha; push
que muda a receita de build sem atualizar `docs/` falha. Custo: dois jobs curtos
(~25 s cada no run `52266573883`). Em troca, DEBT-039, DEBT-044 e DEBT-048
fecham, e a fila do catálogo antes da etapa 7 fica em DEBT-024 e DEBT-025.

## ADR-026 — As flags `LUAJIT_DISABLE_*` ficam; a suíte é que aprende a pular

**Contexto.** `DEBT-024` registrava três flags de build documentadas
(`LUAJIT_DISABLE_LUA52LIB`, `LUAJIT_DISABLE_LUA52META`,
`LUAJIT_DISABLE_LUA54LIB`, em `src/lj_arch.h`) que compilavam e **quebravam a
suíte**: 36, 18 e 26 falhas de 444 no build da 6d. A documentação de
[`../build.md`](../build.md) §3 as apresentava como opção de build; na prática,
quem as usasse não conseguia distinguir "desliguei de propósito" de "quebrei o
build". O relatório da 6c deixou duas saídas: governar os casos por uma noção
de features, ou remover as flags.

**Decisão.** As três flags ficam. A suíte passa a **declarar** de que superfície
cada caso depende, e a declarar não é o mesmo que tolerar:

1. `H.needs(feature)` / `H.needs({f1, f2})` no `test/harness.lua` marca os casos
   registrados em seguida; `H.needs()` limpa. O motivo do pulo é **gerado** da
   tabela fechada `FEATURE_FLAG` (feature → flag + nome humano), então a saída
   diz sempre `# SKIP LUAJIT_DISABLE_<X> removes <feature>`, nunca "skip" seco.
2. `test/run.lua` sonda cada superfície no início da execução e falha com
   `Bail out!` se um caso pedir uma feature que não existe na tabela — nome
   errado é erro do runner, não pulo silencioso.
3. O número de pulos é **fixo por flag** e verificado no CI: 44 (52LIB), 32
   (52META), 34 (54LIB). O job `flags` do `ci.yml` roda uma variante por
   execução e reprova se houver qualquer falha, se a contagem divergir do
   documentado ou se um pulo não citar a flag que o causou.
4. `test/cases/00_flags.lua` fixa o contrato de **tudo ou nada por grupo**: cada
   flag remove a superfície inteira do seu grupo ou não remove nada. Um build
   meio-desligado (metade do grupo presente) reprova antes de tudo.

O `DEBT-025` (alvo de sanitizador) entra junto como `make asan`, com a receita
que já estava validada em [`../build.md`](../build.md) §5, e job `asan` no CI.

**Por que não remover as flags.** Remover a válvula para que a suíte passe
inverte a prioridade: o produto (um binário configurável, com a superfície 5.2+
desligável para quem quer ficar perto de 5.1) existiria para servir a suíte. As
flags são também a única forma barata de medir o custo de cada superfície sem
mexer no código. O problema nunca foi a existência das flags — foi a suíte não
saber o que o build tinha.

**Por que não uma lista de falhas esperadas.** Uma lista de "estas falhas são
normais" seria um segundo conjunto de testes que apodrece em silêncio: um caso
que passa a falhar por regressão entraria na lista sem ninguém ver. Pulo
declarado é diferente: ele diz *por que* não rodou, e a contagem fixa faz o erro
de gating aparecer como falha de job, não como diferença de número.

**Custo aceito.** Três builds a mais por push (≈1 min somados no runner) e
fricção deliberada: um caso novo que toque superfície desligável **sem** portão
aparece como falha, e um caso novo **com** portão exige atualizar a contagem
documentada. Essa fricção é a garantia de que a contagem continua verdadeira.

**Limite declarado.** Num build com a flag, o pulo não prova nada sobre a
superfície desligada — ela não é compilada, logo não é testada ali. A cobertura
dela continua sendo o build padrão e as releases. As flags também continuam sem
cobertura em arm/ppc; só x86-64 as exercita.

## ADR-027 — Lua 5.5 entra por três portas: aditivo por padrão, restrição atrás de flag

**Contexto.** A etapa 7 traz `global`/`global <const>`, `for` com variável de
controle somente leitura e `table.create`. Duas delas mexem no parser, e a
condição da etapa exige teste contra código antigo **antes** de qualquer mudança:
se houver quebra, palavra contextual ou flag, registrada com o teste que prova o
conflito. A medição está em [`../audit/7-evidence.md`](../audit/7-evidence.md),
com a referência Lua 5.5.1 construída a partir do espelho do PUC-Rio no GitHub.

**O que a medição mostrou.**

1. `global` **não** é palavra reservada na 5.5. `local global = 1`, `global = 1`,
   `t.global`, `f(global)`, `t:global()`, `for global = 1, 2` e `goto global`
   continuam válidos — na referência e no fork, hoje. O que a 5.5 acrescenta é um
   **comando** `global Nome[, Nome…] [<const>] [= expr]` e `global *`, forma que
   hoje é erro de sintaxe (`'=' expected near 'x'`). E a declaração muda o modo
   de compilação **daquele chunk**: com pelo menos uma declaração, ler um global
   não declarado vira erro de compilação (`variable 'x' not declared`), a menos
   que haja `global *`; sem nenhuma declaração, o chunk segue permissivo como em
   5.1 (`return zzz` → `nil`).
2. A variável de controle do `for` é a única quebra real: `for i = 1, 3 do i =
   i + 10 end` compila e roda hoje, e na 5.5 falha na **compilação**
   (`attempt to assign to const variable 'i'`). O arquivo de testes que fixa
   isso (`test/cases/regression/09_ident_global.lua`) inteiro não carrega na
   referência. Só a **primeira** variável é const: `for k, v in pairs(t) do v =
   0 end` continua válido na 5.5.
3. `table.create(n [, m])` é puramente aditivo (n inteiro ≥ 0, um resultado,
   tabela vazia).

**Decisão.**

* **`global` entra ligado por padrão, como palavra contextual.** Só é palavra em
  posição de comando seguida de Nome ou `*` — exatamente o critério que a 5.5
  usa. É aditivo por construção: a forma que passa a ter significado é erro de
  sintaxe hoje, e o modo estrito é opt-in por chunk (o chunk só fica estrito se
  declarar). Consequência aceita: no fork, `global` não vira "palavra
  reservada", e a matriz deve dizer isso — a coluna da 5.5 não ganha um item de
  "palavra reservada".
* **`<const>` em `global`** segue a 5.5: atribuição é erro em execução
  (`attempt to assign to const variable 'x'`), `global x <close>` é erro de
  compilação (`global variables cannot be to-be-closed`), redeclarar um global
  existente é erro (`global 'x' already defined`).
* **A variável de controle do `for` somente leitura fica atrás de flag**
  (`LUAJIT_ENABLE_LUA55COMPAT`), **desligada** por padrão. Ela restringe código
  válido hoje — o passo manual de laço é idioma real — e ADR-001 diz que
  compatibilidade é aditiva. Com a flag ligada, o parser aplica a regra da 5.5:
  atribuição à primeira variável de um `for` numérico ou genérico é erro de
  compilação; as demais variáveis continuam graváveis; sombra por `local` no
  corpo continua permitida. O teste que prova o conflito é o de
  `09_ident_global.lua` (casos "assigning to the numeric for control variable"
  e "assigning to for variables of a generic for"), que reprovam na referência
  e estarão pinados no build padrão.
* **`table.create` entra ligado por padrão** (biblioteca, aditivo), com a
  validação de argumento da 5.5 e um resultado.

**Por que não ligar a regra do `for` por padrão.** Seria a única mudança da
etapa 7 que quebra código válido, e o preço não se paga: quem escreve 5.5 puro
pode ligar a flag e ganhar o diagnóstico; quem mantém código 5.1 continua
compilando. A flag também dá o caminho de migração — o erro só aparece quando o
autor pedir.

**Por que não a palavra reservada para `global`.** Custaria compatibilidade de
graça: `local global = 1` é usado por código real (inclusive por geradores que
prefixam variáveis) e a própria 5.5 o aceita. Contextual é o que a referência
faz; seguir a referência aqui é mais barato que divergir dela.

**Adendo — implementação da parte 1 (`global`).** O parser reconhece a
declaração só em posição de comando seguida de Nome ou `*`, guarda os nomes
declarados em cada protótipo (visíveis aos protótipos aninhados compilados
depois, invisíveis ao que vem antes e ao chunk seguinte) e emite, para
`global a, b = e1, e2`, exatamente o bytecode de `a, b = e1, e2` — a declaração
não deixa rastro no bytecode, no `string.dump` ou no gravador de traços. Três
mensagens novas, com o texto da referência: `variable 'x' not declared`,
`global 'x' already defined`, `global variables cannot be to-be-closed`.

Dois desvios, medidos e registrados em [`../audit/7-evidence.md`](../audit/7-evidence.md):

1. **Sem checagem de runtime** de "global já definido": `global print = 1` é
   aceito aqui e erra na 5.5 (`DEBT-051`, com condição de encerramento).
2. **Declaração duplicada no mesmo chunk** falha em compilação (mesmo texto),
   onde a 5.5 falha em execução — falha mais cedo, nunca mais tarde.

**Consequências.** A matriz ganha três linhas novas (`global`, `for` read-only
como "atrás de flag", `table.create`) e a coluna 5.5 deixa de contar `global`
como reserva. A flag nova é documentada em `docs/build.md` §3 com o número de
casos que ela muda, e entra no job `flags` como as outras — build com a flag
roda os casos que dependem dela e o resto não muda. Nenhum bytecode muda: as
duas regras são de compilação e de checagem de nome, não de formato — se isso
deixar de ser verdade, ADR-024 exige bump de `BCDUMP_VERSION` e release.

## ADR-028 — `table.create`: checagem de argumento da 5.5 e uma mensagem nova

**Contexto.** A ADR-027 decidiu que `table.create(n [, m])` entra ligado por
padrão, por ser aditivo. Faltava decidir *como* validar os argumentos: o fork
não tem inteiro de 64 bits, e as mensagens de erro existentes não têm o texto da
referência. A medição está em [`../audit/7-evidence.md`](../audit/7-evidence.md)
§5.2 (28 casos, `test/tools/refprobe/table_create.lua`, saída idêntica).

**O que a medição mostrou.**

1. `tcreate` de `ltablib.c` faz `(lua_Unsigned)luaL_checkinteger(L, 1)` e depois
   `sizeseq <= INT_MAX` — ou seja, **duas** condições: representação inteira e
   teto `INT_MAX`, com a negativa virando valor sem sinal. Por isso `-1` é
   `out of range` e `2.5` é `number has no integer representation`.
2. O teto é `INT_MAX` e não o espaço de inteiro da 5.5: `2^31`, `2^32-1` e `1e10`
   dão `out of range` na referência, e `1e40`, `math.huge` e `0/0` dão
   `number has no integer representation`.
3. O segundo argumento aceita `nil` como ausente (`luaL_optinteger`) e é checado
   com as mesmas duas condições, nomeando `#2`.
4. O resultado é uma tabela vazia **pré-alocada** — `#` = 0 e a memória do array
   aparece em `collectgarbage("count")` — e a chamada devolve exatamente um
   valor, mesmo com argumentos extras.

**Decisão.**

* **Checagem própria, em `double`, com as duas condições da referência**
  (`table_create_checkint` em `src/lib_table.c`): representação inteira em 64
  bits, depois faixa `[0, 2^31-1]`. Como o teto da referência é `INT_MAX`, não
  há desvio de faixa: o resultado é o mesmo nos dois binários para todo valor
  medido.
* **Mensagem nova `AOUTRANGE` (`"out of range"`)** em `src/lj_errmsg.h`. A
  alternativa era reusar `NUMRNG` (`"number out of range"`), que muda o texto
  do diferencial; uma string nova custa um `enum` e o `buildvm` já a regenera.
* **String numérica é aceita**, como em todos os argumentos numéricos deste fork
  (e como na referência, que passa por `luaL_checkinteger`): `create("3")` é ok,
  `create("2.5")` é erro de representação.
* **Registro `libdef` pelo caminho comum** (`LJLIB_CF` + `buildvm_lib.c`), como
  `table.sort`, e não pelo `lj_lib_prereg` de `table.new` — não há upvalue nem
  pré-registro a fazer.

**Desvio declarado (não desta parte).** Com a chamada por dentro de uma função
Lua, o nome da função na mensagem sai como `'?'` no fork e como `'create'` na
5.5. Medido no commit base `b82d612` com `math.floor` e `table.insert`: o
comportamento é anterior à etapa 7 e vale para toda função de biblioteca
(DEBT-052). Chamada direta, o texto é idêntico ao da referência.

**Consequências.** Uma mensagem de erro nova (sem mudança de bytecode, de dump ou
de ABI). A linha `LUA55-TABLE-CREATE` da matriz passa a OK com sonda de contrato,
não só de presença. A suíte ganha `test/cases/55_table_create.lua` (9 casos, 18
execuções) e o probe do diferencial passa a ter 28 casos.

## ADR-029 — A flag do `for` 5.5: `LUAJIT_ENABLE_LUA55COMPAT`, desligada

**Contexto.** A ADR-027 decidiu o *princípio*: a única mudança da etapa 7 que
restringe código válido hoje é a variável de controle do `for` ser somente
leitura na 5.5, e ela entra atrás de uma flag, desligada por padrão. Faltava
implementar e decidir a forma.

**O que a medição mostrou** (detalhe em
[`../audit/7-evidence.md`](../audit/7-evidence.md) §5.3).

1. A regra é **só a primeira variável**: no `for` numérico, `i`; no genérico,
   `k`. `for k, v in pairs(t) do v = 0 end` continua válido, e um `local` de
   mesmo nome no corpo continua sombreando.
2. O texto é o da referência, `attempt to assign to const variable 'i'`, e vale
   também para atribuição a partir de função aninhada (upvalue).
3. Nove sondas (numérico, genérico, terceira variável, sombreamento, upvalue,
   `i, x = …`) dão **saída idêntica** nos dois binários com a flag ligada.
4. **Nenhum bytecode muda**: o dump de um laço com `-bl` é idêntico entre a
   build padrão e a build com a flag (comparado nesta etapa), porque a regra é
   uma marcação `VSTACK_RO` no `VarInfo` em tempo de compilação.
5. O arquivo de conflito `test/cases/regression/10_for_assign.lua` roda **nos
   dois runtimes**: no fork padrão (8 execuções, 0 pulos), no fork com a flag
   (6 passam, 2 pulos — o mesmo teste nos dois modos de JIT) e na 5.5.1 (6
   passam, os mesmos 2 pulos). É o teste que prova o conflito pedido na etapa.

**Decisão.**

* **`LUAJIT_ENABLE_LUA55COMPAT` → `LJ_55COMPAT`** em `src/lj_arch.h`, **desligada
  por padrão**, com o mesmo formato das outras (`make XCFLAGS=-D…`). O cabeçalho
  diz explicitamente que é a única flag do fork que *restringe* código válido.
* **Implementação no parser**: a variável visível do `for` numérico e a primeira
  do genérico recebem `VSTACK_RO` em `var_new`, antes do corpo ser compilado; o
  erro sai do `var_assign` que já existia (mesmo caminho do `<const>`), com o
  texto da referência. Nada de opcode novo, nada de mudança no dump.
* **Os testes de atribuição saíram de `regression/09_ident_global.lua`** para um
  arquivo próprio, porque na build com a flag o arquivo 09 não carregaria — o
  código que atribui à variável de controle não compila. Os trechos ficam em
  strings compiladas em tempo de execução, então o arquivo carrega nas três
  builds e o teste é marcado como pulado, com a flag no motivo.
* **A contagem de pulos é pinada no CI** (`flags`, item
  `LUAJIT_ENABLE_LUA55COMPAT`, `skipped: 2`): só o caso que atribui à variável
  de controle é pulado, nas duas passagens de JIT. Um teste novo que dependa da
  regra (ou que a viole) quebra o job até a contagem ser atualizada — a fricção
  é o que mantém o número verdadeiro (ADR-026).
* **A linha da matriz** `LUA54-FOR-READONLY` passa a PARTIAL com o nome da flag
  no título: a superfície existe, mas não na build padrão. Com a flag ligada a
  sonda devolve OK (medido).

**Por que a flag não muda bytecode.** A marcação é de compilação: o registro do
`for` continua sendo `FORI/FORL` com a cópia visível em `FORL_EXT`, e o
`string.dump` de uma função com laço é idêntico nas duas builds (comparado com
`-bl`, saída sem endereços). Quem carrega um dump feito com a flag carrega em
qualquer build — só o *código que deixou de compilar* é que não existe.

**Consequências.** A build padrão fica exatamente como estava (504 execuções,
zero pulos); a build com a flag tem 502 passando e os 2 pulos declarados. As
notas da release declaram a flag, o padrão desligado e a ausência de mudança de
bytecode. A regra do `for` deixa de ser promessa de plano e vira item de matriz
com teste nos dois runtimes.

## ADR-030 — Época `1:` nos pacotes Debian, a partir da 0.0.9

**Contexto.** A etapa 8 adotou um esquema de nomes em três blocos e, com ele, um
segundo esquema de versão Debian (`2.1+compat55-X.Y.Z-1`) ao lado do antigo
(`2.1.compatN-1`). A medição com `dpkg --compare-versions` mostrou um buraco de
ordenação: `.` (0x2e) ordena acima de `+` (0x2b), então `2.1.compat7-1` é
**maior** que `2.1+compat55-0.0.8-1` e instalar o pacote novo sobre um antigo é
um *downgrade* para o dpkg — `--force-downgrade`, ou remover o antigo antes. O
desvio estava declarado nas notas, não corrigido.

**Decisão.**

* **Época `1:` no esquema corrente, a partir da `0.0.9`**:
  `Version: 1:2.1+compat55-0.0.9-1`. Uma época ordena acima de **qualquer**
  versão sem época, então o esquema corrente fica acima do antigo de uma vez e
  para sempre, sem `--force-downgrade`.
* **Não é retroativa.** `tools/packaging/make-deb.sh` aplica a época a partir de
  um piso (`epoch_floor=0.0.9`), então `0.0.1`–`0.0.8` continuam produzindo as
  strings que foram publicadas e uma tag antiga reconstruída gera exatamente o
  pacote que ela gerou. Artefato publicado não é renomeado nem re-empacotado.
* **A época é do pacote, não do nome.** O campo `Version:` leva `1:`; o anexo
  continua `luajit_2.1+compat55-X.Y.Z-1_amd64.deb`. Motivo medido: o GitHub
  renomeia anexos com caracteres fora de `[A-Za-z0-9._+-]` (troca por `.`), então
  `luajit_1:2.1+…` seria guardado como `luajit_1.2.1+…` e o `SHA256SUMS.txt`,
  escrito a partir do nome local, falharia `sha256sum -c` no download — a falha
  que outros projetos relatam com `~` em pacotes Debian. `make-deb.sh` passou a
  **recusar** nome de anexo fora do conjunto seguro.
* **A prova é executável**: `tools/packaging/check-deb-versions.sh` verifica
  `2.1.compat7-1 < 1:2.1+compat55-0.0.9-1`, a sequência dentro da época, o piso
  (`2.1+compat55-0.0.8-1 < 1:2.1+compat55-0.0.8-1`) e mantém, como registro
  histórico, a comparação que motivou a decisão (`2.1.compat7-1 >
  2.1+compat55-0.0.8-1`).

**Consequências.** Título, tag e nomes de tarball não mudam. As notas da **próxima
release** têm de declarar a troca de esquema e o motivo (item aberto em
[`05-pending.md`](05-pending.md)). Um usuário que tenha o pacote antigo instalado
passa a atualizar sem `--force-downgrade`; um usuário no `0.0.8` (sem época) não
tem como ser "atualizado" a partir dele — qualquer versão com época é maior, o
que é o comportamento desejado.

## ADR-031 — Branches em três blocos: base, área de trabalho e referência pública

**Contexto.** O trabalho acontece numa branch criada pela plataforma
(`arena/021ad84a-luajit`), que não é um nome que outra pessoa adivinhe; a branch
`v2.1` é a base herdada do LuaJIT e precisa continuar sendo exatamente o que é
para que qualquer comparação com o upstream valha. Faltava um nome **público**
para o projeto, no mesmo padrão de três blocos das releases e dos nomes de
arquivo (base do LuaJIT, alvo de compatibilidade, versão).

**Decisão.**

* **`v2.1` — base do LuaJIT, intocada.** Sem commit, sem merge, sem reescrita.
  Ela é o termo de comparação: `git log v2.1..v2.1-compat55` é a lista do que o
  fork acrescentou, e `git ls-remote` tem de mostrar `refs/heads/v2.1` no commit
  original (`b82d612`) para sempre.
* **`arena/021ad84a-luajit` — área de trabalho da sessão.** É o nome a que a
  plataforma amarra a escrita; continua sendo onde os commits nascem.
* **`v2.1-compat55` — referência pública do projeto.** Mesmo commit da área de
  trabalho, atualizada a cada etapa ou correção **publicada**. É a branch que o
  dono deve tornar padrão no GitHub para que o `README.md` novo apareça na página
  inicial.
* **Bases e alvos futuros seguem o padrão**: uma base de LuaJIT 2.2 com alvo 5.5
  seria `v2.2-compat55`; um alvo 5.6 sobre a mesma base seria `v2.1-compat56`.

**Consequências.** A troca da branch padrão é ação do dono nas configurações do
GitHub, fora do escopo do agente — fica declarada como pendência até acontecer.
O `README` da raiz é mostrado antes do `README.md` só enquanto a branch padrão for
outra; na `v2.1-compat55` o `README.md` é a página inicial. A verificação de que
as três branches estão onde devem estar é uma linha de `git ls-remote`, repetida
no relatório de cada etapa.

---

## ADR-032 — `//` fica com o caminho polimórfico no interpretador (DEBT-004)

**Contexto.** Na 5.3, `BC_IDIV` é simétrico a `BC_DIV`: o caminho rápido em
máquina trata dois números e só cai para `lj_meta_arith` quando algum operando
não é número. No fork, `//` nasceu na etapa 4 já chamando o caminho C em todos os
casos, e o cabeçalho do `ins_idiv` registra a razão: duplicar a lógica de
metamétodo (incluindo divisão por zero, sinais e piso) em sete `vm_*.dasc` não se
pagava, porque o laço quente é compilado e ali o `//` já vira
`IR_DIV` + `FPMATH FLOOR`.

A condição de encerramento do item pedia um número antes/depois de uma carga de
`make bench` com `//`. Essa medição **não existe e não pode existir**: o operador
nasceu no fork, então não há build "antes" com que comparar, e o `make bench` não
tem carga com `//` (a lacuna é DEBT-038).

**Decisão.** Manter o desvio. O custo é de **desempenho apenas**, e só no código
interpretado: JIT desligado, função que o trace compiler recusa e builds com
`LUAJIT_DISABLE_JIT`. O resultado é o mesmo do caminho rápido — a suíte roda
inteira com o JIT ligado e desligado, e `53_idiv.lua` e `53_cdata_idiv.lua`
exercitam os dois modos.

**Consequências.**
* Nada muda de comportamento; `make bench` continua sem carga de `//`, e quem
  medir desempenho interpretado deve saber que esse `//` é uma chamada C.
* **Reabrir quando** aparecer carga real interpretada em que `//` domine o tempo,
  ou quando um `make bench` tiver a carga e mostrar regressão relevante contra
  `/` + `floor`. Aí o caminho do ADR é por backend, com contraprova de divisão
  por zero e de sinais nos sete arquivos.
* O pino do comportamento atual é a suíte em dois modos (`53_idiv.lua`,
  `53_cdata_idiv.lua`); não há teste separado porque não há nada a pinar além do
  resultado, e ele já está pinado.

---

## ADR-033 — O teto do vetor de `<close>` responde `out of memory` (DEBT-015)

**Contexto.** O vetor de *to-be-closed* de um estado cresce dobrando até
`LJ_MAX_TBC` (4 194 304 entradas) e nunca encolhe (`src/lj_state.c:222`,
`:249-268`). No teto, o erro é o genérico `lj_err_mem` — "not enough memory" —, e
não uma mensagem específica de "too many to-be-closed variables". O catálogo
oferecia duas saídas: mensagem própria, ou aceitar `lj_err_mem` por ADR.

**Decisão.** Aceitar `lj_err_mem`. O teto é **inalcançável pelo parser**: cada
escopo pode declarar no máximo 250 slots (`LJ_MAX_SLOTS`) e o aninhamento
sintático para em 200 níveis (`LJ_MAX_XLEVEL`), então um chunk gerado à mão
chegaria a dezenas de milhares de entradas pendentes, três ordens de grandeza
abaixo do teto. Chegar lá exige C API a partir de um embedder que empilhe
`<close>` sem fechar — e nesse caso "not enough memory" é a resposta correta,
porque é literalmente o que aconteceu: o vetor de 4 Mi de offsets não pôde
crescer.

**Consequências.**
* Nenhuma mensagem nova, nenhuma superfície nova, nenhum teste — **não é
  pinável**: nenhum chunk Lua alcança o teto, e um teste que o forçasse pela C
  API mediria o alocador, não o fork.
* O vetor continua sem encolher: é o padrão da árvore para vetores de estado
  (crescer dobrando, liberar no fim do estado), e o pico é limitado pelo uso real,
  não pelo teto.
* **Reabrir quando** um embedder relatar o `out of memory` em produção; aí a
  mensagem dedicada passa a ter destinatário, e o teste passa a ser possível com
  o cenário dele.

---

## ADR-034 — `_ENV` léxico está fora de escopo; `load` com ambiente é o caminho (DEBT-032)

**Contexto.** `_ENV` é a mudança de ambiente da 5.2: todo acesso a global passa a
ser `_ENV.nome`, resolvido lexicalmente. No fork (parser 5.1, bytecode 5.1) não
existe nada disso: `local _ENV = {...}` é uma variável local comum, e as leituras
e escritas de global continuam indo para o ambiente da função. O efeito é o pior
tipo — **falha em silêncio**: um sandbox escrito no estilo 5.2 compila, roda e
vaza globais. Ao mesmo tempo, `load(chunk, nome, modo, env)` **funciona** no fork
e é o que a maioria do código 5.2+ usa na prática.

Implementar `_ENV` exige reescrever `singlevar` no parser, mudar o significado de
todo acesso a global, mexer no bytecode e no gravador de traço — custo e risco
altos, contra um item de criticidade alta mas de uso bem menor que o
`load(..., env)`.

**Decisão.** `_ENV` fica **fora de escopo**, por decisão registrada. O caminho
suportado para injetar ambiente é `load` com o quarto argumento (e
`setfenv`/`getfenv`, que o fork mantém por ser 5.1).

**Consequências.**
* O comportamento atual fica pinado por dois testes novos em
  `test/cases/regression/12_deviations.lua`: `local _ENV = {marker = 1}` não
  isola nada (a escrita vaza para os globais, medido) e `load` com ambiente
  funciona, inclusive herdando os globais por `__index`.
* A nota de segurança continua em [`../interfaces.md`](../interfaces.md) §6 e na
  matriz `LUA52-ENV` como ABSENT: quem escreve sandbox precisa ler isso.
* **Reabrir quando** houver demanda real de código 5.2+ que não possa usar
  `load(..., env)` — e aí a implementação vem com o teste de vazamento invertido,
  matriz `LUA52-ENV` em OK e uma contraprova de que o JIT continua gravando os
  acessos a global.

---

## ADR-035 — O que a matriz chama de ABSENT é escopo declarado, não débito oculto (DEBT-035)

**Contexto.** DEBT-035 nasceu como um item de "escopo": o plano das etapas 7 e 8
apontava 29 verificações ABSENT (13 de C API, 2 de linguagem 5.5, 1 de 5.4 e o
resto distribuído), e a pergunta era se aquilo era dívida escondida. Não era:
cada linha ABSENT tem uma etapa dona, ou um ADR de desvio, ou um item de catálogo
com condição de encerramento escrita.

**Decisão.** Encerrar o item **como escopo**, em vez de destrinchá-lo em itens
verificáveis. A fonte da verdade é [`../compat/02-plan.md`](../compat/02-plan.md)
(o plano das etapas) mais [`../compat/matrix.md`](../compat/matrix.md) (o estado
de cada verificação) mais o próprio catálogo (o que é dívida). As três são
mantidas em acordo por ferramenta: `make inventory` gera a matriz, `make
docscheck` reconcilia o `README.md` com ela e `make debtcheck` conta o catálogo.

**Consequências.**
* Não existe lista paralela de ABSENT: quem quiser saber o que falta roda
  `make inventory` e lê a coluna de estado.
* O plano pode mudar de ordem sem criar item novo; o que não pode é uma linha
  ABSENT existir sem etapa dona ou ADR — e `LUA53-IDIV-CDATA` (etapa 10),
  `LUA52-UNPACK-INDEX` e as demais fechadas nesta etapa mostram o mecanismo
  funcionando.
* **Reabrir quando** uma linha ABSENT ficar sem etapa dona e sem ADR por mais de
  uma etapa — aí vira item de catálogo, com condição de encerramento própria.

---

## ADR-036 — A mensagem de argumento com `'?'` é o texto herdado do upstream (DEBT-052)

**Contexto.** Quando uma função rápida da biblioteca reclama de argumento e o
chamador é uma função Lua por baixo de um `pcall`, o nome da função sai como
`'?'`:

```
> pcall(function() return math.floor("x") end)
false   bad argument #1 to '?' (number expected, got string)
```

A 5.3.6 e a 5.4.8 respondem `to 'floor'`. O mesmo texto `'?'` sai do build do
**commit base `b82d612`** (medido em `/tmp/upstream` na etapa 9): não é regressão
do fork, é o resolvedor de nome de `lj_debug.c` (`lj_debug_slotname`) não achando
o slot do chamador quando a moldura de função rápida está entre o erro e a função
Lua. Fora do `pcall` — erro que escapa para o topo — o nome **é** resolvido
(`luajit -e 'math.floor("x")'` → `to 'floor'`), então o texto é o da referência no
caminho direto.

Consertar significa divergir do upstream no texto de erro e mexer na moldura de
função rápida, que é caminho comum de erro em toda a biblioteca.

**Decisão.** Manter o texto do upstream, declarado. Nenhuma mudança em
`lj_debug.c` nesta etapa.

**Consequências.**
* Dois testes novos em `test/cases/regression/12_deviations.lua` pinam o
  comportamento: `'?'` sob `pcall` com chamador Lua (nas duas formas, com e sem
  função anônima no meio) e a mesma forma de mensagem para outra função
  (`table.insert(nil, 1)` → `to '?'` e `table expected`), de modo que a mudança
  acidental vira teste vermelho. A metade que nomeia a função não é observável de
  dentro da suíte, porque o `pcall` é justamente o que faz o chamador ser uma
  moldura Lua; fica medida e registrada aqui e no item do catálogo.
* Ferramenta que case `to 'nome'` numa mensagem capturada por `pcall` continua
  precisando normalizar o nome — a mesma normalização que
  `test/tools/refprobe/table_create.lua` já documenta.
* **Reabrir quando** aparecer ferramenta real que dependa do nome, ou junto de
  DEBT-027 (cobertura de C em `lj_debug.c`): aí o conserto vem com o diferencial
  contra a 5.5.1 e com o teste acima invertido.

---

## ADR-037 — Proveniência de build do GitHub no lugar de assinatura própria (DEBT-042)

**Contexto.** Até a 0.0.8, os artefatos saíam sem assinatura nenhuma: o
`SHA256SUMS.txt` era gerado no mesmo run, então protegia contra corrupção de
download e **não** contra troca, e o upload usava `--clobber`, o que permitia
sobrescrever um anexo já publicado. Assinar com chave do projeto exigiria uma
chave que o repositório não tem e não deve ter (uma chave privada num repositório
público, ou num segredo de CI de um projeto sem pessoa jurídica por trás, é pior
do que não assinar), e o ambiente de publicação não tem `gpg` nem chaveiro.

**Decisão.** A identidade de build passa a ser a **atestação de proveniência do
GitHub** (`actions/attest-build-provenance`, Sigstore/OIDC): cada tarball e o
`.deb` recebem uma atestação emitida pelo token OIDC do workflow `release.yml`
deste repositório, ligando o digest do arquivo ao commit da tag. O upload deixa
de usar `--clobber`: o nome de um anexo publicado é contrato, e o run falha se
tentar republicar um nome que já existe.

**O que a atestação cobre:**

* o **conteúdo** (o digest SHA-256 do arquivo baixado tem de bater);
* a **origem de build** (workflow, repositório, commit e run, dentro do
  *predicate*);
* o **processo** que a release declara: a tag é construída, a suíte roda e a
  matriz é conferida antes de empacotar.

**O que ela não cobre — declarado, porque a diferença importa:**

* **não é assinatura de pacote**: nem `apt` nem `dpkg` verificam atestação, e um
  repositório `apt` deste projeto precisaria de `Release.gpg`;
* **não atesta qualidade**: prova origem, não revisão, ausência de defeito nem
  boa-fé de quem tem escrita no repositório;
* **não sobrevive a conta comprometida**: quem publicar um commit novo emite uma
  atestação válida para ele — o que protege é a rastreabilidade do commit, não a
  assinatura;
* **não substitui o `SHA256SUMS.txt`** na corrupção de download, e o
  `SHA256SUMS.txt` não substitui a atestação na troca de arquivo;
* **não verifica offline** sem o bundle baixado e a raiz de confiança do Sigstore
  em cache (`gh attestation verify --bundle`).

**Consequências.**

* A verificação do usuário é `gh attestation verify <anexo> --repo
  mikhail-miguel/LuaJIT`, e o passo *Attest the provenance of the artifacts* faz
  parte do workflow a partir da 0.0.9 (`docs/releases/README.md`, seção
  "Proveniência").
* O workflow continua sem chave e sem segredo novo; as permissões que ele usa
  (`id-token: write`, `attestations: write`) são de escopo do job.
* Republicar um nome publicado passa a **falhar** de propósito; a saída é subir a
  versão do projeto.
* **Reabrir quando** existir distribuição por repositório `apt` (aí entra
  assinatura de repositório, que é outro mecanismo), ou quando o projeto tiver
  uma identidade que justifique chave própria.

---

## ADR-038 — O uservalor da 5.2 é um `TValue` próprio no userdata (DEBT-029)

**Contexto.** No LuaJIT, o userdata tem **um** campo GC (`env`), que é o ambiente
da 5.1 e que `lua_setfenv`/`lua_getfenv` e o GC já conhecem. A biblioteca 5.2
mapeou `debug.getuservalue/setuservalue` nesse mesmo campo, então o uservalor:

* só aceitava **tabela** (`debug.setuservalue(u, 42)` → `table expected`);
* **não** aceitava `nil`, embora `nil` seja um valor como outro qualquer;
* lia como `_G` num userdata recém-criado, porque o `env` nasce apontando para os
  globais — a referência (5.2/5.3) lê `nil`;
* e não tinha como guardar número, texto, booleano, função, thread nem outro
  userdata.

A matriz marcava `LUA52-USERVALUE-ANY` como PARTIAL. A alternativa registrada no
catálogo era "slot novo em `GCudata` — custo médio, risco médio"; a saída barata
(ao lado do `env`, uma tabela-embrulho por valor não-tabela) foi descartada
porque deixaria `getfenv` devolvendo um embrulho e manteria as duas ideias
coladas.

**Decisão.** O uservalor passa a ser um slot de valor completo no próprio
userdata, **separado** do ambiente:

```c
typedef struct GCudata {
  ...
  GCRef metatable;
  TValue uv;          /* 5.2 user value: any Lua value, nil until set. */
  uint32_t align1;    /* To force 8 byte alignment of the payload. */
} GCudata;
```

* `debug.setuservalue(u, v)` aceita **qualquer** valor, grava em `uv` e devolve o
  userdata (5.2/5.3); argumento faltando é `value expected`.
* `debug.getuservalue(u)` devolve `uv` — `nil` num userdata que nunca teve
  uservalor; `nil` também quando o argumento não é userdata.
* `uv` **não** é o ambiente: `debug.getfenv/setfenv` continuam falando só com
  `env`. Lua 5.2 não tem ambiente para userdata, e separar os dois é o que
  permite guardar qualquer valor sem inventar um segundo significado para o
  mesmo campo.
* O slot é rastreado pelo coletor (`gc_marktv`) e escrito com a barreira de
  escrita (`lj_gc_barrier`), porque o userdata nunca fica cinza.

**Custo medido** (medido com `sizeof`, não estimado):

| modo | antes | depois | `offsetof(uv)` | payload alinhado a 8 |
|------|-------|--------|----------------|----------------------|
| GC64 (`GCRef` de 8 bytes) | 48 | **56** | 40 | sim |
| ponteiro de 4 bytes | 24 | **40** | 24 | sim |

O crescimento é maior no modo de ponteiro de 4 bytes porque o `TValue` pede
alinhamento de 8 e cai depois do `metatable`, que não pode mudar de offset (ele é
compartilhado com `GCtab`, assim como `env` com `GCfunc`): sobram 4 bytes de
enchimento. O `align1` continua ali, e um `LJ_STATIC_ASSERT(sizeof(GCudata) % 8
== 0)` em `lj_obj.h` passa a **provar** o alinhamento do payload em toda
arquitetura em vez de deixá-lo implícito num campo. Nenhum leitor de `GCudata`
fora de `lj_obj.h` depende de tamanho ou de offset; nenhuma mudança de bytecode,
de moldura, de VM ou de GC além do `case` de marcação.

**ABI.** `GCudata` é objeto interno: nada na API C expõe o tipo nem o tamanho, e
`lua_newuserdata` continua devolvendo o payload do mesmo jeito. Módulos que usam
só a API C não observam a mudança. O que muda para quem usava a API 5.1 é
deliberado: `debug.setuservalue` não escreve mais no ambiente.

**Evidência.** `test/tools/refprobe/uservalue.lua` roda no Lua 5.3.6 e no fork e
as saídas são **idênticas, linha por linha** (18 casos: valores de todos os
tipos, identidade de objetos, um valor por userdata, `nil`, erros de argumento).
Na suíte, `cases/52_base.lua` cobre o round-trip de cada tipo, a identidade de
objetos, a separação entre uservalor e ambiente e duas propriedades de coletor:
o valor sobrevive a um ciclo completo (inclusive por barreira de escrita) e é
liberado quando o userdata morre.

**Consequências.**

* `LUA52-USERVALUE-ANY` passa a **OK** na matriz.
* O `BEHAVIOUR-PIN(5.2)` que fixava a recusa de `nil` em `cases/52_base.lua` foi
  removido: era o desvio, não a regra.
* Um ADR futuro terá de mexer neste slot se a API C da 5.2
  (`lua_getuservalue`/`lua_setuservalue`) entrar: ela deve ler e escrever `uv`,
  não o ambiente.
* **Reabrir quando** aparecer a necessidade de **N** uservalores por userdata
  (5.4 `lua_newuserdatauv`): aí o slot vira vetor com contagem, e a decisão de
  layout precisa ser refeita com esse consumidor em vista.

---

## ADR-039 — `istailcall` fica como desvio declarado: a moldura não tem bit livre (DEBT-031)

**Contexto.** A matriz marca `LUA54-ISTAILCALL` como ABSENT porque
`debug.getinfo(level, "t")` responde `bad argument #2 to 'getinfo' (invalid
option)`. A referência (5.3 e 5.4) responde `istailcall` para **qualquer**
moldura, dizendo se a função daquela moldura foi chamada por *tail call* — ou
seja, se a moldura de quem chamou foi substituída.

**Medição.** O que seria preciso para responder isso de verdade:

* **Não há bit livre na moldura.** O slot de moldura (`lj_frame.h`) gasta os bits
  baixos no tipo (`FRAME_TYPE`, 2 bits: `PC 00` = moldura Lua) e o resto no
  **próprio PC** (`BCIns`, 4 bytes de alinhamento); o bit 2 já é o PC, e é por
  isso que existe `FRAME_LUAP` ("PC com bit 2 ligado"), tratado igual a
  `FRAME_LUA` pelo desenrolador. Em modo não-`FR2` (32 bits) o outro slot é o
  ponteiro do objeto de função **sem tag**. Não existe byte sobrando.
* **Então a marca exige formato novo**: ou um código de tipo de moldura a mais
  (os 8 estão todos em uso: Lua, C, cont, varg, luap, cp, pcall, pcallh), ou um
  slot extra por moldura — que muda toda a aritmética de `frame_prevl`,
  `frame_sized` e `setframe_*`.
* **Raio de alcance medido:** 7 back-ends com **10 a 13** pontos de
  `BC_CALLT`/`ins_callt` cada (`vm_x86`, `vm_x64`, `vm_arm`, `vm_arm64`,
  `vm_mips`, `vm_mips64`, `vm_ppc`), **9** arquivos C lendo o layout da moldura
  (`lj_api.c`, `lj_ccallback.c`, `lj_debug.c`, `lj_err.c`, `lj_ffrecord.c`,
  `lj_meta.c`, `lj_snap.c`, `lj_state.c`, `lj_frame.h`), mais o contrato de
  `lj_snap` (a moldura entra no snapshot lateral) e a varredura de pilha do GC.
  Para comparar: o último opcode novo do fork, `BC_TBC` (etapa 6), custou 29
  arquivos e `+1051 −45`.
* **O upstream nunca implementou** — o campo não existe em `b82d612` nem em
  nenhum commit desta história (`git log -S istailcall -- src/` = 0). Um
  desvio de 15 anos num campo que só serve a ferramenta de depuração é dado, não
  acidente.
* **Resposta parcial não serve.** Devolver `false` sempre, ou responder só no
  caso de *tail call* vindo de função C (`lj_meta_tailcall`, que já cria uma
  moldura de continuação com `LJ_CONT_TAILCALL`), seria **silenciosamente
  errado**: uma ferramenta não teria como distinguir "não foi tail call" de
  "não sei". A recusa da opção, ao contrário, é um "não suportado" que nenhum
  consumidor pode confundir com um resultado.

**Decisão.** Manter o desvio, **pinado por teste** e com a linha da matriz em
ABSENT, referenciando este ADR. A opção continua sendo recusada com o erro
padrão de argumento, em todos os níveis e também dentro de tail call — o teste
em `cases/regression/12_deviations.lua` fixa isso, e é escrito nos termos da
referência para que a implementação futura tenha de mudar o teste junto.

**O que isso custa a quem precisa da informação.** `jit.util.funcinfo` também
não a tem, e não há substituto completo; o que existe é o evento `"tail return"`
do *hook* de depuração (`debug.sethook`), que avisa quando um *tail call*
acontece — dá para reconstruir o fato em ferramentas, sem mudar a moldura do
VM.

**Reabrir quando** a moldura mudar por outro motivo — em particular **junto do
DEBT-051**, que já está agrupado com a próxima mudança de bytecode: se essa
mudança tocar o formato de moldura, `istailcall` entra na mesma etapa, com teste
diferencial contra a referência e prova multi-arquitetura.

---

## ADR-044 — Publicar é seguir uma página, não lembrar de um histórico (DEBT-046)

**Contexto.** O procedimento de publicação foi nascendo por correção: a etapa 6
descobriu que a release precisava existir antes do upload, a 6b que
`gh release create --target` movia a tag, a 0.0.9 que a época Debian tinha de
entrar no `control` e não no nome do arquivo, a 0.0.11 que o workflow podia criar
a release. Cada uma dessas lições ficou escrita — em ADR, em `docs/releases/
README.md`, em comentário de workflow — mas o **procedimento executável** estava
espalhado por três documentos e pela memória de quem publicou. A tabela de estado
ainda registra "publicado e verificado à mão" para as primeiras releases.

**Decisão.** `docs/operations.md` §4 é o procedimento inteiro, numerado, com o
comando e o **resultado esperado** em cada passo (quatorze antes e depois do
run, mais três de registro). Quem o segue não consulta ADR, run antigo nem
histórico de commit; os documentos de decisão continuam existindo como *porquê*,
não como passo. Três regras de forma:

* **um passo, um comando observável**, com o resultado que autoriza o próximo —
  "se não bater, pare ali";
* **o que o workflow faz por dentro** fica no fim da seção, como conferência;
* **a recuperação de um run vermelho** é um passo do procedimento
  (`gh workflow run release.yml -f tag=…`), não uma nota de rodapé.

O script `tools/packaging/release.sh` (alternativa (a) do item) fica de fora: ele
teria de reimplementar as conferências que hoje são comandos do `gh`, e a
diferença entre "o doc diz" e "o script faz" é exatamente o tipo de divergência
que este item existe para eliminar. Um script volta a fazer sentido quando o
número de passos manuais crescer, não antes.

**Consequências.** O procedimento cita o que existe hoje (`--verify-tag`, o passo
que confere o commit da tag, o artifact de log) e envelhece junto com eles; um
passo novo na publicação entra na mesma lista, no lugar em que acontece. A
conferência de que a página basta é a release seguinte feita só com ela.

**Prova.** A `v2.1-compat55-0.0.13` foi publicada seguindo apenas a §4, passo a
passo, a partir de uma árvore limpa, sem consultar ADR nem run anterior; os
resultados de cada passo (tag no commit antes e depois, run verde, título de
três blocos, quatro anexos, `Version: 1:2.1+compat55-0.0.13-1`) estão no
`docs/releases/README.md` §"Estado da publicação". **Reabrir** se publicar voltar
a exigir um passo que não esteja na lista — a resposta então é acrescentar o
passo, não escrever a lição num ADR.

## ADR-051 — Triagem de issue de terceiro: a sonda é nossa, a issue é deles

**Contexto.** O upstream `LuaJIT/LuaJIT` tinha **64 issues abertas** (77 itens
abertos contando PRs) quando esta frente foi aberta, com oito relatos de defeito
concentrados em dezembro de 2026 — sintoma de que o `v2.1` está recebendo
correções que esta árvore herdou sem saber. A pergunta prática não é "o que o
upstream diz", é "o que **esta** árvore faz": metade dos relatos pode não se
reproduzir aqui, e a outra metade pode se reproduzir por um caminho diferente do
que o relator imaginou. Triagem feita de leitura vira opinião; triagem feita de
execução vira registro.

**Decisão.** Cinco regras, todas aplicadas na etapa 23:

1. **Caso extraído, sonda versionada.** Cada relato vira um arquivo em
   `test/tools/upstream/` que imprime uma linha `verdict: PASS|FAIL|SKIP` e só
   falha quando reprova. `make upstream` roda todos e está dentro do
   `make compat`, então o que passa vira contrato e o que reprova aparece no
   gate da arquitetura de desenvolvimento.
2. **Arquitetura se prova na arquitetura.** As sondas que dependem de alvo
   (arm64, arm 32, ppc) pulam sozinhas nas outras, e os jobs `arm64-native` e
   `qemu` do `multiarch.yml` rodam o mesmo alvo **fora do gate**, publicando o
   veredito no resumo do run e numa anotação por issue. Defeito herdado não
   pinta CI de vermelho — o mesmo tratamento que o `ppc` já recebe (DEBT-037) —,
   mas também não fica invisível, e o dia em que a sonda fica verde é o dia de
   promovê-la a gate.
3. **Três caixas, e a caixa diz o que fica.** Reproduzível entra no catálogo com
   prioridade, sonda e correção com contraprova; não reproduzível fica como
   cobertura verificada (a sonda continua rodando); sem caso extraível é
   declarado com o que falta para virar prova, e não com uma promessa.
4. **Correção de terceiro não entra sem origem registrada.** Nenhum patch de
   issue ou de PR foi aplicado como veio: o relato é a origem do **caso**, a
   correção é escrita nesta árvore e, onde ela difere da sugestão do relator, a
   diferença está declarada. O LuaJIT é MIT (`COPYRIGHT` na raiz), e cada
   arquivo de sonda diz no cabeçalho de onde o programa veio.
5. **Issue alheia não se fecha.** Nada de comentar ou encerrar issue do upstream
   em nosso nome: o que esta árvore faz com um relato é medi-lo aqui e registrar
   o resultado. A conversa lá é dos autores.

**Consequências.** O catálogo ganha uma entrada por issue **reproduzida** (aberta
ou fechada), o que faz `make debtcheck` contar a triagem junto com o resto da
dívida; a triagem é datada e reversível (basta reprovar a sonda). Ela também
**não reordena a fila**: o item 12 (RISC-V → s390x → toolchain do LoongArch)
continua sendo o próximo passo decidido, e esta frente entra em paralelo, sem
consumir a fila. **Reabrir** se o dono decidir que issue de arquitetura sem
runner próprio deve virar gate mesmo sem correção (aí a decisão é sobre aceitar
CI vermelho por defeito herdado, não sobre triagem).

## ADR-052 — As quatro correções do primeiro lote: `^`, punning inteiro, fusão de XLOAD e máscara do deslocamento

**Contexto.** Das oito issues de dezembro de 2026, cinco se reproduziram nesta
árvore — três no x86-64 (#1551, #1563, #1567) e duas nas arquiteturas citadas
(#1560 no arm 32 e no ppc, medido no CI; e o par arm64 #1562/#1564/#1565, que
ficou em aberto). As quatro correções abaixo são nossas, escritas nesta árvore;
o relato é citado como origem do caso de teste, e a diferença em relação ao que
o relator sugeriu está dita em cada item.

**Decisão 1 — `x ^ 2` deixa de ser `x * x` (#1551).** `simplify_numpow_k()`
trocava `x ^ 2` por `IR_MUL`; `pow(x, 2)` e `x * x` diferem em um ulp para alguns
`x`, e o interpretador sempre chamou `pow()`. A dobra sai inteira. `x ^ 0` e
`x ^ 1` ficam: são exatas em todo `x`, inclusive `NaN` e `inf`. Custo: `x ^ 2`
em traço vira chamada a `pow()`. É a mesma escolha da ADR-025/etapa 13 para
`floor`/`ceil`: o contrato é "o JIT não muda o resultado".

**Decisão 2 — dois acessos inteiros de larguras diferentes podem ser o mesmo
byte (#1563).** `aa_xref()` só deixava aliasar pares de sinalidade oposta, então
`int` e `u8` eram disjuntos e a carga de `u.word` era encaminhada de uma escrita
anterior, ignorando uma escrita em `u.bytes[o]`. Agora, quando **ambos** os
acessos são inteiros, o descarte só acontece se `aa_cnew()` provar que as
alocações diferem; o resto força recarga. **Fora do escopo, declarado:** o par
fp/inteiro na mesma união continua disjunto quando as bases não são a mesma
referência — é a mesma família e o próximo passo natural, registrado em
DEBT-057.

**Decisão 3 — chamada C é barreira de fusão (#1567).** O assembler funde
`IR_XLOAD` no operando que a consome, o que move a carga para o ponto de uso;
`noconflict()` barrava `IR_CALLS` e `IR_NEWREF`, não `IR_CALLXS`. A correção é
**mais ampla** que a sugestão do relator (que tratava só o par
`XSTORE`/`CALLXS`): `IR_CALLXS` entra na barreira de todas as fusões que já
tratavam chamada Lua, e a fusão de XLOAD passa a pedir essa verificação. Custo:
uma carga por chamada C deixa de ser fundida quando há chamada entre a carga e o
uso; `make bench` sem regressão fora do ruído.

**Decisão 4 — o gravador mascara o deslocamento onde o hardware não mascara
(#1560).** O VM já mascara com 31 (`LJ_TARGET_MASKSHIFT` é 0 no arm 32 e no ppc,
e `vm_arm.dasc` emite `and CARG3, CARG3, #31`), e `recff_bit_shift()` acrescenta
o mesmo BAND para `bit.*`; o caminho de `BC_BSHL`/`BC_BSHR`/`BC_BSAR` ia direto
ao IR shift. Agora passa pelo mesmo BAND nesses alvos, e nos que mascaram em
hardware o folder `simplify_shift_andk` o remove de volta. Custo: uma instrução
`and` por deslocamento não constante nos alvos afetados — a mesma que o `bit.*`
já pagava.

**Consequências.** As quatro entram com caso em `test/cases/regression/` (15 a
18) e sonda em `test/tools/upstream/`, e cada uma foi medida **com a correção
revertida** antes de ser dada por pronta. Três mudam resultado visível para quem
usa: `x ^ 2` em traço (agora igual ao interpretador), `<<`/`>>`/`~>>` no arm e no
ppc (agora mascarados) e a leitura de union depois de escrita de outra largura.
A quarta corrige um valor silenciosamente errado. **Reabrir** se algum dia o
custo de `pow()` em `x ^ 2` doer num programa real: aí a saída é um `pow(x, 2)`
próprio que reproduza a libm, não a volta da dobra.

## ADR-053 — Duas refs com o mesmo nome: a **tag** `v2.1-compat55` é a referência publicada, a **branch** é histórico

**Contexto.** O repositório publica o nome `v2.1-compat55` em **dois** tipos de
ref: a tag anotada `refs/tags/v2.1-compat55`, que aponta para o commit da última
release e é movida com `--force-with-lease` a cada uma, e a branch
`refs/heads/v2.1-compat55`, que parou em `1ef0c0d` (o commit de índice da
0.0.22). Uma sessão de agente escreve **só** na branch de trabalho
(`arena/<id>`) — é a regra do ambiente —, então ela move a tag e não move a
branch. A nota da 0.0.23 dizia "todo o trabalho está em `v2.1-compat55`" e, no
mesmo texto, que a branch não tinha avançado: as duas frases estão certas e
juntas não se entendem. Ambiguidade de registro é defeito de registro.

**Decisão.** Três regras:

1. **A referência publicada é a tag.** `refs/tags/v2.1-compat55` aponta para o
   commit da última release (ou do commit de documento imediatamente posterior,
   quando houver) e é a ref que qualquer texto do repositório quer dizer ao
   escrever `v2.1-compat55` sem qualificar.
2. **A branch não avança por sessão de agente.** `refs/heads/v2.1-compat55`
   só se move quando a escrita nela for permitida — pelo dono ou por uma sessão
   autorizada. Enquanto isso, **todo documento que citar as duas refs diz o
   valor medido de cada uma**, com `git ls-remote`, e não deixa implícito qual
   delas avançou. O comando de conferência, no fechamento de toda release:

   ```sh
   git ls-remote origin refs/heads/v2.1 refs/heads/v2.1-compat55 \
                           refs/tags/v2.1-compat55 refs/tags/v2.1-compat55-0.0.NN
   ```

3. **A tag da release é imóvel.** `v2.1-compat55-0.0.NN` aponta para o commit da
   release e não é reescrita; commits de documento posteriores (índice de
   releases, errata de medição) entram na branch e movem **só** a tag
   `v2.1-compat55`.

**Consequências.** Some a contradição de leitura: as notas da 0.0.23 passam a
trazer a tabela das quatro refs com valor medido e a marca de qual avançou. O
`03-state.md` segue a mesma tabela. A branch `refs/heads/v2.1-compat55` fica
**atrasada de propósito** até a primeira rodada com escrita permitida — e é
declarada como atrasada, não como avançada. **Reabrir** quando a escrita na
branch for autorizada: aí a regra 2 muda para "avança em fast-forward no
fechamento da release", e a tabela desaparece.

## ADR-050 — O `luajit-gdb.py` é porte **adaptado**: quatro pontos declarados e uma prova com gdb de verdade

**Contexto.** O item 10 da fila do inventário de forks é o `luajit-gdb.py`, a
extensão de gdb que lê o estado da VM de dentro de um processo parado: `lj-stack`
percorre a pilha com as molduras, `lj-tv` e `lj-str`/`lj-tab` descrevem valores,
`lj-state`/`lj-gc` dizem em que ponto o coletor e o interpretador estão. Na
origem (`tarantool/luajit`) o arquivo existe até `7396a120` (884 linhas, Python 3,
GC64, `lightuserdata` de 64 bits); o commit seguinte da série, `5db8c217`,
**substitui** o script por outro (`luajit_dbg.py`, 1281 linhas) e remove a
variante de gdb — é outro produto, não outra revisão deste.

O script da origem **quebra** nesta árvore, e não é uma quebra de forma: rodando
o arquivo de `7396a120` sem tocar em uma vírgula contra um build desta árvore com
`-g`, três coisas acontecem, todas medidas antes de qualquer alteração:

| o que o script faz | o que esta árvore tem | sintoma observado |
|---|---|---|
| `lj-state` indexa uma lista de estados que começa em `INTERP, LFUNC, FFUNC, CFUNC, GC, …` | `src/lj_obj.h` numera `LJ_VMST_*`: 0 INTERP, 1 C, 2 GC, 3 EXIT, 4 RECORD, 5 OPT, 6 ASM | `VM state: LFUNC` para um estado que é **C** |
| `lj-state` usa a lista de estados de traço antiga | `src/lj_jit.h` tem `LJ_TRACE_RECORD_1ST` = 0x12 entre RECORD e START (0x10 ACTIVE, 0x11 RECORD, 0x13 START, 0x14 END, 0x15 ASM, 0x16 ERR) | o estado de 1º registro sai como hexadecimal sem nome |
| `lj-gc` lê `g->strmask` | a máscara mora em `g->str.mask` (`StrInternState`, um campo de `global_State`) | `Python Exception: There is no member named strmask` — o comando inteiro morre |

Além disso, o que a árvore acrescentou ao `lua_State` não tem como aparecer num
script escrito antes de existir: os dois ponteiros por thread (`exdata`,
`exdata2`, ADR-049) e a contabilidade das variáveis to-be-closed (`tbcvec`,
`ntbc`, `sizetbc`, guardados como **deslocamentos** de pilha, não ponteiros — a
pilha é realocada, ADR-020).

**Decisão.** Quatro pontos, todos deliberados:

1. **Portar de `7396a120`, não do sucessor.** O alvo do item é a extensão de
   gdb; o `luajit_dbg.py` de `5db8c217` é uma reescrita sob outro nome, com
   outra superfície de comandos, e adotá-la seria outra decisão (e outro custo
   de prova). O que entra é o arquivo que a origem mantém até hoje como
   `luajit-gdb.py`, com o cabeçalho refeito: origem, licença (o `COPYRIGHT` do
   LuaJIT — o arquivo não tem aviso próprio, como na origem), como usar e quais
   são as adaptações.
2. **O arquivo mora em `src/luajit-gdb.py`.** Esse é o nome que o gdb
   **auto-carrega** para um executável chamado `luajit`: ele procura
   `<objfile>-gdb.py` ao lado do binário. Em sessão interativa basta
   `add-auto-load-safe-path` apontando para `src/`; em `--batch` o auto-load é
   recusado pela política de caminho seguro, e é por isso que o roteiro de prova
   usa `source src/luajit-gdb.py` explicitamente. Manter o nome e o lugar é o que
   faz as duas formas funcionarem.
3. **As quatro adaptações ficam no arquivo e no ADR, não em "correções" da
   árvore.** Nada de renomear `str.mask` para `strmask`, nem de reintroduzir a
   lista antiga de estados para agradar o script: a árvore é a fonte de verdade,
   o script se adapta a ela. As três primeiras são remapeamento de tabela ou de
   caminho de campo; a quarta é comando novo.
4. **`lj-exdata` é comando novo, não enfeite.** Um depurador que não vê os dois
   ponteiros da thread não serve justamente onde eles importam (um handler do
   OpenResty com contexto pendurado na corrotina). O comando imprime `exdata`,
   `exdata2`, `ntbc`/`sizetbc`, os deslocamentos de `tbcvec` e o `stacksize` da
   thread, com o mesmo formato de âncora dos outros comandos (`0x1234` sai como
   `0x1234`).

**A renumeração de opcodes da etapa 8 não toca o script.** O script não decodifica
opcode: em `frames()` ele lê o campo `A` da **última instrução** da moldura
(`bc_a`, sobre `frame_pc(framelink)[-1]`) para saber de quantos slots a moldura
desceu — e o campo `A` tem o mesmo lugar qualquer que seja o opcode. Foi
verificado por leitura e pela sonda: a pilha sai com as molduras certas
(`delta=3` para uma função rápida, `delta=8` para a função Lua) numa árvore cujo
`BC_TBC` mudou de número de opcode.

**Prova.** `test/tools/gdb/` tem o programa determinístico (`program.lua`: grava
os dois ponteiros, monta uma tabela mista, um `<close>` pendente e para em
`os.clock`), o roteiro (`run.sh`: gdb em `--batch -nx`, oito comandos, caminho
**relativo** para o nome do chunk não depender de onde a árvore foi clonada), o
normalizador (`normalize.py`), a régua (`expected.txt`, 71 linhas) e o verificador
(`check.sh`, `make gdbtest`). O normalizador não afrouxa o que a sonda promete:
endereços viram `ADDR` e os quatro contadores do alocador viram `N` porque mudam a
cada run; **nada mais** é normalizado — `0x1234`, `0x5678`, `sweepstr: 0/512`,
`tbc: 1 pending of 4 slots`, `delta=8` e as contagens de objeto continuam
literais. Duas coisas são ordenadas em vez de descartadas: as linhas de nó de hash
do `lj-tab` (a ordem depende da semente de `LUAJIT_SECURITY_STRHASH`, o mesmo
motivo registrado na ADR-048) e, nelas, o elo `next` vira `NEXT`.

Duas versões de gdb estão em jogo — o `gdb` da imagem do CI (15.x) e o gdb 17.2
estático usado na prova local —, e as linhas de **cortesia** que uma diz e a
outra não (`Using host libthread_db library`, `[Thread debugging using
libthread_db enabled]`, `Reading symbols from <caminho>`, `Missing separate
debuginfos`) entram na lista de descarte do normalizador: não falam da VM e duas
delas trazem caminho absoluto, o que quebraria a régua em outro diretório de
clone. Foi o primeiro run do job que mostrou isso — a régua reprovou por causa de
uma linha de `libthread_db`, não de um valor.

O job `gdb` do `ci.yml` roda `make gdbtest` **duas vezes**, em dois builds:
com `CCDEBUG=-g`, onde a sonda tem de bater linha por linha com `expected.txt` e
a **contraprova** tem de falhar (o `check.sh` troca `exdata` por `exdata2` numa
cópia do script e exige que a saída mude — se o campo lido não importasse, a
troca passaria despercebida); e sem `-g`, onde a única saída aceita é a recusa
declarada, `luajit-gdb.py failed to load: no debugging symbols found for
libluajit`. A guarda existe porque um script que carrega pela metade responde com
lixo — pior que não responder.

**Consequência.** A extensão passa a ter o mesmo regime dos outros itens da fila:
está no inventário (F7), no `01-inventory.md`, com caso próprio no CI e régua
versionada. Mudar o formato de `lj-stack` — ou acrescentar um campo ao
`lua_State` que o `lj-exdata` deveria mostrar — muda `expected.txt` no mesmo
commit, e é o CI que cobra. **Reabrir** se a árvore adotar o `luajit_dbg.py` da
origem (aí o porte deste arquivo vira manutenção de uma variante que a origem não
tem mais), se `lua_State` ganhar outra estrutura pendente de `<close>` (o recorte
do `lj-exdata` muda junto) ou se o gdb da imagem do CI passar a negar a API de
Python que o script usa.

## ADR-049 — `thread.exdata` e `thread.exdata2` entram juntos, e o `lua_resetthread` desta árvore não copia ponteiro

**Contexto.** O item 11 da fila do inventário porta o contexto por thread do
OpenResty: um `void *` opaco guardado em cada `lua_State`, lido e escrito por
`thread.exdata([ptr])` no Lua e por `lua_getexdata`/`lua_setexdata` em C, com um
segundo campo (`exdata2`) e as funções correspondentes. Na origem são **dois
commits** — `c844a613` traz o primeiro par e `341aded9` o segundo, 24 dias
depois —, e o segundo é cópia mecânica do primeiro. O campo é herdado pela
corrotina filha (`lj_state_new` copia o ponteiro), mas o armazenamento é por
thread: gravar no filho não muda o pai. A origem também mantém a variante de
`lua_resetthread` da 5.3 (`lua_resetthread(L, th)`), que reinicia `th` e, no
commit `6c78faaa`, passou a copiar `L->exdata` e `L->exdata2` para `th`.

**Decisão.** Três pontos, todos deliberados:

1. **Os dois campos entram na mesma entrega.** `exdata` sozinho deixaria a
   superfície pela metade sem reduzir risco: os dois campos são o mesmo código,
   o segundo é cópia do primeiro e a origem os publica como um recurso só. Quem
   compara as duas árvores com `thread.exdata2` na mão encontraria um buraco que
   só existe porque o porte foi fatiado por commit de origem, não por contrato.
2. **O `lua_resetthread` desta árvore não copia ponteiro nenhum.** Aqui ele é a
   forma da **5.4** — `lua_resetthread(L)`, um argumento, que reinicia a própria
   thread e devolve status (ADR-045) —, então não há de onde copiar para onde: a
   thread reiniciada continua com o `exdata` que já era dela. A cópia da origem
   existe porque a função de lá recebe duas threads; não é um contrato que se
   possa "portar" para a assinatura da 5.4.
3. **A leitura é compilável; a escrita não.** O gravador emite `IR_LREF
   IRT_THREAD` → `IR_FLOAD IRFL_THREAD_EXDATA` → `IR_CNEWI` (cdata `void *`), e
   a escrita cai em `recff_nyiu`, como na origem. A leitura é o caso quente
   (todo handler do OpenResty a chama); a escrita é configuração de thread.

**Consequência.** `thread.exdata`/`thread.exdata2` são extensão de fork: ficam
fora da matriz (ADR-046), com registro na seção de extensões do
[`01-inventory.md`](01-inventory.md), caso na suíte e sonda diferencial
(`test/tools/refprobe/thread_exdata.c`). A API C existe mesmo em construção sem
FFI, mas a biblioteca **não** é registrada nesse caso — as duas coisas, como na
origem, e o `require` então diz que o módulo não existe. **Reabrir** se a árvore
adotar `lua_resetthread` de dois argumentos (aí a cópia da origem volta a fazer
sentido) ou se aparecer um uso de terceiro que dependa de o ponteiro de uma
thread ser invalidado no reúso.

## ADR-048 — `lua_hashstring` devolve o hash chaveado desta árvore; `lua_hash` não é o hash da tabela

**Contexto.** O item 9 da fila do inventário porta `tarantool/luajit`
`b8587faf`, que introduziu duas funções de API: `lua_hashstring(L, idx)` —
devolve o hash que o LuaJIT usa para aquela string na tabela de strings, para
que código C possa procurar por nome sem recalcular — e `lua_hash(str, len)`, o
algoritmo sem semente que alimenta a tabela. Na origem as duas coincidem, porque
a tabela de strings de lá **não** tem semente: `lua_hashstring(s) ==
lua_hash(strdata(s), s->len)` sempre. Nesta árvore, que é LuaJIT 2.1 com
`LUAJIT_SECURITY_STRHASH` e a semente de `global_State`, o hash da tabela é
chaveado: a mesma string dá hashes diferentes em dois `lua_State` e não há como
reproduzir o valor sem a semente. A sonda
`test/tools/refprobe/lua_hashstring.c` mede as duas coisas: a seção 1
(`lua_hash`) é **idêntica** nas duas árvores, as seções 2 e 3 (`lua_hashstring`)
mostram que os valores não são comparáveis.

**Decisão.** As duas funções entram, com papéis separados e declarados:

1. `lua_hashstring()` devolve `s->hash`, isto é, **o** hash usado pela tabela
   desta árvore, inclusive quando ele veio do algoritmo denso depois de um
   rehash. É a função que serve ao propósito da origem;
2. `lua_hash()` entra como o algoritmo **sem semente** — o mesmo que a origem
   publica, com os mesmos valores — e não é apresentado como "o hash da tabela";
   o comentário no `src/lj_api.c` e a documentação dizem isso com essas palavras.
   Ele existe para interoperar com código escrito contra a origem e para que a
   sonda tenha uma superfície comparável entre as duas árvores.

**Consequência.** Quem escrever código novo nesta árvore usa `lua_hashstring`;
quem calcular `lua_hash` e comparar com `lua_hashstring` vai encontrar valores
diferentes — de propósito, e documentado. A seção 3 da sonda não é comparável
entre árvores; com `-DLUAJIT_SECURITY_PRNG=0` ela passa a ser reprodutível,
porque a semente do hash vem do PRNG global. **Reabrir** se a árvore adotar hash
de string sem semente (por configuração de build, por exemplo): aí as duas
funções voltam a coincidir e a divergência some sem mudar código.

## ADR-047 — A lista de constantes do `-bl` numera os números a partir de 0, não da origem

**Contexto.** O item 7 da fila do inventário de forks porta duas features da
origem, ambas só de ferramenta: o dump das tabelas de constantes no `-bl`
(`9f6ec7f4`) e a opção `L` (`608553a7`), que lista a linha de origem de cada
instrução. A lista das constantes de número da origem é um laço
`for n=1,1000000000`, mas a tabela de números de um proto é indexada **a partir
de 0** — é o que `jit.util.funck(fn, 0)` devolve, e um `KNUM` pode referenciar o
índice 0 (`funcbc` devolve `d = 0`, e o próprio `bcline` resolve o valor com
`funck(func, 0)`). Resultado na origem: um proto cujo primeiro número cai no
índice 0 tem essa constante **omitida** da lista, embora a instrução a resolva;
a sonda `test/tools/refprobe/bclist.lua` mostra o caso (`return 2^40, 1e300`:
`KNUM 0` para `2^40`, e a lista da origem só imprime a de índice 1).

**Decisão.** O laço desta árvore começa em 0. É uma **divergência deliberada**
da origem, e por isso ela está aqui, no cabeçalho do caso
(`test/cases/ext_bclist.lua`) e na nota da release; a sonda diferencial passa a
ter exatamente três linhas de diferença, todas `KN 0 …`, e o resto do arquivo
continua idêntico. Portar o laço como está foi descartado: a lista nasceria
incompleta no próprio caso que a sonda mede, e o `-bl` de um proto com `KNUM 0`
imprimiria o valor na linha da instrução e não na lista de constantes. Corrigir
depois, com o defeito já dentro de casa, exigiria o mesmo desvio e mais uma
rodada.

**Consequência.** Quem sincronizar esta árvore com a origem mexe nessa linha de
`src/jit/bc.lua` — se a origem passar a começar em 0, o laço fica igual e esta
ADR é fechada com a sonda voltando a ser idêntica. Nada de comportamento de
linguagem muda: `-bl`/`-bL` são ferramenta, não entram na matriz (ADR-046) e a
suíte roda o caso nos dois modos do JIT em todas as arquiteturas do CI. **Reabrir**
se a lista de constantes passar a ser consumida por algo além de olho humano
(um script que compare índices, por exemplo): aí o formato precisa de contrato
próprio, não de um laço ajustado.

## ADR-046 — Extensão de fork entra na biblioteca, na suíte e numa sonda; a matriz fica só com versão de referência

**Contexto.** A fila do inventário de forks traz itens que **não existem em
nenhuma versão de referência do Lua**: `table.clone`, `table.isempty`,
`table.nkeys`, `table.isarray` (extensão do OpenResty), `jit.prngstate`,
`lua_hashstring` (`lua_hashstring` é API do LuaJIT). A matriz de conformidade
mede uma coisa só — o que o Lua de referência faz e este fork não faz. Registrá-
los ali faria o número subir (61 OK hoje) sem que a conformidade com o Lua
tivesse mudado, que é o oposto do que a matriz serve para dizer. Isso já valia
para `table.new` e `table.clear`, que estão na árvore sem linha de matriz desde
que entraram.

**Decisão.** Extensão de fork — recurso que o Lua de referência não tem — entra
assim:

1. **semântica copiada da origem**, medida por uma sonda diferencial em
   `test/tools/refprobe/` quando existir uma árvore para comparar (para as
   `table.*`, o fork do OpenResty compilado do `refs/remotes/fork/`), e não
   inventada a partir da documentação dele;
2. **registro como submódulo pré-carregado** (`lj_lib_prereg`), como
   `table.new`, `table.clear` e a própria origem: `require "table.clone"`
   devolve a função e o campo aparece em `table` depois do `require`. Não é
   campo sempre presente, e isso é a escolha da origem, não um acidente;
3. **caso na suíte** (`test/cases/ext_<nome>.lua`), rodando nos dois modos do JIT
   e em todas as arquiteturas do CI, fixando o contrato que a sonda mediu;
4. **nenhuma linha na matriz**; o registro fica em
   [`01-inventory.md`](01-inventory.md) §"Extensões do fork", na etapa de
   [`03-state.md`](03-state.md) e na nota da release;
5. **divergência da origem é declarada** em ADR própria e no cabeçalho do caso,
   com a linha correspondente na sonda — o mesmo padrão dos desvios de
   compatibilidade.

**Custo.** Baixo e localizado: a implementação segue a da origem (para
`table.clone`, um parâmetro a mais no duplicador de tabela de `lj_tab.c`, uma
chamada de IR e um gravador de traço de três linhas), a sonda é um script que
roda nas duas árvores e a matriz não se mexe.

**Consequência.** O que é do fork fica visível como fork; o que é de versão
continua na matriz, com número honesto. Quem procura "o que falta do Lua 5.4"
não encontra ali ruído de extensão; quem procura "o que este fork acrescenta"
encontra a lista com a origem e a sonda. **Reabrir** se alguma dessas extensões
for adotada por uma versão de referência futura do Lua (aí ela vira linha de
matriz na etapa que a incorporar, com caso próprio).

## ADR-045 — `lua_resetthread` roda `__close` na thread chamadora e recusa resetar a corrente

**Contexto.** A 5.4 separa duas operações que a 5.1 API não tinha como expressar:
`lua_closethread(L, from)` fecha as variáveis pendentes de uma thread e
`lua_resetthread(L)` (que é `lua_closethread(L, NULL)`) faz o mesmo e devolve a
thread ao estado de nova, reportando o resultado como status. O pedido veio do
inventário de forks (openresty `dd18e26b`, item 2 da §8 de
[`../inventory/forks.md`](../inventory/forks.md)) e fecha o ponto que
`coroutine.close()` já cobria em Lua (DEBT-007).

**Decisão.** A função existe, com a assinatura de uma thread só
(`int lua_resetthread(lua_State *L)`), e com duas divergências **deliberadas** em
relação à referência, ambas declaradas na linha `LUA54API-RESETTHREAD` da matriz,
no cabeçalho de `test/cases/54_resetthread.lua` e no item DEBT-007:

1. **`__close` roda na thread que chama**, não na thread sendo resetada
   (`lj_state_closetbcthread(from, L)` com `from` = thread corrente, ou a
   principal quando quem chama é o hospedeiro). É a mesma escolha de
   `coroutine.close()` (DEBT-007): na API 5.1 a moldura de uma corrotina não é
   descrita por uma lista de variáveis pendentes que o *unwinding* possa
   percorrer, então quem executa os fechamentos é quem tem uma moldura viva.
2. **Resetar a thread corrente é recusado** com `LUA_ERRRUN` e a mensagem
   "cannot reset a running thread", deixando a pilha do chamador intacta. A
   referência, nesse caso, desenrola as molduras do próprio chamador — precisa
   do modelo de molduras da 5.4, e o efeito observável (a função que chamou não
   continua) não é reproduzível aqui.

O resto do contrato é o da referência, e foi medido contra ela: thread nova
devolve `LUA_OK`; thread suspensa com variáveis pendentes devolve `LUA_OK`,
fecha cada uma com `err = nil`, deixa a pilha vazia e o status em `LUA_OK`; o
erro de uma thread morta é devolvido como status e **sobrevive** na pilha da
thread resetada (estacionado em quem chama com `lua_xmove` durante o fechamento,
porque a pilha da thread é descartada); um erro levantado por `__close` **vence**
o erro antigo; e uma thread resetada não tem mais função para rodar
(`lua_resume` devolve erro).

**Custo.** Nenhum no caminho existente: `coroutine.close()` continua com a
mesma implementação e as mesmas garantias; a função nova são 54 linhas em
`src/lj_api.c`, uma mensagem em `src/lj_errmsg.h`, uma declaração em
`src/lua.h` e um `lj_state_closetbcthread()` reaproveitado.

**Prova.** `test/tools/refprobe/resetthread.c` é um programa compilado duas
vezes — contra o Lua 5.4.9 e contra esta árvore — cujas saídas coincidem nas
cinco primeiras linhas de resultado (a única diferença é o texto do erro que a
API 5.1 deixa na pilha da corrotina, não na do chamador); o caso 6, exclusivo do
fork, prova a recusa. `test/cases/54_resetthread.lua` repete o mesmo contrato
pela API C do próprio binário (via FFI) em todas as arquiteturas do CI.

**Consequência.** Quem porta código 5.4 que reseta a própria thread precisa
tratar o status de erro em vez de contar com o desenrolar do chamador; quem usa
`__close` para liberar recursos vê a mesma thread corrente de `coroutine.close`.
Uma terceira diferença, essa **não** é decisão desta função e sim do
`lua_resume()` da API 5.1: retomar uma thread resetada devolve erro no x86-64,
mas no arm derruba o processo (`unprotected error in call to Lua API (attempt to
call a thread value)`), porque a 5.1 exige que a função a chamar já esteja na
pilha da thread e depois do reset não há nenhuma. É erro de quem chama, anterior
a esta função; fica fora da suíte (medido no caso 5 da sonda em C) e declarado
aqui.
**Reabrir** se aparecer um caso de uso real de `lua_resetthread(L)` na própria
thread (aí a decisão é sobre portar o desenrolar de molduras da 5.4, não sobre
esta função).

## ADR-043 — O log do job viaja como artifact; a anotação é uma linha (DEBT-045)

**Contexto.** O log de um job do Actions não é legível do ambiente em que estes
releases são publicados (o `gh` busca o log em
`productionresultssa*.blob.core.windows.net`, fora da allowlist de rede). A
única coisa que sobrava era a **anotação** do passo, montada com escape manual
de `%` e de quebra de linha (`sed 's/%/%25/g'`, `tr '\n' '\v'`,
`sed 's/\v/%0A/g'`) e truncada nos 700 bytes do `release.yml`. Nas etapas 6/6b
foi exatamente isso que se perdeu: a mensagem cortada no meio.

**Decisão.** Duas coisas, e a divisão entre elas é a decisão:

1. **O log inteiro vai como artifact**, um por job, com tudo o que aquele job
   escreveu (`compat.out`, `suite.out`, `asan.out`, `clean.out`, `apt.out`,
   `build.out`, `trace.txt`, `verify.out`). `retention-days: 30`.
   `if: failure()` no `ci.yml` e no `release.yml` — run verde não precisa de
   log — e `always()` no `multiarch.yml`, porque ali o `suite.out` do ppc é
   diagnóstico mesmo quando o job passa.
2. **A anotação é uma linha**: o que falhou, em qual job, e o nome do artifact
   (`… the whole log is the artifact x86-64-logs. First failure: not ok 623 - …`).
   A linha é escolhida (`grep -m 1 '^not ok'`, com o começo do arquivo como
   reserva), não é o log inteiro: o detalhe está no artifact.

**Consequências.**

* A anotação deixa de depender de escape correto de `%`/quebra de linha e de
  caber em 700 bytes — e continua legível no resumo do run, que é o que se vê
  sem sair do GitHub.
* `verify.out` acumula cada check do passo *Verify the published artifacts*,
  então uma falha ali deixa o log dos quatro checks (download, checksums,
  fonte, `.deb`), não só a primeira linha.
* O artifact é a única cópia do log depois do run: `$RUNNER_TEMP` é apagado com
  o runner, e o log do job não é alcançável daqui.
* Nada muda no que é verificado: os passos de verificação continuam os mesmos,
  e a prova de que o artifact contém o log é o próprio run (abaixo).

**Prova.** Run `52388311232`, com um caso que falha de propósito num commit
temporário (`eeae7e02`): seis artifacts publicados (um por job vermelho, com
tamanho e digest na API), e dois passos de prova no job `x86-64` que **baixam o
artifact** e comparam com o arquivo do runner (`cmp`) — verdes, portanto o
artifact é byte a byte o log. As anotações do mesmo run, lidas pela API de
check-runs, são de uma linha cada e nomeiam o artifact. O probe e os passos de
prova foram removidos no commit seguinte; a suíte fica 622/622 sem caso quebrado.

**Reabrir** se o custo de retenção dos artifacts virar problema, ou se o GitHub
passar a oferecer leitura de log compatível com a allowlist deste ambiente — aí
o artifact pode deixar de ser a única cópia.

## ADR-042 — A release nasce da tag, e quem a cria é o workflow (DEBT-041)

**Contexto.** Publicar exigia um passo humano por um motivo técnico: `gh release
upload` falha quando a release não existe, então a release tinha de existir
antes do run que anexa. O atalho usado para isso, `gh release create --target
<branch>`, **cria a tag** no head da branch quando ela não existe no remoto — e
foi assim que a `compat-6b` foi publicada com a tag em `99ee53e` em vez de
`06af530` (MIK-83): os artefatos eram do commit certo, mas a tag que os ancora
apontava para outro. O `release.yml` foi escrito para anexar a uma release
existente; criar a release nunca foi dele.

**Decisão.** Três regras, e a ordem entre elas é a decisão:

1. **A tag só nasce de `git tag <tag> <sha>` + `git push origin <tag>`.** É o
   push da tag que dispara o build, e nada mais cria tag. `--target` deixa de
   existir no procedimento.
2. **O workflow cria a release quando a tag não tem uma**, com
   `gh release create "$TAG" --verify-tag --title <título de três blocos>
   --notes-file docs/releases/<versão>.md`. `--verify-tag` falha se a tag não
   existir: é o que impede o acidente de voltar, porque a release é ancorada
   numa tag que já existe e não pode ser inventada. O título de três blocos
   (ADR-015) é derivado do nome da tag; as notas são obrigatórias no commit da
   tag, e a falta delas falha o run com anotação em vez de publicar uma página
   sem conteúdo.
3. **Antes de construir, o run confere que a tag aponta para o commit que ele
   construiu**, lendo o remoto (`git ls-remote --tags`, com o *peel* `^{}` para
   tag anotada). Commit construído ≠ commit da tag é erro, não aviso, e o par
   fica no resumo do run. As duas checagens cobrem lados diferentes: (2) impede
   o workflow de criar tag; (3) impede o workflow de publicar artefato de um
   commit que a tag não nomeia.

**Consequências.**

* O procedimento de publicação passa a ser **três comandos e uma conferência**
  (`docs/operations.md` §4): `git tag`, `git push origin <tag>`, `git ls-remote`
  para ver o commit, e nada de `gh release create`.
* `workflow_dispatch` continua existindo e passa pelo mesmo caminho: se a tag já
  tem release, o run anexa o que faltar; se não tem, ele a cria. É a recuperação
  de um run que morreu no meio, não um caminho paralelo.
* O passo *Verify the published artifacts* não mudou: quem confere continua
  sendo o run, baixando o que publicou.
* Uma família de tag nova (outro esquema de nome) exigiria título calculado de
  outro jeito. Hoje só `v2.1-compat55-*` tem título derivado; uma tag antiga
  (`compat-*`) que chegasse sem release avisa e usa o nome da tag como título,
  porque a versão de projeto daquelas releases não está no nome delas.

**Prova.** Duas publicações pelo caminho novo, cada uma com a tag conferida por
`git ls-remote` **antes** e **depois** do run, e cada uma com o passo de
verificação verde dentro do próprio run: `v2.1-compat55-0.0.11` em `79cccb3`
(run `52370046918`, primeira: cria a release do zero, autoria
`github-actions[bot]`) e `v2.1-compat55-0.0.12` em `c51c667` (run `52370316934`,
segunda: repete o caminho em outro commit). Nos dois casos a tag estava no mesmo
commit antes e depois do run. O registro — commit da tag, id do run, anexos e verificação — está em
`docs/releases/README.md`, seção "Estado da publicação".

**Reabrir** se a criação da release voltar a precisar de dado que só o humano
tem (uma nota que não pode estar no commit da tag, por exemplo), ou se o título
deixar de ser derivável do nome da tag.

## ADR-041 — A suíte roda um processo por arquivo de caso (DEBT-026)

**Contexto.** O runner carregava os 30 arquivos de caso num processo só e
executava as 622 execuções nele. Um caso que entra em laço infinito trava o CI
até o `timeout-minutes` do job; um caso que derruba o processo (segfault,
`os.exit`) leva junto o resultado de todos os outros arquivos, e o TAP que sobra
não diz **qual** arquivo morreu — foi assim que a etapa 6b viu a suíte sumir no
ppc, e a saída só dizia "Segmentation fault". A suíte é *framework-free* por
decisão (ADR-018), então a saída não pode ser pytest/busted.

**Decisão.** `test/run.lua` faz o papel de pai: para cada arquivo de caso
executa `luajit test/run.lua --child <arquivo>` num processo próprio, recolhe o
TAP que ele conseguiu produzir, renumera as linhas para um contador único e,
quando o filho não termina, escreve **uma linha de falha com o nome do arquivo**
e segue para o próximo.

* **Contexto de execução.** Cada arquivo ganha uma VM nova, o que também impede
  que um caso deixe estado global para o próximo.
* **Atribuição de modo.** Um arquivo que morre perde o rótulo `[on]`/`[off]` da
  última execução: o processo morreu, o pai não sabe em que modo estava. A linha
  de abort não inventa o dado que perdeu.
* **Buffer.** O filho escreve o TAP sem buffer (`setvbuf("no")`): com buffer, um
  segfault leva junto as linhas que provam até onde o arquivo chegou.
* **Limite de tempo.** `--timeout=60` por arquivo (ajustável, `0` desliga),
  imposto **de fora** por `timeout(1)` quando existe. Um *hook* de contagem
  cortaria o laço por dentro, mas **qualquer** hook desliga o JIT — metade da
  suíte mede exatamente isso. Sem a ferramenta, a execução imprime uma linha
  dizendo que o limite não pode ser imposto, em vez de fingir que tem um.
* **Falha esperada: não.** O terceiro furo do item (o ppc precisou de
  `continue-on-error`) não vira `xfail`: o que falha no ppc é o **emulador
  morrendo em código do sysroot**, não uma asserção, e um mecanismo de "falha
  esperada" esconderia exatamente o que o isolamento agora mostra. O
  `continue-on-error` daquele passo segue visível no resumo do run (MIK-86).
* **Forma da saída.** A de antes: teste que passa só aparece com `--verbose`,
  pulo e falha sempre, e o resumo continua `N tests, P passed, F failed, S
  skipped (on+off)`. O que muda é que o `N` continua fechando quando um arquivo
  morre — a diferença entra como linha de abort.
* **Custo.** 30 processos por execução: a suíte inteira foi de 0,34 s para
  0,41 s nesta máquina, e o `make compat` ganhou o `runnertest`.

**Prova.** `test/tools/runner-selftest.lua` (`make runnertest`, dentro do
`make compat`) gera cinco arquivos num diretório temporário — asserção que
falha, escrita em ponteiro nulo, laço infinito, `os.exit(9)` e, por último, um
arquivo saudável — e confere que os quatro primeiros aparecem nomeados, que o
segfault é relatado como sinal 11, que o laço é cortado e relatado pelo limite
de 3 s, que o arquivo saudável roda nos dois modos e que o contador e o resumo
fecham. O mesmo `runnertest` passa num build com AddressSanitizer, onde o
relato nomeia o sanitizador (`died in AddressSanitizer: SEGV`) em vez do status
de saída — sem isso a linha diria apenas "exited with status 1".

**Reabrir** se algum dia a suíte precisar de estado compartilhado entre arquivos
(hoje nenhum caso precisa) ou se o custo dos 30 processos virar problema em CI
mais lento que o atual.

## ADR-040 — O gerador de `libdef` consulta uma tabela, não o texto de uma macro (DEBT-017)

**Contexto.** Para que uma função condicional (`#if LJ_52LIB` em volta de um
`LJLIB_CF`) entre ou não no `libdef`, o `buildvm` compara o **texto** da linha
`#if` com três nomes literais acrescentados nas etapas 2 e 5. Isso deixava dois
furos: um espaço ou um `#if defined(...)` desligavam o reconhecimento em
silêncio, e uma macro nova com o mesmo papel entrava na lista de funções mesmo
com o corpo compilado fora — erro que só apareceria no link, longe da causa.

**Decisão.** Uma tabela de nomes conhecidos,
`libdef_macros[]` em `src/host/buildvm_lib.c`, é a **única** fonte de verdade, e
o gerador não compara mais contra macro específica:

* o primeiro token depois de `#if` é procurado na tabela, e o valor dela decide;
* nome **desconhecido no namespace das flags do fork** (`LJ_5…`) para o build
  com uma mensagem que diz onde registrar — é o typo ou a flag nova sem registro;
* qualquer outro nome (`LJ_HAS*`, `LJ_TARGET_*`, `LJ_64 && !LJ_GC64`, …) continua
  **não avaliado**, como antes: essas condições decidem dentro de corpos de
  função, não em volta de uma definição de biblioteca.

**Custo.** Zero no artefato: os quatro arquivos gerados saem byte a byte
idênticos aos do gerador antigo, no build padrão e nas três variantes de flag,
que também continuam compilando e rodando a suíte com os mesmos pulos. O único
comportamento novo é a **falha explícita** para nome de flag do fork que não
esteja na tabela.

**Consequência.** Uma superfície condicional nova passa a exigir uma linha na
tabela — e esquecer essa linha quebra o build com mensagem própria, em vez de
gerar um registro que discorda do objeto compilado. **Reabrir** se algum dia
existir um `#if` com nome de flag do fork em forma que a tabela não consiga
expressar (por exemplo uma composição de duas flags do fork): aí a decisão é
sobre o formato do `#if`, não sobre o gerador.

## ADR-054 — O porte de RISC-V 64 entra pela série `riscv(...)`, com autoria preservada e o delta contra esta árvore declarado

**Contexto.** O item 12a da fila (aprovado com a estimativa de
[`07-estimate-ports.md`](07-estimate-ports.md) §2) é importar o porte de RISC-V
64 do `plctlab/LuaJIT`. A branch de origem tem 99 commits acima de `v2.1`, e
**três quartos deles não são porte**: são sincronização com o upstream, que esta
árvore não quer nem precisa. O porte em si é a série `riscv(...)`: 22 commits,
`1edc3e52..2c509ee6`, todos de um autor do ISRC/ISCAS, sob a **mesma licença
MIT** da base (o fork não tem `LICENSE` próprio; o `COPYRIGHT` é o do LuaJIT).

**Decisão.** Entram **só** os commits da série, um por um (cherry-pick), e o que
o porte não sabe do nosso fork é escrito aqui e **declarado**:

* **autoria preservada**: os 21 commits importados continuam assinados por
  `gns <wangbingzhen.riscv@isrc.iscas.ac.cn>`, como qualquer contribuição de
  terceiro; o que esta árvore escreveu por cima tem autoria própria e mensagem
  que diz **qual defeito** o código da origem tinha. A rastreabilidade é por
  `git log`, não por parágrafo de agradecimento;
* **o README do porte não entra** (`2c509ee6`): o README desta árvore é a porta
  de entrada dela, e um README de fork alheio no lugar esconderia o que este
  projeto é. O que o README da origem **afirma** (qualidade "beta", "FFI struct
  passing partially broken") está registrado em
  [`09-riscv64-port.md`](09-riscv64-port.md) §4, com o resultado medido ao lado;
* **nada da sincronização de upstream entra**, e nenhuma issue ou comentário do
  upstream é publicado em nosso nome — a mesma regra da ADR-051;
* **o delta é de compatibilidade, não de porte**: o VM importado é anterior às
  etapas 1–9 desta árvore, então ele compila e não serve até receber
  `BC_IDIV*`/`BC_TBC`, `LJ_52META`, a checagem de metatabela do `ipairs_aux`, o
  `lj_state_close` do `BC_UCLO` e o `LJ_FPRND_NARROW` do alvo. Cada um desses
  cinco é um commit com o sintoma no convidado na mensagem.

**Custo, e por que ele é aceitável.** A árvore passa a ter **nove** VMs para
conferir a cada mudança de bytecode, e o back-end novo não acompanha o upstream
sozinho: isso é o **DEBT-064** (P3), não um parágrafo otimista. Em troca, o
único dos três portes com ecossistema real e crescente ganha job bloqueante —
suíte inteira sob `qemu-riscv64` e `make ffiabi` no gate — que é o que separa
"tem back-end" de "roda".

**Consequência.** O nível declarado é **"compila e roda a suíte inteira sob
emulador"**, nunca "suportado": não há hardware, não há número de desempenho, e
o que a sonda de ABI não cobre não é afirmado. **Reabrir** se algum dia houver
runner de RISC-V com hardware (aí o nível sobe, e o `make bench` passa a
valer), se o upstream do porte publicar correção que exija sincronização (aí
esta ADR ganha o procedimento de trazer **só** a correção, com licença e origem
registradas), ou se aparecer divergência de comportamento entre o convidado e o
x86-64 que a suíte não pegue.

---

## ADR-055 — O s390x entra com callbacks do FFI **declarados ausentes**: erro nomeado, `SKIP` contado e a lacuna no catálogo

**Contexto.** O item 12b fecha com a suíte sob emulador e um caso de FFI cobrindo
a ABI. No s390x a segunda metade dessa condição não pode ser cumprida do jeito
que foi no riscv64: a direção **C→Lua** do FFI não existe no porte. O
`vm_ffi_callback` importado é stub (`stg r0, 0 // NYI On big-endian`) e o
`callback_mcode_init()` de `lj_ccallback.c` não tem gerador para a arquitetura,
porque o trampolim é **código de máquina escrito à mão por alvo** — no x86-64 ele
copia bytes de `lj_vm_ffi_callback` e remenda o número do slot; no arm64 ele
monta instruções. Sem esse gerador, `CALLBACK_MAX_SLOT` vale 0 e a tabela de
slots nasce vazia.

Escrever o trampolim é trabalho de assembler de verdade: moldura do
`->vm_ffi_callback`, salvamento de registradores voláteis, o slot passando por
registrador, e o retorno pelo `->cont_ffi_callback` — tudo verificável apenas sob
emulação, sem hardware. O porte tem sete anos e nunca o fez.

**Decisão.** Não se escreve o trampolim nesta rodada. Em vez de fingir que a
superfície existe, a ausência fica **declarada em três lugares** e o gate fica
honesto:

* **erro nomeado**: `lj_errmsg.h` dá ao s390x a mensagem *"no support for
  callbacks on this architecture"* — antes o cast morria com "too many
  callbacks", que descreve uma tabela cheia que nunca foi construída;
* **sonda contada**: `make ffiabi` tenta o cast, e quando ele não existe as duas
  verificações de callback saem como `verdict: SKIP` **com o motivo**, e o
  resumo imprime `16 checks, 0 failed, 2 skipped`. Um verde que esconde metade da
  ABI é pior que um amarelo que a nomeia;
* **caso da suíte**: `test/cases/regression/19_ffi_call_abi.lua` põe sob
  `H.needs("ffi_callbacks")` **só** os testes que passam por callback; a metade
  que chama C (struct por valor, varargs, `ldexp`) continua rodando no alvo. A
  sonda é de execução (`pcall(ffi.cast, …)`), não de flag de build — não há flag
  que explique esta ausência.

**Consequências.** O nível declarado do s390x é **"a direção L→C da ABI foi
verificada; a direção C→Lua não existe"**, e não "a ABI do FFI está verificada".
A lacuna é o **DEBT-065** (P2), com a condição de encerramento escrita: ou o
trampolim existe e as 5 execuções puladas passam a rodar no convidado, ou o
suporte é oficialmente retirado do alvo e o `ffi.cast` de função Lua passa a ser
documentado como ausente. **Reabrir** se alguém escrever o trampolim (aí o
`ffiabi` perde os dois `SKIP` e o caso da suíte perde o portão), se o upstream do
porte publicar um, ou se aparecer um alvo novo sem compilador que precise da
mesma declaração — neste caso a receita (mensagem própria + `SKIP` contado +
`H.needs` por capacidade) é a que se repete.

## ADR-056 — O estreitamento de TOBIT fora de int32 fica como está: desvio aceito do DEBT-060

**Contexto.** O DEBT-060 (P3, upstream #1561) descreve um **custo**, não um
resultado errado: desde `f80b349` (#1411) uma constante só é estreitada em modo
TOBIT se couber em int32, então `bit.tobit(a + 0xd76aa478)` perde o `ADD` inteiro
e o traço passa a carregar `CONV` + `num ADD` + `TOBIT`. A entrada pedia um
**oráculo de forma de IR** — porque tempo não viaja para alvo emulado — e ele
existe desde a etapa 26, dentro de `test/tools/upstream/1561_tobit_gap.lua`:
`jit.util.traceir` (que nesta árvore devolve `m, ot, op1, op2, prev`; opcode em
`ot >> 8`, tipo no byte baixo) com os nomes de `jit.vmdef.irnames`, contando
`CONV` e `TOBIT` dos dois casos.

**O que a medida mostra.** Nos quatro alvos com JIT (run `52516502896`,
`make upstream` de cada job) o caso grande paga **2 `CONV` e 2 `TOBIT`** onde o
pequeno não paga **nenhum** dos dois — 40 instruções contra 39 —, em arm64, arm,
ppc e riscv64. No x86-64 as duas formas **coincidem** (1 `CONV` e 2 `TOBIT` em
cada), o que explica a razão de 1,1× do catálogo contra 3,2–11× nos outros. A
contraprova, num build de rascunho com o teste anterior ao `f80b349` forçado de
volta no `lj_opt_narrow.c` (estreitar qualquer constante inteira que caiba em
int64, truncando para 32 bits), deu **1,0×** de razão, **40 instruções** no caso
grande e **o mesmo resultado** (`-57032416`).

**Decisão.** **Não se paga o risco.** O ganho existe e é medido, e ainda assim
não se mexe:

* o teste que dá o caminho rápido **trunca para 32 bits** qualquer constante
  inteira que caiba em int64. No formato da sonda isso é invisível porque o
  `tobit` envolve módulo 2³² — foi o que a contraprova mostrou —, mas fora desse
  formato a constante muda de valor, e é **exatamente por isso** que o `f80b349`
  existe (upstream #1411). Reintroduzi-lo cru troca um custo por um risco de
  resultado errado num caminho compartilhado por todos os `bit.tobit`;
* o ganho aparece em código com constantes fora de int32 — o caso de hash do
  relato —, e não há carga real deste fork que o exercite: o número que existe é
  o do relato, medido em laço sintético;
* um caminho rápido **seguro** (estreitar só quando a constante é usada
  exclusivamente numa cadeia de `tobit`, e não quando escapa como número) é
  desenho novo, não reversão; fica para quando houver motivo medido.

**Consequências.** O DEBT-060 fecha na etapa 26 como **desvio aceito**, sem
mudança de comportamento e portanto **sem release**. A sonda fica versionada e
continua medindo: nos alvos onde a forma separa, ela devolve `PASS` — o custo
está lá, como aceito nesta ADR; no x86-64 devolve `SKIP`, porque ali as formas
coincidem e chamar isso de passe ou de falha seria mentir numa das duas direções.
Quem mexer no estreitamento vê a sonda mudar de veredito no CI, sem precisar
lembrar desta decisão.

**Reabrir** se (a) aparecer um caso de **resultado errado** com constante fora de
int32 numa cadeia de TOBIT — o que apontaria para um caminho rápido seguro por
outro desenho —, ou (b) houver **custo medido relevante em carga real** (bench
ou carga de usuário com constantes de hash), com número antes e depois e o alvo
nomeado. Fora desses dois, o desvio é definitivo.

## ADR-057 — No arm64, o registrador que a instrução escreve não serve de base para materializar constante

**Contexto.** O DEBT-062 (upstream #1564) é resultado errado, não custo: um laço
com catorze inteiros locais devolve `1360457` compilado e `2042242` interpretado,
no arm64. A instrução que fecha a conta é

```
subs  w27, w27, w23      ; IR[34]: v12 = 679796 - v7, destino e operando em w27
add   w23, w27, #1676    ; IR[35]: a constante 681472, derivada de 679796
```

A segunda é `emit_kdelta()` (`src/lj_emit_arm64.h`) materializando uma constante a
partir de um registrador **vivo** que ele acredita valer 679796, e que a primeira
instrução — emitida *antes*, portanto executada *depois* — acabou de trocar por
v12. Com v12 = −1989 o adendo vira −313 no lugar de 681472 e o `v9` do laço sai
errado pela diferença medida, −681785.

**Diagnóstico.** O alocador de registradores entrega o **mesmo** registrador ao
destino de IR[34] e à constante 679796: em `asm_intop()` (`lj_asm_arm64.h`) o
destino é tomado primeiro (`ra_dest`), com o registrador do laço liberado, e o
operando constante da mesma instrução é alocado em seguida (`ra_hintalloc` com o
destino como dica) — reuso legítimo para uma instrução de três operandos, que lê
o registrador antes de escrevê-lo. O que não é legítimo é a **leitura implícita**
que `emit_kdelta()` faz desse registrador para outro valor: ela é emitida antes da
instrução que escreve, logo executa depois dela, e o valor que lê já é outro. A
instrumentação de um build arm64 local confirma os dois lados: `alloc K013 x27`,
`remat K019 x23` e, dentro de `emit_kdelta()` para 681472, `base=27 ref=32755`
(= constante 679796) `kx=679796` — o delta de 1676 que aparece no código.

A correção óbvia — gravar o custo do registrador de destino em `ra_dest()` — **não
resolve**: a alocação da constante acontece *depois* de `ra_dest()` e sobrescreve
esse custo, então o `emit_kdelta()` seguinte lê um registrador de constante
correto e verdadeiro. O que falta não é o custo, é o aviso de que o registrador
está prestes a ser escrito.

**Decisão.** O estado do assembler ganha o registrador que a instrução em
assemblagem escreve — `ASMState.hazard` (`src/lj_asm.c`), posto em `ra_dest()`,
zerado a cada instrução em `lj_asm_trace()` — e `emit_kdelta()` recusa essa base
(`src/lj_emit_arm64.h`). É uma mudança de três linhas de código útil, no ponto em
que o valor é materializado, e vale para toda derivação, não só para a do relato:
se o registrador não pode ser base, a constante cai na materialização completa
(`mov`/`movk`), que é sempre correta e só custa uma instrução a mais.

**Consequências.**
* A sonda 1564 passa: `compilado 2042242 == interpretado 2042242`, também sob
  qemu-aarch64 num build local (antes da correção ela reproduzia os números do
  relato em 0,23 s).
* O caso `test/cases/regression/21_arm64_kdelta_dest.lua` compara compilado com
  interpretado no mesmo processo e falha sem a correção com exatamente
  `1360457` contra `2042242` — a contraprova está feita.
* O #1562 **não** é este defeito e continua aberto (DEBT-061): com e sem esta
  correção ele reprova nas mesmas rodadas, com a mesma palavra inválida.
* A derivação `emit_kdelta()` só existe no arm64; o x86-64 não tem esse caminho e
  a suíte local segue 826/826. Nos outros alvos com JIT o campo `hazard` é escrito
  e não lido, sem efeito.
* O defeito **é do upstream**: `src/lj_emit_arm64.h` é idêntico ao `v2.1`
  (`b82d612`), `src/lj_asm.c` difere em onze linhas que não tocam `ra_dest`
  (o encaixe dos back-ends de RISC-V e s390x), e o `ra_dest()` do fork é o do
  upstream — ou seja, o `v2.1` em arm64 tem o mesmo furo. A correção é deste fork
  e é candidata a relato no #1564.

**Reabrir** se (a) o custo em código medido de laço real mostrar que perder a
derivação de um registrador escrevido importa (hoje o preço é uma instrução a
mais na materialização daquela constante, e a sonda 1564 mede 564 bytes de mcode
antes e depois); ou (b) aparecer um caso em que a base da derivação é um
registrador **escrito por uma instrução do mesmo IR depois de `emit_kdelta()`** —
o `hazard` cobre a ordem inversa, que é a dos handlers de hoje (destino primeiro),
e um handler novo que inverta a ordem precisaria de outro aviso.

## ADR-058 — No arm64, carga inteira que um uso em ponto flutuante pegou sem CONV é convertida, não codificada com registrador de FPR

**Contexto.** O DEBT-061 (upstream #1562) é resultado que derruba o processo: um
traço de laço no arm64 tem uma palavra que não é instrução válida e o `SIGILL`
vem quando ela executa. A palavra é sempre a mesma, `0xeb6b827f`, no traço 2,
a +1132 de 1580 bytes.

**Diagnóstico.** A etapa 28 tinha varrido o mcode procurando a palavra depois de
cada `asm_ir()` e não a encontrou, o que apontava para a cabeça e a cauda do
traço. A etapa 29 mostrou que a varredura é que estava cega: `lj_asm_trace()`
remonta o traço quando o IR cresce, e o mapa de faixas por IR ficava no passe
anterior ao que emitiu o código final. Varrendo o bloco já remendado
(`T->mcode .. T->mcode + T->szmcode`, depois de `asm_tail_fixup()` e
`asm_mcode_fixup()`) **e** anotando o IR no ponto da emissão, a palavra sai com
dono:

```
EMITNM curins=105 op=66 ai=eb40801f rn=19 rm=43 w=eb6b827f
AHUV   ref=105 op=66 t=147 type=19 isint=1 dest=43 tmp=43
```

`op=66` é `IR_ALOAD`, `ai=eb40801f` é `A64I_CMPx | A64F_SH(A64SH_LSR, 32)` — a
guarda de tipo de `asm_ahuvload()` — e `rm=43` é `d11`, um registrador de ponto
flutuante. O `ALOAD` é de tipo `IRT_INT`, mas o uso em FP da cópia que veio
depois do LOOP o alocou numa FPR; o `CONV` `num.int` que existia antes do LOOP
não veio junto (DEBT-067). `A64F_M(m)` é `(m << 16)` sem máscara: o 43 precisa de
seis bits, e o sexto cai no **bit 21** da palavra, que separa a forma estendida da
forma com deslocamento. Sai `cmp x19, x11, lsr #32` com o bit 21 ligado —
codificação não alocada — e o `mov w11, w11` do caminho vira `mvn w11, w11`.

**Decisão.** O `asm_ahuvload()` passa a olhar onde o destino está, não só o tipo:
se o tipo é `num`, o caminho é o de sempre (carga em GPR de rascunho e `FMOV`
para a FPR); se o tipo exige GPR e o destino está numa FPR, o valor só pode ser
inteiro — a carga vai para um GPR de rascunho e a FPR recebe `FCVT_F64_S32`, que
é exatamente a conversão que o IR não trouxe. Para `addr`, `nil` e `pri` num
registrador de FPR o traço é abortado com `LJ_TRERR_BADRA`, em vez de emitir
palavra não alocada. O `rset_clear()` que monta o conjunto de rascunho passa a
usar `dest & 31`, porque `1u << 43` é deslocamento indefinido em C e o que ele
fazia era limpar um GPR qualquer.

**Consequências.**
* A sonda 1562 sai `PASS` em 400 rodadas, em quatro execuções seguidas, num build
  arm64 musl estático sob qemu-aarch64; antes a mesma sonda reprovava com `1
  palavra(s) invalida(s)`, e o binário anterior (guardado para a contraprova)
  continua reprovando. As quatro execuções cobrem rodadas de primeira falha de
  18 a 284 na etapa 28, então o `PASS` não é de uma rodada de sorte.
* O caso `test/cases/regression/22_arm64_int_aload_fp.lua` falha no binário sem a
  correção (`1 palavra inválida` numa das traces formadas) e passa com ela, nas
  duas variantes do runner. O caso tem dois oráculos: a varredura de todas as
  traces formadas e a comparação do programa do relato compilado contra
  interpretado (14 chamadas, 200 rodadas, cada valor comparado).
* O valor sai **certo**, não só a instrução válida: a conversão `int` → `num` é a
  que o IR pedia e não trazia. No x86-64 o mesmo programa, compilado contra
  interpretado, 300 rodadas, dá **0 divergências** — o defeito visível é do
  arm64.
* O IR continua mal tipado: a raiz é a cópia de slot depois do LOOP sem o `CONV`,
  e isso fica no DEBT-067 com sonda própria. Esta ADR é a defesa do back-end, e
  vale para qualquer trace que chegue torta.
* O defeito **é do upstream**: `src/lj_asm_arm64.h` do `v2.1` (`b82d612`) tem o
  mesmo `tmp = irt_isnum(ir->t) ? … : dest`, sem olhar onde o destino está. A
  correção é deste fork e é candidata a relato no #1562, junto com o DEBT-067.

**Estado na etapa 34: a condição (a) do "reabrir" foi cumprida e a defesa está
sem uso.** O DEBT-067 foi corrigido na origem — a causa não era a cópia de slot
do gravador, era o `loop_unroll()` reemitindo `num` sobre um operando `int`
substituído — e depois da correção a sonda `1562ir` fica vazia nos cinco alvos
com JIT (arm64 266 traços, arm 289, riscv64 295, ppc 285, loongarch64 293), agora
como **gate** do `make upstream-gate`. Nenhuma trace chega torta ao assembler
nesta árvore, então `asm_ahuvload()` não tem o que defender. A defesa **fica no
código**, de propósito: é a rede que transforma o defeito em conversão em vez de
`signal 11`, custa uma comparação de tipo no caminho da carga e não muda o
código gerado quando o par já está coerente. Sai só com uma rodada medida que
mostre que ela nunca é tomada; e continua valendo a condição (b) abaixo.

**Reabrir** se (a) a defesa passar a ser tomada em alguma trace (basta a sonda
voltar a acusar forma torta), sinal de que outra passagem voltou a emitir par
que mente sobre si mesmo; ou (b) aparecer
outro IR inteiro alocado em FPR por um uso em FP — aí a defesa tem de subir para
o ponto comum (`ra_alloc1()` com `allow` de FPR e tipo de GPR), não ficar só na
carga com guarda de tipo.

## ADR-059 — A cópia de struct que a ABI passa por referência é ancorada na pilha da chamada

**Contexto.** O DEBT-063 (upstream #1565) é corrupção de dados: nas convenções
que passam struct por referência — arm64 SysV, Windows x64, ppc, RISC-V 64 e
s390x — `ccall_set_args()` (`src/lj_ccall.c`) fazia

```c
rp = cdataptr(lj_cdata_new(cts, did, sz));
```

e essa cópia **não tem referência de lugar nenhum**: não está na pilha de
valores, não está em tabela, não é campo de outro objeto. Se o chamado reentrar
no Lua e o GC rodar, ela é coletada enquanto o C ainda a lê. Medido no arm64
local: **100 de 100** chamadas veem o argumento mudar.

**A estimativa, antes do código.** `docs/audit/debt063-estimate.md` mediu as
duas opções que o dono pediu — âncora no `lua_State` contra âncora na pilha da
chamada — e a decisão foi tomada com número, não com preferência:

| | campo no `lua_State` | pilha da chamada |
|---|---|---|
| custo fixo | +8 B por thread (128 → 136 B) | 0 |
| escritas por argumento por referência | 3 | 2 |
| chamada aninhada | **não** atende com campo único | atende |
| erro no meio | âncora vaza até a próxima chamada | o `longjmp` leva a âncora |

As três medições que o dono exigiu antes da ADR estão no §7 da estimativa e
resumidas aqui:

1. **margem real de pilha** — no ponto de `ccall_set_args()`, medida com
   `maxstack - top`: x86-64 com 3 structs de 64 B dá 77 slots com 0 frames Lua,
   65 com 1, **25 com 10**, 207 com 50 e 63 com 200; `small3` dá 863 e 63. No
   arm64 com uma struct por referência: 63 (a struct de 64 B vira ponteiro,
   `rp=1`), 53 dentro de 0 frames, 127 com 10 e 195 com 50. O **mínimo medido é
   25 slots** e a garantia de projeto é `LJ_STACK_EXTRA` = 8, então reservar
   `nargs + 1` slots antes do laço cobre o caso real e o pior caso declarado.
2. **tempo** — arm64 sob qemu, melhor de 5 execuções de 200 000 chamadas, antes
   e depois: **782–784 ns** contra **792–799 ns** por chamada, ou seja ~1,3%,
   dentro do ruído de uma das execuções (uma deu 644 ns). A primeira versão da
   correção media +68 ns e o custo não era do mecanismo: era `ctype_rawchild()`
   no caminho quente de `lj_ccall_func()`; trocado por um parâmetro de saída de
   `ccall_set_args()`, o acréscimo sumiu.
3. **chamada aninhada** — o caso que separa as duas opções: o callback faz
   **outra** chamada FFI com struct por referência, então duas cópias vivem ao
   mesmo tempo. Antes: **100 de 100 externas** mudaram e 0 de 100 internas (a de
   dentro, alocada depois, é quem sobrevive). Depois: 0 e 0.

**Decisão.** A cópia é ancorada na pilha de valores do Lua, com o mecanismo que
a struct de **resultado** já usava duas telas acima (`setcdataV(L, L->top++, cd)`
em "Preallocate cdata object and anchor it after arguments"):

* `ccall_refcopy()` (`src/lj_ccall.c`) aloca a cópia e a empurra, e as oito
  ocorrências de `rp = cdataptr(lj_cdata_new(cts, did, sz))` — cinco convenções —
  passam a chamá-la;
* `ccall_set_args()` reserva `nargs + 1` slots com `lj_state_checkstack()`
  **antes** de capturar `top`, porque a reserva pode mover a pilha;
* `lj_ccall_func()` guarda `otop` (o slot do resultado), e no fim restaura
  `L->top = otop + (pushed ? 1 : 0)`, de modo que as âncoras saem da pilha e só
  o resultado fica;
* `ccall_get_results()` recebe o slot do resultado (`retv`) em vez de usar
  `L->top-1`, que passaria a ser a última cópia.

**Consequências.**
* A sonda 1565 passa no arm64 local (0 de 100) e a nova `1565n` — duas cópias
  vivas — também (0 externas, 0 internas). As duas entram no `GATE` do
  `run.sh`, junto com a 1562, que faltava lá desde a etapa 29 (`GATE="1551 1560
  1562 1563 1564 1565 1565n"`), e o gate passou a compilar a biblioteca da 1565
  também no modo `--gate`: antes ele pulava a sonda por não compilar, o que
  fazia o gate não provar nada.
* O x86-64 SysV não muda de comportamento: ele não passa struct por referência
  (copia para `cc->stack`), então nenhuma cópia nova aparece. Suíte local:
  **834 execuções, 826 verdes, 8 pulos**.
* O custo por chamada com struct por referência fica no ruído (medição 2), e o
  custo fixo por thread é zero.
* A opção do campo no `lua_State` fica **recusada** com prova: ela não
  atenderia a medição 3 e vazaria no erro.
* O defeito **é do upstream**: o `ccall_set_args()` do `v2.1` (`b82d612`) tem a
  mesma alocação sem âncora. A correção é deste fork e é candidata a relato no
  #1565; o Windows x64 fica declarado sem verificação (não há runner).

**Reabrir** se (a) aparecer um caminho que empurre mais de `nargs` slots em
`ccall_set_args()` (a reserva é calculada com o número de argumentos); ou (b) a
medição em hardware real de uma chamada com struct por referência mostrar custo
acima do ruído — aí a variante do buffer no `CCallState` (o caminho do x64
SysV, §4 do documento de estimativa) entra como otimização, com o teto de
tamanho declarado.

## ADR-060 — O porte LoongArch64 entra adaptado, com nove divergências declaradas

**Contexto.** O item 12c da fila é o porte de LoongArch64 a partir do pull
request upstream **#875** (Xiaolin Zhao, 20 commits, 24 arquivos, +9 602/−17,
base `e1339aed` de 2022-07-27, fechado sem merge em 2022-09-03). A regra de
importação é a da **ADR-054**: só a série do porte, nada do histórico nem de
commits vizinhos. Medido antes de portar: contra esta árvore, 7 arquivos novos
aplicam direto, 12 dos 17 modificados aplicam limpos e **5 conflitavam**
(`Makefile`, `lj_ccall.c`, `lj_jit.h`, `lj_target.h`, `lj_trace.c`) — o upstream
mudou entre 2022 e hoje na convenção de chamada do RISC-V, no enum de constantes
por alvo e na lista de módulos do `jit/`. Além disso, o código-alvo cresceu: o
`buildvm` de hoje exige opcodes, e o C de hoje referencia símbolos do VM, que o
dasc de 2022 não define.

**Decisão.** O porte entra **adaptado**, e o que foi escrito aqui é declarado,
arquivo por arquivo, em [`11-loongarch64-port.md`](11-loongarch64-port.md) §2:

1. **Oito opcodes novos** (`BC_BNOT`, `BC_BAND`, `BC_BOR`, `BC_BXOR`, `BC_BSHL`,
   `BC_BSHR`, `BC_BSAR`, `BC_TBC`) e os três `BC_IDIV*`, escritos com os padrões
   que o RISC-V já usa — inclusive o caminho de metamétodo da divisão de piso,
   que não tem caminho rápido inteiro em arquitetura nenhuma deste fork.
2. **Quatro funções do VM** (`lj_vm_num2int_check`, `lj_vm_num2i64`,
   `lj_vm_num2u64`, `lj_vm_tobit`). O `num2u64` é o único com semântica
   reescrita: o alvo **não tem** conversão `double → uint64`; de 2^63 para cima
   o código subtrai 2^63, converte com sinal e liga o bit 63.
3. **Duas assinaturas de hoje** (`asm_tail_prep(as, lnk)`,
   `asm_head_side_base(as, irp) → Reg`), com o `lnk` declarado sem efeito porque
   a saída cabe sempre num `B` de 26 bits.
4. **`ccall_classify_struct()` movida** para antes de `ccall_set_args()`, que é
   onde as macros a expandem.
5. **`__builtin___clear_cache`** em `lj_mcode_sync` para o alvo, porque a
   `__clear_cache()` da libgcc não é declarada por todo toolchain.
6. **A checagem do ABI `lp64d`** passa a aceitar as duas formas que os
   toolchains usam (`_LOONGARCH_SIM == _ABILP64` no GCC,
   `__loongarch_lp64 && __loongarch_double_float` no clang) e a rejeitar só o
   que for declarado diferente.
7. **`LUAJIT_ARCH_LOONGARCH64` = 10**, porque 8 e 9 já são RISC-V e s390x neste
   fork; a numeração do PR colidiria.
8. **A entrada da matriz** é a única em `debian:trixie`: o cross compiler
   entrou no archive depois do bookworm. O `container` do job passou a vir da
   matriz.
9. **Nada do código das arquiteturas existentes foi estreitado**: as guardas
   `#if` que mudaram foram ampliadas, e as 26 linhas removidas do `HEAD` neste
   porte são todas guardas reescritas.

**Consequências.**
* A prova local é de **construção** e está declarada nesse escopo: ELF64
  `Machine: LoongArch` gerado por cross build com `zig`, e a VM do alvo montada
  no x86-64 pelo alvo novo `make la64vm` (3 338 linhas de `lj_vm.S`), agora parte
  do `compat`. x86-64 segue em **834/826/0/8**, `make ffiabi` 16/16, e
  `rv64vm`/`s390xvm` continuam montando.
* A prova de **execução** — a suíte sob `qemu-loongarch64` e a sonda de ABI com
  struct por valor — é do CI, e o item não fecha sem ela.
* O alvo entra com JIT e FFI, `jit_cpudetect()` no caso "sem features
  opcionais" (comentado, não omitido), e `BC_IDIV*` sem caminho rápido.
* O que fica aberto: Windows x64 (sem runner), Lasx/LSX (não usados), e a
  promoção de `refs/tags/v2.1-compat55` — que só acontece na release.

**Reabrir** se (a) o upstream mesclar um porte de LoongArch64 diferente, com
numeração e convenções próprias — aí a comparação é commit a commit contra os 20
daqui; ou (b) o CI mostrar que o caminho da divisão de piso, o `num2u64` escrito
à mão ou os oito opcodes novos divergem do interpretador.

## ADR-061 — `__gc` em tabelas entra ligado por padrão, adaptado ao fork e com o custo do recorder medido (DEBT-033/DEBT-078)

**Contexto.** O patch anexado `luajit-b82d612-tabgc.patch.txt` foi escrito
contra `b82d612` do LuaJIT original, não contra este fork. Apliqué-lo
mecanicamente destruiria a superfície de compatibilidade construída até aqui
(oito backends, o harness de features e o recorder JIT). O patch também
declarava quatro lacunas: validação apenas em x86-64, ordem global entre
userdata e tabelas não demonstrada, custo do recorder sem `__gc` não medido e
ausência de AddressSanitizer. Na etapa 36 (release `0.0.30`) a integração
entrou **atrás de `LUAJIT_ENABLE_TABGC`, desligada por padrão**, para que o
dono decidisse a semântica com as quatro lacunas fechadas por medição. Na
rodada seguinte o dono decidiu **ligar `__gc` em tabelas por padrão**, mantendo
a flag de desligamento para quem precisar do pin de 5.1 (DEBT-033).

**Decisão.**
1. **Default ligado, com saída explícita:** `LJ_TABGC` em `src/lj_arch.h` é
   `#if defined(LUAJIT_DISABLE_TABGC) → 0 #else → 1`. `LUAJIT_ENABLE_TABGC`
   permanece aceito como sinônimo de ligação explícita. A semântica padrão
   passa a ser a da Lua 5.2+ (`__gc` em tabelas); a de 5.1 (somente userdata e
   cdata, `BEHAVIOUR-PIN(5.2)`) continua disponível compilando com
   `XCFLAGS=-DLUAJIT_DISABLE_TABGC`, e o pin correspondente do harness
   (`not_tabgc`) é pulado com motivo nomeado no build padrão. A linha da matriz
   `LUA52-GC-TABLE` passa de `ABSENT` a `OK` (61 → 62 OK).
2. **Nenhuma aplicação mecânica:** cada ponto de integração foi reescrito para
   as macros e o harness deste fork. Onde o patch original substituía o fast
   path inteiro de `setmetatable` nos `.dasc`, aqui x64 e x86 receberam só o
   teste de `nomm`/`MM_gc` e os outros oito backends foram desviados ao
   fallback C; os dez continuam montados no CI. `IRCALLDEF_TABGC` mantém a
   tabela `IRCALLDEF` inalterada somente no build `LUAJIT_DISABLE_TABGC`.
3. **Registro no recorder antes de fechar a etapa:** `recff_setmetatable()`
   emite `IRCALL_lj_gc_checkfin` antes do `FSTORE` de `tab.meta`. Uma
   experimental prova com `LJ_TRERR_NYIFFU` no recorder (JIT forçado desligado)
   foi descartada porque um laço quente de 100 tabelas registrava só 2
   finalizações; a chamada incondicional no IR registra as 100 e também
   resolve a metatabela que adquire `__gc` a meio do laço (50 de 100). Em
   `src/lj_ffrecord.c` a chamada é protegida por `if (!tref_isnil(mt))`:
   emitir `IRCALL_lj_gc_checkfin` com `mt = TREF_NIL` deixava `args[2] = 0` em
   `asm_collectargs` e derrubava `cases/regression/06_jit.lua` em ASan dentro
   de `asm_gencall` (`src/lj_asm_x86.h:624`), porque `lj_gc_checkfin` já
   retorna cedo para metatabela nula.
4. **Lacunas do autor fechadas por medição, não por afirmação:** ordem global
   medida em `tabgc-close-ud.c` (`0:ud-B 1:ud-A 2:tab-C 3:tab-B 4:tab-A`:
   userdata primeiro, tabelas depois em ordem inversa); custo do recorder sem
   `__gc` medido em 2 000 000 de `setmetatable({}, mt)` traced: **0,056 s /
   0,057 s (28–29 ns/iter)** no default ligado contra **0,001 s × 2** em
   `LUAJIT_DISABLE_TABGC` — custo aceite, declarado nas notas da `0.0.31`, da
   chamada incondicional que mantém o caso de metatabela dinâmica correto;
   AddressSanitizer estendido aos oráculos C via `TABGC_ORACLE_LDFLAGS`
   (`make asan` roda `tabgcprobe` instrumentado); segunda arquitetura (arm64
   nativo) no `multiarch.yml` com o default ligado.

**Consequências.** No default ligado a suíte fecha **844/834/0/10** (os 2
skips do pin de 5.1, nomeados por `not_tabgc`, e 8 de alvos ausentes neste
host), `make tabgcprobe` passa 2/2 no caso Lua e nos dois oráculos C, em
x86-64 e arm64, incluindo ASAN. Com `LUAJIT_DISABLE_TABGC` a suíte fecha
844/834/0/10 (os 2 skips nomeiam a flag removida). Os `GCState` novos
(`tabfin`, `nreg`, `npend`, `fincap`, `closing`) passam a existir em toda build
de release, e toda `setmetatable` traceada paga ~28–29 ns/iter mesmo sem
`__gc`. O caso `test/cases/regression/23_tabgc_default.lua` leva a prova de
ordem inversa e laço quente para a suíte de todas as arquiteturas.

**Reabrir** se o custo de ~28 ns por `setmetatable` traced se tornar
inaceitável (aí otimizar com guarda de `nomm` sem quebrar a metatabela
dinâmica), se outra arquitetura da matriz falhar ao compilar
`IRCALL_lj_gc_checkfin`, ou se o dono voltar ao pin de 5.1 por default.

## ADR-062 — A branch padrão do GitHub passa a apontar para o código corrente de `v2.1-compat55`

**Contexto.** Pela ADR-053, `refs/heads/v2.1-compat55` ficou parada em
`1ef0c0d` (índice da `0.0.22`) porque a sessão de agente escrevia só na própria
branch de trabalho e a referência publicada era a tag móvel
`refs/tags/v2.1-compat55`. O dono decidiu atualizar a branch padrão do
repositório: `gh api repos/mikhail-miguel/LuaJIT` e
`git ls-remote --symref origin HEAD` já devolviam `default_branch =
v2.1-compat55` / `ref: refs/heads/v2.1-compat55`, mas o conteúdo dessa branch
estava atrasado em relação às releases `0.0.23`…`0.0.30`.

**Decisão.**
1. Avançar `refs/heads/v2.1-compat55` até o commit final da rodada que liga
   `__gc` em tabelas por padrão, **sem tocar em `refs/heads/v2.1`** (permanece
   `b82d612`, base herdada do upstream).
2. A tag móvel `refs/tags/v2.1-compat55` avança **depois** do run verde da
   release `0.0.31`, com `--force-with-lease`, pelo mesmo precedente das
   `0.0.24`, `0.0.25` e `0.0.28`: `LUA52-GC-TABLE` saiu de `ABSENT` para `OK`,
   degrau de compatibilidade e não mera correção.
3. Fica registrado no repositório o passo manual de conferência/troca caso a
   sessão não tenha permissão de admin: **Settings → General → Default branch →
   `v2.1-compat55` → Update**, ou
   `gh api -X PATCH repos/mikhail-miguel/LuaJIT -f default_branch=v2.1-compat55`.

**Consequências.** Quem abrir a página do repositório ou clonar sem `--branch`
recebe o código corrente do fork, no mesmo commit da release `0.0.31`. Toda referência é medida por `git ls-remote` no fechamento e declarada nas notas
e em `03-state.md`, em particular `refs/heads/v2.1` intocada em `b82d612`.


## ADR-063 — `_ENV` lexical opt-in por chunk

**Status:** aceito para implementação; integração ainda em revisão no PR #3.

**Contexto.** ADR-034 havia mantido `_ENV` fora do escopo para preservar o modelo 5.1. O proprietário autorizou explicitamente reconsiderar essa decisão, com a exigência de não alterar o comportamento de chunks legados e de manter `setfenv`.

**Decisão.** Introduzir o modificador `E` no argumento `mode` dos carregadores de código-fonte. `tE` cria `_ENV` como primeira upvalue do chunk, resolve identificadores livres por indexação lexical, respeita `local _ENV` e preserva a validação de `global` contextual e `<const>`. Chunks sem `E` mantêm o modelo 5.1. `load`, `loadfile`, `loadstring` e as APIs C que aceitam modo encaminham o ambiente conforme a interface disponível. O recorder reutiliza `UGET` e operações de tabela existentes; não são necessários novos opcodes nem alterações em `vm_*.dasc`.

**Compatibilidade.** `setfenv` continua operando sobre o ambiente tradicional da função e não reescreve a upvalue lexical de chunks `tE`. O modificador `E` é recusado para entrada binária: o formato atual não identifica de modo inequívoco a upvalue ambiental. A matriz mantém `LUA52-ENV` como `PARTIAL`.

**Adaptações.** A [proposta de Yun Feng (Cloud Wu), 25/10/2012](https://blog.codingnow.com/2012/10/luajit_20_lua_52_env.html)
para LuaJIT 2.0 beta 11 orienta a criação da primeira upvalue do chunk.
Aqui a escolha é por fonte (`E`), independente de `LUAJIT_ENABLE_LUA52COMPAT`.
A busca lexical respeita sombreamento e capturas. O modelo 5.1 com `setfenv`
continua padrão. Recusamos bytecode com `E` e a serialização de todos os
protótipos dessa origem, inclusive filhos sem upvalues e dumps sem depuração.
`string.dump` devolve `nil, erro`. Nenhuma upvalue legada é preenchida por
inferência. [Auditoria e reprodução](../audit/env-per-chunk.md).

**Validação exigida.** Sombreamento, closures, ambientes explícitos e padrão, `global` estrito e `<const>`, `setfenv` em chunks legados, `loadstring`, `loadfile`, função leitora, FFI, laço quente compilado pelo JIT, suíte completa, variantes de flags e alvos multiarch. Não mesclar antes de todos os gates passarem.

## ADR-064 — Limites dos contratos aditivos após a revisão de 6e11e70d

**Decisão.** Em 5.1, preservar a superfície pública e os efeitos observáveis
que os testes de regressão fixam. A identificação abaixo omite o prefixo
LUA e a versão quando indicada pelo grupo. Esta decisão complementa as ADRs
011, 019, 038 e 045 e substitui a antiga restrição de NUL do DEBT-013.

* 5.2: UNPACK-INDEX segue __index como 5.3 e USERVALUE-ANY aceita qualquer
  valor como 5.3+. TABLE-UNPACK conserva o limite bruto. GETLOCAL-VARARG
  preserva nil na chamada de cauda com parâmetros fixos. COLLECTGC-OPTS
  devolve o modo incremental efetivo.
* 5.3: REMOVED-ALIASES conserva os nomes legados. MATH-RANDOM aceita
  random(0) como extensão de 5.4. BITOPS mantém as regras de 32 bits da
  biblioteca bit. TABLE-MOVE preserva acesso bruto, sem novos efeitos de
  metamétodos. IPARIS-INDEX preserva zero resultados no término. MATH-TYPE,
  MATH-FLOOR-INT e STRING-PACK têm limites de representação em double.
* 5.4: RANDOM-INT herda esse limite. GC-GENERATIONAL aceita a opção, mas
  continua incremental. CLOSE não permite yield no fechamento. CORO-CLOSE
  e LUA54API-RESETTHREAD executam o fechamento no chamador. O reset da
  própria thread em execução é recusado.
* 5.5: GLOBAL-KW mantém a recusa de declaração duplicada na compilação e
  admite declarar nome já existente. CALL-CHAIN mantém a passagem de
  argumentos aos chamáveis intermediários do fork.

**Consequências.** Os vinte itens continuam classificados como desvios.
Limites numéricos e semânticas ausentes não são extensões. Alterar aridade,
metamétodos, frames ou modelo numérico requer nova decisão e diferencial.
O padrão UTF-8 usa %z para NUL e preserva os bytes iniciais C2–FD da 5.4.9.
O texto difere da referência. O contrato testado é percorrer caracteres,
não validar sequências malformadas.

## ADR-065 — revisão dos portes e contratos de execução em eb87093c

Estado: procedimento de manutenção aplicado. Mudanças de semântica aguardam
o dono. Execute `test/tools/audit/decisions.lua` separadamente em cada VM.
A declaração inicializa x com 7 em ambientes isolados. As colunas identificam
o valor prévio. Os sinais são medidos pelo recíproco de zero.

| VM | nil | false | 2 | floor(-0.0), ceil(-0.5), floor(0.5) | callback |
|---|---|---|---|---|---|
| Lua 5.3.6 | sintaxe | sintaxe | sintaxe | + + + | sem ffi |
| Lua 5.4.9 | sintaxe | sintaxe | sintaxe | + + + | sem ffi |
| Lua 5.5.1 | escreve | recusa | recusa | + + + | sem ffi |
| fork x86-64 padrão | escreve | escreve | escreve | - - + | 41 → 42 |

* DEBT-051. Manter a sobrescrita (ADR-064) ou verificar em execução
  antes de escrever. Recomenda-se oferecer a segunda opção somente em
  modo explícito após decisão. Um teste de veracidade aceitaria false
  indevidamente. Uma rejeição no parser não conhece o ambiente da chamada.
* DEBT-064. Congelar, importar automaticamente ou revisar a cada release.
  Adotamos a revisão manual, sem importar mudanças automaticamente.
  Antes de cada release, execute `sh test/tools/audit/rv64_review.sh`.
  O script compara a ponta de plctlab/LuaJIT, riscv64-v2.1-branch, com o
  último commit revisado, inclusive o README não importado. Em caso de
  avanço, examine o log e o diff, registre quais mudanças foram portadas
  ou dispensadas e revise conflitos de ABI, bytecodes e DynASM. Histórico
  divergente requer reconstruir a proveniência. Só avance a referência
  após revisão, `make rv64vm`, suíte e ffiabi verdes em riscv64 no CI.
  Nesta rodada a ponta permaneceu em 2c509ee6. Um avanço sintético de
  um commit em clone descartável produziu status 1, como esperado.
  As referências PUC não têm este backend. O teste sob QEMU não mede
  desempenho físico.
* DEBT-065. Preservar o erro específico ou implementar trampolim C para
  Lua no s390x. Recomenda-se manter a recusa até haver aprovação e prova
  de ABI com argumentos mistos, registradores preservados, retorno,
  reentrada e liberação. As três referências não oferecem a FFI do LuaJIT.
  A sonda chama um ponteiro no fork e verifica o erro no alvo sem suporte.
  Não contabilizar essa recusa como callback executado.
* DEBT-066. Preservar o resultado do modo numérico ou uniformizar o sinal
  alterando a VM e o recorder. Recomenda-se preservar a conversão atual
  até decisão. A sonda `round_zero.c` no job 163877414796 demonstrou
  helper negativo e retorno inteiro positivo em s390x. A mudança isolada
  em FIDBRA não resolveria a conversão posterior. O x86-64 padrão diverge
  das três referências. Não generalizar para multiplicação.

Os 20 desvios da ADR-064 ficam inalterados. A mudança de aridade no término
de ipairs seria observável com select. Adotar __len ou __index em operações
brutas pode executar código do usuário. Alterar o contexto de fechamento
muda a identidade da corrotina. Nenhuma dessas alterações é transparente.
