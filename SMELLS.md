# Detecção de code smells de Elixir neste fork do Credo

Este fork (branch `smells`, base Credo v1.7.19) adiciona ao Credo uma categoria
de issues, **`:smell`**, com checks que implementam estratégias de detecção
(Marinescu, 2004) para os code smells do catálogo de Vegi & Valente. As
estratégias partem do documento *Revisão das estratégias de detecção de code
smells em Elixir*: cada regra combina **métricas** comparadas com limiares
(`LOW`, `MID`, `HIGH`) e **predicados** sobre a AST, com `∧`, `∨` e `¬`.

**Critério de projeto: regras enxutas.** Cada regra usa no máximo três
métricas ou predicados, como as estratégias clássicas de Lanza & Marinescu
(God Class, Feature Envy e Brain Method usam 3 ou 4). A revisão propõe mais
itens por smell; só entra na regra o que muda o resultado no ExSmell-Gold
(verificado tirando um item por vez). Os itens descartados ficam como
hipóteses para a avaliação em código real.

## Organização

```
lib/credo/smell/
  ast.ex            helpers genéricos de AST (percurso com ancestrais, cabeça × corpo de def, LOC, módulos aninhados...)
  measure.ex        behaviour comum: Credo.Smell.Metric e Credo.Smell.Predicate
  metric/*.ex       uma métrica por arquivo
  predicate/*.ex    um predicado por arquivo (inclui os das regras base do grupo, com índice ₀)
  strategy.ex       composição ∧/∨/¬, limiares simbólicos, avaliação com o valor de cada medida
  check.ex          `use Credo.Smell.Check`: monta um check do Credo a partir das estratégias
  project.ex        fatos do projeto (mix.exs: app, namespace) e índice entre arquivos (módulos, funções com raise)
  app_env.ex, flow.ex, options.ex, map_access.ex, migration.ex, ...  fatos compartilhados por várias medidas
  unit.ex           a unidade avaliada (cláusula de função, with, chamada, módulo, defmacro...)
  eval_task.ex      mix credo.smells.eval
lib/credo/check/smell/
  low_level/        smells de low-level concerns
  design/           smells design-related
  traditional/      (próximos lotes)
```

Cada métrica e predicado declara a **sigla**, o **nome**, a **origem**
(`:traditional`, `:group` ou `:new`, como nas tabelas da revisão) e a
**granularidade**, e documenta no `@moduledoc` como é calculado. Assim uma
medida criada para um smell pode ser reutilizada por outro (por exemplo, `ENV`
serve a *Compile-time Global Configuration* e a *Using App Configuration for
Libraries*).

Um check declara as estratégias e as unidades que avalia:

```elixir
defmodule Credo.Check.Smell.LowLevel.ComplexBranching do
  use Credo.Smell.Check,
    smell: "Complex Branching",
    catalog: :low_level_concerns,
    gold: "complex_branching",          # pasta do smell no ExSmell-Gold
    granularity: :function_clause,
    default_strategy: :refined,
    thresholds: [loc: [high: 33], cc: [high: 8], mba: [mid: 4]]

  def strategies do
    loc_cc = [metric(LinesOfCode, :>=, :high), metric(CyclomaticComplexity, :>=, :high)]

    [
      base: all(loc_cc),                                        # regra do grupo
      refined: all(loc_cc ++ [metric(MaxBranchArms, :>=, :mid)])
    ]
  end

  def units(source_file, project, params), do: ...
end
```

Parâmetros que todo check de smell aceita no `.credo.exs`:

| Parâmetro | Uso |
|---|---|
| `strategy` | `:refined` (padrão) ou `:base` (regra original do grupo) |
| `thresholds` | limiares por métrica, mesclados aos padrões: `[loc: [high: 40]]` |
| `debug_values` | `true` acrescenta à mensagem o valor de cada métrica e predicado |

## Uso

Os checks de smell estão habilitados na configuração padrão. Num projeto que
usa o fork:

```sh
mix credo --only smell
mix credo --only smell --strict
```

Para escolher outra estratégia ou outros limiares, no `.credo.exs`:

```elixir
{Credo.Check.Smell.LowLevel.ComplexBranching, [strategy: :base, thresholds: [loc: [high: 40]]]}
```

## Avaliação no ExSmell-Gold

