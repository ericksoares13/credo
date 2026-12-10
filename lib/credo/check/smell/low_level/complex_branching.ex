defmodule Credo.Check.Smell.LowLevel.ComplexBranching do
  use Credo.Smell.Check,
    id: "EXS1001",
    smell: "Complex Branching",
    catalog: :low_level_concerns,
    gold: "complex_branching",
    granularity: :function_clause,
    default_strategy: :refined,
    base_priority: :high,
    thresholds: [
      # HIGH derived with Fontana et al. (2015) on 20 Elixir repositories
      loc: [high: 33],
      cc: [high: 8],
      # initial suggestion, not derived from data yet
      mba: [mid: 4]
    ],
    explanations: [
      check: """
      A function concentrates the handling of many response or error variations
      in a single clause, typically in a large `case`, `cond` or `receive`.

      Strategies:

          base    = LOC ≥ HIGH ∧ CC ≥ HIGH                 (research group)
          refined = LOC ≥ HIGH ∧ CC ≥ HIGH ∧ MBA ≥ MID

      `MBA` (Max Branch Arms) separates a function whose branching is
      concentrated in one big structure from a long algorithm with many
      scattered `if`s.

      Granularity: function clause, because dispatching through several small
      clauses is idiomatic and is the catalog's refactoring.
      """
    ]

  alias Credo.Smell.Metric.{CyclomaticComplexity, LinesOfCode, MaxBranchArms}

  @impl Credo.Smell.Check
  def strategies do
    loc_cc = [metric(LinesOfCode, :>=, :high), metric(CyclomaticComplexity, :>=, :high)]

    [
      base: all(loc_cc),
      refined: all(loc_cc ++ [metric(MaxBranchArms, :>=, :mid)])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ -> AST.def?(node, [:def, :defp]) end)
    |> Enum.map(fn {node, anc} ->
      Credo.Smell.Check.unit(source_file, project, :function_clause, node, anc,
        lines: lines,
        trigger: Credo.Smell.Check.trigger(AST.def_name(node))
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, values) do
    "#{unit.trigger} concentrates too much branching " <>
      "(LOC=#{values[LinesOfCode]}, CC=#{values[CyclomaticComplexity]}). " <>
      "Extract the arms into private functions or dispatch through multiple clauses."
  end
end
