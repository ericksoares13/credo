defmodule Credo.Smell.Predicate.OwnAppConfig do
  @moduledoc """
  **OWN – OWN app config** (new).

  Some environment read of the function reads the configuration of the
  library itself: the application atom is the module's top-level namespace in
  snake_case (`:dash_splitter` in `DashSplitter.*`) or the `app:` of `mix.exs`.
  Reading another application's configuration (`:logger`, `:phoenix`) is not
  the smell.
  """
  use Credo.Smell.Predicate,
    key: :own,
    acronym: "OWN",
    name: "OWN app config",
    origin: :new,
    granularity: :function_clause

  alias Credo.Smell.{AppEnv, AST}

  @impl true
  def compute(unit) do
    own = own_apps(unit)

    unit.node
    |> AST.def_body()
    |> AppEnv.reads(AppEnv.group_funs())
    |> Enum.any?(fn {node, _} -> AppEnv.app(node) in own end)
  end

  defp own_apps(unit) do
    namespace =
      unit.ancestors
      |> Enum.filter(fn {node, _} -> match?({:defmodule, _, _}, node) end)
      |> List.last()
      |> case do
        # outermost module: its first segment is the namespace
        {{:defmodule, _, [{:__aliases__, _, [first | _]} | _]}, _} when is_atom(first) ->
          [first |> Atom.to_string() |> Macro.underscore() |> String.to_atom()]

        _ ->
          []
      end

    app = unit.project && unit.project.app
    if app, do: [app | namespace], else: namespace
  end
end