Os resultados da versão atual ficam em **`RESULTS.md`** e o histórico de todas
as rodadas em **`results_history.csv`** (uma linha por smell e estratégia, com
data e commit). A cada mudança nas regras: commit do código, depois

```sh
mix credo.smells.eval --dataset ../elixir-code-smells-detection/ExSmell-Gold-main \
  --markdown RESULTS.md --history results_history.csv
```

e commit dos dois arquivos. O `git diff` do `RESULTS.md` mostra o efeito da
mudança; o CSV permite comparar qualquer par de versões. Se o código avaliado
tiver mudanças não commitadas, o commit aparece como `<hash>-dirty`.

### Como os números são calculados

Contagem **por arquivo** (um arquivo com vários avisos conta uma vez; não se
verifica se o aviso cai na linha do smell):

| Medida | Definição |
|---|---|
| TP | positivos do smell (pasta dele no ExSmell-Gold) em que o check dispara pelo menos uma vez |
| FN | positivos em que não dispara |
| FP | exemplos `smell_free` em que dispara |
| Recall | TP / (TP + FN) |
| Precisão | TP / (TP + FP) |
| F1 | 2 × precisão × recall / (precisão + recall) |
| Cross-FP | disparos nos exemplos dos outros smells; informativo, pois um exemplo pode conter mais de um smell |
| Prec(all) | TP / (TP + FP + cross-FP) |

A precisão depende da proporção do dataset (50 positivos contra 1.696
negativos) e não se transfere diretamente para código real.

### Limiares a calibrar

| Métrica | Smell | Limiar | Origem do valor |
|---|---|---|---|
| LOC | Complex Branching | HIGH = 33 | Fontana (20 repositórios) |
| CC | Complex Branching | HIGH = 8 | Fontana (20 repositórios) |
| CEC | Complex else | HIGH = 5 | Fontana (20 repositórios) |
| MBA | Complex Branching | MID = 4 | **valor inicial** |
| NES | Complex else | MID = 2 | **valor inicial** |
| NDK | Accessing Non-Existent Fields | MID = 2 | **valor inicial** |
| NRS | Alternative Return Types | MID = 2 | **valor inicial** |
| NUS | Working with Invalid Data | MID = 2 | **valor inicial** |
| NCL | Modules with Identical Names (só base) | MID = 2 | grupo |
| CXC | Complex Extractions in Clauses | MID = 10 | **ajustado ao benchmark** |
| PHR | Code Organization by Process | HIGH = 0,8 | **valor inicial** |
| QS | Large Code Generation by Macros | MID = 150 | **valor inicial** (insensível entre 50 e 200) |
| ILQ | Large Code Generation by Macros | LOW = 1 | mínimo (há lógica ou não) |
| MCS | Unrelated Multi-Clause Function | MID = 10 | **ajustado ao benchmark** (8 a 13 dão o mesmo resultado) |
| ADA | Agent Obsession | MID = 2 | revisão |
| NTY | Unrelated Multi-Clause Function | MID = 2 | revisão |

Outros comandos:

```sh
mix credo.smells.eval --dataset ../elixir-code-smells-detection/ExSmell-Gold-main
mix credo.smells.eval --check ComplexElse
mix credo.smells.eval --out eval/          # um CSV por check/estratégia, uma linha por unidade
```

O task roda **todas as estratégias** de cada check e reporta, por arquivo:
TP/positivos (recall), FP nos 1.750 `smell_free`, cross-FP nos exemplos dos
outros smells (informativo), **precisão** = TP / (TP + FP) e **F1**, como a
revisão recomenda, e a precisão contando também o cross-FP. O CSV traz, para
cada unidade, o valor de cada métrica e predicado da regra, para analisar FN e
FP um a um.

> O caminho do dataset não deve ficar dentro de um projeto Mix: os predicados
> `LIB`/`NNS` procuram o `mix.exs` mais próximo do arquivo analisado.

## Lote 1: regras e resultados (ExSmell-Gold, 3.423 exemplos com sintaxe válida)

