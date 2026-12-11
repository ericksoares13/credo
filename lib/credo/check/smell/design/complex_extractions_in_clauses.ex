defmodule Credo.Check.Smell.Design.ComplexExtractionsInClauses do
  use Credo.Smell.Check,
    id: "EXS2005",
    smell: "Complex Extractions in Clauses",
    catalog: :design_related,
    gold: "complex_extractions_in_clauses",
    granularity: :function,
    default_strategy: :refined,
    thresholds: [
      # MID tuned on ExSmell-Gold (every positive has CXC >= 11); recalibrate with Fontana
      cxc: [mid: 10],
      # initial suggestion, used only by the base rule
      nc: [mid: 3]
    ],
    explanations: [
      check: """
      A multi-clause function extracts, in its heads, both the values that
      select the clause and values used only in the body, so the reader cannot
      tell which bindings drive dispatch. Extract body-only values in the body.

      Strategies:

          base    = CXC ≥ MID ∨ NC ≥ MID          (research group: "and/or")
          refined = MIX ∧ CXC ≥ MID

      `CXC` sums the body-only extractions over the clauses; `MIX` says some
      clause also selects on its head (a guard variable or a literal in a
      pattern). The number of clauses did not change the result on
      ExSmell-Gold once CXC is summed over them.
      """
    ]

  alias Credo.Smell.ClauseExtraction
  alias Credo.Smell.Predicate.MixedExtraction

  alias Credo.Smell.Metric.{BodyExtractionCount, ClauseCount}
  alias Credo.Smell.Predicate.MixedExtraction

  @impl Credo.Smell.Check
  def strategies do
    cxc = metric(BodyExtractionCount, :>=, :mid)

    [
      base: any([cxc, metric(ClauseCount, :>=, :mid)]),
      refined: all([pred(MixedExtraction), cxc])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> ClauseExtraction.functions()
    |> Enum.map(fn {{_op, name, _arity}, [first | _] = clauses} ->
      Credo.Smell.Check.unit(source_file, project, :function, first, [],
        lines: lines,
        trigger: Credo.Smell.Check.trigger(name),
        data: %{clauses: clauses}
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, values) do
    "#{unit.trigger} extracts #{values[BodyExtractionCount]} values in its clause heads that are only used in the bodies. " <>
      "Keep in the head only what selects the clause."
  end
end
