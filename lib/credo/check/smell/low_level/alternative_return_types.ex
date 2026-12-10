defmodule Credo.Check.Smell.LowLevel.AlternativeReturnTypes do
  use Credo.Smell.Check,
    id: "EXS1007",
    smell: "Alternative Return Types",
    catalog: :low_level_concerns,
    gold: "alternative_return_types",
    granularity: :function_clause,
    default_strategy: :refined,
    thresholds: [nrs: [mid: 2]],
    explanations: [
      check: """
      An option or flag changes the *type* of what the function returns, so
      callers cannot handle the result without knowing which option was used.

      Strategies:

          base    = OPT ∧ ART₀           (research group: case opts[:atom])
          refined = OPT ∧ NRS ≥ MID

      `NRS` – distinct shapes returned by a branching, in return position,
      whose condition reads an option (`case detail do` after
      `detail = Keyword.get(opts, :detail)`); `{:ok, _} | {:error, _}` is one
      shape, `:ok` and `{:ok, value}` are two.
      """
    ]

  alias Credo.Smell.Metric.OptionReturnShapes
  alias Credo.Smell.Predicate.{OptionCase, OptionsParameter}

  @impl Credo.Smell.Check
  def strategies do
    [
      base: all([pred(OptionsParameter), pred(OptionCase)]),
      refined: all([pred(OptionsParameter), metric(OptionReturnShapes, :>=, :mid)])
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
  def message(unit, _strategy, values) do
    "#{unit.trigger} returns #{values[OptionReturnShapes] || "different"} different shapes depending on an option. " <>
      "Split it into functions with a single return type."
  end
end