| Smell | Regra do grupo (base) | Regra refinada (padrão) |
|---|---|---|
| Complex Branching | LOC ≥ HIGH ∧ CC ≥ HIGH | LOC ≥ HIGH ∧ CC ≥ HIGH ∧ MBA ≥ MID |
| Complex else Clauses in with | CEC ≥ HIGH | CEC ≥ HIGH ∨ (NES ≥ MID ∧ LEB) |
| Dynamic Atom Creation | DAC₀ | ATC ∧ ACF ∧ ¬BND |
| Modules with Identical Names | NCL ≤ MID ∧ DIR | DUP |
| Unnecessary Macros | UM₀ | VAL ∧ ¬GEN ∧ ¬CTX |

| Smell | Base: recall / FP | Refinada: recall / FP | Refinada: precisão / F1 |
|---|---|---|---|
| Complex Branching | 50/50 / 2 | 50/50 / 0 | 100% / 100% |
| Complex else Clauses in with | 43/50 / 0 | 50/50 / 0 | 100% / 100% |
| Dynamic Atom Creation | 39/50 / 3 | 50/50 / 3 | 94,3% / 97,1% |
| Modules with Identical Names | 50/50 / 1314 | 50/50 / 0 | 100% / 100% |
| Unnecessary Macros | 2/50 / 0 | 40/50 / 0 | 100% / 88,9% |

FP contados nos 1.696 exemplos `smell_free` válidos.

### Métricas e predicados do lote 1

| Sigla | Tipo | Origem | Significado |
|---|---|---|---|
| LOC | métrica | tradicional | linhas de código efetivas da cláusula (HIGH = 33, Fontana) |
| CC | métrica | tradicional | complexidade ciclomática, a contagem do próprio Credo (HIGH = 8, Fontana) |
| MBA | métrica | nova | maior nº de braços de um `case`/`cond`/`receive`/`else` do `with` (MID = 4, valor inicial) |
| CEC | métrica | grupo | nº de cláusulas do `else` do `with` (HIGH = 5, Fontana) |
| NES | métrica | nova | formas distintas de erro no `else` (tupla pela tag; curinga ignorado) (MID = 2, valor inicial) |
| LEB | predicado | nova | alguma cláusula do `else` tem mais de uma expressão |
| ATC | predicado | nova | chamada que cria átomo a partir de valor não literal (inclui pipe e `&String.to_atom/1`) |
| ACF | predicado | nova | a chamada é função de conversão explícita (`String.to_atom`, `List.to_atom`, `:erlang.*_to_atom`) |
| BND | predicado | nova | entrada limitada: literais, `@atributo`, guarda `in`, valor derivado de átomo existente |
| DUP | predicado | nova | mesmo nome de módulo definido 2+ vezes no projeto (definições alternativas em `if`/`case` não contam) |
| VAL | predicado | nova | todo argumento da macro é usado como valor (`unquote(param)` em posição de valor) |
| GEN | predicado | nova | o `quote` injeta definições (`def`, `import`, `alias`, definição de `@atributo`...) |
| CTX | predicado | nova | o `quote` chama função sem módulo, resolvida em quem chama (ex.: `field/3` do Ecto) |
| NCL, DIR, DAC₀, UM₀ | — | grupo | usados só nas regras base, para comparação |

### Itens da revisão que ficaram fora da regra

Tirados porque não mudam o resultado no ExSmell-Gold (teste tirando um item por
vez). São hipóteses para a avaliação em código real:

| Smell | Item | Observação |
|---|---|---|
| Complex Branching | IAR, RDP | só reduzem o cross-FP (36 → 17) |
| Complex else | NFS | nenhuma mudança |
| Dynamic Atom Creation | RT (contexto de execução) | sem ele, `def unquote(String.to_atom(name))` (geração na compilação) é reportado; o benchmark não tem esse caso, mas a revisão o aponta como FP comum em código real |
| Dynamic Atom Creation | átomo interpolado, `Module.concat`, `Jason.decode(keys: :atoms)` | o benchmark rotula vários desses como limpos; o ACF os deixa de fora |
| Modules with Identical Names | LIB ∧ NNS ∧ NCL ≤ MID | caso de biblioteca; nunca dispara no benchmark |
| Unnecessary Macros | QO, CMAN, GRD | nenhuma mudança |
| Unnecessary Macros | LAZY | reduzia o recall (40 → 36): em 4 positivos o argumento só é avaliado dentro de `fn` ou de um ramo de `if` |

### Achados sobre o benchmark (para discutir com o grupo)

