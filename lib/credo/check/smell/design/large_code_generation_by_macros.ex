defmodule Credo.Check.Smell.Design.LargeCodeGenerationByMacros do
  use Credo.Smell.Check,
    id: "EXS2008",
    smell: "Large Code Generation by Macros",
    catalog: :design_related,
    gold: "large_code_generation_by_macros",
    granularity: :macro,
    default_strategy: :refined,
    thresholds: [
      # initial suggestions, in AST nodes
      qs: [mid: 150, high: 400],
      gdc: [low: 1],
      ilq: [low: 1]
    ],
    explanations: [
      check: """
      A macro expands a large block of code, with logic that could live in a
      function, every time it is used: compilation gets slower and the
      generated code bigger. Move the logic to a helper and leave in the
      `quote` only a call to it.

      Strategies:

          base    = QS ≥ HIGH ∧ GDC ≥ LOW          (research group: quote size and generated defs)
          refined = QS ≥ MID ∧ ILQ ≥ LOW
      """
    ]

  alias Credo.Smell.Metric.{GeneratedDefCount, InlineLogicInQuote, QuoteSize}

  @impl Credo.Smell.Check
  def strategies do
    [
      base: all([metric(QuoteSize, :>=, :high), metric(GeneratedDefCount, :>=, :low)]),
      refined: all([metric(QuoteSize, :>=, :mid), metric(InlineLogicInQuote, :>=, :low)])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ -> AST.def?(node, [:defmacro, :defmacrop]) end)
    |> Enum.map(fn {node, anc} ->
      Credo.Smell.Check.unit(source_file, project, :macro, node, anc,
        lines: lines,
        trigger: Credo.Smell.Check.trigger(AST.def_name(node))
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, values) do
    "Macro #{unit.trigger} expands #{values[QuoteSize]} AST nodes with inline logic on every use. " <>
      "Move the logic to a function and keep only a call in the quote."
  end
end
