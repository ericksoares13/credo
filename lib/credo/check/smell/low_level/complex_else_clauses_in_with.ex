defmodule Credo.Check.Smell.LowLevel.ComplexElseClausesInWith do
  use Credo.Smell.Check,
    id: "EXS1002",
    smell: "Complex else Clauses in with",
    catalog: :low_level_concerns,
    gold: "complex_else_clauses_in_with",
    granularity: :with,
    default_strategy: :refined,
    base_priority: :high,
    thresholds: [
      # HIGH derived with Fontana et al. (2015) on 20 Elixir repositories
      cec: [high: 5],
      # initial suggestion
      nes: [mid: 2]
    ],
    explanations: [
      check: """
      The `else` of a `with` flattens failures coming from different steps,
      so it is no longer possible to know which step produced each error.

      Strategies:

          base    = CEC ≥ HIGH                              (research group)
          refined = CEC ≥ HIGH ∨ (NES ≥ MID ∧ LEB)

      `CEC` counts `else` clauses. The second term catches smaller `else`
      blocks that handle failures of different shapes (`NES`, e.g.
      `{:error, _}` and `:error`) with logic of their own (`LEB`).
      """
    ]

  alias Credo.Smell.Metric.{ElseClauseCount, ElseShapeCount}
  alias Credo.Smell.Predicate.LogicInElseBody

  @impl Credo.Smell.Check
  def strategies do
    cec = metric(ElseClauseCount, :>=, :high)

    [
      base: cec,
      refined: any([cec, all([metric(ElseShapeCount, :>=, :mid), pred(LogicInElseBody)])])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ -> match?({:with, _, [_ | _]}, node) end)
    |> Enum.map(fn {node, anc} ->
      Credo.Smell.Check.unit(source_file, project, :with, node, anc,
        lines: lines,
        trigger: "with"
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(_unit, _strategy, values) do
    "The `else` of this `with` mixes failures of several steps " <>
      "(CEC=#{values[ElseClauseCount]}). Normalize errors in each step or handle them where they happen."
  end
end