- **Unnecessary Macros, exemplos 41–50:** não têm nenhum `defmacro`; só fazem
  `require` do próprio módulo e chamam funções. Nenhuma regra do lado da
  definição os detecta (teto de 40/50).
- **Dynamic Atom Creation:** átomos interpolados e `keys: :atoms`, que a
  revisão considera risco, aparecem como limpos em vários exemplos.
- **Modules with Identical Names:** os 50 positivos são duplicação real do mesmo
  nome, e não "nome sem namespace".
- **Complex Branching:** todos os positivos têm MBA ≥ 9 e os 2 FP da regra base
  têm MBA = 3; qualquer MID entre 4 e 9 dá o mesmo resultado.
- **Regras base interpretadas:** `UM₀` ("só unquote simples") = o `quote` tem
  uma única chamada ou operador cujos argumentos são todos `unquote(param)`; a
  base de *Modules with Identical Names* = `NCL ≤ MID ∧ DIR`. Devem ser
  trocadas pela regra exata do grupo, se houver.

## Lote 2: regras e resultados

| Smell | Regra do grupo (base) | Regra refinada (padrão) |
|---|---|---|
| Accessing Non-Existent Map/Struct Fields | DAA₀ | NDK ≥ MID ∧ BRK ∧ ¬NIL |
| Alternative Return Types | OPT ∧ ART₀ | OPT ∧ NRS ≥ MID |
| Working with Invalid Data | WID₀ | NUS ≥ MID ∧ ¬NBD |
| Compile-time Global Configuration | ENV ∧ ATTR | ENV ∧ CT |
| Using App Configuration for Libraries | ENV ∧ ¬BOOT | ENV ∧ ¬BOOT ∧ OWN |
| Data Manipulation by Migration | MIG ∧ STR ∧ WRT₀ | MIG ∧ STR ∧ WRT |
| Using Exceptions for Control-flow | RCALL₀ ∧ SWL | RCALL ∧ SWL |

| Smell | Base: recall / FP | Refinada: recall / FP | Refinada: precisão / F1 |
|---|---|---|---|
| Accessing Non-Existent Map/Struct Fields | 0/31 / 0 | 31/31 / 19 | 62,0% / 76,5% |
| Alternative Return Types | 0/50 / 0 | 35/50 / 0 | 100% / 82,4% |
| Working with Invalid Data | 50/50 / 1100 | 40/50 / 81 | 33,1% / 46,8% |
| Compile-time Global Configuration | 50/50 / 0 | 50/50 / 0 | 100% / 100% |
| Using App Configuration for Libraries | 50/50 / 19 | 49/50 / 11 | 81,7% / 89,1% |
| Data Manipulation by Migration | 0/50 / 0 | 50/50 / 0 | 100% / 100% |
| Using Exceptions for Control-flow | 50/50 / 0 | 50/50 / 0 | 100% / 100% |

Accessing Non-Existent Map/Struct Fields tem só 31 positivos com sintaxe
válida (19 dos 50 não compilam). As regras base de *Compile-time Global
Configuration*, *Using App Configuration for Libraries* e *Using Exceptions for
Control-flow* reproduzem os resultados do plugin do grupo.

### Métricas e predicados do lote 2

| Sigla | Tipo | Origem | Significado |
|---|---|---|---|
| NDK | métrica | nova | chaves distintas lidas com acesso dinâmico sobre a mesma variável na cláusula (MID = 2, valor inicial) |
| BRK | predicado | nova | o acesso usa colchetes (`var[:key]`), não `Map.get/2` |
| NIL | predicado | nova | o acesso é o lado esquerdo de `||` (ausência tratada) |
| OPT | predicado | grupo | a função recebe opções ou flag (`\\ []`, `\\ false`, guarda `is_list`, uso em `Keyword.*`) |
| NRS | métrica | nova | formas distintas devolvidas por um desvio, em posição de retorno, cuja condição lê uma opção (MID = 2) |
| NUS | métrica | nova | parâmetros sem validação que chegam a código sensível a tipo (MID = 2, valor inicial) |
| NBD | predicado | nova | a função é callback (`@impl`) |
| ENV | predicado | grupo | leitura de `Application.fetch_env!/fetch_env/get_env/get_all_env` |
| CT | predicado | nova | a leitura roda na compilação: valor de `@attr`, corpo do módulo, `defmacro` fora do `quote` (fora de `config/` e `mix.exs`) |
| BOOT | predicado | grupo (ampliado) | `start/2`, `init/1`, `child_spec/1` ou módulo `Mix.Tasks.*` |
| OWN | predicado | nova | lê a configuração da própria biblioteca (átomo = namespace em snake_case ou `app:` do `mix.exs`) |
| MIG, STR | predicado | grupo | módulo com `use Ecto.Migration`; mudança de schema (inclui SQL classificado pela primeira palavra-chave) |
| WRT | predicado | grupo (ampliado) | escrita de dados também em `defp` chamadas pelos callbacks, `repo()`, `query!` e SQL de escrita |
| RCALL | predicado | grupo (ampliado) | o corpo protegido chama função do projeto que tem `raise` (índice entre arquivos) |
| SWL | predicado | grupo | alguma cláusula do `rescue` não relança |
| DAA₀, ART₀, WID₀, ATTR, WRT₀, RCALL₀ | — | grupo | usados só nas regras base |

