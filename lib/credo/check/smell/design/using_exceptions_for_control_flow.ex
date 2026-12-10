defmodule Credo.Check.Smell.Design.UsingExceptionsForControlFlow do
  use Credo.Smell.Check,
    id: "EXS2004",
    smell: "Using Exceptions for Control-flow",
    catalog: :design_related,
    gold: "using_exceptions_for_control_flow",
    granularity: :rescue,
    default_strategy: :refined,
    project_wide: true,
    explanations: [
      check: """
      A `rescue` turns into a return value the exception of a function that
      raises for expected cases, so the caller uses `try/rescue` as an `if`.
      The function should return `{:ok, _}`/`{:error, _}`.

      Strategies:

          base    = RCALL₀ ∧ SWL         (research group: raising function of the same file)
          refined = RCALL ∧ SWL          (raising function anywhere in the project)

      Runs on all source files to index the raising functions.
      """
    ]

  alias Credo.Smell.Predicate.{RaisingCall, RaisingCallSameFile, SwallowsException}

  @impl Credo.Smell.Check
  def strategies do
    [
      base: all([pred(RaisingCallSameFile), pred(SwallowsException)]),
      refined: all([pred(RaisingCall), pred(SwallowsException)])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ -> rescue_site(node) != nil end)
    |> Enum.map(fn {node, anc} ->
      {protected, rescue_arms, trigger} = rescue_site(node)

      Credo.Smell.Check.unit(source_file, project, :rescue, node, anc,
        lines: lines,
        trigger: Credo.Smell.Check.trigger(trigger),
        data: %{protected: protected, rescue: rescue_arms}
      )
    end)
  end

  defp rescue_site({:try, _, [opts]}) when is_list(opts) do
    if Keyword.keyword?(opts) and Keyword.has_key?(opts, :rescue),
      do: {opts[:do], opts[:rescue], "try"},
      else: nil
  end

  defp rescue_site({op, _, [_head, opts]} = node) when op in [:def, :defp] and is_list(opts) do
    if Keyword.keyword?(opts) and Keyword.has_key?(opts, :rescue),
      do: {opts[:do], opts[:rescue], AST.def_name(node)},
      else: nil
  end

  defp rescue_site(_), do: nil

  @impl Credo.Smell.Check
  def message(_unit, _strategy, _values) do
    "This rescue turns an exception raised for an expected case into a return value. " <>
      "Make the called function return {:ok, _}/{:error, _} instead of raising."
  end
end
