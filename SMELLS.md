# Detecção de code smells de Elixir neste fork do Credo

Este fork (branch `smells`, base Credo v1.7.19) adiciona ao Credo uma categoria
de issues, **`:smell`**, com checks que implementam estratégias de detecção
(Marinescu, 2004) para os code smells do catálogo de Vegi & Valente. As
estratégias seguem o documento *Revisão das estratégias de detecção de code
smells em Elixir*: cada regra combina **métricas** comparadas com limiares
(`LOW`, `MID`, `HIGH`) e **predicados** sobre a AST, com `∧`, `∨` e `¬`.

## Organização

```
lib/credo/smell/
  ast.ex            helpers genéricos de AST (percurso com ancestrais, cabeça × corpo de def, LOC, módulos aninhados...)
  measure.ex        behaviour comum: Credo.Smell.Metric e Credo.Smell.Predicate
  metric/*.ex       uma métrica por arquivo (LOC, CC, MBA, IAR, CEC, NFS, NES, NCL, EXP)
  predicate/*.ex    um predicado por arquivo (RDP, LEB, ATC, ACF, RT, BND, DUP, NNS, LIB, DIR, QO, VAL, LAZY, CMAN, GEN, GRD, CTX...)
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
medida criada para um smell pode ser reutilizada por outro (por exemplo, `LIB`
serve a *Modules with Identical Names*, *Using App Configuration for Libraries*
e *Using Exceptions for Control-flow*).

Um check declara as estratégias e as unidades que avalia:

```elixir
defmodule Credo.Check.Smell.LowLevel.ComplexBranching do
  use Credo.Smell.Check,
    smell: "Complex Branching",
    catalog: :low_level_concerns,
    gold: "complex_branching",          # pasta do smell no ExSmell-Gold
    granularity: :function_clause,
    default_strategy: :refined,
    thresholds: [loc: [high: 33], cc: [high: 8], mba: [mid: 4], iar: [mid: 0.5]]

  def strategies do
    base = all([metric(LinesOfCode, :>=, :high), metric(CyclomaticComplexity, :>=, :high)])

    [
      base: base,
      refined: all([base, metric(MaxBranchArms, :>=, :mid),
                    any([metric(InlineArmRatio, :>=, :mid), pred(ResultDispatchPattern)])])
    ]
  end

  def units(source_file, project, params), do: ...
