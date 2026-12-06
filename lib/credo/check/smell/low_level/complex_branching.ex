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
      # initial suggestions, not derived from data yet
      mba: [mid: 4],
      iar: [mid: 0.5]
    ],
    param_defaults: [cc_variant: :credo],
    explanations: [
      check: """
      A function concentrates the handling of many response or error variations
      in a single clause, typically in a large `case`, `cond` or `receive`.

      Strategies (review, section 1):

          base    = LOC ≥ HIGH ∧ CC ≥ HIGH
          refined = base ∧ MBA ≥ MID ∧ (IAR ≥ MID ∨ RDP)

      `MBA` (Max Branch Arms) separates one big `case` from many scattered
      `if`s; `IAR` (Inline Arm Ratio) measures arms that do the work inline
      instead of delegating to a private function; `RDP` (Result Dispatch
      Pattern) says the arms dispatch on result shapes (`{:ok, _}`,
      `{:error, _}`, response structs).

      Granularity: function clause, because dispatching through several small
      clauses is idiomatic and is the catalog's refactoring.
      """,
      params: [
        cc_variant:
          "How CC is counted: `:credo` (as Credo's CyclomaticComplexity) or `:extended`."
      ]
    ]

  alias Credo.Smell.Metric.{CyclomaticComplexity, InlineArmRatio, LinesOfCode, MaxBranchArms}
  alias Credo.Smell.Predicate.ResultDispatchPattern

  @impl Credo.Smell.Check
  def strategies do
    base = all([metric(LinesOfCode, :>=, :high), metric(CyclomaticComplexity, :>=, :high)])

    [
      base: base,
      refined:
        all([
          base,
          metric(MaxBranchArms, :>=, :mid),
          any([metric(InlineArmRatio, :>=, :mid), pred(ResultDispatchPattern)])
        ])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, params) do
    lines = Credo.SourceFile.lines(source_file)
    cc_variant = Params.get(params, :cc_variant, __MODULE__)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ -> AST.def?(node, [:def, :defp]) end)
    |> Enum.map(fn {node, anc} ->
      Credo.Smell.Check.unit(source_file, project, :function_clause, node, anc,
        lines: lines,
        trigger: Credo.Smell.Check.trigger(AST.def_name(node)),
        data: %{cc_variant: cc_variant}
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, values) do
    "#{unit.trigger} concentrates too much branching (LOC=#{values[LinesOfCode]}, CC=#{values[CyclomaticComplexity]}). " <>
      "Extract the arms into private functions or dispatch through multiple clauses."
  end
end
