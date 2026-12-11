defmodule Credo.Check.Smell.Design.UnrelatedMultiClauseFunction do
  use Credo.Smell.Check,
    id: "EXS2013",
    smell: "Unrelated Multi-Clause Function",
    catalog: :design_related,
    gold: "unrelated_multi_clause_function",
    granularity: :function,
    default_strategy: :refined,
    thresholds: [
      nty: [mid: 2],
      # MID tuned on ExSmell-Gold (positives >= 13 lines, false positives <= 7.5); recalibrate with Fontana
      mcs: [mid: 10]
    ],
    explanations: [
      check: """
      One multi-clause function groups unrelated business logic under the
      same name: its clauses handle different types and share little.
      Split it into functions with names of their own.

      Strategies:

          base    = GNM ∧ NTY ≥ MID              (research group: generic verb, different types)
          refined = ¬CBK ∧ NTY ≥ MID ∧ MCS ≥ MID

      `NTY` – distinct struct types in the clause heads; `MCS` – mean size of
      the clauses (unrelated clauses each carry business logic, while a
      function that does the same operation per type has one-line clauses);
      `CBK` – callbacks (`@impl`, OTP names) are dispatch by design.
      """
    ]

  alias Credo.Smell.ClauseExtraction
  alias Credo.Smell.Metric.{ClauseTypeCount, MeanClauseSize}
  alias Credo.Smell.Predicate.{CallbackFunction, GenericName}

  @impl Credo.Smell.Check
  def strategies do
    nty = metric(ClauseTypeCount, :>=, :mid)

    [
      base: all([pred(GenericName), nty]),
      refined: all([negate(pred(CallbackFunction)), nty, metric(MeanClauseSize, :>=, :mid)])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> ClauseExtraction.functions()
    |> Enum.filter(fn {_, clauses} -> length(clauses) >= 2 end)
    |> Enum.map(fn {{_op, name, _arity}, [first | _] = clauses} ->
      Credo.Smell.Check.unit(source_file, project, :function, first, [],
        lines: lines,
        trigger: Credo.Smell.Check.trigger(name),
        data: %{clauses: clauses}
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, _values) do
    "The clauses of #{unit.trigger} handle unrelated types and logic. Split them into functions with names of their own."
  end
end
