defmodule Credo.Smell.Metric.ClauseTypeCount do
  @moduledoc """
  **NTY – Number of TYpes** (group).

  Distinct struct types matched in the heads of the clauses
  (`%Invoice{}`, `%Refund{}`...). Two or more mean that the same function name
  handles different kinds of data.
  """
  use Credo.Smell.Metric,
    key: :nty,
    acronym: "NTY",
    name: "Number of TYpes",
    origin: :group,
    granularity: :function

  alias Credo.Smell.{AST, Unit}

  @impl true
  def compute(unit) do
    unit
    |> Unit.get(:clauses)
    |> Enum.flat_map(fn clause ->
      clause
      |> AST.def_params()
      |> Enum.flat_map(&structs/1)
      |> Enum.take(1)
    end)
    |> Enum.uniq()
    |> length()
  end

  defp structs(param) do
    param
    |> AST.collect(fn n, _ -> match?({:%, _, [{:__aliases__, _, _}, _]}, n) end)
    |> Enum.map(fn {{:%, _, [{:__aliases__, _, parts}, _]}, _} -> parts end)
  end
end
