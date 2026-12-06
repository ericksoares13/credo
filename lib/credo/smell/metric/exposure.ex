defmodule Credo.Smell.Metric.Exposure do
  @moduledoc """
  **EXP – Exposure** (new; severity, not a filter).

  1 when the atom source comes from a parameter of a public function: either
  the enclosing clause is a `def` and the source uses one of its parameters,
  or the enclosing clause is a `defp` (one hop) that is called from a `def` of
  the same module and the source uses one of the `defp` parameters. 0
  otherwise. This is the catalog's scenario and the riskiest one.
  """
  use Credo.Smell.Metric,
    key: :exp,
    acronym: "EXP",
    name: "Exposure",
    origin: :new,
    granularity: :call

  alias Credo.Smell.{AST, Unit}

  @impl true
  def compute(unit) do
    with %{source: parts} <- Unit.get(unit, :atom_call),
         def_node when not is_nil(def_node) <- AST.enclosing_def(unit.ancestors, [:def, :defp]),
         true <- uses_param?(parts, def_node) do
      case def_node do
        {:def, _, _} ->
          1

        {:defp, _, _} ->
          if called_from_public?(AST.def_name(def_node), unit.ancestors), do: 1, else: 0
      end
    else
      _ -> 0
    end
  end

  defp uses_param?(parts, def_node) do
    params = def_node |> AST.def_params() |> AST.vars()
    used = parts |> AST.vars()
    not MapSet.disjoint?(params, used)
  end

  defp called_from_public?(nil, _), do: false

  defp called_from_public?(name, ancestors) do
    case AST.nearest(ancestors, &match?({:defmodule, _, _}, &1)) do
      {module, _, _} ->
        module
        |> AST.collect(fn n, _ -> AST.def?(n, [:def]) end)
        |> Enum.any?(fn {d, _} ->
          AST.any?(AST.def_body(d), &match?({^name, _, args} when is_list(args), &1))
        end)

      nil ->
        false
    end
  end
end
