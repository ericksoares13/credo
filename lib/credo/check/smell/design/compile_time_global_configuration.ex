defmodule Credo.Check.Smell.Design.CompileTimeGlobalConfiguration do
  use Credo.Smell.Check,
    id: "EXS2001",
    smell: "Compile-time Global Configuration",
    catalog: :design_related,
    gold: "compile_time_global_configuration",
    granularity: :call,
    default_strategy: :refined,
    explanations: [
      check: """
      The application environment is read while the module is compiled, so the
      value is frozen into the build and changes in runtime configuration are
      silently ignored. Use `Application.compile_env/3` or read it in a
      function.

      Strategies:

          base    = ENV ∧ ATTR           (research group: read in a module attribute)
          refined = ENV ∧ CT
      """
    ]

  alias Credo.Smell.AppEnv
  alias Credo.Smell.Predicate.{AttributeValue, CompileTimeContext, EnvironmentRead}

  @impl Credo.Smell.Check
  def strategies do
    [
      base: all([pred(EnvironmentRead), pred(AttributeValue)]),
      refined: all([pred(EnvironmentRead), pred(CompileTimeContext)])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ -> AppEnv.read?(node) end)
    |> Enum.map(fn {{{:., _, [_, fun]}, _, _} = node, anc} ->
      Credo.Smell.Check.unit(source_file, project, :call, node, anc,
        lines: lines,
        trigger: Atom.to_string(fun)
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(_unit, _strategy, _values) do
    "The application environment is read at compile time; the value is frozen into the build. " <>
      "Use Application.compile_env/3 or read it inside a function."
  end
end