### O que ficou de fora e por quê

| Smell | Item da revisão | Motivo |
|---|---|---|
| Accessing Non-Existent Fields | PM, ML, DOT, FKS (forma fixa) | 2 TP para 22 FP |
| Accessing Non-Existent Fields | KW (keyword/opts) | sem efeito depois de BRK e NIL |
| Alternative Return Types | OBR separado, SPU (typespec) | OBR foi incorporado ao NRS; SPU não implementado |
| Working with Invalid Data | NUS ≥ LOW | 561 FP; com MID, 81 |
| Compile-time Global Configuration | CFG separado | incorporado ao CT |
| Using App Configuration for Libraries | OVR, LIB | OVR tira 1 FP; LIB nunca dispara no benchmark |
| Using Exceptions for Control-flow | lado de quem define (RCB, BANG, NOALT, RCS, LIB) | a regra do grupo já tem 100%; a ampliação para o projeto inteiro resolve a limitação de mesmo arquivo |

### Achados do lote 2

- **Regras base com recall 0:** o grupo não tinha a regra exata de três smells,
  e as interpretações não pegam nada: `case opts[:atom]` não aparece (os
  positivos fazem `x = Keyword.get(opts, ...)` e depois `case x`); nenhuma
  migration escreve dados direto em `change/up/down` (sempre num `defp`); e
  `struct[:atom]` sobre variável casada com struct não ocorre.
- **Alternative Return Types:** os 15 FN devolvem valores cujo tipo só se
  conhece com análise de fluxo (variável vinda de outra função), ou mudam só o
  *significado* do valor (`{:ok, binário}` × `{:ok, caminho}`). Duas regras
  evitaram FP: `:ok | {:error, _}` e tuplas de status OTP (`{:stop, _}`)
  contam como uma forma só, mas `:ok` e `{:ok, valor}` são formas diferentes.
- **Working with Invalid Data:** é o smell com pior precisão (33%). Quase toda
  função pública repassa a entrada sem guarda. Com `NUS ≥ 3` a precisão vai a
  58%, mas o recall cai para 50%.
- **Accessing Non-Existent Fields:** os FP restantes são quase todos
  `config[...]` e `opts[...]` lidos campo a campo.

## Lote 3: regras e resultados

| Smell | Regra do grupo (base) | Regra refinada (padrão) |
|---|---|---|
| Complex Extractions in Clauses | CXC ≥ MID ∨ NC ≥ MID | MIX ∧ CXC ≥ MID |
| Code Organization by Process | GS ∧ ¬RTP ∧ SNC | GS ∧ ¬RTP ∧ PHR ≥ HIGH |
| Unsupervised Process | PST ∧ ¬CHL₀ | PST ∧ LONG ∧ ¬SUP |
| Large Code Generation by Macros | QS ≥ HIGH ∧ GDC ≥ LOW | QS ≥ MID ∧ ILQ ≥ LOW |
| Untested Polymorphic Behaviors | UPB₀ | COE |

Resultados atuais em `RESULTS.md`.

### Métricas e predicados do lote 3

