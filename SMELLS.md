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
  metric/*.ex       uma métrica por arquivo (LOC, CC, MBA, CEC, NES, NCL)
  predicate/*.ex    um predicado por arquivo (LEB, ATC, ACF, BND, DUP, DIR, LIB, VAL, GEN, CTX e as regras base DAC₀, UM₀)
  strategy.ex       composição ∧/∨/¬, limiares simbólicos, avaliação com o valor de cada medida
  check.ex          `use Credo.Smell.Check`: monta um check do Credo a partir das estratégias
  project.ex        fatos do projeto (mix.exs: app, namespace, LIB) e índice entre arquivos
  unit.ex           a unidade avaliada (cláusula de função, with, chamada, módulo, defmacro...)
  eval_task.ex      mix credo.smells.eval
lib/credo/check/smell/
  low_level/        smells de low-level concerns (lote 1)
  design/           (próximos lotes)
  traditional/      (próximos lotes)
```

Cada métrica e predicado declara a **sigla**, o **nome**, a **origem**
(`:traditional`, `:group` ou `:new`, como nas tabelas da revisão) e a
**granularidade**, e documenta no `@moduledoc` como é calculado. Assim uma
medida criada para um smell pode ser reutilizada por outro (por exemplo, `LIB`,
que diz se o projeto é biblioteca, é usado no lote 2).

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

## Próximos passos

- Lotes 2–4 da revisão (17 smells), com o mesmo critério de regras enxutas.
- Recalibrar `MBA` e `NES` pelo método de Fontana sobre os 20 repositórios
  (hoje são valores iniciais).
- Avaliar em código real (pacotes do hex.pm) com rotulagem manual dos alertas.
