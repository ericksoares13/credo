defmodule Credo.Check.Smell.Design.UsingAppConfigurationForLibraries do
  use Credo.Smell.Check,
    id: "EXS2002",
    smell: "Using App Configuration for Libraries",
    catalog: :design_related,
    gold: "using_app_configuration_for_libraries",
    granularity: :function_clause,
    default_strategy: :refined,
    explanations: [
      check: """
      A public function of a library reads its behaviour from the global
      application environment, so clients cannot use it with different
      settings in different places. Take the configuration as an argument or
      option.

      Strategies:

          base    = ENV ∧ ¬BOOT          (research group)
          refined = ENV ∧ ¬BOOT ∧ OWN

      `OWN` – the read is of the library's own configuration (the application
      atom is the module namespace in snake_case or the `app:` of `mix.exs`),
      not of another application such as `:logger`.
      """
    ]

  alias Credo.Smell.AppEnv

  alias Credo.Smell.Predicate.{BootstrapCode, EnvironmentRead, OwnAppConfig}

  @impl Credo.Smell.Check
  def strategies do
    env_boot = [pred(EnvironmentRead), negate(pred(BootstrapCode))]

    [
      base: all(env_boot),
      refined: all(env_boot ++ [pred(OwnAppConfig)])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ ->
      AST.def?(node, [:def, :defmacro]) and AST.def_name(node) != nil and
        AST.any?(AST.def_body(node), &AppEnv.read?(&1, AppEnv.group_funs()))
    end)
    |> Enum.map(fn {node, anc} ->
      Credo.Smell.Check.unit(source_file, project, :function_clause, node, anc,
        lines: lines,
        trigger: Credo.Smell.Check.trigger(AST.def_name(node))
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, _values) do
    "#{unit.trigger} reads the global application environment; library clients cannot pass different settings. " <>
      "Take the configuration as an argument or option."
  end
end
