defmodule Credo.Smell.Metric.GeneratedDefCount do
  @moduledoc "**GDC – Generated Def Count** (group): `def`/`defp`/`defmacro` inside the `quote` blocks."
  use Credo.Smell.Metric,
    key: :gdc,
    acronym: "GDC",
    name: "Generated Def Count",
    origin: :group,
    granularity: :macro

  alias Credo.Smell.{AST, MacroFacts}

  @impl true
  def compute(unit) do
    unit.node
    |> MacroFacts.quotes()
    |> Enum.map(fn {_, _, block} ->
      block |> AST.collect(fn n, _ -> AST.def?(n) end) |> length()
    end)
    |> Enum.sum()
  end
end