| Sigla | Tipo | Origem | Significado |
|---|---|---|---|
| CXC | métrica | grupo (soma por função: nova) | extrações na cabeça usadas só no corpo, somadas nas cláusulas (MID = 10, **ajustado ao benchmark**) |
| MIX | predicado | nova | alguma cláusula também seleciona pela cabeça (variável da guarda ou literal no padrão) |
| NC | métrica | grupo | nº de cláusulas (só na base; MID = 3, valor inicial) |
| GS | predicado | grupo | módulo com `use GenServer` e `handle_call/3` |
| RTP | predicado | grupo (ampliado) | usa propriedade de runtime: `handle_info`, `handle_continue`, `terminate`, timers, monitores |
| PHR | métrica | nova | fração dos `handle_call`/`handle_cast` que não mudam o estado nem têm efeito colateral (HIGH = 0,8, valor inicial) |
| SNC | predicado | grupo | todos os `handle_call`/`handle_cast` devolvem o estado recebido (só na base) |
| PST | unidade | grupo | chamada que inicia processo: `GenServer/Agent/Task.start*`, `spawn*` |
| LONG | predicado | nova | processo de vida longa: GenServer, Agent, ou Task/spawn com `receive` |
| SUP | predicado | nova | iniciável por supervisor: `start_link` em módulo com `use GenServer`, função nomeada em child spec, dentro de `DynamicSupervisor`/`Task.Supervisor`; ou arquivo de teste/script |
| CHL₀ | predicado | grupo | o módulo aparece numa lista `children` do mesmo arquivo (só na base) |
| QS | métrica | grupo | tamanho dos blocos `quote` em nós da AST (MID = 150, HIGH = 400, valores iniciais) |
| GDC | métrica | grupo | `def` gerados dentro do `quote` (só na base) |
| ILQ | métrica | nova | `if`/`unless`/`case`/`cond`/`with`/`raise`/`Enum.*` no `quote`, fora de `def` gerado (LOW = 1) |
| COE | predicado | nova | parâmetro sem tipo convertido por protocolo (`to_string`, interpolação) e usado como string (`String.*`, `<>`), direto, por variável ou por uma função local |
| UPB₀ | predicado | grupo | parâmetro sem tipo chega a despacho de protocolo, lista do grupo com `inspect/1` (só na base) |

### O que ficou de fora e por quê

| Smell | Item da revisão | Motivo |
|---|---|---|
| Complex Extractions | NC, NA, REP | com o CXC somado nas cláusulas, NC ≥ 2 ou ≥ 3 dá o mesmo resultado |
| Code Organization | WRAP (API só repassa) | tira 4 FP mas perde 2 positivos; seria o 4º item |
| Unsupervised Process | TST separado, MANY | TST incorporado ao SUP; MANY é severidade |
| Large Code Generation | DLG, NI, GV | DLG implícito (quote que delega tem ILQ = 0); NI/GV dependem de projeto inteiro |
| Untested Polymorphic | PDISP (despacho), DOC | PDISP sozinho: 731 FP (por causa de `Enum.*`); variante só `to_string` explícito: 28/50 e 37 FP |

### Achados do lote 3

- **Complex Extractions:** todo positivo tem CXC ≥ 11; o limiar 10 saiu dessa
  distribuição e é o primeiro a recalibrar.
- **Code Organization:** 11 positivos *leem* o estado (configuração carregada
  no `init`) mas nunca o alteram. A revisão já apontava esse caso; o PHR
  passou a aceitar leitura. Contar também `handle_cast` eliminou os FP de
  servidores que mudam o estado só por cast.
- **Large Code Generation:** o QS quase não pesa (qualquer MID entre 50 e 200
  dá o mesmo resultado); quem separa é o ILQ. A regra do grupo pega 3/50
  porque os positivos não geram `def` no `quote`, como no exemplo do catálogo.
- **Untested Polymorphic:** o mais fraco do lote (24/50). Muitos positivos
  só convertem e devolvem o texto, ou interpolam; nesses casos a conversão é o
  próprio uso idiomático, e a regra não tem como separar.

## Lote 4: regras e resultados

| Smell | Regra do grupo (base) | Regra refinada (padrão) |
|---|---|---|
| "Use" Instead of "Import" | UII₀ | NOPT ∧ PROP ∧ ¬NEED |
| Agent Obsession | AOF ≥ MID | ADA ≥ MID |
| GenServer Envy | AIO ∨ PRL | AWK ∨ PRL |
| Unrelated Multi-Clause Function | GNM ∧ NTY ≥ MID | ¬CBK ∧ NTY ≥ MID ∧ MCS ≥ MID |
| Large Messages | VOL₀ | VOL ∨ LOAD |

