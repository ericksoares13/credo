defmodule Credo.Smell.Metric.QuoteSize do
  @moduledoc """
  **QS – Quote Size** (group; measured in AST nodes as the review suggests,
  not in lines, so it does not depend on formatting).

  Number of AST nodes in the `quote` blocks of the macro.
  """
  use Credo.Smell.Metric,
    key: :qs,
    acronym: "QS",
    name: "Quote Size",
    origin: :group,
    granularity: :macro

  alias Credo.Smell.{AST, MacroFacts}

  @impl true
  def compute(unit) do
    unit.node
    |> MacroFacts.quotes()
    |> Enum.map(fn {_, _, block} -> AST.node_count(block) end)
    |> Enum.sum()
  end
end
