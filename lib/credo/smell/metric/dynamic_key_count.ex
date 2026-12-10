defmodule Credo.Smell.Metric.DynamicKeyCount do
  @moduledoc """
  **NDK – Number of Distinct dynamic Keys** (new).

  Distinct atom keys accessed dynamically (`var[:key]`, `Map.get(var, :key)`)
  on the same variable in the enclosing function clause. Reading several named
  fields of the same map one by one treats it as a record whose keys are
  expected to exist.
  """
  use Credo.Smell.Metric,
    key: :ndk,
    acronym: "NDK",
    name: "Number of Distinct dynamic Keys",
    origin: :new,
    granularity: :access

  alias Credo.Smell.{AST, MapAccess, Unit}

  @impl true
  def compute(unit) do
    {var, _key} = Unit.get(unit, :access)

    unit.ancestors
    |> MapAccess.scope()
    |> AST.collect(fn n, _ -> match?({^var, _}, MapAccess.dynamic_access(n)) end)
    |> Enum.map(fn {n, _} -> n |> MapAccess.dynamic_access() |> elem(1) end)
    |> Enum.uniq()
    |> length()
  end
end