Resultados atuais em `RESULTS.md`.

### Métricas e predicados do lote 4

| Sigla | Tipo | Origem | Significado |
|---|---|---|---|
| NOPT | predicado | grupo | o `__using__/1` ignora as opções |
| PROP | predicado | grupo (ampliado) | o `quote` injeta `import`, `require` ou `alias` (o grupo: só `import`) |
| NEED | predicado | grupo (ampliado) | o `__using__` precisa de `use`: injeta `use`, `@behaviour`, `@before_compile`, `@after_compile`, `@on_definition`, `@impl`, `defoverridable`, `Module.register_attribute`, ou lê `__CALLER__` |
| ADA | métrica | nova | módulos (fora testes) que acessam Agent diretamente sem serem donos dele (MID = 2) |
| AOF | métrica | grupo | módulos que acessam o mesmo Agent registrado por nome (só na base) |
| AWK | predicado | nova | a função passada ao Agent faz trabalho próprio: efeito colateral ou chamada a módulo fora dos módulos de dados da stdlib |
| AIO | predicado | grupo | a função passada ao Agent faz I/O (só na base) |
| PRL | predicado | nova (amplia o grupo) | `Task`/`spawn*` inicia função com laço recursivo de `receive` |
| NTY | métrica | grupo | tipos de struct distintos nas cabeças das cláusulas (MID = 2) |
| MCS | métrica | nova | tamanho médio das cláusulas em linhas (MID = 10, **ajustado ao benchmark**) |
| CBK | predicado | nova | callback (`@impl` ou nome de callback OTP/Phoenix) |
| GNM | predicado | grupo | nome com verbo genérico (`process`, `handle`, `run`...) (só na base) |
| VOL | predicado | grupo (lista revista) | valor enviado é coleção construída aqui (`Enum`, `for`, `Repo.all`), também via uma função local |
| LOAD | predicado | nova | valor enviado foi carregado de outro módulo da aplicação, também via uma função local |

### O que ficou de fora e por quê

| Smell | Item da revisão | Motivo |
|---|---|---|
| "Use" Instead of "Import" | XDEF (`def` injetado sem equivalente) | os positivos injetam `def` que não existem fora do `quote`; XDEF derrubaria o recall |
| Agent Obsession | AOF, NWS, RAW | nenhum positivo usa Agent registrado por nome (o Agent circula como `pid`); ADA sozinho separa |
| GenServer Envy | NST, ALC, REF | NST perderia positivos que usam o estado e chamam serviços; ALC e REF não foram necessários |
| Unrelated Multi-Clause | CVO, CMT | CVO não separa (FP com cláusulas de uma linha têm CVO de 0 a 1); CMT separa por artefato: os exemplos `smell_free` não têm nenhum comentário |
| Large Messages | DUMP, BIN, FRQ | BIN embutido no LOAD; DUMP e FRQ não foram necessários |

### Achados do lote 4

- **Unrelated Multi-Clause:** os 1.750 exemplos `smell_free` não têm nenhum
  comentário, e os positivos comentam cada cláusula. Qualquer regra com
  comentários atinge 100% por artefato do dataset.
- **Agent Obsession:** todo positivo tem 3 ou mais módulos acessando o Agent
  sem serem donos dele; nenhum exemplo limpo tem um sequer.
- **Large Messages:** o exemplo do catálogo (enviar um parâmetro recebido) não
  é detectável estaticamente. Os FP restantes enviam **um** registro
  carregado (`entry`, `session`), não uma coleção; o nome no plural separaria
  os dois, mas é uma heurística frágil.
- **GenServer Envy:** 24 positivos são laços `receive` com `spawn`, que a
  revisão sugeria tratar como variante separada; o benchmark os rotula como
  este smell.

## Próximos passos

- Recalibrar pelo método de Fontana sobre os 20 repositórios os limiares que
  hoje são valores iniciais ou ajustados ao benchmark (ver tabela de limiares).
- Avaliar em código real (pacotes do hex.pm) com rotulagem manual dos alertas.
