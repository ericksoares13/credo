defmodule Credo.Check.Smell.LowLevel.WorkingWithInvalidData do
  use Credo.Smell.Check,
    id: "EXS1008",
    smell: "Working with Invalid Data",
    catalog: :low_level_concerns,
    gold: "working_with_invalid_data",
    granularity: :function_clause,
    default_strategy: :refined,
    # initial suggestion; NUS >= 3 doubles precision but halves recall on ExSmell-Gold
    thresholds: [nus: [mid: 2]],
    explanations: [
      check: """
      A public function passes its input, without validating it, to code that
      depends on its type, so invalid data fails far from the boundary with a
      confusing error.

      Strategies:

          base    = WID₀                 (research group: unvalidated parameter)
          refined = NUS ≥ MID ∧ ¬NBD

      `NUS` – parameters that are not validated (no guard, no type check)
      and reach type-sensitive code (a call to another module, arithmetic,
      `<>`); `NBD` – the function is a callback (`@impl`). Static detection of
      this smell has low precision: most public functions pass their input on
      without guards.
      """
    ]

  alias Credo.Smell.Metric.UnvalidatedSinkParams
  alias Credo.Smell.Predicate.{NotABoundary, UnvalidatedParameter}

  @impl Credo.Smell.Check
  def strategies do
    [
      base: pred(UnvalidatedParameter),
      refined: all([metric(UnvalidatedSinkParams, :>=, :mid), negate(pred(NotABoundary))])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ -> AST.def?(node, [:def]) and AST.def_body(node) != nil end)
    |> Enum.map(fn {node, anc} ->
      Credo.Smell.Check.unit(source_file, project, :function_clause, node, anc,
        lines: lines,
        trigger: Credo.Smell.Check.trigger(AST.def_name(node))
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, _values) do
    "#{unit.trigger} passes unvalidated input to type-sensitive code. " <>
      "Validate it at the boundary (guards, pattern matching) to fail with a clear error."
  end
end
