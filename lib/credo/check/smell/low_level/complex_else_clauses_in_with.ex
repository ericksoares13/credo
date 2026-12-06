defmodule Credo.Check.Smell.LowLevel.ComplexElseClausesInWith do
  use Credo.Smell.Check,
    id: "EXS1002",
    smell: "Complex else Clauses in with",
    catalog: :low_level_concerns,
    gold: "complex_else_clauses_in_with",
    granularity: :with,
    default_strategy: :strict,
    base_priority: :high,
    thresholds: [
      # HIGH derived with Fontana et al. (2015) on 20 Elixir repositories
      cec: [high: 5],
      # initial suggestions
      nfs: [mid: 2],
      nes: [mid: 2]
    ],
    param_defaults: [nes_shape: :coarse],
    explanations: [
      check: """
      The `else` of a `with` flattens failures coming from different steps,
      so it is no longer possible to know which step produced each error.

      Strategies (review, section 2):

          base   = CEC ≥ HIGH
          cewc   = CEC ≥ HIGH ∨ (NFS ≥ MID ∧ NES ≥ MID)
          strict = CEC ≥ HIGH ∨ (NFS ≥ MID ∧ NES ≥ MID ∧ LEB)

      `CEC` counts `else` clauses; `NFS` counts `<-` steps that can fail;
      `NES` counts distinct pattern shapes in the `else`; `LEB` says some
      `else` clause has logic of its own.
      """,
      params: [
        nes_shape:
          "Shape granularity for NES: `:coarse` (tuple tag only, default) or `:fine` (tag and element kinds, as in the review)."
      ]
    ]

  alias Credo.Smell.Metric.{ElseClauseCount, ElseShapeCount, FallibleStepCount}
  alias Credo.Smell.Predicate.LogicInElseBody

  @impl Credo.Smell.Check
  def strategies do
    cec = metric(ElseClauseCount, :>=, :high)
    shapes = [metric(FallibleStepCount, :>=, :mid), metric(ElseShapeCount, :>=, :mid)]

    [
      base: cec,
      cewc: any([cec, all(shapes)]),
      strict: any([cec, all(shapes ++ [pred(LogicInElseBody)])])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, params) do
    lines = Credo.SourceFile.lines(source_file)
    nes_shape = Params.get(params, :nes_shape, __MODULE__)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ -> match?({:with, _, [_ | _]}, node) end)
    |> Enum.map(fn {node, anc} ->
      Credo.Smell.Check.unit(source_file, project, :with, node, anc,
        lines: lines,
        trigger: "with",
        data: %{nes_shape: nes_shape}
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(_unit, _strategy, values) do
    "The `else` of this `with` mixes failures of several steps " <>
      "(CEC=#{values[ElseClauseCount]}). Normalize errors in each step or handle them where they happen."
  end
end
