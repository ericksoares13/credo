defmodule Credo.Smell.Metric.AgentNameFanOut do
  @moduledoc """
  **AOF – Agent Obsession Fan-out** (group).

  For the Agents this module accesses by registered name (an alias, an atom
  or `__MODULE__` as the first argument of `Agent.*`), the largest number of
  distinct modules, other than the owner and test modules, that access the
  same name. An Agent passed around as a `pid` has no name and counts 0.
  """
  use Credo.Smell.Metric,
    key: :aof,
    acronym: "AOF",
    name: "Agent Obsession Fan-out",
    origin: :group,
    granularity: :module

  alias Credo.Smell.Unit

  @impl true
  def compute(unit) do
    accesses = unit.project.index.agents
    module = Unit.get(unit, :module)

    by_name =
      accesses
      |> Enum.reject(&(&1.owner or &1.test))
      |> Enum.flat_map(fn a ->
        a.calls
        |> Enum.map(&name(&1, a.module))
        |> Enum.reject(&is_nil/1)
        |> Enum.map(&{&1, a.module})
      end)
      |> Enum.uniq()
      |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))

    case Enum.find(accesses, &(&1.module == module)) do
      nil ->
        0

      mine ->
        mine.calls
        |> Enum.map(&name(&1, module))
        |> Enum.reject(&is_nil/1)
        |> Enum.map(&length(Map.get(by_name, &1, [])))
        |> Enum.max(fn -> 0 end)
    end
  end

  defp name({_, _, [first | _]}, module) do
    case first do
      {:__aliases__, _, parts} -> parts
      {:__MODULE__, _, _} -> module
      atom when is_atom(atom) and atom not in [nil, true, false] -> atom
      _ -> nil
    end
  end
end