end
```

Parâmetros que todo check de smell aceita no `.credo.exs`:

| Parâmetro | Uso |
|---|---|
| `strategy` | qual estratégia usar (`:base`, `:refined`, ...) |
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
mix credo.smells.eval --check ComplexElse --param nes_shape=fine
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

## Lote 1: resultados (ExSmell-Gold, 3.423 exemplos com sintaxe válida)

| Smell | Estratégia | Regra | Recall | FP smell_free | Precisão | F1 |
|---|---|---|---|---|---|---|
| Complex Branching | base | LOC ≥ HIGH ∧ CC ≥ HIGH | 50/50 | 2/1696 | 96,2% | 98,0% |
| | **refined** ✓ | base ∧ MBA ≥ MID ∧ (IAR ≥ MID ∨ RDP) | 50/50 | 0/1696 | 100% | 100% |
| Complex else Clauses in with | base | CEC ≥ HIGH | 43/50 | 0/1696 | 100% | 92,5% |
| | cewc | CEC ≥ HIGH ∨ (NFS ≥ MID ∧ NES ≥ MID) | 50/50 | 8/1696 | 86,2% | 92,6% |
| | **strict** ✓ | CEC ≥ HIGH ∨ (NFS ≥ MID ∧ NES ≥ MID ∧ LEB) | 50/50 | 0/1696 | 100% | 100% |
| Dynamic Atom Creation | base | DAC₀ | 39/50 | 3/1696 | 92,9% | 84,8% |
| | refined | ATC ∧ RT ∧ ¬BND | 50/50 | 27/1696 | 64,9% | 78,7% |
| | **core** ✓ | ATC ∧ ACF ∧ RT ∧ ¬BND | 50/50 | 3/1696 | 94,3% | 97,1% |
| Modules with Identical Names | base | NCL ≤ MID ∧ DIR | 50/50 | 1314/1696 | 3,7% | 7,1% |
| | **refined** ✓ | DUP ∨ (LIB ∧ NNS ∧ NCL ≤ MID) | 50/50 | 0/1696 | 100% | 100% |
| Unnecessary Macros | base | QO ∧ UM₀ | 2/50 | 0/1696 | 100% | 7,7% |
| | refined | QO ∧ VAL ∧ ¬LAZY ∧ ¬CMAN ∧ ¬GEN ∧ ¬GRD | 36/50 | 1/1696 | 97,3% | 82,8% |
| | **ctx** ✓ | refined ∧ ¬CTX | 36/50 | 0/1696 | 100% | 83,7% |

✓ = estratégia padrão do check. Com `cc_variant: :extended` (CC que conta
`receive`, `with`, `fn` multicláusula e `rescue`), o Complex Branching mantém o
recall, mas o cross-FP do `refined` sobe de 17 para 70: o `HIGH = 8` foi
calibrado com a contagem do Credo, que continua o padrão.

### O que mudou em relação à revisão (achados no benchmark)

Estes ajustes saíram da análise dos FN/FP, então **precisam ser validados em
código real** (risco de sobreajuste apontado na própria revisão):

- **RDP** também aceita maps de resposta com valor literal numa chave
  (`%{status: 200, body: b}`, `%{"status" => "approved"}`). Os 12 FN do
  `refined` eram todos funções `handle_*_response` que despacham sobre maps.
- **NES** usa por padrão a forma *grossa* (só a tag da tupla). Na forma fina da
  revisão, o idioma `{:error, :esperado} -> ...; {:error, reason} -> ...`
  contava duas formas e gerava FP. Com `nes_shape: :fine` volta a regra
  original.
- **Dynamic Atom Creation**: a captura `&String.to_atom/1` (3 FN) é uma forma
  nova de criação. **BND** passou a excluir valores derivados de átomos que já
  existem (`Module.split/1`, `Atom.to_string/1`, `inspect/1`). Átomos
  interpolados e `Jason.decode(keys: :atoms)`, que a revisão lista como risco,
  aparecem rotulados como **limpos** em vários exemplos do ExSmell-Gold (24 dos
  27 FP do `refined`), o que motivou o predicado `ACF` e a estratégia `core`.
  Vale discutir com o grupo qual leitura o benchmark deveria seguir.
- **Unnecessary Macros**: o `GEN` conta só *definição* de atributo dentro do
  `quote`, não leitura (17 FN liam `@attr`). O `CTX` (chamada sem módulo,
  resolvida no contexto de quem chama, como `field/3` do Ecto) eliminou o único
  FP. Os FN restantes:
  - **10 exemplos (41–50) não contêm nenhum `defmacro`**: só fazem `require` do
    próprio módulo e chamam funções. Nenhuma regra do lado da definição os
    detecta (teto de 40/50). Parece um problema do dataset.
  - **4 exemplos** avaliam o argumento só dentro de `fn` ou de um ramo de `if`
    (`safe_divide`: o numerador só é avaliado se o denominador ≠ 0). Pela
    revisão isso torna a macro necessária (`LAZY`), mas o benchmark a rotula
    como desnecessária.
- **Modules with Identical Names**: os 50 positivos são duplicação real do mesmo
  nome (dois "arquivos" no mesmo exemplo), o que responde ao "o que observar"
  da seção 4. A regra base (`NCL ≤ MID ∧ DIR`) dispara em 77% dos exemplos
  limpos; `DIR` ficou só nela, como sinal fraco.
- **Regras base do grupo** que não estavam escritas por extenso foram
  interpretadas: `UM₀` ("só unquote simples") = o `quote` tem uma única
  chamada ou operador cujos argumentos são todos `unquote(param)`; a base de
  *Modules with Identical Names* = `NCL ≤ MID ∧ DIR`. Ambas devem ser
  substituídas pela regra exata do grupo, se houver.

## Próximos passos

- Lotes 2–4 da revisão (17 smells), reaproveitando `LIB`, `ENV`, o índice de
  módulos e a classificação de formas (`NES`/`NRS`).
- Recalibrar `MBA`, `IAR`, `NFS`, `NES` e `NCL` pelo método de Fontana sobre
  os 20 repositórios (hoje são "sugestão inicial").
- Avaliar em código real (pacotes do hex.pm) com rotulagem manual dos alertas.
